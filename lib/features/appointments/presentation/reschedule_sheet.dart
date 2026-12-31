import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_result.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_ui.dart';
import '../data/appointments_repository.dart';
import '../domain/appointment.dart';
import 'slot_booking_view.dart' show BookingDateChip;

/// Opens the reschedule sheet. Returns the server's message once the visit
/// was moved (or the new time was sent to the clinic), else null.
Future<String?> showRescheduleSheet(BuildContext context, Appointment a) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    // Cover the bottom navigation bar too.
    useRootNavigator: true,
    builder: (_) => RescheduleSheet(appointment: a),
  );
}

/// Pick a new day and time for an upcoming visit.
///
/// Joined clinic: free times come from the clinic's own schedule and the visit
/// moves at once. Clinic not on eClinicPro: the patient asks for a day and
/// time; the clinic must confirm it, and the current visit stays booked.
class RescheduleSheet extends ConsumerStatefulWidget {
  const RescheduleSheet({super.key, required this.appointment});

  final Appointment appointment;

  @override
  ConsumerState<RescheduleSheet> createState() => _RescheduleSheetState();
}

class _RescheduleSheetState extends ConsumerState<RescheduleSheet> {
  RescheduleOptions? _options;
  String? _loadError;
  RescheduleDay? _day;
  List<RescheduleSlot> _slots = const [];
  bool _slotsLoading = false;
  RescheduleSlot? _time;
  bool _busy = false;
  String? _error;

  AppointmentsRepository get _repo => ref.read(appointmentsRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _loadOptions();
  }

  Future<void> _loadOptions() async {
    setState(() => _loadError = null);
    final r = await _repo.rescheduleOptions(widget.appointment);
    if (!mounted) return;
    switch (r) {
      case ApiSuccess(:final value):
        setState(() {
          _options = value;
          _day = value.days.isEmpty ? null : value.days.first;
          _slots = value.usesSlots ? const [] : value.times;
        });
        if (value.usesSlots && _day != null) _loadSlots();
      case ApiFailure():
        setState(() => _loadError = friendlyMessage(r));
    }
  }

  Future<void> _loadSlots() async {
    final day = _day;
    if (day == null) return;
    setState(() {
      _slotsLoading = true;
      _slots = const [];
      _time = null;
      _error = null;
    });
    final r = await _repo.rescheduleSlots(widget.appointment, day.date);
    if (!mounted || day != _day) return;
    setState(() {
      _slotsLoading = false;
      switch (r) {
        case ApiSuccess(:final value):
          _slots = value;
        case ApiFailure():
          _error = friendlyMessage(r);
      }
    });
  }

  Future<void> _submit() async {
    final o = _options;
    final day = _day;
    final time = _time;
    if (o == null || day == null || time == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = o.usesSlots
        ? await _repo.reschedule(widget.appointment, scheduledAt: time.value)
        : await _repo.reschedule(
            widget.appointment,
            preferredDate: day.date,
            preferredTime: time.value,
          );
    if (!mounted) return;
    switch (r) {
      case ApiSuccess(:final value):
        Navigator.of(context).pop(value);
      case ApiFailure():
        setState(() {
          _busy = false;
          _error = friendlyMessage(r);
        });
        // A slot taken meanwhile: show the fresh list.
        if (o.usesSlots && r.error == 'slot_unavailable') _loadSlots();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final a = widget.appointment;
    final o = _options;
    final ready = _loadError == null && o != null && o.days.isNotEmpty;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(child: _body(context, t, text, a, o)),
              // Pinned below the list so it is always in view.
              if (ready)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_error != null) ...[
                        AppNote(_error!, tone: AppTone.err),
                        const SizedBox(height: 12),
                      ],
                      AppPrimaryButton(
                        label: o.usesSlots
                            ? 'Move appointment'
                            : 'Send reschedule request',
                        busy: _busy,
                        onPressed: _time == null || _busy ? null : _submit,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    AppTokens t,
    TextTheme text,
    Appointment a,
    RescheduleOptions? o,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Reschedule appointment', style: text.titleLarge),
          const SizedBox(height: 4),
          Text(
            '${a.title} · now ${a.whenLabel}',
            style: text.bodySmall?.copyWith(color: t.sub),
          ),
          const SizedBox(height: 12),
          if (_loadError != null) ...[
            AppNote(_loadError!, tone: AppTone.err),
            const SizedBox(height: 12),
            AppPrimaryButton(label: 'Try again', onPressed: _loadOptions),
          ] else if (o == null)
            const AppLoadingView(count: 1)
          else if (o.days.isEmpty)
            const AppNote(
              'No new days are open for booking right now. Please call '
              'the clinic to change the time.',
              tone: AppTone.muted,
            )
          else ...[
            if (o.note != null) AppNote(o.note!, tone: AppTone.info),
            const AppSectionLabel('Select new date'),
            SizedBox(
              height: 64,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                itemCount: o.days.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final d = o.days[i];
                  return BookingDateChip(
                    top: d.top,
                    bottom: d.bottom,
                    selected: d == _day,
                    onTap: () {
                      if (d == _day || _busy) return;
                      setState(() {
                        _day = d;
                        if (!o.usesSlots) _time = null;
                      });
                      if (o.usesSlots) _loadSlots();
                    },
                  );
                },
              ),
            ),
            AppSectionLabel(o.usesSlots ? 'Available times' : 'Preferred time'),
            if (_slotsLoading)
              const AppLoadingView(count: 1)
            else if (_slots.isEmpty)
              const AppNote(
                'No free times on this day. Please choose another day.',
                tone: AppTone.muted,
              )
            else
              AppChoiceChips<RescheduleSlot>(
                options: _slots,
                selected: _time,
                boxed: true,
                mono: true,
                columns: 3,
                labelOf: (s) => s.label,
                onSelected: (s) => setState(() {
                  _time = s;
                  _error = null;
                }),
              ),
          ],
        ],
      ),
    );
  }
}
