import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_ui.dart';
import '../../doctors/presentation/doctors_search_screen.dart';
import '../../profile/domain/patient_profile.dart';
import '../../profile/presentation/profile_avatar.dart';

// Pieces of the Home dashboard: greeting header, tiles, promo slides,
// appointment rows, progress card and specialties.

/// A tint and its foreground.
typedef _Tint = ({Color bg, Color fg});

_Tint _tint(AppTokens t, int bg, int fg, Color darkFg) => t.isDark
    ? (bg: darkFg.withValues(alpha: 0.16), fg: darkFg)
    : (bg: Color(bg), fg: Color(fg));

_Tint _green(AppTokens t) => _tint(t, 0xFFDDF8E7, 0xFF078343, t.brand);
_Tint _purple(AppTokens t) =>
    _tint(t, 0xFFEDE6FD, 0xFF5B1FA6, const Color(0xFFC4A8FF));
_Tint _orange(AppTokens t) =>
    _tint(t, 0xFFFDE8D6, 0xFF7A3A0A, const Color(0xFFFFB787));
_Tint _blue(AppTokens t) =>
    _tint(t, 0xFFE2F0FE, 0xFF1273D4, const Color(0xFF8EC5FF));
_Tint _rose(AppTokens t) =>
    _tint(t, 0xFFFDE4E8, 0xFFB3203F, const Color(0xFFFF9DB0));

/// Soft mint wash at the top of Home, fading into the page.
BoxDecoration dashboardBackground(AppTokens t) => BoxDecoration(
  color: t.bg,
  gradient: t.isDark
      ? null
      : const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFE6F6ED), Color(0xFFFCFDFC), Color(0xFFFCFDFC)],
          stops: [0, 0.22, 1],
        ),
);

TextStyle _title(AppTokens t, double size, {Color? color}) => TextStyle(
  fontFamily: kFontHeading,
  fontSize: size,
  height: 1.2,
  fontWeight: FontWeight.w700,
  color: color ?? t.ink,
);

TextStyle _body(AppTokens t, double size, {Color? color}) => TextStyle(
  fontFamily: kFontBody,
  fontSize: size,
  height: 1.25,
  fontWeight: FontWeight.w500,
  color: color ?? t.sub,
);

/// Rounded card with a whisper of shadow.
class _DashCard extends StatelessWidget {
  const _DashCard({
    required this.child,
    this.onTap,
    this.color,
    this.padding = const EdgeInsets.all(14),
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color? color;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final radius = BorderRadius.circular(18);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color ?? t.card,
        borderRadius: radius,
        border: Border.all(color: t.isDark ? t.line : const Color(0xFFE9EEEB)),
        boxShadow: t.isDark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x0D0B3B24),
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// One line of text that shrinks a little rather than being cut off.
class _FitText extends StatelessWidget {
  const _FitText(this.text, this.style, {this.alignment = Alignment.center});

  final String text;
  final TextStyle style;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: alignment,
    child: Text(text, style: style),
  );
}

class DashboardHeader extends StatelessWidget {
  const DashboardHeader({
    super.key,
    required this.greeting,
    required this.firstName,
    required this.profile,
    required this.hasUpdates,
    required this.onLogout,
  });

  final String greeting;
  final String? firstName;
  final PatientProfile? profile;

