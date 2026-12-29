import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Represents a user-created study folder (e.g., "For Exam", "Dhammapada").
class StudyFolder {
  final String id;
  final String name;
  final List<String> wordKeys;
  final int createdAtMs;

  const StudyFolder({
    required this.id,
    required this.name,
    required this.wordKeys,
    required this.createdAtMs,
  });

  StudyFolder copyWith({String? name, List<String>? wordKeys}) {
    return StudyFolder(
      id: id,
      name: name ?? this.name,
      wordKeys: wordKeys ?? this.wordKeys,
      createdAtMs: createdAtMs,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'wordKeys': wordKeys,
    'createdAtMs': createdAtMs,
  };

  factory StudyFolder.fromJson(Map<String, dynamic> json) {
    return StudyFolder(
      id: (json['id'] as String? ?? '').trim(),
      name: (json['name'] as String? ?? '').trim(),
      wordKeys: [
        for (final k in (json['wordKeys'] as List<dynamic>? ?? const []))
          k.toString(),
      ],
      createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Zero-cost local study vault persisted via SharedPreferences:
/// - Personal notes per Pāḷi word
/// - Custom study folders / word lists
/// - Recently viewed words
/// - Weak / missed words from quizzes & flashcards
class StudyVaultService {
  StudyVaultService._();

  static const _notesKey = 'pali_vault_word_notes_v1';
  static const _foldersKey = 'pali_vault_folders_v1';
  static const _recentKey = 'pali_vault_recent_words_v1';
  static const _weakKey = 'pali_vault_weak_words_v1';

  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static String normalizeKey(String paliRoman) =>
      paliRoman.trim().toLowerCase();

  // ── Personal Word Notes ────────────────────────────────────────────────────

  static Future<Map<String, String>> getAllNotes() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_notesKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      return {
        for (final entry in decoded.entries)
          entry.key.toString(): entry.value.toString(),
      };
    } on Object {
      return {};
    }
  }

  static Future<String> getNote(String paliRoman) async {
    final key = normalizeKey(paliRoman);
    if (key.isEmpty) return '';
    final notes = await getAllNotes();
    return notes[key] ?? '';
  }

  static Future<void> setNote(String paliRoman, String note) async {
    final key = normalizeKey(paliRoman);
    if (key.isEmpty) return;
    final notes = await getAllNotes();
    final trimmed = note.trim();
    if (trimmed.isEmpty) {
      notes.remove(key);
    } else {
      notes[key] = trimmed;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_notesKey, jsonEncode(notes));
    revision.value++;
  }

  // ── Custom Study Folders ───────────────────────────────────────────────────

  static Future<List<StudyFolder>> getFolders() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_foldersKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return [
        for (final item in decoded)
          if (item is Map<String, dynamic>)
            StudyFolder.fromJson(item)
          else if (item is Map)
            StudyFolder.fromJson(Map<String, dynamic>.from(item)),
      ].where((f) => f.id.isNotEmpty && f.name.isNotEmpty).toList();
    } on Object {
      return const [];
    }
  }

  static Future<void> _saveFolders(List<StudyFolder> folders) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _foldersKey,
      jsonEncode([for (final f in folders) f.toJson()]),
    );
    revision.value++;
  }

  static Future<StudyFolder> createFolder(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Folder name cannot be empty.');
    }
    final folders = (await getFolders()).toList();
    final created = StudyFolder(
      id: 'fld_${DateTime.now().microsecondsSinceEpoch}',
      name: trimmed,
      wordKeys: const [],
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    folders.insert(0, created);
    await _saveFolders(folders);
    return created;
  }

  static Future<void> renameFolder(String folderId, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    final folders = (await getFolders()).toList();
    final idx = folders.indexWhere((f) => f.id == folderId);
    if (idx == -1) return;
    folders[idx] = folders[idx].copyWith(name: trimmed);
    await _saveFolders(folders);
  }

  static Future<void> deleteFolder(String folderId) async {
    final folders = (await getFolders())
        .where((f) => f.id != folderId)
        .toList();
    await _saveFolders(folders);
  }

  /// Adds or removes [paliRoman] from [folderId]. Returns `true` if added.
  static Future<bool> toggleWordInFolder(
    String folderId,
    String paliRoman,
  ) async {
    final key = normalizeKey(paliRoman);
    if (key.isEmpty) return false;
    final folders = (await getFolders()).toList();
    final idx = folders.indexWhere((f) => f.id == folderId);
    if (idx == -1) return false;
    final nextKeys = List<String>.from(folders[idx].wordKeys);
    final added = !nextKeys.contains(key);
    if (added) {
      nextKeys.add(key);
    } else {
      nextKeys.remove(key);
    }
    folders[idx] = folders[idx].copyWith(wordKeys: nextKeys);
    await _saveFolders(folders);
    return added;
  }

  static Future<Set<String>> getFolderIdsForWord(String paliRoman) async {
    final key = normalizeKey(paliRoman);
    if (key.isEmpty) return const {};
    final folders = await getFolders();
    return {
      for (final f in folders)
        if (f.wordKeys.contains(key)) f.id,
    };
  }

  // ── Recently Viewed Words ──────────────────────────────────────────────────

  static Future<List<String>> getRecentlyViewed() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_recentKey) ?? const [];
  }

  static Future<void> recordRecentlyViewed(String paliRoman) async {
    final key = normalizeKey(paliRoman);
    if (key.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final list = (prefs.getStringList(_recentKey) ?? const []).toList();
    list.remove(key);
    list.insert(0, key);
    if (list.length > 40) list.removeRange(40, list.length);
    await prefs.setStringList(_recentKey, list);
    revision.value++;
  }

  // ── Weak / Missed Words ────────────────────────────────────────────────────

  static Future<List<String>> getWeakWords() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_weakKey) ?? const [];
  }

  static Future<void> recordWeakWord(String paliRoman) async {
    final key = normalizeKey(paliRoman);
    if (key.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final list = (prefs.getStringList(_weakKey) ?? const []).toList();
    list.remove(key);
    list.insert(0, key);
    if (list.length > 60) list.removeRange(60, list.length);
    await prefs.setStringList(_weakKey, list);
    revision.value++;
  }

  static Future<void> clearWeakWord(String paliRoman) async {
    final key = normalizeKey(paliRoman);
    if (key.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final list = (prefs.getStringList(_weakKey) ?? const []).toList();
    if (!list.remove(key)) return;
    await prefs.setStringList(_weakKey, list);
    revision.value++;
  }

  static Future<void> clearAllWeakWords() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_weakKey);
    revision.value++;
  }
}
