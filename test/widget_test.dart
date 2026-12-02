import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eclinicpro_patient/app.dart';
import 'package:eclinicpro_patient/core/theme/app_assets.dart';

void main() {
  testWidgets('App starts at splash', (WidgetTester tester) async {
    await tester.pumpWidget(EClinicProApp());
    expect(AppAssets.logoOnDark, contains('logo_on_dark'));
    expect(find.textContaining('clinic'), findsOneWidget);

    // The splash waits 1.2 s before checking the session (secure storage,
    // network). Remove the app, then let that timer run out: the splash
    // sees it is no longer mounted and stops, so nothing is left pending.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1300));
  });
}
