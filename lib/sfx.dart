/// Звуки игры. Пока не вызван [Sfx.init] (например, в тестах), молчит.
library;

import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Sfx {
  Sfx._();

  static const _key = 'sound_on';
  static final Map<String, AudioPlayer> _players = {};
  static SharedPreferences? _prefs;
  static final on = ValueNotifier(true);

  static Future<void> init(SharedPreferences prefs) async {
    _prefs = prefs;
    on.value = prefs.getBool(_key) ?? true;
    await _safe(
      () => AudioPlayer.global.setAudioContext(
        AudioContextConfig(
          focus: AudioContextConfigFocus.mixWithOthers,
        ).build(),
      ),
    );
  }

  static void toggle() {
    on.value = !on.value;
    _prefs?.setBool(_key, on.value);
  }

  static void play(String name, {int delayMs = 0}) {
    if (_prefs == null || !on.value) return;
    if (delayMs > 0) {
      Timer(Duration(milliseconds: delayMs), () => play(name));
      return;
    }
    unawaited(
      _safe(() async {
        var p = _players[name];
        if (p == null) {
          p = _players[name] = AudioPlayer();
          // держим звук загруженным, чтобы частые нажатия не запаздывали
          await p.setReleaseMode(ReleaseMode.stop);
        }
        await p.stop();
        await p.play(AssetSource('sounds/$name.wav'));
      }),
    );
  }

  /// Без звука играть можно, поэтому ошибка плеера игру не роняет.
  static Future<void> _safe(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      debugPrint('sound failed: $e');
    }
  }
}
