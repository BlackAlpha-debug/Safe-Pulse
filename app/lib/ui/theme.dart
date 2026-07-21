import 'package:flutter/material.dart';

class LifePulseColors {
  static const background = Color(0xFF0D0D0D);
  static const surface = Color(0xFF131313);
  static const surfaceDim = Color(0xFF131313);
  static const surfaceContainer = Color(0xFF201F1F);
  static const surfaceContainerLow = Color(0xFF1C1B1B);
  static const surfaceContainerHigh = Color(0xFF2A2A2A);
  static const surfaceContainerHighest = Color(0xFF353534);
  static const surfaceBright = Color(0xFF3A3939);

  static const primary = Color(0xFFFFFFFF);
  static const onPrimary = Color(0xFF2F3131);
  static const primaryContainer = Color(0xFFE2E2E2);
  static const onPrimaryContainer = Color(0xFF636565);

  static const secondary = Color(0xFFFFB4AA);
  static const onSecondary = Color(0xFF690003);
  static const secondaryContainer = Color(0xFFC5020B);
  static const onSecondaryContainer = Color(0xFFFFD2CC);

  static const tertiary = Color(0xFFFFFFFF);
  static const tertiaryContainer = Color(0xFF72FE88);
  static const tertiaryFixedDim = Color(0xFF53E16F);
  static const onTertiaryContainer = Color(0xFF00752B);

  static const error = Color(0xFFFFB4AB);
  static const errorContainer = Color(0xFF93000A);

  static const onSurface = Color(0xFFE5E2E1);
  static const onSurfaceVariant = Color(0xFFC4C7C8);
  static const outline = Color(0xFF8E9192);
  static const outlineVariant = Color(0xFF444748);

  // Semantic aliases
  static const critical = secondaryContainer;
  static const success = tertiaryContainer;
  static const warning = Color(0xFFF59E0B);
  static const volunteerPurple = Color(0xFF8B5CF6);

  // Dim container states
  static const redDim = Color(0xFF381414);
  static const amberDim = Color(0xFF3B2806);
  static const tealDim = Color(0xFF0A331A);
  static const purpleDim = Color(0xFF26103E);

  // Legacy mappings
  static const bgDeepDark = background;
  static const bgCardDark = surfaceContainer;
  static const bgElevatedDark = surfaceContainerHigh;
  static const textPrimaryDark = onSurface;
  static const textSecondaryDark = onSurfaceVariant;
  static const textMutedDark = outline;
  static const borderDark = outlineVariant;
  static const rescueTeal = success;
}

class ThemeNotifier extends ValueNotifier<ThemeMode> {
  ThemeNotifier() : super(ThemeMode.dark);

  bool get isDark => value == ThemeMode.dark;

  void toggle() {
    value = isDark ? ThemeMode.light : ThemeMode.dark;
  }
}

class LifePulseColorsLight {
  static const background = Color(0xFFF5F5F5);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceContainer = Color(0xFFEEEEEE);
  static const surfaceContainerHigh = Color(0xFFE0E0E0);
  static const surfaceContainerHighest = Color(0xFFD6D6D6);

  static const primary = Color(0xFF1A1A1A);
  static const onPrimary = Color(0xFFFFFFFF);
  static const primaryContainer = Color(0xFF2F3131);
  static const onPrimaryContainer = Color(0xFFFFFFFF);

  static const secondary = Color(0xFFC5020B);
  static const onSecondary = Color(0xFFFFFFFF);
  static const secondaryContainer = Color(0xFFC5020B);

  static const onSurface = Color(0xFF1A1A1A);
  static const onSurfaceVariant = Color(0xFF5A5A5A);
  static const outline = Color(0xFF8E9192);
  static const outlineVariant = Color(0xFFD0D0D0);

  static const tertiaryContainer = Color(0xFF2E8B57);
  static const tertiaryFixedDim = Color(0xFF2E8B57);
  static const onTertiaryContainer = Color(0xFFFFFFFF);

  static const error = Color(0xFFBA1A1A);
  static const errorContainer = Color(0xFFFFDAD6);
}

