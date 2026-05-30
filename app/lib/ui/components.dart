import 'dart:ui';
import 'package:flutter/material.dart';
import 'theme.dart';

// ─────────────────────────────────────────────
//  GLASS CARD CUSTOM DECORATOR
// ─────────────────────────────────────────────

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double blur;
  final double borderRadius;
  final Color borderColor;
  final Color fillColor;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.blur = 16.0,
    this.borderRadius = 16.0,
    this.borderColor = const Color(0x122A4070),
    this.fillColor = const Color(0x0C0C1524),
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          decoration: BoxDecoration(
            color: fillColor,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(color: borderColor, width: 1.2),
          ),
          padding: padding,
          child: child,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  SWIPE TO CONFIRM GESTURE BUTTON
// ─────────────────────────────────────────────

class SwipeToConfirmButton extends StatefulWidget {
  final String text;
  final VoidCallback onConfirm;
  final Color trackColor;
  final Color thumbColor;
  final IconData icon;

  const SwipeToConfirmButton({
    super.key,
    required this.text,
    required this.onConfirm,
    this.trackColor = const Color(0x1BFFFFFF),
    this.thumbColor = Colors.white,
    this.icon = Icons.arrow_forward_rounded,
  });

  @override
  State<SwipeToConfirmButton> createState() => _SwipeToConfirmButtonState();
}

class _SwipeToConfirmButtonState extends State<SwipeToConfirmButton> {
  double _dragProgress = 0.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double maxDragWidth = constraints.maxWidth - 58; // 50 width + padding margins
        return Container(
          width: double.infinity,
          height: 58,
          decoration: BoxDecoration(
            color: widget.trackColor,
            borderRadius: BorderRadius.circular(29),
            border: Border.all(color: Colors.white12, width: 1.2),
          ),
          child: Stack(
            children: [
              // Track Label
              Center(
                child: Opacity(
                  opacity: (1.0 - _dragProgress * 1.5).clamp(0.1, 1.0),
                  child: Text(
                    widget.text,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ),
              // Draggable Pill
              Positioned(
                left: 4 + (_dragProgress * maxDragWidth),
                top: 4,
                bottom: 4,
                child: GestureDetector(
                  onHorizontalDragUpdate: (details) {
                    setState(() {
                      _dragProgress = (_dragProgress + details.primaryDelta! / maxDragWidth).clamp(0.0, 1.0);
                    });
                  },
                  onHorizontalDragEnd: (details) {
                    if (_dragProgress > 0.85) {
                      setState(() {
                        _dragProgress = 1.0;
                      });
                      widget.onConfirm();
                      Future.delayed(const Duration(milliseconds: 1000), () {
                        if (mounted) {
                          setState(() {
                            _dragProgress = 0.0;
                          });
                        }
                      });
                    } else {
                      setState(() {
                        _dragProgress = 0.0;
                      });
                    }
                  },
                  child: Container(
                    width: 50,
                    decoration: BoxDecoration(
                      color: widget.thumbColor,
                      shape: BoxShape.circle,
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black38,
                          blurRadius: 4,
                          offset: Offset(0, 2),
                        )
                      ],
                    ),
                    child: Icon(
                      widget.icon,
                      color: widget.thumbColor == Colors.white ? Colors.black : Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────
//  EMERGENCY COUNTDOWN ANIMATED RING
// ─────────────────────────────────────────────

class CountdownRing extends StatelessWidget {
  final int remainingSeconds;
  final double progress;
  final Color color;

  const CountdownRing({
    super.key,
    required this.remainingSeconds,
    required this.progress,
    this.color = RoadSoSColors.accentRed,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        // Pulsing background shadow
        Container(
          width: 172,
          height: 172,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: color.withOpacity(0.22),
                blurRadius: 28,
                spreadRadius: 2,
              )
            ],
          ),
        ),
        // Progress ring indicator
        SizedBox(
          width: 160,
          height: 160,
          child: CircularProgressIndicator(
            value: 1.0 - progress,
            strokeWidth: 8,
            valueColor: AlwaysStoppedAnimation<Color>(color),
            backgroundColor: Colors.white.withOpacity(0.08),
            strokeCap: StrokeCap.round,
          ),
        ),
        // Central counter layout
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$remainingSeconds',
              style: const TextStyle(
                fontSize: 68,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                height: 1.0,
              ),
            ),
            const Text(
              'SECONDS LEFT',
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                color: Colors.white54,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────
//  SAFETY CHECKLIST ITEM TILE
// ─────────────────────────────────────────────

class ChecklistTile extends StatelessWidget {
  final String label;
  final bool isCompleted;

  const ChecklistTile({
    super.key,
    required this.label,
    required this.isCompleted,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 24.0),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isCompleted ? RoadSoSColors.accentTeal.withOpacity(0.12) : Colors.white12,
              border: Border.all(
                color: isCompleted ? RoadSoSColors.accentTeal : Colors.white24,
                width: 1.5,
              ),
            ),
            child: Icon(
              Icons.check_rounded,
              size: 14,
              color: isCompleted ? RoadSoSColors.accentTeal : Colors.transparent,
            ),
          ),
          const SizedBox(width: 16),
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: isCompleted ? FontWeight.w800 : FontWeight.w500,
              color: isCompleted ? Colors.white : Colors.white54,
            ),
          ),
        ],
      ),
    );
  }
}
