import 'package:eclinicpro_patient/core/theme/app_theme.dart';
import 'package:eclinicpro_patient/core/theme/app_colors.dart';
import 'package:eclinicpro_patient/core/widgets/app_ui.dart';
import 'package:eclinicpro_patient/features/auth/presentation/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child) => MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

/// The " *" span inside a label, if any.
TextSpan? _star(WidgetTester tester, String label) {
  final rich = tester.widget<Text>(find.byWidgetPredicate(
    (w) => w is Text && w.textSpan?.toPlainText().startsWith(label) == true,
  ));
  final kids = (rich.textSpan! as TextSpan).children ?? const [];
  for (final k in kids) {
    if (k is TextSpan && k.text == ' *') return k;
  }
  return null;
}

void main() {
  final red = AppTheme.light.extension<AppTokens>()!.red;

  testWidgets('required label shows a red star, optional does not',
      (tester) async {
    await tester.pumpWidget(_wrap(const Column(children: [
      AppFieldLabel('Full name', required: true),
      AppFieldLabel('Area · optional'),
    ])));
    final star = _star(tester, 'Full name');
    expect(star, isNotNull);
    expect(star!.style?.color, red);
    expect(_star(tester, 'Area · optional'), isNull);
  });

  testWidgets('section heading can be required', (tester) async {
    await tester.pumpWidget(_wrap(const Column(children: [
      AppSectionLabel('Delivery address', required: true),
      AppSectionLabel('Bill summary'),
    ])));
    expect(_star(tester, 'Delivery address'), isNotNull);
    expect(_star(tester, 'Bill summary'), isNull);
  });

  testWidgets('field error sits right under its own field', (tester) async {
    final a = TextEditingController();
    final b = TextEditingController();
    await tester.pumpWidget(_wrap(Column(children: [
      AppLabeledField(
        label: 'City',
        controller: a,
        required: true,
        error: 'Please enter the city.',
      ),
      AppLabeledField(label: 'Landmark · optional', controller: b),
    ])));
    final msg = find.text('Please enter the city.');
    expect(msg, findsOneWidget);
    expect(tester.widget<Text>(msg).style?.color, red);

    final cityBox = tester.getRect(find.byType(TextField).first);
    final landmarkBox = tester.getRect(find.byType(TextField).last);
    final msgBox = tester.getRect(msg);
    expect(msgBox.top, greaterThan(cityBox.bottom), reason: 'below City');
    expect(msgBox.bottom, lessThan(landmarkBox.top), reason: 'above the next field');

    // Red border while the error shows.
    final deco = tester.widget<TextField>(find.byType(TextField).first).decoration!;
    expect((deco.enabledBorder as OutlineInputBorder?)?.borderSide.color, red);
  });

  testWidgets('no error means nothing extra is drawn', (tester) async {
    await tester.pumpWidget(_wrap(const AppFieldError(null)));
    expect(find.byIcon(Icons.error_outline), findsNothing);
  });

  testWidgets('sign-in: empty number shows the error under the field and '
      'typing clears it', (tester) async {
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(theme: AppTheme.light, home: const LoginScreen()),
    ));
    await tester.pumpAndSettle();
    expect(_star(tester, 'Mobile number'), isNotNull);

    final button = find.text('Continue with OTP');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();

    final msg = find.text('Please enter your mobile number.');
    expect(msg, findsOneWidget);
    expect(
      tester.getRect(msg).top,
      greaterThan(tester.getRect(find.byType(TextField)).bottom),
    );

    await tester.enterText(find.byType(TextField), '98765');
    await tester.pumpAndSettle();
    expect(msg, findsNothing);

    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Enter all 10 digits of your mobile number.'), findsOneWidget);
  });
}
