import 'dart:math';

import 'package:flutter/widgets.dart';

/// A circle that closes as more is read.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    required this.part,
    required this.color,
    this.size = 44,
    this.child,
    super.key,
  });

  /// From 0 to 1.
  final double part;
  final Color color;
  final double size;
  final Widget? child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _RingPainter(part, color),
    child: SizedBox.square(
      dimension: size,
      child: Center(child: child),
    ),
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.part, this.color);

  static const _width = 4.5;

  final double part;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final circle = (Offset.zero & size).deflate(_width / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _width
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(circle, paint..color = color.withValues(alpha: 0.22));
    if (part > 0) {
      canvas.drawArc(
        circle,
        -pi / 2,
        2 * pi * part.clamp(0.02, 1),
        false,
        paint..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.part != part || old.color != color;
}
