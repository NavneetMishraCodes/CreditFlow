import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// A small animated progress ring used in the dashboard hero.
///
/// One `TweenAnimationBuilder` and a painter — no controllers to dispose and no
/// rebuild of the surrounding screen while it animates.
class BalanceRing extends StatelessWidget {
  const BalanceRing({
    super.key,
    required this.progress,
    required this.center,
    this.size = 82,
    this.strokeWidth = 7,
  });

  /// 0..1
  final double progress;
  final Widget center;
  final double size;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: progress.clamp(0, 1).toDouble()),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, value, child) {
          return CustomPaint(
            painter: _RingPainter(progress: value, strokeWidth: strokeWidth),
            child: Center(child: child),
          );
        },
        child: center,
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.progress, required this.strokeWidth});

  final double progress;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(strokeWidth / 2);

    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.9);
    canvas.drawArc(arcRect, 0, math.pi * 2, false, track);

    if (progress <= 0) return;

    final sweep = math.pi * 2 * progress;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..shader = const SweepGradient(
        colors: <Color>[
          Color(0xFF5EEAD4),
          Color(0xFF10B981),
          Color(0xFF047857),
        ],
        transform: GradientRotation(-math.pi / 2),
      ).createShader(arcRect);
    canvas.drawArc(arcRect, -math.pi / 2, sweep, false, arc);
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.strokeWidth != strokeWidth;
}
