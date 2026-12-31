import 'package:eclinicpro_patient/core/network/api_client.dart';
import 'package:eclinicpro_patient/core/network/api_result.dart';
import 'package:eclinicpro_patient/core/network/providers.dart';
import 'package:eclinicpro_patient/core/storage/session_storage.dart';
import 'package:eclinicpro_patient/core/theme/app_theme.dart';
import 'package:eclinicpro_patient/features/appointments/data/appointments_repository.dart';
import 'package:eclinicpro_patient/features/appointments/domain/appointment.dart';
import 'package:eclinicpro_patient/features/appointments/presentation/appointments_screen.dart';
import 'package:eclinicpro_patient/features/appointments/presentation/reschedule_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// The server's `appointments.php?action=list` shape (2026-12-18).
Map<String, dynamic> _listJson() => {
      'ok': true,
      'upcoming': [
        {
          'kind': 'appointment',
          'id': 41,
          'when_date': 'Fri, 19 Dec 2026',
          'when_time': '2:10 PM',
          'status': 'scheduled',
          'doctor_name': 'Dr. Ranvirsinh',
          'doctor_spec': 'Dental Maxillofacial Care',
          'clinic_name': 'Smile Clinic',
          'clinic_phone': '+91 99099 44821',
          'clinic_address': 'Modasa',
          'reason': 'Tooth pain',
          'can_cancel': true,
          'can_reschedule': true,
        },
        {
          'kind': 'lead',
          'id': 7,
          'when_date': 'Mon, 22 Dec 2026',
          'when_time': '10:00 AM',
          'status': 'confirmed',
          'doctor_name': 'Dr. FeelGood',
          'clinic_name': "Dr.FeelGood's Clinic",
          'clinic_phone': null,
          'can_cancel': true,
          'can_reschedule': false,
          'reschedule_pending': 'Tue, 23 Dec 2026 · 4:00 PM',
        },
      ],
      'requests': [
        {
          'kind': 'lead',
          'id': 9,
          'status': 'awaiting_clinic',
          'clinic_name': 'Raj Clinic',
          'clinic_phone': '9909644821',
          'reschedule_of': 'Mon, 22 Dec 2026 · 10:00 AM',
        },
        {
          'kind': 'lead',
          'id': 10,
          'when_date': 'Wed, 24 Dec 2026',
          'when_time': '5:00 PM',
          'status': 'awaiting_clinic',
          'clinic_name': 'Mood and Mind clinic',
          'clinic_phone': '+91 81606 85220',
          'can_cancel': true,
        },
      ],
      'past': [
        {'kind': 'appointment', 'id': 1, 'status': 'completed', 'clinic_name': 'A'},
        {'kind': 'appointment', 'id': 2, 'status': 'cancelled', 'clinic_name': 'B'},
        {'kind': 'appointment', 'id': 3, 'status': 'no_show', 'clinic_name': 'C'},
        {'kind': 'lead', 'id': 4, 'status': 'rescheduled', 'clinic_name': 'D'},
        {'kind': 'lead', 'id': 5, 'status': 'rejected', 'clinic_name': 'E'},
        {'kind': 'lead', 'id': 6, 'status': 'expired', 'clinic_name': 'F'},
      ],
      // Older field, still sent for older app builds: must be ignored here.
      'pending_leads': [
        {'kind': 'lead', 'id': 99, 'status': 'awaiting_clinic', 'clinic_name': 'Old'},
      ],
    };

