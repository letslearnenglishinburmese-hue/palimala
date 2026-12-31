import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/pali_podcast_models.dart';

/// Loads Pāḷi Podcast manifests (bundled asset + remote GitHub refresh),
/// caches Cloudflare R2 audio files locally for fast offline replay, and
/// persists user display preferences & completed episode progress.
class PaliPodcastsService {
  PaliPodcastsService._();

  static const String _bundledManifestAsset =
      'assets/pali_podcasts_manifest.json';
  static const String _remoteManifestUrl =
      'https://raw.githubusercontent.com/letslearnenglishinburmese-hue/palimala/main/assets/pali_podcasts_manifest.json';
  static const String _manifestCacheKey = 'pali_podcasts_manifest_cache_v1';
  static const String _completedEpisodesKey = 'pali_podcasts_completed_v1';
  static const String _scriptModeKey = 'pali_podcasts_script_mode_v1';
  static const String _translationModeKey = 'pali_podcasts_trans_mode_v1';
  static const String _fontScaleKey = 'pali_podcasts_font_scale_v1';
  static const String _positionsKey = 'pali_podcasts_positions_v1';
  static const String _audioCacheFolder = 'pali_podcasts_audio';

  static PaliPodcastsManifest? _memoryManifest;
  static bool _cacheDirUnavailable = false;

  /// Clears in-memory manifest cache (useful in tests).
  @visibleForTesting
  static void resetMemoryCache() {
    _memoryManifest = null;
  }

