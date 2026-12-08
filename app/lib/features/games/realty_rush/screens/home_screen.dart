import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/property.dart';
import '../painters/scene_painter.dart';
import '../state/game_state.dart';
import '../theme.dart';
import '../audio/sfx.dart';
import '../widgets/common.dart';
import 'game_screen.dart';
import 'portfolio_screen.dart';

const double _kItemH = 118;
const double _kNode = 78;

double _nodeX(int i, double w) => w / 2 + math.sin(i * 0.9) * 0.6 * (w / 2 - 62);

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.onExit});

  /// Leaves the game, back to ProCap's Games tab.
  final VoidCallback? onExit;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400))
    ..repeat(reverse: true);
  ScrollController? _scroll;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_scroll == null) {
      final game = GameScope.of(context);
      _scroll = ScrollController(
          initialScrollOffset: math.max(0, (game.unlocked - 1) * _kItemH - 160));
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    _scroll?.dispose();
    super.dispose();
  }

  Future<void> _play(int level) async {
    await Navigator.of(context).push(GameScreen.route(level));
    if (!mounted) return;
    final game = GameScope.of(context);
    _scroll?.animateTo(
      math.max(0, (game.unlocked - 1) * _kItemH - 160),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
    );
  }

  /// One level a day: today's level opens straight into the game; any other says why it can't.
  void _openLevel(int level, GameState game) {
    Sfx.play(Sound.tap);
    if (level == game.unlocked && !game.solvedToday) {
      _play(level);
      return;
    }
    _showLocked(level < game.unlocked ? 'Sold! Each level is played once.' : 'One level a day. Come back tomorrow!');
  }

  void _showLocked(String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(milliseconds: 1600)));
  }

  @override
  Widget build(BuildContext context) {
    final game = GameScope.of(context);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.bgGradient),
        child: Stack(
          children: [
            const Positioned.fill(child: SkylineBackdrop()),
            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  _header(game),
                  Expanded(child: _map(game)),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: EdgeInsets.fromLTRB(
                    40, 24, 40, 16 + MediaQuery.of(context).padding.bottom),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppColors.navy.withValues(alpha: 0),
                      AppColors.navy.withValues(alpha: 0.95),
                    ],
                  ),
                ),
                child: game.solvedToday
                    ? _ComeBackTomorrow(
                        game: game,
                        onTap: () => _showLocked('One level a day. Come back tomorrow!'),
                      )
                    : BigButton(
                        label: 'Play level ${game.unlocked}',
                        height: 60,
                        trailing: const Icon(Icons.play_arrow_rounded, size: 28),
                        onPressed: () => _play(game.unlocked),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(GameState game) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Column(
        children: [
          Row(
            children: [
              if (widget.onExit case final onExit?) ...[
                Semantics(
                  button: true,
                  label: MaterialLocalizations.of(context).backButtonTooltip,
                  child: GestureDetector(
                    onTap: onExit,
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(color: AppColors.glass, shape: BoxShape.circle, border: Border.all(color: AppColors.glassBorder)),
                      child: const Icon(Icons.arrow_back_rounded, color: AppColors.ink, size: 22),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text('Realty Rush',
                          maxLines: 1,
                          style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.6, color: AppColors.ink)),
                    ),
                    SizedBox(height: 2),
                    Text('Restore it. Beat the clock. Sell it.',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                  ],
                ),
              ),
              CoinChip(coins: game.coins),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(builder: (context, c) {
            final compact = c.maxWidth < 400;
            return Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      Sfx.play(Sound.tap);
                      Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: (_) => const PortfolioScreen()));
                    },
                    child: _stat(Icons.account_balance_outlined, 'Portfolio',
                        formatMoney(game.portfolioValue), AppColors.ink,
                        chevron: !compact, compact: compact),
                  ),
                ),
                const SizedBox(width: 8),
                _stat(Icons.star_rounded, 'Stars', '${game.totalStars}', AppColors.gold,
                    compact: compact),
                const SizedBox(width: 8),
                _stat(Icons.local_fire_department_rounded, 'Streak', '${game.streak}',
                    const Color(0xFFFFB27A),
                    compact: compact),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () {
                    game.setSound(!game.soundOn);
                    Sfx.play(Sound.tap);
                  },
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.glass,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.glassBorder),
                    ),
                    child: Icon(
                        game.soundOn ? Icons.volume_up_outlined : Icons.volume_off_outlined,
                        color: game.soundOn ? AppColors.ink : AppColors.muted,
                        size: 21),
                  ),
                ),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _stat(IconData icon, String label, String value, Color color,
      {bool chevron = false, bool compact = false}) {
    final valueText = Text(value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: color));
    return Container(
      height: 48,
      padding: EdgeInsets.symmetric(horizontal: compact ? 9 : 12),
      decoration: BoxDecoration(
        color: AppColors.glass,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.glassBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 20),
          SizedBox(width: compact ? 5 : 8),
          if (compact)
            Flexible(child: valueText)
          else
            Expanded(
              flex: chevron ? 1 : 0,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label.toUpperCase(),
                      style: const TextStyle(fontFamily: monoFont, fontSize: 9.5, letterSpacing: 1.2, color: AppColors.muted)),
                  valueText,
                ],
              ),
            ),
          if (chevron)
            const Icon(Icons.chevron_right_rounded, color: AppColors.muted, size: 20),
        ],
      ),
    );
  }

  Widget _map(GameState game) {
    return ListView.builder(
      controller: _scroll,
      reverse: true,
      // Levels never run out: the map always reaches well past the player's level.
      itemCount: game.unlocked + 50,
      itemExtent: _kItemH,
      padding: const EdgeInsets.only(bottom: 120, top: 40),
      itemBuilder: (context, i) {
        final level = i + 1;
        return LayoutBuilder(builder: (context, c) {
          final x = _nodeX(i, c.maxWidth);
          return Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _PathPainter(i, c.maxWidth, _kItemH, game.unlocked),
                ),
              ),
              Positioned(
                left: x - _kNode / 2,
                top: (_kItemH - _kNode) / 2 - 8,
                child: _LevelNode(
                  level: level,
                  unlocked: game.unlocked,
                  solvedToday: game.solvedToday,
                  stars: game.starsFor(level),
                  pulse: _pulse,
                  onTap: () => _openLevel(level, game),
                ),
              ),
            ],
          );
        });
      },
    );
  }
}

