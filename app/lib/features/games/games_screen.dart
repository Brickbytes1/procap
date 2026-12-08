import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/friendly_error_message.dart';
import '../../core/procap_top_bar.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/page_title.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/app_localizations.dart';
import 'realty_rush/models/property.dart';
import 'realty_rush/painters/scene_painter.dart';
import 'realty_rush/realty_rush.dart';
import 'realty_rush/state/game_state.dart';
import 'smash_city/smash_city.dart';
import 'smash_city/widgets/smash_city_art.dart';
import 'tower_sort/tower_sort.dart';
import 'daily_progress.dart';
import 'tower_sort/widgets/tower_art.dart';
import 'game_tiles.dart';
import 'games_leaderboard.dart';

/// The Games tab, as in the design: the featured game, a leaderboard of you and the people you follow, then every\n/// game in a two-column grid.
class GamesScreen extends ConsumerWidget {
  const GamesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: const ProcapTopBar(),
      body: ListView(
        padding: const EdgeInsets.only(bottom: Spacing.x8 * 3),
        children: [
          PageTitle(title: l10n.tabGames, subtitle: l10n.gamesSubtitle),
          ...switch ((ref.watch(realtyRushStateProvider), ref.watch(towerSortStateProvider), ref.watch(smashCityProgressProvider))) {
            (AsyncValue(value: final realtyRush?), AsyncValue(value: final towerSort?), AsyncValue(value: final smashCity?)) => [
                _FeaturedGame(state: realtyRush),
                _RowHeading(l10n.leaderboard, trailing: l10n.leaderboardPeopleYouFollow),
                const GamesLeaderboard(),
                _RowHeading(l10n.allGames, trailing: l10n.gameCount(3)),
                _GameGrid(realtyRush: realtyRush, towerSort: towerSort, smashCity: smashCity),
              ],
            (AsyncValue(:final error?), _, _) || (_, AsyncValue(:final error?), _) || (_, _, AsyncValue(:final error?)) => [
                Padding(padding: const EdgeInsets.all(Spacing.x6), child: Text(friendlyErrorMessage(error, l10n))),
              ],
            _ => [const SkeletonList(rows: 1)],
          },
        ],
      ),
    );
  }
}

void _openRealtyRush(BuildContext context, GameState state) {
  state.dayChanged();
  Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => RealtyRushGame(state: state)));
}

/// Opens a game full screen over ProCap, on today's level.
void _openGame(BuildContext context, DailyProgress progress, Widget game) {
  progress.dayChanged();
  Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => game));
}

/// Streak if there is one, otherwise whether today's level is still waiting.
String _status(AppLocalizations l10n, {required int streak, required bool solvedToday}) => switch (streak) {
      > 0 => l10n.gameStreak(streak),
      _ when solvedToday => l10n.gamePlayedToday,
      _ => l10n.gameReadyToday,
    };

/// The featured game as a compact card: its picture beside the name, a line about it, its status and Play.
class _FeaturedGame extends StatelessWidget {
  const _FeaturedGame({required this.state});

