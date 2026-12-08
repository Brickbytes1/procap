import 'dart:math' as math;

import 'package:flutter/material.dart';

enum ParticleKind { chunk, shard, dust, spark, confetti }

class Particle {
  double x, y, vx, vy, rot, vr, size, life, t = 0;
  double gravity;
  Color color;
  ParticleKind kind;
  Particle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.rot,
    required this.vr,
    required this.size,
    required this.life,
    required this.color,
    required this.kind,
    this.gravity = 1400,
  });
}

class Ring {
  double x, y, maxR, width, life, t = 0;
  Color color;
  Ring(this.x, this.y, this.maxR, this.width, this.life, this.color);
}

class FloatText {
  double x, y, size, life, rise, angle, t = 0;
  String text;
  Color color;
  Color shadow;
  FloatText(this.x, this.y, this.text, this.size, this.life, this.rise, this.angle, this.color, this.shadow);
}

/// Particles, shockwaves, floating text, screen shake and the hammer.
class Effects extends ChangeNotifier {
  final _rnd = math.Random();

  final particles = <Particle>[];
  final rings = <Ring>[];
  final texts = <FloatText>[];

  double shake = 0;
  double flash = 0;
  Color flashColor = Colors.white;

  // ---- Hammer ---------------------------------------------------------------
  // The hammer head always sits exactly on the pointer. It hovers a little above
  // the target and slams straight down on a tap. No travel direction.
  Offset? hammerPos; // smoothed pointer position
  Offset? hammerTarget;
  double hammerScale = 60;
  double swingT = -1; // <0 = idle
  bool mouseHover = false;

  /// 1 = raised, 0 = head on the target.
  double hammerLift = 1;
  double hammerAlpha = 1;
  double impactPulse = 0;
  double _time = 0;

  static const slamDur = 0.07;
  static const holdDur = 0.05;
  static const recoverDur = 0.2;
  static const swingTotal = slamDur + holdDur + recoverDur;

  static const _words = ['SMASH!', 'BOOM!', 'CRASH!', 'BAM!', 'WHAM!', 'POW!'];

  void clear() {
    particles.clear();
    rings.clear();
    texts.clear();
    shake = 0;
    flash = 0;
    swingT = -1;
    hammerPos = null;
    hammerTarget = null;
    impactPulse = 0;
  }

  void swing(Offset pos, double scale) {
    hammerTarget = pos;
    hammerScale = scale;
    if (!mouseHover || hammerPos == null) hammerPos = pos;
    swingT = 0;
  }

  void hover(Offset? pos, double scale) {
    mouseHover = pos != null;
    hammerScale = scale;
    hammerTarget = pos;
    if (pos != null) {
      hammerPos ??= pos;
    } else if (swingT < 0) {
      hammerPos = null;
    }
  }

  void _dust(Offset c, double unit, int n, {Color color = const Color(0xFFFFF3E4), double speed = 1.6}) {
    for (var i = 0; i < n; i++) {
      final a = _rnd.nextDouble() * math.pi * 2;
      final sp = unit * (0.5 + _rnd.nextDouble() * speed);
      particles.add(Particle(
        x: c.dx,
        y: c.dy + unit * 0.2,
        vx: math.cos(a) * sp,
        vy: math.sin(a) * sp * 0.6 - unit * 0.3,
        rot: 0,
        vr: 0,
        size: unit * (0.12 + _rnd.nextDouble() * 0.12),
        life: 0.6 + _rnd.nextDouble() * 0.4,
        color: color,
        kind: ParticleKind.dust,
        gravity: -unit * 0.4,
      ));
    }
  }

