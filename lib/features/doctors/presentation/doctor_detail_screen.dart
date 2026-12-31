import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_result.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/widgets/app_ui.dart';
import '../data/doctors_providers.dart';
import '../domain/doctor.dart';
import 'widgets/doctor_card.dart';

/// Doctor profile, after the Stitch "Doctor Profile" screen: bookmark in
/// the header, a centred profile card with a stats row, the clinic card and
/// opening hours, and a sticky "fee · Book" bar.
class DoctorDetailScreen extends ConsumerStatefulWidget {
  const DoctorDetailScreen({super.key, required this.doctorId});

  final int doctorId;

  @override
  ConsumerState<DoctorDetailScreen> createState() => _DoctorDetailScreenState();
}

class _DoctorDetailScreenState extends ConsumerState<DoctorDetailScreen> {
  bool _loading = true;
  String? _error;
  Doctor? _doctor;

  /// Null until known (signed out, or the saved list has not loaded).
  bool? _saved;
  bool _savingToggle = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await ref
        .read(doctorsRepositoryProvider)
        .detail(widget.doctorId);
    if (!mounted) return;
    switch (result) {
      case ApiSuccess(:final value):
        setState(() {
          _doctor = value;
          _loading = false;
        });
        // Fire-and-forget analytics
        ref.read(doctorsRepositoryProvider).trackView(widget.doctorId);
        _loadSaved();
      case ApiFailure(:final message, :final error):
        setState(() {
          _loading = false;
          _error = message ?? error;
        });
    }
  }

  /// `detail` has no saved flag, so look the doctor up in the saved list.
  Future<void> _loadSaved() async {
    final r = await ref.read(doctorsRepositoryProvider).saved();
    if (!mounted) return;
    if (r case ApiSuccess(:final value)) {
      setState(() => _saved = value.items.any((d) => d.id == widget.doctorId));
    }
  }

  Future<void> _toggleSaved() async {
    final next = !(_saved ?? false);
    setState(() => _savingToggle = true);
    final r = await ref
        .read(doctorsRepositoryProvider)
        .setSaved(widget.doctorId, saved: next);
    if (!mounted) return;
    setState(() => _savingToggle = false);
    switch (r) {
      case ApiSuccess(:final value):
        setState(() => _saved = value);
        showAppSnack(context, value ? 'Saved to your doctors' : 'Removed');
      case ApiFailure(:final isLoginRequired, :final error):
        if (isLoginRequired) {
          promptSignIn(context, reason: 'Sign in to save doctors.');
        } else {
          showAppSnack(
            context,
            error == 'limit_reached'
                ? 'You can save up to 5 doctors. Remove one first.'
                : friendlyMessage(r),
          );
        }
    }
  }

  Future<void> _openUrl(String? url) async {
    if (url == null || url.isEmpty) return;
    final uri = Uri.parse(url);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _call(String? phone) async {
    if (phone == null || phone.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: phone);
    await launchUrl(uri);
  }

  @override
  Widget build(BuildContext context) {
    final d = _doctor;
    final t = AppTokens.of(context);

    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppHeaderBar(
        title: 'Doctor Profile',
        onBack: () => context.canPop() ? context.pop() : context.go('/doctors'),
        actions: [
          if (d != null)
            AppCircleButton(
              glyph: _saved == true
                  ? AppGlyph.bookmarkFilled
                  : AppGlyph.bookmark,
              color: _saved == true ? t.brand : null,
              tooltip: _saved == true ? 'Remove from saved' : 'Save doctor',
              onTap: _savingToggle ? null : _toggleSaved,
            ),
        ],
      ),
      body: _buildBody(),
      bottomNavigationBar: d == null
          ? null
          : AppBottomBar(
              // Joined clinics (booking_mode "slots") are booked by time
              // slot; can_request_appointment is false for them only
              // because they don't take requests.
              child: AppTotalBar(
                label: 'Consultation fee',
                amount: d.feeLabel,
                action: AppPrimaryButton(
                  label: d.usesSlots
                      ? 'Book Appointment'
                      : 'Request Appointment',
                  onPressed: d.usesSlots || d.canRequestAppointment
                      ? () => context.push('/book/${d.id}', extra: d)
                      : null,
                ),
              ),
            ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: const [AppLoadingView(label: 'Loading doctor profile…')],
      );
    }
    if (_error != null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppPlaceholder(
            icon: AppGlyph.stethoscope,
            tone: AppTone.err,
            title: 'Could not load this doctor',
            message: _error!,
            action: AppPrimaryButton(label: 'Try again', onPressed: _load),
          ),
        ],
      );
    }
    final d = _doctor!;
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;

    final stats = <(String, String, bool)>[
      if ((d.rating ?? 0) > 0)
        (
          '${d.rating!.toStringAsFixed(1)} ★',
          d.reviews == null
              ? 'Rating'
              : '${d.reviews} ${d.reviews == 1 ? 'review' : 'reviews'}',
          false,
        ),
      // First non-blank of area, city: an empty area ("") must not win.
      if (d.locationLine.isNotEmpty)
        (
          [d.area, d.city].firstWhere((e) => e != null && e.trim().isNotEmpty)!,
          'Location',
          false,
        ),
      (d.feeLabel, 'Consult fee', true),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        AppCard(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
          child: Column(
            children: [
              DoctorPhoto(doctor: d, size: 84),
              const SizedBox(height: 12),
              if (d.verified || d.isClaimed) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: t.brandSoft,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIcon(
                        AppGlyph.verifiedFilled,
                        color: t.brand,
                        size: 16,
                      ),
                      const SizedBox(width: 4),
                      // Joined the platform; not a credentials check (doc 15).
                      Text(
                        'On eClinicPro',
                        style: TextStyle(
                          fontFamily: kFontBody,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: t.brand,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Text(
                d.displayName,
                textAlign: TextAlign.center,
                style: text.headlineMedium,
              ),
              if (d.specLabel != null) ...[
                const SizedBox(height: 3),
                Text(
                  d.specLabel!,
                  textAlign: TextAlign.center,
                  style: text.bodyMedium?.copyWith(color: t.sub),
                ),
              ],
              if (d.clinicName != null && d.clinicName != d.displayName) ...[
                const SizedBox(height: 2),
                Text(
                  d.clinicName!,
                  textAlign: TextAlign.center,
                  style: text.bodySmall,
                ),
              ],
              const SizedBox(height: 14),
              Divider(color: t.line, height: 1),
              const SizedBox(height: 14),
              Row(
                children: [
                  for (final (value, label, green) in stats)
                    Expanded(
                      child: Column(
                        children: [
                          // Numbers in mono; words ("Fee on request",
                          // a locality) in the body face so they fit.
                          Text(
                            value,
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                            style: RegExp(r'\d').hasMatch(value)
                                ? AppText.mono(
                                    size: 16,
                                    weight: FontWeight.w600,
                                    color: green ? t.brand : t.ink,
                                  )
                                : TextStyle(
                                    fontFamily: kFontBody,
                                    fontSize: 14,
                                    height: 1.25,
                                    fontWeight: FontWeight.w700,
                                    color: green ? t.brand : t.ink,
                                  ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        if (d.nextLabel != null) ...[
          const AppSectionLabel('Availability'),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                AppIcon(AppGlyph.clock, color: t.brand, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    d.nextLabel!,
                    style: text.titleSmall?.copyWith(color: t.brand),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (d.address != null && d.address!.isNotEmpty ||
            d.clinicName != null) ...[
          const AppSectionLabel('Clinic'),
          AppCard(
            onTap: d.directionsUrl == null ? null : () => _openUrl(d.directionsUrl),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppIcon(AppGlyph.pin, color: t.brand, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        [
                          d.clinicName ?? d.displayName,
                          if (d.area != null && d.area!.isNotEmpty) d.area!,
                        ].join(', '),
                        style: text.titleSmall,
                      ),
                      if (d.address != null && d.address!.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(d.address!, style: text.bodySmall),
                      ] else if (d.locationLine.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(d.locationLine, style: text.bodySmall),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: AppSoftButton(
                label: 'Call',
                glyph: AppGlyph.phone,
                onTap: d.phone == null ? null : () => _call(d.phone),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppSoftButton(
                label: 'Directions',
                glyph: AppGlyph.pin,
                onTap: d.directionsUrl == null ? null : () => _openUrl(d.directionsUrl),
              ),
            ),
          ],
        ),
        if (d.openingHours.isNotEmpty) ...[
          const AppSectionLabel('Opening hours'),
          AppGroup(
            children: [
              for (final (i, h) in d.openingHours.indexed)
                _HoursRow(line: h, last: i == d.openingHours.length - 1),
            ],
          ),
        ],
      ],
    );
  }
}

/// "Monday: 10:00 AM - 1:00 PM · 5:00 PM - 8:00 PM" split into day / times.
class _HoursRow extends StatelessWidget {
  const _HoursRow({required this.line, required this.last});

  final String line;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final i = line.indexOf(':');
    // Only split on a "Day: …" prefix, not on a time's colon.
    final hasDay =
        i > 0 && i < 26 && !RegExp(r'\d').hasMatch(line.substring(0, i));
    final day = hasDay ? line.substring(0, i).trim() : null;
    final times = hasDay ? line.substring(i + 1).trim() : line;
    final closed = times.toLowerCase().contains('closed');

    return Container(
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: t.line)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (day != null)
            SizedBox(
              width: 122,
              child: Text(
                day,
                style: TextStyle(
                  fontFamily: kFontBody,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: t.ink,
                ),
              ),
            ),
          Expanded(
            child: Text(
              times.replaceAll(' · ', '\n'),
              textAlign: day == null ? TextAlign.left : TextAlign.right,
              style: AppText.mono(size: 13, color: closed ? t.red : t.sub),
            ),
          ),
        ],
      ),
    );
  }
}