  final GameState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = ProcapColors.of(context);
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) => Padding(
        padding: const EdgeInsets.fromLTRB(Spacing.x4, Spacing.x4, Spacing.x4, 0),
        child: Material(
          color: colors.tile,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.card + 1)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _openRealtyRush(context, state),
            child: Padding(
              padding: const EdgeInsets.all(Spacing.x3),
              child: Row(
                children: [
                  SizedBox(
                    width: 96,
                    height: 120,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(Radii.card - 4),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          _SceneArt(level: state.nextLevel, muted: true),
                          Positioned(left: 6, top: 6, child: _Badge(l10n.featuredGame)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: Spacing.x3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.realtyRush, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: colors.onTile)),
                        const SizedBox(height: 2),
                        Text(
                          l10n.realtyRushPitch,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(fontSize: 13, color: colors.onTileMuted),
                        ),
                        const SizedBox(height: Spacing.x2),
                        Row(
                          children: [
                            Expanded(
                              child: Text(_status(l10n, streak: state.streak, solvedToday: state.solvedToday), style: TextStyle(fontFamily: procapMono, fontSize: 11, color: colors.onTileMuted)),
                            ),
                            const SizedBox(width: Spacing.x2),
                            ExcludeSemantics(
                              child: DecoratedBox(
                                decoration: BoxDecoration(color: colors.onTile, borderRadius: BorderRadius.circular(99)),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: Spacing.x4 + 2, vertical: Spacing.x2),
                                  child: Text(l10n.playGame, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: colors.tile)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The level's property picture, cropped to fill its box rather than stretched.
class _SceneArt extends StatelessWidget {
  const _SceneArt({required this.level, this.muted = false});

  final int level;

  /// Softer colours under a light navy shade, so the featured poster reads calm rather than cartoonish.
  final bool muted;

  /// Keeps 70% of the colour: a saturation matrix with Rec. 709 luminance weights.
  static const _softColours = ColorFilter.matrix([
    0.7638, 0.2146, 0.0217, 0, 0, //
    0.0638, 0.9146, 0.0217, 0, 0, //
    0.0638, 0.2146, 0.7217, 0, 0, //
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final scene = ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        alignment: const Alignment(0, 0.12),
        child: SizedBox(
          width: kSceneW,
          height: kSceneH,
          child: CustomPaint(painter: ScenePainter(Property.forLevel(level))),
        ),
      ),
    );
    if (!muted) return ExcludeSemantics(child: scene);
    return ExcludeSemantics(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColorFiltered(colorFilter: _softColours, child: scene),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [procapNavy.withValues(alpha: 0.05), procapNavy.withValues(alpha: 0.3)],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Spacing.x2, vertical: 2),
          child: Text(text, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: procapNavy)),
        ),
      );
}

/// Every game as a tile, two to a row, ending with a "more coming soon" tile.
class _GameGrid extends StatelessWidget {
  const _GameGrid({required this.realtyRush, required this.towerSort, required this.smashCity});

  final GameState realtyRush;
  final DailyProgress towerSort;
  final DailyProgress smashCity;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tiles = [
      GameTile(
        name: l10n.realtyRush,
        progress: realtyRush,
        art: () => _SceneArt(level: realtyRush.nextLevel),
        status: () => _status(l10n, streak: realtyRush.streak, solvedToday: realtyRush.solvedToday),
        onTap: () => _openRealtyRush(context, realtyRush),
      ),
      GameTile(
        name: l10n.towerSort,
        progress: towerSort,
        art: () => const TowerSortArt(),
        status: () => _status(l10n, streak: towerSort.streak, solvedToday: towerSort.solvedToday),
        onTap: () => _openGame(context, towerSort, TowerSortGame(state: towerSort)),
      ),
      GameTile(
        name: l10n.smashCity,
        progress: smashCity,
        art: () => const SmashCityArt(),
        status: () => _status(l10n, streak: smashCity.streak, solvedToday: smashCity.solvedToday),
        onTap: () => _openGame(context, smashCity, SmashCityGame(progress: smashCity)),
      ),
      const ComingSoonTile(),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Spacing.x4),
      child: Column(
        children: [
          for (var row = 0; row < tiles.length; row += 2) ...[
            if (row > 0) const SizedBox(height: Spacing.x3),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: tiles[row]),
                  const SizedBox(width: Spacing.x3),
                  Expanded(child: row + 1 < tiles.length ? tiles[row + 1] : const SizedBox()),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RowHeading extends StatelessWidget {
  const _RowHeading(this.text, {required this.trailing});

  final String text;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.x6 - 2, Spacing.x6, Spacing.x6 - 2, Spacing.x3),
      child: Row(
        children: [
          Expanded(child: Semantics(header: true, child: Text(text, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)))),
          Text(trailing, style: TextStyle(fontFamily: procapMono, fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}
