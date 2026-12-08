import 'dart:math';
import 'package:flutter/material.dart';

String formatTime(int ms) {
  final m = ms ~/ 60000;
  final s = (ms ~/ 1000) % 60;
  final cs = (ms ~/ 10) % 100;
  return '$m:${s.toString().padLeft(2, '0')}.${cs.toString().padLeft(2, '0')}';
}

/// Falling confetti celebration.
class Confetti extends StatefulWidget {
  const Confetti({super.key});

  @override
  State<Confetti> createState() => _ConfettiState();
}

class _Piece {
  _Piece(Random r)
      : x = r.nextDouble(),
        delay = r.nextDouble() * .35,
        speed = .7 + r.nextDouble() * .6,
        size = 6 + r.nextDouble() * 8,
        spin = (r.nextDouble() - .5) * 14,
        sway = (r.nextDouble() - .5) * .08,
        color = [
          const Color(0xFFEF5350),
          const Color(0xFF42A5F5),
          const Color(0xFF66BB6A),
          const Color(0xFFFFCA28),
          const Color(0xFFAB47BC),
          const Color(0xFFFF7043),
        ][r.nextInt(6)];

  final double x, delay, speed, size, spin, sway;
  final Color color;
}

class _ConfettiState extends State<Confetti>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  )..forward();
  late final List<_Piece> _pieces = () {
    final r = Random();
    return List.generate(140, (_) => _Piece(r));
  }();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => CustomPaint(
        size: Size.infinite,
        painter: _ConfettiPainter(_pieces, _c.value),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.pieces, this.t);
  final List<_Piece> pieces;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in pieces) {
      final lt = ((t - p.delay) / (1 - p.delay)).clamp(0.0, 1.0);
      if (lt <= 0 || lt >= 1) continue;
      final dx = (p.x + sin(lt * 9) * p.sway) * size.width;
      final dy = (-.05 + lt * p.speed * 1.2) * size.height;
      canvas.save();
      canvas.translate(dx, dy);
      canvas.rotate(lt * p.spin);
      final paint = Paint()..color = p.color.withValues(alpha: 1 - lt * .4);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * .55),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => old.t != t;
}
