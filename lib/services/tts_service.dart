import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../pali_transliteration.dart';

// Global Text To Speech Service
//
// Pāḷi has no native TTS voice, but Kannada is phonetic and covers the
// same sounds (ā ī ū ṃ ṅ ñ ṇ ṭ ḍ ḷ ...), so we transliterate Pāḷi Roman
// into Kannada script and speak it with the Kannada ("kn-IN") voice.
// Example: "Buddhaṃ saraṇaṃ gacchāmi" -> "ಬುದ್ಧಂ ಸರಣಂ ಗಚ್ಛಾಮಿ".
class TtsService {
  static final FlutterTts _flutterTts = FlutterTts();
  static bool _isInit = false;
  static Future<void>? _initFuture;
  static double _speechRate = 0.45;
  static const _ratePrefKey = 'pali_pref_tts_rate';

  static final ValueNotifier<bool> isSpeaking = ValueNotifier<bool>(false);
  static final ValueNotifier<int> missingVoiceSignal = ValueNotifier<int>(0);
  static bool _missingVoicePromptedThisSession = false;
  static bool? _cachedVoiceAvailable;

  static double get currentRate => _speechRate;
  static double get speechRate => _speechRate;

  static Future<void> init() {
    if (_isInit) return Future.value();
    return _initFuture ??= _performInit();
  }

  static Future<void> _performInit() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _speechRate = prefs.getDouble(_ratePrefKey) ?? 0.45;

      _flutterTts.setStartHandler(() => isSpeaking.value = true);
      _flutterTts.setCompletionHandler(() => isSpeaking.value = false);
      _flutterTts.setCancelHandler(() => isSpeaking.value = false);
      _flutterTts.setErrorHandler((_) => isSpeaking.value = false);

      try {
        await _flutterTts.awaitSpeakCompletion(true);
      } catch (_) {}
      try {
        await _flutterTts.setLanguage("kn-IN"); // Kannada voice for Pali pronunciation
        await _flutterTts.setSpeechRate(_speechRate);
        await _flutterTts.setPitch(1.0);
      } catch (_) {}
      _isInit = true;
    } catch (_) {
      _initFuture = null;
    }
  }

  /// Checks whether the device has the Kannada ("kn-IN") TTS voice used
  /// for Pāḷi pronunciation. Only caches `true` so returning from installing
  /// the voice takes effect without restarting the app.
  static Future<bool> isVoiceAvailable() async {
    if (_cachedVoiceAvailable == true) return true;
    try {
      await init();
      final result = await _flutterTts.isLanguageAvailable("kn-IN");
      final available = result == true || result == 1;
      if (available) _cachedVoiceAvailable = true;
      return available;
    } catch (_) {
      return false;
    }
  }

  /// Sets audio playback speed (e.g. 0.3x for slow learning, 0.45x standard, 0.6x fast)
  static Future<void> setSpeechRate(double rate) async {
    await init();
    _speechRate = rate;
    await _flutterTts.setSpeechRate(_speechRate);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_ratePrefKey, rate);
  }

  static final RegExp _myanmarScriptRe = RegExp(r'[\u1000-\u109F]');
  static final RegExp _nonSpeechCharsRe = RegExp(
    r'[^\p{L}\p{M}\s.,?!;:\-–—()\[\]'"'"'"]',
    unicode: true,
  );

  /// Normalizes either Myanmar-script Pāḷi or Roman-script Pāḷi (or mixed)
  /// into clean Roman Pāḷi suitable for Kannada phonetic TTS.
  static String normalizeToSpokenRoman(String paliInput) {
    final trimmed = paliInput.trim();
    if (trimmed.isEmpty) return '';
    var roman = _myanmarScriptRe.hasMatch(trimmed)
        ? PaliTransliteration.myanmarToRoman(trimmed)
        : trimmed;
    roman = roman
        .replaceAll('ṁ', 'ṃ')
        .replaceAll('Ṁ', 'ṃ')
        .replaceAll('ŋ', 'ṅ')
        .replaceAll('Ŋ', 'ṅ')
        .replaceAll('။', '. ')
        .replaceAll('၊', ', ')
        .replaceAll(_nonSpeechCharsRe, ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return roman;
  }

  /// Speaks a Pāḷi line (Myanmar script or Roman script) by normalizing to
  /// Roman Pāḷi and converting to Kannada script for phonetic pronunciation.
  static Future<void> speakPali(String paliInput, {double? rate}) async {
    try {
      await init();
      final romanText = normalizeToSpokenRoman(paliInput);
      if (romanText.isEmpty) return;
      final kannadaText = paliRomanToKannada(romanText);
      if (kannadaText.isNotEmpty) {
        final available = await isVoiceAvailable();
        if (!available && !_missingVoicePromptedThisSession) {
          _missingVoicePromptedThisSession = true;
          missingVoiceSignal.value++;
        }
        await _flutterTts.stop();
        await _flutterTts.setLanguage("kn-IN");
        await _flutterTts.setSpeechRate(rate ?? _speechRate);
        isSpeaking.value = true;
        final res = await _flutterTts.speak(kannadaText);
        if (res == 0) isSpeaking.value = false;
      }
    } catch (_) {
      isSpeaking.value = false;
    }
  }

  /// Speaks a Pāḷi Roman line and awaits completion (when supported by platform).
  static Future<void> speakPaliAndWait(String paliRoman, {double? rate}) async {
    await speakPali(paliRoman, rate: rate);
    isSpeaking.value = false;
  }

  static Future<void> speak(String text) async {
    try {
      await init();
      if (text.isNotEmpty) {
        await _flutterTts.stop();
        isSpeaking.value = true;
        final res = await _flutterTts.speak(text);
        if (res == 0) isSpeaking.value = false;
      }
    } catch (_) {
      isSpeaking.value = false;
    }
  }

  static Future<void> stop() async {
    isSpeaking.value = false;
    try {
      await _flutterTts.stop();
    } catch (_) {}
  }
}
