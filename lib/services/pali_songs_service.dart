import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/pali_song_models.dart';

/// Loads Pāḷi song manifests (bundled asset + remote GitHub refresh) and
/// caches Cloudflare R2 audio files locally for fast offline replay.
class PaliSongsService {
  PaliSongsService._();

  static const String _bundledManifestAsset = 'assets/pali_songs_manifest.json';
  static const String _remoteManifestUrl =
      'https://raw.githubusercontent.com/letslearnenglishinburmese-hue/palimala/main/assets/pali_songs_manifest.json';
  static const String _manifestCacheKey = 'pali_songs_manifest_cache_v1';
  static const String _favoritesKey = 'pali_songs_favorites_v1';
  static const String _audioCacheFolder = 'pali_songs_audio';

  static PaliSongsManifest? _memoryManifest;
  static bool _cacheDirUnavailable = false;

  /// Loads the manifest immediately from memory, SharedPreferences cache, or
  /// the bundled asset. When [refreshRemote] is true, fetches the latest
  /// manifest from GitHub so newly added songs appear without an app update.
  static Future<PaliSongsManifest> loadManifest({
    bool refreshRemote = false,
    http.Client? client,
  }) async {
    if (!refreshRemote && _memoryManifest != null) {
      return _memoryManifest!;
    }

    if (refreshRemote) {
      final remote = await _fetchRemoteManifest(client: client);
      if (remote != null) {
        _memoryManifest = remote;
        return remote;
      }
    }

    // Try cached remote manifest first (if newer than bundled)
    final bundled = await _loadBundledManifest();
    final cached = await _loadCachedManifest();
    if (cached != null &&
        cached.songs.isNotEmpty &&
        cached.version.compareTo(bundled.version) > 0) {
      _memoryManifest = cached;
      return cached;
    }

    _memoryManifest = bundled;
    return bundled;
  }

  static Future<PaliSongsManifest> _loadBundledManifest() async {
    final raw = await rootBundle.loadString(_bundledManifestAsset);
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return PaliSongsManifest.fromJson(decoded);
  }

