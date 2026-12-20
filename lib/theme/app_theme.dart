import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Semantic Design Tokens mirrored from Food Basket DESIGN.md
/// Calm, tactile, editorial grocery aesthetic — zero gradients, zero neon.
class AppColors {
  static const Color canvas = Color(0xFFF9F8F5);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color subtle = Color(0xFFF3F1EC);

  static const Color brand = Color(0xFF0F3E2E);
  static const Color brandHover = Color(0xFF14523D);
  static const Color brandSoft = Color(0xFFE6F0EC);

  static const Color ink = Color(0xFF141916);
  static const Color inkSecondary = Color(0xFF4B5550);
  static const Color inkMuted = Color(0xFF6F7A74);
  static const Color inkInverse = Color(0xFFFFFFFF);

  static const Color line = Color(0xFFE5E2DA);
  static const Color lineStrong = Color(0xFFD2CEC3);

  static const Color statusSuccess = Color(0xFF1A7F4B);
  static const Color statusSuccessBg = Color(0xFFEAF6EF);
  static const Color statusWarning = Color(0xFFB45309);
  static const Color statusWarningBg = Color(0xFFFEF3C7);
  static const Color statusDanger = Color(0xFFB91C1C);
  static const Color statusDangerBg = Color(0xFFFEE2E2);
}

class AppTheme {
  static ThemeData light() {
    final figtreeFamily = GoogleFonts.figtree().fontFamily;
    final baseText = ThemeData.light(useMaterial3: true).textTheme.apply(
      fontFamily: figtreeFamily,
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
    );

    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.canvas,
      colorScheme: const ColorScheme.light(
        primary: AppColors.brand,
        onPrimary: AppColors.inkInverse,
        secondary: AppColors.brandHover,
        onSecondary: AppColors.inkInverse,
        surface: AppColors.surface,
        onSurface: AppColors.ink,
        error: AppColors.statusDanger,
        onError: AppColors.inkInverse,
        outline: AppColors.line,
      ),
      textTheme: baseText.copyWith(
        headlineMedium: baseText.headlineMedium?.copyWith(
          fontSize: 28,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.5,
          height: 1.15,
        ),
        titleLarge: baseText.titleLarge?.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
          height: 1.2,
        ),
        titleMedium: baseText.titleMedium?.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          height: 1.3,
        ),
        bodyMedium: baseText.bodyMedium?.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w400,
          height: 1.5,
        ),
        bodySmall: baseText.bodySmall?.copyWith(
          fontSize: 13,
          color: AppColors.inkSecondary,
          height: 1.4,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.canvas,
        foregroundColor: AppColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: GoogleFonts.figtree(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: AppColors.ink,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.line, width: 1),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.brand,
          foregroundColor: AppColors.inkInverse,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: GoogleFonts.figtree(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.ink,
          backgroundColor: AppColors.surface,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          side: const BorderSide(color: AppColors.lineStrong),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: GoogleFonts.figtree(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: GoogleFonts.figtree(fontSize: 14, color: AppColors.inkMuted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.lineStrong),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.lineStrong),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.brand, width: 1.5),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.line,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
