import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/push/push_service.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_mode_provider.dart';
import 'features/app_update/presentation/app_update_gate.dart';

class EClinicProApp extends StatelessWidget {
  EClinicProApp({super.key}) {
    PushService.instance.attachRouter(_router);   // tapped notifications open a screen
  }

  final _router = createAppRouter();

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      child: _AppRoot(router: _router),
    );
  }
}

/// Split out so the theme mode can be watched inside the [ProviderScope].
class _AppRoot extends ConsumerWidget {
  const _AppRoot({required this.router});

  final GoRouter router;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'eClinicPro',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider),
      routerConfig: router,
      // Update prompts are checked once the first frame is up, in the
      // background, so they never hold up startup.
      builder: (context, child) =>
          AppUpdateGate(router: router, child: child ?? const SizedBox.shrink()),
    );
  }
}
