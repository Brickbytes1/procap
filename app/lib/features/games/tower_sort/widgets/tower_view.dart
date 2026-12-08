import 'package:flutter/material.dart';
import '../game.dart';

const _gold = Color(0xFFF6C860);
const _ice = Color(0xFFB0C8F8);

/// One tower: a column of glass building floors.
/// When a tower is finished, its top floor turns into a roof and its ground
/// floor gets a door, so it looks like a real building.
class TowerView extends StatelessWidget {
  const TowerView({
    super.key,
    required this.floors,
    required this.capacity,
    required this.selected,
    required this.width,
    required this.floorHeight,
    required this.onTap,
  });

  final List<int> floors;
  final int capacity;
  final bool selected;
  final double width;
  final double floorHeight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final done = isTowerDone(floors, capacity);
    final lifted = selected ? topRun(floors) : 0;
    final h = capacity * floorHeight + 20;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: width,
        height: h + 30,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                height: h,
                // 7px (not 8) so a full tower still fits inside the thicker
                // 2.5px border used when it is selected or finished.
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .05),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: selected
                        ? _ice
                        : done
                            ? _gold
                            : Colors.white24,
                    width: selected || done ? 2.5 : 1.5,
                  ),
                  boxShadow: selected || done
                      ? [
                          BoxShadow(
                            color: (selected ? _ice : _gold)
                                .withValues(alpha: .45),
                            blurRadius: 18,
                            spreadRadius: 1,
                          ),
                        ]
                      : const [],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    for (var i = floors.length - 1; i >= 0; i--)
                      if (done && i == floors.length - 1)
                        _Roof(
                          color: floorColors[floors[i]],
                          height: floorHeight,
                          style: floors[i] % 3,
                        )
                      else
                        _GlassFloor(
                          color: floorColors[floors[i]],
                          height: floorHeight,
                          panes: width < 56
                              ? 2
                              : width < 96
                                  ? 3
                                  : 4,
                          door: done && i == 0,
                          lifted: i >= floors.length - lifted,
                        ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A single glass-walled floor with a reflective sheen and window panes.
class _GlassFloor extends StatelessWidget {
  const _GlassFloor({
    required this.color,
    required this.height,
    required this.panes,
    required this.door,
    required this.lifted,
  });

  final Color color;
  final double height;
  final int panes;
  final bool door;
  final bool lifted;

  @override
  Widget build(BuildContext context) {
    final paneW = (height * .3).clamp(7.0, 18.0);
    final radius = BorderRadius.circular(6);
    return AnimatedSlide(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      offset: lifted ? const Offset(0, -.35) : Offset.zero,
      child: Container(
        height: height - 4,
        margin: const EdgeInsets.symmetric(vertical: 2),
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(color, Colors.white, .25)!.withValues(alpha: .92),
              color.withValues(alpha: .72),
              Color.lerp(color, Colors.black, .2)!.withValues(alpha: .88),
            ],
          ),
          border: Border.all(color: Colors.white.withValues(alpha: .6), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: .35),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Stack(
            children: [
              // Diagonal glass reflection.
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      stops: const [0, .35, .7, 1],
                      colors: [
                        Colors.white.withValues(alpha: .42),
                        Colors.white.withValues(alpha: 0),
                        Colors.white.withValues(alpha: 0),
                        Colors.white.withValues(alpha: .16),
                      ],
                    ),
                  ),
                ),
              ),
              // Bright top edge.
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 1.5,
                child: ColoredBox(color: Colors.white.withValues(alpha: .55)),
              ),
              Center(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (var i = 0; i < panes; i++)
                      if (door && i == panes ~/ 2)
                        _Door(width: paneW * 1.4, height: height)
                      else
                        _Pane(width: paneW, height: height * .4),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Pane extends StatelessWidget {
  const _Pane({required this.width, required this.height});
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: Colors.white.withValues(alpha: .65), width: .8),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: .75),
            const Color(0xFF9FD8FF).withValues(alpha: .35),
          ],
        ),
      ),
    );
  }
}

class _Door extends StatelessWidget {
  const _Door({required this.width, required this.height});
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height * .62,
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
        border: Border.all(color: Colors.white.withValues(alpha: .7), width: .8),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF1C2B4A).withValues(alpha: .9),
            const Color(0xFF3E5C8A).withValues(alpha: .85),
          ],
        ),
      ),
    );
  }
}

/// The finished top of a tower. Three roof styles, picked by colour:
/// 0 = gabled roof, 1 = stepped crown, 2 = spire with antenna.
class _Roof extends StatelessWidget {
  const _Roof({required this.color, required this.height, required this.style});

