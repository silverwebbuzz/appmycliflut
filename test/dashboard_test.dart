import 'package:eclinicpro_patient/core/theme/app_theme.dart';
import 'package:eclinicpro_patient/features/home/presentation/dashboard_widgets.dart';
import 'package:eclinicpro_patient/features/profile/domain/patient_profile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const half = PatientProfile(
    name: 'Rajveersinh',
    email: 'a@example.com',
    dob: '1990-01-01',
    gender: 'M',
    city: 'Modasa',
  );

  test('progress counts only details that are really filled in', () {
    final p = ProfileProgress.of(half);
    expect((p.done, p.total, p.percent), (4, 7, 57));
    expect(ProfileProgress.of(const PatientProfile(name: 'A')).percent, 0);
  });

  for (final width in [320.0, 360.0, 430.0]) {
    for (final scale in [1.0, 1.5]) {
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        testWidgets('dashboard fits $width wide, text x$scale, ${theme.brightness.name}',
            (tester) async {
          tester.view.physicalSize = Size(width, 900);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(MaterialApp(
            theme: theme,
            home: MediaQuery(
              data: MediaQueryData(
                size: Size(width, 900),
                textScaler: TextScaler.linear(scale),
              ),
              child: Scaffold(
                body: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    DashboardSearch(onTap: () {}),
                    DashboardShortcuts(onProgress: () {}, onRelate: () {}),
                    const DashboardSlides(),
                    DashboardHeading(
                      'Upcoming appointment',
                      actionLabel: 'View all',
                      onAction: () {},
                    ),
                    const DashboardPendingRow(count: 2),
                    const DashboardNoAppointment(),
                    DashboardProgressCard(
                      progress: ProfileProgress.of(half),
                      onTap: () {},
                    ),
                    const DashboardSpecialties(),
                  ],
                ),
              ),
            ),
          ));
          await tester.pump(const Duration(seconds: 7)); // slide moves on
          await tester.pump(const Duration(seconds: 1));
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
