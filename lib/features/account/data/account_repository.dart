import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_result.dart';
import '../../../core/network/providers.dart';

/// Account deletion: `account.php?action=delete_*` (doc 15 §3).
class AccountRepository {
  AccountRepository(this._api);

  final ApiClient _api;

  /// What is deleted and kept, and what to know first.
  Future<ApiResult<DeleteInfo>> deleteInfo() async => _map(
        await _api.get('/account.php', queryParameters: {'action': 'delete_info'}),
        DeleteInfo.fromJson,
      );

  /// Sends a WhatsApp code to the account's own number.
  Future<ApiResult<void>> sendDeleteCode() async => _map(
        await _api.post('/account.php',
            queryParameters: {'action': 'delete_send_otp'}),
        (_) {},
      );

  /// Closes the account at once; the session token stops working. Returns the
  /// server's message, which says when the data is erased.
  Future<ApiResult<String>> confirmDelete({
    required String code,
    String? reason,
  }) async =>
      _map(
        await _api.post(
          '/account.php',
          queryParameters: {'action': 'delete_confirm'},
          data: {
            'code': code,
            if (reason != null && reason.isNotEmpty) 'reason': reason,
          },
        ),
        (j) => (j['message'] ?? 'Your account is closed.').toString(),
      );

  static ApiResult<T> _map<T>(
    ApiResult<Map<String, dynamic>> r,
    T Function(Map<String, dynamic>) parse,
  ) =>
      switch (r) {
        ApiSuccess(:final value) => ApiSuccess(parse(value)),
        ApiFailure(:final error, :final statusCode, :final message) =>
          ApiFailure(error: error, statusCode: statusCode, message: message),
      };
}

class DeleteInfo {
  const DeleteInfo({
    required this.waitDays,
    required this.deleted,
    required this.kept,
    required this.warnings,
    required this.phone,
  });

  factory DeleteInfo.fromJson(Map<String, dynamic> j) {
    List<String> lines(Object? v) =>
        v is List ? [for (final e in v) e.toString()] : const [];
    return DeleteInfo(
      waitDays: int.tryParse('${j['wait_days']}') ?? 0,
      deleted: lines(j['deleted']),
      kept: lines(j['kept']),
      warnings: lines(j['warnings']),
      phone: (j['phone'] ?? '').toString(),
    );
  }

  final int waitDays;
  final List<String> deleted;
  final List<String> kept;
  final List<String> warnings;

  /// Masked by the server, e.g. "+91 ••••••0029".
  final String phone;
}

final accountRepositoryProvider = Provider<AccountRepository>(
  (ref) => AccountRepository(ref.watch(apiClientProvider)),
);
