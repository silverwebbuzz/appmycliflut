import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_result.dart';
import '../../../core/network/providers.dart';
import '../domain/health_tip.dart';

/// `health_tips.php` — reading is public; saved list + save need sign-in.
class HealthTipsRepository {
  HealthTipsRepository(this._api);

  final ApiClient _api;

  Future<ApiResult<HealthTipPage>> list({
    HealthTipType? type,
    String? tag,
    String? q,
    int page = 1,
  }) async {
    final r = await _api.get(
      '/health_tips.php',
      queryParameters: {
        'action': 'list',
        if (type != null) 'type': type.slug,
        if (tag != null && tag.isNotEmpty) 'tag': tag,
        if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
        'page': page,
      },
    );
    return _map(r, HealthTipPage.fromJson);
  }

  Future<ApiResult<HealthTipPage>> saved({int page = 1}) async {
    final r = await _api.get(
      '/health_tips.php',
      queryParameters: {'action': 'saved', 'page': page},
    );
    return _map(r, HealthTipPage.fromJson);
  }

  Future<ApiResult<HealthTip>> detail(String slug) async {
    final r = await _api.get(
      '/health_tips.php',
      queryParameters: {'action': 'detail', 'slug': slug},
    );
    return _map(
      r,
      (v) => HealthTip.fromJson(Map<String, dynamic>.from(v['tip'] as Map)),
    );
  }

  /// Saves or un-saves; returns the new state and the post's save count.
  Future<ApiResult<({bool saved, int count})>> toggleSave(int id) async {
    final r = await _api.post(
      '/health_tips.php',
      queryParameters: {'action': 'toggle_save'},
      data: {'id': id},
    );
    return _map(
      r,
      (v) => (
        saved: v['saved'] == true,
        count: v['count'] is int ? v['count'] as int : 0,
      ),
    );
  }

  ApiResult<T> _map<T>(
    ApiResult<Map<String, dynamic>> r,
    T Function(Map<String, dynamic>) parse,
  ) {
    return switch (r) {
      ApiSuccess(:final value) => ApiSuccess(parse(value)),
      ApiFailure(:final error, :final statusCode, :final message) =>
        ApiFailure(error: error, statusCode: statusCode, message: message),
    };
  }
}

final healthTipsRepositoryProvider = Provider<HealthTipsRepository>((ref) {
  return HealthTipsRepository(ref.watch(apiClientProvider));
});
