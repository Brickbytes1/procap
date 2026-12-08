import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The shapes of the Stories row. A map pin filling [size], ProCap's mark for "a place": a round head whose sides run
/// straight on from the circle and meet in a softly rounded tip at the bottom middle.
Path pinPath(Size size) {
  final w = size.width;
  final h = size.height;
  final r = w / 2;
  // Where the sides leave the circle: the points whose tangents pass through the tip.
  final reach = h - r;
  final drop = r * r / reach;
  final across = r * math.sqrt(1 - math.pow(r / reach, 2));
  final left = Offset(r - across, r + drop);
  final right = Offset(r + across, r + drop);
  // The tip is rounded: the sides stop a little short and a curve joins them.
  const soften = 0.12;
  Offset towardsTip(Offset from) => Offset.lerp(Offset(r, h), from, soften)!;
  return Path()
    ..moveTo(towardsTip(left).dx, towardsTip(left).dy)
    ..lineTo(left.dx, left.dy)
    ..arcToPoint(right, radius: Radius.circular(r), largeArc: true)
    ..lineTo(towardsTip(right).dx, towardsTip(right).dy)
    ..quadraticBezierTo(r, h, towardsTip(left).dx, towardsTip(left).dy)
    ..close();
}

/// A house, as a child draws one: a roof with a soft peak and eaves that overhang the walls, a chimney on the right
/// slope, and walls with rounded bottom corners.
Path housePath(Size size) {
  final w = size.width;
  final h = size.height;
  final eaves = h * 0.42;
  const overhang = 6.0;
  const corner = 10.0;
  final house = Path()
    ..moveTo(w / 2 - 5, 4)
    ..quadraticBezierTo(w / 2, 0, w / 2 + 5, 4)
    ..lineTo(w - 2, eaves - 4)
    ..quadraticBezierTo(w, eaves, w - 4, eaves)
    ..lineTo(w - overhang, eaves)
    ..lineTo(w - overhang, h - corner)
    ..quadraticBezierTo(w - overhang, h, w - overhang - corner, h)
    ..lineTo(overhang + corner, h)
    ..quadraticBezierTo(overhang, h, overhang, h - corner)
    ..lineTo(overhang, eaves)
    ..lineTo(4, eaves)
    ..quadraticBezierTo(0, eaves, 2, eaves - 4)
    ..close();
  // The chimney rises from the right slope of the roof.
  double roofAt(double x) => (x - w / 2) / (w / 2) * eaves;
  final left = w * 0.70;
  final right = w * 0.82;
  final chimney = Path()
    ..moveTo(left, roofAt(left) + 2)
    ..lineTo(left, 6)
    ..quadraticBezierTo(left, 4, left + 2, 4)
    ..lineTo(right - 2, 4)
    ..quadraticBezierTo(right, 4, right, 6)
    ..lineTo(right, roofAt(right) + 2)
    ..close();
  return Path.combine(PathOperation.union, house, chimney);
}

/// How far the round hole in a hollow pin reaches from its middle, as a share of the pin's width.
const pinHoleRadius = 0.36;

/// [pinPath] with a round hole in its head, like a map marker: fill it to draw a hollow pin.
Path hollowPinPath(Size size) => Path.combine(
      PathOperation.difference,
      pinPath(size),
      Path()..addOval(Rect.fromCircle(center: Offset(size.width / 2, size.width / 2), radius: size.width * pinHoleRadius)),
    );

/// Clips its child to a shape such as [pinPath].
class ShapeClipper extends CustomClipper<Path> {
  const ShapeClipper(this.shape);

  final Path Function(Size size) shape;

  @override
  Path getClip(Size size) => shape(size);

  @override
  bool shouldReclip(ShapeClipper oldClipper) => oldClipper.shape != shape;
}

/// Draws the outline of a shape such as [pinPath] over its child, or with [fill], the whole shape. A filled shape
/// can shade from [colour] at the top to [bottomColour], and stand on a small shadow.
class ShapeOutline extends CustomPainter {
  const ShapeOutline(this.shape, {required this.colour, this.bottomColour, this.width = 0, this.fill = false, this.shadow = false});

  final Path Function(Size size) shape;
  final Color colour;
  final Color? bottomColour;
  final double width;
  final bool fill;
  final bool shadow;

  @override
  void paint(Canvas canvas, Size size) {
    final path = shape(size);
    if (shadow) {
      // A small oval on the ground under the tip, as a pin standing on a map.
      canvas.drawOval(
        Rect.fromCenter(center: Offset(size.width / 2, size.height + 1), width: size.width * 0.42, height: 6),
        Paint()
          ..color = const Color(0x400A1A40)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      );
    }
    final paint = Paint()
      ..style = fill ? PaintingStyle.fill : PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = width
      ..color = colour;
    if (bottomColour case final bottom?) {
      paint.shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [colour, bottom]).createShader(Offset.zero & size);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(ShapeOutline old) =>
      old.colour != colour || old.bottomColour != bottomColour || old.width != width || old.shape != shape || old.fill != fill || old.shadow != shadow;
}
