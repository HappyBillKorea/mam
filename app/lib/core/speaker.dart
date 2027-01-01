import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 화면의 글을 천천히 읽어 준다.
class Speaker {
  new(this._prefs);

  final SharedPreferences _prefs;
  final FlutterTts _tts = FlutterTts();
  bool _ready = false;

  bool get on => _prefs.getBool('voice') ?? true;

  Future<void> toggle() async {
    await _prefs.setBool('voice', !on);
    if (!on) await stop();
  }

  /// [force]는 사용자가 '읽어 주기'를 직접 눌렀을 때.
  Future<void> say(String text, {bool force = false}) async {
    if (!on && !force) return;
    try {
      if (!_ready) {
        await _tts.setLanguage('ko-KR');
        await _tts.setSpeechRate(0.42);
        _ready = true;
      }
      await _tts.stop();
      await _tts.speak(text);
    } on Object {
      // 음성 기능이 없는 기기에서도 화면은 그대로 쓸 수 있어야 한다.
    }
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } on Object {
      // 위와 같다.
    }
  }
}
