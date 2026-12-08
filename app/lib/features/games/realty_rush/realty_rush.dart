import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game_frame.dart';
import '../games_repository.dart';
import 'screens/home_screen.dart';
import 'state/game_state.dart';

/// The player's Realty Rush progress, loaded once and shared by the Games tab and the game itself. Each level that
/// counts goes to the server, then the leaderboard reloads. A failed report is not shown: the game plays on.
final realtyRushStateProvider = FutureProvider<GameState>((ref) async {
  final state = await GameState.load();
  state.onLevelSolved = (stars) => ref
      .read(gamesRepositoryProvider)
      .recordLevel(GameState.gameId, stars)
      .then((_) => ref.invalidate(gamesLeaderboardProvider), onError: (Object _) {});
  return state;
});

/// Realty Rush inside ProCap, in the shared game frame.
class RealtyRushGame extends StatelessWidget {
  const RealtyRushGame({super.key, required this.state});

  final GameState state;

  @override
  Widget build(BuildContext context) => GameScope(
        state: state,
        child: GameFrame(home: (exit) => HomeScreen(onExit: exit)),
      );
}
