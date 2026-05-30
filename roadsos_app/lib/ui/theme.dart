import 'package:flutter/material.dart';

// ─────────────────────────────────────────────
//  RoadSoS Design Tokens — Material 3
// ─────────────────────────────────────────────

class RoadSoSColors {
  // Core backgrounds
  static const bgDeep      = Color(0xFF050A14);
  static const bgCard      = Color(0xFF0C1524);
  static const bgElevated  = Color(0xFF132038);
  static const bgSheet     = Color(0xFF1A2E4F);

  // Accent
  static const accentRed    = Color(0xFFF53B3B);
  static const accentAmber  = Color(0xFFFFC107);
  static const accentTeal   = Color(0xFF00D4AA);
  static const accentPurple = Color(0xFFB869FF);
  static const accentBlue   = Color(0xFF4FC3F7);

  // Dim / Container
  static const redDim    = Color(0xFF3D1010);
  static const amberDim  = Color(0xFF3D2E00);
  static const tealDim   = Color(0xFF003D31);
  static const purpleDim = Color(0xFF2A0D4A);

  // Text
  static const textPrimary   = Color(0xFFEDF2FF);
  static const textSecondary = Color(0xFF7B8DB0);
  static const textMuted     = Color(0xFF3D5080);

  // Border
  static const border       = Color(0xFF1D2D4A);
  static const borderBright = Color(0xFF2A4070);
}

class RoadSoSTheme {
  static ThemeData get dark {
    final base = ColorScheme.fromSeed(
      seedColor: RoadSoSColors.accentRed,
      brightness: Brightness.dark,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: base.copyWith(
        surface:          RoadSoSColors.bgCard,
        onSurface:        RoadSoSColors.textPrimary,
        primary:          RoadSoSColors.accentRed,
        onPrimary:        Colors.white,
        secondary:        RoadSoSColors.accentTeal,
        onSecondary:      Colors.white,
        tertiary:         RoadSoSColors.accentAmber,
        error:            RoadSoSColors.accentRed,
        surfaceContainerHighest: RoadSoSColors.bgElevated,
      ),
      scaffoldBackgroundColor: RoadSoSColors.bgDeep,
      fontFamily: 'Inter',
      appBarTheme: const AppBarTheme(
        backgroundColor: RoadSoSColors.bgCard,
        foregroundColor: RoadSoSColors.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          fontWeight: FontWeight.w800,
          fontSize: 18,
          color: RoadSoSColors.textPrimary,
          letterSpacing: -0.3,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: RoadSoSColors.bgCard,
        indicatorColor: RoadSoSColors.redDim,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: RoadSoSColors.accentRed, size: 24);
          }
          return const IconThemeData(color: RoadSoSColors.textMuted, size: 24);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? RoadSoSColors.accentRed : RoadSoSColors.textMuted,
          );
        }),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: RoadSoSColors.bgElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: RoadSoSColors.border),
        ),
        margin: EdgeInsets.zero,
      ),
      dividerColor: RoadSoSColors.border,
      dividerTheme: const DividerThemeData(
        color: RoadSoSColors.border,
        thickness: 1,
        space: 0,
      ),
      textTheme: const TextTheme(
        displayLarge:  TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w800, color: RoadSoSColors.textPrimary),
        headlineLarge: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700, color: RoadSoSColors.textPrimary),
        headlineMedium:TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700, color: RoadSoSColors.textPrimary),
        titleLarge:    TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700, color: RoadSoSColors.textPrimary, fontSize: 18),
        titleMedium:   TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, color: RoadSoSColors.textPrimary, fontSize: 14),
        titleSmall:    TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, color: RoadSoSColors.textSecondary, fontSize: 12),
        bodyLarge:     TextStyle(fontFamily: 'Inter', color: RoadSoSColors.textPrimary, fontSize: 15),
        bodyMedium:    TextStyle(fontFamily: 'Inter', color: RoadSoSColors.textSecondary, fontSize: 13),
        bodySmall:     TextStyle(fontFamily: 'Inter', color: RoadSoSColors.textMuted, fontSize: 11),
        labelLarge:    TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700, fontSize: 13),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: RoadSoSColors.bgElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: RoadSoSColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: RoadSoSColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: RoadSoSColors.accentRed),
        ),
        hintStyle: const TextStyle(color: RoadSoSColors.textMuted),
        labelStyle: const TextStyle(color: RoadSoSColors.textSecondary),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: RoadSoSColors.bgElevated,
        contentTextStyle: TextStyle(color: RoadSoSColors.textPrimary),
      ),
    );
  }
}
