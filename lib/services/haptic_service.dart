import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Gentle, toggleable haptic feedback for key interactions (sticker send,
/// bookmark, quiz answers, flashcard flip, starring messages).
class HapticService {
  HapticService._();

  static const _prefKey = 'pali_haptics_enabled';
  static final ValueNotifier<bool> enabledNotifier = ValueNotifier<bool>(true);
  static bool _loaded = false;

  static Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      enabledNotifier.value = prefs.getBool(_prefKey) ?? true;
    } on Object {
      enabledNotifier.value = true;
    }
  }

  static Future<void> setEnabled(bool enabled) async {
    enabledNotifier.value = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, enabled);
    } on Object {
      // Ignore storage failures in ephemeral contexts.
    }
  }

  static void light() {
    if (!enabledNotifier.value || kIsWeb) return;
    HapticFeedback.lightImpact();
  }

  static void selection() {
    if (!enabledNotifier.value || kIsWeb) return;
    HapticFeedback.selectionClick();
  }

  static void success() {
    if (!enabledNotifier.value || kIsWeb) return;
    HapticFeedback.mediumImpact();
  }

  static void warning() {
    if (!enabledNotifier.value || kIsWeb) return;
    HapticFeedback.heavyImpact();
  }
}
