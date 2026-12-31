import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_colors.dart';

TextStyle _manrope({
  double? fontSize,
  FontWeight? fontWeight,
  double? letterSpacing,
  double? height,
  Color? color,
}) =>
    TextStyle(
      fontFamily: kFontBody,
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      height: height,
      color: color,
    );

/// Builds the light and dark themes from [AppTokens].
///
/// Type follows the Stitch reference: Manrope throughout, w800 screen
/// titles, w700 section and card titles, w500–w600 body; numbers use
/// [kFontMono] via [AppText.mono]. Buttons and inputs are radius 12, cards 16.
class AppTheme {
  const AppTheme._();

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  /// Small label used above grouped content.
  static TextStyle eyebrow(BuildContext context) {
    final t = AppTokens.of(context);
    return _manrope(fontSize: 12, fontWeight: FontWeight.w600, color: t.sub);
  }

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final t = isDark ? AppTokens.dark : AppTokens.light;

    final scheme = ColorScheme(
      brightness: brightness,
      primary: t.brand,
      onPrimary: t.onAccent,
      primaryContainer: t.brandSoft,
      onPrimaryContainer: t.brand,
      secondary: t.accent,
      onSecondary: t.onMint,
      secondaryContainer: t.field,
      onSecondaryContainer: t.brand,
      tertiary: t.amber,
      onTertiary: t.onAccent,
      tertiaryContainer: t.amberSoft,
      onTertiaryContainer: t.amber,
      surface: t.bg,
      onSurface: t.ink,
      surfaceContainerLowest: t.card,
      surfaceContainerLow: t.card,
      surfaceContainer: t.surface,
      surfaceContainerHigh: t.field,
      surfaceContainerHighest: t.field,
      onSurfaceVariant: t.sub,
      outline: t.fieldLine,
      outlineVariant: t.line,
      error: t.red,
      onError: t.onAccent,
      errorContainer: t.redSoft,
      onErrorContainer: t.red,
    );

