import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/property.dart';

/// Canonical scene size. Everything is drawn in this space and scaled.
const double kSceneW = 400;
const double kSceneH = 500;
const double kSceneAspect = kSceneW / kSceneH;

/// Records each property's scene once and replays it for every tile.
class SceneCache {
  static final Map<int, ui.Picture> _cache = {};

  static ui.Picture of(Property p) => _cache.putIfAbsent(p.id, () {
        final rec = ui.PictureRecorder();
        final c = Canvas(rec, const Rect.fromLTWH(0, 0, kSceneW, kSceneH));
        paintScene(c, p);
        return rec.endRecording();
      });
}

/// Paints the whole property scene scaled to the widget size.
class ScenePainter extends CustomPainter {
  final Property property;
  ScenePainter(this.property);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / kSceneW, size.height / kSceneH);
    canvas.drawPicture(SceneCache.of(property));
    canvas.restore();
  }

  @override
  bool shouldRepaint(ScenePainter old) => old.property.id != property.id;
}

/// Paints one cell of the scene (a puzzle tile).
class TilePainter extends CustomPainter {
  final Property property;
  final int col, row, cols, rows;
  TilePainter(this.property, this.col, this.row, this.cols, this.rows);

  @override
  void paint(Canvas canvas, Size size) {
    final sw = kSceneW / cols, sh = kSceneH / rows;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / sw, size.height / sh);
    canvas.translate(-col * sw, -row * sh);
    canvas.drawPicture(SceneCache.of(property));
    canvas.restore();
  }

  @override
  bool shouldRepaint(TilePainter old) =>
      old.property.id != property.id ||
      old.col != col ||
      old.row != row ||
      old.cols != cols ||
      old.rows != rows;
}

// ───────────────────────────── helpers ─────────────────────────────

Paint _p(Color c) => Paint()..color = c;

void _rect(Canvas c, double x, double y, double w, double h, Color col) =>
    c.drawRect(Rect.fromLTWH(x, y, w, h), _p(col));

void _rrect(Canvas c, double x, double y, double w, double h, double r, Color col) =>
    c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
        _p(col));

void _poly(Canvas c, List<Offset> pts, Color col) =>
    c.drawPath(Path()..addPolygon(pts, true), _p(col));

void _circle(Canvas c, double x, double y, double r, Color col) =>
    c.drawCircle(Offset(x, y), r, _p(col));

void _line(Canvas c, double x1, double y1, double x2, double y2, Color col,
        double w) =>
    c.drawLine(
        Offset(x1, y1),
        Offset(x2, y2),
        Paint()
          ..color = col
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round);

Color _shade(Color c, double d) {
  final h = HSLColor.fromColor(c);
  return h.withLightness((h.lightness + d).clamp(0.0, 1.0)).toColor();
}

Color _tone(Property p, Color c) {
  switch (p.time) {
    case SceneTime.day:
      return c;
    case SceneTime.sunset:
      return Color.lerp(c, const Color(0xFFFF8A4C), 0.2)!;
    case SceneTime.night:
      return Color.lerp(c, const Color(0xFF0B1030), 0.55)!;
  }
}

void _softShadow(Canvas c, double cx, double cy, double w) {
  c.drawOval(
    Rect.fromCenter(center: Offset(cx, cy), width: w, height: 22),
    Paint()
      ..color = Colors.black.withValues(alpha: 0.28)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
  );
}

void _glass(Canvas c, Property p, Rect r, {bool lit = false}) {
  late List<Color> cols;
  switch (p.time) {
    case SceneTime.day:
      cols = const [Color(0xFFB5E2FA), Color(0xFF4F93C9)];
      break;
    case SceneTime.sunset:
      cols = const [Color(0xFFFFD9A8), Color(0xFFE0804F)];
      break;
    case SceneTime.night:
      cols = lit
          ? const [Color(0xFFFFE9A0), Color(0xFFFFB347)]
          : const [Color(0xFF2B3766), Color(0xFF151B3D)];
      break;
  }
  c.drawRect(
    r,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: cols,
      ).createShader(r),
  );
}

void _window(Canvas c, Property p, Rect r,
    {bool lit = false, bool cross = true, Color? frame}) {
  c.drawRect(r.inflate(2.5), _p(_tone(p, frame ?? Colors.white)));
  _glass(c, p, r, lit: lit);
  if (cross) {
    final f = _tone(p, frame ?? Colors.white);
    _line(c, r.center.dx, r.top, r.center.dx, r.bottom, f, 2);
    _line(c, r.left, r.center.dy, r.right, r.center.dy, f, 2);
  }
}

void _grid(Canvas c, Property p, Rect area, int cols, int rows,
    {double gap = 6, int seed = 0, Color? frame}) {
  final w = (area.width - gap * (cols + 1)) / cols;
  final h = (area.height - gap * (rows + 1)) / rows;
  for (var j = 0; j < rows; j++) {
    for (var i = 0; i < cols; i++) {
      final lit = ((i * 7 + j * 13 + seed) % 5) < 3;
      _window(
        c,
        p,
        Rect.fromLTWH(area.left + gap + i * (w + gap),
            area.top + gap + j * (h + gap), w, h),
        lit: lit,
        cross: false,
        frame: frame,
      );
    }
  }
}

