import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../audio/sfx.dart';
import '../models/level_config.dart';
import '../models/property.dart';
import '../painters/scene_painter.dart';
import '../state/game_state.dart';
import '../state/puzzle_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/puzzle_board.dart';

class GameScreen extends StatefulWidget {
  final int level;
  const GameScreen({super.key, required this.level});

  static Route<void> route(int level) => PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 350),
        pageBuilder: (_, _, _) => GameScreen(level: level),
        transitionsBuilder: (_, a, _, child) => FadeTransition(
          opacity: a,
          child: ScaleTransition(
              scale: Tween(begin: 0.96, end: 1.0)
                  .animate(CurvedAnimation(parent: a, curve: Curves.easeOut)),
              child: child),
        ),
      );

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  late final LevelConfig cfg = LevelConfig.forDay(widget.level, DateTime.now());
  late final PuzzleController ctl = PuzzleController(cfg)..addListener(_onChange);
  GameStatus _last = GameStatus.ready;
  bool _peek = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ctl.removeListener(_onChange);
    ctl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) ctl.pause();
  }

  void _onChange() {
    if (ctl.status == _last) return;
    final prev = _last;
    _last = ctl.status;
    if (ctl.status == GameStatus.won) {
      _handleWin();
    } else if (ctl.status == GameStatus.timeUp && prev == GameStatus.playing) {
      _handleTimeUp();
    }
  }

  Future<void> _handleWin() async {
    final game = GameScope.of(context);
    final stars = ctl.timedOut
        ? 1
        : LevelConfig.starsFor(ctl.timeLeft.value, cfg.seconds);
    var reward = cfg.rewardFor(ctl.timeLeft.value, game.streak);
    if (ctl.timedOut) reward = (reward * 0.6).round();
    game.completeLevel(cfg.level, stars);
    game.earn(reward);
    final streak = game.streak;

    await Future<void>.delayed(const Duration(milliseconds: 1000));
    if (!mounted) return;
    Sfx.play(Sound.coin);
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.7),
      transitionDuration: const Duration(milliseconds: 300),
      transitionBuilder: (_, a, _, child) => FadeTransition(
          opacity: a,
          child: ScaleTransition(
              scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack), child: child)),
      pageBuilder: (_, _, _) => WinDialog(
        config: cfg,
        stars: stars,
        reward: reward,
        streak: streak,
        timedOut: ctl.timedOut,
      ),
    );
    // One level a day: after the win, back to the map, where the next level waits for tomorrow.
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _handleTimeUp() async {
    final game = GameScope.of(context);
    while (mounted && ctl.status == GameStatus.timeUp) {
      final cost = cfg.extendCost(ctl.extensionsUsed);
      final choice = await showGeneralDialog<TimeUpChoice>(
        context: context,
        barrierDismissible: false,
        barrierColor: Colors.black.withValues(alpha: 0.72),
        transitionDuration: const Duration(milliseconds: 250),
        transitionBuilder: (_, a, _, child) => FadeTransition(
            opacity: a,
            child: ScaleTransition(
                scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
                child: child)),
        pageBuilder: (_, _, _) => TimeUpDialog(
          coins: game.coins,
          extraSeconds: cfg.extraSeconds,
          cost: cost,
          tilesLeft: cfg.cells - ctl.correctCount,
        ),
      );
      if (!mounted) return;
      switch (choice) {
        case TimeUpChoice.extend:
          if (game.spend(cost)) {
            ctl.addTime(cfg.extraSeconds);
            HapticFeedback.mediumImpact();
          }
          break;
        case TimeUpChoice.retry:
          ctl.retry();
          break;
        default:
          Navigator.of(context).pop();
          return;
      }
    }
  }

  void _hint() {
    final game = GameScope.of(context);
    if (ctl.status != GameStatus.playing) return;
    if (!game.spend(cfg.hintCost)) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(
            content: Text('Not enough coins for a hint (${cfg.hintCost})'),
            duration: const Duration(seconds: 1)));
      return;
    }
    ctl.useHint();
  }

  @override
  Widget build(BuildContext context) {
    final game = GameScope.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (ctl.status == GameStatus.playing) {
          ctl.pause();
        } else {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(gradient: AppColors.bgGradient),
          child: Stack(
            children: [
              const Positioned.fill(child: SkylineBackdrop()),
              SafeArea(
                child: AnimatedBuilder(
                  animation: Listenable.merge([ctl, game]),
                  builder: (context, _) => Column(
                    children: [
                      _header(game),
                      _listingCard(),
                      _timer(),
                      Expanded(child: _boardArea()),
                      _bottomBar(game),
                    ],
                  ),
                ),
              ),
              AnimatedBuilder(
                animation: ctl,
                builder: (_, _) {
                  if (ctl.status == GameStatus.ready) return _readyOverlay();
                  if (ctl.status == GameStatus.paused) return _pausedOverlay();
                  return const SizedBox.shrink();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _roundIcon(IconData icon, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: AppColors.glass,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.glassBorder),
          ),
          child: Icon(icon, color: AppColors.ink, size: 22),
        ),
      );

  Widget _header(GameState game) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
        child: Row(
          children: [
            _roundIcon(
                ctl.status == GameStatus.playing
                    ? Icons.pause_rounded
                    : Icons.arrow_back_rounded, () {
              if (ctl.status == GameStatus.playing) {
                ctl.pause();
              } else {
                Navigator.of(context).pop();
              }
            }),
            Expanded(
              child: Column(children: [
                Text('Level ${cfg.level}',
                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: AppColors.ink)),
                Text('${cfg.gridLabel} grid',
                    style: const TextStyle(fontFamily: monoFont, fontSize: 12, color: AppColors.muted)),
              ]),
            ),
            CoinChip(coins: game.coins),
          ],
        ),
      );

  Widget _listingCard() => Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.home_work_outlined, size: 16, color: AppColors.ice),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                '${cfg.property.name} · ${cfg.property.city}  —  ${formatMoney(cfg.price)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.muted),
              ),
            ),
          ],
        ),
      );

  Widget _timer() {
    return ValueListenableBuilder<double>(
      valueListenable: ctl.timeLeft,
      builder: (context, t, _) {
        final f = (t / ctl.totalTime).clamp(0.0, 1.0);
        final urgent = t <= 10 && ctl.status == GameStatus.playing;
        final color = f > 0.5
            ? AppColors.ice
            : f > 0.2
                ? AppColors.gold
                : AppColors.coral;
        final secs = t.ceil();
        final label =
            '${(secs ~/ 60).toString().padLeft(1, '0')}:${(secs % 60).toString().padLeft(2, '0')}';
        return Padding(
          padding: const EdgeInsets.fromLTRB(22, 10, 22, 0),
          child: Row(
            children: [
              AnimatedScale(
                scale: urgent ? 1.0 + 0.12 * (1 - (t - t.floor())) : 1,
                duration: const Duration(milliseconds: 100),
                child: Icon(Icons.timer_outlined, color: color, size: 22),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 62,
                child: Text(label,
                    style: TextStyle(fontFamily: monoFont, fontSize: 21, color: color)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 8,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: f,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          color: color,
                          boxShadow: [
                            BoxShadow(color: color.withValues(alpha: urgent ? 0.7 : 0.3), blurRadius: urgent ? 10 : 5)
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _boardArea() {
    return LayoutBuilder(builder: (context, c) {
      const framePad = 8.0, margin = 14.0;
      final maxW = c.maxWidth - margin * 2 - framePad * 2;
      final maxH = c.maxHeight - margin * 2 - framePad * 2;
      final w = (maxH * kSceneAspect).clamp(0.0, maxW);
      final hidden = ctl.status == GameStatus.paused || ctl.status == GameStatus.ready;
      return Center(
        child: Container(
          padding: const EdgeInsets.all(framePad),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 30, offset: const Offset(0, 14), spreadRadius: -6),
            ],
          ),
          // No clipping on the board itself: loose jigsaw pieces may poke
          // their knobs slightly past the edge, like on a real table.
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF0A1636),
              borderRadius: BorderRadius.circular(14),
            ),
            child: hidden
                ? SizedBox(width: w, height: w / kSceneAspect)
                : _peek
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                            width: w,
                            height: w / kSceneAspect,
                            child: CustomPaint(painter: ScenePainter(cfg.property))),
                      )
                    : PuzzleBoard(controller: ctl, width: w),
          ),
        ),
      );
    });
  }

  Widget _bottomBar(GameState game) {
    final canHint = ctl.status == GameStatus.playing;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
      child: Row(
        children: [
          // goal preview – hold to peek at the full picture
          GestureDetector(
            onTapDown: (_) => setState(() => _peek = true),
            onTapUp: (_) => setState(() => _peek = false),
            onTapCancel: () => setState(() => _peek = false),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.ice.withValues(alpha: 0.7), width: 1.5),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: SizedBox(
                      width: 52,
                      height: 52 / kSceneAspect,
                      child: CustomPaint(painter: ScenePainter(cfg.property)),
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                const Text('Hold to peek',
                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500, color: AppColors.muted)),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text('${ctl.correctCount} / ${cfg.cells} in place',
                      maxLines: 1,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.ink)),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: ctl.correctCount / cfg.cells,
                    minHeight: 6,
                    backgroundColor: Colors.white.withValues(alpha: 0.08),
                    valueColor: const AlwaysStoppedAnimation(AppColors.mint),
                  ),
                ),
                const SizedBox(height: 4),
                Text('${ctl.moves} swaps',
                    style: const TextStyle(fontFamily: monoFont, fontSize: 11, color: AppColors.muted)),
              ],
            ),
          ),
          const SizedBox(width: 14),
          SizedBox(
            width: (MediaQuery.sizeOf(context).width * 0.36).clamp(118.0, 138.0),
            child: BigButton(
              label: 'Hint',
              height: 50,
              fontSize: 15,
              horizontalPadding: 8,
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                const CoinIcon(size: 18),
                const SizedBox(width: 3),
                Text('${cfg.hintCost}',
                    style: const TextStyle(fontFamily: monoFont, fontSize: 13, color: AppColors.ink)),
              ]),
              gradient: AppColors.tealGradient,
              shadowColor: Colors.black,
              textColor: AppColors.ink,
              onPressed: canHint ? _hint : null,
            ),
          ),
        ],
      ),
    );
  }

  // ── overlays ──
  Widget _readyOverlay() {
    return Positioned.fill(
      child: Container(
        color: const Color(0xF20A1A40),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Level ${cfg.level}',
                      style: const TextStyle(fontFamily: monoFont, fontSize: 14, color: AppColors.ice)),
                  const SizedBox(height: 4),
                  Text(cfg.property.name,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -0.6, color: AppColors.ink)),
                  Text('${cfg.property.city} · ${cfg.property.typeLabel}',
                      style: const TextStyle(fontSize: 14, color: AppColors.muted)),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 230,
                        height: 230 / kSceneAspect,
                        child: CustomPaint(painter: ScenePainter(cfg.property)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _chip(Icons.grid_view_outlined, cfg.gridLabel),
                      const SizedBox(width: 10),
                      _chip(Icons.timer_outlined, '${cfg.seconds}s'),
                      const SizedBox(width: 10),
                      _chip(Icons.sell_outlined, formatMoney(cfg.price)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text('Memorise it, then restore the property before time runs out!',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 13.5, height: 1.4, color: AppColors.muted)),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: 240,
                    child: BigButton(
                      label: 'Start',
                      trailing: const Icon(Icons.play_arrow_rounded, size: 26),
                      onPressed: ctl.start,
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text('Back',
                        style: TextStyle(color: AppColors.muted)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _chip(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.glass,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.glassBorder),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: AppColors.ice),
          const SizedBox(width: 6),
          Text(text, style: const TextStyle(fontFamily: monoFont, fontSize: 13, color: AppColors.ink)),
        ]),
      );

  Widget _pausedOverlay() {
    return Positioned.fill(
      child: Container(
        color: const Color(0xF20A1A40),
        child: Center(
          child: SizedBox(
            width: 260,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Paused',
                    style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -0.6, color: AppColors.ink)),
                const SizedBox(height: 22),
                BigButton(
                  label: 'Resume',
                  leading: const Icon(Icons.play_arrow_rounded),
                  onPressed: ctl.resume,
                ),
                const SizedBox(height: 8),
                BigButton(
                  label: 'Restart',
                  gradient: AppColors.tealGradient,
                  shadowColor: Colors.black,
                  textColor: AppColors.ink,
                  leading: const Icon(Icons.refresh_rounded),
                  onPressed: ctl.retry,
                ),
                const SizedBox(height: 8),
                BigButton(
                  label: 'Quit',
                  gradient: AppColors.coralGradient,
                  shadowColor: Colors.black,
                  textColor: AppColors.ink,
                  leading: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
