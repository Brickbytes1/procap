import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A player's progress in one game, saved on this phone: one level a day, a streak of days in a row, and levels
/// that never run out. Used by Tower Sort and Smash City.
class DailyProgress extends ChangeNotifier {
  DailyProgress._(this.gameId, this._prefs)
      : level = _prefs?.getInt('$gameId.level') ?? 1,
        _streak = _prefs?.getInt('$gameId.streak') ?? 0,
        lastSolvedDay = _prefs?.getString('$gameId.lastSolvedDay') ?? '';

  /// Names the game's saved values and its results on the server.
  final String gameId;

  final SharedPreferences? _prefs;

  /// The level that opens next: today's if it is not solved yet, otherwise tomorrow's.
  int level;
  int _streak;

  /// The day (y-m-d) the last level was solved.
  String lastSolvedDay;

  /// Told about each level that counts, so ProCap can report it to the server for the leaderboard.
  void Function(int stars)? onLevelSolved;

  static Future<DailyProgress> load(String gameId) async {
    try {
      return DailyProgress._(gameId, await SharedPreferences.getInstance());
    } catch (_) {
      return DailyProgress._(gameId, null);
    }
  }

  /// In-memory progress, for tests.
  factory DailyProgress.memory(String gameId) => DailyProgress._(gameId, null);

  bool get solvedToday => lastSolvedDay == _key(_today());

  /// Days in a row the day's level was solved; a missed day resets it to 0.
  int get streak {
    final t = _today();
    return solvedToday || lastSolvedDay == _key(DateTime(t.year, t.month, t.day - 1)) ? _streak : 0;
  }

  /// Records today's level as solved. Only one level counts a day; a second call the same day does nothing.
  void completeLevel(int stars) {
    if (solvedToday) return;
    level++;
    _streak = streak + 1;
    lastSolvedDay = _key(_today());
    _prefs
      ?..setInt('$gameId.level', level)
      ..setInt('$gameId.streak', _streak)
      ..setString('$gameId.lastSolvedDay', lastSolvedDay);
    notifyListeners();
    onLevelSolved?.call(stars);
  }

  /// Called when the clock passes midnight, so screens show the new day's level.
  void dayChanged() => notifyListeners();

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  static String _key(DateTime d) => '${d.year}-${d.month}-${d.day}';
}
