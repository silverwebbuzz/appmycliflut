import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_result.dart';
import '../../../core/network/providers.dart';
import '../../../core/push/push_service.dart';
import '../data/appointments_repository.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_ui.dart';
import '../../family/data/family_providers.dart';
import '../../family/domain/family_member.dart';

/// Time-slot booking at a joined clinic: `booking_options` mode "slots".
///
/// Same flow as the website's profile page: pick the clinic's doctor, a day in
/// the clinic's booking window and a free slot, then `book_slot` with the
/// slot's `datetime` sent back unchanged. Only free slots can be chosen; the
/// server still re-checks and answers 409 `cannot_book` if one was taken.
///
/// Laid out after the Stitch Doctor Profile booking section: clinic card,
/// boxed date chips, a three-column slot grid, the family member it is for,
/// and a sticky confirm bar.
class SlotBookingView extends ConsumerStatefulWidget {
  const SlotBookingView({
    super.key,
    required this.doctorId,
    required this.options,
    this.title,
  });

  /// The directory listing id (`doctor_id` in every call).
  final int doctorId;

  /// The `booking_options` payload.
  final Map<String, dynamic> options;
  final String? title;

  @override
  ConsumerState<SlotBookingView> createState() => _SlotBookingViewState();
}

class _ClinicDoctor {
  const _ClinicDoctor(this.id, this.name, this.specialization);
  final int id;
  final String name;
  final String? specialization;
}

class _Day {
  const _Day(this.date, this.weekday, this.day, this.month, this.isToday);
  final String date;
  final String weekday;
  final String day;
  final String month;
  final bool isToday;

  String get label => isToday ? 'Today' : '${_title(weekday)} $day $month';

  String get top => isToday ? 'Today' : _title(weekday);
  String get bottom => '${day.padLeft(2, '0')} $month';

  static String _title(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1).toLowerCase();
}

class _Slot {
  const _Slot(this.datetime, this.label);
  final String datetime;
  final String label;
}

class _SlotBookingViewState extends ConsumerState<SlotBookingView> {
  final _reasonController = TextEditingController();

  late final List<_ClinicDoctor> _doctors;
  late final List<_Day> _days;
  _ClinicDoctor? _doctor;
  _Day? _day;

  bool _slotsLoading = false;
  String? _slotsError;
  bool _inWindow = true;
  List<_Slot> _slots = const [];
  _Slot? _slot;

  List<FamilyMember> _family = const [];
  FamilyMember? _forMember;

  bool _booking = false;
  String? _error;

  /// "Choose a slot" message, shown under the slot grid.
  String? _slotPickError;
  Map<String, dynamic>? _booked;

  /// Ignores answers to an older slots request after the day changed.
  int _slotsRequest = 0;

