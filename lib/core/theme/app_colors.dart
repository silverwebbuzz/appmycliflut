import 'package:flutter/material.dart';

/// Font families bundled in `assets/fonts/` and registered in pubspec.yaml.
///
/// The Stitch reference sets every heading and UI label in Manrope, and uses
/// a monospace face for numbers that should line up or read as data: prices,
/// times, dates, tokens, order and invoice numbers. Referenced by family name
/// so nothing is fetched at runtime.
const String kFontHeading = 'Manrope';
const String kFontBody = 'Manrope';
const String kFontMono = 'JetBrainsMono';

/// Design tokens for the eClinicPro patient app, transcribed from the Google
/// Stitch reference (document/stitch-reference, 31 screens).
///
/// The system is a deep clinical green on a cool lavender-white page:
///
/// * `brand` — the primary green for filled buttons, links, active tabs.
/// * `accent` — the bright mint used on the dark hero cards ("Join Call",
///   "Checkout", "Upload Rx") and in the logo.
/// * `field` — the lavender tint behind inputs, search bars, segmented
///   tracks and tonal (secondary) buttons.
/// * Soft tones for pills and icon tiles: green (`brandSoft`), bright green
///   (`okSoft`, "Paid", "Active"), blue (`infoSoft`), peach (`amberSoft`,
///   "Pending") and red (`redSoft`, sign out / errors).
///
/// Read these through [AppTokens] off the current [Theme] so a widget follows
/// light/dark automatically:
///
/// ```dart
/// final t = AppTokens.of(context);
/// Container(color: t.card, ...);
/// ```
///
/// The `static const` members on [AppColors] are the *light* values only.
class AppColorsLight {
  const AppColorsLight._();

  static const bg = Color(0xFFF7F9FF);
  static const surface = Color(0xFFFFFFFF);
  static const card = Color(0xFFFFFFFF);
  static const ink = Color(0xFF111C2D);
  static const sub = Color(0xFF4A5567);
  static const line = Color(0xFFD9DEE8);
  static const brand = Color(0xFF00634A);
  static const brandDeep = Color(0xFF0F2A2C);
  static const brandSoft = Color(0xFFE1F5EC);
  static const accent = Color(0xFF34C08C);
  static const onMint = Color(0xFF062B1F);
  static const field = Color(0xFFEEF2FD);
  static const fieldLine = Color(0xFFC6CDDB);
  static const amber = Color(0xFF8A4B00);
  static const amberSoft = Color(0xFFFFDCC7);
  static const chip = Color(0xFFEEF2FD);
  static const navBg = Color(0xFFFFFFFF);
  static const red = Color(0xFF93000A);
  static const redSoft = Color(0xFFFFDAD6);
  static const ok = Color(0xFF00391C);
  static const okSoft = Color(0xFF9DF0B0);
  static const info = Color(0xFF1B3B6F);
  static const infoSoft = Color(0xFFD5E3FF);
  static const onBrand = Color(0xFFF1FBF6);
  static const onAccent = Color(0xFFFFFFFF);

  static const heroGradient = <Color>[Color(0xFF10292D), Color(0xFF177A5C)];

  /// Stitch cards sit on a hairline border with only a whisper of shadow.
  static const shadow = <BoxShadow>[
    BoxShadow(color: Color(0x0A111C2D), offset: Offset(0, 1), blurRadius: 3),
  ];
}

/// Dark counterparts of [AppColorsLight].
///
/// Stitch ships light screens only. These keep the same hues and roles, tuned
/// for contrast on a green-black page: the brand becomes a light mint (with
/// dark text on filled buttons), surfaces step up in lightness instead of
/// relying on shadows, and every soft tone is a deep, low-chroma version of
/// its light pill so text on it stays readable.
class AppColorsDark {
  const AppColorsDark._();

