import 'dart:io';

import 'package:eclinicpro_patient/core/files/file_actions.dart';
import 'package:eclinicpro_patient/core/network/api_result.dart';
import 'package:eclinicpro_patient/core/network/providers.dart';
import 'package:eclinicpro_patient/core/storage/session_storage.dart';
import 'package:eclinicpro_patient/core/theme/app_theme.dart';
import 'package:eclinicpro_patient/features/account/data/account_repository.dart';
import 'package:eclinicpro_patient/features/account/presentation/delete_account_screen.dart';
import 'package:eclinicpro_patient/features/auth/data/auth_providers.dart';
import 'package:eclinicpro_patient/features/auth/data/auth_repository.dart';
import 'package:eclinicpro_patient/features/auth/domain/patient.dart';
import 'package:eclinicpro_patient/features/auth/presentation/login_screen.dart';
import 'package:eclinicpro_patient/features/auth/presentation/splash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Storage extends SessionStorage {
  String? token = 'tok';
  @override
  Future<String?> readToken() async => token;
  @override
  Future<void> clearToken() async => token = null;
  @override
  Future<String?> readCartToken() async => null;
  @override
  Future<void> clearCartToken() async {}
}

class _Account implements AccountRepository {
  ApiResult<String> confirm = const ApiSuccess('Closed until 14 Jan.');
  int sent = 0;
  final codes = <String>[];

  @override
  Future<ApiResult<DeleteInfo>> deleteInfo() async =>
      ApiSuccess(DeleteInfo.fromJson({
        'wait_days': 14,
        'deleted': ['Your profile'],
        'kept': ['Invoices'],
        'warnings': ['Points will be lost.'],
        'phone': '+91 ••••••0029',
      }));
  @override
  Future<ApiResult<void>> sendDeleteCode() async {
    sent++;
    return const ApiSuccess(null);
  }

  @override
  Future<ApiResult<String>> confirmDelete({
    required String code,
    String? reason,
  }) async {
    codes.add(code);
    return confirm;
  }
}

class _Auth implements AuthRepository {
  _Auth(this.result);
  final ApiResult<Patient?> result;
  @override
  Future<ApiResult<Patient?>> me() async => result;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Future<void> _pump(
  WidgetTester tester,
  Widget screen,
  _Storage storage, {
  _Account? account,
  _Auth? auth,
}) async {
  tester.view.physicalSize = const Size(360, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, _) => screen),
    GoRoute(path: '/login', builder: (_, _) => const Text('LOGIN')),
    GoRoute(path: '/home', builder: (_, _) => const Text('HOME')),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      sessionStorageProvider.overrideWithValue(storage),
      if (account != null) accountRepositoryProvider.overrideWithValue(account),
      if (auth != null) authRepositoryProvider.overrideWithValue(auth),
    ],
    child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
  ));
}

Future<void> _enterCodeAndConfirm(WidgetTester tester) async {
  await tester.tap(find.text('Send code on WhatsApp'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('delete_code')), '123456');
  await tester.tap(find.text('Delete my account'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Delete account').last);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({
        'ecp_onboarding_done': true,
        'ecp_doctors_city_gps': '{}',
      }));

  testWidgets('delete: shows everything, closes, clears the phone, then Login',
      (tester) async {
    final storage = _Storage();
    final account = _Account();
    await _pump(tester, const DeleteAccountScreen(), storage, account: account);
    await tester.pumpAndSettle();
    for (final s in ['Your profile', 'Invoices', 'Points will be lost.']) {
      expect(find.textContaining(s), findsOneWidget);
    }
    expect(find.textContaining('14 days'), findsOneWidget);

    await _enterCodeAndConfirm(tester);
    expect(account.sent, 1);
    expect(account.codes, ['123456']);
    expect(find.text('Closed until 14 Jan.'), findsOneWidget);
    expect(storage.token, isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('ecp_doctors_city_gps'), isFalse);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('LOGIN'), findsOneWidget);
  });

  testWidgets('delete: a wrong code keeps the person signed in', (tester) async {
    final storage = _Storage();
    final account = _Account()
      ..confirm = const ApiFailure(error: 'invalid_code', statusCode: 400);
    await _pump(tester, const DeleteAccountScreen(), storage, account: account);
    await tester.pumpAndSettle();
    await _enterCodeAndConfirm(tester);
    expect(find.textContaining('code is incorrect'), findsOneWidget);
    expect(storage.token, 'tok');
  });

  for (final (error, status, screen, kept) in [
    ('network_error', null, 'HOME', true),
    ('server_error', 500, 'HOME', true),
    ('login_required', 401, 'LOGIN', false),
    ('account_disabled', 403, 'LOGIN', false),
  ]) {
    testWidgets('splash: $error opens $screen', (tester) async {
      final storage = _Storage();
      await _pump(
        tester,
        const SplashScreen(),
        storage,
        auth: _Auth(ApiFailure(error: error, statusCode: status)),
      );
      await tester.pump(const Duration(milliseconds: 1300));
      await tester.pumpAndSettle();
      expect(find.text(screen), findsOneWidget);
      expect(storage.token != null, kept);
    });
  }

  testWidgets('login links to the terms and the privacy policy', (tester) async {
    await _pump(tester, const LoginScreen(), _Storage());
    await tester.pumpAndSettle();
    expect(find.text('Terms of use'), findsOneWidget);
    expect(find.text('Privacy policy'), findsOneWidget);
  });

  test('clearing removes medical files but not the web view folder', () async {
    final dir = await Directory.systemTemp.createTemp('ecp_clear_test');
    addTearDown(() => dir.delete(recursive: true));
    await File('${dir.path}/lab-1.pdf').writeAsString('x');
    await File('${dir.path}/picked/a.jpg').create(recursive: true);
    await File('${dir.path}/WebView/x').create(recursive: true);
    await clearFilesIn(dir);
    final left = dir.listSync().map((e) => e.path.split('/').last);
    expect(left, ['WebView']);
  });
}