void _tree(Canvas c, Property p, double x, double base, double s,
    {bool pine = false}) {
  _rect(c, x - 3 * s, base - 30 * s, 6 * s, 30 * s, _tone(p, const Color(0xFF6B4A2B)));
  if (pine) {
    for (var i = 0; i < 3; i++) {
      final y = base - 28 * s - i * 20 * s;
      _poly(
        c,
        [
          Offset(x - (30 - i * 7) * s, y + 14 * s),
          Offset(x + (30 - i * 7) * s, y + 14 * s),
          Offset(x, y - 20 * s),
        ],
        _tone(p, i.isEven ? const Color(0xFF2F7D4A) : const Color(0xFF3C9A5C)),
      );
    }
  } else {
    _circle(c, x - 14 * s, base - 42 * s, 20 * s, _tone(p, const Color(0xFF3F9E4D)));
    _circle(c, x + 14 * s, base - 42 * s, 20 * s, _tone(p, const Color(0xFF3F9E4D)));
    _circle(c, x, base - 58 * s, 24 * s, _tone(p, const Color(0xFF58B85F)));
    _circle(c, x - 6 * s, base - 62 * s, 10 * s, _tone(p, const Color(0xFF7CD07C)));
  }
}

void _bush(Canvas c, Property p, double x, double y, double s) {
  _circle(c, x - 10 * s, y, 11 * s, _tone(p, const Color(0xFF3B8F48)));
  _circle(c, x + 10 * s, y, 11 * s, _tone(p, const Color(0xFF3B8F48)));
  _circle(c, x, y - 7 * s, 13 * s, _tone(p, const Color(0xFF4FAE58)));
}

void _palm(Canvas c, Property p, double x, double base, double s) {
  final trunk = Path()
    ..moveTo(x - 4 * s, base)
    ..quadraticBezierTo(x + 10 * s, base - 60 * s, x + 4 * s, base - 110 * s)
    ..lineTo(x + 10 * s, base - 110 * s)
    ..quadraticBezierTo(x + 18 * s, base - 60 * s, x + 5 * s, base)
    ..close();
  c.drawPath(trunk, _p(_tone(p, const Color(0xFF8A5E3B))));
  final top = Offset(x + 7 * s, base - 110 * s);
  final green = _tone(p, const Color(0xFF2E9E57));
  for (var k = 0; k < 6; k++) {
    final a = -math.pi + k * math.pi / 5;
    final end = top + Offset(math.cos(a) * 52 * s, math.sin(a) * 26 * s + 18 * s);
    final path = Path()
      ..moveTo(top.dx, top.dy)
      ..quadraticBezierTo(
          top.dx + math.cos(a) * 30 * s, top.dy - 22 * s, end.dx, end.dy);
    c.drawPath(
        path,
        Paint()
          ..color = green
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9 * s
          ..strokeCap = StrokeCap.round);
  }
  _circle(c, top.dx - 3 * s, top.dy + 5 * s, 4 * s, _tone(p, const Color(0xFF5A3B22)));
  _circle(c, top.dx + 4 * s, top.dy + 6 * s, 4 * s, _tone(p, const Color(0xFF5A3B22)));
}

void _car(Canvas c, Property p, double x, double y, Color col) {
  final body = _tone(p, col);
  _rrect(c, x, y, 50, 16, 5, body);
  _rrect(c, x + 12, y - 9, 28, 12, 4, _shade(body, -0.08));
  _glass(c, p, Rect.fromLTWH(x + 15, y - 7, 10, 8));
  _glass(c, p, Rect.fromLTWH(x + 27, y - 7, 10, 8));
  _circle(c, x + 11, y + 16, 5, const Color(0xFF15151C));
  _circle(c, x + 39, y + 16, 5, const Color(0xFF15151C));
  if (p.time == SceneTime.night) _circle(c, x + 49, y + 6, 3, const Color(0xFFFFF1A8));
}

void _streetLamp(Canvas c, Property p, double x, double base) {
  _rect(c, x - 2, base - 70, 4, 70, _tone(p, const Color(0xFF3A3F4B)));
  _rrect(c, x - 9, base - 76, 18, 8, 3, _tone(p, const Color(0xFF3A3F4B)));
  if (p.time != SceneTime.day) {
    c.drawCircle(
      Offset(x, base - 66),
      26,
      Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFFFFE9A0).withValues(alpha: 0.7),
          const Color(0xFFFFE9A0).withValues(alpha: 0),
        ]).createShader(Rect.fromCircle(center: Offset(x, base - 66), radius: 26)),
    );
  }
  _rrect(c, x - 6, base - 70, 12, 4, 2, const Color(0xFFFFE9A0));
}

// ───────────────────────────── scene ─────────────────────────────

bool _isCity(Property p) =>
    p.kind == PropertyKind.apartment ||
    p.kind == PropertyKind.skyscraper ||
    p.kind == PropertyKind.townhouses ||
    p.kind == PropertyKind.office;

