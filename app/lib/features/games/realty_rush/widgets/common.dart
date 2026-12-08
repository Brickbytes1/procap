import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../audio/sfx.dart';
import '../theme.dart';

class CoinIcon extends StatelessWidget {
  final double size;
  const CoinIcon({super.key, this.size = 22});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppColors.goldGradient,
        border: Border.all(color: const Color(0xFFFFF1CC).withValues(alpha: 0.7), width: size * 0.06),
      ),
      alignment: Alignment.center,
      child: Container(
        width: size * 0.52,
        height: size * 0.52,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFF9A6A18).withValues(alpha: 0.55), width: size * 0.07),
        ),
      ),
    );
  }
}

/// Pill showing the coin balance; the number rolls when it changes.
class CoinChip extends StatelessWidget {
  final int coins;
  final VoidCallback? onTap;
  const CoinChip({super.key, required this.coins, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(5, 5, 13, 5),
        decoration: BoxDecoration(
          color: AppColors.glass,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: AppColors.glassBorder),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const CoinIcon(size: 24),
          const SizedBox(width: 7),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: coins.toDouble(), end: coins.toDouble()),
            duration: const Duration(milliseconds: 500),
            builder: (_, v, _) => AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: Text('$coins',
                  key: ValueKey(coins),
                  style: const TextStyle(
                      fontFamily: monoFont,
                      fontSize: 15.5,
                      color: AppColors.ink)),
            ),
          ),
        ]),
      ),
    );
  }
}

/// The game's pill button: ProCap's glossy light indigo by default, a soft glow, and a gentle press.
class BigButton extends StatefulWidget {
  final String label;
  final Widget? leading;
  final Widget? trailing;
  final Gradient gradient;

  /// The glow under the button.
  final Color shadowColor;
  final Color textColor;
  final VoidCallback? onPressed;
  final double height;
  final double fontSize;

  const BigButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.leading,
    this.trailing,
    this.gradient = AppColors.primaryGradient,
    this.shadowColor = const Color(0x667AA0EC),
    this.textColor = AppColors.navy,
    this.height = 56,
    this.fontSize = 17,
    this.horizontalPadding = 22,
  });

  final double horizontalPadding;

  @override
  State<BigButton> createState() => _BigButtonState();
}

class _BigButtonState extends State<BigButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTap: enabled
            ? () {
                HapticFeedback.selectionClick();
                Sfx.play(Sound.tap);
                widget.onPressed!();
              }
            : null,
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: const Duration(milliseconds: 90),
          child: Container(
            height: widget.height,
            padding: EdgeInsets.symmetric(horizontal: widget.horizontalPadding),
            decoration: BoxDecoration(
              gradient: widget.gradient,
              borderRadius: BorderRadius.circular(widget.height / 2),
              border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
              boxShadow: [
                BoxShadow(color: widget.shadowColor.withValues(alpha: 0.35), blurRadius: 22, offset: const Offset(0, 8), spreadRadius: -6),
              ],
            ),
            alignment: Alignment.center,
            child: IconTheme(
              data: IconThemeData(color: widget.textColor, size: 22),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.leading != null) ...[
                    widget.leading!,
                    const SizedBox(width: 10)
                  ],
                  Flexible(
                    child: Text(widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: widget.fontSize > 17 ? 17 : widget.fontSize,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.1,
                            color: widget.textColor)),
                  ),
                  if (widget.trailing != null) ...[
                    const SizedBox(width: 10),
                    widget.trailing!
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class StarRow extends StatelessWidget {
  final int stars;
  final double size;
  final bool animate;
  const StarRow(
      {super.key, required this.stars, this.size = 22, this.animate = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(3, (i) {
        final on = i < stars;
        final star = Icon(Icons.star_rounded,
            size: size,
            color: on ? AppColors.gold : Colors.white.withValues(alpha: 0.18));
        if (!animate || !on) return star;
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: Duration(milliseconds: 500 + i * 350),
          curve: Curves.elasticOut,
          builder: (_, v, child) =>
              Transform.scale(scale: v.clamp(0.0, 1.4), child: child),
          child: star,
        );
      }),
    );
  }
}

/// Lightweight falling-confetti overlay used on the win dialog.
class Confetti extends StatefulWidget {
  const Confetti({super.key});

  @override
  State<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<Confetti>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(seconds: 4))
    ..repeat();
  final _rng = math.Random(7);
  late final List<_Piece> _pieces = List.generate(
      46,
      (_) => _Piece(
            x: _rng.nextDouble(),
            phase: _rng.nextDouble(),
            speed: 0.6 + _rng.nextDouble() * 0.8,
            size: 6 + _rng.nextDouble() * 7,
            color: [
              AppColors.gold,
              AppColors.coral,
              AppColors.teal,
              AppColors.mint,
              Colors.white,
            ][_rng.nextInt(5)],
            spin: _rng.nextDouble() * 6,
          ));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) =>
            CustomPaint(painter: _ConfettiPainter(_pieces, _c.value), size: Size.infinite),
      ),
    );
  }
}

class _Piece {
  final double x, phase, speed, size, spin;
  final Color color;
  _Piece(
      {required this.x,
      required this.phase,
      required this.speed,
      required this.size,
      required this.color,
      required this.spin});
}

class _ConfettiPainter extends CustomPainter {
  final List<_Piece> pieces;
  final double t;
  _ConfettiPainter(this.pieces, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in pieces) {
      final prog = ((t * p.speed + p.phase) % 1.0);
      final y = prog * (size.height + 40) - 20;
      final x = p.x * size.width + math.sin(prog * 8 + p.phase * 6) * 18;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(prog * p.spin * 6);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.55),
            const Radius.circular(2)),
        Paint()..color = p.color,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}

/// Faint land-survey contour lines behind the game, as on ProCap's cards.
class SkylineBackdrop extends StatelessWidget {
  const SkylineBackdrop({super.key});

  @override
  Widget build(BuildContext context) =>
      IgnorePointer(child: ClipRect(child: CustomPaint(painter: _ContourPainter(), size: Size.infinite)));
}

class _ContourPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final (centre, rings, alpha) in [
      (Offset(size.width * 0.85, size.height * 0.12), 12, 0.07),
      (Offset(size.width * 0.1, size.height * 0.78), 10, 0.05),
    ]) {
      paint.color = Colors.white.withValues(alpha: alpha);
      for (var ring = 1; ring <= rings; ring++) {
        final path = Path();
        for (var k = 0; k <= 90; k++) {
          final angle = k / 90 * 2 * math.pi;
          final radius = ring * 30.0 * (1 + 0.13 * math.sin(angle * 3 + ring * 0.5) + 0.05 * math.cos(angle * 5));
          final point = centre + Offset(math.cos(angle) * radius * 1.3, math.sin(angle) * radius);
          k == 0 ? path.moveTo(point.dx, point.dy) : path.lineTo(point.dx, point.dy);
        }
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_ContourPainter old) => false;
}
