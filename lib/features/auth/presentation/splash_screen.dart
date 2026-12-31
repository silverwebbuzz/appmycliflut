import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_result.dart';
import '../../../core/network/providers.dart';
import '../../../core/push/push_service.dart';
import '../../../core/theme/app_assets.dart';
import '../../../core/theme/app_colors.dart';
import '../data/auth_providers.dart';

/// Splash: restore session via GET /auth.php?action=me
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  Future<void> _bootstrap() async {
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return; // left the screen (or the test ended) during the wait

    final storage = ref.read(sessionStorageProvider);
    final onboardingDone = await storage.isOnboardingDone();

    // TEST MODE: local phone-only session (no WhatsApp / no API token).
    if (await storage.hasTestSession()) {
      if (!mounted) return;
      context.go('/home');
      return;
    }

    final token = await storage.readToken();

    if (!mounted) return;

    if (token == null || token.isEmpty) {
      context.go(onboardingDone ? '/login' : '/onboarding');
      return;
    }

    final result = await ref.read(authRepositoryProvider).me();
    if (!mounted) return;

    switch (result) {
      case ApiSuccess(:final value):
        if (!mounted) return;
        if (value != null) {
          context.go('/home');
          PushService.instance.openPendingIfAny();   // app was opened from a notification
          PushService.instance.onSignedIn(ref.read(apiClientProvider));
          const devRoute = String.fromEnvironment('DEV_ROUTE'); // TEMP-TEST
          if (devRoute.isNotEmpty) context.push(devRoute); // TEMP-TEST
        } else {
          await storage.clearToken();
          if (!mounted) return;
          context.go(onboardingDone ? '/login' : '/onboarding');
        }
      case ApiFailure(:final error, :final isLoginRequired):
        // Offline or a server problem: still signed in. Home shows what it
        // can and offers a retry.
        if (!isLoginRequired && error != 'account_disabled') {
          context.go('/home');
          PushService.instance.openPendingIfAny();
          PushService.instance.onSignedIn(ref.read(apiClientProvider));
          return;
        }
        await storage.clearToken();
        if (!mounted) return;
        context.go(onboardingDone ? '/login' : '/onboarding');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Scaffold(
      body: DecoratedBox(
        // The Stitch hero gradient, so launch flows into the app's palette.
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: t.heroGradient,
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Same tile and size (512px @4x = 128) as the native launch
              // screen, so the hand-over from native to Flutter is seamless.
              Image.asset(AppAssets.appIconTile, width: 128, height: 128),
              const SizedBox(height: 18),
              Text(
                'Your clinic, in your pocket',
                style: TextStyle(
                  fontFamily: kFontBody,
                  color: t.onBrand.withValues(alpha: 0.85),
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 40),
              SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: t.accent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