void paintScene(Canvas c, Property p) {
  final rng = math.Random(p.id * 97 + 13);
  _sky(c, p, rng);
  _backdrop(c, p, rng);
  _ground(c, p);
  switch (p.kind) {
    case PropertyKind.cottage:
      _cottage(c, p);
      break;
    case PropertyKind.villa:
      _villa(c, p);
      break;
    case PropertyKind.apartment:
      _apartment(c, p);
      break;
    case PropertyKind.skyscraper:
      _skyscraper(c, p);
      break;
    case PropertyKind.townhouses:
      _townhouses(c, p);
      break;
    case PropertyKind.mansion:
      _mansion(c, p);
      break;
    case PropertyKind.beachHouse:
      _beachHouse(c, p);
      break;
    case PropertyKind.office:
      _office(c, p);
      break;
  }
}

void _sky(Canvas c, Property p, math.Random r) {
  late Color top, bot, orb;
  late Offset orbPos;
  late double orbR;
  switch (p.time) {
    case SceneTime.day:
      top = const Color(0xFF4FA3E8);
      bot = const Color(0xFFCDEBFF);
      orb = const Color(0xFFFFE27A);
      orbPos = Offset(60 + r.nextDouble() * 280, 70 + r.nextDouble() * 40);
      orbR = 32;
      break;
    case SceneTime.sunset:
      top = const Color(0xFF3B4A9E);
      bot = const Color(0xFFFFA76B);
      orb = const Color(0xFFFFD28A);
      orbPos = Offset(70 + r.nextDouble() * 260, 250 + r.nextDouble() * 30);
      orbR = 42;
      break;
    case SceneTime.night:
      top = const Color(0xFF080C2A);
      bot = const Color(0xFF3A3F8C);
      orb = const Color(0xFFF4F1DE);
      orbPos = Offset(60 + r.nextDouble() * 280, 70 + r.nextDouble() * 40);
      orbR = 24;
      break;
  }
  const skyRect = Rect.fromLTWH(0, 0, kSceneW, kSceneH);
  c.drawRect(
    skyRect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [top, bot],
        stops: const [0.0, 0.8],
      ).createShader(skyRect),
  );

  if (p.time == SceneTime.night) {
    for (var i = 0; i < 60; i++) {
      _circle(c, r.nextDouble() * kSceneW, r.nextDouble() * 280,
          0.6 + r.nextDouble() * 1.4, Colors.white.withValues(alpha: 0.5 + r.nextDouble() * 0.5));
    }
  }
  // sun / moon with glow
  c.drawCircle(
    orbPos,
    orbR * 3.2,
    Paint()
      ..shader = RadialGradient(colors: [
        orb.withValues(alpha: 0.55),
        orb.withValues(alpha: 0),
      ]).createShader(Rect.fromCircle(center: orbPos, radius: orbR * 3.2)),
  );
  _circle(c, orbPos.dx, orbPos.dy, orbR, orb);

  final cloudCol = p.time == SceneTime.day
      ? Colors.white.withValues(alpha: 0.92)
      : p.time == SceneTime.sunset
          ? const Color(0xFFFFD6C2).withValues(alpha: 0.75)
          : Colors.white.withValues(alpha: 0.10);
  for (var i = 0; i < 4; i++) {
    _cloud(c, r.nextDouble() * 340, 40 + r.nextDouble() * 190,
        0.7 + r.nextDouble() * 0.7, cloudCol);
  }
}

void _cloud(Canvas c, double x, double y, double s, Color col) {
  _circle(c, x, y, 14 * s, col);
  _circle(c, x + 16 * s, y - 8 * s, 18 * s, col);
  _circle(c, x + 36 * s, y - 2 * s, 15 * s, col);
  _rrect(c, x - 14 * s, y, 66 * s, 14 * s, 7 * s, col);
}

void _backdrop(Canvas c, Property p, math.Random r) {
  if (p.kind == PropertyKind.beachHouse) {
    final sea = Rect.fromLTWH(0, 330, kSceneW, 75);
    c.drawRect(
      sea,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            _tone(p, const Color(0xFF3FB6D6)),
            _tone(p, const Color(0xFF1B8FB8)),
          ],
        ).createShader(sea),
    );
    for (var i = 0; i < 9; i++) {
      final x = r.nextDouble() * 380, y = 345 + r.nextDouble() * 50;
      _line(c, x, y, x + 22, y, Colors.white.withValues(alpha: 0.5), 2);
    }
    if (p.time == SceneTime.sunset) {
      _rect(c, 0, 330, kSceneW, 3, const Color(0xFFFFD28A).withValues(alpha: 0.8));
    }
    return;
  }
  if (_isCity(p)) {
    var x = -10.0;
    final sil = _tone(p, const Color(0xFF8499B8));
    while (x < kSceneW) {
      final w = 24 + r.nextDouble() * 24;
      final h = 70 + r.nextDouble() * 110;
      _rect(c, x, 400 - h, w, h, sil);
      if (p.time == SceneTime.night) {
        for (var k = 0; k < 6; k++) {
          if (r.nextBool()) {
            _rect(c, x + 4 + r.nextInt(3) * 8, 400 - h + 8 + k * 14, 4, 5,
                const Color(0xFFFFE08A));
          }
        }
      }
      x += w + 2;
    }
    return;
  }
  // rolling hills
  for (var layer = 0; layer < 2; layer++) {
    final path = Path()..moveTo(0, 410);
    final base = 352 + layer * 24.0;
    for (var x = 0.0; x <= kSceneW; x += 10) {
      path.lineTo(x, base + math.sin(x / 55 + layer * 2 + p.id) * 14);
    }
    path
      ..lineTo(kSceneW, 410)
      ..close();
    c.drawPath(
        path,
        _p(_tone(p, layer == 0 ? const Color(0xFF86BF86) : const Color(0xFF63A566))));
  }
}

