import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tests have no audio plugin; answer its calls with nothing so the game's sound effects stay silent instead of
/// failing the test.
void silenceAudio() {
  TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel('com.ryanheise.just_audio.methods'), (_) async => <String, Object?>{});
}