class LifePulseTheme {
  static ThemeData get dark {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: const ColorScheme.dark(
        surface: LifePulseColors.surface,
        onSurface: LifePulseColors.onSurface,
        primary: LifePulseColors.primary,
        onPrimary: LifePulseColors.onPrimary,
        secondary: LifePulseColors.secondary,
        onSecondary: LifePulseColors.onSecondary,
        secondaryContainer: LifePulseColors.secondaryContainer,
        tertiary: LifePulseColors.tertiary,
        tertiaryContainer: LifePulseColors.tertiaryContainer,
        error: LifePulseColors.error,
        errorContainer: LifePulseColors.errorContainer,
        outline: LifePulseColors.outline,
        outlineVariant: LifePulseColors.outlineVariant,
        surfaceContainerHighest: LifePulseColors.surfaceContainerHighest,
      ),
      scaffoldBackgroundColor: LifePulseColors.background,
      fontFamily: 'Inter',
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: LifePulseColors.primary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          fontWeight: FontWeight.w600,
          fontSize: 20,
          color: LifePulseColors.primary,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: LifePulseColors.surface.withValues(alpha: 0.9),
        indicatorColor: LifePulseColors.primaryContainer,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: LifePulseColors.onPrimary, size: 24);
          }
          return IconThemeData(color: LifePulseColors.onSurfaceVariant.withValues(alpha: 0.7), size: 24);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? LifePulseColors.onPrimary : LifePulseColors.onSurfaceVariant.withValues(alpha: 0.7),
          );
        }),
      ),
      cardTheme: CardThemeData(
        color: LifePulseColors.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: LifePulseColors.outlineVariant.withValues(alpha: 0.3)),
        ),
        margin: EdgeInsets.zero,
      ),
      dividerColor: LifePulseColors.outlineVariant.withValues(alpha: 0.2),
      dividerTheme: DividerThemeData(
        color: LifePulseColors.outlineVariant.withValues(alpha: 0.2),
        thickness: 1,
        space: 0,
      ),
      textTheme: const TextTheme(
        displayLarge: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700, fontSize: 48, color: LifePulseColors.primary, letterSpacing: -0.02 * 48),
        headlineLarge: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 32, color: LifePulseColors.primary, letterSpacing: -0.01 * 32),
        headlineMedium: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 28, color: LifePulseColors.primary),
        titleLarge: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w500, fontSize: 20, color: LifePulseColors.onSurface),
        titleMedium: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w500, fontSize: 16, color: LifePulseColors.onSurface),
        bodyLarge: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w400, fontSize: 18, color: LifePulseColors.onSurface),
        bodyMedium: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w400, fontSize: 16, color: LifePulseColors.onSurface),
        labelLarge: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w500, fontSize: 14, color: LifePulseColors.onSurfaceVariant, letterSpacing: 0.05 * 14),
        labelSmall: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 12, color: LifePulseColors.onSurfaceVariant),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: LifePulseColors.surfaceContainerHigh,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: LifePulseColors.outlineVariant.withValues(alpha: 0.3)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: LifePulseColors.outlineVariant.withValues(alpha: 0.3)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: LifePulseColors.secondaryContainer),
        ),
        hintStyle: TextStyle(color: LifePulseColors.onSurfaceVariant.withValues(alpha: 0.5)),
        labelStyle: const TextStyle(color: LifePulseColors.onSurfaceVariant),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: LifePulseColors.surfaceContainerHigh,
        contentTextStyle: TextStyle(color: LifePulseColors.onSurface),
      ),
    );
  }

  static ThemeData get light {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: const ColorScheme.light(
        surface: LifePulseColorsLight.surface,
        onSurface: LifePulseColorsLight.onSurface,
        primary: LifePulseColorsLight.primary,
        onPrimary: LifePulseColorsLight.onPrimary,
        secondary: LifePulseColorsLight.secondary,
        onSecondary: LifePulseColorsLight.onSecondary,
        secondaryContainer: LifePulseColorsLight.secondaryContainer,
        tertiary: LifePulseColorsLight.primary,
        tertiaryContainer: LifePulseColorsLight.tertiaryContainer,
        error: LifePulseColorsLight.error,
        errorContainer: LifePulseColorsLight.errorContainer,
        outline: LifePulseColorsLight.outline,
        outlineVariant: LifePulseColorsLight.outlineVariant,
        surfaceContainerHighest: LifePulseColorsLight.surfaceContainerHighest,
      ),
      scaffoldBackgroundColor: LifePulseColorsLight.background,
      fontFamily: 'Inter',
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: LifePulseColorsLight.primary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          fontWeight: FontWeight.w600,
          fontSize: 20,
          color: LifePulseColorsLight.primary,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: LifePulseColorsLight.surface,
        indicatorColor: LifePulseColorsLight.primaryContainer,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: LifePulseColorsLight.onPrimaryContainer, size: 24);
          }
          return IconThemeData(color: LifePulseColorsLight.onSurfaceVariant.withValues(alpha: 0.7), size: 24);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? LifePulseColorsLight.onPrimaryContainer : LifePulseColorsLight.onSurfaceVariant.withValues(alpha: 0.7),
          );
        }),
      ),
      cardTheme: CardThemeData(
        color: LifePulseColorsLight.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: LifePulseColorsLight.outlineVariant.withValues(alpha: 0.5)),
        ),
        margin: EdgeInsets.zero,
      ),
      dividerColor: LifePulseColorsLight.outlineVariant.withValues(alpha: 0.3),
      dividerTheme: DividerThemeData(
        color: LifePulseColorsLight.outlineVariant.withValues(alpha: 0.3),
        thickness: 1,
        space: 0,
      ),
      textTheme: const TextTheme(
        displayLarge: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700, fontSize: 48, color: LifePulseColorsLight.primary, letterSpacing: -0.02 * 48),
        headlineLarge: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 32, color: LifePulseColorsLight.primary, letterSpacing: -0.01 * 32),
        headlineMedium: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 28, color: LifePulseColorsLight.primary),
        titleLarge: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w500, fontSize: 20, color: LifePulseColorsLight.onSurface),
        titleMedium: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w500, fontSize: 16, color: LifePulseColorsLight.onSurface),
        bodyLarge: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w400, fontSize: 18, color: LifePulseColorsLight.onSurface),
        bodyMedium: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w400, fontSize: 16, color: LifePulseColorsLight.onSurface),
        labelLarge: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w500, fontSize: 14, color: LifePulseColorsLight.onSurfaceVariant, letterSpacing: 0.05 * 14),
        labelSmall: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 12, color: LifePulseColorsLight.onSurfaceVariant),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: LifePulseColorsLight.surfaceContainerHigh,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: LifePulseColorsLight.outlineVariant.withValues(alpha: 0.5)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: LifePulseColorsLight.outlineVariant.withValues(alpha: 0.5)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: LifePulseColorsLight.secondaryContainer),
        ),
        hintStyle: TextStyle(color: LifePulseColorsLight.onSurfaceVariant.withValues(alpha: 0.5)),
        labelStyle: const TextStyle(color: LifePulseColorsLight.onSurfaceVariant),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: LifePulseColorsLight.surfaceContainer,
        contentTextStyle: TextStyle(color: LifePulseColorsLight.onSurface),
      ),
    );
  }
}