void _ground(Canvas c, Property p) {
  if (p.kind == PropertyKind.beachHouse) {
    const r = Rect.fromLTWH(0, 398, kSceneW, 102);
    c.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            _tone(p, const Color(0xFFF6E3B0)),
            _tone(p, const Color(0xFFE3C586)),
          ],
        ).createShader(r),
    );
    _rect(c, 0, 396, kSceneW, 5, Colors.white.withValues(alpha: 0.7));
    return;
  }
  if (_isCity(p)) {
    _rect(c, 0, 400, kSceneW, 28, _tone(p, const Color(0xFFBFC3CE)));
    _rect(c, 0, 426, kSceneW, 3, _tone(p, const Color(0xFF8E93A1)));
    _rect(c, 0, 429, kSceneW, 71, _tone(p, const Color(0xFF3A3F4B)));
    for (var x = 8.0; x < kSceneW; x += 56) {
      _rect(c, x, 468, 30, 4, _tone(p, const Color(0xFFF2D675)));
    }
    return;
  }
  const r = Rect.fromLTWH(0, 398, kSceneW, 102);
  c.drawRect(
    r,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          _tone(p, const Color(0xFF6FC25B)),
          _tone(p, const Color(0xFF3E8E41)),
        ],
      ).createShader(r),
  );
}

// ───────────────────────────── buildings ─────────────────────────────

void _cottage(Canvas c, Property p) {
  final wall = _tone(p, p.wall);
  final roof = _tone(p, p.roof);
  final accent = _tone(p, p.accent);

  // path
  _poly(c, const [Offset(186, 402), Offset(214, 402), Offset(262, 500), Offset(138, 500)],
      _tone(p, const Color(0xFFD9C29A)));

  _softShadow(c, 200, 402, 250);
  _tree(c, p, 52, 410, 1.35);
  _tree(c, p, 352, 412, 1.15, pine: true);

  // body
  _rect(c, 105, 265, 190, 135, wall);
  for (var y = 279.0; y < 400; y += 14) {
    _rect(c, 105, y, 190, 1.5, Colors.black.withValues(alpha: 0.08));
  }
  _rect(c, 105, 392, 190, 8, _shade(wall, -0.12));

  // chimney
  _rect(c, 252, 195, 24, 62, _tone(p, const Color(0xFF9C4A3A)));
  _rect(c, 248, 190, 32, 8, _tone(p, const Color(0xFF7A3A2E)));
  if (p.time != SceneTime.night) {
    final smoke = Colors.white.withValues(alpha: 0.55);
    _circle(c, 266, 174, 8, smoke);
    _circle(c, 274, 156, 11, smoke.withValues(alpha: 0.4));
    _circle(c, 286, 134, 14, smoke.withValues(alpha: 0.25));
  }

  // roof
  _poly(c, const [Offset(80, 272), Offset(200, 168), Offset(320, 272)], roof);
  _poly(c, const [Offset(200, 168), Offset(320, 272), Offset(200, 272)],
      Colors.black.withValues(alpha: 0.12));
  for (var i = 1; i < 5; i++) {
    // shingle rows: horizontal chords across the gable
    final y = 272 - i * 20.0;
    final half = 120 * (y - 168) / 104;
    _line(c, 200 - half, y, 200 + half, y, Colors.black.withValues(alpha: 0.10), 2);
  }
  _rect(c, 80, 270, 240, 7, _shade(roof, -0.1));
  _window(c, p, Rect.fromCircle(center: const Offset(200, 236), radius: 12), lit: true);

  // door
  _rrect(c, 177, 325, 46, 76, 4, accent);
  _rrect(c, 184, 333, 32, 28, 3, _shade(accent, -0.08));
  _glass(c, p, const Rect.fromLTWH(188, 337, 24, 20), lit: true);
  _circle(c, 215, 366, 3, const Color(0xFFFFD166));
  _rect(c, 168, 398, 64, 7, _tone(p, const Color(0xFFB7B7BE)));

  // windows w/ shutters + flower boxes
  for (final x in [127.0, 233.0]) {
    _rect(c, x - 10, 298, 9, 44, accent);
    _rect(c, x + 42, 298, 9, 44, accent);
    _window(c, p, Rect.fromLTWH(x, 300, 40, 42), lit: true);
    _rect(c, x - 2, 343, 44, 9, _tone(p, const Color(0xFF6B4A2B)));
    for (var k = 0; k < 5; k++) {
      _circle(c, x + 4 + k * 8.5, 341, 3.5,
          _tone(p, k.isEven ? const Color(0xFFE5484D) : const Color(0xFFFFC94D)));
    }
  }

  // fence + bushes
  for (final range in [
    [6.0, 96.0],
    [304.0, 394.0],
  ]) {
    for (var x = range[0]; x < range[1]; x += 15) {
      _rrect(c, x, 404, 9, 30, 2, _tone(p, Colors.white));
    }
    _rect(c, range[0], 412, range[1] - range[0], 4, _tone(p, Colors.white));
    _rect(c, range[0], 424, range[1] - range[0], 4, _tone(p, Colors.white));
  }
  _bush(c, p, 112, 402, 1);
  _bush(c, p, 290, 402, 1);
}