class _PathPainter extends CustomPainter {
  final int i;
  final double w, h;
  final int unlocked;
  _PathPainter(this.i, this.w, this.h, this.unlocked);

  @override
  void paint(Canvas canvas, Size size) {
    final cur = Offset(_nodeX(i, w), h / 2 - 8);
    void seg(Offset a, Offset b, bool done) {
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy);
      // Done: a solid light-indigo line. Ahead: fine dots, like a survey line not yet walked.
      final paint = Paint()
        ..color = done ? AppColors.ice.withValues(alpha: 0.85) : Colors.white.withValues(alpha: 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = done ? 3 : 2.5
        ..strokeCap = StrokeCap.round;
      if (done) {
        canvas.drawPath(path, paint);
        return;
      }
      for (final m in path.computeMetrics()) {
        var d = 0.0;
        while (d < m.length) {
          canvas.drawPath(m.extractPath(d, math.min(d + 0.5, m.length)), paint);
          d += 10;
        }
      }
    }

    // up to the next level (above, since the list is reversed)
    final nextMid = Offset((_nodeX(i, w) + _nodeX(i + 1, w)) / 2, -8);
    seg(cur, nextMid, i + 2 <= unlocked);
    if (i > 0) {
      final prevMid = Offset((_nodeX(i - 1, w) + _nodeX(i, w)) / 2, h - 8);
      seg(prevMid, cur, i + 1 <= unlocked);
    }
  }

  @override
  bool shouldRepaint(_PathPainter old) =>
      old.unlocked != unlocked || old.w != w || old.i != i;
}

