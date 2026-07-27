import 'dart:async';
import 'package:flutter/material.dart';
import '../../main.dart';
import '../../services/voice_alert_service.dart';
import '../language.dart';
import '../theme.dart';

class BeaconScreen extends StatefulWidget {
  const BeaconScreen({super.key});

  @override
  State<BeaconScreen> createState() => _BeaconScreenState();
}

class _BeaconScreenState extends State<BeaconScreen> with TickerProviderStateMixin {
  static const _countdownDuration = 10;
  static const _strobeDuration = Duration(milliseconds: 500);

  int _secondsRemaining = _countdownDuration;
  Timer? _countdownTimer;
  Timer? _strobeTimer;
  Timer? _torchTimer;
  Timer? _ttsLoopTimer;
  bool _isStrobePhase = false;
  bool _strobeWhite = true;
  bool _torchOn = false;
  bool _disposed = false;

  late AnimationController _pulseController;
  late AnimationController _ringPulseController;
  late AnimationController _strobeIconController;
  late Animation<double> _pulseAnimation;
  late Animation<double> _ringGlowAnimation;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _ringPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();

    _strobeIconController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.12).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _ringGlowAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _ringPulseController, curve: Curves.easeOut),
    );

    _startCountdown();
  }

  @override
  void dispose() {
    _disposed = true;
    _countdownTimer?.cancel();
    _strobeTimer?.cancel();
    _torchTimer?.cancel();
    _ttsLoopTimer?.cancel();
    _pulseController.dispose();
    _ringPulseController.dispose();
    _strobeIconController.dispose();
    _forceCleanup();
    super.dispose();
  }

  Future<void> _forceCleanup() async {
    try {
      await globalEmergencyService.toggleTorch(false);
    } catch (_) {}
  }

  void _startCountdown() {
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_disposed) {
        timer.cancel();
        return;
      }
      setState(() {
        _secondsRemaining--;
      });
      if (_secondsRemaining <= 0) {
        timer.cancel();
        _activateStrobe();
      }
    });
  }

  Future<void> _activateStrobe() async {
    if (_disposed) return;

    await globalEmergencyService.activateBeacon();

    if (_disposed) return;
    setState(() {
      _isStrobePhase = true;
    });

    _strobeTimer = Timer.periodic(_strobeDuration, (timer) {
      if (_disposed) {
        timer.cancel();
        return;
      }
      setState(() {
        _strobeWhite = !_strobeWhite;
      });
    });

    _torchTimer = Timer.periodic(_strobeDuration, (timer) {
      if (_disposed) {
        timer.cancel();
        return;
      }
      _torchOn = !_torchOn;
      globalEmergencyService.toggleTorch(_torchOn);
    });

    _startTtsLoop();
  }

  Future<void> _startTtsLoop() async {
    if (_disposed) return;
    final tts = VoiceAlertService();
    await tts.speakCustom(S.get('beacon_message'));

    _ttsLoopTimer = Timer.periodic(const Duration(seconds: 8), (timer) {
      if (_disposed) {
        timer.cancel();
        return;
      }
      tts.speakCustom(S.get('beacon_message'));
    });
  }

  void _dismiss() {
    _countdownTimer?.cancel();
    _strobeTimer?.cancel();
    _torchTimer?.cancel();
    _ttsLoopTimer?.cancel();
    globalEmergencyService.deactivateBeacon();
  }

  @override
  Widget build(BuildContext context) {
    return _isStrobePhase ? _buildStrobePhase() : _buildCountdownPhase();
  }

  Widget _buildCountdownPhase() {
    final progress = _secondsRemaining / _countdownDuration;

    return GestureDetector(
      onTap: _dismiss,
      behavior: HitTestBehavior.opaque,
      child: Scaffold(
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
                      AppColors.secondaryContainer(context).withValues(alpha: 0.12),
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
                          color: AppColors.warning(context).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.warning(context).withValues(alpha: 0.5)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.warning(context),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'POST-CALL CHECK',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.warning(context),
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
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedBuilder(
                        animation: _pulseAnimation,
                        builder: (context, child) {
                          return Transform.scale(
                            scale: _pulseAnimation.value,
                            child: child,
                          );
                        },
                        child: Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.warning(context).withValues(alpha: 0.12),
                            border: Border.all(
                              color: AppColors.warning(context).withValues(alpha: 0.4),
                              width: 2,
                            ),
                          ),
                          child: Icon(
                            Icons.warning_amber_rounded,
                            size: 42,
                            color: AppColors.warning(context),
                          ),
                        ),
                      ),

                      const SizedBox(height: 28),

                      Text(
                        S.get('beacon_areYouOkay'),
                        style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary(context),
                          letterSpacing: -1,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        S.get('beacon_tapAnywhere'),
                        style: TextStyle(
                          fontSize: 16,
                          color: AppColors.onSurfaceVariant(context),
                        ),
                      ),

                      const SizedBox(height: 40),

                      SizedBox(
                        width: 200,
                        height: 200,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            AnimatedBuilder(
                              animation: _ringGlowAnimation,
                              builder: (context, child) {
                                final value = _ringGlowAnimation.value;
                                return Opacity(
                                  opacity: (1.0 - value) * 0.4,
                                  child: Transform.scale(
                                    scale: 1.0 + value * 0.3,
                                    child: Container(
                                      width: 180,
                                      height: 180,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: AppColors.secondaryContainer(context),
                                          width: 2,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),

                            SizedBox(
                              width: 180,
                              height: 180,
                              child: CircularProgressIndicator(
                                value: progress,
                                strokeWidth: 6,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  AppColors.secondaryContainer(context),
                                ),
                                backgroundColor: AppColors.outlineVariant(context).withValues(alpha: 0.2),
                                strokeCap: StrokeCap.round,
                              ),
                            ),

                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '$_secondsRemaining',
                                  style: TextStyle(
                                    fontSize: 72,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary(context),
                                    height: 1.0,
                                    letterSpacing: -3,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  S.get('beacon_seconds').toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.onSurfaceVariant(context),
                                    letterSpacing: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 40),

                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceContainer(context),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppColors.outlineVariant(context).withValues(alpha: 0.3),
                          ),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.touch_app_rounded,
                                  color: AppColors.onSurfaceVariant(context),
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  S.get('beacon_tapToDismiss'),
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.onSurfaceVariant(context),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${S.get('beacon_activating')} $_secondsRemaining ${S.get('beacon_seconds')}',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.6),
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
          ],
        ),
      ),
    );
  }

  Widget _buildStrobePhase() {
    final bgColor = _strobeWhite ? Colors.white : const Color(0xFFC5020B);
    final textColor = _strobeWhite ? const Color(0xFF1A1A1A) : Colors.white;
    final subtleColor = _strobeWhite
        ? const Color(0xFF1A1A1A).withValues(alpha: 0.5)
        : Colors.white.withValues(alpha: 0.6);

    return GestureDetector(
      onTap: _dismiss,
      behavior: HitTestBehavior.opaque,
      child: Scaffold(
        backgroundColor: bgColor,
        body: Stack(
          children: [
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: _strobeIconController,
                    builder: (context, child) {
                      return Transform.scale(
                        scale: 1.0 + _strobeIconController.value * 0.08,
                        child: child,
                      );
                    },
                    child: Container(
                      width: 140,
                      height: 140,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: textColor.withValues(alpha: 0.08),
                        border: Border.all(
                          color: textColor.withValues(alpha: 0.15),
                          width: 3,
                        ),
                      ),
                      child: Center(
                        child: Container(
                          width: 100,
                          height: 100,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: textColor.withValues(alpha: 0.1),
                          ),
                          child: Icon(
                            Icons.sos_rounded,
                            size: 56,
                            color: textColor,
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 32),

                  Text(
                    'SOS',
                    style: TextStyle(
                      fontSize: 72,
                      fontWeight: FontWeight.w900,
                      color: textColor,
                      letterSpacing: 12,
                      height: 1.0,
                    ),
                  ),

                  const SizedBox(height: 12),

                  Text(
                    'EMERGENCY BEACON ACTIVE',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: subtleColor,
                      letterSpacing: 2,
                    ),
                  ),

                  const SizedBox(height: 64),

                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(
                        color: textColor.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.touch_app_rounded,
                          color: subtleColor,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          S.get('beacon_tapToDismiss'),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: subtleColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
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
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.security, color: textColor, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        'SafePulse',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
