import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final gamesRepositoryProvider = Provider<GamesRepository>((ref) => GamesRepository(Supabase.instance.client));

/// You and the people you follow, across every game.
final gamesLeaderboardProvider = FutureProvider<List<LeaderboardPlayer>>((ref) => ref.watch(gamesRepositoryProvider).leaderboard());

/// Someone on the games leaderboard: you or a person you follow, with totals across every game.
class LeaderboardPlayer {
  const LeaderboardPlayer({required this.id, required this.fullName, this.photoPath, required this.stars, required this.levelsSolved, required this.streak});

  final String id;
  final String fullName;
  final String? photoPath;
  final int stars;
  final int levelsSolved;

  /// Their longest streak still alive across the games; 0 once a day is missed.
  final int streak;

  factory LeaderboardPlayer.fromRow(Map<String, dynamic> row) => LeaderboardPlayer(
        id: row['person_id'] as String,
        fullName: row['full_name'] as String,
        photoPath: row['avatar_path'] as String?,
        stars: row['stars'] as int,
        levelsSolved: row['levels_solved'] as int,
        streak: row['streak'] as int,
      );
}

/// Game results on the server: the server decides what counts, so the leaderboard can be trusted.
class GamesRepository {
  GamesRepository(this._client);

  final SupabaseClient _client;

  /// Reports today's level as solved. The server counts one a day and ignores the rest.
  Future<void> recordLevel(String gameId, int stars) =>
      _client.rpc<void>('record_game_level', params: {'game': gameId, 'level_stars': stars});

  /// You and the people you follow, most stars across every game first (top 20).
  Future<List<LeaderboardPlayer>> leaderboard() async {
    final rows = await _client.rpc<List<dynamic>>('game_leaderboard');
    return [for (final row in rows) LeaderboardPlayer.fromRow(row as Map<String, dynamic>)];
  }
}