  /// Red dot on the bell: an upcoming visit or an unconfirmed request.
  final bool hasUpdates;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    void openProfile() => context.push('/more');

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.paddingOf(context).top + 10,
        16,
        10,
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: openProfile,
            child: profile == null
                ? const ProfileAvatarPlaceholder(size: 46)
                : ProfileAvatar(profile: profile!, size: 46),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: GestureDetector(
              onTap: openProfile,
              behavior: HitTestBehavior.opaque,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          firstName == null
                              ? greeting
                              : '$greeting, $firstName',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _body(t, 13),
                        ),
                      ),
                      const ExcludeSemantics(
                        child: Text(' 👋', style: TextStyle(fontSize: 13)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 1),
                  // Shrinks to fit on narrow phones instead of cutting
                  // the question off ("How are you toda…").
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      firstName == null
                          ? 'Welcome to eClinicPro'
                          : 'How are you today?',
                      maxLines: 1,
                      softWrap: false,
                      style: _title(t, 17.5),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          _RoundButton(
            glyph: AppGlyph.bell,
            tooltip: 'Notifications & help',
            dot: hasUpdates,
            onTap: () => context.push('/help'),
          ),
          const SizedBox(width: 10),
          _RoundButton(
            glyph: AppGlyph.logout,
            tooltip: 'Sign out',
            onTap: onLogout,
          ),
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.glyph,
    required this.tooltip,
    required this.onTap,
    this.dot = false,
  });

  final AppGlyph glyph;
  final String tooltip;
  final VoidCallback onTap;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: t.card,
        elevation: t.isDark ? 0 : 1.5,
        shadowColor: const Color(0x330B3B24),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 42,
            height: 42,
            child: Stack(
              alignment: Alignment.center,
              children: [
                AppIcon(glyph, color: t.ink, size: 22),
                if (dot)
                  Positioned(
                    top: 9,
                    right: 10,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF5333F),
                        shape: BoxShape.circle,
                        border: Border.all(color: t.card),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Looks like a search box; opens the Doctors search.
class DashboardSearch extends StatelessWidget {
  const DashboardSearch({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return _DashCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          AppIcon(AppGlyph.search, color: t.sub, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: _FitText(
              'Search doctors, clinics, specialties...',
              _body(t, 14),
              alignment: Alignment.centerLeft,
            ),
          ),
          const SizedBox(width: 10),
          AppIcon(AppGlyph.tune, color: t.sub, size: 22),
        ],
      ),
    );
  }
}

/// "Patient Progress" and "Patient Relate".
class DashboardShortcuts extends StatelessWidget {
  const DashboardShortcuts({
    super.key,
    required this.onProgress,
    required this.onRelate,
  });

  final VoidCallback onProgress;
  final VoidCallback onRelate;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final green = _green(t);
    final blue = _blue(t);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _ShortcutTile(
              icon: CustomPaint(
                size: const Size(21, 18),
                painter: _BarsPainter(green.fg),
              ),
              title: 'Patient Progress',
              tint: green,
              fill: const Color(0xFFEAF9F0),
              onTap: onProgress,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _ShortcutTile(
              icon: Icon(Icons.groups, color: blue.fg, size: 25),
              title: 'Patient Relate',
              sub: 'Manage family & dependents',
              tint: blue,
              fill: const Color(0xFFE9F4FF),
              onTap: onRelate,
            ),
          ),
        ],
      ),
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  const _ShortcutTile({
    required this.icon,
    required this.title,
    required this.tint,
    required this.fill,
    required this.onTap,
    this.sub,
  });

  final Widget icon;
  final String title;
  final String? sub;
  final _Tint tint;
  final Color fill;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return _DashCard(
      onTap: onTap,
      color: t.isDark ? tint.bg : fill,
      padding: const EdgeInsets.fromLTRB(11, 5, 6, 5),
      child: Row(
        children: [
          icon,
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _FitText(
                  title,
                  _title(t, 12.5),
                  alignment: Alignment.centerLeft,
                ),
                if (sub != null)
                  _FitText(
                    sub!,
                    _body(t, 10.5),
                    alignment: Alignment.centerLeft,
                  ),
              ],
            ),
          ),
          AppIcon(AppGlyph.chevronRight, color: tint.fg, size: 20),
        ],
      ),
    );
  }
}

