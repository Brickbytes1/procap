import 'package:just_audio/just_audio.dart';

enum Sound { tap, select, swap, snap, win, timeUp, coin, hint, tick, start, powerUp }

/// Fire-and-forget sound effects. Never throws: if audio is unavailable
/// (tests, unsupported platform, autoplay rules) the game just stays silent.
class Sfx {
  Sfx._();

  static bool enabled = true;

  static const Map<Sound, String> _files = {
    Sound.tap: 'tap.wav',
    Sound.select: 'select.wav',
    Sound.swap: 'swap.wav',
    Sound.snap: 'snap.wav',
    Sound.win: 'win.wav',
    Sound.timeUp: 'timeup.wav',
    Sound.coin: 'coin.wav',
    Sound.hint: 'hint.wav',
    Sound.tick: 'tick.wav',
    Sound.start: 'start.wav',
    Sound.powerUp: 'powerup.wav',
  };

  static const Map<Sound, double> _volume = {
    Sound.tap: 0.6,
    Sound.tick: 0.5,
    Sound.swap: 0.7,
  };

  static final Map<Sound, AudioPlayer> _players = {};

  static Future<void> play(Sound sound) async {
    if (!enabled) return;
    try {
      var player = _players[sound];
      if (player == null) {
        player = AudioPlayer();
        _players[sound] = player;
        await player.setAsset('assets/sounds/realty_rush/${_files[sound]}');
        await player.setVolume(_volume[sound] ?? 1.0);
      }
      await player.seek(Duration.zero);
      await player.play();
    } catch (_) {
      // audio is a nice-to-have – ignore any failure
    }
  }
}
