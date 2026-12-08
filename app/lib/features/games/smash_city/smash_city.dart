import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../daily_progress.dart';
import '../game_frame.dart';
import '../games_repository.dart';
import 'screens/home_screen.dart';

/// Names Smash City's saved values and its results on the server.
const smashCityId = 'smash_city';

/// The player's Smash City progress, loaded once and shared by the Games tab and the game. Each level that counts
/// goes to the server, then the leaderboard reloads. A failed report is not shown: the game plays on.
final smashCityProgressProvider = FutureProvider<DailyProgress>((ref) async {
  final progress = await DailyProgress.load(smashCityId);
  progress.onLevelSolved = (stars) => ref
      .read(gamesRepositoryProvider)
      .recordLevel(smashCityId, stars)
      .then((_) => ref.invalidate(gamesLeaderboardProvider), onError: (Object _) {});
  return progress;
});

/// Smash City inside ProCap, in the shared game frame. It keeps its own soft pastel look on top.
class SmashCityGame extends StatelessWidget {
  const SmashCityGame({super.key, required this.progress});

  final DailyProgress progress;

  @override
  Widget build(BuildContext context) => GameFrame(home: (exit) => SmashCityHome(progress: progress, onExit: exit));
}