  final Color color;
  final double height;
  final int style;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 800),
      curve: Curves.elasticOut,
      builder: (context, v, child) => Transform.scale(
        scale: .55 + .45 * v,
        alignment: Alignment.bottomCenter,
        child: child,
      ),
      child: Container(
        height: height - 4,
        margin: const EdgeInsets.symmetric(vertical: 2),
        width: double.infinity,
        child: CustomPaint(
          size: Size.infinite,
          painter: _RoofPainter(color, style),
        ),
      ),
    );
  }
}

class _RoofPainter extends CustomPainter {
  _RoofPainter(this.color, this.style);

  final Color color;
  final int style;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    switch (style) {
      case 0: // Gabled roof with a round attic window.
        final roof = Path()
          ..moveTo(-2, h)
          ..lineTo(w * .5, 0)
          ..lineTo(w + 2, h)
          ..close();
        _glass(canvas, roof, Rect.fromLTWH(0, 0, w, h));
        _pane(
          canvas,
          Rect.fromCenter(center: Offset(w * .5, h * .66), width: h * .32, height: h * .32),
          circle: true,
        );
      case 1: // Stepped crown: a wide block with a smaller block on top.
        final lower = RRect.fromRectAndRadius(
          Rect.fromLTWH(0, h * .45, w, h * .55),
          const Radius.circular(5),
        );
        final upper = RRect.fromRectAndRadius(
          Rect.fromLTWH(w * .2, 0, w * .6, h * .55),
          const Radius.circular(5),
        );
        _glass(canvas, Path()..addRRect(lower), Rect.fromLTWH(0, h * .45, w, h * .55));
        _glass(canvas, Path()..addRRect(upper), Rect.fromLTWH(w * .2, 0, w * .6, h * .55));
        _pane(canvas, Rect.fromLTWH(w * .3, h * .12, w * .12, h * .26));
        _pane(canvas, Rect.fromLTWH(w * .58, h * .12, w * .12, h * .26));
        _pane(canvas, Rect.fromLTWH(w * .2, h * .62, w * .14, h * .22));
        _pane(canvas, Rect.fromLTWH(w * .66, h * .62, w * .14, h * .22));
      default: // Spire with a blinking-red antenna.
        final base = Path()
          ..moveTo(0, h)
          ..lineTo(w * .18, h * .42)
          ..lineTo(w * .82, h * .42)
          ..lineTo(w, h)
          ..close();
        final spire = Path()
          ..moveTo(w * .36, h * .42)
          ..lineTo(w * .5, -h * .1)
          ..lineTo(w * .64, h * .42)
          ..close();
        _glass(canvas, base, Rect.fromLTWH(0, h * .42, w, h * .58));
        _glass(canvas, spire, Rect.fromLTWH(w * .36, -h * .1, w * .28, h * .52));
        final mast = Paint()
          ..color = Colors.white.withValues(alpha: .9)
          ..strokeWidth = 1.8;
        canvas.drawLine(Offset(w * .5, -h * .1), Offset(w * .5, -h * .62), mast);
        canvas.drawCircle(
          Offset(w * .5, -h * .62),
          7,
          Paint()..color = Colors.redAccent.withValues(alpha: .35),
        );
        canvas.drawCircle(Offset(w * .5, -h * .62), 3, Paint()..color = Colors.redAccent);
    }
  }

  void _glass(Canvas canvas, Path path, Rect bounds) {
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(color, Colors.white, .28)!.withValues(alpha: .95),
            color.withValues(alpha: .78),
            Color.lerp(color, Colors.black, .25)!.withValues(alpha: .9),
          ],
        ).createShader(bounds),
    );
    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(
      bounds.inflate(4),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0, .35, .7, 1],
          colors: [
            Colors.white.withValues(alpha: .42),
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: .16),
          ],
        ).createShader(bounds),
    );
    canvas.restore();
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: .65),
    );
  }

  void _pane(Canvas canvas, Rect r, {bool circle = false}) {
    final rr = RRect.fromRectAndRadius(r, Radius.circular(circle ? r.width : 2));
    canvas.drawRRect(
      rr,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: .8),
            const Color(0xFF9FD8FF).withValues(alpha: .4),
          ],
        ).createShader(r),
    );
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .9
        ..color = Colors.white.withValues(alpha: .7),
    );
  }

  @override
  bool shouldRepaint(covariant _RoofPainter old) =>
      old.color != color || old.style != style;
}
