import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum Sfx { flip, tap, lock, correct, win }

/// Kısa ses efektleri + titreşim. Ses kapatılabilir; hata olursa sessiz geçer.
abstract final class Fx {
  static const _key = 'emukim.sound';
  static final ValueNotifier<bool> soundOn = ValueNotifier(true);
  static final Map<Sfx, AudioPlayer> _players = {};

  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      soundOn.value = prefs.getBool(_key) ?? true;
    } catch (_) {}
    try {
      // iOS "ambient": sessiz anahtarına uyar, kullanıcının çalan müziğini
      // kesmez, üstüne karışır.
      await AudioPlayer.global.setAudioContext(
        AudioContextConfig(respectSilence: true).build(),
      );
    } catch (_) {}
  }

  static Future<void> setSound(bool on) async {
    soundOn.value = on;
    try {
      (await SharedPreferences.getInstance()).setBool(_key, on);
    } catch (_) {}
  }

  static Future<void> play(Sfx s) async {
    switch (s) {
      case Sfx.tap:
        HapticFeedback.selectionClick();
      case Sfx.flip:
      case Sfx.lock:
        HapticFeedback.lightImpact();
      case Sfx.correct:
        HapticFeedback.mediumImpact();
      case Sfx.win:
        HapticFeedback.heavyImpact();
    }
    if (!soundOn.value) return;
    try {
      final p = _players.putIfAbsent(
        s,
        () => AudioPlayer()..setReleaseMode(ReleaseMode.stop),
      );
      await p.stop();
      await p.play(AssetSource('sounds/${s.name}.wav'), volume: 0.7);
    } catch (_) {
      // test ortamı veya ses servisi yok: sessiz geç
    }
  }
}
