import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../audio/sfx.dart';
import '../models/level_config.dart';
import '../painters/jigsaw.dart';

enum GameStatus { ready, playing, paused, won, timeUp }

/// Runs one attempt at a level: shuffle, swaps, countdown, win/lose.
class PuzzleController extends ChangeNotifier {
  PuzzleController(this.config) {
    _shuffle();
    timeLeft = ValueNotifier(config.seconds.toDouble());
    _total = config.seconds.toDouble();
  }

  final LevelConfig config;

  /// Interlocking piece outlines for this level (fixed per level).
  late final JigsawShape shape =
      JigsawShape(config.cols, config.rows, config.level * 7919 + 13);

  /// slots[i] is the id of the tile currently sitting in slot i.
  /// A tile's id equals the slot it belongs in, so solved == identity.
  late List<int> slots;
  late final ValueNotifier<double> timeLeft;
  late double _total;

  GameStatus status = GameStatus.ready;
  int? selected;
  int moves = 0;
  int extensionsUsed = 0;
  int hintsUsed = 0;
  bool timedOut = false;

  Timer? _timer;
  DateTime? _last;
  GameStatus _resumeTo = GameStatus.playing;

  double get totalTime => _total;
  double get fraction => (timeLeft.value / _total).clamp(0.0, 1.0);
  int get correctCount {
    var n = 0;
    for (var i = 0; i < slots.length; i++) {
      if (slots[i] == i) n++;
    }
    return n;
  }

  bool isCorrect(int slot) => slots[slot] == slot;
  bool get isSolved => correctCount == slots.length;

  void _shuffle() {
    final rng = math.Random();
    slots = List.generate(config.cells, (i) => i);
    do {
      slots.shuffle(rng);
    } while (isSolved);
    selected = null;
    moves = 0;
  }

  void start() {
    if (status != GameStatus.ready) return;
    status = GameStatus.playing;
    Sfx.play(Sound.start);
    _startTimer();
    notifyListeners();
  }

  void retry() {
    _timer?.cancel();
    _shuffle();
    _total = config.seconds.toDouble();
    timeLeft.value = _total;
    extensionsUsed = 0;
    hintsUsed = 0;
    status = GameStatus.playing;
    _startTimer();
    notifyListeners();
  }

  void _startTimer() {
    _timer?.cancel();
    _last = DateTime.now();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
  }

  void _tick() {
    if (status != GameStatus.playing) return;
    final now = DateTime.now();
    final dt = now.difference(_last!).inMilliseconds / 1000.0;
    _last = now;
    final before = timeLeft.value;
    final after = before - dt;
    if (after <= 0) {
      timeLeft.value = 0;
      _timer?.cancel();
      status = GameStatus.timeUp;
      timedOut = true;
      Sfx.play(Sound.timeUp);
      HapticFeedback.heavyImpact();
      notifyListeners();
      return;
    }
    // heartbeat in the final five seconds
    if (before.ceil() != after.ceil() && after <= 5) {
      HapticFeedback.selectionClick();
      Sfx.play(Sound.tick);
    }
    timeLeft.value = after;
  }

  void pause() {
    if (status != GameStatus.playing) return;
    _resumeTo = GameStatus.playing;
    status = GameStatus.paused;
    _timer?.cancel();
    notifyListeners();
  }

  void resume() {
    if (status != GameStatus.paused) return;
    status = _resumeTo;
    _startTimer();
    notifyListeners();
  }

  /// Adds time after the clock ran out (or any time while playing).
  void addTime(int seconds) {
    extensionsUsed++;
    Sfx.play(Sound.powerUp);
    timeLeft.value += seconds;
    _total = math.max(_total, timeLeft.value);
    if (status == GameStatus.timeUp) {
      status = GameStatus.playing;
      _startTimer();
    }
    notifyListeners();
  }

  // ── interaction ──
  void tap(int slot) {
    if (status != GameStatus.playing) return;
    if (isCorrect(slot)) return; // locked in, like a real finished piece
    final s = selected;
    if (s == null) {
      selected = slot;
      HapticFeedback.selectionClick();
      Sfx.play(Sound.select);
    } else if (s == slot) {
      selected = null;
    } else {
      swap(s, slot);
      return;
    }
    notifyListeners();
  }

  void clearSelection() {
    if (selected == null) return;
    selected = null;
    notifyListeners();
  }

  void swap(int a, int b) {
    if (status != GameStatus.playing || a == b) return;
    if (isCorrect(a) || isCorrect(b)) return; // locked pieces can't move
    final before = correctCount;
    final t = slots[a];
    slots[a] = slots[b];
    slots[b] = t;
    selected = null;
    moves++;
    if (isSolved) {
      _win();
      return;
    }
    if (correctCount > before) {
      HapticFeedback.mediumImpact();
      Sfx.play(Sound.snap);
    } else {
      HapticFeedback.lightImpact();
      Sfx.play(Sound.swap);
    }
    notifyListeners();
  }

  /// Places one wrong tile into its correct slot. Returns false if nothing to do.
  bool useHint() {
    if (status != GameStatus.playing) return false;
    for (var i = 0; i < slots.length; i++) {
      if (slots[i] != i) {
        final from = slots.indexOf(i);
        hintsUsed++;
        Sfx.play(Sound.hint);
        swap(from, i);
        return true;
      }
    }
    return false;
  }

  void _win() {
    _timer?.cancel();
    status = GameStatus.won;
    Sfx.play(Sound.snap);
    Future<void>.delayed(const Duration(milliseconds: 350), () => Sfx.play(Sound.win));
    HapticFeedback.heavyImpact();
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    timeLeft.dispose();
    super.dispose();
  }
}