  static Future<PaliSongsManifest?> _loadCachedManifest() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_manifestCacheKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return PaliSongsManifest.fromJson(decoded);
    } on Object {
      return null;
    }
  }

  static Future<PaliSongsManifest?> _fetchRemoteManifest({
    http.Client? client,
  }) async {
    final httpClient = client ?? http.Client();
    final shouldClose = client == null;
    try {
      final cacheBust = DateTime.now().millisecondsSinceEpoch;
      final uri = Uri.parse('$_remoteManifestUrl?t=$cacheBust');
      final response = await httpClient
          .get(uri, headers: const {'Cache-Control': 'no-cache'})
          .timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return null;
      final parsed = PaliSongsManifest.fromJson(decoded);
      if (parsed.songs.isEmpty) return null;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_manifestCacheKey, response.body);
      return parsed;
    } on Object catch (error) {
      debugPrint('PaliSongsService remote manifest refresh skipped: $error');
      return null;
    } finally {
      if (shouldClose) httpClient.close();
    }
  }

  // ── Local Audio Caching (Cloudflare R2 → Device Support Dir) ──────────────

  static Future<Directory?> _resolveAudioDir({bool create = false}) async {
    if (kIsWeb || _cacheDirUnavailable) return null;
    try {
      final base = await getApplicationSupportDirectory();
      final dir = Directory('${base.path}/$_audioCacheFolder');
      if (create && !await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    } on MissingPluginException {
      _cacheDirUnavailable = true;
      return null;
    } on Object catch (error) {
      debugPrint('PaliSongsService cache dir unavailable: $error');
      return null;
    }
  }

  static String _safeFileName(PaliSong song) {
    final sanitized = song.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return '$sanitized.m4a';
  }

  /// Returns the local cached file path if the song is downloaded on device.
  static Future<String?> getCachedAudioPath(PaliSong song) async {
    final dir = await _resolveAudioDir();
    if (dir == null) return null;
    final file = File('${dir.path}/${_safeFileName(song)}');
    if (await file.exists() && await file.length() > 0) {
      return file.path;
    }
    return null;
  }

  static Future<bool> isSongCached(PaliSong song) async {
    return (await getCachedAudioPath(song)) != null;
  }

  /// Downloads [song.audioUrl] from Cloudflare R2 to local cache, verifying
  /// SHA-256 when provided in the manifest.
  static Future<String> downloadSong(
    PaliSong song, {
    void Function(double progress)? onProgress,
    http.Client? client,
  }) async {
    if (kIsWeb) {
      return song.audioUrl;
    }
    final dir = await _resolveAudioDir(create: true);
    if (dir == null) {
      throw StateError('Local storage is unavailable on this device.');
    }

    final httpClient = client ?? http.Client();
    final shouldClose = client == null;
    final target = File('${dir.path}/${_safeFileName(song)}');
    final tmp = File('${target.path}.tmp');

    try {
      final request = http.Request('GET', Uri.parse(song.audioUrl));
      final streamed = await httpClient
          .send(request)
          .timeout(const Duration(seconds: 25));
      if (streamed.statusCode != 200) {
        throw HttpException(
          'Audio download failed (HTTP ${streamed.statusCode})',
          uri: Uri.parse(song.audioUrl),
        );
      }

      final totalBytes = streamed.contentLength ?? song.audioBytes ?? 0;
      final sink = tmp.openWrite();
      final bytesBuilder = BytesBuilder(copy: false);
      var received = 0;

      await for (final chunk in streamed.stream) {
        sink.add(chunk);
        if (song.audioSha256 != null && song.audioSha256!.isNotEmpty) {
          bytesBuilder.add(chunk);
        }
        received += chunk.length;
        if (totalBytes > 0 && onProgress != null) {
          onProgress((received / totalBytes).clamp(0.0, 1.0));
        }
      }

      await sink.flush();
      await sink.close();

      if (song.audioSha256 != null && song.audioSha256!.isNotEmpty) {
        final actual = sha256.convert(bytesBuilder.takeBytes()).toString();
        if (actual != song.audioSha256) {
          // Audio on R2 may have been updated after the manifest was cached.
          // Refresh the manifest once and re-check against the latest hash.
          var matchesLatest = false;
          final latest = await loadManifest(refreshRemote: true);
          for (final s in latest.songs) {
            if (s.id == song.id && s.audioSha256 == actual) {
              matchesLatest = true;
              break;
            }
          }
          if (!matchesLatest) {
            if (await tmp.exists()) await tmp.delete();
            throw StateError('Downloaded audio failed integrity verification.');
          }
        }
      }

      if (await target.exists()) await target.delete();
      await tmp.rename(target.path);
      onProgress?.call(1.0);
      return target.path;
    } catch (_) {
      if (await tmp.exists()) {
        try {
          await tmp.delete();
        } on Object {
          // Ignore cleanup errors.
        }
      }
      rethrow;
    } finally {
      if (shouldClose) httpClient.close();
    }
  }

  static Future<void> deleteCachedSong(PaliSong song) async {
    final dir = await _resolveAudioDir();
    if (dir == null) return;
    final file = File('${dir.path}/${_safeFileName(song)}');
    if (await file.exists()) {
      await file.delete();
    }
  }

  // ── Favorite Songs Persistence ─────────────────────────────────────────────

  static Future<Set<String>> getFavoriteSongIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_favoritesKey);
      if (list == null) return <String>{};
      return list.toSet();
    } on Object {
      return <String>{};
    }
  }

  static Future<bool> toggleFavoriteSong(String songId) async {
    final prefs = await SharedPreferences.getInstance();
    final current = (prefs.getStringList(_favoritesKey) ?? const <String>[])
        .toSet();
    final added = !current.contains(songId);
    if (added) {
      current.add(songId);
    } else {
      current.remove(songId);
    }
    await prefs.setStringList(_favoritesKey, current.toList());
    return added;
  }
}
