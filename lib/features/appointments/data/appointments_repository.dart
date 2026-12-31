import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_result.dart';
import '../../../core/network/providers.dart';
import '../domain/appointment.dart';

final appointmentsRepositoryProvider = Provider<AppointmentsRepository>((ref) {
  return AppointmentsRepository(ref.watch(apiClientProvider));
});

/// Goes up by one each time a booking or request is sent. The Bookings tab
/// and Home stay alive in the tab stack and load once, so they listen to
/// this and reload: otherwise a new booking only shows after a restart.
final bookingsChangedProvider =
    NotifierProvider<BookingsChanged, int>(BookingsChanged.new);

class BookingsChanged extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

/// `appointments.php` (list, cancel, reschedule) and the `home.php` aggregate.
class AppointmentsRepository {
  AppointmentsRepository(this._api);

  final ApiClient _api;

  Future<ApiResult<AppointmentList>> list() async {
    final result = await _api.get(
      '/appointments.php',
      queryParameters: {'action': 'list'},
    );
    return switch (result) {
      ApiSuccess(:final value) => ApiSuccess(AppointmentList.fromJson(value)),
      ApiFailure(:final error, :final statusCode, :final message) => ApiFailure(
        error: error,
        statusCode: statusCode,
        message: message,
      ),
    };
  }

  /// Cancels a visit (`appointment`) or a confirmed request (`lead`).
  /// Returns the server's message.
  Future<ApiResult<String>> cancel(Appointment a) => _message(
    _api.post(
      '/appointments.php',
      queryParameters: {'action': 'cancel'},
      data: {'kind': a.kind, 'id': a.id},
    ),
  );

  /// Days (and for requests, times) the visit can move to.
  Future<ApiResult<RescheduleOptions>> rescheduleOptions(Appointment a) async {
    final result = await _api.get(
      '/appointments.php',
      queryParameters: {
        'action': 'reschedule_options',
        'kind': a.kind,
        'id': a.id,
      },
    );
    return switch (result) {
      ApiSuccess(:final value) => ApiSuccess(RescheduleOptions.fromJson(value)),
      ApiFailure(:final error, :final statusCode, :final message) => ApiFailure(
        error: error,
        statusCode: statusCode,
        message: message,
      ),
    };
  }

  /// Free times on [date] for a visit at a joined clinic.
  Future<ApiResult<List<RescheduleSlot>>> rescheduleSlots(
    Appointment a,
    String date,
  ) async {
    final result = await _api.get(
      '/appointments.php',
      queryParameters: {'action': 'reschedule_slots', 'id': a.id, 'date': date},
    );
    return switch (result) {
      ApiSuccess(:final value) => ApiSuccess(
        RescheduleSlot.listFrom(value['slots']),
      ),
      ApiFailure(:final error, :final statusCode, :final message) => ApiFailure(
        error: error,
        statusCode: statusCode,
        message: message,
      ),
    };
  }

  /// Moves a visit to [scheduledAt], or asks the clinic for a new
  /// [preferredDate] + [preferredTime] (requests). Returns the server's message.
  Future<ApiResult<String>> reschedule(
    Appointment a, {
    String? scheduledAt,
    String? preferredDate,
    String? preferredTime,
  }) => _message(
    _api.post(
      '/appointments.php',
      queryParameters: {'action': 'reschedule'},
      data: {
        'kind': a.kind,
        'id': a.id,
        'scheduled_at': ?scheduledAt,
        'preferred_date': ?preferredDate,
        'preferred_time': ?preferredTime,
      },
    ),
  );

  Future<ApiResult<String>> _message(
    Future<ApiResult<Map<String, dynamic>>> call,
  ) async {
    final result = await call;
    return switch (result) {
      ApiSuccess(:final value) => ApiSuccess(
        value['message']?.toString() ?? 'Done.',
      ),
      ApiFailure(:final error, :final statusCode, :final message) => ApiFailure(
        error: error,
        statusCode: statusCode,
        message: message,
      ),
    };
  }

  Future<ApiResult<HomeSummary>> home() async {
    final result = await _api.get('/home.php');
    return switch (result) {
      ApiSuccess(:final value) => ApiSuccess(HomeSummary.fromJson(value)),
      ApiFailure(:final error, :final statusCode, :final message) => ApiFailure(
        error: error,
        statusCode: statusCode,
        message: message,
      ),
    };
  }
}
