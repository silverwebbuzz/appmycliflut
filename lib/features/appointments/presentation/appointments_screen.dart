import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/format/format.dart';
import '../../../core/network/api_result.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/widgets/app_ui.dart';
import '../data/appointments_repository.dart';
import '../domain/appointment.dart';
import 'reschedule_sheet.dart';

enum _VisitsTab {
  upcoming('Upcoming'),
  requests('Requests'),
  past('Past');

  const _VisitsTab(this.label);
  final String label;
}

/// Past visits filter, applied to what `list` already returned.
enum _PastFilter {
  all('All'),
  completed('Completed'),
  cancelled('Cancelled'),
  rejected('Rejected'),
  missed('Missed');

  const _PastFilter(this.label);
  final String label;

  bool matches(Appointment a) => switch (this) {
    _PastFilter.all => true,
    _PastFilter.completed => a.status == 'completed',
    _PastFilter.cancelled =>
      a.status == 'cancelled' || a.status == 'rescheduled',
    // Declined by the clinic, or never answered in time.
    _PastFilter.rejected => a.status == 'rejected' || a.status == 'expired',
    _PastFilter.missed => a.status == 'no_show',
  };
}

/// Where a card is shown; decides its actions.
enum BookingSection { upcoming, requests, past }

/// Bookings tab (My Bookings) — `appointments.php?action=list`.
///
/// Upcoming: booked visits and requests a clinic has confirmed, each with
/// Cancel, Reschedule and Call. Requests: still waiting for the clinic.
/// Past: completed, cancelled, rescheduled and missed.
class AppointmentsScreen extends ConsumerStatefulWidget {
  const AppointmentsScreen({super.key, this.tab, this.openKey});

  /// Tab to show (`upcoming`, `requests`, `past`), from a tapped
  /// notification. Unknown or null: the usual choice.
  final String? tab;

  /// Changes with every notification tap, so the tab is shown and the list
  /// reloaded even when this screen is already open.
  final String? openKey;

