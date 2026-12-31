import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/format/format.dart';
import '../../../core/network/api_result.dart';
import '../../../core/network/providers.dart';
import '../../../core/push/push_service.dart';
import '../data/appointments_repository.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_ui.dart';
import '../../doctors/domain/doctor.dart';
import '../../doctors/presentation/widgets/doctor_card.dart';
import 'slot_booking_view.dart';

/// Request appointment (lead flow) — matches website book behaviour.
///
/// Laid out after the Stitch "Booking Summary": the doctor card with a
/// tinted "Date & Time · Visit type" panel, the preferred day and time, an
/// optional reason, and a sticky send bar.
class BookAppointmentScreen extends ConsumerStatefulWidget {
  const BookAppointmentScreen({super.key, required this.doctorId, this.doctor});

  final int doctorId;
  final Doctor? doctor;

  @override
  ConsumerState<BookAppointmentScreen> createState() =>
      _BookAppointmentScreenState();
}

class _BookAppointmentScreenState extends ConsumerState<BookAppointmentScreen> {
  final _reasonController = TextEditingController();
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _time = const TimeOfDay(hour: 17, minute: 30);
  bool _loading = false;
  String? _error;
  String? _successMessage;

  /// Bookable days from `appointments.php?action=booking_options` (doc 15).
  /// Request listings skip today and weekends; the server rejects any other
  /// date, so the picker only offers these. Null until loaded / on failure.
  List<DateTime>? _allowedDays;

  /// `booking_options` when its mode is "slots" (a joined clinic): the
  /// screen then shows [SlotBookingView] instead of the request form.
  Map<String, dynamic>? _slotOptions;

  /// Known slot clinic still loading its options (from the doctor's
  /// `booking_mode`), so the request form never flashes first.
  late bool _awaitingSlots = widget.doctor?.usesSlots ?? false;
  String? _optionsError;