void _villa(Canvas c, Property p) {
  final wall = _tone(p, p.wall);
  final dark = _tone(p, p.roof);
  final wood = _tone(p, p.accent);

  _palm(c, p, 372, 405, 0.95);
  _palm(c, p, 26, 405, 0.8);

  _softShadow(c, 200, 402, 340);
  // lower block
  _rect(c, 40, 310, 320, 90, wall);
  // upper block
  _rect(c, 150, 225, 210, 85, dark);
  _rect(c, 30, 302, 340, 10, dark);
  _rect(c, 138, 216, 234, 10, _shade(dark, 0.06));
  // wood cladding accent
  _rect(c, 40, 312, 20, 88, wood);
  for (var y = 316.0; y < 400; y += 8) {
    _rect(c, 40, y, 20, 1.5, Colors.black.withValues(alpha: 0.15));
  }
  // lower glazing
  const gl = Rect.fromLTWH(72, 326, 130, 66);
  _glass(c, p, gl, lit: true);
  for (var i = 1; i < 4; i++) {
    _rect(c, gl.left + i * gl.width / 4 - 1.5, gl.top, 3, gl.height, _tone(p, dark));
  }
  _rect(c, gl.left - 3, gl.top - 3, gl.width + 6, 3, dark);
  // garage
  _rect(c, 232, 332, 112, 68, _tone(p, const Color(0xFFD9DADF)));
  for (var y = 336.0; y < 400; y += 9) {
    _rect(c, 232, y, 112, 2, Colors.black.withValues(alpha: 0.12));
  }
  // upper ribbon window
  const up = Rect.fromLTWH(168, 242, 176, 48);
  _glass(c, p, up, lit: true);
  for (var i = 1; i < 5; i++) {
    _rect(c, up.left + i * up.width / 5 - 1.5, up.top, 3, up.height, _tone(p, wall));
  }
  // glass balcony rail
  _rect(c, 148, 304, 214, 3, Colors.white.withValues(alpha: 0.6));
  // pool deck + pool
  _rrect(c, 14, 418, 232, 76, 10, _tone(p, const Color(0xFFE9DFC9)));
  final pool = Rect.fromLTWH(30, 432, 200, 50);
  c.drawRRect(
    RRect.fromRectAndRadius(pool, const Radius.circular(14)),
    Paint()
      ..shader = LinearGradient(colors: [
        _tone(p, const Color(0xFF6FE0F5)),
        _tone(p, const Color(0xFF1E9FD1)),
      ]).createShader(pool),
  );
  for (var i = 0; i < 6; i++) {
    _line(c, 48.0 + i * 30, 445.0 + (i % 2) * 14, 66.0 + i * 30, 445.0 + (i % 2) * 14,
        Colors.white.withValues(alpha: 0.55), 2);
  }
  // loungers
  _rrect(c, 262, 440, 42, 12, 4, _tone(p, Colors.white));
  _rrect(c, 262, 462, 42, 12, 4, _tone(p, Colors.white));
  _rrect(c, 310, 440, 8, 34, 3, accentOf(p));
}

Color accentOf(Property p) => _tone(p, p.accent);

void _apartment(Canvas c, Property p) {
  final wall = _tone(p, p.wall);
  final dark = _tone(p, p.roof);
  final accent = _tone(p, p.accent);

  // neighbours
  _rect(c, 14, 238, 86, 162, _shade(wall, -0.14));
  _grid(c, p, const Rect.fromLTWH(18, 246, 78, 146), 3, 5, gap: 5, seed: 2);
  _rect(c, 304, 196, 84, 204, _shade(wall, -0.2));
  _grid(c, p, const Rect.fromLTWH(308, 204, 76, 188), 3, 6, gap: 5, seed: 4);

  // main
  _rect(c, 104, 122, 196, 278, wall);
  _rect(c, 98, 112, 208, 14, dark);
  _rect(c, 104, 126, 196, 4, Colors.black.withValues(alpha: 0.1));
  _grid(c, p, const Rect.fromLTWH(112, 138, 180, 200), 4, 6, gap: 7, seed: 1);
  for (var j = 0; j < 6; j++) {
    for (var i = 0; i < 4; i++) {
      if ((i + j) % 2 == 0) {
        final w = (180 - 7 * 5) / 4, h = (200 - 7 * 7) / 6;
        final x = 112 + 7 + i * (w + 7), y = 138 + 7 + j * (h + 7);
        _rect(c, x - 3, y + h + 1, w + 6, 4, dark);
        _rect(c, x - 3, y + h - 8, w + 6, 2, dark.withValues(alpha: 0.7));
      }
    }
  }
  // entrance
  _rect(c, 160, 346, 80, 54, _shade(wall, -0.1));
  _glass(c, p, const Rect.fromLTWH(168, 356, 64, 44), lit: true);
  _line(c, 200, 356, 200, 400, _tone(p, Colors.white), 3);
  for (var i = 0; i < 8; i++) {
    _rect(c, 152.0 + i * 12.5, 336, 12.5, 14, i.isEven ? accent : _tone(p, Colors.white));
  }
  // roof gear
  _rect(c, 232, 90, 36, 24, _tone(p, const Color(0xFF8A6A4A)));
  _rect(c, 236, 112, 4, 8, dark);
  _rect(c, 260, 112, 4, 8, dark);
  _poly(c, const [Offset(230, 90), Offset(270, 90), Offset(250, 76)], dark);
  _line(c, 130, 112, 130, 78, dark, 2);
  _circle(c, 130, 78, 3, const Color(0xFFE5484D));

  _tree(c, p, 108, 408, 0.75);
  _streetLamp(c, p, 318, 402);
  _car(c, p, 30, 440, const Color(0xFFE5484D));
  _car(c, p, 250, 482, const Color(0xFF3D7CC9));
}

