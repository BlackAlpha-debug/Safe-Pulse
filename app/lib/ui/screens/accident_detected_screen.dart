import 'dart:async';
import 'package:flutter/material.dart';
import 'package:roadsos_app/ui/theme.dart';
import 'package:roadsos_app/main.dart';
import 'package:roadsos_app/emergency_handling/countdown_manager.dart';
import 'package:roadsos_app/ui/language.dart';
import 'package:roadsos_app/services/auto_call_service.dart';
import 'package:roadsos_app/services/medical_id_service.dart';
import 'package:roadsos_app/utils/call_utils.dart';

class AccidentDetectedScreen extends StatefulWidget {
  const AccidentDetectedScreen({super.key});

  @override
  State<AccidentDetectedScreen> createState() => _AccidentDetectedScreenState();
}

class _AccidentDetectedScreenState extends State<AccidentDetectedScreen>
    with SingleTickerProviderStateMixin {
  StreamSubscription<CountdownTick>? _countdownSub;
  int _secondsRemaining = 10;
  double _progress = 0.0;
  CallMode _callMode = CallMode.notChosen;

  late AnimationController _pulseController;
  late Animation<double> _pulseScale;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);

    _pulseScale = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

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
    _pulseController.dispose();
    super.dispose();
  }

  void _onImSafe() {
    globalEmergencyService.cancelEmergency();
  }

  void _setCallMode(CallMode mode) {
    setState(() {
      _callMode = mode;
    });
    globalEmergencyService.setCallMode(mode);
  }

  void _sendHelpNow() {
    globalEmergencyService.skipCountdown();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: Stack(
        children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.secondaryContainer(context).withValues(alpha: 0.15),
                    AppColors.background(context),
                    AppColors.background(context),
                  ],
                ),
              ),
            ),
          ),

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
                        Icon(Icons.security, color: AppColors.secondaryContainer(context), size: 22),
                        const SizedBox(width: 8),
                        Text.rich(
                          TextSpan(children: [
                            TextSpan(
                              text: 'Safe',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.primary(context)),
                            ),
                            TextSpan(
                              text: 'Pulse',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.secondaryContainer(context)),
                            ),
                          ]),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.tertiaryContainer(context).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.tertiaryContainer(context).withValues(alpha: 0.5)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.tertiaryFixedDim(context),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            S.get('accident_liveMonitoring'),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.tertiaryFixedDim(context),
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

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    const SizedBox(height: 56),

                    AnimatedBuilder(
                      animation: _pulseScale,
                      builder: (context, child) {
                        final scale = _pulseScale.value;
                        final glowRadius = 20.0 + (scale - 0.95) * 200;
                        return Transform.scale(
                          scale: scale,
                          child: Container(
                            width: 144,
                            height: 144,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const RadialGradient(
                                colors: [Color(0xFFC5020B), Color(0xFF7A0107)],
                                center: Alignment.center,
                                radius: 0.8,
                              ),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.1),
                                width: 4,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFC5020B).withValues(alpha: 0.4),
                                  blurRadius: glowRadius,
                                  spreadRadius: glowRadius * 0.3,
                                ),
                              ],
                            ),
                            child: const Center(
                              child: Text(
                                'SOS',
                                style: TextStyle(
                                  fontSize: 42,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                  letterSpacing: 4,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: 24),

                    Text(
                      S.get('accident_crashDetected'),
                      style: TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w900,
                        fontStyle: FontStyle.italic,
                        color: AppColors.primary(context),
                        letterSpacing: -1,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: AppColors.secondaryContainer(context),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 14),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              S.get('accident_severityImpact'),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                                letterSpacing: 0.7,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 28),

                    ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceContainer(context),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: AppColors.outlineVariant(context).withValues(alpha: 0.3),
                          ),
                        ),
                        child: Stack(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 24, 20, 30),
                              child: Column(
                                children: [
                                  Text(
                                    S.get('accident_notifying'),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.onSurfaceVariant(context),
                                      letterSpacing: 1.0,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '$_secondsRemaining',
                                    style: TextStyle(
                                      fontSize: 80,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primary(context),
                                      height: 1.0,
                                      letterSpacing: -3,
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    S.get('accident_tapCancel'),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontStyle: FontStyle.italic,
                                      color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.7),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: ClipRRect(
                                borderRadius: const BorderRadius.only(
                                  bottomLeft: Radius.circular(24),
                                  bottomRight: Radius.circular(24),
                                ),
                                child: SizedBox(
                                  height: 6,
                                  child: LinearProgressIndicator(
                                    value: 1.0 - _progress,
                                    backgroundColor: Colors.transparent,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      AppColors.secondaryContainer(context),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 14),

                    Row(
                      children: [
                        Expanded(child: _buildCallModeCard(
                          mode: CallMode.aiSpeak,
                          icon: Icons.smart_toy_outlined,
                          title: S.get('accident_aiSpeaks'),
                          subtitle: S.get('accident_aiSpeaksDesc'),
                        )),
                        const SizedBox(width: 10),
                        Expanded(child: _buildCallModeCard(
                          mode: CallMode.userSpeak,
                          icon: Icons.mic_none_rounded,
                          title: S.get('accident_userSpeaks'),
                          subtitle: S.get('accident_userSpeaksDesc'),
                        )),
                      ],
                    ),

                    const SizedBox(height: 14),

                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.secondaryContainer(context),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 0,
                        ),
                        onPressed: _sendHelpNow,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.location_on, size: 20),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                S.get('accident_sendHelp'),
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 10),

                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 56,
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.tertiaryContainer(context),
                                side: BorderSide(
                                  color: AppColors.tertiaryContainer(context).withValues(alpha: 0.3),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                backgroundColor: AppColors.tertiaryContainer(context).withValues(alpha: 0.1),
                              ),
                              onPressed: _onImSafe,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.check_circle, size: 20, color: AppColors.tertiaryContainer(context)),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      S.get('accident_imSafe'),
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.tertiaryContainer(context),
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 56,
                          height: 56,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary(context),
                              side: BorderSide(
                                color: AppColors.outlineVariant(context).withValues(alpha: 0.5),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              backgroundColor: AppColors.surfaceContainerHigh(context),
                              padding: EdgeInsets.zero,
                            ),
                            onPressed: () {
                              final helpline = MedicalIDService().profile.effectiveHelpline;
                              launchCall(helpline);
                            },
                            child: Icon(Icons.call, size: 22, color: AppColors.primary(context)),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    Text(
                      S.get('accident_footer'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.4),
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

  Widget _buildCallModeCard({
    required CallMode mode,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final isSelected = _callMode == mode;
    final accentColor = AppColors.secondaryContainer(context);
    final mutedColor = AppColors.onSurfaceVariant(context);

    return GestureDetector(
      onTap: () => _setCallMode(mode),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? accentColor.withValues(alpha: 0.1)
              : AppColors.surfaceContainerHigh(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? accentColor : AppColors.outlineVariant(context).withValues(alpha: 0.3),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: isSelected
                    ? accentColor.withValues(alpha: 0.15)
                    : AppColors.surfaceContainerHighest(context),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: isSelected ? accentColor : mutedColor,
                size: 22,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isSelected ? accentColor : mutedColor,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                color: mutedColor.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
