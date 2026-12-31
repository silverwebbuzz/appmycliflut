import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_result.dart';
import '../../../core/network/providers.dart';
import '../../../core/push/push_service.dart';
import '../../../core/widgets/app_ui.dart';

/// Settings → Notifications (doc 16 §4.9).
///
/// First row: what the phone itself allows, with a way to change it (the
/// system prompt if it was never shown, otherwise the phone's settings).
/// Then one switch per [PushCategory], saved to `push.php?action=settings`
/// for the whole account.
///
/// Hidden while signed out, while push is off server-side, or if the
/// settings can't be loaded. These switches are only for bookings, records
/// and orders, never offers.
class PushSettingsSection extends ConsumerStatefulWidget {
  const PushSettingsSection({super.key});

  @override
  ConsumerState<PushSettingsSection> createState() =>
      _PushSettingsSectionState();
}

class _PushSettingsSectionState extends ConsumerState<PushSettingsSection> {
  PushPrefs? _prefs;
  bool _saving = false;
  bool _promptShown = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final push = PushService.instance;
    if (!await ref.read(sessionStorageProvider).hasToken()) return;
    if (!await push.isAvailable()) return;
    final shown = await push.systemPromptShown();
    final r = await push.loadSettings(ref.read(apiClientProvider));
    if (!mounted) return;
    if (r case ApiSuccess(:final value)) {
      setState(() {
        _prefs = value;
        _promptShown = shown;
      });
    }
  }

  Future<void> _set(PushCategory c, bool on) async {
    final old = _prefs;
    if (old == null) return;
    setState(() {
      _saving = true;
      _prefs = old.copyWith(c, on);
    });
    final r = await PushService.instance
        .saveSettings(ref.read(apiClientProvider), {c: on});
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

  Future<void> _turnOn() async {
    await PushService.instance.turnOnFromSettings();
    final shown = await PushService.instance.systemPromptShown();
    if (mounted) setState(() => _promptShown = shown);
  }

  @override
  Widget build(BuildContext context) {
    final prefs = _prefs;
    if (prefs == null) return const SizedBox.shrink();
    final push = PushService.instance;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppSectionLabel('Notifications'),
        ValueListenableBuilder<bool?>(
          valueListenable: push.allowed,
          builder: (context, allowed, _) => AppGroup(
            children: [
              if (allowed == true)
                AppGroupRow(
                  label: 'Allowed on this phone',
                  sub: 'Change sound, pop-ups or turn them off in the phone’s settings',
                  trailing: TextButton(
                    onPressed: push.openPhoneSettings,
                    child: const Text('Phone settings'),
                  ),
                )
              else
                AppGroupRow(
                  label: 'Off on this phone',
                  sub: _promptShown
                      ? 'Turned off in the phone’s settings. Turn them on there to get updates.'
                      : 'Turn them on to get booking, record and order updates',
                  trailing: TextButton(
                    onPressed: _turnOn,
                    child: Text(_promptShown ? 'Phone settings' : 'Turn on'),
                  ),
                ),
              for (final c in PushCategory.values)
                AppGroupRow(
                  label: c.label,
                  sub: c.sub,
                  last: c == PushCategory.values.last,
                  trailing: Switch.adaptive(
                    value: prefs[c],
                    onChanged: _saving ? null : (on) => _set(c, on),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
