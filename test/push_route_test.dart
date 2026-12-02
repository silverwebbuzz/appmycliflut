import 'package:eclinicpro_patient/core/push/push_service.dart';
import 'package:eclinicpro_patient/core/push/sign_out.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('notification types open the right screen', () {
    expect(PushService.routeFor({'type': 'appointment_reminder', 'appointment_id': '5'}), '/appointments');
    expect(PushService.routeFor({'type': 'request_confirmed', 'request_id': '9'}), '/appointments');
    expect(PushService.routeFor({'type': 'order_shipped', 'order_no': 'ECS-1234'}), '/shop/orders/ECS-1234');
    expect(PushService.routeFor({'type': 'order_paid', 'order_no': '../../evil'}), '/shop/orders');
    // Never a URL from the data, whatever it holds.
    expect(PushService.routeFor({'type': 'order_paid', 'order_no': 'https://evil.example'}), '/shop/orders');
    expect(PushService.routeFor({'type': 'test'}), '/home');
    expect(PushService.routeFor({'type': 'something_new', 'url': 'https://x'}), '/home');
    expect(PushService.routeFor({}), '/home');
  });

  group('channel mapping (§4.7)', () {
    test('order_* goes to orders', () {
      for (final t in [
        'order_paid', 'order_expired', 'order_shipped', 'order_out_for_delivery',
        'order_delivered', 'order_refund', 'order_return_approved',
        'order_return_rejected', 'order_return_refunded',
      ]) {
        expect(PushService.channelIdFor(t), 'orders', reason: t);
      }
    });

    test('everything else goes to appointments', () {
      for (final t in [
        'appointment_booked', 'appointment_moved', 'appointment_cancelled',
        'appointment_reminder', 'request_confirmed', 'request_reminder',
        'test', 'unknown_type', '', null,
      ]) {
        expect(PushService.channelIdFor(t), 'appointments', reason: '$t');
      }
    });

    test('channel ids are exactly the server ids', () {
      expect(PushService.channelAppointments, 'appointments');
      expect(PushService.channelOrders, 'orders');
    });
  });

  group('logout order (§4.5)', () {
    SignOutSequence seq(List<String> log, {Set<String> fail = const {}, bool session = true}) {
      SignOutStep step(String name) => () async {
            log.add(name);
            if (fail.contains(name)) throw Exception(name);
          };
      return SignOutSequence(
        unregisterPush: session ? step('unregister') : null,
        deleteFcmToken: step('deleteToken'),
        serverLogout: session ? step('logout') : null,
        clearLocalData: step('clearData'),
        clearShownNotifications: step('clearNotifications'),
      );
    }

    test('runs in the documented order', () async {
      final log = <String>[];
      expect(await seq(log).run(), isEmpty);
      expect(log, ['unregister', 'deleteToken', 'logout', 'clearData', 'clearNotifications']);
    });

    test('finishes even when steps fail', () async {
      final log = <String>[];
      final failed = await seq(log, fail: {'unregister', 'logout'}).run();
      expect(log, ['unregister', 'deleteToken', 'logout', 'clearData', 'clearNotifications']);
      expect(failed, ['unregister_push', 'server_logout']);
    });

    test('every step failing still runs every step', () async {
      final log = <String>[];
      final all = {'unregister', 'deleteToken', 'logout', 'clearData', 'clearNotifications'};
      final failed = await seq(log, fail: all).run();
      expect(log, hasLength(5));
      expect(failed, hasLength(5));
    });

    test('without a server session, the server calls are skipped', () async {
      final log = <String>[];
      await seq(log, session: false).run();
      expect(log, ['deleteToken', 'clearData', 'clearNotifications']);
    });
  });
}
