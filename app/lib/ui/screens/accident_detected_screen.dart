import 'dart:async';
import 'package:flutter/material.dart';
import 'package:roadsos_app/ui/theme.dart';
import 'package:roadsos_app/ui/components.dart';
import 'package:roadsos_app/main.dart';
import 'package:roadsos_app/emergency_handling/countdown_manager.dart';
import 'package:roadsos_app/ui/language.dart';

class AccidentDetectedScreen extends StatefulWidget {
  const AccidentDetectedScreen({super.key});

  @override
  State<AccidentDetectedScreen> createState() => _AccidentDetectedScreenState();
}

class _AccidentDetectedScreenState extends State<AccidentDetectedScreen> {
  StreamSubscription<CountdownTick>? _countdownSub;
  int _secondsRemaining = 10;
  double _progress = 0.0;

  @override
  void initState() {
    super.initState();
    _countdownSub = globalEmergencyService.countdownTicks.listen((tick) {
      if (mounted) {
        setState(() {
          _secondsRemaining = tick.remaining;
          _progress = tick.progress;
        });
      }
    });
  }

  @override
  void dispose() {
    _countdownSub?.cancel();
    super.dispose();
  }

  void _onImSafe() {
    globalEmergencyService.cancelEmergency();
  }

  void _sendHelpNow() {
    globalEmergencyService.skipCountdown();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LifePulseColors.background,
      body: Stack(
        children: [
          // Emergency overlay background
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    LifePulseColors.secondaryContainer.withValues(alpha: 0.15),
                    LifePulseColors.background,
                    LifePulseColors.background,
                  ],
                ),
              ),
            ),
          ),

          // Header
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.security, color: LifePulseColors.secondaryContainer, size: 22),
                        const SizedBox(width: 8),
                        const Text(
                          'SafePulse',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w500,
                            color: LifePulseColors.primary,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: LifePulseColors.secondaryContainer.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: LifePulseColors.secondaryContainer),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: LifePulseColors.secondary,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            S.get('accident_liveMonitoring'),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: LifePulseColors.secondary,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Main content
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SingleChildScrollView(
                child: Column(
                children: [
                  const SizedBox(height: 48),

                  // SOS pulsing icon
                  Container(
                    width: 128,
                    height: 128,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: LifePulseColors.secondaryContainer,
                        width: 4,
                      ),
                      color: LifePulseColors.secondaryContainer.withValues(alpha: 0.1),
                    ),
                    child: const Icon(
                      Icons.sos,
                      size: 56,
                      color: LifePulseColors.secondaryContainer,
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Alert text
                  Text(
                    S.get('accident_crashDetected'),
                    style: TextStyle(
                      fontSize: 42,
                      fontWeight: FontWeight.w700,
                      color: LifePulseColors.secondaryContainer,
                      letterSpacing: -1.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: LifePulseColors.secondaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.warning, color: Colors.white, size: 14),
                        const SizedBox(width: 6),
                        Text(
                          S.get('accident_severityImpact'),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: Colors.white,
                            letterSpacing: 0.7,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),

                  // Countdown
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
                    decoration: BoxDecoration(
                      color: LifePulseColors.errorContainer.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: LifePulseColors.secondary.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          S.get('accident_notifying'),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: LifePulseColors.onSurfaceVariant,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '$_secondsRemaining',
                          style: const TextStyle(
                            fontSize: 80,
                            fontWeight: FontWeight.w800,
                            color: LifePulseColors.primary,
                            height: 1.0,
                            letterSpacing: -3,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          S.get('accident_tapCancel'),
                          style: TextStyle(
                            fontSize: 16,
                            fontStyle: FontStyle.italic,
                            color: LifePulseColors.onSurfaceVariant.withValues(alpha: 0.7),
                          ),
                        ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: 1.0 - _progress,
                            minHeight: 4,
                            backgroundColor: Colors.transparent,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              LifePulseColors.secondaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Action buttons
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: LifePulseColors.secondaryContainer,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                        elevation: 0,
                      ),
                      onPressed: _sendHelpNow,
                      icon: const Icon(Icons.emergency_share, size: 22),
                      label: Text(
                        S.get('accident_sendHelp'),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 56,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: LifePulseColors.onSurface,
                              side: BorderSide(
                                color: LifePulseColors.outlineVariant.withValues(alpha: 0.5),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(28),
                              ),
                              backgroundColor: LifePulseColors.surfaceContainerHighest,
                            ),
                            onPressed: _onImSafe,
                            icon: const Icon(Icons.check_circle, size: 20),
                            label: Text(
                              S.get('accident_imSafe'),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 64,
                        height: 56,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: LifePulseColors.onSurface,
                            side: BorderSide(
                              color: LifePulseColors.outlineVariant.withValues(alpha: 0.5),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(28),
                            ),
                            backgroundColor: LifePulseColors.surfaceContainerHighest,
                            padding: EdgeInsets.zero,
                          ),
                          onPressed: () {},
                          child: const Icon(Icons.call, size: 22),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text(
                    S.get('accident_footer'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: LifePulseColors.onSurfaceVariant.withValues(alpha: 0.4),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