/// Three outlined bars, rising.
class _BarsPainter extends CustomPainter {
  const _BarsPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = color;
    final w = size.width / 4.4;
    for (final (i, h) in [0.42, 0.66, 1.0].indexed) {
      final left = i * (size.width - w) / 2;
      canvas.drawRRect(
        RRect.fromLTRBR(
          left + 0.4,
          size.height * (1 - h) + 0.8,
          left + w - 0.4,
          size.height - 0.8,
          const Radius.circular(1.5),
        ),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.color != color;
}

typedef _Slide = ({
  AppGlyph glyph,
  String tag,
  String line1,
  String line2,
  String sub,
  String button,
  String? image,
  VoidCallback onTap,
});

/// Promo slides with page dots; moves on by itself every 6 seconds.
class DashboardSlides extends StatefulWidget {
  const DashboardSlides({super.key});

  @override
  State<DashboardSlides> createState() => _DashboardSlidesState();
}

class _DashboardSlidesState extends State<DashboardSlides> {
  static const _count = 3;
  final _controller = PageController();
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _restartTimer();
  }

  void _restartTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!_controller.hasClients) return;
      _controller.animateToPage(
        (_index + 1) % _count,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final slides = <_Slide>[
      (
        glyph: AppGlyph.spa,
        tag: 'ZITA AYURVEDA',
        line1: 'Rooted in Nature.',
        line2: 'Designed for Now.',
        sub: 'Discover Ayurvedic skin & hair care',
        button: 'Explore Store',
        image: 'assets/images/banner_ayurveda.png',
        onTap: () => context.push('/shop/list?scope=search&q=zita'),
      ),
      (
        glyph: AppGlyph.stethoscope,
        tag: 'FIND CARE',
        line1: 'Find a doctor,',
        line2: 'close to you.',
        sub: 'Search by city, specialty or clinic',
        button: 'Find Doctors',
        image: null,
        onTap: () => context.go('/doctors'),
      ),
      (
        glyph: AppGlyph.records,
        tag: 'MY HEALTH',
        line1: 'Your records,',
        line2: 'all in one place.',
        sub: 'Keep prescriptions & lab reports handy',
        button: 'Open Records',
        image: null,
        onTap: () => context.go('/records'),
      ),
    ];

    return Column(
      children: [
        AspectRatio(
          aspectRatio: 818 / 300,
          child: PageView.builder(
            controller: _controller,
            itemCount: _count,
            onPageChanged: (i) {
              setState(() => _index = i);
              _restartTimer();
            },
            itemBuilder: (_, i) => _SlideCard(slide: slides[i]),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < _count; i++)
              Container(
                width: 7,
                height: 7,
                margin: const EdgeInsets.symmetric(horizontal: 2.5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i == _index
                      ? _green(t).fg
                      : (t.isDark ? t.line : const Color(0xFFDDDFDE)),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _SlideCard extends StatelessWidget {
  const _SlideCard({required this.slide});

  static const _ink = Color(0xFF0B3B1B);
  static const _gold = Color(0xFFD99A1C);

  static const _headline = TextStyle(
    fontFamily: 'serif',
    fontFamilyFallback: ['Georgia', 'Times New Roman'],
    fontSize: 17.5,
    height: 1.05,
    letterSpacing: -0.3,
    fontWeight: FontWeight.w700,
    color: _ink,
  );

  final _Slide slide;

  @override
  Widget build(BuildContext context) {
    // Drawn at a fixed size and scaled as one piece, like a picture, so the
    // text always keeps its place beside the artwork.
    final content = MediaQuery.withNoTextScaling(
      child: SizedBox(
        width: 347,
        height: 127.26,
        child: Stack(
          children: [
            if (slide.image == null)
              Positioned(
                right: 26,
                top: 18,
                child: Container(
                  width: 92,
                  height: 92,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xCCFFFFFF),
                  ),
                  child: AppIcon(
                    slide.glyph,
                    color: const Color(0xFF078343),
                    size: 50,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 0, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIcon(slide.glyph, color: _gold, size: 14),
                      Container(
                        width: 1,
                        height: 10,
                        margin: const EdgeInsets.symmetric(horizontal: 6),
                        color: _gold,
                      ),
                      Text(
                        slide.tag,
                        style: const TextStyle(
                          fontFamily: kFontBody,
                          fontSize: 8.5,
                          letterSpacing: 0.5,
                          fontWeight: FontWeight.w700,
                          color: _ink,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(slide.line1, style: _headline),
                  CustomPaint(
                    foregroundPainter: const _SwooshPainter(_gold),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(slide.line2, style: _headline),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    slide.sub,
                    style: const TextStyle(
                      fontFamily: kFontBody,
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4.5,
                    ),
                    decoration: BoxDecoration(
                      color: _ink,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          slide.button,
                          style: const TextStyle(
                            fontFamily: kFontBody,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const AppIcon(
                          AppGlyph.arrowForward,
                          color: Colors.white,
                          size: 12,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: slide.onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFF1FAF0), Color(0xFFCDEFD9)],
              ),
              image: slide.image == null
                  ? null
                  : DecorationImage(
                      image: AssetImage(slide.image!),
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.medium,
                    ),
            ),
            child: FittedBox(fit: BoxFit.cover, child: content),
          ),
        ),
      ),
    );
  }
}

/// Hand-drawn underline below the end of the headline.
class _SwooshPainter extends CustomPainter {
  const _SwooshPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height - 1;
    canvas.drawPath(
      Path()
        ..moveTo(size.width * 0.6, y)
        ..quadraticBezierTo(size.width * 0.8, y - 4, size.width, y - 1.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.2
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_SwooshPainter old) => old.color != color;
}

/// Heading with a green link, tighter than the app-wide one.
class DashboardHeading extends StatelessWidget {
  const DashboardHeading(
    this.text, {
    super.key,
    required this.actionLabel,
    required this.onAction,
    this.top = 8,
  });

  final String text;
  final String actionLabel;
  final VoidCallback onAction;
  final double top;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Padding(
      padding: EdgeInsets.only(top: top, bottom: 4),
      child: Row(
        children: [
          Expanded(child: Text(text, style: _title(t, 16.5))),
          const SizedBox(width: 12),
          AppLinkText(actionLabel, onTap: onAction, color: _green(t).fg),
        ],
      ),
    );
  }
}

/// No visit yet.
class DashboardNoAppointment extends StatelessWidget {
  const DashboardNoAppointment({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final green = _green(t);
    return _DashCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: green.bg, shape: BoxShape.circle),
            child: AppIcon(AppGlyph.calendar, color: green.fg, size: 25),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('No upcoming appointments', style: _title(t, 14)),
                const SizedBox(height: 3),
                Text(
                  'Book a consultation with doctors near you.',
                  style: _body(t, 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Material(
            color: green.bg,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              onTap: () => context.go('/doctors'),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 17,
                  vertical: 10,
                ),
                child: Text('Find', style: _title(t, 13, color: green.fg)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One-line reminder of requests a clinic has not confirmed yet.
class DashboardPendingRow extends StatelessWidget {
  const DashboardPendingRow({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final orange = _orange(t);
    return Material(
      color: orange.bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: () => context.go('/appointments'),
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
          child: Row(
            children: [
              AppIcon(AppGlyph.clock, color: orange.fg, size: 22),
              const SizedBox(width: 16),
              Expanded(
                child: _FitText(
                  '$count appointment request${count == 1 ? '' : 's'} waiting '
                  'for the clinic to confirm',
                  _body(
                    t,
                    13,
                    color: orange.fg,
                  ).copyWith(fontWeight: FontWeight.w600),
                  alignment: Alignment.centerLeft,
                ),
              ),
              const SizedBox(width: 12),
              AppIcon(AppGlyph.chevronRight, color: orange.fg, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

/// How much of the patient's own health profile is filled in. This is the
/// only progress the server can back up: the API has no health score, so
/// none is shown.
class ProfileProgress {
  const ProfileProgress(this.steps);

  factory ProfileProgress.of(PatientProfile p) => ProfileProgress([
    ('Profile photo', p.hasPhoto),
    ('Email', p.email != null),
    ('Date of birth', p.dob != null),
    ('Gender', p.gender != null),
    ('Blood group', p.bloodGroup != null),
    ('Address', p.addressLine1 != null || p.city != null),
    ('Emergency contact', p.emergencyPhone != null),
  ]);

  final List<(String, bool)> steps;

  int get done => steps.where((s) => s.$2).length;
  int get total => steps.length;
  bool get complete => done == total;
  double get fraction => done / total;
  int get percent => (fraction * 100).round();

  String get message {
    if (complete) return 'All set! Your profile is complete.';
    if (fraction >= 0.5) return "You're on track! Keep it up.";
    return 'Add a few details to get going.';
  }
}

class DashboardProgressCard extends StatelessWidget {
  const DashboardProgressCard({
    super.key,
    required this.progress,
    required this.onTap,
  });

  final ProfileProgress progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final green = _green(t);
    return _DashCard(
      onTap: onTap,
      color: t.isDark ? null : const Color(0xFFF1FAF5),
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Row(
        children: [
          _Ring(progress: progress, color: green.fg, track: green.bg),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Health Profile Progress', style: _title(t, 13)),
                const SizedBox(height: 3),
                Text(progress.message, style: _body(t, 12)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: green.bg,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.signal_cellular_alt, color: green.fg, size: 15),
                    const SizedBox(width: 5),
                    Text(
                      '${progress.done} of ${progress.total}',
                      style: _title(t, 12, color: green.fg),
                    ),
                  ],
                ),
                Text('details added', style: _body(t, 10.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({
    required this.progress,
    required this.color,
    required this.track,
  });

  final ProfileProgress progress;
  final Color color;
  final Color track;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return SizedBox(
      width: 48,
      height: 48,
      child: CustomPaint(
        painter: _RingPainter(progress.fraction, color, track),
        child: Center(
          child: MediaQuery.withNoTextScaling(
            child: Text(
              '${progress.percent}%',
              style: _title(t, 11, color: color),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.value, this.color, this.track);

  final double value;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(2.5);
    Paint pen(Color c) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = c;
    canvas.drawArc(rect, 0, 2 * math.pi, false, pen(track));
    if (value > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * value,
        false,
        pen(color),
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color || old.track != track;
}

/// The checklist behind "See details". True when the patient wants to edit.
Future<bool> showProgressDetails(
  BuildContext context,
  ProfileProgress progress,
) async {
  final edit = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _ProgressSheet(progress: progress),
  );
  return edit == true;
}

class _ProgressSheet extends StatelessWidget {
  const _ProgressSheet({required this.progress});

  final ProfileProgress progress;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final green = _green(t);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _Ring(progress: progress, color: green.fg, track: green.bg),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Health Profile Progress', style: _title(t, 17)),
                      const SizedBox(height: 2),
                      Text(
                        '${progress.done} of ${progress.total} details added',
                        style: _body(t, 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final (label, done) in progress.steps)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Icon(
                      done ? Icons.check_circle : Icons.radio_button_unchecked,
                      color: done ? green.fg : t.sub,
                      size: 22,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(label, style: _body(t, 14.5, color: t.ink)),
                    ),
                    Text(
                      done ? 'Added' : 'Missing',
                      style: _body(t, 13, color: done ? green.fg : t.sub),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            AppPrimaryButton(
              label: progress.complete ? 'View profile' : 'Complete profile',
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
        ),
      ),
    );
  }
}

/// Four specialty cards across; the rest scroll in from the right.
class DashboardSpecialties extends StatelessWidget {
  const DashboardSpecialties({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final tints = [_rose(t), _green(t), _purple(t), _blue(t)];
    return LayoutBuilder(
      builder: (context, box) {
        final width = (box.maxWidth - 30) / 4;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            children: [
              for (final (i, s) in kDoctorSpecialties.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                SizedBox(
                  width: width,
                  child: _DashCard(
                    onTap: () => context.go('/doctors?spec=${s.id}'),
                    padding: const EdgeInsets.fromLTRB(5, 6, 5, 9),
                    child: Column(
                      children: [
                        Container(
                          width: 38,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: tints[i % 4].bg,
                            borderRadius: BorderRadius.circular(17),
                          ),
                          child: _SpecialtyIcon(
                            id: s.id,
                            glyph: s.glyph,
                            color: tints[i % 4].fg,
                          ),
                        ),
                        const SizedBox(height: 5),
                        _FitText(s.label, _title(t, 12)),
                        const SizedBox(height: 2),
                        _FitText('View doctors', _body(t, 10.5)),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// The dashboard's own heart-with-pulse and hair-follicle drawings; every
/// other specialty uses its normal glyph.
class _SpecialtyIcon extends StatelessWidget {
  const _SpecialtyIcon({
    required this.id,
    required this.glyph,
    required this.color,
  });

  final String id;
  final AppGlyph glyph;
  final Color color;

  @override
  Widget build(BuildContext context) => switch (id) {
    'cardio' => CustomPaint(
      foregroundPainter: _LinePainter(color, _pulse),
      child: AppIcon(AppGlyph.heart, color: color, size: 27),
    ),
    'derma' => CustomPaint(
      size: const Size.square(25),
      painter: _LinePainter(color, _follicle),
    ),
    _ => AppIcon(glyph, color: color, size: 24),
  };

  static Path _pulse() => Path()
    ..moveTo(5, 12)
    ..lineTo(8.5, 12)
    ..lineTo(10.3, 9)
    ..lineTo(12.8, 15)
    ..lineTo(14.5, 12)
    ..lineTo(19, 12);

  static Path _follicle() => Path()
    // Hair, curving up out of the skin.
    ..moveTo(10, 15.5)
    ..cubicTo(10, 9, 11.5, 5, 15.5, 2.5)
    ..cubicTo(14.2, 7, 14, 11, 14, 15.5)
    ..cubicTo(14, 18.3, 10, 18.3, 10, 15.5)
    // Skin on both sides and underneath.
    ..moveTo(7.3, 13)
    ..cubicTo(4, 11.5, 2, 13.5, 2.5, 16)
    ..moveTo(16.7, 13)
    ..cubicTo(20, 11.5, 22, 13.5, 21.5, 16)
    ..moveTo(3, 21)
    ..lineTo(21, 21);
}

/// Strokes a path drawn on the 24px icon grid.
class _LinePainter extends CustomPainter {
  const _LinePainter(this.color, this.path);

  final Color color;
  final Path Function() path;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    canvas.drawPath(
      path(),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.color != color;
}