  @override
  void initState() {
    super.initState();
    final o = widget.options;
    _doctors = (o['doctors'] is List ? o['doctors'] as List : const [])
        .whereType<Map>()
        .where((d) => d['id'] is num)
        .map(
          (d) => _ClinicDoctor(
            (d['id'] as num).toInt(),
            (d['name'] ?? '').toString(),
            d['specialization']?.toString(),
          ),
        )
        .toList();
    _days = (o['days'] is List ? o['days'] as List : const [])
        .whereType<Map>()
        .where((d) => d['date'] != null)
        .map(
          (d) => _Day(
            d['date'].toString(),
            (d['weekday'] ?? '').toString(),
            (d['day'] ?? '').toString(),
            (d['month'] ?? '').toString(),
            d['is_today'] == true,
          ),
        )
        .toList();
    _doctor = _doctors.isNotEmpty ? _doctors.first : null;
    _day = _days.isNotEmpty ? _days.first : null;
    _loadSlots();
    if (o['family_booking'] == true) _loadFamily();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _loadFamily() async {
    final r = await ref.read(familyRepositoryProvider).list();
    if (!mounted) return;
    if (r case ApiSuccess(:final value)) {
      setState(() {
        _family = value.members;
        _forMember =
            _family.where((m) => m.isSelf).firstOrNull ??
            (_family.isNotEmpty ? _family.first : null);
      });
    }
  }

  Future<void> _loadSlots() async {
    final doctor = _doctor;
    final day = _day;
    if (doctor == null || day == null) return;
    final request = ++_slotsRequest;
    setState(() {
      _slotsLoading = true;
      _slotsError = null;
      _slot = null;
    });
    final result = await ref
        .read(apiClientProvider)
        .get(
          '/appointments.php',
          queryParameters: {
            'action': 'slots',
            'doctor_id': widget.doctorId,
            'clinic_doctor_id': doctor.id,
            'date': day.date,
          },
        );
    if (!mounted || request != _slotsRequest) return;
    switch (result) {
      case ApiSuccess(:final value):
        final raw = value['slots'] is List ? value['slots'] as List : const [];
        setState(() {
          _slotsLoading = false;
          _inWindow = value['in_window'] != false;
          _slots = raw
              .whereType<Map>()
              .where((s) => s['available'] == true && s['datetime'] != null)
              .map(
                (s) => _Slot(
                  s['datetime'].toString(),
                  (s['label'] ?? s['datetime']).toString(),
                ),
              )
              .toList();
        });
      case ApiFailure():
        setState(() {
          _slotsLoading = false;
          _slots = const [];
          _slotsError = friendlyMessage(result);
        });
    }
  }

  Future<void> _book() async {
    final doctor = _doctor;
    final slot = _slot;
    if (doctor == null || slot == null) {
      setState(() {
        _slotPickError = 'Please choose a time slot.';
        _error = null;
      });
      return;
    }
    setState(() {
      _booking = true;
      _error = null;
      _slotPickError = null;
    });
    final member = _forMember;
    final result = await ref
        .read(apiClientProvider)
        .post(
          '/appointments.php',
          queryParameters: {'action': 'book_slot'},
          data: {
            'doctor_id': widget.doctorId,
            'clinic_doctor_id': doctor.id,
            'scheduled_at': slot.datetime,
            'reason': _reasonController.text.trim(),
            // The account holder is booked by default; only send a member id
            // when booking for someone else.
            if (member != null && !member.isSelf) 'family_member_id': member.id,
          },
        );
    if (!mounted) return;
    setState(() => _booking = false);
    switch (result) {
      case ApiSuccess(:final value):
        setState(() => _booked = value);
        ref.read(bookingsChangedProvider.notifier).bump();
        PushService.instance.askAfterFirstAction(PushAsk.booking);
      case ApiFailure(:final error, :final message, :final isLoginRequired):
        if (error == 'invalid_slot') {
          setState(() => _slotPickError = 'Please choose a time slot.');
          return;
        }
        if (isLoginRequired) {
          setState(() => _error = 'Please sign in again to book.');
          return;
        }
        setState(
          () => _error = switch (error) {
            'cannot_book' => message ?? 'That slot is no longer available.',
            'too_many_requests' => 'Too many bookings. Please try again later.',
            _ => message ?? friendlyMessage(result),
          },
        );
        // A taken slot: show what is still free.
        if (error == 'cannot_book') _loadSlots();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_booked != null) return _success(context);

    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final clinic = widget.options['clinic'] is Map
        ? widget.options['clinic'] as Map
        : const {};
    final clinicName = (clinic['name'] ?? widget.title ?? '').toString();
    final address = clinic['address']?.toString();
    final open = _doctors.isNotEmpty && _days.isNotEmpty;

    return AppSubPage(
      title: 'Book Appointment',
      bottomBar: open
          ? AppPrimaryButton(
              label: _slot == null
                  ? 'Choose a time'
                  : 'Confirm Booking · ${_slot!.label}',
              busy: _booking,
              onPressed: _slot == null ? null : _book,
            )
          : null,
      children: [
        if (clinicName.isNotEmpty)
          AppCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppIcon(AppGlyph.pin, color: t.brand, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(clinicName, style: text.titleSmall),
                      if (address != null && address.trim().isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(address, style: text.bodySmall),
                      ],
                      if (_doctors.length == 1 &&
                          _doctors.first.name.trim() != clinicName.trim()) ...[
                        const SizedBox(height: 6),
                        Text(
                          'With ${_doctors.first.name}',
                          style: text.bodyMedium?.copyWith(color: t.brand),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (!open) ...[
          const SizedBox(height: 16),
          const AppNote(
            'Online booking is not open at this clinic right now. Please call the clinic to book.',
          ),
        ] else ...[
          if (_doctors.length > 1) ...[
            const AppSectionLabel('Doctor'),
            AppChoiceChips<_ClinicDoctor>(
              options: _doctors,
              selected: _doctor,
              labelOf: (d) => d.name,
              onSelected: (d) {
                if (d == null || d == _doctor) return;
                setState(() => _doctor = d);
                _loadSlots();
              },
            ),
          ],
          const AppSectionLabel('Select date'),
          SizedBox(
            height: 64,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: _days.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final d = _days[i];
                return BookingDateChip(
                  top: d.top,
                  bottom: d.bottom,
                  selected: d == _day,
                  onTap: () {
                    if (d == _day) return;
                    setState(() => _day = d);
                    _loadSlots();
                  },
                );
              },
            ),
          ),
          const AppSectionLabel('Available slots', required: true),
          _slotsSection(context),
          AppFieldError(_slotPickError),
          if (_family.length > 1) ...[
            const AppSectionLabel('Booking for'),
            AppChoiceChips<FamilyMember>(
              options: _family,
              selected: _forMember,
              labelOf: (m) => m.isSelf ? 'Myself' : m.name,
              onSelected: (m) {
                if (m != null) setState(() => _forMember = m);
              },
            ),
          ],
          const AppFieldLabel('Reason for visit (optional)', top: 22),
          TextField(
            controller: _reasonController,
            maxLines: 3,
            maxLength: 500,
            decoration: const InputDecoration(
              hintText: 'e.g. Tooth pain since 2 days',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            AppNote(_error!, tone: AppTone.err),
          ],
        ],
      ],
    );
  }

  Widget _slotsSection(BuildContext context) {
    if (_slotsLoading) {
      return const AppLoadingView(
        label: 'Loading doctor availability…',
        count: 1,
      );
    }
    if (_slotsError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppNote(_slotsError!, tone: AppTone.err),
          const SizedBox(height: 8),
          AppSoftButton(label: 'Try again', onTap: _loadSlots),
        ],
      );
    }
    if (!_inWindow) {
      return const AppNote(
        'This day is outside the clinic’s online booking window. Please choose another day.',
      );
    }
    if (_slots.isEmpty) {
      return const AppNote(
        'No free slots on this day. Please choose another day.',
        tone: AppTone.muted,
      );
    }
    return AppChoiceChips<_Slot>(
      options: _slots,
      selected: _slot,
      boxed: true,
      mono: true,
      columns: 3,
      labelOf: (s) => s.label,
      onSelected: (s) => setState(() {
        _slot = s;
        _error = null;
        _slotPickError = null;
      }),
    );
  }

  Widget _success(BuildContext context) {
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final a = _booked!['appointment'] is Map
        ? _booked!['appointment'] as Map
        : const {};
    final when = a['when_label']?.toString();
    final message =
        (_booked!['message'] ??
                'Your booking request has been sent to the clinic.')
            .toString();
    final who = [a['doctor_name'], a['clinic_name']]
        .whereType<Object>()
        .map((e) => e.toString())
        .where((e) => e.trim().isNotEmpty)
        // A solo doctor's clinic often has the doctor's name.
        .toSet()
        .join(' • ');

    return BookingDoneView(
      title: 'Booking sent',
      message: message,
      details: [
        if (who.isNotEmpty) ('Doctor', who, false),
        if (when != null) ('Date & time', when, true),
        if (_forMember != null && !_forMember!.isSelf)
          ('Patient', _forMember!.name, false),
      ],
      t: t,
      text: text,
    );
  }
}

/// Two-line boxed date chip ("Fri" / "05 Dec").
/// A day button (weekday over date), shared with the reschedule sheet.
class BookingDateChip extends StatelessWidget {
  const BookingDateChip({
    super.key,
    required this.top,
    required this.bottom,
    required this.selected,
    required this.onTap,
  });

