import 'package:flutter/material.dart';

/// Design tokens for the "Hyper-Saturated Fluid" visual system.
abstract final class AppColors {
  static const Color cyberYellow = Color(0xFFFDE047);
  static const Color onyx = Color(0xFF0A0A0A);
  static const Color charcoal = Color(0xFF171717);
  static const Color gray = Color(0xFF262626);
  static const Color white = Color(0xFFFFFFFF);

  static const Color glassFill = Color(0x1AFFFFFF); // white 10%
  static const Color glassBorder = Color(0x33FFFFFF); // white 20%
  static const Color glassDarkTint = Color(
    0xB80A0A0A,
  ); // dark tint for contrast
  static const Color subHeaderOnYellow = Color(0xCC0A0A0A); // 80% opacity
  static const Color subHeaderOnDark = Color(0xCCFFFFFF); // 80% opacity
}

abstract final class AppRadii {
  static const double heroBottomLeft = 40;
  static const double heroBottomRight = 120;
  static const double glassCard = 32;
  static const double pill = 999;
}

abstract final class AppMotion {
  static const Curve entranceCurve = Cubic(0.22, 1, 0.36, 1);
  static const Duration entranceDuration = Duration(milliseconds: 520);
  static const Duration pressScaleDuration = Duration(milliseconds: 110);
  static const double pressedScale = 0.95;
}

abstract final class AppTheme {
  static const String fontFamily = 'Inter';

  static ThemeData dark() {
    const colorScheme = ColorScheme.dark(
      primary: AppColors.cyberYellow,
      onPrimary: AppColors.onyx,
      secondary: AppColors.cyberYellow,
      onSecondary: AppColors.onyx,
      surface: AppColors.charcoal,
      onSurface: AppColors.white,
      error: Color(0xFFF87171),
      onError: AppColors.onyx,
    );

    final baseTextTheme = ThemeData.dark(useMaterial3: true).textTheme.apply(
      fontFamily: fontFamily,
      bodyColor: AppColors.white,
      displayColor: AppColors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: fontFamily,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.onyx,
      canvasColor: AppColors.onyx,
      textTheme: baseTextTheme.copyWith(
        displayLarge: baseTextTheme.displayLarge?.copyWith(
          fontSize: 72,
          fontWeight: FontWeight.w700,
          letterSpacing: -2.8,
          height: 1.0,
        ),
        headlineLarge: baseTextTheme.headlineLarge?.copyWith(
          fontSize: 36,
          fontWeight: FontWeight.w800,
          letterSpacing: -1.2,
          height: 1.06,
        ),
        titleMedium: baseTextTheme.titleMedium?.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w500,
          height: 1.3,
        ),
        bodyMedium: baseTextTheme.bodyMedium?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          height: 1.45,
        ),
        labelSmall: baseTextTheme.labelSmall?.copyWith(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.4,
          height: 1.2,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.onyx,
        foregroundColor: AppColors.white,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: const CardThemeData(
        color: AppColors.charcoal,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(24)),
        ),
      ),
      dividerColor: AppColors.gray,
    );
  }
}
