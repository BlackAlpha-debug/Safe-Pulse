import 'package:flutter/material.dart';
import 'package:roadsos_app/ui/theme.dart';
import 'package:roadsos_app/main.dart';

SliverAppBar buildSafePulseSliverAppBar(BuildContext context) {
  final isDark = Theme.of(context).brightness == Brightness.dark;

  return SliverAppBar(
    floating: true,
    backgroundColor: AppColors.surface(context).withValues(alpha: isDark ? 0.8 : 0.95),
    surfaceTintColor: Colors.transparent,
    title: Row(
      children: [
        Icon(
          Icons.security,
          color: AppColors.primary(context),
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
                  color: AppColors.primary(context),
                ),
              ),
              TextSpan(
                text: 'Pulse',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w700,
                  fontSize: 22,
                  color: AppColors.secondaryContainer(context),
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
          color: AppColors.onSurfaceVariant(context),
          size: 24,
        ),
      ),
    ],
  );
}