void _skyscraper(Canvas c, Property p) {
  final glass = _tone(p, p.wall);
  final dark = _tone(p, p.roof);
  final accent = _tone(p, p.accent);

  // background towers
  _rect(c, 36, 210, 78, 190, _shade(glass, 0.08));
  _grid(c, p, const Rect.fromLTWH(40, 218, 70, 174), 4, 10, gap: 3, seed: 3);
  _rect(c, 290, 160, 76, 240, _shade(glass, -0.08));
  _grid(c, p, const Rect.fromLTWH(294, 168, 68, 224), 4, 12, gap: 3, seed: 5);
  _rect(c, 340, 280, 56, 120, _shade(glass, 0.14));

  // main stepped tower
  void tower(double x, double y, double w, double h, int seed) {
    final r = Rect.fromLTWH(x, y, w, h);
    c.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_shade(glass, 0.12), _shade(glass, -0.1)],
        ).createShader(r),
    );
    for (var yy = y + 8; yy < y + h - 4; yy += 12) {
      _rect(c, x, yy, w, 1.5, Colors.white.withValues(alpha: 0.18));
    }
    for (var xx = x + 12; xx < x + w; xx += 14) {
      _rect(c, xx, y, 1.5, h, Colors.white.withValues(alpha: 0.12));
    }
    if (p.time == SceneTime.night) {
      for (var yy = y + 8; yy < y + h - 12; yy += 12) {
        for (var xx = x + 12; xx < x + w - 12; xx += 14) {
          if (((xx * 3 + yy * 5 + seed).toInt()) % 7 < 3) {
            _rect(c, xx + 2, yy + 2, 9, 8, const Color(0xFFFFE08A));
          }
        }
      }
    }
  }

  tower(116, 262, 168, 138, 1);
  tower(132, 138, 136, 126, 2);
  tower(154, 58, 92, 82, 3);
  _rect(c, 116, 258, 168, 6, accent);
  _rect(c, 132, 134, 136, 5, accent);
  _rect(c, 154, 54, 92, 5, accent);
  _rect(c, 196, 8, 8, 48, dark);
  _circle(c, 200, 8, 4, const Color(0xFFFF4D4D));
  // diagonal sheen
  _poly(c, const [Offset(154, 58), Offset(190, 58), Offset(116, 400), Offset(116, 340)],
      Colors.white.withValues(alpha: 0.08));
  // lobby
  _glass(c, p, const Rect.fromLTWH(168, 360, 64, 40), lit: true);
  _rect(c, 158, 352, 84, 6, accent);
  _streetLamp(c, p, 98, 402);
  _streetLamp(c, p, 308, 402);
  _car(c, p, 140, 440, const Color(0xFFFFC94D));
  _car(c, p, 300, 482, const Color(0xFFF2F2F2));
}

void _townhouses(Canvas c, Property p) {
  final roofBase = _tone(p, p.roof);
  final accent = _tone(p, p.accent);
  const tops = [214.0, 190.0, 226.0, 204.0];
  final baseHsl = HSLColor.fromColor(p.wall);
  for (var i = 0; i < 4; i++) {
    final x = 12.0 + i * 94;
    final top = tops[i];
    final wall = _tone(p, baseHsl.withHue((baseHsl.hue + 52.0 * i) % 360).toColor());
    _rect(c, x, top, 86, 400 - top, wall);
    _rect(c, x, top, 86, 6, _shade(wall, -0.12));
    // mansard roof
    _poly(c, [Offset(x - 4, top), Offset(x + 90, top), Offset(x + 76, top - 32), Offset(x + 10, top - 32)],
        _shade(roofBase, i.isEven ? 0.0 : 0.06));
    _rect(c, x + 8, top - 34, 70, 4, _shade(roofBase, -0.08));
    // dormer
    _poly(c, [Offset(x + 30, top - 6), Offset(x + 56, top - 6), Offset(x + 43, top - 26)], _tone(p, Colors.white));
    // windows
    for (var row = 0; row < 2; row++) {
      for (var k = 0; k < 2; k++) {
        _window(
          c,
          p,
          Rect.fromLTWH(x + 14 + k * 36, top + 20 + row * 56, 22, 32),
          lit: (i + row + k) % 3 != 0,
        );
        _rect(c, x + 11 + k * 36, top + 53 + row * 56, 28, 4, _shade(wall, -0.2));
      }
    }
    // door + stoop
    _rrect(c, x + 31, 352, 24, 48, 3, accent);
    _circle(c, x + 50, 378, 2, const Color(0xFFFFD166));
    _rect(c, x + 24, 398, 38, 5, _tone(p, const Color(0xFFB7B7BE)));
    _rect(c, x + 28, 346, 30, 5, _tone(p, Colors.white));
  }
  _streetLamp(c, p, 8, 404);
  _streetLamp(c, p, 392, 404);
  _tree(c, p, 100, 408, 0.6);
  _car(c, p, 130, 440, const Color(0xFF3D7CC9));
  _car(c, p, 290, 482, const Color(0xFFE5484D));
}

