import 'package:flutter/material.dart';

/// The design's thin line icons (stroke 1.8 on a 24-point grid), for the top bar. Material's icons are heavier.
enum LineIcons { sun, moon, search, bell }

/// One [LineIcons] drawn in the surrounding icon colour and size.
class LineIcon extends StatelessWidget {
  const LineIcon(this.icon, {super.key});

  final LineIcons icon;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final size = theme.size ?? 24;
    return CustomPaint(size: Size.square(size), painter: _LinePainter(icon, theme.color ?? Colors.white));
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.icon, this.color);

  final LineIcons icon;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void line(double x1, double y1, double x2, double y2) => canvas.drawLine(Offset(x1, y1), Offset(x2, y2), paint);
    switch (icon) {
      case LineIcons.sun:
        canvas.drawCircle(const Offset(12, 12), 4, paint);
        line(12, 2, 12, 4);
        line(12, 20, 12, 22);
        line(2, 12, 4, 12);
        line(20, 12, 22, 12);
        line(4.9, 4.9, 6.3, 6.3);
        line(17.7, 17.7, 19.1, 19.1);
        line(4.9, 19.1, 6.3, 17.7);
        line(17.7, 6.3, 19.1, 4.9);
      case LineIcons.moon:
        canvas.drawPath(
          Path()
            ..moveTo(20, 14.5)
            ..arcToPoint(const Offset(9.5, 4), radius: const Radius.circular(8), largeArc: true)
            ..arcToPoint(const Offset(20, 14.5), radius: const Radius.circular(6.5), clockwise: false)
            ..close(),
          paint,
        );
      case LineIcons.search:
        canvas.drawCircle(const Offset(11, 11), 7, paint);
        line(20, 20, 16.5, 16.5);
      case LineIcons.bell:
        canvas.drawPath(
          Path()
            ..moveTo(6, 9)
            ..arcToPoint(const Offset(18, 9), radius: const Radius.circular(6))
            ..cubicTo(18, 15, 21, 16, 21, 16)
            ..lineTo(3, 16)
            ..cubicTo(3, 16, 6, 15, 6, 9),
          paint,
        );
        canvas.drawPath(Path()
          ..moveTo(10, 20)
          ..arcToPoint(const Offset(14, 20), radius: const Radius.circular(2), clockwise: false), paint);
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.icon != icon || old.color != color;
}
