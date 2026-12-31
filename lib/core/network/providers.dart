import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../files/file_actions.dart';
import '../network/api_client.dart';
import '../push/push_service.dart';
import '../storage/session_storage.dart';

final sessionStorageProvider = Provider<SessionStorage>((ref) {
  return SessionStorage();
});

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(
    sessionStorage: ref.watch(sessionStorageProvider),
    // Doc 16 §4.5: after a 401, drop this phone's push token and clear
    // notifications still on screen. Medical files on the phone go too.
    onUnauthorized: () {
      PushService.instance.onSessionEnded();
      clearTemporaryFiles();
    },
  );
});
