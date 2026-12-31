import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../network/api_client.dart';
import '../network/api_result.dart';
import '../storage/session_storage.dart';
import '../widgets/app_ui.dart';
import 'push_permission_screen.dart';
import 'sign_out.dart';

/// What the person just did, so the permission explanation fits it.
enum PushAsk { booking, order }

/// One switch in Settings → Notifications. [key] is the server's name
/// (`push.php?action=settings`).
enum PushCategory {
  appointments('Booking updates', 'Requests sent, confirmed, declined or expired'),
  cancellations('Cancellations', 'When a booking is cancelled or withdrawn'),
  reschedules('Reschedules', 'New times and reschedule requests'),
  reminders('Appointment reminders', 'A day before and 2 hours before'),
  records('Prescriptions & reports', 'When a clinic shares one with you'),
  orders('Orders', 'Payment and delivery updates');

  const PushCategory(this.label, this.sub);
  final String label;
  final String sub;
  String get key => name;
}

/// The account's notification switches (`push.php?action=settings`).
/// `registered` is for this phone only; the switches are for the account.
/// A switch the server doesn't send (older server) counts as on.
class PushPrefs {
  const PushPrefs({required this.registered, required this.on});

  factory PushPrefs.fromJson(Map<String, dynamic> j) => PushPrefs(
        registered: j['registered'] == true,
        on: {for (final c in PushCategory.values) c: j[c.key] != false},
      );

  final bool registered;
  final Map<PushCategory, bool> on;

  bool operator [](PushCategory c) => on[c] ?? true;
  bool get appointments => this[PushCategory.appointments];
  bool get orders => this[PushCategory.orders];

  PushPrefs copyWith(PushCategory c, bool value) =>
      PushPrefs(registered: registered, on: {...on, c: value});
}

/// Push notifications. Server side and rules: document/16-push-notifications.md.
///
/// Android only for now: iPhones need the Apple Developer Program first.
/// (When iOS is added, call `setForegroundNotificationPresentationOptions(
/// alert: true, badge: false, sound: true)` in [init], per §4.7.)
///
/// Everything here is best effort: a push problem never blocks the app.
/// Message text is shown exactly as the server sent it. The app never adds
/// doctor, clinic, patient or product names to a notification (§3 Privacy).
class PushService with WidgetsBindingObserver {
  PushService._();
  static final PushService instance = PushService._();

  static const channelAppointments = 'appointments';
  static const channelOrders = 'orders';
  static const channelRecords = 'records';

  static const _channels = {
    channelAppointments: AndroidNotificationChannel(
      channelAppointments,
      'Appointments',
      description: 'Bookings, changes and reminders',
      importance: Importance.high,
    ),
    channelOrders: AndroidNotificationChannel(
      channelOrders,
      'Orders',
      description: 'Store order and delivery updates',
      importance: Importance.high,
    ),
    channelRecords: AndroidNotificationChannel(
      channelRecords,
      'Prescriptions & reports',
      description: 'When a clinic shares a prescription or report',
      importance: Importance.high,
    ),
  };

  /// Set once the explanation has been shown after a booking or order.
  static const _kExplained = 'push_permission_explained';

  /// Set once the system permission prompt has been shown. After that,
  /// Android may not show it again, so Settings opens the phone's settings.
  static const _kRequested = 'push_permission_requested';

  static const _platform = MethodChannel('eclinicpro/notifications');

  final _local = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  GoRouter? _router;
  ApiClient? _api;
  String? _pendingRoute;
  StreamSubscription<String>? _tokenSub;
  bool? _enabled; // config.php → features.push, once known
  bool _lastGranted = false;
  Future<void>? _ending;

  /// Whether the phone currently allows notifications from this app.
  /// Updated when the app comes back to the foreground, so the Settings
  /// screen notices a change made in the phone's settings.
  final allowed = ValueNotifier<bool?>(null);

