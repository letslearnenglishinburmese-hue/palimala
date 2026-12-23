import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// Persists downloaded dataset JSON files in the app's support directory.
///
/// Android 12+ SharedPreferences uses BinaryXmlSerializer which fails to write
/// single string entries exceeding 65,535 UTF-8 bytes to disk. Storing large
/// dataset payloads as real files avoids that limit completely.
class DatasetFileCache {
  DatasetFileCache._();

  static const _folderName = 'pali_datasets';

  /// Optional override used by unit tests to point at a temporary directory.
  @visibleForTesting
  static Directory? testDirectoryOverride;

  static Future<Directory?> _resolveDir({bool create = false}) async {
    try {
      final base =
          testDirectoryOverride ?? await getApplicationSupportDirectory();
      final dir = Directory('${base.path}/$_folderName');
      if (create && !await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    } on MissingPluginException {
      // Unit tests without path_provider mocks fall back to SharedPreferences.
      return null;
    } on Object catch (error) {
      debugPrint('DatasetFileCache directory unavailable: $error');
      return null;
    }
  }

  static Future<String?> readDataset(String id) async {
    final dir = await _resolveDir();
    if (dir == null) return null;
    try {
      final file = File('${dir.path}/$id.json');
      if (!await file.exists()) return null;
      return await file.readAsString(encoding: utf8);
    } on Object catch (error) {
      debugPrint('DatasetFileCache read failed for "$id": $error');
      return null;
    }
  }

  static Future<bool> writeDataset(String id, String contents) async {
    final dir = await _resolveDir(create: true);
    if (dir == null) return false;
    try {
      final target = File('${dir.path}/$id.json');
      final tmp = File('${dir.path}/$id.json.tmp');
      await tmp.writeAsString(contents, encoding: utf8, flush: true);
      await tmp.rename(target.path);
      return true;
    } on Object catch (error) {
      debugPrint('DatasetFileCache write failed for "$id": $error');
      return false;
    }
  }

  static Future<void> deleteDataset(String id) async {
    final dir = await _resolveDir();
    if (dir == null) return;
    try {
      final file = File('${dir.path}/$id.json');
      if (await file.exists()) {
        await file.delete();
      }
    } on Object catch (error) {
      debugPrint('DatasetFileCache delete failed for "$id": $error');
    }
  }
}