  static const bg = Color(0xFF0C1412);
  static const surface = Color(0xFF131C1A);
  static const card = Color(0xFF17211F);
  static const ink = Color(0xFFE3ECE8);
  static const sub = Color(0xFF9DABA6);
  static const line = Color(0xFF2A3633);
  static const brand = Color(0xFF63D6A8);
  static const brandDeep = Color(0xFF0A2421);
  static const brandSoft = Color(0xFF16382F);
  static const accent = Color(0xFF41D29C);
  static const onMint = Color(0xFF00281A);
  static const field = Color(0xFF1C2725);
  static const fieldLine = Color(0xFF34423E);
  static const amber = Color(0xFFF2B27C);
  static const amberSoft = Color(0xFF45301E);
  static const chip = Color(0xFF1C2725);
  static const navBg = Color(0xFF131C1A);
  static const red = Color(0xFFFFB4AB);
  static const redSoft = Color(0xFF4A1E1B);
  static const ok = Color(0xFFA6F2B7);
  static const okSoft = Color(0xFF1B4729);
  static const info = Color(0xFFB2C9F5);
  static const infoSoft = Color(0xFF1C2E49);
  static const onBrand = Color(0xFFEBFAF3);
  static const onAccent = Color(0xFF00291C);

  static const heroGradient = <Color>[Color(0xFF0B2624), Color(0xFF125C47)];

  static const shadow = <BoxShadow>[
    BoxShadow(color: Color(0x33000000), offset: Offset(0, 1), blurRadius: 3),
  ];
}

/// Light-mode token constants, usable in `const` contexts.
class AppColors {
  const AppColors._();

  static const bg = AppColorsLight.bg;
  static const surface = AppColorsLight.surface;
  static const card = AppColorsLight.card;
  static const ink = AppColorsLight.ink;
  static const sub = AppColorsLight.sub;
  static const line = AppColorsLight.line;
  static const brand = AppColorsLight.brand;
  static const brandDeep = AppColorsLight.brandDeep;
  static const brandSoft = AppColorsLight.brandSoft;
  static const accent = AppColorsLight.accent;
  static const amber = AppColorsLight.amber;
  static const amberSoft = AppColorsLight.amberSoft;
  static const chip = AppColorsLight.chip;
  static const navBg = AppColorsLight.navBg;
  static const red = AppColorsLight.red;
  static const redSoft = AppColorsLight.redSoft;
  static const onBrand = AppColorsLight.onBrand;
  static const onAccent = AppColorsLight.onAccent;
  static const shadow = AppColorsLight.shadow;
}

