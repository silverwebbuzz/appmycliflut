import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_ui.dart';
import '../../domain/doctor.dart';

/// Doctor result card, after the Stitch "Find Doctors" list: photo (or
/// initials), name with a rating pill, specialty and clinic lines, a tinted
/// panel with the fee and next availability, then Book / Profile.
class DoctorCard extends StatelessWidget {
  const DoctorCard({super.key, required this.doctor, this.onReturned});

  final Doctor doctor;

  /// Called after the doctor page closes (the saved list reloads).
  final VoidCallback? onReturned;

  Future<void> _openProfile(BuildContext context) async {
    await context.push('/doctors/${doctor.id}');
    onReturned?.call();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final d = doctor;
    final clinicLine = [
      if (d.clinicName != null && d.clinicName!.trim().isNotEmpty)
        d.clinicName!,
      if (d.locationLine.isNotEmpty) d.locationLine,
    ].join(' • ');
    final canBook = d.usesSlots || d.canRequestAppointment;
    // Today's published hours beat the generic "Contact clinic".
    final today = d.todayHours();
    final availTitle = today != null ? 'Today' : 'Next available';
    final availText = today ?? d.nextLabel;
    final closedToday = today?.toLowerCase() == 'closed';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        onTap: () => _openProfile(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DoctorPhoto(doctor: d, size: 64),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              d.displayName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: kFontHeading,
                                fontSize: 17,
                                height: 1.25,
                                fontWeight: FontWeight.w700,
                                color: t.ink,
                              ),
                            ),
                          ),
                          if ((d.rating ?? 0) > 0) ...[
                            const SizedBox(width: 8),
                            RatingPill(rating: d.rating!),
                          ],
                        ],
                      ),
                      if (d.specLabel != null &&
                          d.specLabel!.trim().isNotEmpty) ...[
                        const SizedBox(height: 3),
                        _MetaText(d.specLabel!),
                      ],
                      if (clinicLine.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        _MetaText(clinicLine),
                      ],
                      if (d.distanceLabel != null) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            AppIcon(AppGlyph.pin, color: t.brand, size: 15),
                            const SizedBox(width: 4),
                            Flexible(child: _MetaText(d.distanceLabel!)),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              decoration: t.insetDecoration,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Consultation fee', style: _label(t)),
                        const SizedBox(height: 2),
                        Text(
                          d.feeLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: d.fee == null || d.fee == 0
                              ? _label(t).copyWith(
                                  color: t.ink,
                                  fontWeight: FontWeight.w600,
                                )
                              : AppText.mono(
                                  size: 16,
                                  weight: FontWeight.w600,
                                  color: t.ink,
                                ),
                        ),
                      ],
                    ),
                  ),
                  if (availText != null && availText.trim().isNotEmpty)
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(availTitle, style: _label(t)),
                          const SizedBox(height: 2),
                          Text(
                            availText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontFamily: kFontBody,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: closedToday ? t.red : t.brand,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: AppPrimaryButton(
                    compact: true,
                    label: d.usesSlots
                        ? 'Book Appointment'
                        : 'Request Appointment',
                    onPressed: canBook
                        ? () => context.push('/book/${d.id}', extra: d)
                        : null,
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(80, 44),
                  ),
                  onPressed: () => _openProfile(context),
                  child: const Text('Profile'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static TextStyle _label(AppTokens t) => TextStyle(
    fontFamily: kFontBody,
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: t.sub,
  );
}

class _MetaText extends StatelessWidget {
  const _MetaText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: kFontBody,
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
        color: AppTokens.of(context).sub,
      ),
    );
  }
}

/// "★ 4.9" on a soft green pill.
class RatingPill extends StatelessWidget {
  const RatingPill({super.key, required this.rating});

  final double rating;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: t.brandSoft,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(AppGlyph.star, color: t.ink, size: 14),
          const SizedBox(width: 3),
          Text(
            rating.toStringAsFixed(1),
            style: TextStyle(
              fontFamily: kFontBody,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: t.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// The doctor's photo in a rounded square, or their initials when the
/// directory has no photo.
class DoctorPhoto extends StatelessWidget {
  const DoctorPhoto({
    super.key,
    required this.doctor,
    this.size = 64,
    this.circle = false,
  });

  final Doctor doctor;
  final double size;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    final url = doctor.photoUrl;
    final initials = AppInitialsTile(
      text: doctorInitials(doctor),
      size: size,
      circle: circle,
    );
    if (url == null || url.trim().isEmpty) return initials;
    return ClipRRect(
      borderRadius: BorderRadius.circular(circle ? size : size * 0.22),
      child: _AdaptiveFitImage(url: url, size: size, fallback: initials),
    );
  }
}

/// A photo fills its square; a clearly wide or tall picture (a clinic logo
/// like "HealthKraft") is shown whole on white instead of being cropped.
class _AdaptiveFitImage extends StatefulWidget {
  const _AdaptiveFitImage({
    required this.url,
    required this.size,
    required this.fallback,
  });

  final String url;
  final double size;
  final Widget fallback;

  @override
  State<_AdaptiveFitImage> createState() => _AdaptiveFitImageState();
}

class _AdaptiveFitImageState extends State<_AdaptiveFitImage> {
  late NetworkImage _provider;
  ImageStream? _stream;
  ImageStreamListener? _listener;
  double? _aspect;

  @override
  void initState() {
    super.initState();
    _provider = NetworkImage(widget.url);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(_AdaptiveFitImage old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) {
      _provider = NetworkImage(widget.url);
      _aspect = null;
      _resolve();
    }
  }

  void _resolve() {
    final stream = _provider.resolve(createLocalImageConfiguration(context));
    if (stream.key == _stream?.key) return;
    _stopListening();
    _stream = stream;
    _listener = ImageStreamListener(
      (info, _) {
        final a = info.image.width / info.image.height;
        if (mounted && a != _aspect) setState(() => _aspect = a);
      },
      onError: (_, _) {},
    );
    stream.addListener(_listener!);
  }

  void _stopListening() {
    if (_listener != null) _stream?.removeListener(_listener!);
  }

  @override
  void dispose() {
    _stopListening();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = _aspect;
    final isLogo = a != null && (a > 1.35 || a < 0.74);
    final image = Image(
      image: _provider,
      width: widget.size,
      height: widget.size,
      fit: isLogo ? BoxFit.contain : BoxFit.cover,
      errorBuilder: (_, _, _) => widget.fallback,
    );
    if (!isLogo) return image;
    return Container(
      width: widget.size,
      height: widget.size,
      color: Colors.white,
      padding: EdgeInsets.all(widget.size * 0.06),
      child: image,
    );
  }
}

/// Initials from the API when present, else derived from the display name.
String doctorInitials(Doctor d) {
  final given = d.initials?.trim();
  if (given != null && given.isNotEmpty) return given.toUpperCase();

  final words = d.displayName
      .replaceAll(RegExp(r'^(Dr\.?|Prof\.?)\s+', caseSensitive: false), '')
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.isEmpty) return '?';
  if (words.length == 1) return words.first.characters.first.toUpperCase();
  return (words.first.characters.first + words[1].characters.first)
      .toUpperCase();
}