    final textTheme = _textTheme(t);
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadii.md),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: kFontBody,
      scaffoldBackgroundColor: t.bg,
      canvasColor: t.bg,
      dividerColor: t.line,
      splashFactory: InkSparkle.splashFactory,
      extensions: <ThemeExtension<dynamic>>[t],
      textTheme: textTheme,
      primaryTextTheme: textTheme,

      appBarTheme: AppBarTheme(
        backgroundColor: t.surface,
        foregroundColor: t.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        shape: Border(bottom: BorderSide(color: t.line)),
        titleTextStyle: _manrope(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: t.ink,
        ),
        systemOverlayStyle: (isDark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark)
            .copyWith(statusBarColor: Colors.transparent),
      ),

      cardTheme: CardThemeData(
        color: t.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          side: BorderSide(color: t.line),
        ),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: t.brand,
          foregroundColor: t.onAccent,
          disabledBackgroundColor: t.field,
          disabledForegroundColor: t.sub,
          minimumSize: const Size.fromHeight(50),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          elevation: 0,
          textStyle: _manrope(fontSize: 15, fontWeight: FontWeight.w700),
          shape: buttonShape,
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: t.brand,
          foregroundColor: t.onAccent,
          elevation: 0,
          minimumSize: const Size.fromHeight(50),
          textStyle: _manrope(fontSize: 15, fontWeight: FontWeight.w700),
          shape: buttonShape,
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: t.ink,
          backgroundColor: t.card,
          minimumSize: const Size.fromHeight(50),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          side: BorderSide(color: t.fieldLine),
          textStyle: _manrope(fontSize: 14, fontWeight: FontWeight.w600),
          shape: buttonShape,
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: t.brand,
          textStyle: _manrope(fontSize: 13.5, fontWeight: FontWeight.w700),
          shape: buttonShape,
        ),
      ),

      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: t.ink),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: t.field,
        hintStyle: _manrope(fontSize: 15, fontWeight: FontWeight.w500, color: t.sub),
        labelStyle: _manrope(fontSize: 14, fontWeight: FontWeight.w500, color: t.sub),
        floatingLabelStyle:
            _manrope(fontSize: 14, fontWeight: FontWeight.w600, color: t.brand),
        prefixStyle: _manrope(fontSize: 15, fontWeight: FontWeight.w600, color: t.ink),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: _inputBorder(t.fieldLine),
        enabledBorder: _inputBorder(t.fieldLine),
        disabledBorder: _inputBorder(t.line),
        focusedBorder: _inputBorder(t.brand, width: 1.6),
        errorBorder: _inputBorder(t.red),
        focusedErrorBorder: _inputBorder(t.red, width: 1.6),
      ),

      textSelectionTheme: TextSelectionThemeData(
        cursorColor: t.brand,
        selectionHandleColor: t.brand,
        selectionColor: t.brand.withValues(alpha: 0.25),
      ),

      chipTheme: ChipThemeData(
        backgroundColor: t.field,
        selectedColor: t.brand,
        side: BorderSide(color: t.fieldLine),
        labelStyle: _manrope(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: t.ink,
        ),
        shape: const StadiumBorder(),
      ),

      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: t.navBg,
        selectedItemColor: t.brand,
        unselectedItemColor: t.sub,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        showUnselectedLabels: true,
      ),

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: t.navBg,
        indicatorColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 64,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => _manrope(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: states.contains(WidgetState.selected) ? t.brand : t.sub,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected) ? t.brand : t.sub,
          ),
        ),
      ),

      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: t.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: t.fieldLine,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.xl),
          ),
        ),
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: t.card,
        surfaceTintColor: Colors.transparent,
        titleTextStyle:
            _manrope(fontSize: 18, fontWeight: FontWeight.w700, color: t.ink),
        contentTextStyle: _manrope(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          height: 1.5,
          color: t.sub,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.xl),
        ),
      ),

      datePickerTheme: DatePickerThemeData(
        backgroundColor: t.card,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: t.brand,
        headerForegroundColor: t.onAccent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.xl),
        ),
      ),

      timePickerTheme: TimePickerThemeData(
        backgroundColor: t.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.xl),
        ),
      ),

      popupMenuTheme: PopupMenuThemeData(
        color: t.card,
        surfaceTintColor: Colors.transparent,
        textStyle: _manrope(fontSize: 14, fontWeight: FontWeight.w600, color: t.ink),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          side: BorderSide(color: t.line),
        ),
      ),

      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? t.field : AppColorsLight.ink,
        contentTextStyle: _manrope(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: isDark ? t.ink : Colors.white,
        ),
        actionTextColor: t.accent,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
      ),

      dividerTheme: DividerThemeData(color: t.line, thickness: 1, space: 1),
      iconTheme: IconThemeData(color: t.ink, size: 22),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: t.brand,
        linearTrackColor: t.field,
        circularTrackColor: Colors.transparent,
      ),

      listTileTheme: ListTileThemeData(
        iconColor: t.brand,
        textColor: t.ink,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
      ),

      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? t.brand : Colors.transparent,
        ),
        checkColor: WidgetStateProperty.all(t.onAccent),
        side: BorderSide(color: t.fieldLine, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),

      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? t.brand : t.fieldLine,
        ),
      ),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? t.onAccent : t.sub,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? t.brand : t.field,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? t.brand : t.fieldLine,
        ),
      ),

      tabBarTheme: TabBarThemeData(
        labelColor: t.brand,
        unselectedLabelColor: t.sub,
        indicatorColor: t.brand,
        dividerColor: t.line,
        labelStyle: _manrope(fontSize: 14, fontWeight: FontWeight.w700),
        unselectedLabelStyle: _manrope(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    );
  }

  static OutlineInputBorder _inputBorder(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadii.md),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  static TextTheme _textTheme(AppTokens t) {
    TextStyle h(double size, FontWeight weight, {Color? color}) => _manrope(
          fontSize: size,
          fontWeight: weight,
          letterSpacing: -0.01 * size,
          height: 1.25,
          color: color ?? t.ink,
        );

    TextStyle b(double size, FontWeight weight, {Color? color}) => _manrope(
          fontSize: size,
          fontWeight: weight,
          height: 1.45,
          color: color ?? t.ink,
        );

    return TextTheme(
      displayLarge: h(32, FontWeight.w800),
      displayMedium: h(28, FontWeight.w800),
      displaySmall: h(26, FontWeight.w800),
      // Screen titles ("Find Doctors", "Health Store", "My Health").
      headlineLarge: h(22, FontWeight.w800),
      headlineMedium: h(20, FontWeight.w800),
      // Section titles ("Upcoming appointment", "Family members").
      headlineSmall: h(18, FontWeight.w700),
      titleLarge: h(17, FontWeight.w700),
      // Card titles ("Dr. Ananya Sharma").
      titleMedium: h(16, FontWeight.w700),
      titleSmall: h(14, FontWeight.w700),
      bodyLarge: b(15, FontWeight.w500),
      bodyMedium: b(14, FontWeight.w500),
      bodySmall: b(12.5, FontWeight.w500, color: t.sub),
      labelLarge: b(14, FontWeight.w600),
      labelMedium: b(12.5, FontWeight.w600, color: t.sub),
      labelSmall: b(11, FontWeight.w600, color: t.sub),
    );
  }
}
