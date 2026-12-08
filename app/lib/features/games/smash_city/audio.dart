import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Smash City's sound effects. Every failure is swallowed, so the game never breaks where audio is unavailable
/// (tests, or a browser that blocks sound until the first tap).
class Sfx {
  Sfx._();
  static final Sfx instance = Sfx._();

  static const _mutedKey = 'smash_city.muted';

  bool muted = false;
  final Map<String, AudioPlayer> _players = {};

  Future<void> init() async {
    try {
      muted = (await SharedPreferences.getInstance()).getBool(_mutedKey) ?? false;
    } catch (_) {}
  }

  Future<void> setMuted(bool value) async {
    muted = value;
    try {
      await (await SharedPreferences.getInstance()).setBool(_mutedKey, value);
    } catch (_) {}
  }

  Future<void> play(String name, {double volume = 1.0}) async {
    if (muted) return;
    try {
      var player = _players[name];
      if (player == null) {
        player = _players[name] = AudioPlayer();
        await player.setAsset('assets/sounds/smash_city/$name.wav');
      }
      await player.setVolume(volume);
      await player.seek(Duration.zero);
      await player.play();
    } catch (_) {}
  }
}