/// Theme-aware access to the design tokens.
@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    required this.bg,
    required this.surface,
    required this.card,
    required this.ink,
    required this.sub,
    required this.line,
    required this.brand,
    required this.brandDeep,
    required this.brandSoft,
    required this.accent,
    required this.onMint,
    required this.field,
    required this.fieldLine,
    required this.amber,
    required this.amberSoft,
    required this.chip,
    required this.navBg,
    required this.red,
    required this.redSoft,
    required this.ok,
    required this.okSoft,
    required this.info,
    required this.infoSoft,
    required this.onBrand,
    required this.onAccent,
    required this.heroGradient,
    required this.shadow,
  });

  /// Page background.
  final Color bg;

  /// App bars, the tab bar and sticky bottom bars.
  final Color surface;
  final Color card;
  final Color ink;
  final Color sub;
  final Color line;
  final Color brand;
  final Color brandDeep;
  final Color brandSoft;
  final Color accent;

  /// Text and icons on [accent].
  final Color onMint;

  /// Input / search / tonal-button fill, and its border.
  final Color field;
  final Color fieldLine;
  final Color amber;
  final Color amberSoft;
  final Color chip;
  final Color navBg;
  final Color red;
  final Color redSoft;
  final Color ok;
  final Color okSoft;
  final Color info;
  final Color infoSoft;

  /// Text on the dark gradient hero.
  final Color onBrand;

  /// Text and icons on a filled [brand] button.
  final Color onAccent;
  final List<Color> heroGradient;
  final List<BoxShadow> shadow;

  static const light = AppTokens(
    bg: AppColorsLight.bg,
    surface: AppColorsLight.surface,
    card: AppColorsLight.card,
    ink: AppColorsLight.ink,
    sub: AppColorsLight.sub,
    line: AppColorsLight.line,
    brand: AppColorsLight.brand,
    brandDeep: AppColorsLight.brandDeep,
    brandSoft: AppColorsLight.brandSoft,
    accent: AppColorsLight.accent,
    onMint: AppColorsLight.onMint,
    field: AppColorsLight.field,
    fieldLine: AppColorsLight.fieldLine,
    amber: AppColorsLight.amber,
    amberSoft: AppColorsLight.amberSoft,
    chip: AppColorsLight.chip,
    navBg: AppColorsLight.navBg,
    red: AppColorsLight.red,
    redSoft: AppColorsLight.redSoft,
    ok: AppColorsLight.ok,
    okSoft: AppColorsLight.okSoft,
    info: AppColorsLight.info,
    infoSoft: AppColorsLight.infoSoft,
    onBrand: AppColorsLight.onBrand,
    onAccent: AppColorsLight.onAccent,
    heroGradient: AppColorsLight.heroGradient,
    shadow: AppColorsLight.shadow,
  );

  static const dark = AppTokens(
    bg: AppColorsDark.bg,
    surface: AppColorsDark.surface,
    card: AppColorsDark.card,
    ink: AppColorsDark.ink,
    sub: AppColorsDark.sub,
    line: AppColorsDark.line,
    brand: AppColorsDark.brand,
    brandDeep: AppColorsDark.brandDeep,
    brandSoft: AppColorsDark.brandSoft,
    accent: AppColorsDark.accent,
    onMint: AppColorsDark.onMint,
    field: AppColorsDark.field,
    fieldLine: AppColorsDark.fieldLine,
    amber: AppColorsDark.amber,
    amberSoft: AppColorsDark.amberSoft,
    chip: AppColorsDark.chip,
    navBg: AppColorsDark.navBg,
    red: AppColorsDark.red,
    redSoft: AppColorsDark.redSoft,
    ok: AppColorsDark.ok,
    okSoft: AppColorsDark.okSoft,
    info: AppColorsDark.info,
    infoSoft: AppColorsDark.infoSoft,
    onBrand: AppColorsDark.onBrand,
    onAccent: AppColorsDark.onAccent,
    heroGradient: AppColorsDark.heroGradient,
    shadow: AppColorsDark.shadow,
  );

  /// Tokens for the theme in scope. Falls back to [light] if the extension
  /// is missing, so a widget used outside the app theme still renders.
  static AppTokens of(BuildContext context) =>
      Theme.of(context).extension<AppTokens>() ?? light;

  bool get isDark => bg.computeLuminance() < 0.2;

  @override
  AppTokens copyWith({
    Color? bg,
    Color? surface,
    Color? card,
    Color? ink,
    Color? sub,
    Color? line,
    Color? brand,
    Color? brandDeep,
    Color? brandSoft,
    Color? accent,
    Color? onMint,
    Color? field,
    Color? fieldLine,
    Color? amber,
    Color? amberSoft,
    Color? chip,
    Color? navBg,
    Color? red,
    Color? redSoft,
    Color? ok,
    Color? okSoft,
    Color? info,
    Color? infoSoft,
    Color? onBrand,
    Color? onAccent,
    List<Color>? heroGradient,
    List<BoxShadow>? shadow,
  }) {
    return AppTokens(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      card: card ?? this.card,
      ink: ink ?? this.ink,
      sub: sub ?? this.sub,
      line: line ?? this.line,
      brand: brand ?? this.brand,
      brandDeep: brandDeep ?? this.brandDeep,
      brandSoft: brandSoft ?? this.brandSoft,
      accent: accent ?? this.accent,
      onMint: onMint ?? this.onMint,
      field: field ?? this.field,
      fieldLine: fieldLine ?? this.fieldLine,
      amber: amber ?? this.amber,
      amberSoft: amberSoft ?? this.amberSoft,
      chip: chip ?? this.chip,
      navBg: navBg ?? this.navBg,
      red: red ?? this.red,
      redSoft: redSoft ?? this.redSoft,
      ok: ok ?? this.ok,
      okSoft: okSoft ?? this.okSoft,
      info: info ?? this.info,
      infoSoft: infoSoft ?? this.infoSoft,
      onBrand: onBrand ?? this.onBrand,
      onAccent: onAccent ?? this.onAccent,
      heroGradient: heroGradient ?? this.heroGradient,
      shadow: shadow ?? this.shadow,
    );
  }

  @override
  AppTokens lerp(covariant AppTokens? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppTokens(
      bg: l(bg, other.bg),
      surface: l(surface, other.surface),
      card: l(card, other.card),
      ink: l(ink, other.ink),
      sub: l(sub, other.sub),
      line: l(line, other.line),
      brand: l(brand, other.brand),
      brandDeep: l(brandDeep, other.brandDeep),
      brandSoft: l(brandSoft, other.brandSoft),
      accent: l(accent, other.accent),
      onMint: l(onMint, other.onMint),
      field: l(field, other.field),
      fieldLine: l(fieldLine, other.fieldLine),
      amber: l(amber, other.amber),
      amberSoft: l(amberSoft, other.amberSoft),
      chip: l(chip, other.chip),
      navBg: l(navBg, other.navBg),
      red: l(red, other.red),
      redSoft: l(redSoft, other.redSoft),
      ok: l(ok, other.ok),
      okSoft: l(okSoft, other.okSoft),
      info: l(info, other.info),
      infoSoft: l(infoSoft, other.infoSoft),
      onBrand: l(onBrand, other.onBrand),
      onAccent: l(onAccent, other.onAccent),
      heroGradient: [
        for (var i = 0; i < heroGradient.length; i++)
          l(heroGradient[i], other.heroGradient[i]),
      ],
      shadow: BoxShadow.lerpList(shadow, other.shadow, t)!,
    );
  }
}