  void smash(Offset c, double unit, List<Color> palette, int streak, int points) {
    for (var i = 0; i < 16; i++) {
      final a = -math.pi / 2 + (_rnd.nextDouble() - 0.5) * math.pi * 1.5;
      final sp = unit * (4 + _rnd.nextDouble() * 5.5);
      particles.add(Particle(
        x: c.dx + (_rnd.nextDouble() - 0.5) * unit * 0.6,
        y: c.dy + (_rnd.nextDouble() - 0.5) * unit * 0.6,
        vx: math.cos(a) * sp,
        vy: math.sin(a) * sp,
        rot: _rnd.nextDouble() * 6,
        vr: (_rnd.nextDouble() - 0.5) * 14,
        size: unit * (0.1 + _rnd.nextDouble() * 0.15),
        life: 0.7 + _rnd.nextDouble() * 0.5,
        color: palette[_rnd.nextInt(palette.length)],
        kind: i % 3 == 0 ? ParticleKind.shard : ParticleKind.chunk,
        gravity: unit * 14,
      ));
    }
    _dust(c, unit, 8);
    for (var i = 0; i < 8; i++) {
      final a = _rnd.nextDouble() * math.pi * 2;
      final sp = unit * (3 + _rnd.nextDouble() * 4);
      particles.add(Particle(
        x: c.dx,
        y: c.dy,
        vx: math.cos(a) * sp,
        vy: math.sin(a) * sp,
        rot: 0,
        vr: 0,
        size: unit * (0.1 + _rnd.nextDouble() * 0.1),
        life: 0.35 + _rnd.nextDouble() * 0.25,
        color: i.isEven ? const Color(0xFFFFE066) : const Color(0xFFFFFFFF),
        kind: ParticleKind.spark,
        gravity: unit * 4,
      ));
    }
    rings.add(Ring(c.dx, c.dy, unit * 1.4, unit * 0.2, 0.4, Colors.white));
    rings.add(Ring(c.dx, c.dy + unit * 0.3, unit * 2.0, unit * 0.08, 0.55, const Color(0xFFFFE3A8)));

    final word = _words[_rnd.nextInt(_words.length)];
    texts.add(FloatText(c.dx, c.dy - unit * 0.7, word, unit * 0.44, 0.8, unit * 0.9, (_rnd.nextDouble() - 0.5) * 0.3, Colors.white, const Color(0xFFFF8C84)));
    texts.add(FloatText(c.dx + unit * 0.5, c.dy + unit * 0.1, '+$points', unit * (points > 1 ? 0.5 : 0.36), 0.75, unit * 0.7, 0,
        points > 1 ? const Color(0xFFFFD670) : Colors.white, const Color(0xFF59B88B)));
    if (points > 1) {
      for (var i = 0; i < 14; i++) {
        final a = _rnd.nextDouble() * math.pi * 2;
        final sp = unit * (2 + _rnd.nextDouble() * 4);
        particles.add(Particle(
          x: c.dx,
          y: c.dy,
          vx: math.cos(a) * sp,
          vy: math.sin(a) * sp - unit * 2,
          rot: _rnd.nextDouble() * 6,
          vr: (_rnd.nextDouble() - 0.5) * 12,
          size: unit * 0.12,
          life: 0.9,
          color: [const Color(0xFFFFD670), const Color(0xFFFFFFFF), const Color(0xFFFFB86B)][i % 3],
          kind: ParticleKind.confetti,
          gravity: unit * 6,
        ));
      }
    }
    if (streak >= 3 && streak % 3 == 0) {
      texts.add(FloatText(c.dx, c.dy - unit * 1.35, '${streak}x COMBO!', unit * 0.34, 0.95, unit * 0.6, -0.08, Colors.white, const Color(0xFFB98BD9)));
    }
    shake = math.min(0.9, 0.5 + streak * 0.02);
    flash = 0.12;
    flashColor = Colors.white;
  }

  void armorHit(Offset c, double unit) {
    for (var i = 0; i < 8; i++) {
      final a = -math.pi / 2 + (_rnd.nextDouble() - 0.5) * math.pi * 1.4;
      final sp = unit * (2 + _rnd.nextDouble() * 4);
      particles.add(Particle(
        x: c.dx,
        y: c.dy,
        vx: math.cos(a) * sp,
        vy: math.sin(a) * sp,
        rot: 0,
        vr: 0,
        size: unit * (0.1 + _rnd.nextDouble() * 0.1),
        life: 0.4,
        color: i.isEven ? Colors.white : const Color(0xFFD5DEF0),
        kind: ParticleKind.spark,
        gravity: unit * 5,
      ));
    }
    rings.add(Ring(c.dx, c.dy, unit * 1.0, unit * 0.12, 0.3, const Color(0xFFD5DEF0)));
    texts.add(FloatText(c.dx, c.dy - unit * 0.6, 'CLANG!', unit * 0.34, 0.7, unit * 0.6, 0.06, Colors.white, const Color(0xFF8E9DC4)));
    shake = math.max(shake, 0.35);
  }

  void reveal(Offset c, double unit) {
    rings.add(Ring(c.dx, c.dy, unit * 1.3, unit * 0.14, 0.35, const Color(0xFFFF8C84)));
    texts.add(FloatText(c.dx, c.dy - unit * 0.9, '!', unit * 0.6, 0.6, unit * 0.4, 0, Colors.white, const Color(0xFFE5526A)));
  }

  void clockPop(Offset c, double unit, [double added = 4]) {
    for (var i = 0; i < 14; i++) {
      final a = _rnd.nextDouble() * math.pi * 2;
      final sp = unit * (2 + _rnd.nextDouble() * 3);
      particles.add(Particle(
        x: c.dx,
        y: c.dy,
        vx: math.cos(a) * sp,
        vy: math.sin(a) * sp - unit,
        rot: _rnd.nextDouble() * 6,
        vr: (_rnd.nextDouble() - 0.5) * 10,
        size: unit * 0.12,
        life: 0.9,
        color: [const Color(0xFF8EDDB3), const Color(0xFF90CDF4), Colors.white][i % 3],
        kind: ParticleKind.confetti,
        gravity: unit * 5,
      ));
    }
    rings.add(Ring(c.dx, c.dy, unit * 1.6, unit * 0.14, 0.5, const Color(0xFF8EDDB3)));
    texts.add(FloatText(c.dx, c.dy - unit * 0.6, added > 0 ? '+${added.round()}s' : 'MAX', unit * 0.5, 0.95, unit * 0.9, 0, Colors.white, const Color(0xFF59B88B)));
    flash = 0.08;
    flashColor = const Color(0xFFBFF3D8);
  }

