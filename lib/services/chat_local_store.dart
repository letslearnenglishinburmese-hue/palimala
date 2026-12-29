import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A locally saved/starred chat message that stays available even after the
/// server's 15-day retention policy removes old messages.
class StarredChatMessage {
  final String messageId;
  final String roomId;
  final String senderName;
  final String text;
  final int createdAtMs;
  final int starredAtMs;

  const StarredChatMessage({
    required this.messageId,
    required this.roomId,
    required this.senderName,
    required this.text,
    required this.createdAtMs,
    required this.starredAtMs,
  });

  Map<String, dynamic> toJson() => {
    'messageId': messageId,
    'roomId': roomId,
    'senderName': senderName,
    'text': text,
    'createdAtMs': createdAtMs,
    'starredAtMs': starredAtMs,
  };

  factory StarredChatMessage.fromJson(Map<String, dynamic> json) {
    return StarredChatMessage(
      messageId: (json['messageId'] as String? ?? '').trim(),
      roomId: (json['roomId'] as String? ?? '').trim(),
      senderName: (json['senderName'] as String? ?? 'Pāḷi Learner').trim(),
      text: (json['text'] as String? ?? '').trim(),
      createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
      starredAtMs: (json['starredAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Configurable Do Not Disturb / Quiet Hours window (e.g. 22:00 to 05:00).
class QuietHoursConfig {
  final bool enabled;
  final int startHour;
  final int startMinute;
  final int endHour;
  final int endMinute;

  const QuietHoursConfig({
    this.enabled = false,
    this.startHour = 22,
    this.startMinute = 0,
    this.endHour = 5,
    this.endMinute = 0,
  });

  bool isQuietAt(DateTime time) {
    if (!enabled) return false;
    final current = time.hour * 60 + time.minute;
    final start = startHour * 60 + startMinute;
    final end = endHour * 60 + endMinute;
    if (start == end) return false;
    if (start < end) {
      return current >= start && current < end;
    }
    // Overnight window (e.g. 22:00 – 05:00).
    return current >= start || current < end;
  }

  String formatWindow() {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(startHour)}:${two(startMinute)} – ${two(endHour)}:${two(endMinute)}';
  }

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'startHour': startHour,
    'startMinute': startMinute,
    'endHour': endHour,
    'endMinute': endMinute,
  };

  factory QuietHoursConfig.fromJson(Map<String, dynamic> json) {
    return QuietHoursConfig(
      enabled: (json['enabled'] as bool?) ?? false,
      startHour: ((json['startHour'] as num?)?.toInt() ?? 22).clamp(0, 23),
      startMinute: ((json['startMinute'] as num?)?.toInt() ?? 0).clamp(0, 59),
      endHour: ((json['endHour'] as num?)?.toInt() ?? 5).clamp(0, 23),
      endMinute: ((json['endMinute'] as num?)?.toInt() ?? 0).clamp(0, 59),
    );
  }
}

/// Zero-cost local store for Starred messages, unsent Draft auto-save,
/// Quiet Hours DND schedule, and Lesson Reading Paper theme.
class ChatLocalStore {
  ChatLocalStore._();

  static const _starredKey = 'pali_chat_starred_messages_v1';
  static const _draftPrefix = 'pali_chat_draft_v1_';
  static const _quietHoursKey = 'pali_quiet_hours_v1';
  static const _readingPaperKey = 'pali_reading_paper_theme_v1';
  static const _readingFontScaleKey = 'pali_reading_font_scale_v1';

  static final ValueNotifier<int> starredRevision = ValueNotifier<int>(0);
  static final ValueNotifier<String> readingPaperNotifier =
      ValueNotifier<String>('default'); // 'default' | 'sepia' | 'night'
  static final ValueNotifier<double> readingFontScaleNotifier =
      ValueNotifier<double>(1.0);

  // ── Starred / Saved Messages ───────────────────────────────────────────────

  static Future<List<StarredChatMessage>> getStarredMessages() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_starredKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return [
        for (final item in decoded)
          if (item is Map<String, dynamic>)
            StarredChatMessage.fromJson(item)
          else if (item is Map)
            StarredChatMessage.fromJson(Map<String, dynamic>.from(item)),
      ].where((m) => m.messageId.isNotEmpty).toList();
    } on Object {
      return const [];
    }
  }

  static Future<Set<String>> getStarredIds() async {
    final all = await getStarredMessages();
    return {for (final m in all) m.messageId};
  }

  /// Toggles star state for a message. Returns `true` if now starred.
  static Future<bool> toggleStarMessage(StarredChatMessage msg) async {
    final list = (await getStarredMessages()).toList();
    final existingIdx = list.indexWhere((m) => m.messageId == msg.messageId);
    final nowStarred = existingIdx == -1;
    if (nowStarred) {
      list.insert(0, msg);
      if (list.length > 200) list.removeRange(200, list.length);
    } else {
      list.removeAt(existingIdx);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _starredKey,
      jsonEncode([for (final m in list) m.toJson()]),
    );
    starredRevision.value++;
    return nowStarred;
  }

  static Future<void> removeStarredById(String messageId) async {
    final list = (await getStarredMessages())
        .where((m) => m.messageId != messageId)
        .toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _starredKey,
      jsonEncode([for (final m in list) m.toJson()]),
    );
    starredRevision.value++;
  }

  // ── Draft Auto-Save ────────────────────────────────────────────────────────

  static Future<void> saveDraft(String roomKey, String text) async {
    if (roomKey.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    if (text.trim().isEmpty) {
      await prefs.remove('$_draftPrefix$roomKey');
    } else {
      await prefs.setString('$_draftPrefix$roomKey', text);
    }
  }

  static Future<String> loadDraft(String roomKey) async {
    if (roomKey.isEmpty) return '';
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('$_draftPrefix$roomKey') ?? '';
  }

  static Future<void> clearDraft(String roomKey) async {
    if (roomKey.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_draftPrefix$roomKey');
  }

  // ── Quiet Hours / DND ──────────────────────────────────────────────────────

  static Future<QuietHoursConfig> getQuietHours() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_quietHoursKey);
    if (raw == null || raw.isEmpty) return const QuietHoursConfig();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return QuietHoursConfig.fromJson(decoded);
      }
      if (decoded is Map) {
        return QuietHoursConfig.fromJson(Map<String, dynamic>.from(decoded));
      }
    } on Object {
      // Fallback to default disabled config.
    }
    return const QuietHoursConfig();
  }

  static Future<void> setQuietHours(QuietHoursConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_quietHoursKey, jsonEncode(config.toJson()));
  }

  // ── Reading Paper Theme & Font Size ────────────────────────────────────────

  static Future<void> loadReadingPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    readingPaperNotifier.value =
        prefs.getString(_readingPaperKey) ?? 'default';
    readingFontScaleNotifier.value =
        (prefs.getDouble(_readingFontScaleKey) ?? 1.0).clamp(0.85, 1.45);
  }

  static Future<void> setReadingPaper(String paper) async {
    readingPaperNotifier.value = paper;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_readingPaperKey, paper);
  }

  static Future<void> setReadingFontScale(double scale) async {
    final clamped = scale.clamp(0.85, 1.45);
    readingFontScaleNotifier.value = clamped;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_readingFontScaleKey, clamped);
  }
}
