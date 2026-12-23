import 'dart:ui' show PointMode;

import 'package:material_ui/material_ui.dart';

/// The background of the connection page: a soft glow behind the form, and a
/// grid of dots that fades towards the middle.
class ConnectionBackdrop extends StatelessWidget {
  const ConnectionBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return RepaintBoundary(
      child: CustomPaint(
        painter: _BackdropPainter(
          glow: colors.secondary.withValues(alpha: 0.25),
          dots: colors.primary.withValues(alpha: 0.2),
        ),
      ),
    );
  }
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter({required this.glow, required this.dots});

  static const _dotDistance = 20.0;

  final Color glow;
  final Color dots;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0.6, 0),
          radius: 0.9,
          colors: [glow, glow.withValues(alpha: 0)],
        ).createShader(rect),
    );
    canvas.drawPoints(
      PointMode.points,
      [
        for (var x = _dotDistance / 2; x < size.width; x += _dotDistance)
          for (var y = _dotDistance / 2; y < size.height; y += _dotDistance)
            Offset(x, y),
      ],
      Paint()
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [dots, dots.withValues(alpha: 0), dots],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_BackdropPainter oldDelegate) =>
      glow != oldDelegate.glow || dots != oldDelegate.dots;
}
