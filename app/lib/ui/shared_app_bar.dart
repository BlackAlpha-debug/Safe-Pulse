import 'package:flutter/material.dart';
import 'package:roadsos_app/ui/theme.dart';
import 'package:roadsos_app/main.dart';

SliverAppBar buildSafePulseSliverAppBar(BuildContext context) {
  final isDark = Theme.of(context).brightness == Brightness.dark;

  return SliverAppBar(
    floating: true,
    backgroundColor: isDark
        ? LifePulseColors.surface.withValues(alpha: 0.8)
        : LifePulseColorsLight.surface.withValues(alpha: 0.95),
    surfaceTintColor: Colors.transparent,
    title: Row(
      children: [
        Icon(
          Icons.security,
          color: isDark ? LifePulseColors.primary : LifePulseColorsLight.primary,
          size: 28,
        ),
        const SizedBox(width: 8),
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: 'Safe',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w700,
                  fontSize: 22,
                  color: isDark ? LifePulseColors.primary : LifePulseColorsLight.primary,
                ),
              ),
              TextSpan(
                text: 'Pulse',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w700,
                  fontSize: 22,
                  color: isDark ? LifePulseColors.secondaryContainer : LifePulseColorsLight.secondaryContainer,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
    actions: [
      IconButton(
        onPressed: () => themeNotifier.toggle(),
        icon: Icon(
          isDark ? Icons.light_mode : Icons.dark_mode,
          color: isDark ? LifePulseColors.onSurfaceVariant : LifePulseColorsLight.onSurfaceVariant,
          size: 24,
        ),
      ),
    ],
  );
}
