import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter/foundation.dart';
import '../ui/language.dart';

class VoiceAlertService {
  static final VoiceAlertService _instance = VoiceAlertService._internal();
  factory VoiceAlertService() => _instance;
  VoiceAlertService._internal();

  final FlutterTts _tts = FlutterTts();
  bool _initialized = false;
  String _currentLang = '';

  Future<void> _init() async {
    final lang = languageNotifier.value == 'ur' ? 'ur' : 'en-IN';
    if (_initialized && _currentLang == lang) return;
    try {
      await _tts.setLanguage(lang);
      await _tts.setSpeechRate(0.42);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      _currentLang = lang;
      _initialized = true;
    } catch (e) {
      debugPrint('[VoiceAlert] TTS init failed: $e');
    }
  }

  Future<void> announceAccidentDetected() async {
    await _speak(S.get('voice_accidentDetected'));
  }

  Future<void> announceHelpDispatched() async {
    await _speak(S.get('voice_helpDispatched'));
  }

  Future<void> announceSOSSent() async {
    await _speak(S.get('voice_sosSent'));
  }

  Future<void> speakCustom(String text) async {
    await _speak(text);
  }

  Future<void> speakForCall(String text) async {
    try {
      await _init();
      await _tts.setSpeechRate(0.45);
      await _tts.setVolume(1.0);
      await _tts.awaitSpeakCompletion(true);
      await _tts.stop();
      await _tts.speak(text);
      await _tts.setSpeechRate(0.42);
      await _tts.awaitSpeakCompletion(false);
    } catch (e) {
      debugPrint('[VoiceAlert] TTS speakForCall failed (non-fatal): $e');
    }
  }

  Future<void> _speak(String text) async {
    try {
      await _init();
      await _tts.stop();
      await _tts.speak(text);
    } catch (e) {
      debugPrint('[VoiceAlert] TTS speak failed (non-fatal): $e');
    }
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
