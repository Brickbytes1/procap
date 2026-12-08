import 'dart:math';

import 'package:flutter/material.dart';

import 'bytes_repository.dart';

/// The frame each byte shape draws, as in the design: a six-petal flower, a twelve-point star, a blob, an arch and
/// a soft ten-petal flower.
ShapeBorder byteFrame(ByteShape shape) => ByteFrameBorder(shape);

/// The design's blob: a circle pushed out of round, also used for your photo on the Drop a byte card.
BorderRadius blobRadius(Size size) => BorderRadius.only(
      topLeft: Radius.elliptical(size.width * 0.58, size.height * 0.45),
      topRight: Radius.elliptical(size.width * 0.42, size.height * 0.55),
      bottomRight: Radius.elliptical(size.width * 0.63, size.height * 0.45),
      bottomLeft: Radius.elliptical(size.width * 0.37, size.height * 0.55),
    );

class ByteFrameBorder extends ShapeBorder {
  const ByteFrameBorder(this.shape);

  final ByteShape shape;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  ShapeBorder scale(double t) => this;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => getOuterPath(rect);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => switch (shape) {
        ByteShape.blob => Path()..addRRect(blobRadius(rect.size).toRRect(rect)),
        ByteShape.arch => Path()
          ..addRRect(
            BorderRadius.only(
              topLeft: Radius.elliptical(rect.width * 0.5, rect.height * 0.4),
              topRight: Radius.elliptical(rect.width * 0.5, rect.height * 0.4),
              bottomLeft: Radius.elliptical(rect.width * 0.16, rect.height * 0.16),
              bottomRight: Radius.elliptical(rect.width * 0.16, rect.height * 0.16),
            ).toRRect(rect),
          ),
        ByteShape.star => _star(rect, points: 12, inner: 0.8),
        ByteShape.ticket => _flower(rect, petals: 6, depth: 0.12),
        ByteShape.burst => _flower(rect, petals: 10, depth: 0.064),
      };

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  bool operator ==(Object other) => other is ByteFrameBorder && other.shape == shape;

  @override
  int get hashCode => shape.hashCode;
}

/// A round outline whose radius waves [petals] times; [depth] is how deep the waves cut, as a share of the width.
Path _flower(Rect rect, {required int petals, required double depth}) {
  const steps = 96;
  return Path()
    ..addPolygon([
      for (var k = 0; k < steps; k++)
        () {
          final angle = k / steps * 2 * pi;
          final radius = 0.5 - depth / 2 + depth / 2 * cos(petals * angle);
          return Offset(rect.center.dx + radius * rect.width * cos(angle), rect.center.dy + radius * rect.height * sin(angle));
        }(),
    ], true);
}

Path _star(Rect rect, {required int points, required double inner}) => Path()
  ..addPolygon([
    for (var k = 0; k < points * 2; k++)
      () {
        final angle = k / (points * 2) * 2 * pi - pi / 2;
        final radius = k.isOdd ? inner / 2 : 0.5;
        return Offset(rect.center.dx + radius * rect.width * cos(angle), rect.center.dy + radius * rect.height * sin(angle));
      }(),
  ], true);
