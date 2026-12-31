import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../widgets/app_icon.dart';
import '../widgets/app_ui.dart';

/// "Stay Updated with eClinicPro": shown once per install, the first time a
/// signed-in person opens the app (PushService.askOnFirstOpen). Explains
/// notifications before Android's own prompt.
///
/// Pops `true` for "Enable Notifications", `false` for "Maybe Later".
/// Nothing is asked of the phone here: the caller shows the system prompt.
class PushPermissionScreen extends StatelessWidget {
  const PushPermissionScreen({super.key});

  static const _points = [
    (AppGlyph.calendar, 'Booking confirmations', 'Know as soon as the clinic replies'),
    (AppGlyph.calendarRepeat, 'Changes and cancellations', 'If a time moves or a visit is cancelled'),
    (AppGlyph.clock, 'Reminders', 'A day before and 2 hours before your visit'),
    (AppGlyph.document, 'Prescriptions & reports', 'When a clinic shares one with you'),
  ];

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;

    return PopScope(
      canPop: false, // answer with a button, so "Maybe Later" is recorded
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(false);
      },
      child: Scaffold(
        backgroundColor: t.bg,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight - 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 24),
                    Center(
                      child: Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(
                          color: t.brandSoft,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: AppIcon(AppGlyph.alerts, size: 44, color: t.brand),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Stay Updated with eClinicPro',
                      textAlign: TextAlign.center,
                      style: text.headlineSmall?.copyWith(
                        color: t.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Get instant updates about your appointments, booking '
                      'confirmations, cancellations, prescriptions and '
                      'important health notifications.',
                      textAlign: TextAlign.center,
                      style: text.bodyLarge?.copyWith(color: t.sub, height: 1.4),
                    ),
                    const SizedBox(height: 28),
                    for (final (glyph, title, sub) in _points)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AppIcon(glyph, size: 24, color: t.brand),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    style: text.titleSmall?.copyWith(
                                      color: t.ink,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    sub,
                                    style: text.bodyMedium?.copyWith(color: t.sub),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      "Notifications never show the doctor's or clinic's name. "
                      'You can change this any time in Profile → Settings.',
                      textAlign: TextAlign.center,
                      style: text.bodySmall?.copyWith(color: t.sub),
                    ),
                    const SizedBox(height: 24),
                    AppPrimaryButton(
                      label: 'Enable Notifications',
                      onPressed: () => Navigator.of(context).pop(true),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Maybe Later'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