  void bomb(Offset c, double unit) {
    for (var i = 0; i < 30; i++) {
      final a = _rnd.nextDouble() * math.pi * 2;
      final sp = unit * (3 + _rnd.nextDouble() * 7);
      particles.add(Particle(
        x: c.dx,
        y: c.dy,
        vx: math.cos(a) * sp,
        vy: math.sin(a) * sp - unit,
        rot: _rnd.nextDouble() * 6,
        vr: (_rnd.nextDouble() - 0.5) * 16,
        size: unit * (0.12 + _rnd.nextDouble() * 0.2),
        life: 0.8 + _rnd.nextDouble() * 0.6,
        color: [const Color(0xFFFFB347), const Color(0xFFFF8C84), const Color(0xFFFFE066), const Color(0xFF4B3A52)][i % 4],
        kind: i % 2 == 0 ? ParticleKind.shard : ParticleKind.chunk,
        gravity: unit * 10,
      ));
    }
    for (var i = 0; i < 16; i++) {
      final a = _rnd.nextDouble() * math.pi * 2;
      final sp = unit * (1 + _rnd.nextDouble() * 2.5);
      particles.add(Particle(
        x: c.dx,
        y: c.dy,
        vx: math.cos(a) * sp,
        vy: math.sin(a) * sp * 0.7,
        rot: 0,
        vr: 0,
        size: unit * (0.25 + _rnd.nextDouble() * 0.25),
        life: 0.9 + _rnd.nextDouble() * 0.5,
        color: const Color(0xFF6B5E75),
        kind: ParticleKind.dust,
        gravity: -unit * 0.8,
      ));
    }
    rings.add(Ring(c.dx, c.dy, unit * 3.2, unit * 0.4, 0.55, const Color(0xFFFFE066)));
    rings.add(Ring(c.dx, c.dy, unit * 4.4, unit * 0.2, 0.8, const Color(0xFFFF8C84)));
    texts.add(FloatText(c.dx, c.dy - unit * 0.9, 'BOOM!', unit * 0.7, 1.3, unit * 0.8, -0.08, Colors.white, const Color(0xFFE5526A)));
    shake = 1.6;
    flash = 0.7;
    flashColor = const Color(0xFFFFE8B0);
  }

  void missPuff(Offset c, double unit) {
    _dust(c, unit * 0.6, 4, color: const Color(0xFFFFF3E4), speed: 1.0);
    rings.add(Ring(c.dx, c.dy, unit * 0.5, unit * 0.06, 0.25, const Color(0xCCFFFFFF)));
  }

  void banner(Offset c, String text, double size, Color color, Color shadow) {
    texts.add(FloatText(c.dx, c.dy, text, size, 1.3, size * 0.5, 0, color, shadow));
  }

  void update(double dt) {
    for (final p in particles) {
      p.t += dt;
      p.vy += p.gravity * dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.rot += p.vr * dt;
      if (p.kind == ParticleKind.dust) p.vx *= 0.96;
    }
    particles.removeWhere((p) => p.t >= p.life);
    for (final r in rings) {
      r.t += dt;
    }
    rings.removeWhere((r) => r.t >= r.life);
    for (final f in texts) {
      f.t += dt;
    }
    texts.removeWhere((f) => f.t >= f.life);
    shake = math.max(0, shake - dt * 3.2);
    flash = math.max(0, flash - dt * 1.4);

    _time += dt;
    // Smooth follow (frame-rate independent).
    if (hammerPos != null && hammerTarget != null) {
      hammerPos = Offset.lerp(hammerPos, hammerTarget, 1 - math.exp(-dt * 26));
    }
    impactPulse = 0;
    hammerAlpha = 1;
    if (swingT >= 0) {
      swingT += dt;
      final t = swingT;
      if (t < slamDur) {
        hammerLift = 1 - Curves.easeInCubic.transform(t / slamDur);
      } else if (t < slamDur + holdDur) {
        hammerLift = 0;
        impactPulse = 1 - (t - slamDur) / holdDur;
      } else {
        hammerLift = Curves.easeOutCubic.transform(((t - slamDur - holdDur) / recoverDur).clamp(0.0, 1.0));
      }
      if (!mouseHover && t > swingTotal - 0.1) {
        hammerAlpha = ((swingTotal - t) / 0.1).clamp(0.0, 1.0);
      }
      if (t >= swingTotal) {
        swingT = -1;
        hammerLift = 1;
        if (!mouseHover) hammerPos = null;
      }
    } else {
      hammerLift = 1 + math.sin(_time * 3.2) * 0.04;
    }
    notifyListeners();
  }
}
