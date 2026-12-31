/// An item from `appointments.php?action=list` (or `home.php`'s
/// `next_appointment`).
///
/// Two kinds share the shape: `appointment` is a real visit a clinic has on
/// its books, and `lead` is a request sent to a clinic that has not been
/// confirmed yet. Bind the pretty `when_date` / `when_time` directly; keep
/// `when_iso` for sorting.
class Appointment {
  const Appointment({
    required this.id,
    required this.kind,
    this.whenIso,
    this.whenDate,
    this.whenTime,
    this.status,
    this.isFollowup = false,
    this.tokenNumber,
    this.reason,
    this.forName,
    this.doctorName,
    this.doctorSpec,
    this.clinicName,
    this.clinicPhone,
    this.clinicAddress,
    this.canCancel = false,
    this.canReschedule = false,
    this.actionsNote,
    this.reschedulePending,
    this.rescheduleOf,
  });

  final int id;

  /// `appointment` or `lead`.
  final String kind;
  final String? whenIso;
  final String? whenDate;
  final String? whenTime;

  /// Appointment: `scheduled` (booked), `confirmed` (arrived), `in_progress`,
  /// `completed`, `cancelled`, `no_show`. Lead: `awaiting_clinic`,
  /// `clinic_viewed`, `delivery_failed`, `confirmed`, `cancelled`, `rescheduled`.
  final String? status;
  final bool isFollowup;

  /// Assigned only once reception starts the visit.
  final int? tokenNumber;
  final String? reason;

  /// The family member it was booked for; null when booked for the
  /// account holder.
  final String? forName;
  final String? doctorName;
  final String? doctorSpec;
  final String? clinicName;
  final String? clinicPhone;
  final String? clinicAddress;

  /// Decided by the server (`can_cancel` / `can_reschedule`): only a visit
  /// that has not started, or a confirmed request still to come.
  final bool canCancel;
  final bool canReschedule;

  /// Why the actions are off, e.g. the visit has already started.
  final String? actionsNote;

  /// The new time asked for, while the clinic has not confirmed it yet.
  final String? reschedulePending;

  /// On a request that asks to move a confirmed visit: that visit's time.
  final String? rescheduleOf;

  bool get isLead => kind == 'lead';

  /// "Fri, 3 Oct 2026 · 5:40 PM".
  String get whenLabel =>
      [whenDate, whenTime].where((e) => e != null && e.isNotEmpty).join(' · ');

  String get title => doctorName ?? clinicName ?? 'Appointment';

