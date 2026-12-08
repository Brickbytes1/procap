import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game_frame.dart';
import '../games_repository.dart';
import 'screens/home_screen.dart';
import '../daily_progress.dart';

/// Names Tower Sort's saved values and its results on the server.
const towerSortId = 'tower_sort';

/// The player's Tower Sort progress, loaded once and shared by the Games tab and the game. Each level that counts
/// goes to the server, then the leaderboard reloads. A failed report is not shown: the game plays on.
final towerSortStateProvider = FutureProvider<DailyProgress>((ref) async {
  final state = await DailyProgress.load(towerSortId);
  state.onLevelSolved = (stars) => ref
      .read(gamesRepositoryProvider)
      .recordLevel(towerSortId, stars)
      .then((_) => ref.invalidate(gamesLeaderboardProvider), onError: (Object _) {});
  return state;
});

/// Tower Sort inside ProCap, in the shared game frame.
class TowerSortGame extends StatelessWidget {
  const TowerSortGame({super.key, required this.state});

  final DailyProgress state;

  @override
  Widget build(BuildContext context) => GameFrame(home: (exit) => TowerSortHome(state: state, onExit: exit));
}
