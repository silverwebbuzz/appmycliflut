import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/providers.dart';
import '../../../core/push/push_service.dart';
import '../../../core/widgets/app_ui.dart';
import '../../auth/data/auth_providers.dart';
import '../../profile/presentation/profile_avatar.dart';
import '../../shop/data/cart_controller.dart';
import '../../shop/data/points_providers.dart';

/// Confirms, then signs out and opens Login. Shared by Profile & Settings
/// and the Home header.
///
/// Doc 16 §4.5 order: push unregister → deleteToken → server logout → local
/// data + notifications on screen. Each step runs even if one fails.
Future<void> confirmAndLogout(BuildContext context, WidgetRef ref) async {
  final ok = await confirmAction(
    context,
    title: 'Sign out of eClinicPro?',
    message: 'You will need your mobile number to sign back in.',
    confirmLabel: 'Sign out',
  );
  if (!ok) return;

  final storage = ref.read(sessionStorageProvider);
  bool hasSession;
  try {
    hasSession = await storage.hasToken();
  } catch (_) {
    hasSession = false;
  }
  await PushService.instance.signOut(
    api: ref.read(apiClientProvider),
    hasServerSession: hasSession,
    serverLogout: () => ref.read(authRepositoryProvider).logout(),
    clearLocalData: storage.clearAllSession,
  );
  ProfileAvatar.evict();
  ref.invalidate(cartControllerProvider);
  ref.invalidate(pointsSummaryProvider);
  if (context.mounted) context.go('/login');
}