  @override
  ConsumerState<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends ConsumerState<AppointmentsScreen> {
  _VisitsTab _tab = _VisitsTab.upcoming;
  _PastFilter _past = _PastFilter.all;
  ApiResult<AppointmentList>? _result;

  /// Cards with an action in flight (stops double taps).
  final Set<String> _busy = {};

  static _VisitsTab? _tabNamed(String? name) =>
      _VisitsTab.values.where((t) => t.name == name).firstOrNull;

  @override
  void initState() {
    super.initState();
    final asked = _tabNamed(widget.tab);
    if (asked != null) _tab = asked;
    _load(firstLoad: asked == null);
  }

  @override
  void didUpdateWidget(AppointmentsScreen old) {
    super.didUpdateWidget(old);
    if (widget.openKey != old.openKey) {
      final asked = _tabNamed(widget.tab);
      if (asked != null) {
        setState(() {
          _tab = asked;
          _past = _PastFilter.all;
        });
      }
      _load(); // the notification is about a change: show it
    }
  }

  Future<void> _load({bool firstLoad = false}) async {
    final r = await ref.read(appointmentsRepositoryProvider).list();
    if (!mounted) return;
    setState(() {
      _result = r;
      // Land on Requests when that is the only thing there is to see.
      if (firstLoad &&
          r is ApiSuccess<AppointmentList> &&
          r.value.upcoming.isEmpty &&
          r.value.pending.isNotEmpty) {
        _tab = _VisitsTab.requests;
      }
    });
  }

  static String _key(Appointment a) => '${a.kind}:${a.id}';

  Future<void> _cancel(Appointment a, {bool withdraw = false}) async {
    if (_busy.contains(_key(a))) return;
    final ok = await confirmAction(
      context,
      title: withdraw ? 'Withdraw request?' : 'Cancel appointment?',
      message: [
        a.forName == null ? a.title : '${a.title} · for ${a.forName}',
        if (a.whenLabel.isNotEmpty) a.whenLabel,
        if (a.clinicName != null && a.clinicName != a.title) a.clinicName!,
        '',
        withdraw
            ? 'Are you sure you want to withdraw this request? The clinic will see that you no longer need it.'
            : 'Are you sure you want to cancel this appointment?',
      ].join('\n'),
      confirmLabel: withdraw ? 'Withdraw Request' : 'Confirm Cancellation',
      cancelLabel: withdraw ? 'Keep Request' : 'Keep Appointment',
    );
    if (!ok || !mounted) return;
    setState(() => _busy.add(_key(a)));
    final r = await ref.read(appointmentsRepositoryProvider).cancel(a);
    if (!mounted) return;
    setState(() => _busy.remove(_key(a)));
    switch (r) {
      case ApiSuccess(:final value):
        showAppSnack(context, value);
        await _load();
      case ApiFailure():
        // Nothing changes on screen: the server did not cancel it.
        showAppSnack(context, friendlyMessage(r));
    }
  }

  Future<void> _reschedule(Appointment a) async {
    if (_busy.contains(_key(a))) return;
    final message = await showRescheduleSheet(context, a);
    if (message == null || !mounted) return;
    showAppSnack(context, message);
    await _load();
  }

  Future<void> _call(Appointment a) async {
    final number = clinicDialNumber(a.clinicPhone);
    if (number == null) {
      showAppSnack(context, 'The clinic has not added a phone number yet.');
      return;
    }
    final opened = await launchUrl(Uri(scheme: 'tel', path: number));
    if (!opened && mounted) {
      showAppSnack(context, 'Could not open the phone app. Number: $number');
    }
  }

  @override
  Widget build(BuildContext context) {
    // A booking was sent elsewhere in the app: show it (this tab stays alive).
    ref.listen(bookingsChangedProvider, (_, _) => _load(firstLoad: true));
    final r = _result;
    final value = r is ApiSuccess<AppointmentList> ? r.value : null;
    return RefreshIndicator(
      onRefresh: _load,
      child: AppTabPage(
        title: 'My Bookings',
        subtitle: value == null
            ? 'Appointments and requests'
            : '${value.upcoming.length} upcoming • '
                  '${value.pending.length} ${value.pending.length == 1 ? 'request' : 'requests'} • '
                  '${value.past.length} past',
        actions: [
          AppCircleButton(
            glyph: AppGlyph.clock,
            tooltip: 'Live queue',
            onTap: () => context.push('/queue'),
          ),
        ],
        header: AppSegmented<_VisitsTab>(
          values: _VisitsTab.values,
          value: _tab,
          onChanged: (v) => setState(() => _tab = v),
          labelOf: (v) => switch (v) {
            _VisitsTab.upcoming when value != null =>
              'Upcoming (${value.upcoming.length})',
            _VisitsTab.requests when value != null =>
              'Requests (${value.pending.length})',
            _VisitsTab.past when value != null => 'Past (${value.past.length})',
            _ => v.label,
          },
        ),
        children: switch (r) {
          null => const [AppLoadingView(label: 'Loading your visits…')],
          ApiFailure() => [AppFailureView(failure: r, onRetry: _load)],
          ApiSuccess(:final value) => _list(context, value),
        },
      ),
    );
  }

  List<Widget> _list(BuildContext context, AppointmentList value) {
    var items = switch (_tab) {
      _VisitsTab.upcoming => value.upcoming,
      _VisitsTab.requests => value.pending,
      _VisitsTab.past => value.past,
    };
    final filters = <Widget>[
      if (_tab == _VisitsTab.past && value.past.isNotEmpty) ...[
        AppChoiceChips<_PastFilter>(
          options: _PastFilter.values,
          selected: _past,
          scroll: true,
          labelOf: (f) => f.label,
          onSelected: (f) => setState(() => _past = f ?? _PastFilter.all),
        ),
        const SizedBox(height: 14),
      ],
    ];
    if (_tab == _VisitsTab.past) {
      items = items.where(_past.matches).toList();
    }
    if (items.isEmpty) {
      return [
        ...filters,
        AppPlaceholder(
          icon: AppGlyph.calendar,
          title: switch (_tab) {
            _VisitsTab.upcoming => 'No upcoming appointments',
            _VisitsTab.requests => 'No pending requests',
            _VisitsTab.past when _past != _PastFilter.all =>
              'No ${_past.label.toLowerCase()} visits',
            _VisitsTab.past => 'No past visits yet',
          },
          message: _tab == _VisitsTab.requests
              ? 'When you request an appointment, it waits here until the '
                    'clinic confirms it. Then it moves to Upcoming.'
              : 'Book an in-clinic consultation with doctors near you and it '
                    'will show up here with your clinic details.',
          action: AppPrimaryButton(
            label: 'Find a Doctor',
            onPressed: () => context.go('/doctors'),
          ),
        ),
      ];
    }
    final section = switch (_tab) {
      _VisitsTab.upcoming => BookingSection.upcoming,
      _VisitsTab.requests => BookingSection.requests,
      _VisitsTab.past => BookingSection.past,
    };
    return [
      ...filters,
      for (final a in items)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: AppointmentCard(
            appointment: a,
            section: section,
            busy: _busy.contains(_key(a)),
            onCancel: () =>
                _cancel(a, withdraw: section == BookingSection.requests),
            onReschedule: () => _reschedule(a),
            onCall: () => _call(a),
          ),
        ),
    ];
  }
}