  /// Whether there is a signed-in server session. Replaceable in tests.
  @visibleForTesting
  Future<bool> Function() isSignedIn = () => SessionStorage().hasToken();

  bool get _supported => !kIsWeb && Platform.isAndroid;

  // ---------------------------------------------------------------- startup

  /// Call once, before runApp. Never throws, and never asks for permission.
  Future<void> init() async {
    if (!_supported || _ready) return;
    try {
      await Firebase.initializeApp();
      final android = _local.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      for (final c in _channels.values) {
        await android?.createNotificationChannel(c);
      }
      await _local.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_notify'),
        ),
        onDidReceiveNotificationResponse: (r) =>
            _openRoute(_routeFromPayload(r.payload)),
      );

      // App open: Android doesn't show it by itself, so show it here.
      FirebaseMessaging.onMessage.listen(_showWhileOpen);
      // Tapped while the app was in the background.
      FirebaseMessaging.onMessageOpenedApp.listen((m) => _openRoute(routeFor(m.data)));
      // Tapped while the app was closed: opened once sign-in is checked
      // (splash, or after OTP if signed out).
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) _pendingRoute = routeFor(initial.data);
      final launch = await _local.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true) {
        _pendingRoute ??=
            _routeFromPayload(launch?.notificationResponse?.payload);
      }
      WidgetsBinding.instance.addObserver(this);
      allowed.value = await _granted();
      _ready = true;
    } catch (e) {
      debugPrint('[push] init failed: ${e.runtimeType}');
    }
  }

  void attachRouter(GoRouter router) => _router = router;

  // ----------------------------------------------------------- registering

  /// After sign-in is confirmed (splash on each launch, or OTP). Registers
  /// this phone if notifications are already allowed. Never asks: that only
  /// happens after the first booking or order ([askAfterFirstAction]).
  Future<void> onSignedIn(ApiClient api) async {
    if (!_ready) return;
    _api = api;
    try {
      if (!await _isEnabled()) return;
      // ignore: deprecated_member_use
      _tokenSub ??= FirebaseMessaging.instance.onTokenRefresh.listen((t) async {
        if (await _granted()) await _register(t);
      });
      _lastGranted = await _granted();
      allowed.value = _lastGranted;
      if (_lastGranted) {
        await _registerCurrent();
      } else {
        await askOnFirstOpen();
      }
    } catch (e) {
      debugPrint('[push] sign-in step failed: ${e.runtimeType}');
    }
  }

  /// The first time a signed-in person opens the app: the "Stay Updated"
  /// screen, then Android's prompt if they choose "Enable Notifications".
  /// Once per install, whatever the answer: after "Maybe Later" (or a
  /// refusal at the system prompt) only Settings can turn it on, so the
  /// person is never asked again and again.
  Future<void> askOnFirstOpen() async {
    if (!_ready || _api == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_kExplained) ?? false) return;
      // Let Home appear first.
      await Future<void>.delayed(const Duration(milliseconds: 700));
      if (_api == null || !await _isEnabled() || await _granted()) return;
      final nav = _router?.routerDelegate.navigatorKey.currentState;
      if (nav == null || !nav.mounted) return;
      await prefs.setBool(_kExplained, true);
      final yes = await nav.push<bool>(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const PushPermissionScreen(),
      ));
      if (yes == true) await requestPermissionAndRegister();
    } catch (e) {
      debugPrint('[push] first-open ask failed: ${e.runtimeType}');
    }
  }

  /// Whether Android's own prompt has been shown on this install. After it,
  /// a "no" can only be changed in the phone's settings.
  Future<bool> systemPromptShown() async =>
      (await SharedPreferences.getInstance()).getBool(_kRequested) ?? false;

  /// Permission turned on in the phone's settings while the app was away.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !_ready) return;
    unawaited(() async {
      try {
        final now = await _granted();
        allowed.value = now;
        if (now && !_lastGranted && _api != null && await _isEnabled()) {
          await _registerCurrent();
        }
        _lastGranted = now;
      } catch (_) {}
    }());
  }

  /// After the first booking or order: a short explanation, then the
  /// system prompt. Shown once per install. If the person says no, nothing
  /// else changes; Settings can turn it on later.
  Future<void> askAfterFirstAction(PushAsk reason) async {
    if (!_ready || _api == null) return;
    try {
      if (!await _isEnabled() || await _granted()) return;
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_kExplained) ?? false) return;
      if (_router?.routerDelegate.navigatorKey.currentContext == null) return;
      await prefs.setBool(_kExplained, true);
      final context = _router?.routerDelegate.navigatorKey.currentContext;
      if (context == null || !context.mounted) return;
      final (title, message) = switch (reason) {
        PushAsk.booking => (
            'Get updates on your bookings?',
            "We'll let you know when a booking is confirmed, moved or "
                'cancelled, and remind you before it. Notifications never '
                "show the doctor's or clinic's name.\n\n"
                'You can change this any time in Profile → Settings.',
          ),
        PushAsk.order => (
            'Get updates on your orders?',
            "We'll let you know when your order is paid, shipped and "
                'delivered. Notifications never show what you ordered.\n\n'
                'You can change this any time in Profile → Settings.',
          ),
      };
      final yes = await confirmAction(
        context,
        title: title,
        message: message,
        confirmLabel: 'Turn on',
        cancelLabel: 'Not now',
      );
      if (yes) await requestPermissionAndRegister();
    } catch (e) {
      debugPrint('[push] ask failed: ${e.runtimeType}');
    }
  }

  /// Shows the system prompt (Android 13+) and registers if allowed.
  Future<bool> requestPermissionAndRegister() async {
    if (!_ready) return false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kRequested, true);
    final s = await FirebaseMessaging.instance.requestPermission();
    final ok = _isAllowed(s.authorizationStatus);
    _lastGranted = ok;
    allowed.value = ok;
    if (ok && _api != null && await _isEnabled()) await _registerCurrent();
    return ok;
  }

  /// Settings → "Turn on": the system prompt the first time; after that
  /// Android may not show it again, so open this app's notification settings.
  Future<void> turnOnFromSettings() async {
    if (!_ready) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_kRequested) ?? false) {
      await openPhoneSettings();
    } else {
      await requestPermissionAndRegister();
    }
  }

  Future<void> openPhoneSettings() async {
    try {
      await _platform.invokeMethod<void>('openNotificationSettings');
    } catch (e) {
      debugPrint('[push] open settings failed: ${e.runtimeType}');
    }
  }

  /// Whether push is switched on server-side (`config.php → features.push`).
  /// Every `push.php` action returns 503 while it is off.
  Future<bool> isAvailable() => _ready ? _isEnabled() : Future.value(false);

  // --------------------------------------------------------------- settings

  Future<ApiResult<PushPrefs>> loadSettings(ApiClient api) async =>
      _prefs(await api.get('/push.php', queryParameters: {'action': 'settings'}));

  /// Saves only the switches given; the others keep their value.
  Future<ApiResult<PushPrefs>> saveSettings(
    ApiClient api,
    Map<PushCategory, bool> changes,
  ) async =>
      _prefs(await api.post(
        '/push.php',
        queryParameters: {'action': 'settings'},
        data: {for (final e in changes.entries) e.key.key: e.value},
      ));

  static ApiResult<PushPrefs> _prefs(ApiResult<Map<String, dynamic>> r) =>
      switch (r) {
        ApiSuccess(:final value) => ApiSuccess(PushPrefs.fromJson(value)),
        ApiFailure(:final error, :final statusCode, :final message) =>
          ApiFailure(error: error, statusCode: statusCode, message: message),
      };

  // ------------------------------------------------------------- signing out

  /// Log out in the §4.5 order: unregister → deleteToken → server logout →
  /// clear local data and shown notifications. Every step runs even if an
  /// earlier one fails.
  Future<List<String>> signOut({
    required ApiClient api,
    required bool hasServerSession,
    required SignOutStep serverLogout,
    required SignOutStep clearLocalData,
  }) async {
    _api = null;
    _lastGranted = false;
    final sub = _tokenSub;
    _tokenSub = null;
    try {
      await sub?.cancel();
    } catch (_) {}
    return SignOutSequence(
      unregisterPush: hasServerSession && _ready ? () => _unregister(api) : null,
      deleteFcmToken: _deleteToken,
      serverLogout: hasServerSession ? serverLogout : null,
      clearLocalData: clearLocalData,
      clearShownNotifications: _clearShown,
    ).run();
  }

  /// The server ended the session (401, signed out elsewhere, account
  /// deleted): this phone's token goes, and so do notifications on screen.
  Future<void> onSessionEnded() {
    if (!_ready) return Future.value();
    return _ending ??= _endSession().whenComplete(() => _ending = null);
  }

  Future<void> _endSession() async {
    _api = null;
    _lastGranted = false;
    final sub = _tokenSub;
    _tokenSub = null;
    for (final step in <SignOutStep>[
      () async => sub?.cancel(),
      _deleteToken,
      _clearShown,
    ]) {
      try {
        await step();
      } catch (_) {}
    }
  }

  Future<void> _unregister(ApiClient api) async {
    final r = await api.post('/push.php', queryParameters: {'action': 'unregister'});
    if (r case ApiFailure(:final error)) throw StateError('unregister: $error');
  }

  Future<void> _deleteToken() async {
    if (!_ready) return;
    // ignore: deprecated_member_use
    await FirebaseMessaging.instance.deleteToken();
  }

  Future<void> _clearShown() async {
    if (_ready) await _local.cancelAll();
  }

  // ------------------------------------------------------------------ taps

  /// Opens the screen a tapped notification asked for, once sign-in is known.
  void openPendingIfAny() {
    final route = _pendingRoute;
    final router = _router;
    _pendingRoute = null;
    if (route != null && router != null) _go(router, route);
  }

  Future<void> _openRoute(String route) async {
    final router = _router;
    if (router == null) {
      _pendingRoute = route;
      return;
    }
    // Signed in during this run (set by onSignedIn, cleared on sign-out or
    // when the session ends): open at once. Reading secure storage can take
    // seconds when the app has just woken up.
    if (_api != null) {
      _go(router, route);
      return;
    }
    if (!await isSignedIn()) {
      // Sign in first; OTP success opens it.
      _pendingRoute = route;
      router.go('/login');
      return;
    }
    _go(router, route);
  }

  /// Tab roots (Home, Bookings, Health) are switched to; anything else is
  /// pushed. A Bookings link gets a fresh `n`, so the tab it names is shown
  /// even when the Bookings screen is already open.
  static void _go(GoRouter router, String route) {
    if (route.startsWith('/appointments')) {
      final sep = route.contains('?') ? '&' : '?';
      router.go('$route${sep}n=${DateTime.now().microsecondsSinceEpoch}');
    } else if (route == '/home' || route == '/records') {
      router.go(route);
    } else {
      router.push(route);
    }
  }

  String _routeFromPayload(String? payload) {
    if (payload == null || payload.isEmpty) return '/home';
    try {
      final data = jsonDecode(payload);
      return data is Map<String, dynamic> ? routeFor(data) : '/home';
    } catch (_) {
      return '/home';
    }
  }

  /// Which screen a message opens. The `data` values only choose one of the
  /// app's own screens: never a URL, and nothing else is read from them.
  ///
  /// Bookings open on the tab where that booking now is: Upcoming for a
  /// confirmed, moved or reminded visit, Requests for one still waiting,
  /// Past for a cancelled, declined, withdrawn or expired one.
  @visibleForTesting
  static String routeFor(Map<String, dynamic> data) {
    final type = data['type']?.toString() ?? '';
    if (type.startsWith('appointment_') || type.startsWith('request_')) {
      const tabs = {
        'request_submitted': 'requests',
        'request_reschedule_sent': 'requests',
        'appointment_cancelled': 'past',
        'request_declined': 'past',
        'request_expired': 'past',
        'request_withdrawn': 'past',
        'request_cancelled': 'past',
      };
      return '/appointments?tab=${tabs[type] ?? 'upcoming'}';
    }
    if (type == 'record_prescription' || type == 'record_lab') {
      final id = data['record_id']?.toString() ?? '';
      return RegExp(r'^[1-9][0-9]{0,18}$').hasMatch(id)
          ? '/records/${type == 'record_lab' ? 'lab' : 'rx'}/$id'
          : '/records';
    }
    if (type.startsWith('order_')) {
      final no = data['order_no']?.toString() ?? '';
      return RegExp(r'^[A-Za-z0-9\-]{4,40}$').hasMatch(no)
          ? '/shop/orders/${Uri.encodeComponent(no)}'
          : '/shop/orders';
    }
    return '/home'; // test, or a type this version doesn't know
  }

  // ------------------------------------------------------- while app is open

  /// The channel a message goes to: `order_*` → orders, `record_*` →
  /// records, everything else (appointments, requests, reminders, test,
  /// unknown) → appointments.
  @visibleForTesting
  static String channelIdFor(String? type) {
    final t = type ?? '';
    if (t.startsWith('order_')) return channelOrders;
    if (t.startsWith('record_')) return channelRecords;
    return channelAppointments;
  }

  Future<void> _showWhileOpen(RemoteMessage m) async {
    final n = m.notification;
    if (n == null) return;
    final channel = _channels[channelIdFor(m.data['type']?.toString())]!;
    // The server's tag, so a repeat of the same message replaces it.
    final tag = n.android?.tag ?? m.messageId;
    await _local.show(
      id: (tag ?? m.hashCode.toString()).hashCode & 0x7fffffff,
      // Exactly the server's text: nothing added on the phone.
      title: n.title,
      body: n.body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          channelDescription: channel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: 'ic_stat_notify',
          visibility: NotificationVisibility.private,
          tag: tag,
        ),
      ),
      payload: jsonEncode(m.data),
    );
  }

  // ----------------------------------------------------------------- helpers

  static bool _isAllowed(AuthorizationStatus s) =>
      s == AuthorizationStatus.authorized ||
      s == AuthorizationStatus.provisional;

  Future<bool> _granted() async => _isAllowed(
      (await FirebaseMessaging.instance.getNotificationSettings())
          .authorizationStatus);

  Future<bool> _isEnabled() async {
    final known = _enabled;
    if (known != null) return known;
    final api = _api;
    if (api == null) return false;
    final r = await api.get('/config.php');
    if (r case ApiSuccess(:final value)) {
      final f = value['features'];
      return _enabled = f is Map && f['push'] == true;
    }
    return false; // offline: try again next time
  }

  Future<void> _registerCurrent() async {
    // Deliberately the classic token API: the server sends with FCM HTTP v1
    // `message.token`. The newer register()/onRegistered give an installation
    // ID (FID) for a different send method that the server doesn't use.
    // ignore: deprecated_member_use
    final token = await FirebaseMessaging.instance.getToken();
    if (token != null) await _register(token);
  }

  Future<void> _register(String token) async {
    final api = _api;
    if (api == null) return;
    final info = await PackageInfo.fromPlatform();
    final r = await api.post('/push.php', queryParameters: {'action': 'register'}, data: {
      'token': token,
      'platform': 'android',
      'app_version': '${info.version}+${info.buildNumber}',
    });
    // The error code only: never the token.
    if (r case ApiFailure(:final error)) debugPrint('[push] register: $error');
  }
}