/// Decoration helpers for the recurring Stitch surfaces.
extension AppTokensDecoration on AppTokens {
  /// The standard card: white fill, 1px hairline border, radius 16.
  BoxDecoration get cardDecoration => BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: line),
        boxShadow: shadow,
      );

  /// The tinted inner panel inside cards ("Consultation fee · Next
  /// available", "Date & Time · Visit Type", Rx lines).
  BoxDecoration get insetDecoration => BoxDecoration(
        color: field,
        borderRadius: BorderRadius.circular(AppRadii.md),
      );

  /// The dark teal→green gradient hero (upcoming appointment, store promo,
  /// floating cart bar, active plan).
  BoxDecoration heroDecoration({double radius = AppRadii.lg}) => BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: heroGradient,
        ),
        borderRadius: BorderRadius.circular(radius),
        boxShadow: shadow,
      );
}

/// Corner radii from the Stitch reference: cards 16, buttons and inputs 12,
/// inset panels 12, hero cards 18, pills fully rounded.
class AppRadii {
  const AppRadii._();

  static const sm = 10.0;
  static const md = 12.0;
  static const card = 16.0;
  static const lg = 18.0;
  static const xl = 20.0;
  static const pill = 999.0;
}

/// Shared text helpers for the monospace data style.
class AppText {
  const AppText._();

  /// Monospace numerals: prices, times, tokens, IDs.
  static TextStyle mono({
    double size = 14,
    FontWeight weight = FontWeight.w500,
    Color? color,
    double? letterSpacing,
  }) =>
      TextStyle(
        fontFamily: kFontMono,
        // The mono face has no ₹; fall back to Manrope for it.
        fontFamilyFallback: const [kFontBody],
        fontSize: size,
        fontWeight: weight,
        color: color,
        letterSpacing: letterSpacing,
      );
}
