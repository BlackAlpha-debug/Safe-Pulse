import 'dart:ui';
import 'package:flutter/material.dart';
import 'theme.dart';
import 'language.dart';

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double blur;
  final double borderRadius;
  final Color? borderColor;
  final Color? fillColor;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.blur = 20.0,
    this.borderRadius = 16.0,
    this.borderColor,
    this.fillColor,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          decoration: BoxDecoration(
            color: fillColor ?? const Color(0xCC1A1A1A),
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: borderColor ?? const Color(0xFF262626),
              width: 1,
            ),
          ),
          padding: padding,
          child: child,
        ),
      ),
    );
  }
}

class CountdownRing extends StatelessWidget {
  final int remainingSeconds;
  final double progress;
  final Color color;

  const CountdownRing({
    super.key,
    required this.remainingSeconds,
    required this.progress,
    this.color = LifePulseColors.secondaryContainer,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 172,
          height: 172,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.3),
                blurRadius: 28,
                spreadRadius: 2,
              )
            ],
          ),
        ),
        SizedBox(
          width: 160,
          height: 160,
          child: CircularProgressIndicator(
            value: 1.0 - progress,
            strokeWidth: 8,
            valueColor: AlwaysStoppedAnimation<Color>(color),
            backgroundColor: Colors.white.withValues(alpha: 0.08),
            strokeCap: StrokeCap.round,
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$remainingSeconds',
              style: const TextStyle(
                fontSize: 80,
                fontWeight: FontWeight.w800,
                color: LifePulseColors.primary,
                height: 1.0,
                letterSpacing: -3,
              ),
            ),
            Text(
              S.get('comp_secondsLeft'),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: LifePulseColors.onSurfaceVariant,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class StatusDotLive extends StatefulWidget {
  final Color color;
  final double size;

  const StatusDotLive({
    super.key,
    this.color = LifePulseColors.tertiaryContainer,
    this.size = 8,
  });

  @override
  State<StatusDotLive> createState() => _StatusDotLiveState();
}

class _StatusDotLiveState extends State<StatusDotLive>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size * 2.5,
      height: widget.size * 2.5,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _ctrl,
            builder: (_, _) => Opacity(
              opacity: (1.0 - _ctrl.value) * 0.6,
              child: Transform.scale(
                scale: 1.0 + _ctrl.value,
                child: Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.color,
                  ),
                ),
              ),
            ),
          ),
          Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.color,
            ),
          ),
        ],
      ),
    );
  }
}

class SosPulseShield extends StatefulWidget {
  final VoidCallback? onTap;
  final bool isListening;

  const SosPulseShield({
    super.key,
    this.onTap,
    this.isListening = false,
  });

  @override
  State<SosPulseShield> createState() => _SosPulseShieldState();
}

class _SosPulseShieldState extends State<SosPulseShield>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );
    if (widget.isListening) _pulseController.repeat();
  }

  @override
  void didUpdateWidget(covariant SosPulseShield oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isListening && !_pulseController.isAnimating) {
      _pulseController.repeat();
    } else if (!widget.isListening && _pulseController.isAnimating) {
      _pulseController.stop();
      _pulseController.reset();
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      child: SizedBox(
        width: 160,
        height: 160,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (widget.isListening)
              AnimatedBuilder(
                animation: _pulseController,
                builder: (_, _) => Opacity(
                  opacity: (1.0 - _pulseController.value) * 0.4,
                  child: Transform.scale(
                    scale: 1.0 + _pulseController.value * 0.5,
                    child: Container(
                      width: 128,
                      height: 128,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: LifePulseColors.primary.withValues(alpha: 0.3),
                          width: 1,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Container(
              width: 128,
              height: 128,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: widget.isListening ? 0.1 : 0.05),
                border: Border.all(
                  color: Colors.white.withValues(alpha: widget.isListening ? 0.15 : 0.08),
                  width: 1,
                ),
              ),
              child: Center(
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: widget.isListening ? 0.15 : 0.08),
                    boxShadow: widget.isListening
                        ? [BoxShadow(color: Colors.white.withValues(alpha: 0.1), blurRadius: 50)]
                        : null,
                  ),
                  child: Icon(
                    Icons.shield,
                    size: 48,
                    color: widget.isListening
                        ? LifePulseColors.primary
                        : LifePulseColors.onSurfaceVariant.withValues(alpha: 0.5),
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

class LiveMapPreview extends StatelessWidget {
  final double height;
  final bool showDirections;

  const LiveMapPreview({
    super.key,
    this.height = 220.0,
    this.showDirections = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: height,
      decoration: BoxDecoration(
        color: LifePulseColors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: LifePulseColors.outlineVariant.withValues(alpha: 0.3)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: CustomPaint(
          painter: _MapPainter(showRoute: showDirections),
        ),
      ),
    );
  }
}

class _MapPainter extends CustomPainter {
  final bool showRoute;
  _MapPainter({required this.showRoute});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF1A1A1A));

    final gridPaint = Paint()
      ..color = const Color(0x0AFFFFFF)
      ..strokeWidth = 1.0;
    for (double i = 0; i < size.width; i += 30) {
      canvas.drawLine(Offset(i, 0), Offset(i, size.height), gridPaint);
    }
    for (double i = 0; i < size.height; i += 30) {
      canvas.drawLine(Offset(0, i), Offset(size.width, i), gridPaint);
    }

    final roadPaint = Paint()
      ..color = const Color(0xFF2A2A2A)
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(0, size.height * 0.5), Offset(size.width, size.height * 0.5), roadPaint);
    canvas.drawLine(Offset(size.width * 0.5, 0), Offset(size.width * 0.5, size.height), roadPaint);

    final victimPoint = Offset(size.width * 0.65, size.height * 0.35);
    final pinPaint = Paint()..color = const Color(0xFFC5020B);
    canvas.drawCircle(victimPoint, 8, pinPaint);
    canvas.drawCircle(victimPoint, 4, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