/// A dialable clinic number (digits, optional leading +), or null when the
/// clinic has none or it is not a usable phone number.
String? clinicDialNumber(String? raw) {
  if (raw == null) return null;
  final cleaned = raw.replaceAll(RegExp(r'[^0-9+]'), '');
  final digits = cleaned.replaceAll('+', '');
  if (digits.length < 6 || digits.length > 15) return null;
  return cleaned.startsWith('+') ? '+$digits' : digits;
}

class AppointmentCard extends StatelessWidget {
  const AppointmentCard({
    super.key,
    required this.appointment,
    required this.section,
    this.busy = false,
    this.onCancel,
    this.onReschedule,
    this.onCall,
  });

  final Appointment appointment;
  final BookingSection section;
  final bool busy;
  final VoidCallback? onCancel;
  final VoidCallback? onReschedule;
  final VoidCallback? onCall;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final a = appointment;
    final tone = switch (a.status) {
      'delivery_failed' ||
      'cancelled' ||
      'no_show' ||
      'rejected' => AppTone.err,
      'awaiting_clinic' || 'clinic_viewed' => AppTone.warn,
      'scheduled' || 'confirmed' || 'in_progress' => AppTone.ok,
      'completed' || 'rescheduled' || 'expired' => AppTone.muted,
      _ => AppTone.brand,
    };
    final when = keepDatesTogether([
      a.whenLabel.isEmpty ? 'Time to be confirmed' : a.whenLabel,
      if (a.tokenNumber != null)
        'Token #${a.tokenNumber.toString().padLeft(2, '0')}',
    ].join(' • '));
    final hasPhone = clinicDialNumber(a.clinicPhone) != null;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, c) => Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: AppIcon(
                    section == BookingSection.requests
                        ? AppGlyph.clock
                        : AppGlyph.calendar,
                    color: t.brand,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    when,
                    style: text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: t.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // At most 45% of the line, so the date keeps its room; the
                // label ends in … on narrow phones with large text.
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: c.maxWidth * 0.45),
                  child: AppStatusPill(a.statusLabel, tone: tone),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppInitialsTile(text: a.initials, size: 48, circle: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      a.forName == null
                          ? a.title
                          : '${a.title} · for ${a.forName}',
                      style: text.titleMedium,
                    ),
                    if (a.subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(a.subtitle!, style: text.bodySmall),
                    ],
                    if (a.clinicAddress != null)
                      _InfoLine(glyph: AppGlyph.pin, text: a.clinicAddress!),
                    if (a.reason != null)
                      _InfoLine(
                        glyph: AppGlyph.stethoscope,
                        text: 'Reason: ${a.reason}',
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (a.rescheduleOf != null) ...[
            const SizedBox(height: 12),
            AppNote(
              'Asks to move your confirmed visit on ${a.rescheduleOf}. That '
              'visit stays booked until the clinic confirms this time.',
              tone: AppTone.info,
            ),
          ],
          if (section == BookingSection.upcoming) ...[
            if (a.reschedulePending != null) ...[
              const SizedBox(height: 12),
              AppNote(
                'Reschedule requested to ${a.reschedulePending}. Waiting for '
                'the clinic to confirm; this time stays booked until then.',
              ),
            ] else if (a.actionsNote != null) ...[
              const SizedBox(height: 12),
              AppNote(a.actionsNote!, tone: AppTone.muted),
            ],
            const SizedBox(height: 14),
            Divider(height: 1, color: t.line),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: BookingIconAction(
                    glyph: AppGlyph.calendarCancel,
                    label: 'Cancel appointment',
                    tone: AppTone.err,
                    busy: busy,
                    onTap: a.canCancel && !busy ? onCancel : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: BookingIconAction(
                    glyph: AppGlyph.calendarRepeat,
                    label: a.reschedulePending != null
                        ? 'Reschedule already requested'
                        : 'Reschedule appointment',
                    tone: AppTone.info,
                    onTap: a.canReschedule && !busy ? onReschedule : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: BookingIconAction(
                    glyph: AppGlyph.phone,
                    label: hasPhone
                        ? 'Call clinic'
                        : 'Clinic phone number not available',
                    tone: AppTone.ok,
                    onTap: hasPhone ? onCall : null,
                  ),
                ),
              ],
            ),
          ] else if (section == BookingSection.requests &&
              (hasPhone || a.canCancel)) ...[
            const SizedBox(height: 14),
            _RequestActions(
              withdraw: a.canCancel
                  ? AppSoftButton(
                      label: 'Withdraw',
                      glyph: AppGlyph.calendarCancel,
                      tone: AppTone.err,
                      height: 46,
                      busy: busy,
                      onTap: busy ? null : onCancel,
                    )
                  : null,
              call: hasPhone
                  ? AppSoftButton(
                      label: 'Call Clinic',
                      glyph: AppGlyph.phone,
                      tone: AppTone.ok,
                      height: 46,
                      onTap: onCall,
                    )
                  : null,
            ),
          ],
        ],
      ),
    );
  }
}

