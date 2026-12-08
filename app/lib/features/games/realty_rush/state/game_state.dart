import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../audio/sfx.dart';
import '../models/level_config.dart';

/// Persistent player progress: coins, stars, unlocked levels, the daily level and its streak.
///
/// One level a day: the next level opens at midnight after today's is solved.
class GameState extends ChangeNotifier {
  /// Names this game's own saved values (its streak), so each game in ProCap keeps a separate streak.
  static const gameId = 'realty_rush';

  GameState._(this._prefs) {
    coins = _prefs?.getInt('$gameId.coins') ?? 120;
    unlocked = _prefs?.getInt('$gameId.unlocked') ?? 1;
    _streak = _prefs?.getInt('$gameId.streak') ?? 0;
    lastSolvedDay = _prefs?.getString('$gameId.lastSolvedDay') ?? '';
    soundOn = _prefs?.getBool('$gameId.soundOn') ?? true;
    Sfx.enabled = soundOn;
    _stars = (_prefs?.getStringList('$gameId.stars') ?? []).map(int.parse).toList();
  }

  final SharedPreferences? _prefs;

  late int coins;
  late int unlocked;

  /// Days in a row the day's level was solved, as last saved; see [streak].
  late int _streak;

  /// The day ('y-m-d') the last level was solved.
  late String lastSolvedDay;

  late bool soundOn;
  late List<int> _stars;

  static Future<GameState> load() async {
    try {
      return GameState._(await SharedPreferences.getInstance());
    } catch (_) {
      return GameState._(null);
    }
  }

  /// In-memory instance for tests.
  factory GameState.memory() => GameState._(null);

  int starsFor(int level) => level - 1 < _stars.length ? _stars[level - 1] : 0;
  int get totalStars => _stars.fold(0, (a, b) => a + b);
  int get completedLevels => _stars.where((s) => s > 0).length;

  /// Sum of the sale value of every level completed.
  int get portfolioValue {
    var sum = 0;
    for (var i = 0; i < _stars.length; i++) {
      if (_stars[i] > 0) sum += LevelConfig.priceFor(i + 1);
    }
    return sum;
  }

  bool spend(int amount) {
    if (coins < amount) return false;
    coins -= amount;
    _save();
    notifyListeners();
    return true;
  }

  void earn(int amount) {
    coins += amount;
    _save();
    notifyListeners();
  }

  /// Today's level is solved: the game is locked until tomorrow.
  bool get solvedToday => lastSolvedDay == _key(_today());

  /// Days in a row the day's level was solved. A day missed resets it to 0. Boosts coin rewards.
  int get streak {
    final t = _today();
    final yesterday = _key(DateTime(t.year, t.month, t.day - 1));
    return solvedToday || lastSolvedDay == yesterday ? _streak : 0;
  }

  /// The level that opens next: today's if it is not solved yet, otherwise tomorrow's.
  int get nextLevel => unlocked;

  /// Told about each level that counts, so ProCap can report it to the server for the leaderboard.
  void Function(int stars)? onLevelSolved;

  /// Records today's level as solved. Only one level counts a day; a second call the same day does nothing.
  void completeLevel(int level, int stars) {
    if (solvedToday || level != unlocked) return;
    while (_stars.length < level) {
      _stars.add(0);
    }
    _stars[level - 1] = stars;
    unlocked = level + 1;
    _streak = streak + 1;
    lastSolvedDay = _key(_today());
    _save();
    notifyListeners();
    onLevelSolved?.call(stars);
  }

  /// Called when the clock passes midnight, so screens show the new day's level.
  void dayChanged() => notifyListeners();

  void setSound(bool on) {
    soundOn = on;
    Sfx.enabled = on;
    _save();
    notifyListeners();
  }

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  static String _key(DateTime d) => '${d.year}-${d.month}-${d.day}';

  void _save() {
    final p = _prefs;
    if (p == null) return;
    p.setInt('$gameId.coins', coins);
    p.setInt('$gameId.unlocked', unlocked);
    p.setInt('$gameId.streak', _streak);
    p.setString('$gameId.lastSolvedDay', lastSolvedDay);
    p.setBool('$gameId.soundOn', soundOn);
    p.setStringList('$gameId.stars', _stars.map((e) => '$e').toList());
  }
}

class GameScope extends InheritedNotifier<GameState> {
  const GameScope({super.key, required GameState state, required super.child})
      : super(notifier: state);

  static GameState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GameScope>()!.notifier!;
}
