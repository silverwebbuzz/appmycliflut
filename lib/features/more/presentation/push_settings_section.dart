import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_result.dart';
import '../../../core/network/providers.dart';
import '../../../core/push/push_service.dart';
import '../../../core/widgets/app_ui.dart';

/// Settings → Notifications (doc 16 §4.9): "Appointments" and "Orders"
/// switches, saved to `push.php?action=settings` for the whole account.
///
/// Hidden while signed out, while push is off server-side, or if the
/// settings can't be loaded. If the phone blocks notifications, a row offers
/// to turn them on (system prompt the first time, then the phone's settings).
/// These switches are only for bookings and orders, never offers.
class PushSettingsSection extends ConsumerStatefulWidget {
  const PushSettingsSection({super.key});

  @override
  ConsumerState<PushSettingsSection> createState() =>
      _PushSettingsSectionState();
}

class _PushSettingsSectionState extends ConsumerState<PushSettingsSection> {
  PushPrefs? _prefs;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final push = PushService.instance;
    if (!await ref.read(sessionStorageProvider).hasToken()) return;
    if (!await push.isAvailable()) return;
    final r = await push.loadSettings(ref.read(apiClientProvider));
    if (!mounted) return;
    if (r case ApiSuccess(:final value)) setState(() => _prefs = value);
  }

  Future<void> _set({bool? appointments, bool? orders}) async {
    final old = _prefs;
    if (old == null) return;
    setState(() {
      _saving = true;
      _prefs = PushPrefs(
        registered: old.registered,
        appointments: appointments ?? old.appointments,
        orders: orders ?? old.orders,
      );
    });
    final r = await PushService.instance.saveSettings(
      ref.read(apiClientProvider),
      appointments: appointments,
      orders: orders,
    );
    if (!mounted) return;
    switch (r) {
      case ApiSuccess(:final value):
        setState(() {
          _saving = false;
          _prefs = value;
        });
      case ApiFailure():
        setState(() {
          _saving = false;
          _prefs = old;
        });
        showAppSnack(context, friendlyMessage(r));
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = _prefs;
    if (prefs == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppSectionLabel('Notifications'),
        ValueListenableBuilder<bool?>(
          valueListenable: PushService.instance.allowed,
          builder: (context, allowed, _) => AppGroup(
            children: [
              if (allowed == false)
                AppGroupRow(
                  label: 'Notifications are off on this phone',
                  sub: 'Turn them on to get booking and order updates',
                  trailing: TextButton(
                    onPressed: PushService.instance.turnOnFromSettings,
                    child: const Text('Turn on'),
                  ),
                ),
              AppGroupRow(
                label: 'Appointments',
                sub: 'Bookings, changes and reminders',
                trailing: Switch.adaptive(
                  value: prefs.appointments,
                  onChanged:
                      _saving ? null : (on) => _set(appointments: on),
                ),
              ),
              AppGroupRow(
                label: 'Orders',
                sub: 'Payment and delivery updates',
                last: true,
                trailing: Switch.adaptive(
                  value: prefs.orders,
                  onChanged: _saving ? null : (on) => _set(orders: on),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
