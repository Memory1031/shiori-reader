import 'package:flutter/material.dart';

import '../../app/theme/shiori_theme.dart';

/// Small code-native illustration; no remote asset or loading animation.
class EmptyBooks extends StatelessWidget {
  const EmptyBooks({super.key, this.search = false});
  final bool search;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: 120,
      height: 88,
      child: CustomPaint(
        painter: _BooksPainter(
          Theme.of(context).colorScheme,
          Theme.of(context).accentMark,
          search,
        ),
      ),
    ),
  );
}

class _BooksPainter extends CustomPainter {
  _BooksPainter(this.colors, this.mark, this.search);
  final Color mark;
  final bool search;
  final ColorScheme colors;
  @override
  void paint(Canvas canvas, Size size) {
    final light = colors.brightness == Brightness.light;
    final ink = Paint()..color = mark;
    canvas.drawOval(
      Rect.fromLTWH(4, 72, 112, 12),
      Paint()..color = mark.withValues(alpha: .08),
    );
    for (var i = 0; i < 3; i++) {
      canvas.save();
      canvas.translate(19 + i * 28.0, 72);
      canvas.rotate((i - 1) * .13);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, -62 - i * 4, 25, 62 + i * 4),
        const Radius.circular(3),
      );
      canvas.drawRRect(
        rect,
        Paint()
          ..color = Color.lerp(
            colors.surfaceContainerHighest,
            mark,
            light ? .32 + i * .28 : .12 + i * .19,
          )!,
      );
      canvas.drawLine(
        const Offset(5, -50),
        const Offset(5, -6),
        Paint()
          ..color = colors.surface.withValues(alpha: .7)
          ..strokeWidth = 1,
      );
      canvas.drawLine(
        const Offset(10, -14),
        const Offset(19, -14),
        Paint()
          ..color = colors.surface
          ..strokeWidth = 2,
      );
      canvas.restore();
    }
    if (search && light) {
      const center = Offset(88, 51);
      final stroke = Paint()
        ..color = colors.primary
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3;
      canvas.drawLine(const Offset(98, 61), const Offset(110, 73), stroke);
      canvas.drawCircle(
        center,
        14,
        Paint()..color = colors.surface.withValues(alpha: .88),
      );
      canvas.drawCircle(center, 14, stroke);
    } else {
      canvas.drawCircle(const Offset(105, 12), 3, ink);
    }
  }

  @override
  bool shouldRepaint(_BooksPainter oldDelegate) =>
      oldDelegate.colors != colors ||
      oldDelegate.search != search ||
      oldDelegate.mark != mark;
}
