import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../game.dart';
import '../../realty_rush/theme.dart';
import '../../realty_rush/widgets/common.dart' show BigButton;
import '../../daily_progress.dart';
import '../widgets/confetti.dart';
import '../widgets/tower_view.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.state});

  final DailyProgress state;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final LevelConfig cfg = LevelConfig.forDay(widget.state.level, DateTime.now());
  late Towers towers = generateLevel(cfg);
  final List<Towers> history = [];
  final Stopwatch watch = Stopwatch();
  Timer? ticker;
  int? selected;
  int moves = 0;
  bool won = false;

  /// Bumped on every restart so a win from an earlier round can't show its
  /// dialog over a fresh board.
  int _round = 0;

  @override
  void dispose() {
    ticker?.cancel();
    super.dispose();
  }

  void _startTimer() {
    if (watch.isRunning) return;
    watch.start();
    ticker = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (mounted) setState(() {});
    });
  }

  void _restart() {
    ticker?.cancel();
    watch
      ..stop()
      ..reset();
    setState(() {
      _round++;
      towers = generateLevel(cfg);
      history.clear();
      selected = null;
      moves = 0;
      won = false;
    });
  }

  void _undo() {
    if (history.isEmpty || won) return;
    setState(() {
      towers = history.removeLast();
      selected = null;
      moves--;
    });
  }

  /// A tower can be picked up if it has floors and isn't already finished.
  bool _pickable(int i) =>
      towers[i].isNotEmpty && !isTowerDone(towers[i], cfg.capacity);

  void _onTap(int i) {
    if (won) return;
    setState(() {
      final from = selected;
      if (from == null) {
        if (_pickable(i)) selected = i;
      } else if (from == i) {
        selected = null;
      } else if (canMove(towers, from, i, cfg.capacity)) {
        history.add(cloneTowers(towers));
        _startTimer();
        moveFloors(towers, from, i, cfg.capacity);
        moves++;
        selected = null;
        if (isSolved(towers, cfg.capacity)) _win();
      } else {
        selected = _pickable(i) ? i : null;
      }
    });
  }

  Future<void> _win() async {
    watch.stop();
    ticker?.cancel();
    won = true;
    final round = _round;
    final timeMs = watch.elapsedMilliseconds;
    final stars = cfg.starsFor(timeMs);
    widget.state.completeLevel(stars);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted || round != _round) return; // restarted during celebration
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _WinDialog(
        timeMs: timeMs,
        stars: stars,
        streak: widget.state.streak,
        nextLevel: widget.state.level,
        onBack: () {
          Navigator.pop(ctx);
          Navigator.pop(context);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.bgGradient),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, c) {
              // Short screens (phone held sideways) get a one-row header.
              final compact = c.maxHeight < 520;
              return Stack(
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1100),
                      child: Column(
                        children: [
                          compact ? _compactHeader() : _header(),
                          Expanded(child: _board()),
                          if (!compact)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Text(
                                'Tap a tower, then tap where to move its top floors',
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: AppColors.muted),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (won)
                    const Positioned.fill(
                      child: IgnorePointer(child: Confetti()),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _actions() => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Undo',
            icon: const Icon(Icons.undo_rounded),
            onPressed: history.isEmpty || won ? null : _undo,
          ),
          IconButton(
            tooltip: 'Restart',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _restart,
          ),
        ],
      );

  Widget _backButton() => IconButton(
        tooltip: 'Back',
        icon: const Icon(Icons.arrow_back_rounded),
        onPressed: () => Navigator.pop(context),
      );

  TextStyle get _timerStyle => const TextStyle(
        fontWeight: FontWeight.w800,
        fontFamily: monoFont,
        color: AppColors.ice,
        fontFeatures: [FontFeature.tabularFigures()],
      );

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Row(
        children: [
          _backButton(),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                children: [
                  Text(
                    'Level ${cfg.level}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.ink),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatTime(watch.elapsedMilliseconds),
                    style: _timerStyle.copyWith(fontSize: 36),
                  ),
                  Text(
                    'Moves $moves',
                    style: const TextStyle(fontFamily: monoFont, fontSize: 13, color: AppColors.muted),
                  ),
                ],
              ),
            ),
          ),
          _actions(),
        ],
      ),
    );
  }

  Widget _compactHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
      child: Row(
        children: [
          _backButton(),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                children: [
                  Text(
                    'L${cfg.level}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    formatTime(watch.elapsedMilliseconds),
                    style: _timerStyle.copyWith(fontSize: 26),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    'Moves $moves',
                    style: const TextStyle(fontFamily: monoFont, fontSize: 13, color: AppColors.muted),
                  ),
                ],
              ),
            ),
          ),
          _actions(),
        ],
      ),
    );
  }

  /// Picks the number of rows, tower width and floor height that make the
  /// towers as large as possible while still fitting the available space.
  ({int perRow, double towerW, double floorH}) _fit(double w, double h) {
    const pad = 16.0;
    const spacing = 12.0;
    const rowGap = 6.0;
    const extra = 50.0; // tower padding (20) + room above it for antennas (30)
    final n = cfg.towers;

    ({int perRow, double towerW, double floorH})? best;
    for (var rows = 1; rows <= 3; rows++) {
      final perRow = (n / rows).ceil();
      final widthPerTower =
          (w - pad * 2 - spacing * (perRow - 1)) / perRow; // room for each
      final heightPerFloor =
          ((h - pad * 2 - rowGap * (rows - 1)) / rows - extra) / cfg.capacity;
      final floorH = min(min(widthPerTower / 1.8, heightPerFloor), 56.0);
      if (best == null || floorH > best.floorH + .5) {
        final tw = min(widthPerTower, max(40.0, floorH * 2.0));
        best = (perRow: perRow, towerW: tw, floorH: floorH);
      }
    }
    final b = best!;
    // Never go below a tappable size; the board scrolls if it has to.
    return (
      perRow: b.perRow,
      towerW: max(b.towerW, 40.0),
      floorH: max(b.floorH, 22.0),
    );
  }

  Widget _board() {
    return LayoutBuilder(
      builder: (context, c) {
        const spacing = 12.0;
        final f = _fit(c.maxWidth, c.maxHeight);
        final rowWidth = f.perRow * f.towerW + (f.perRow - 1) * spacing + 1;
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: rowWidth,
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.end,
                spacing: spacing,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < towers.length; i++)
                    TowerView(
                      floors: towers[i],
                      capacity: cfg.capacity,
                      selected: selected == i,
                      width: f.towerW,
                      floorHeight: f.floorH,
                      onTap: () => _onTap(i),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The finish: time and stars, the streak, and when the next level opens.
class _WinDialog extends StatelessWidget {
  const _WinDialog({required this.timeMs, required this.stars, required this.streak, required this.nextLevel, required this.onBack});

  final int timeMs;
  final int stars;
  final int streak;
  final int nextLevel;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28), side: BorderSide(color: AppColors.glassBorder)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Towers complete!', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.ink)),
            const SizedBox(height: 14),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++)
                  Icon(i < stars ? Icons.star_rounded : Icons.star_outline_rounded, size: 40, color: i < stars ? AppColors.gold : AppColors.muted),
              ],
            ),
            const SizedBox(height: 6),
            Text(formatTime(timeMs), style: const TextStyle(fontFamily: monoFont, fontSize: 30, color: AppColors.ice)),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(color: AppColors.glass, borderRadius: BorderRadius.circular(99), border: Border.all(color: AppColors.glassBorder)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.local_fire_department_rounded, color: AppColors.gold, size: 22),
                  const SizedBox(width: 8),
                  Text('$streak-day streak', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.ink)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text('Come back tomorrow for level $nextLevel', textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
            const SizedBox(height: 20),
            BigButton(label: 'Back to towers', onPressed: onBack),
          ],
        ),
      ),
    );
  }
}
