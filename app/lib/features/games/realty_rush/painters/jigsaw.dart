import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/property.dart';
import 'scene_painter.dart';

/// Describes the interlocking tab/blank pattern of a whole puzzle.
///
/// Every internal edge is shared by two pieces: one gets a knob sticking out,
/// the neighbour gets the matching socket, so the pieces really lock together.
class JigsawShape {
  final int cols, rows;
  late final List<List<int>> _v; // rows × (cols-1): knob on piece's right edge
  late final List<List<int>> _h; // (rows-1) × cols: knob on piece's bottom edge

  JigsawShape(this.cols, this.rows, int seed) {
    final r = math.Random(seed);
    int sign() => r.nextBool() ? 1 : -1;
    _v = List.generate(rows, (_) => List.generate(math.max(0, cols - 1), (_) => sign()));
    _h = List.generate(math.max(0, rows - 1), (_) => List.generate(cols, (_) => sign()));
  }

  int _top(int r, int c) => r == 0 ? 0 : -_h[r - 1][c];
  int _right(int r, int c) => c >= cols - 1 ? 0 : _v[r][c];
  int _bottom(int r, int c) => r >= rows - 1 ? 0 : _h[r][c];
  int _left(int r, int c) => c == 0 ? 0 : -_v[r][c - 1];

  /// How far a knob can stick out of a cell, as a fraction of the cell size.
  static const double overhang = 0.24;

  // Control points (t along edge, h outward) for a symmetric knob. Mirrored
  // halves guarantee the socket on the neighbour fits the knob exactly.
  static const List<List<double>> _knob = [
    [0.44, 0.00, 0.43, 0.05, 0.42, 0.08],
    [0.33, 0.14, 0.39, 0.23, 0.50, 0.23],
    [0.61, 0.23, 0.67, 0.14, 0.58, 0.08],
    [0.57, 0.05, 0.56, 0.00, 0.62, 0.00],
  ];

  void _edge(Path p, Offset a, Offset b, Offset n, int sign) {
    if (sign == 0) {
      p.lineTo(b.dx, b.dy);
      return;
    }
    final d = b - a;
    final len = d.distance;
    Offset pt(double t, double h) => a + d * t + n * (h * len * sign);
    final s = pt(0.38, 0);
    p.lineTo(s.dx, s.dy);
    for (final k in _knob) {
      final c1 = pt(k[0], k[1]), c2 = pt(k[2], k[3]), e = pt(k[4], k[5]);
      p.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, e.dx, e.dy);
    }
    p.lineTo(b.dx, b.dy);
  }

  /// Outline of piece [col],[row]. Its cell's top-left sits at ([o],[o]) so
  /// there is room around the cell for knobs that stick out.
  Path path(int col, int row, double tw, double th, double o) {
    final tl = Offset(o, o), tr = Offset(o + tw, o);
    final br = Offset(o + tw, o + th), bl = Offset(o, o + th);
    final p = Path()..moveTo(tl.dx, tl.dy);
    _edge(p, tl, tr, const Offset(0, -1), _top(row, col));
    _edge(p, tr, br, const Offset(1, 0), _right(row, col));
    _edge(p, br, bl, const Offset(0, 1), _bottom(row, col));
    _edge(p, bl, tl, const Offset(-1, 0), _left(row, col));
    return p..close();
  }
}

/// Paints one jigsaw piece: the picture clipped to the piece outline, with a
/// bevelled edge and (when loose) a drop shadow.
class JigsawPiecePainter extends CustomPainter {
  final Property property;
  final JigsawShape shape;
  final int col, row;
  final double pad;
  final bool selected, locked, lifted;

  JigsawPiecePainter({
    required this.property,
    required this.shape,
    required this.col,
    required this.row,
    required this.pad,
    required this.selected,
    required this.locked,
    required this.lifted,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final tw = size.width - 2 * pad, th = size.height - 2 * pad;
    final path = shape.path(col, row, tw, th, pad);

    if (!locked) {
      canvas.drawPath(
        path.shift(Offset(0, lifted ? 7 : 2)),
        Paint()
          ..color = Colors.black.withValues(alpha: lifted ? 0.5 : 0.35)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, lifted ? 7 : 2.5),
      );
    }

    canvas.save();
    canvas.clipPath(path);
    final sw = kSceneW / shape.cols, sh = kSceneH / shape.rows;
    canvas.translate(pad, pad);
    canvas.scale(tw / sw, th / sh);
    canvas.translate(-col * sw, -row * sh);
    canvas.drawPicture(SceneCache.of(property));
    canvas.restore();

    if (selected) {
      canvas.drawPath(path, Paint()..color = const Color(0xFFFFC94D).withValues(alpha: 0.25));
    }

    // bevel: light edge top-left, dark edge bottom-right
    final seam = locked ? 0.22 : 0.45;
    canvas.save();
    canvas.clipPath(path);
    canvas.drawPath(
      path.shift(const Offset(-0.9, -0.9)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withValues(alpha: locked ? 0.18 : 0.4),
    );
    canvas.drawPath(
      path.shift(const Offset(0.9, 0.9)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.black.withValues(alpha: seam * 0.6),
    );
    canvas.restore();
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = Colors.black.withValues(alpha: seam),
    );

    if (selected) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..strokeJoin = StrokeJoin.round
          ..color = const Color(0xFFFFC94D),
      );
    }
  }

  @override
  bool shouldRepaint(JigsawPiecePainter old) =>
      old.property.id != property.id ||
      old.shape != shape ||
      old.col != col ||
      old.row != row ||
      old.pad != pad ||
      old.selected != selected ||
      old.locked != locked ||
      old.lifted != lifted;
}