/// Withdraw + Call Clinic on a request card: side by side, or stacked when
/// the card is narrow or the text is large.
class _RequestActions extends StatelessWidget {
  const _RequestActions({this.withdraw, this.call});

  final Widget? withdraw;
  final Widget? call;

  @override
  Widget build(BuildContext context) {
    final buttons = [?withdraw, ?call];
    if (buttons.length < 2) return buttons.single;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, c) => c.maxWidth / scale >= 180
          ? Row(
              children: [
                Expanded(child: buttons[0]),
                const SizedBox(width: 10),
                Expanded(child: buttons[1]),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [buttons[0], const SizedBox(height: 10), buttons[1]],
            ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.glyph, required this.text});

  final AppGlyph glyph;
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIcon(glyph, color: t.sub, size: 16),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}

/// Icon-only action: a tinted rounded button with a tooltip and a screen
/// reader label. Dimmed and inert when [onTap] is null.
class BookingIconAction extends StatelessWidget {
  const BookingIconAction({
    super.key,
    required this.glyph,
    required this.label,
    required this.tone,
    required this.onTap,
    this.busy = false,
  });

  final AppGlyph glyph;
  final String label;
  final AppTone tone;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = toneColors(AppTokens.of(context), tone);
    final enabled = onTap != null;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: label,
        excludeSemantics: true,
        child: Opacity(
          opacity: enabled || busy ? 1 : 0.4,
          child: Material(
            color: bg,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(14),
              child: Ink(
                height: 50,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: fg.withValues(alpha: 0.22)),
                ),
                child: Center(
                  child: busy
                      ? SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: fg,
                          ),
                        )
                      : AppIcon(glyph, color: fg, size: 24),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