void _mansion(Canvas c, Property p) {
  final wall = _tone(p, p.wall);
  final roof = _tone(p, p.roof);
  final accent = _tone(p, p.accent);
  final trim = _tone(p, Colors.white);

  // drive
  _poly(c, const [Offset(184, 402), Offset(216, 402), Offset(330, 500), Offset(70, 500)],
      _tone(p, const Color(0xFFCFC3AE)));
  _softShadow(c, 200, 402, 360);
  _tree(c, p, 18, 410, 0.8, pine: true);
  _tree(c, p, 384, 410, 0.8, pine: true);

  // wings
  for (final x in [26.0, 262.0]) {
    _rect(c, x, 270, 112, 130, wall);
    _poly(c, [Offset(x - 8, 272), Offset(x + 120, 272), Offset(x + 104, 246), Offset(x + 8, 246)], roof);
    _rect(c, x + 74, 224, 16, 28, _tone(p, const Color(0xFF9C4A3A)));
    _grid(c, p, Rect.fromLTWH(x + 6, 282, 100, 112), 2, 2, gap: 10, seed: x.toInt());
    _rect(c, x, 396, 112, 6, _shade(wall, -0.1));
  }
  // centre
  _rect(c, 134, 232, 132, 168, _shade(wall, 0.03));
  // pediment
  _poly(c, const [Offset(120, 238), Offset(200, 176), Offset(280, 238)], trim);
  _poly(c, const [Offset(134, 234), Offset(200, 186), Offset(266, 234)], roof);
  _circle(c, 200, 214, 12, trim);
  _glass(c, p, Rect.fromCircle(center: const Offset(200, 214), radius: 9), lit: true);
  _rect(c, 118, 236, 164, 8, trim);
  // columns
  for (var i = 0; i < 4; i++) {
    final x = 144.0 + i * 36;
    _rect(c, x, 246, 12, 150, trim);
    _rect(c, x - 3, 244, 18, 6, _shade(trim, -0.08));
    _rect(c, x - 3, 392, 18, 6, _shade(trim, -0.08));
    _rect(c, x + 8, 246, 4, 150, Colors.black.withValues(alpha: 0.08));
  }
  // door + windows
  _window(c, p, const Rect.fromLTWH(176, 268, 18, 34), lit: true);
  _window(c, p, const Rect.fromLTWH(206, 268, 18, 34), lit: true);
  c.drawPath(
      Path()
        ..moveTo(180, 400)
        ..lineTo(180, 340)
        ..arcToPoint(const Offset(220, 340), radius: const Radius.circular(20))
        ..lineTo(220, 400)
        ..close(),
      _p(accent));
  _glass(c, p, const Rect.fromLTWH(188, 346, 24, 30), lit: true);
  // steps
  _rect(c, 126, 398, 148, 6, trim);
  _rect(c, 116, 404, 168, 6, _shade(trim, -0.06));
  // fountain
  c.drawOval(const Rect.fromLTWH(140, 440, 120, 34), _p(_tone(p, const Color(0xFFD8D3C8))));
  c.drawOval(const Rect.fromLTWH(148, 445, 104, 24), _p(_tone(p, const Color(0xFF58BFE0))));
  _rect(c, 196, 424, 8, 34, _tone(p, const Color(0xFFD8D3C8)));
  for (var k = -1; k <= 1; k += 2) {
    final path = Path()
      ..moveTo(200, 424)
      ..quadraticBezierTo(200 + k * 24, 410, 200 + k * 30, 452);
    c.drawPath(
        path,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5);
  }
  // topiaries
  for (final x in [112.0, 288.0]) {
    _rect(c, x - 2, 408, 4, 12, _tone(p, const Color(0xFF6B4A2B)));
    _circle(c, x, 400, 12, _tone(p, const Color(0xFF2F8A4A)));
  }
}

