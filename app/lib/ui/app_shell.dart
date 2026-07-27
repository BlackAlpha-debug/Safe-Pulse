import 'dart:async';
import 'package:flutter/material.dart';
import 'package:roadsos_app/ui/theme.dart';
import 'package:roadsos_app/emergency_handling/emergency_service.dart';
import 'package:roadsos_app/main.dart';
import 'package:roadsos_app/ui/screens/home_screen.dart';
import 'package:roadsos_app/ui/screens/monitoring_screen.dart';
import 'package:roadsos_app/ui/screens/volunteer_screen.dart';
import 'package:roadsos_app/ui/screens/alerts_screen.dart';
import 'package:roadsos_app/ui/screens/profile_screen.dart';
import 'package:roadsos_app/ui/screens/accident_detected_screen.dart';
import 'package:roadsos_app/ui/screens/alert_sent_screen.dart';
import 'package:roadsos_app/ui/screens/beacon_screen.dart';
import 'package:roadsos_app/ui/language.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _currentIndex = 0;
  StreamSubscription<EmergencyState>? _emergencyStateSub;

  List<Widget> get _screens => [
    HomeScreen(isActive: _currentIndex == 0),
    MonitoringScreen(isActive: _currentIndex == 1),
    const VolunteerScreen(),
    const AlertsScreen(),
    const ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();

    _emergencyStateSub = globalEmergencyService.stateStream.listen((state) {
      if (mounted) {
        _handleEmergencyStateTransition(state);
      }
    });
  }

  @override
  void dispose() {
    _emergencyStateSub?.cancel();
    super.dispose();
  }

  void _handleEmergencyStateTransition(EmergencyState state) {
    if (state == EmergencyState.countdown) {
      showGeneralDialog(
        context: context,
        barrierDismissible: false,
        barrierColor: Colors.black.withValues(alpha: 0.85),
        transitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (context, anim1, anim2) => const AccidentDetectedScreen(),
      );
    } else if (state == EmergencyState.beaconing) {
      if (Navigator.of(context).canPop()) Navigator.of(context).pop();
      showGeneralDialog(
        context: context,
        barrierDismissible: false,
        barrierColor: Colors.black,
        transitionDuration: const Duration(milliseconds: 200),
        pageBuilder: (context, anim1, anim2) => const BeaconScreen(),
      );
    } else if (state == EmergencyState.alerting || state == EmergencyState.completed) {
      if (Navigator.of(context).canPop()) Navigator.of(context).pop();
      showGeneralDialog(
        context: context,
        barrierDismissible: false,
        barrierColor: Colors.black.withValues(alpha: 0.85),
        transitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (context, anim1, anim2) => const AlertSentScreen(),
      );
    } else if (state == EmergencyState.idle || state == EmergencyState.cancelled) {
      while (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ValueListenableBuilder<String>(
      valueListenable: languageNotifier,
      builder: (context, lang, _) => Scaffold(
      backgroundColor: AppColors.background(context),
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.surface(context).withValues(alpha: isDark ? 0.9 : 0.95),
          border: Border(
            top: BorderSide(
              color: AppColors.outlineVariant(context).withValues(alpha: isDark ? 0.2 : 0.3),
              width: 1,
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavItem(0, Icons.home_outlined, Icons.home, S.get('nav_home')),
                _buildNavItem(1, Icons.sensors_outlined, Icons.sensors, S.get('nav_monitoring')),
                _buildNavItem(2, Icons.volunteer_activism_outlined, Icons.volunteer_activism, S.get('nav_volunteer')),
                _buildNavItem(3, Icons.notifications_outlined, Icons.notifications, S.get('nav_alerts')),
                _buildNavItem(4, Icons.person_outline, Icons.person, S.get('nav_profile')),
              ],
            ),
          ),
        ),
      ),
    ));
  }

  Widget _buildNavItem(int index, IconData icon, IconData activeIcon, String label) {
    final isSelected = _currentIndex == index;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final activeColor = isDark ? AppColors.onPrimary(context) : AppColors.onPrimaryContainer(context);
    final inactiveColor = AppColors.onSurfaceVariant(context).withValues(alpha: 0.7);
    final pillColor = AppColors.primaryContainer(context);

    return GestureDetector(
      onTap: () => setState(() => _currentIndex = index),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(
          horizontal: isSelected ? 16 : 12,
          vertical: 4,
        ),
        decoration: isSelected
            ? BoxDecoration(
                color: pillColor,
                borderRadius: BorderRadius.circular(20),
              )
            : null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSelected ? activeIcon : icon,
              color: isSelected ? activeColor : inactiveColor,
              size: 24,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                color: isSelected ? activeColor : inactiveColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