void main() {
  group('booking tabs', () {
    final l = AppointmentList.fromJson(_listJson());

    test('requests come from `requests`, never confirmed ones', () {
      expect(l.pending.map((a) => a.id), [9, 10]);
      expect(l.pending.first.statusLabel, 'Request sent');
      expect(l.pending.first.rescheduleOf, 'Mon, 22 Dec 2026 · 10:00 AM');
    });

    test('upcoming holds booked visits and confirmed requests', () {
      expect(l.upcoming.map((a) => (a.kind, a.id)), [('appointment', 41), ('lead', 7)]);
      expect(l.upcoming.map((a) => a.statusLabel), ['Confirmed', 'Confirmed']);
      expect(l.upcoming.first.canCancel, isTrue);
      expect(l.upcoming.first.canReschedule, isTrue);
      expect(l.upcoming.last.canReschedule, isFalse);
      expect(l.upcoming.last.reschedulePending, isNotNull);
    });

    test('past labels', () {
      expect(l.past.map((a) => a.statusLabel),
          ['Completed', 'Cancelled', 'Missed', 'Rescheduled', 'Rejected', 'Expired']);
    });

    test('a visit the clinic marked arrived reads as checked in', () {
      const a = Appointment(id: 1, kind: 'appointment', status: 'confirmed');
      expect(a.statusLabel, 'Checked in');
    });

    test('older servers without `requests` still work', () {
      final old = AppointmentList.fromJson({
        'upcoming': [],
        'past': [],
        'pending_leads': [
          {'kind': 'lead', 'id': 5, 'status': 'awaiting_clinic'},
        ],
      });
      expect(old.pending.single.id, 5);
      expect(old.pending.single.canCancel, isFalse);
    });

    test('reschedule options parse both modes', () {
      final slots = RescheduleOptions.fromJson({
        'mode': 'slots',
        'days': [
          {'date': '2026-12-19', 'weekday': 'SAT', 'day': 19, 'month': 'Dec', 'is_today': false},
        ],
      });
      expect(slots.usesSlots, isTrue);
      expect(slots.days.single.top, 'Sat');
      expect(slots.days.single.bottom, '19 Dec');
      final req = RescheduleOptions.fromJson({
        'mode': 'request',
        'days': [],
        'times': [
          {'value': '16:00', 'label': '04:00 PM'},
        ],
      });
      expect(req.usesSlots, isFalse);
      expect(req.times.single.value, '16:00');
      expect(
        RescheduleSlot.listFrom([
          {'datetime': '2026-12-19 09:15:00', 'label': '09:15 AM', 'available': true},
          {'datetime': '2026-12-19 09:30:00', 'label': '09:30 AM', 'available': false},
        ]).map((s) => s.value),
        ['2026-12-19 09:15:00'],
      );
    });
  });

  test('clinic numbers', () {
    expect(clinicDialNumber('+91 99099 44821'), '+919909944821');
    expect(clinicDialNumber('(079) 2656-1234'), '07926561234');
    expect(clinicDialNumber(null), isNull);
    expect(clinicDialNumber('n/a'), isNull);
    expect(clinicDialNumber('123'), isNull);
  });

  Future<void> pumpCard(
    WidgetTester tester,
    Appointment a,
    BookingSection section, {
    double width = 360,
    double scale = 1,
    ThemeData? theme,
    void Function(String)? onAction,
  }) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: theme ?? AppTheme.light,
      home: MediaQuery(
        data: MediaQueryData(size: Size(width, 900), textScaler: TextScaler.linear(scale)),
        child: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              AppointmentCard(
                appointment: a,
                section: section,
                onCancel: () => onAction?.call('cancel'),
                onReschedule: () => onAction?.call('reschedule'),
                onCall: () => onAction?.call('call'),
              ),
            ],
          ),
        ),
      ),
    ));
  }

  final upcoming = AppointmentList.fromJson(_listJson()).upcoming;

  testWidgets('upcoming card: exactly three icon-only actions', (tester) async {
    final taps = <String>[];
    await pumpCard(tester, upcoming.first, BookingSection.upcoming, onAction: taps.add);
    expect(find.byType(BookingIconAction), findsNWidgets(3));
    // No text inside the buttons, only icons.
    for (final e in find.byType(BookingIconAction).evaluate()) {
      expect(find.descendant(of: find.byWidget(e.widget), matching: find.byType(Text)), findsNothing);
    }
    expect(find.byTooltip('Cancel appointment'), findsOneWidget);
    expect(find.byTooltip('Reschedule appointment'), findsOneWidget);
    expect(find.byTooltip('Call clinic'), findsOneWidget);
    await tester.tap(find.byTooltip('Cancel appointment'));
    await tester.tap(find.byTooltip('Reschedule appointment'));
    await tester.tap(find.byTooltip('Call clinic'));
    expect(taps, ['cancel', 'reschedule', 'call']);
  });

  testWidgets('actions the server does not allow are off', (tester) async {
    final taps = <String>[];
    await pumpCard(tester, upcoming.last, BookingSection.upcoming, onAction: taps.add);
    expect(find.byType(BookingIconAction), findsNWidgets(3));
    expect(find.textContaining('Reschedule requested to'), findsOneWidget);
    expect(find.byTooltip('Clinic phone number not available'), findsOneWidget);
    await tester.tap(find.byTooltip('Reschedule already requested'));
    await tester.tap(find.byTooltip('Clinic phone number not available'));
    expect(taps, isEmpty);
    await tester.tap(find.byTooltip('Cancel appointment'));
    expect(taps, ['cancel']);
  });

  testWidgets('request card: only Call Clinic, no cancel or reschedule', (tester) async {
    final req = AppointmentList.fromJson(_listJson()).pending.first;
    await pumpCard(tester, req, BookingSection.requests);
    expect(find.byType(BookingIconAction), findsNothing);
    expect(find.text('Call Clinic'), findsOneWidget);
    expect(find.text('Request sent'), findsOneWidget);
    expect(find.text('Withdraw'), findsNothing);
  });

  testWidgets('a waiting request can be withdrawn', (tester) async {
    final req = AppointmentList.fromJson(_listJson()).pending.last;
    expect(req.canCancel, isTrue);
    final taps = <String>[];
    await pumpCard(tester, req, BookingSection.requests, onAction: taps.add);
    expect(find.byType(BookingIconAction), findsNothing);
    expect(find.text('Withdraw'), findsOneWidget);
    expect(find.text('Call Clinic'), findsOneWidget);
    await tester.tap(find.text('Withdraw'));
    await tester.tap(find.text('Call Clinic'));
    expect(taps, ['cancel', 'call']);
  });

  testWidgets('past card has no actions', (tester) async {
    final past = AppointmentList.fromJson(_listJson()).past.first;
    await pumpCard(tester, past, BookingSection.past);
    expect(find.byType(BookingIconAction), findsNothing);
    expect(find.text('Call Clinic'), findsNothing);
  });

  for (final width in [320.0, 360.0, 430.0]) {
    for (final scale in [1.0, 1.5]) {
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        testWidgets('booking cards fit $width wide, text x$scale, ${theme.brightness.name}',
            (tester) async {
          for (final a in upcoming) {
            await pumpCard(tester, a, BookingSection.upcoming, width: width, scale: scale, theme: theme);
            expect(tester.takeException(), isNull);
          }
          for (final a in AppointmentList.fromJson(_listJson()).pending) {
            await pumpCard(tester, a, BookingSection.requests, width: width, scale: scale, theme: theme);
            expect(tester.takeException(), isNull);
          }
        });
      }
    }
  }
  testWidgets('reschedule sheet: button stays visible on a small screen', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = _SheetApi();
    final a = AppointmentList.fromJson(_listJson()).upcoming.first;
    await tester.pumpWidget(ProviderScope(
      overrides: [apiClientProvider.overrideWithValue(api)],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Builder(
            builder: (c) => TextButton(onPressed: () => showRescheduleSheet(c, a), child: const Text('open')),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final button = find.text('Move appointment');
    expect(button, findsOneWidget);
    // Fully on screen without scrolling.
    final r = tester.getRect(button);
    expect(r.bottom, lessThanOrEqualTo(568));
    expect(r.top, greaterThanOrEqualTo(0));
    await tester.tap(find.text('09:00 AM'));
    await tester.pump();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(api.posted?['scheduled_at'], '2026-12-19 09:00:00');
    expect(find.text('Move appointment'), findsNothing);
  });
  bookingsRefreshTests();
}

/// Answers the reschedule calls with 30 free times; never touches the network.
class _SheetApi extends ApiClient {
  _SheetApi() : super(sessionStorage: SessionStorage());

  Map<String, dynamic>? posted;

  @override
  Future<ApiResult<Map<String, dynamic>>> get(String path, {Map<String, dynamic>? queryParameters}) async {
    return switch (queryParameters?['action']) {
      'reschedule_options' => const ApiSuccess({
          'mode': 'slots',
          'days': [
            {'date': '2026-12-19', 'weekday': 'SAT', 'day': 19, 'month': 'Dec', 'is_today': false},
            {'date': '2026-12-21', 'weekday': 'MON', 'day': 21, 'month': 'Dec', 'is_today': false},
          ],
        }),
      'reschedule_slots' => ApiSuccess({
          'slots': [
            for (var i = 0; i < 30; i++)
              {
                'datetime': '2026-12-19 ${(9 + i ~/ 4).toString().padLeft(2, '0')}:${((i % 4) * 15).toString().padLeft(2, '0')}:00',
                'label': '${(9 + i ~/ 4).toString().padLeft(2, '0')}:${((i % 4) * 15).toString().padLeft(2, '0')} AM',
                'available': true,
              },
          ],
        }),
      _ => const ApiFailure(error: 'unknown_action'),
    };
  }

  @override
  Future<ApiResult<Map<String, dynamic>>> post(String path,
      {Map<String, dynamic>? data, Map<String, dynamic>? queryParameters}) async {
    posted = data;
    return const ApiSuccess({'ok': true, 'message': 'Moved.'});
  }
}

/// My Bookings stays alive in the tab stack, so it must reload when a
/// booking is sent elsewhere (found while recording the promo, 2026-12-23).
void bookingsRefreshTests() {
  testWidgets('a new request shows in My Bookings without a restart', (tester) async {
    final api = _ListApi();
    final container = ProviderContainer(overrides: [apiClientProvider.overrideWithValue(api)]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(theme: AppTheme.light, home: const Scaffold(body: AppointmentsScreen())),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Requests (0)'), findsOneWidget);
    expect(api.lists, 1);

    // The request form succeeds and raises the signal.
    api.withRequest = true;
    container.read(bookingsChangedProvider.notifier).bump();
    await tester.pumpAndSettle();
    expect(api.lists, 2);
    expect(find.text('Requests (1)'), findsOneWidget);
    // Nothing upcoming, so it lands on Requests and shows the new one.
    expect(find.textContaining('Vasudev Optical'), findsWidgets);
  });
}

/// `action=list`: empty, then one waiting request once [withRequest] is set.
class _ListApi extends ApiClient {
  _ListApi() : super(sessionStorage: SessionStorage());

  int lists = 0;
  bool withRequest = false;

  @override
  Future<ApiResult<Map<String, dynamic>>> get(String path, {Map<String, dynamic>? queryParameters}) async {
    lists++;
    return ApiSuccess({
      'ok': true,
      'upcoming': [],
      'requests': [
        if (withRequest)
          {
            'kind': 'lead',
            'id': 317,
            'when_date': 'Fri, 25 Dec 2026',
            'when_time': '6:00 PM',
            'status': 'awaiting_clinic',
            'clinic_name': 'Vasudev Optical',
            'can_cancel': true,
          },
      ],
      'past': [],
    });
  }
}
