import 'package:procap/features/games/games_repository.dart';

/// Game results in memory, for tests: [players] is the leaderboard; [recorded] lists each reported level as (game, stars).
class FakeGamesRepository implements GamesRepository {
  FakeGamesRepository({List<LeaderboardPlayer>? players}) : players = players ?? [];

  final List<LeaderboardPlayer> players;
  final List<(String, int)> recorded = [];

  @override
  Future<void> recordLevel(String gameId, int stars) async => recorded.add((gameId, stars));

  @override
  Future<List<LeaderboardPlayer>> leaderboard() async => players;
}
