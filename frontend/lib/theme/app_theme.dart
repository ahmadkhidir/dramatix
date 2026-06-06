/// Dramatix theme configuration.
///
/// Light and dark Material themes using brand color tokens
/// from app_colors.dart. Typography uses Google Fonts:
/// - Headings: Playfair Display (dramatic, theatrical)
/// - Body/UI: Inter (clean, readable sans-serif)
///
/// The Director's Mindset metaphor informs all theme choices.
library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Application theme definitions for light and dark modes.
class AppTheme {
  AppTheme._();

  /// Shared text theme using Google Fonts.
  ///
  /// Playfair Display for headings (display, headline, title).
  /// Inter for body text (body, label).
  static TextTheme _buildTextTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final color = isDark ? Colors.white : AppColors.backstageBlack;
    final bodyColor = isDark ? Colors.white70 : AppColors.sceneGray;

    return TextTheme(
      displayLarge: GoogleFonts.playfairDisplay(
        fontSize: 32,
        fontWeight: FontWeight.bold,
        color: color,
      ),
      headlineLarge: GoogleFonts.playfairDisplay(
        fontSize: 28,
        fontWeight: FontWeight.bold,
        color: color,
      ),
      headlineMedium: GoogleFonts.playfairDisplay(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        color: color,
      ),
      titleLarge: GoogleFonts.inter(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: color,
      ),
      titleMedium: GoogleFonts.inter(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: color,
      ),
      bodyLarge: GoogleFonts.inter(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        color: color,
      ),
      bodyMedium: GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: bodyColor,
      ),
      bodySmall: GoogleFonts.inter(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: bodyColor,
      ),
      labelLarge: GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: color,
      ),
      labelMedium: GoogleFonts.inter(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: bodyColor,
      ),
    );
  }

  /// Light theme using Script White backgrounds and Backstage Black text.
  static final ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.dramaticCrimson,
      brightness: Brightness.light,
      primary: AppColors.dramaticCrimson,
      secondary: AppColors.stageGold,
      surface: AppColors.scriptWhite,
      error: AppColors.errorRed,
    ),
    scaffoldBackgroundColor: AppColors.scriptWhite,
    textTheme: _buildTextTheme(Brightness.light),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.scriptWhite,
      foregroundColor: AppColors.backstageBlack,
      elevation: 0,
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: AppColors.scriptWhite,
      selectedItemColor: AppColors.dramaticCrimson,
      unselectedItemColor: AppColors.sceneGray,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.dramaticCrimson,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      ),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.scriptWhite,
      selectedColor: AppColors.dramaticCrimson.withValues(alpha: 0.15),
      labelStyle: const TextStyle(color: AppColors.backstageBlack),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
      ),
    ),
  );

  /// Dark theme using Backstage Black backgrounds.
  static final ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.dramaticCrimson,
      brightness: Brightness.dark,
      primary: AppColors.dramaticCrimson,
      secondary: AppColors.stageGold,
      surface: AppColors.backstageBlack,
      error: AppColors.errorRed,
    ),
    scaffoldBackgroundColor: AppColors.backstageBlack,
    textTheme: _buildTextTheme(Brightness.dark),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.backstageBlack,
      foregroundColor: Colors.white,
      elevation: 0,
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: AppColors.backstageBlack,
      selectedItemColor: AppColors.dramaticCrimson,
      unselectedItemColor: AppColors.sceneGray,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.dramaticCrimson,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      ),
    ),
  );
}
