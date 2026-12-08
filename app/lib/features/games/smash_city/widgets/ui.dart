import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/buildings.dart';
import '../game/models.dart';
import '../game/painters.dart';
import '../theme.dart';

Color shade(Color c, double amt) {
  final hsl = HSLColor.fromColor(c);
  return hsl.withLightness((hsl.lightness + amt).clamp(0.0, 1.0)).toColor();
}

/// Soft rounded text. With [depth] it gets a clay-like extruded edge.
class SoftText extends StatelessWidget {
  final String text;
  final double size;
  final Color color;
  final Color? depth;
  final double weight;
  final double spacing;
  final TextAlign? align;

  const SoftText(
    this.text, {
    super.key,
    required this.size,
    this.color = AppColors.ink,
    this.depth,
    this.weight = 700,
    this.spacing = 0,
    this.align,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: align,
      style: AppText.style(
        size,
        color: color,
        weight: weight,
        spacing: spacing,
        height: 1.05,
        shadows: depth == null
            ? null
            : [
                Shadow(color: depth!, offset: Offset(0, size * 0.07)),
                Shadow(color: depth!.withValues(alpha: 0.35), offset: Offset(0, size * 0.14), blurRadius: size * 0.18),
              ],
      ),
    );
  }
}

/// Navy glass card with a faint light border, as on the ProCap screens.
class SoftPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  const SoftPanel({super.key, required this.child, this.padding = const EdgeInsets.all(12), this.radius = 22});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        color: Color.alphaBlend(AppColors.glass, AppColors.card.withValues(alpha: 0.72)),
        border: Border.all(color: AppColors.glassBorder),
      ),
      child: child,
    );
  }
}

/// Pill button: ice with navy text for the main action, glass for the rest.
class ClayButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback onTap;
  final bool secondary;
  final double height;
  final double fontSize;

  const ClayButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.secondary = false,
    this.height = 56,
    this.fontSize = 18,
  });

  @override
  State<ClayButton> createState() => _ClayButtonState();
}

class _ClayButtonState extends State<ClayButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final fg = widget.secondary ? AppColors.ink : AppColors.navyMid;
    return Semantics(
      button: true,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 80),
          scale: _down ? 0.97 : 1,
          child: Container(
            height: widget.height,
            padding: const EdgeInsets.symmetric(horizontal: 22),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.height / 2),
              gradient: widget.secondary ? null : AppColors.iceGradient,
              color: widget.secondary ? AppColors.glass : null,
              border: Border.all(color: widget.secondary ? AppColors.glassBorder : Colors.white.withValues(alpha: 0.35)),
              boxShadow: widget.secondary ? null : [BoxShadow(color: AppColors.ice.withValues(alpha: 0.25), blurRadius: 18, offset: const Offset(0, 8))],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.icon != null) ...[
                  Icon(widget.icon, color: fg, size: widget.fontSize * 1.2),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(widget.label, style: AppText.style(widget.fontSize, color: fg, weight: 700, spacing: 0.4)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Round glass icon button.
class RoundIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  const RoundIconButton({super.key, required this.icon, required this.onTap, this.size = 44});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Color.alphaBlend(AppColors.glass, AppColors.card),
          border: Border.all(color: AppColors.glassBorder),
        ),
        child: Icon(icon, color: AppColors.ink, size: size * 0.48),
      ),
    );
  }
}

enum IconKind { building, golden, bomb, clock }

/// A game item drawn at any size (menu decoration and legends).
class ItemIcon extends StatelessWidget {
  final IconKind kind;
  final BuildingType type;
  final double size;
  const ItemIcon(this.kind, {super.key, this.type = BuildingType.house, required this.size});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: Size(size, size * 1.1), painter: _ItemPainter(kind, type));
  }
}

class BuildingIcon extends StatelessWidget {
  final BuildingType type;
  final double size;
  const BuildingIcon(this.type, {super.key, required this.size});

  @override
  Widget build(BuildContext context) => ItemIcon(IconKind.building, type: type, size: size);
}

class _ItemPainter extends CustomPainter {
  final IconKind kind;
  final BuildingType type;
  _ItemPainter(this.kind, this.type);

  @override
  void paint(Canvas canvas, Size size) {
    switch (kind) {
      case IconKind.building:
        drawBuilding(canvas, size, type, type.index * 13 + 3);
      case IconKind.golden:
        drawBuilding(canvas, size, type, type.index * 13 + 3, golden: true, time: 1.3);
      case IconKind.bomb:
        drawBomb(canvas, size, 0.35);
      case IconKind.clock:
        drawClock(canvas, size, 1.5);
    }
  }

  @override
  bool shouldRepaint(covariant _ItemPainter old) => old.kind != kind || old.type != type;
}

/// Indigo animated background.
class SoftBackground extends StatefulWidget {
  final Widget child;
  const SoftBackground({super.key, required this.child});

  @override
  State<SoftBackground> createState() => _SoftBackgroundState();
}

class _SoftBackgroundState extends State<SoftBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 120))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, _) => CustomPaint(painter: BackgroundPainter(_c.value * 120)),
          ),
        ),
        widget.child,
      ],
    );
  }
}

double clampD(double v, double a, double b) => math.max(a, math.min(b, v));
