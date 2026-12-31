import 'package:eclinicpro_patient/core/push/push_permission_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _tapText(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
}

/// Opens the screen the way PushService does and returns what it popped.
Future<bool?> _open(WidgetTester tester, Future<void> Function() act) async {
  bool? result;
  var done = false;
  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => TextButton(
        onPressed: () async {
          result = await Navigator.of(context).push<bool>(MaterialPageRoute(
            fullscreenDialog: true,
            builder: (_) => const PushPermissionScreen(),
          ));
          done = true;
        },
        child: const Text('open'),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  await act();
  await tester.pumpAndSettle();
  expect(done, isTrue, reason: 'the screen closed');
  return result;
}

void main() {
  testWidgets('shows the explanation and both choices', (tester) async {
    await _open(tester, () async {
      expect(find.text('Stay Updated with eClinicPro'), findsOneWidget);
      expect(find.textContaining('booking confirmations, cancellations, prescriptions'), findsOneWidget);
      expect(find.text('Enable Notifications'), findsOneWidget);
      expect(find.text('Maybe Later'), findsOneWidget);
      await _tapText(tester, 'Maybe Later');
    });
  });

  testWidgets('Enable Notifications answers yes', (tester) async {
    final r = await _open(tester, () => _tapText(tester, 'Enable Notifications'));
    expect(r, isTrue);
  });

  testWidgets('Maybe Later answers no', (tester) async {
    final r = await _open(tester, () => _tapText(tester, 'Maybe Later'));
    expect(r, isFalse);
  });

  testWidgets('the back button counts as Maybe Later', (tester) async {
    final r = await _open(tester, () async {
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      await nav.maybePop();
    });
    expect(r, isFalse);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _open(tester, () async {
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Maybe Later'));
      await tester.pumpAndSettle();
      await _tapText(tester, 'Maybe Later');
    });
  });
}