  final String top;
  final String bottom;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final fg = selected ? t.onAccent : t.ink;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.md),
        child: Ink(
          width: 78,
          decoration: BoxDecoration(
            color: selected ? t.brand : t.card,
            borderRadius: BorderRadius.circular(AppRadii.md),
            border: Border.all(color: selected ? t.brand : t.fieldLine),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                top,
                style: TextStyle(
                  fontFamily: kFontBody,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
              const SizedBox(height: 2),
              Text(bottom, style: AppText.mono(size: 12.5, color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Booking confirmation shared by slot and request bookings: success badge,
/// a summary card, and the "View appointments / Back to home" actions.
class BookingDoneView extends StatelessWidget {
  const BookingDoneView({
    super.key,
    required this.title,
    required this.message,
    required this.details,
    required this.t,
    required this.text,
  });

  final String title;
  final String message;

  /// (label, value, mono).
  final List<(String, String, bool)> details;
  final AppTokens t;
  final TextTheme text;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: t.bg,
      appBar: const AppHeaderBar(title: 'Appointment'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppCard(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 18),
            child: Column(
              children: [
                const AppIconTile(
                  AppGlyph.taskAlt,
                  tone: AppTone.ok,
                  size: 64,
                  circle: true,
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: text.headlineMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: text.bodyMedium?.copyWith(color: t.sub),
                ),
                if (details.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    decoration: t.insetDecoration,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final (i, (label, value, mono))
                            in details.indexed) ...[
                          if (i > 0) const SizedBox(height: 10),
                          Text(label, style: text.bodySmall),
                          const SizedBox(height: 2),
                          Text(
                            value,
                            style: mono
                                ? AppText.mono(
                                    size: 14,
                                    weight: FontWeight.w600,
                                    color: t.ink,
                                  )
                                : text.titleSmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppPrimaryButton(
            label: 'View appointments',
            onPressed: () => context.go('/appointments'),
          ),
          const SizedBox(height: 10),
          AppSoftButton(
            label: 'Back to home',
            onTap: () => context.go('/home'),
          ),
        ],
      ),
    );
  }
}
