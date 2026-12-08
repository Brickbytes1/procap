import 'package:flutter/material.dart';
import '../game.dart';

/// The game's title: a little glass skyline over the name in ProCap's bold Inter.
/// Scales down to fit any width.
class GameLogo extends StatelessWidget {
  const GameLogo({super.key});

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 130,
            height: 118,
            child: CustomPaint(painter: _SkylinePainter()),
          ),
          const SizedBox(height: 6),
          const Text.rich(
            TextSpan(children: [
              TextSpan(text: 'Tower ', style: TextStyle(color: Color(0xFFE0ECFF))),
              TextSpan(text: 'Sort', style: TextStyle(color: Color(0xFFB0C8F8))),
            ]),
            style: TextStyle(fontSize: 52, height: 1, fontWeight: FontWeight.w800, letterSpacing: -1.2),
          ),
        ],
      ),
    );
  }
}

class _SkylinePainter extends CustomPainter {
  const _SkylinePainter();

  static const _bw = 34.0; // block width
  static const _bh = 14.0; // block height
  static const _gap = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    // (colour index, floors, roof style)
    const towers = [(0, 3, 0), (1, 5, 2), (2, 4, 1)];
    for (var t = 0; t < towers.length; t++) {
      final (ci, floors, roof) = towers[t];
      final color = floorColors[ci];
      final x = t * (_bw + 10);
      final base = size.height;
      for (var f = 0; f < floors; f++) {
        final y = base - (f + 1) * (_bh + _gap);
        _block(canvas, Rect.fromLTWH(x, y, _bw, _bh), color);
      }
      final top = base - floors * (_bh + _gap);
      _roof(canvas, x, top, color, roof);
    }
  }

  void _glass(Canvas canvas, Path p, Rect bounds, Color color) {
    canvas.drawPath(
      p,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(color, Colors.white, .28)!.withValues(alpha: .95),
            color.withValues(alpha: .75),
            Color.lerp(color, Colors.black, .22)!.withValues(alpha: .9),
          ],
        ).createShader(bounds),
    );
    canvas.save();
    canvas.clipPath(p);
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0, .4, 1],
          colors: [
            Colors.white.withValues(alpha: .4),
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: .12),
          ],
        ).createShader(bounds),
    );
    canvas.restore();
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: .65),
    );
  }

  void _block(Canvas canvas, Rect r, Color color) {
    _glass(canvas, Path()..addRRect(RRect.fromRectAndRadius(r, const Radius.circular(3))), r, color);
    final pane = Paint()..color = Colors.white.withValues(alpha: .7);
    for (var i = 0; i < 3; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(r.left + 5 + i * 10.5, r.top + 4, 6, r.height - 8),
          const Radius.circular(1.5),
        ),
        pane,
      );
    }
  }

  void _roof(Canvas canvas, double x, double top, Color color, int style) {
    switch (style) {
      case 0: // gabled
        final p = Path()
          ..moveTo(x - 1, top)
          ..lineTo(x + _bw / 2, top - 16)
          ..lineTo(x + _bw + 1, top)
          ..close();
        _glass(canvas, p, Rect.fromLTWH(x, top - 16, _bw, 16), color);
      case 1: // stepped crown
        final low = Rect.fromLTWH(x, top - 8, _bw, 8);
        final up = Rect.fromLTWH(x + 7, top - 17, _bw - 14, 9);
        _glass(canvas, Path()..addRRect(RRect.fromRectAndRadius(low, const Radius.circular(2))), low, color);
        _glass(canvas, Path()..addRRect(RRect.fromRectAndRadius(up, const Radius.circular(2))), up, color);
      default: // spire
        final base = Path()
          ..moveTo(x, top)
          ..lineTo(x + 7, top - 8)
          ..lineTo(x + _bw - 7, top - 8)
          ..lineTo(x + _bw, top)
          ..close();
        final spire = Path()
          ..moveTo(x + 12, top - 8)
          ..lineTo(x + _bw / 2, top - 22)
          ..lineTo(x + _bw - 12, top - 8)
          ..close();
        _glass(canvas, base, Rect.fromLTWH(x, top - 8, _bw, 8), color);
        _glass(canvas, spire, Rect.fromLTWH(x + 12, top - 22, _bw - 24, 14), color);
        canvas.drawLine(
          Offset(x + _bw / 2, top - 22),
          Offset(x + _bw / 2, top - 32),
          Paint()
            ..color = Colors.white.withValues(alpha: .9)
            ..strokeWidth = 1.5,
        );
        canvas.drawCircle(
          Offset(x + _bw / 2, top - 33),
          5,
          Paint()..color = Colors.redAccent.withValues(alpha: .35),
        );
        canvas.drawCircle(Offset(x + _bw / 2, top - 33), 2.4, Paint()..color = Colors.redAccent);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