void _beachHouse(Canvas c, Property p) {
  final wall = _tone(p, p.wall);
  final roof = _tone(p, p.roof);
  final accent = _tone(p, p.accent);
  final wood = _tone(p, const Color(0xFF9A6B43));

  _softShadow(c, 205, 436, 260);
  // stilts
  for (final x in [100.0, 150.0, 200.0, 250.0, 300.0]) {
    _rect(c, x, 360, 8, 76, wood);
  }
  // stairs
  for (var i = 0; i < 5; i++) {
    _rect(c, 56.0 + i * 8, 362.0 + i * 15, 44 - i * 8, 6, _shade(wood, 0.06));
  }
  // house body
  _rect(c, 116, 284, 176, 76, wall);
  _poly(c, const [Offset(98, 292), Offset(204, 222), Offset(310, 292)], roof);
  _poly(c, const [Offset(204, 222), Offset(310, 292), Offset(204, 292)],
      Colors.black.withValues(alpha: 0.12));
  _rect(c, 98, 290, 212, 6, _shade(roof, -0.1));
  _window(c, p, const Rect.fromLTWH(130, 306, 44, 40), lit: true, frame: accent);
  _window(c, p, const Rect.fromLTWH(236, 306, 44, 40), lit: true, frame: accent);
  _rrect(c, 188, 308, 30, 52, 3, accent);
  _glass(c, p, const Rect.fromLTWH(194, 314, 18, 20), lit: true);
  _circle(c, 204, 250, 11, _tone(p, Colors.white));
  _glass(c, p, Rect.fromCircle(center: const Offset(204, 250), radius: 8), lit: true);
  // deck
  _rect(c, 90, 358, 232, 10, wood);
  for (var x = 96.0; x < 320; x += 16) {
    _rect(c, x, 358, 1.5, 10, Colors.black.withValues(alpha: 0.2));
  }
  // railings
  for (final seg in [
    [90.0, 118.0],
    [290.0, 322.0],
  ]) {
    for (var x = seg[0]; x <= seg[1]; x += 9) {
      _rect(c, x, 336, 3, 22, _tone(p, Colors.white));
    }
    _rect(c, seg[0], 334, seg[1] - seg[0] + 3, 4, _tone(p, Colors.white));
  }
  // props
  _palm(c, p, 352, 440, 1.15);
  _palm(c, p, 28, 450, 0.8);
  // umbrella
  _line(c, 80, 470, 80, 436, _tone(p, const Color(0xFF6B4A2B)), 3);
  final umb = Path()
    ..moveTo(52, 440)
    ..quadraticBezierTo(80, 408, 108, 440)
    ..close();
  c.drawPath(umb, _p(accent));
  c.drawPath(
      Path()
        ..moveTo(66, 427)
        ..quadraticBezierTo(80, 414, 94, 427)
        ..lineTo(80, 440)
        ..close(),
      _p(_tone(p, Colors.white)));
  // towel + board
  _rrect(c, 120, 462, 52, 18, 3, _tone(p, p.accent));
  _rrect(c, 126, 466, 40, 3, 1, Colors.white.withValues(alpha: 0.6));
  c.drawOval(const Rect.fromLTWH(280, 438, 22, 56), _p(_tone(p, const Color(0xFFFFF3C4))));
  _line(c, 291, 442, 291, 490, accent, 2.5);
}

void _office(Canvas c, Property p) {
  final glass = _tone(p, p.wall);
  final dark = _tone(p, p.roof);
  final accent = _tone(p, p.accent);

  // side wings
  _rect(c, 12, 262, 64, 138, _shade(glass, 0.1));
  _grid(c, p, const Rect.fromLTWH(14, 268, 60, 126), 3, 6, gap: 4, seed: 6);
  _rect(c, 328, 238, 62, 162, _shade(glass, -0.06));
  _grid(c, p, const Rect.fromLTWH(330, 244, 58, 150), 3, 7, gap: 4, seed: 8);

  // main block
  const main = Rect.fromLTWH(64, 190, 272, 210);
  c.drawRect(
    main,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [_shade(glass, 0.14), _shade(glass, -0.08)],
      ).createShader(main),
  );
  for (var y = 190.0 + 28; y < 400; y += 28) {
    _rect(c, 64, y, 272, 5, dark);
  }
  for (var x = 64.0 + 34; x < 336; x += 34) {
    _rect(c, x, 190, 2.5, 210, dark.withValues(alpha: 0.55));
  }
  if (p.time == SceneTime.night) {
    for (var j = 0; j < 6; j++) {
      for (var i = 0; i < 8; i++) {
        if ((i * 5 + j * 3) % 4 < 2) {
          _rect(c, 68.0 + i * 34, 194.0 + j * 28, 30, 22, const Color(0xFFFFE08A));
        }
      }
    }
  }
  _rect(c, 64, 184, 272, 8, dark);
  _rect(c, 150, 166, 100, 20, dark);
  // sign
  _rrect(c, 158, 198, 84, 20, 5, accent);
  _rrect(c, 166, 205, 36, 6, 3, Colors.white.withValues(alpha: 0.9));
  _circle(c, 222, 208, 5, Colors.white.withValues(alpha: 0.9));
  // entrance
  _rect(c, 168, 344, 64, 8, accent);
  _glass(c, p, const Rect.fromLTWH(172, 352, 56, 48), lit: true);
  _circle(c, 200, 376, 14, Colors.white.withValues(alpha: 0.5));
  _line(c, 186, 376, 214, 376, _tone(p, Colors.white), 2.5);
  _line(c, 200, 362, 200, 390, _tone(p, Colors.white), 2.5);
  // sheen
  _poly(c, const [Offset(120, 190), Offset(170, 190), Offset(100, 400), Offset(64, 400)],
      Colors.white.withValues(alpha: 0.07));

  _tree(c, p, 96, 410, 0.55);
  _tree(c, p, 306, 410, 0.55);
  _streetLamp(c, p, 392, 404);
  // parking
  _car(c, p, 30, 440, const Color(0xFFF2F2F2));
  _car(c, p, 160, 440, const Color(0xFF3D7CC9));
  _car(c, p, 290, 440, const Color(0xFFE5484D));
  for (var x = 18.0; x < kSceneW; x += 130) {
    _rect(c, x, 436, 2.5, 40, Colors.white.withValues(alpha: 0.7));
  }
}
