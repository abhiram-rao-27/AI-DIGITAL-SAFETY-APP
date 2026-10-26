import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

class VoiceService {
  static final VoiceService _instance = VoiceService._internal();
  factory VoiceService() => _instance;

  final FlutterTts _flutterTts = FlutterTts();
  double _speechRate = 0.5;

  VoiceService._internal() {
    _initTts();
  }

  void _initTts() async {
    try {
      await _flutterTts.setLanguage('en');
      await _flutterTts.setSpeechRate(_speechRate);
      await _flutterTts.setPitch(1.0);
    } catch (e) {
      debugPrint('Error initializing TTS: $e');
    }
  }

  Future<void> speak(String text) async {
    try {
      if (text.isNotEmpty) {
        await _flutterTts.stop();
        await _flutterTts.speak(text);
      }
    } catch (e) {
      debugPrint('Error playing TTS: $e');
    }
  }

  Future<void> setLanguage(String languageCode) async {
    try {
      await _flutterTts.setLanguage(languageCode);
    } catch (e) {
      debugPrint('Error setting TTS language: $e');
    }
  }

  Future<void> setSpeechRate(double rate) async {
    try {
      _speechRate = rate;
      await _flutterTts.setSpeechRate(rate);
    } catch (e) {
      debugPrint('Error setting speech rate: $e');
    }
  }

  Future<void> stop() async {
    try {
      await _flutterTts.stop();
    } catch (e) {
      debugPrint('Error stopping TTS: $e');
    }
  }
}