  /// Loads the manifest immediately from memory, SharedPreferences cache, or
  /// the bundled asset. When [refreshRemote] is true, fetches the latest
  /// manifest from GitHub so newly added episodes appear without an app update.
  static Future<PaliPodcastsManifest> loadManifest({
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

    final bundled = await _loadBundledManifest();
    final cached = await _loadCachedManifest();
    if (cached != null &&
        cached.episodes.isNotEmpty &&
        cached.version.compareTo(bundled.version) > 0) {
      _memoryManifest = cached;
      return cached;
    }

    _memoryManifest = bundled;
    return bundled;
  }

  static Future<PaliPodcastsManifest> _loadBundledManifest() async {
    final raw = await rootBundle.loadString(_bundledManifestAsset);
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return PaliPodcastsManifest.fromJson(decoded);
  }

  static Future<PaliPodcastsManifest?> _loadCachedManifest() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_manifestCacheKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return PaliPodcastsManifest.fromJson(decoded);
    } on Object {
      return null;
    }
  }

  static Future<PaliPodcastsManifest?> _fetchRemoteManifest({
    http.Client? client,
  }) async {
    final httpClient = client ?? http.Client();
    final shouldClose = client == null;
    try {
      final response = await httpClient
          .get(Uri.parse(_remoteManifestUrl))
          .timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return null;
      final parsed = PaliPodcastsManifest.fromJson(decoded);
      if (parsed.episodes.isEmpty) return null;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_manifestCacheKey, response.body);
      return parsed;
    } on Object catch (error) {
      debugPrint('PaliPodcastsService remote manifest refresh skipped: $error');
      return null;
    } finally {
      if (shouldClose) httpClient.close();
    }
  }

  // ── Display Preferences & Listening Progress ──────────────────────────────

  static Future<PodcastDisplayPrefs> loadDisplayPrefs({
    required bool defaultMyanmar,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final scriptRaw = prefs.getString(_scriptModeKey);
      final transRaw = prefs.getString(_translationModeKey);
      final fontScale = (prefs.getDouble(_fontScaleKey) ?? 1.0).clamp(0.85, 1.4);

      final scriptMode = PodcastScriptMode.values.firstWhere(
        (m) => m.name == scriptRaw,
        orElse: () => PodcastScriptMode.both,
      );
      final translationMode = PodcastTranslationMode.values.firstWhere(
        (m) => m.name == transRaw,
        orElse: () => defaultMyanmar
            ? PodcastTranslationMode.mm
            : PodcastTranslationMode.en,
      );
      return PodcastDisplayPrefs(
        scriptMode: scriptMode,
        translationMode: translationMode,
        fontScale: fontScale,
      );
    } on Object {
      return PodcastDisplayPrefs(
        scriptMode: PodcastScriptMode.both,
        translationMode: defaultMyanmar
            ? PodcastTranslationMode.mm
            : PodcastTranslationMode.en,
      );
    }
  }

  static Future<void> saveDisplayPrefs(PodcastDisplayPrefs displayPrefs) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_scriptModeKey, displayPrefs.scriptMode.name);
      await prefs.setString(
        _translationModeKey,
        displayPrefs.translationMode.name,
      );
      await prefs.setDouble(_fontScaleKey, displayPrefs.fontScale);
    } on Object {
      // Ignore persistence errors.
    }
  }

  static Future<Set<String>> loadCompletedEpisodeIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_completedEpisodesKey) ?? const [];
      return list.toSet();
    } on Object {
      return <String>{};
    }
  }

  static Future<void> markEpisodeCompleted(String episodeId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final current =
          (prefs.getStringList(_completedEpisodesKey) ?? const []).toSet();
      if (current.add(episodeId)) {
        await prefs.setStringList(_completedEpisodesKey, current.toList());
      }
    } on Object {
      // Ignore persistence errors.
    }
  }

  static Future<int> loadSavedPositionMs(String episodeId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_positionsKey);
      if (raw == null || raw.isEmpty) return 0;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return 0;
      final val = decoded[episodeId];
      return val is num ? val.toInt() : 0;
    } on Object {
      return 0;
    }
  }

  static Future<void> savePositionMs(String episodeId, int positionMs) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_positionsKey);
      final map = <String, int>{};
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          decoded.forEach((k, v) {
            if (k is String && v is num) map[k] = v.toInt();
          });
        }
      }
      if (positionMs <= 0) {
        map.remove(episodeId);
      } else {
        map[episodeId] = positionMs;
      }
      await prefs.setString(_positionsKey, jsonEncode(map));
    } on Object {
      // Ignore persistence errors.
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
      debugPrint('PaliPodcastsService cache dir unavailable: $error');
      return null;
    }
  }

  static String _safeFilePrefix(PaliPodcastEpisode episode) {
    return episode.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
  }

  static String _safeFileName(PaliPodcastEpisode episode) {
    final prefix = _safeFilePrefix(episode);
    final sha = (episode.audioSha256 ?? '').trim();
    if (sha.length >= 8) {
      return '${prefix}_${sha.substring(0, 8)}.m4a';
    }
    return '$prefix.m4a';
  }

  /// Returns the local cached file path if the episode is downloaded on device.
  static Future<String?> getCachedAudioPath(PaliPodcastEpisode episode) async {
    if (!episode.hasAudio) return null;
    final dir = await _resolveAudioDir();
    if (dir == null) return null;
    final file = File('${dir.path}/${_safeFileName(episode)}');
    if (await file.exists() && await file.length() > 0) {
      return file.path;
    }
    return null;
  }

  static Future<bool> isEpisodeCached(PaliPodcastEpisode episode) async {
    return (await getCachedAudioPath(episode)) != null;
  }

  /// Downloads [episode.audioUrl] from Cloudflare R2 to local cache, verifying
  /// SHA-256 when provided in the manifest.
  static Future<String> downloadEpisode(
    PaliPodcastEpisode episode, {
    void Function(double progress)? onProgress,
    http.Client? client,
  }) async {
    if (!episode.hasAudio) {
      throw StateError('Audio is not yet available for this episode.');
    }
    if (kIsWeb) {
      return episode.audioUrl;
    }
    final dir = await _resolveAudioDir(create: true);
    if (dir == null) {
      throw StateError('Local storage is unavailable on this device.');
    }

    final httpClient = client ?? http.Client();
    final shouldClose = client == null;
    final target = File('${dir.path}/${_safeFileName(episode)}');
    final tmp = File('${target.path}.tmp');

    try {
      final request = http.Request('GET', Uri.parse(episode.audioUrl));
      final streamed = await httpClient
          .send(request)
          .timeout(const Duration(seconds: 30));
      if (streamed.statusCode != 200) {
        throw HttpException(
          'Audio download failed (HTTP ${streamed.statusCode})',
          uri: Uri.parse(episode.audioUrl),
        );
      }

      final totalBytes = streamed.contentLength ?? episode.audioBytes ?? 0;
      final sink = tmp.openWrite();
      final bytesBuilder = BytesBuilder(copy: false);
      var received = 0;

      await for (final chunk in streamed.stream) {
        sink.add(chunk);
        if (episode.audioSha256 != null && episode.audioSha256!.isNotEmpty) {
          bytesBuilder.add(chunk);
        }
        received += chunk.length;
        if (totalBytes > 0 && onProgress != null) {
          onProgress((received / totalBytes).clamp(0.0, 1.0));
        }
      }

      await sink.flush();
      await sink.close();

      if (episode.audioSha256 != null && episode.audioSha256!.isNotEmpty) {
        final actual = sha256.convert(bytesBuilder.takeBytes()).toString();
        if (actual != episode.audioSha256) {
          if (await tmp.exists()) await tmp.delete();
          throw StateError('Downloaded audio failed integrity verification.');
        }
      }

      if (await target.exists()) await target.delete();
      await tmp.rename(target.path);
      // Clean up older cached versions for this episode id when SHA changed.
      final prefix = _safeFilePrefix(episode);
      try {
        await for (final entity in dir.list()) {
          if (entity is File && entity.path != target.path) {
            final name = entity.uri.pathSegments.last;
            if (name == '$prefix.m4a' || name.startsWith('${prefix}_')) {
              await entity.delete();
            }
          }
        }
      } on Object {
        // Ignore cleanup errors.
      }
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

  static Future<void> deleteCachedEpisode(PaliPodcastEpisode episode) async {
    final dir = await _resolveAudioDir();
    if (dir == null) return;
    final file = File('${dir.path}/${_safeFileName(episode)}');
    if (await file.exists()) {
      await file.delete();
    }
  }
}
