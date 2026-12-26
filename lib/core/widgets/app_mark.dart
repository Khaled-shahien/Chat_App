import 'package:flutter/material.dart';

/// The bubble of the app icon, in the color of the theme. Decoration only.
class AppMark extends StatelessWidget {
  const AppMark({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(size, size * 38.5 / 42),
      painter: _MarkPainter(Theme.of(context).colorScheme.primary),
    ),
  );
}

/// Same shape as `drawable/ic_launcher_foreground.xml`: 42 by 38.5 units.
class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 42);
    final bubble = Path()
      ..fillType = PathFillType.evenOdd
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(0, 0, 42, 30),
          const Radius.circular(10),
        ),
      );
    for (final x in const [11.0, 21.0, 31.0]) {
      bubble.addOval(Rect.fromCircle(center: Offset(x, 15), radius: 3));
    }
    final paint = Paint()..color = color;
    canvas
      ..drawPath(bubble, paint)
      ..drawPath(
        Path()
          ..moveTo(10, 30)
          ..lineTo(20, 30)
          ..lineTo(10, 38.5)
          ..close(),
        paint,
      );
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.color != color;
}
