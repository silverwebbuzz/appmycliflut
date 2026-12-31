import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/files/file_actions.dart';
import '../../../core/network/providers.dart';
import '../../../core/push/push_service.dart';
import '../../../core/storage/session_storage.dart';
import '../../../core/widgets/app_ui.dart';
import '../../auth/data/auth_providers.dart';
import '../../doctors/data/doctor_location.dart';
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
    clearLocalData: () => _clearLocalData(storage),
  );
  ProfileAvatar.evict();
  ref.invalidate(cartControllerProvider);
  ref.invalidate(pointsSummaryProvider);
  if (context.mounted) context.go('/login');
}

Future<void> _clearLocalData(SessionStorage storage) async {
  await clearTemporaryFiles(); // never throws
  await storage.clearAllSession();
}

/// After the server has closed the account (doc 15 §3): its token no longer
/// works, so only this phone is cleared. Takes the container, not a
/// [WidgetRef], so it finishes even if the screen has gone.
Future<void> clearPhoneAfterDeletion(ProviderContainer container) async {
  final storage = container.read(sessionStorageProvider);
  await PushService.instance.signOut(
    api: container.read(apiClientProvider),
    hasServerSession: false,
    serverLogout: () async {},
    clearLocalData: () => _clearLocalData(storage),
  );
  await clearSavedDoctorLocation();
  ProfileAvatar.evict();
  container.invalidate(doctorLocationProvider);
  container.invalidate(cartControllerProvider);
  container.invalidate(pointsSummaryProvider);
}