  /// Clinic line under the title, without repeating the title.
  String? get subtitle {
    final parts = <String>[
      ?doctorSpec,
      if (clinicName != null && clinicName != title) clinicName!,
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  /// Short status for a pill, in the patient's terms.
  String get statusLabel => switch (status) {
    'awaiting_clinic' => 'Request sent',
    'clinic_viewed' => 'Seen by clinic',
    'delivery_failed' => 'Not delivered',
    // A booked slot is already confirmed for the patient; in the clinic's
    // words `confirmed` means the patient has arrived.
    'scheduled' => 'Confirmed',
    'confirmed' => isLead ? 'Confirmed' : 'Checked in',
    'in_progress' => 'In consultation',
    'rescheduled' => 'Rescheduled',
    'completed' => 'Completed',
    'cancelled' => 'Cancelled',
    'no_show' => 'Missed',
    // Requests to clinics not on eClinicPro.
    'rejected' => 'Rejected',
    'expired' => 'Expired',
    null => isLead ? 'Request sent' : 'Booked',
    final s => s[0].toUpperCase() + s.substring(1).replaceAll('_', ' '),
  };

  String get initials {
    final words = title
        .replaceFirst(RegExp(r'^Dr\.?\s+', caseSensitive: false), '')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return '?';
    final first = words.first[0];
    return (words.length == 1 ? first : first + words.last[0]).toUpperCase();
  }

  static int? _asInt(Object? v) =>
      v == null ? null : (v is int ? v : int.tryParse(v.toString()));

  static String? _asString(Object? v) {
    final s = v?.toString().trim();
    return (s == null || s.isEmpty) ? null : s;
  }

  factory Appointment.fromJson(Map<String, dynamic> json, {String? kind}) {
    return Appointment(
      id: _asInt(json['id']) ?? 0,
      kind: _asString(json['kind']) ?? kind ?? 'appointment',
      whenIso: _asString(json['when_iso']),
      whenDate: _asString(json['when_date']),
      whenTime: _asString(json['when_time']),
      status: _asString(json['status']),
      isFollowup: json['is_followup'] == true,
      tokenNumber: _asInt(json['token_number']),
      reason: _asString(json['reason']),
      forName: _asString(json['for_name']),
      doctorName: _asString(json['doctor_name']),
      doctorSpec: _asString(json['doctor_spec']),
      clinicName: _asString(json['clinic_name']),
      clinicPhone: _asString(json['clinic_phone']),
      clinicAddress: _asString(json['clinic_address']),
      canCancel: json['can_cancel'] == true,
      canReschedule: json['can_reschedule'] == true,
      actionsNote: _asString(json['actions_note']),
      reschedulePending: _asString(json['reschedule_pending']),
      rescheduleOf: _asString(json['reschedule_of']),
    );
  }
}

class AppointmentList {
  const AppointmentList({
    this.upcoming = const [],
    this.past = const [],
    this.pending = const [],
  });

  final List<Appointment> upcoming;
  final List<Appointment> past;

  /// Requests waiting for the clinic to confirm (never a confirmed one).
  final List<Appointment> pending;

  static List<Appointment> _list(Object? raw, String kind) => raw is List
      ? raw
            .whereType<Map>()
            .map(
              (e) => Appointment.fromJson(
                Map<String, dynamic>.from(e),
                kind: kind,
              ),
            )
            .toList()
      : const [];

  factory AppointmentList.fromJson(Map<String, dynamic> json) {
    return AppointmentList(
      upcoming: _list(json['upcoming'], 'appointment'),
      past: _list(json['past'], 'appointment'),
      // `requests` since 2026-12-18; older servers only send `pending_leads`.
      pending: _list(json['requests'] ?? json['pending_leads'], 'lead'),
    );
  }
}

/// `home.php` — the dashboard aggregate.
class HomeSummary {
  const HomeSummary({
    this.firstName,
    this.nextAppointment,
    this.upcoming = 0,
    this.pendingRequests = 0,
    this.savedDoctors = 0,
  });

  final String? firstName;
  final Appointment? nextAppointment;
  final int upcoming;
  final int pendingRequests;
  final int savedDoctors;

  factory HomeSummary.fromJson(Map<String, dynamic> json) {
    final patient = json['patient'];
    final next = json['next_appointment'];
    final counts = json['counts'] is Map
        ? Map<String, dynamic>.from(json['counts'] as Map)
        : const <String, dynamic>{};
    int count(String k) => Appointment._asInt(counts[k]) ?? 0;
    return HomeSummary(
      firstName: patient is Map
          ? Appointment._asString(patient['first_name'])
          : null,
      nextAppointment: next is Map
          ? Appointment.fromJson(Map<String, dynamic>.from(next))
          : null,
      upcoming: count('upcoming'),
      pendingRequests: count('pending_requests'),
      savedDoctors: count('saved_doctors'),
    );
  }
}

/// `appointments.php?action=reschedule_options`: where a visit can move to.
///
/// `slots` (joined clinic): pick a day, then a free time from
/// `reschedule_slots`; the visit moves straight away.
/// `request` (clinic not on eClinicPro): pick a day and a preferred time; the
/// clinic has to confirm, and the current visit stays booked until then.
class RescheduleOptions {
  const RescheduleOptions({
    required this.mode,
    this.days = const [],
    this.times = const [],
    this.note,
  });

  final String mode;
  final List<RescheduleDay> days;
  final List<RescheduleSlot> times;
  final String? note;

  bool get usesSlots => mode == 'slots';

  factory RescheduleOptions.fromJson(Map<String, dynamic> json) {
    final days = json['days'];
    final times = json['times'];
    return RescheduleOptions(
      mode: Appointment._asString(json['mode']) ?? 'slots',
      days: days is List
          ? days
                .whereType<Map>()
                .map(
                  (d) => RescheduleDay.fromJson(Map<String, dynamic>.from(d)),
                )
                .where((d) => d.date.isNotEmpty)
                .toList()
          : const [],
      times: times is List
          ? times
                .whereType<Map>()
                .map(
                  (m) => RescheduleSlot(
                    m['value']?.toString() ?? '',
                    m['label']?.toString() ?? '',
                  ),
                )
                .where((s) => s.value.isNotEmpty)
                .toList()
          : const [],
      note: Appointment._asString(json['note']),
    );
  }
}

class RescheduleDay {
  const RescheduleDay({
    required this.date,
    this.weekday = '',
    this.day = '',
    this.month = '',
    this.isToday = false,
  });

  /// `YYYY-MM-DD`.
  final String date;
  final String weekday;
  final String day;
  final String month;
  final bool isToday;

  String get top => isToday
      ? 'Today'
      : weekday.isEmpty
      ? weekday
      : weekday[0].toUpperCase() + weekday.substring(1).toLowerCase();
  String get bottom => '${day.padLeft(2, '0')} $month';

  factory RescheduleDay.fromJson(Map<String, dynamic> j) => RescheduleDay(
    date: j['date']?.toString() ?? '',
    weekday: j['weekday']?.toString() ?? '',
    day: j['day']?.toString() ?? '',
    month: j['month']?.toString() ?? '',
    isToday: j['is_today'] == true,
  );
}

/// A time to pick: `value` goes back to the server unchanged.
class RescheduleSlot {
  const RescheduleSlot(this.value, this.label);

  /// `YYYY-MM-DD HH:MM:SS` for a slot, `HH:MM` for a request time.
  final String value;
  final String label;

  static List<RescheduleSlot> listFrom(Object? raw) => raw is List
      ? raw
            .whereType<Map>()
            .where((m) => m['available'] != false)
            .map(
              (m) => RescheduleSlot(
                m['datetime']?.toString() ?? '',
                m['label']?.toString() ?? '',
              ),
            )
            .where((s) => s.value.isNotEmpty)
            .toList()
      : const [];
}
