import 'package:flutter/foundation.dart';

/// One step of signing out. Returns normally or throws; either way the next
/// step still runs.
typedef SignOutStep = Future<void> Function();

/// The logout order from doc 16 §4.5:
///
///   1. `push.php?action=unregister`  (needs the session, so it goes first)
///   2. `FirebaseMessaging.deleteToken()`
///   3. `auth.php?action=logout`
///   4. clear local data
///   5. remove notifications still on screen
///
/// Every step runs even if an earlier one fails, so the person always ends up
/// signed out on this phone. Steps that don't apply (no server session) are
/// passed as null and skipped.
class SignOutSequence {
  const SignOutSequence({
    this.unregisterPush,
    required this.deleteFcmToken,
    this.serverLogout,
    required this.clearLocalData,
    required this.clearShownNotifications,
  });

  final SignOutStep? unregisterPush;
  final SignOutStep deleteFcmToken;
  final SignOutStep? serverLogout;
  final SignOutStep clearLocalData;
  final SignOutStep clearShownNotifications;

  /// Runs the steps in order and returns the names of any that failed.
  Future<List<String>> run() async {
    final failed = <String>[];
    final steps = <(String, SignOutStep?)>[
      ('unregister_push', unregisterPush),
      ('delete_fcm_token', deleteFcmToken),
      ('server_logout', serverLogout),
      ('clear_local_data', clearLocalData),
      ('clear_notifications', clearShownNotifications),
    ];
    for (final (name, step) in steps) {
      if (step == null) continue;
      try {
        await step();
      } catch (e) {
        failed.add(name);
        // The error only: never the token or anything from the account.
        debugPrint('[sign-out] $name failed: ${e.runtimeType}');
      }
    }
    return failed;
  }
}
