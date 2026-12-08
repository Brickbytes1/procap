import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/material.dart';

import '../audio.dart';
import '../game/effects.dart';
import '../game/game_controller.dart';
import '../game/models.dart';
import '../game/painters.dart';
import '../../daily_progress.dart';
import '../theme.dart';
import '../widgets/ui.dart';

/// Today's level. A round with at least one star counts and locks the game until tomorrow; with no stars the
/// player tries again.
class GameScreen extends StatefulWidget {
  final DailyProgress progress;
  const GameScreen({super.key, required this.progress});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final LevelDef level = levelForDay(widget.progress.level, DateTime.now());
  late GameController game;
  final fx = Effects();
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  // Board layout (updated each build).
  int _cols = 3;
  double _cellW = 100, _cellH = 110;
  Offset _lastTap = Offset.zero;

  bool _showResults = false;
  int _stars = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker(_onTick)..start();
    _newGame();
  }

  void _newGame() {
    fx.clear();
    final g = GameController(level);
    g.onSmash = _onSmash;
    g.onArmorHit = (i) {
      fx.armorHit(_itemCenter(i), CellGeom(_cellW, _cellH).bw);
      Sfx.instance.play('clang');
    };
    g.onBomb = (i) {
      fx.bomb(_itemCenter(i), CellGeom(_cellW, _cellH).bw);
      Sfx.instance.play('bomb');
    };
    g.onClock = (i, added) {
      fx.clockPop(_itemCenter(i), CellGeom(_cellW, _cellH).bw, added);
      Sfx.instance.play('clock');
    };
    g.onReveal = (i) {
      fx.reveal(_itemCenter(i), CellGeom(_cellW, _cellH).bw);
      Sfx.instance.play('tick', volume: 0.9);
    };
    g.onPop = (_) {
      Sfx.instance.play('pop', volume: 0.3);
    };
    g.onMiss = () {
      Sfx.instance.play('miss', volume: 0.6);
      fx.missPuff(_lastTap, _cellW * 0.4);
    };
    g.onTick = () {
      Sfx.instance.play('tick', volume: 0.7);
    };
    g.onCountdownBeat = () {
      Sfx.instance.play('tick', volume: 0.8);
    };
    g.onGo = _onGo;
    g.onSpeedUp = _onSpeedUp;
    g.onGameOver = _onGameOver;
    game = g;
    _showResults = false;
    _stars = 0;
    Sfx.instance.play('tick', volume: 0.8);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    fx.dispose();
    game.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) game.pause();
  }

  void _onTick(Duration now) {
    final dt = math.min(0.05, (now - _last).inMicroseconds / 1e6);
    _last = now;
    game.update(dt);
    fx.update(dt);
  }

  // ---- Events ---------------------------------------------------------------

  Offset _cellOrigin(int index) => Offset((index % _cols) * _cellW, (index ~/ _cols) * _cellH);

  Offset _itemCenter(int index) => _cellOrigin(index) + CellGeom(_cellW, _cellH).buildingCenter;

  void _onSmash(SmashEvent e) {
    final g = CellGeom(_cellW, _cellH);
    final st = e.kind == ItemKind.golden ? goldenStyle : buildingStyles[e.type]!;
    fx.smash(_itemCenter(e.index), g.bw, [st.body, st.accent, st.roof, const Color(0xFFFFF3E4), const Color(0xFFE9D3C4)], e.streak, e.points);
    Sfx.instance.play(e.kind == ItemKind.golden ? 'golden' : 'smash');
    if (e.streak >= 3 && e.streak % 3 == 0) Sfx.instance.play('combo');
  }

  void _onGo() {
    Sfx.instance.play('start');
    fx.banner(_boardCenter(), 'SMASH!', _cellW * 0.7, Colors.white, AppColors.coral);
  }

  void _onSpeedUp(int lv) {
    Sfx.instance.play('speedup');
    fx.banner(_boardCenter(), 'FASTER!', _cellW * 0.5, Colors.white, AppColors.iceDeep);
  }

  Offset _boardCenter() => Offset(_cols * _cellW / 2, (GameController.holeCount ~/ _cols) * _cellH / 2);

  Future<void> _onGameOver(EndReason reason) async {
    final bomb = reason == EndReason.bomb;
    if (!bomb) {
      Sfx.instance.play('gameover');
      fx.banner(_boardCenter(), "TIME'S UP!", _cellW * 0.55, Colors.white, AppColors.coral);
    }
    final score = game.score;
    final stars = level.starsFor(score);
    if (stars >= 1) widget.progress.completeLevel(stars);
    await Future<void>.delayed(Duration(milliseconds: bomb ? 1700 : 1300));
    if (!mounted) return;
    setState(() {
      _stars = stars;
      _showResults = true;
    });
  }

  void _onPointerDown(PointerDownEvent e) {
    final pos = e.localPosition;
    if (game.phase != Phase.playing) return;
    final col = (pos.dx / _cellW).floor();
    final row = (pos.dy / _cellH).floor();
    final rows = GameController.holeCount ~/ _cols;
    if (col < 0 || col >= _cols || row < 0 || row >= rows) return;
    final idx = row * _cols + col;
    final local = pos - _cellOrigin(idx);
    final g = CellGeom(_cellW, _cellH);
    final hole = game.holes[idx];
    final inside = hole.active && g.hitRect(hole).inflate(_cellW * 0.04).contains(local);
    _lastTap = pos;
    fx.swing(pos, _cellW * 0.4);
    game.tap(idx, inside: inside);
  }

  void _restart() => setState(_newGame);

  // ---- UI -------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navy,
      body: SoftBackground(
        child: SafeArea(
          child: LayoutBuilder(builder: (context, c) {
            final hudScale = (math.min(c.maxWidth, 900) / 430).clamp(0.78, 1.5);
            return Stack(
              children: [
                Column(
                  children: [
                    Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: 560 * hudScale), child: _hud(hudScale))),
                    Expanded(child: _boardArea()),
                  ],
                ),
                _overlays(hudScale),
              ],
            );
          }),
        ),
      ),
    );
  }

  Widget _hud(double s) {
    return ListenableBuilder(
      listenable: game,
      builder: (context, _) {
        final left = game.timeLeft;
        final frac = (left / game.totalSeconds).clamp(0.0, 1.0);
        final urgent = left <= 10 && game.phase == Phase.playing;
        final ringColor = Color.lerp(AppColors.coral, AppColors.ice, frac)!;
        final pulse = urgent ? 1 + 0.07 * math.sin(left * math.pi * 2) : 1.0;
        final minutes = left.ceil() ~/ 60;
        final secs = left.ceil() % 60;
        final timeStr = minutes > 0 ? '$minutes:${secs.toString().padLeft(2, '0')}' : '${left.ceil()}';
        final ring = 74 * s;
        return Padding(
          padding: EdgeInsets.fromLTRB(12 * s, 8 * s, 12 * s, 2 * s),
          child: Row(
            children: [
              RoundIconButton(
                icon: game.phase == Phase.paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                size: 42 * s,
                onTap: () {
                  Sfx.instance.play('click');
                  game.phase == Phase.paused ? game.resume() : game.pause();
                },
              ),
              SizedBox(width: 10 * s),
              Expanded(child: _statCard('SMASHED', '${game.score}', AppColors.ice, s)),
              SizedBox(width: 10 * s),
              Transform.scale(
                scale: pulse,
                child: SizedBox(
                  width: ring,
                  height: ring,
                  child: CustomPaint(
                    painter: _RingPainter(frac, ringColor),
                    child: Center(child: SoftText(timeStr, size: (minutes > 0 ? 22 : 30) * s, color: urgent ? AppColors.coral : AppColors.ink)),
                  ),
                ),
              ),
              SizedBox(width: 10 * s),
              Expanded(child: _levelCard(s)),
              SizedBox(width: 10 * s),
              RoundIconButton(
                icon: Sfx.instance.muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                size: 42 * s,
                onTap: () async {
                  await Sfx.instance.setMuted(!Sfx.instance.muted);
                  Sfx.instance.play('click');
                  setState(() {});
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _label(String t, double s) => Text(t, style: AppText.caption(10.5 * s));

  Widget _statCard(String label, String value, Color valueColor, double s) {
    return SoftPanel(
      radius: 18 * s,
      padding: EdgeInsets.symmetric(horizontal: 8 * s, vertical: 6 * s),
      child: SizedBox(
        height: 46 * s,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _label(label, s),
            Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: SoftText(value, size: 30 * s, color: valueColor))),
          ],
        ),
      ),
    );
  }

  Widget _levelCard(double s) {
    final pips = <Widget>[
      for (var i = 1; i <= GameController.speedSteps; i++)
        Container(
          width: 8 * s,
          height: (9 + i * 3.0) * s,
          margin: EdgeInsets.symmetric(horizontal: 1.6 * s),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            color: i <= game.speedLevel ? Color.lerp(AppColors.ice, AppColors.gold, (i - 1) / 4) : AppColors.glassBorder,
          ),
        ),
    ];
    return SoftPanel(
      radius: 18 * s,
      padding: EdgeInsets.symmetric(horizontal: 8 * s, vertical: 6 * s),
      child: SizedBox(
        height: 46 * s,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _label('LEVEL ${level.id}', s),
            SizedBox(height: 2 * s),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: pips),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _boardArea() {
    return LayoutBuilder(builder: (context, c) {
      final landscape = c.maxWidth >= c.maxHeight * 1.15;
      final cols = landscape ? 4 : 3;
      final rows = GameController.holeCount ~/ cols;
      const aspect = 1.12;
      const pad = 12.0;
      final cw = math.min((c.maxWidth - pad * 2) / cols, (c.maxHeight - pad * 2 - 14) / (rows * aspect));
      final cellW = math.max(40.0, cw);
      final cellH = cellW * aspect;
      _cols = cols;
      _cellW = cellW;
      _cellH = cellH;
      final bw = cellW * cols;
      final bh = cellH * rows;
      final radius = cellW * 0.3;

      return Center(
        child: AnimatedBuilder(
          animation: fx,
          builder: (context, child) {
            final t = DateTime.now().microsecondsSinceEpoch / 1e6;
            final amp = fx.shake * fx.shake * cellW * 0.1;
            return Transform.translate(offset: Offset(math.sin(t * 90) * amp, math.cos(t * 77) * amp), child: child);
          },
          child: SizedBox(
            width: bw + pad * 2,
            height: bh + pad * 2,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(radius),
                      gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF223F8C), Color(0xFF16306E)]),
                      border: Border.all(color: AppColors.ice.withValues(alpha: 0.3), width: 2),
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 34, offset: const Offset(0, 16))],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(radius - 4),
                      child: CustomPaint(painter: _FloorPainter(cellW, cellH, cols)),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(pad),
                  child: MouseRegion(
                    cursor: SystemMouseCursors.none,
                    onHover: (e) => fx.hover(e.localPosition, cellW * 0.4),
                    onExit: (_) => fx.hover(null, cellW * 0.4),
                    child: Listener(
                      onPointerDown: _onPointerDown,
                      behavior: HitTestBehavior.opaque,
                      child: SizedBox(
                        width: bw,
                        height: bh,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            for (var i = 0; i < GameController.holeCount; i++)
                              Positioned(
                                left: (i % cols) * cellW,
                                top: (i ~/ cols) * cellH,
                                width: cellW,
                                height: cellH,
                                child: RepaintBoundary(child: CustomPaint(painter: HoleCellPainter(game.holes[i], game))),
                              ),
                            Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: EffectsPainter(fx)))),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: fx,
                      builder: (_, _) => DecoratedBox(
                        decoration: BoxDecoration(
                          color: fx.flashColor.withValues(alpha: (fx.flash * 0.6).clamp(0.0, 1.0)),
                          borderRadius: BorderRadius.circular(radius),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _overlays(double s) {
    return ListenableBuilder(
      listenable: game,
      builder: (context, _) {
        switch (game.phase) {
          case Phase.countdown:
            final n = game.countdown.ceil().clamp(1, 3);
            final frac = game.countdown - (n - 1);
            return IgnorePointer(
              child: Stack(
                children: [
                  Align(
                    alignment: const Alignment(0, -0.62),
                    child: SoftPanel(
                      radius: 22 * s,
                      padding: EdgeInsets.symmetric(horizontal: 18 * s, vertical: 12 * s),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: 330 * s),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _label('LEVEL ${level.id}', s),
                            SoftText(level.name, size: 28 * s, color: AppColors.ink),
                            SizedBox(height: 4 * s),
                            Text(level.twist, textAlign: TextAlign.center, style: AppText.style(14 * s, color: AppColors.inkSoft, weight: 500, height: 1.25)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: Transform.scale(
                      scale: 0.6 + 0.9 * Curves.easeOutBack.transform((1 - frac).clamp(0.0, 1.0)),
                      child: Opacity(
                        opacity: frac.clamp(0.0, 1.0) > 0.12 ? 1 : frac / 0.12,
                        child: SoftText('$n', size: 140 * s, color: AppColors.ink, depth: AppColors.navy),
                      ),
                    ),
                  ),
                ],
              ),
            );
          case Phase.paused:
            return _dim(
              child: _panel(s, children: [
                SoftText('Paused', size: 44 * s, color: AppColors.ink),
                SizedBox(height: 18 * s),
                ClayButton(label: 'RESUME', icon: Icons.play_arrow_rounded, onTap: game.resume),
                SizedBox(height: 12 * s),
                ClayButton(label: 'RESTART', icon: Icons.refresh_rounded, secondary: true, height: 50, fontSize: 17, onTap: _restart),
                SizedBox(height: 12 * s),
                ClayButton(label: 'QUIT', icon: Icons.home_rounded, secondary: true, height: 50, fontSize: 17, onTap: () => Navigator.of(context).pop()),
              ]),
            );
          case Phase.over:
            if (!_showResults) return const SizedBox.shrink();
            return _results(s);
          case Phase.playing:
            return const SizedBox.shrink();
        }
      },
    );
  }

  Widget _dim({required Widget child}) => Positioned.fill(
        child: Container(color: const Color(0xFF040C24).withValues(alpha: 0.6), child: Center(child: child)),
      );

  Widget _panel(double s, {required List<Widget> children}) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 400 * math.min(s, 1.3)),
        child: Container(
          padding: EdgeInsets.all(22 * s),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(34),
            color: AppColors.card,
            border: Border.all(color: AppColors.glassBorder),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 40, offset: const Offset(0, 18))],
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: children),
        ),
      ),
    );
  }

  Widget _results(double s) {
    final bomb = game.endReason == EndReason.bomb;
    final stars = _stars;
    return _dim(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeOutBack,
        builder: (context, k, child) => Transform.scale(scale: 0.75 + 0.25 * k, child: Opacity(opacity: k.clamp(0.0, 1.0), child: child)),
        child: _panel(
          s,
          children: [
            SoftText(bomb ? 'Boom! Bomb!' : "Time's up!", size: 36 * s, color: bomb ? AppColors.coral : AppColors.ink),
            if (bomb)
              Padding(
                padding: EdgeInsets.only(top: 2 * s),
                child: Text('You smashed a bomb. Watch out next time!', textAlign: TextAlign.center, style: AppText.style(13.5 * s, color: AppColors.inkSoft, weight: 500)),
              ),
            SizedBox(height: 8 * s),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < 3; i++)
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: i < stars ? 1 : 0.0),
                    duration: Duration(milliseconds: 400 + i * 250),
                    curve: Curves.elasticOut,
                    builder: (_, v, _) => Transform.rotate(
                      angle: (i - 1) * 0.2,
                      child: Icon(
                        Icons.star_rounded,
                        size: (i == 1 ? 64 : 50) * s * (0.6 + 0.4 * v),
                        color: i < stars ? Color.lerp(AppColors.glassBorder, AppColors.gold, v.clamp(0.0, 1.0)) : AppColors.glassBorder,
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(height: 2 * s),
            _label('BUILDINGS SMASHED', s),
            TweenAnimationBuilder<int>(
              tween: IntTween(begin: 0, end: game.score),
              duration: Duration(milliseconds: 600 + math.min(game.score, 60) * 20),
              curve: Curves.easeOut,
              builder: (_, v, _) => SoftText('$v', size: 80 * s, color: AppColors.ink),
            ),
            Row(
              children: [
                Expanded(child: _miniStat('COMBO', '${game.bestStreak}', s)),
                SizedBox(width: 8 * s),
                Expanded(child: _miniStat('ACCURACY', '${(game.accuracy * 100).round()}%', s)),
              ],
            ),
            SizedBox(height: 16 * s),
            if (stars >= 1) ...[
              Container(
                padding: EdgeInsets.symmetric(horizontal: 16 * s, vertical: 8 * s),
                decoration: BoxDecoration(color: AppColors.glass, border: Border.all(color: AppColors.glassBorder), borderRadius: BorderRadius.circular(99)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.local_fire_department_rounded, size: 20 * s, color: AppColors.gold),
                  SizedBox(width: 6 * s),
                  Text('${widget.progress.streak}-day streak', style: AppText.style(16 * s, color: AppColors.ink, weight: 700)),
                ]),
              ),
              SizedBox(height: 8 * s),
              Text('Come back tomorrow for level ${widget.progress.level}', textAlign: TextAlign.center, style: AppText.style(14 * s, color: AppColors.inkSoft, weight: 500)),
              SizedBox(height: 16 * s),
              ClayButton(label: 'BACK', icon: Icons.home_rounded, onTap: () {
                Sfx.instance.play('click');
                Navigator.of(context).pop();
              }),
            ] else ...[
              Text("Get at least one star to finish today's level.", textAlign: TextAlign.center, style: AppText.style(14 * s, color: AppColors.inkSoft, weight: 500)),
              SizedBox(height: 16 * s),
              ClayButton(label: 'TRY AGAIN', icon: Icons.refresh_rounded, onTap: () {
                Sfx.instance.play('click');
                _restart();
              }),
              SizedBox(height: 12 * s),
              ClayButton(label: 'BACK', icon: Icons.home_rounded, secondary: true, height: 46, fontSize: 16, onTap: () {
                Sfx.instance.play('click');
                Navigator.of(context).pop();
              }),
            ],
          ],
        ),
      ),
    );
  }

  Widget _miniStat(String label, String value, double s) => Container(
        padding: EdgeInsets.symmetric(vertical: 8 * s, horizontal: 4 * s),
        decoration: BoxDecoration(color: AppColors.glass, border: Border.all(color: AppColors.glassBorder), borderRadius: BorderRadius.circular(16)),
        child: Column(
          children: [
            Text(label, style: AppText.caption(10 * s)),
            FittedBox(fit: BoxFit.scaleDown, child: SoftText(value, size: 22 * s)),
          ],
        ),
      );
}

class _RingPainter extends CustomPainter {
  final double frac;
  final Color color;
  _RingPainter(this.frac, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 7;
    canvas.drawCircle(c, size.width / 2 - 1, Paint()..color = AppColors.card);
    canvas.drawCircle(c, size.width / 2 - 1, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = AppColors.glassBorder);
    canvas.drawCircle(c, r, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..color = AppColors.glassBorder);
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      math.pi * 2 * frac,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.frac != frac || old.color != color;
}

/// Survey-plot grid on the board, like the ProCap map.
class _FloorPainter extends CustomPainter {
  final double cw, ch;
  final int cols;
  _FloorPainter(this.cw, this.ch, this.cols);

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..strokeWidth = 1
      ..color = AppColors.ice.withValues(alpha: 0.08);
    final step = cw * 0.25;
    for (var x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final glow = Rect.fromLTWH(0, 0, size.width, size.height * 0.5);
    canvas.drawRect(
      glow,
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white.withValues(alpha: 0.06), Colors.white.withValues(alpha: 0)]).createShader(glow),
    );
  }

  @override
  bool shouldRepaint(covariant _FloorPainter old) => old.cw != cw || old.ch != ch;
}
