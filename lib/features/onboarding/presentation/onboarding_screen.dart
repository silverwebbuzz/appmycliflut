import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/storage/session_storage.dart';
import '../../../core/theme/app_assets.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_ui.dart';

/// Onboarding, after the Stitch "Trusted doctors…" screen: logo and Skip,
/// a large rounded illustration card, a pill, a bold headline, three
/// feature tiles, then "Get Started" and "I already have an account".
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _index = 0;

  static const _pages = [
    (
      pill: 'Find care nearby',
      title: 'Find doctors near you',
      body: 'Search by specialty, city, or name and request an appointment.',
      image: AppAssets.onboardingFindDoctors,
    ),
    (
      pill: 'Easy booking',
      title: 'Book in a few taps',
      body: 'Request a visit and the clinic will confirm with you on WhatsApp.',
      image: AppAssets.onboardingBooking,
    ),
    (
      pill: 'Complete care platform',
      title: 'Your health, organized',
      body: 'Keep appointments and care details securely in one place.',
      image: AppAssets.onboardingLocker,
    ),
  ];

  Future<void> _finish() async {
    await SessionStorage().setOnboardingDone();
    if (!mounted) return;
    context.go('/login');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final isLast = _index == _pages.length - 1;

    return Scaffold(
      backgroundColor: t.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 0),
              child: Row(
                children: [
                  Image.asset(
                    t.isDark ? AppAssets.logoOnDark : AppAssets.logo,
                    height: 28,
                    fit: BoxFit.contain,
                  ),
                  const Spacer(),
                  TextButton(onPressed: _finish, child: const Text('Skip')),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (context, i) {
                  final page = _pages[i];
                  return LayoutBuilder(
                    builder: (context, box) => SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: double.infinity,
                            // Shrinks on short phones so the copy still fits.
                            height: (box.maxHeight * 0.42).clamp(160.0, 260.0),
                            decoration: t.cardDecoration.copyWith(
                              borderRadius: BorderRadius.circular(24),
                            ),
                            padding: const EdgeInsets.all(12),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: Image.asset(page.image, fit: BoxFit.contain),
                            ),
                          ),
                          const SizedBox(height: 18),
                          AppStatusPill(page.pill),
                          const SizedBox(height: 10),
                          Text(page.title, style: text.displaySmall),
                          const SizedBox(height: 8),
                          Text(
                            page.body,
                            style: text.bodyLarge?.copyWith(color: t.sub),
                          ),
                          const SizedBox(height: 16),
                          const Row(
                            children: [
                              Expanded(
                                child: _FeatureTile(
                                  glyph: AppGlyph.stethoscope,
                                  label: 'Find doctors',
                                ),
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: _FeatureTile(
                                  glyph: AppGlyph.prescription,
                                  label: 'Digital records',
                                ),
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: _FeatureTile(
                                  glyph: AppGlyph.store,
                                  label: 'Health store',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_pages.length, (i) {
                final active = i == _index;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  height: 6,
                  width: active ? 20 : 6,
                  decoration: BoxDecoration(
                    color: active ? t.brand : t.fieldLine,
                    borderRadius: BorderRadius.circular(6),
                  ),
                );
              }),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppPrimaryButton(
                    label: isLast ? 'Get Started' : 'Next',
                    trailingGlyph: AppGlyph.arrowForward,
                    onPressed: () {
                      if (isLast) {
                        _finish();
                      } else {
                        _controller.nextPage(
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOut,
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _finish,
                    child: Text(
                      'I already have an account',
                      style: TextStyle(color: t.brand),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({required this.glyph, required this.label});

  final AppGlyph glyph;
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Container(
      height: 86,
      decoration: t.cardDecoration,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppIcon(glyph, color: t.brand, size: 24),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: kFontBody,
              fontSize: 12.5,
              height: 1.25,
              fontWeight: FontWeight.w600,
              color: t.ink,
            ),
          ),
        ],
      ),
    );
  }
}
