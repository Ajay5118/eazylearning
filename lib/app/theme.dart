import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// App-wide visual language: a calm, modern, high-contrast dark surface with
/// an energetic accent — tuned for full-bleed, story-style lesson steps.
class AppTheme {
  static const Color _seed = AppColors.buttonPurpleStart;
  static const Color accent = AppColors.cardGoldStart;
  static const Color warn = AppColors.error;

  static ThemeData get dark {
    final scheme = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: Brightness.dark,
    ).copyWith(
      secondary: accent,
      surface: AppColors.darkSurface,
      primary: AppColors.buttonPurpleStart,
      error: AppColors.error,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.darkBg,
      textTheme: GoogleFonts.nunitoTextTheme(ThemeData.dark().textTheme).apply(
        bodyColor: AppColors.darkTextPrimary,
        displayColor: AppColors.darkTextPrimary,
      ),
    );

    return base.copyWith(
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: AppColors.darkSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.darkSurface,
        indicatorColor: AppColors.buttonPurpleStart.withValues(alpha: 0.32),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            color: states.contains(WidgetState.selected)
                ? AppColors.cardGoldStart
                : AppColors.darkTextSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? AppColors.cardGoldStart
                : AppColors.darkTextSecondary,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16)),
          textStyle:
              const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  /// Gradient used behind lesson steps to give the feed a lively, alive feel.
  static const List<List<Color>> stepGradients = [
    [AppColors.bgBase, Color(0x33230A3E)],
    [Color(0xFF16051F), Color(0x33A40869)],
    [Color(0xFF230A3E), AppColors.bgBase],
    [Color(0xFF1C1024), Color(0x33230A3E)],
    [AppColors.bgBase, Color(0x338C48CD)],
  ];

  static LinearGradient gradientFor(int index) {
    final pair = stepGradients[index % stepGradients.length];
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: pair,
    );
  }
}