class _LevelNode extends StatelessWidget {
  final int level, unlocked, stars;

  /// Today's level is done, so the next one waits for tomorrow.
  final bool solvedToday;
  final Animation<double> pulse;
  final VoidCallback onTap;
  const _LevelNode({
    required this.level,
    required this.unlocked,
    required this.solvedToday,
    required this.stars,
    required this.pulse,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tomorrow = level == unlocked && solvedToday;
    final locked = level > unlocked || tomorrow;
    final current = level == unlocked && !solvedToday;
    final property = Property.forLevel(level);

    Widget circle;
    if (locked) {
      circle = Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF15275C),
          border: Border.all(color: tomorrow ? AppColors.ice.withValues(alpha: 0.55) : AppColors.glassBorder, width: 1.5),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(tomorrow ? Icons.nights_stay_outlined : Icons.lock_outline_rounded,
                color: tomorrow ? AppColors.ice : AppColors.muted.withValues(alpha: 0.6), size: 20),
            const SizedBox(height: 2),
            Text('$level',
                style: TextStyle(fontFamily: monoFont, fontSize: 14, color: AppColors.muted.withValues(alpha: tomorrow ? 1 : 0.6))),
          ],
        ),
      );
    } else {
      circle = Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: current ? AppColors.ice : Colors.white.withValues(alpha: 0.85), width: current ? 3.5 : 2.5),
          boxShadow: [
            BoxShadow(color: (current ? AppColors.iceDeep : Colors.black).withValues(alpha: current ? 0.55 : 0.35), blurRadius: current ? 22 : 12),
          ],
        ),
        child: ClipOval(
          child: Stack(
            fit: StackFit.expand,
            children: [
              FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: kSceneW,
                  height: kSceneH,
                  child: CustomPaint(painter: ScenePainter(property)),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black.withValues(alpha: 0.55)],
                  ),
                ),
              ),
              Align(
                alignment: const Alignment(0, 0.72),
                child: Text('$level',
                    style: const TextStyle(
                        fontFamily: monoFont,
                        fontSize: 16,
                        color: Colors.white,
                        shadows: [Shadow(blurRadius: 6, color: Colors.black54)])),
              ),
            ],
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: _kNode,
        height: _kNode + 26,
        child: Column(
          children: [
            SizedBox(
              width: _kNode,
              height: _kNode,
              child: current
                  ? AnimatedBuilder(
                      animation: pulse,
                      builder: (_, child) => Transform.scale(
                          scale: 1 + 0.07 * pulse.value, child: child),
                      child: circle,
                    )
                  : circle,
            ),
            const SizedBox(height: 2),
            if (tomorrow)
              const SizedBox(
                height: 22,
                child: FittedBox(
                  child: Text('Tomorrow',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.ice)),
                ),
              ),
            if (!locked)
              current && stars == 0
                  ? const Text('Play',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.ice))
                  : StarRow(stars: stars, size: 18),
          ],
        ),
      ),
    );
  }
}

/// Shown instead of Play once today's level is solved. Checks every minute for midnight, so the next level opens
/// without restarting the game.
class _ComeBackTomorrow extends StatefulWidget {
  const _ComeBackTomorrow({required this.game, required this.onTap});

  final GameState game;
  final VoidCallback onTap;

  @override
  State<_ComeBackTomorrow> createState() => _ComeBackTomorrowState();
}

class _ComeBackTomorrowState extends State<_ComeBackTomorrow> {
  late final Timer _midnightCheck;

  @override
  void initState() {
    super.initState();
    _midnightCheck = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!widget.game.solvedToday) widget.game.dayChanged();
    });
  }

  @override
  void dispose() {
    _midnightCheck.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BigButton(
        label: 'Come back tomorrow',
        height: 60,
        gradient: AppColors.tealGradient,
        shadowColor: Colors.black,
        textColor: AppColors.ink,
        leading: const Icon(Icons.nights_stay_outlined),
        onPressed: widget.onTap,
      );
}