  @override
  void initState() {
    super.initState();
    _loadOptions();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  static DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  Future<void> _loadOptions() async {
    if (_optionsError != null) setState(() => _optionsError = null);
    final api = ref.read(apiClientProvider);
    final result = await api.get(
      '/appointments.php',
      queryParameters: {
        'action': 'booking_options',
        'doctor_id': widget.doctorId,
      },
    );
    if (!mounted) return;
    if (result is! ApiSuccess<Map<String, dynamic>>) {
      if (_awaitingSlots && result is ApiFailure<Map<String, dynamic>>) {
        setState(() => _optionsError = friendlyMessage(result));
      }
      return;
    }
    final value = result.value;
    if (value['mode'] == 'slots') {
      setState(() {
        _slotOptions = value;
        _awaitingSlots = false;
      });
      return;
    }
    if (_awaitingSlots) setState(() => _awaitingSlots = false);

    final days = (value['days'] is List ? value['days'] as List : const [])
        .whereType<Map>()
        .map((d) => DateTime.tryParse(d['date']?.toString() ?? ''))
        .whereType<DateTime>()
        .map(_dayOnly)
        .toList();
    final times = (value['times'] is List ? value['times'] as List : const [])
        .whereType<Map>()
        .map((t) => t['value']?.toString() ?? '')
        .where((t) => RegExp(r'^\d{2}:\d{2}$').hasMatch(t))
        .toList();

    setState(() {
      if (days.isNotEmpty) {
        _allowedDays = days;
        if (!days.contains(_dayOnly(_date))) _date = days.first;
      }
      // Keep the current default if the clinic offers it, else use the
      // closest suggested time so the request matches the website's options.
      if (times.isNotEmpty && !times.contains(_timeStr)) {
        final pick = times.firstWhere(
          (t) => t.compareTo(_timeStr) >= 0,
          orElse: () => times.last,
        );
        _time = TimeOfDay(
          hour: int.parse(pick.substring(0, 2)),
          minute: int.parse(pick.substring(3, 5)),
        );
      }
    });
  }

  String get _dateStr =>
      '${_date.year.toString().padLeft(4, '0')}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}';

  String get _timeStr =>
      '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';

  String get _timeLabel =>
      formatTime(DateTime(0, 1, 1, _time.hour, _time.minute));

  Future<void> _pickDate() async {
    final allowed = _allowedDays;
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: allowed != null ? allowed.first : DateTime.now(),
      lastDate: allowed != null
          ? allowed.last
          : DateTime.now().add(const Duration(days: 7)),
      selectableDayPredicate: allowed == null
          ? null
          : (d) => allowed.contains(_dayOnly(d)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null) setState(() => _time = picked);
  }

  Future<void> _submit() async {
    if (kSkipWhatsAppOtp) {
      setState(() {
        _error =
            'Test mode is on (no WhatsApp login). Turn off kSkipWhatsAppOtp and verify OTP to request a real appointment.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
      _successMessage = null;
    });

    final api = ref.read(apiClientProvider);
    final result = await api.post(
      '/appointments.php',
      queryParameters: {'action': 'book'},
      data: {
        'doctor_id': widget.doctorId,
        'preferred_date': _dateStr,
        'preferred_time': _timeStr,
        'reason': _reasonController.text.trim(),
      },
    );

    if (!mounted) return;
    setState(() => _loading = false);

    switch (result) {
      case ApiSuccess(:final value):
        setState(() {
          _successMessage =
              (value['message'] ??
                      "We've notified the clinic. They'll call you within 24 hours.")
                  .toString();
        });
        ref.read(bookingsChangedProvider.notifier).bump();
        // First booking: explain, then ask for notification permission.
        PushService.instance.askAfterFirstAction(PushAsk.booking);
      case ApiFailure(:final error, :final message):
        setState(() {
          _error = _friendly(error, message);
        });
    }
  }

  String _friendly(String code, String? message) {
    return switch (code) {
      'login_required' => 'Please sign in with WhatsApp OTP to book.',
      'date_in_past' => 'Please choose a future date.',
      'date_out_of_window' => 'Please choose a date closer to today.',
      'today_not_allowed' =>
        'Same-day requests are not possible. Please choose another day.',
      'weekend_not_allowed' =>
        'This clinic takes requests for weekdays only. Please choose Monday to Friday.',
      'invalid_date' ||
      'invalid_time' => 'Please choose a valid date and time.',
      'too_many_requests' => 'Too many requests. Try again later.',
      'date_required' ||
      'time_required' ||
      'doctor_id_required' => 'Please complete all fields.',
      _ => message ?? 'Could not submit request. Please try again.',
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final name = widget.doctor?.displayName ?? 'Doctor #${widget.doctorId}';

    if (_slotOptions != null) {
      return SlotBookingView(
        doctorId: widget.doctorId,
        options: _slotOptions!,
        title: name,
      );
    }
    if (_awaitingSlots) {
      return AppSubPage(
        title: 'Book Appointment',
        children: [
          if (_optionsError == null)
            const AppLoadingView(
              label: 'Loading doctor availability…',
              count: 1,
            )
          else ...[
            AppNote(_optionsError!, tone: AppTone.err),
            const SizedBox(height: 12),
            AppPrimaryButton(label: 'Try again', onPressed: _loadOptions),
          ],
        ],
      );
    }

    if (_successMessage != null) {
      return BookingDoneView(
        title: 'Request submitted',
        message: _successMessage!,
        details: [
          ('Doctor', name, false),
          ('Preferred date & time', '${formatDay(_date)} • $_timeLabel', true),
        ],
        t: t,
        text: text,
      );
    }

    final d = widget.doctor;
    final allowed = _allowedDays;

    return AppSubPage(
      title: 'Request Appointment',
      bottomBar: AppPrimaryButton(
        label: 'Send Request',
        busy: _loading,
        onPressed: _submit,
      ),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (d != null) ...[
                    DoctorPhoto(doctor: d, size: 56),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: text.titleMedium),
                        if (d != null)
                          Text(
                            [
                              if (d.specLabel != null) d.specLabel!,
                              if (d.clinicName != null && d.clinicName != name)
                                d.clinicName!,
                            ].join(' • '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                decoration: t.insetDecoration,
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Date & Time', style: text.bodySmall),
                          const SizedBox(height: 2),
                          Text(
                            '${formatDay(_date)} • $_timeLabel',
                            style: AppText.mono(
                              size: 13.5,
                              weight: FontWeight.w600,
                              color: t.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Visit type', style: text.bodySmall),
                        const SizedBox(height: 2),
                        Text(
                          'Request',
                          style: text.titleSmall?.copyWith(color: t.brand),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (kSkipWhatsAppOtp) ...[
          const SizedBox(height: 12),
          const AppNote(
            'TEST MODE: you can fill the form, but booking needs real WhatsApp login.',
          ),
        ],
        const AppSectionLabel('Preferred date', required: true),
        if (allowed != null && allowed.isNotEmpty)
          SizedBox(
            height: 64,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: allowed.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final day = allowed[i];
                final on = _dayOnly(_date) == day;
                return _DayBox(
                  date: day,
                  selected: on,
                  onTap: () => setState(() => _date = day),
                );
              },
            ),
          )
        else
          AppPickerTile(
            glyph: AppGlyph.calendar,
            label: formatDay(_date),
            onTap: _pickDate,
          ),
        const AppSectionLabel('Preferred time', required: true),
        AppPickerTile(
          glyph: AppGlyph.clock,
          label: _timeLabel,
          onTap: _pickTime,
        ),
        const AppFieldLabel('Reason (optional)', top: 22),
        TextField(
          controller: _reasonController,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'e.g. Follow-up for fever',
          ),
        ),
        const SizedBox(height: 12),
        const AppNote(
          'We’ll notify the clinic. They’ll confirm the time with you.',
          tone: AppTone.brand,
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          AppNote(_error!, tone: AppTone.err),
        ],
      ],
    );
  }
}

/// Boxed day chip for the request window ("Mon" / "08 Dec").
class _DayBox extends StatelessWidget {
  const _DayBox({
    required this.date,
    required this.selected,
    required this.onTap,
  });

  final DateTime date;
  final bool selected;
  final VoidCallback onTap;

  static const _wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _mo = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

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
                _wd[date.weekday - 1],
                style: TextStyle(
                  fontFamily: kFontBody,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${date.day.toString().padLeft(2, '0')} ${_mo[date.month - 1]}',
                style: AppText.mono(size: 12.5, color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
