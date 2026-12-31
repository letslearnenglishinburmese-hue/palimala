import 'package:flutter/material.dart';

/// Thematic grouping for Pāḷi learning songs.
enum PaliSongTheme {
  dailyLife,
  loveLonging,
  dhamma;

  String get id {
    switch (this) {
      case PaliSongTheme.dailyLife:
        return 'daily_life';
      case PaliSongTheme.loveLonging:
        return 'love_longing';
      case PaliSongTheme.dhamma:
        return 'dhamma';
    }
  }

  String label(bool isMm) {
    switch (this) {
      case PaliSongTheme.dailyLife:
        return isMm ? 'နေ့စဉ်ဘဝနှင့် မိတ်ဆွေ' : 'Daily Life & Friends';
      case PaliSongTheme.loveLonging:
        return isMm ? 'အချစ်နှင့် လွမ်းဆွတ်မှု' : 'Love & Longing';
      case PaliSongTheme.dhamma:
        return isMm ? 'တရားနှင့် မေတ္တာ' : 'Dhamma & Peace';
    }
  }

  String shortLabel(bool isMm) {
    switch (this) {
      case PaliSongTheme.dailyLife:
        return isMm ? 'နေ့စဉ်ဘဝ' : 'Daily Life';
      case PaliSongTheme.loveLonging:
        return isMm ? 'အချစ်/အလွမ်း' : 'Love';
      case PaliSongTheme.dhamma:
        return isMm ? 'တရား/မေတ္တာ' : 'Dhamma';
    }
  }

  IconData get icon {
    switch (this) {
      case PaliSongTheme.dailyLife:
        return Icons.wb_sunny_rounded;
      case PaliSongTheme.loveLonging:
        return Icons.favorite_rounded;
      case PaliSongTheme.dhamma:
        return Icons.spa_rounded;
    }
  }

  static PaliSongTheme fromId(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'love_longing':
      case 'love':
        return PaliSongTheme.loveLonging;
      case 'dhamma':
      case 'inspiration':
        return PaliSongTheme.dhamma;
      case 'daily_life':
      default:
        return PaliSongTheme.dailyLife;
    }
  }
}

/// A single timestamped lyric line supporting Myanmar Pāḷi, Romanized Pāḷi,
/// Myanmar translation, and English translation.
@immutable
class PaliSongLyricLine {
  final String section;
  final int startMs;
  final int endMs;
  final String paliMm;
  final String paliRoman;
  final String meaningMm;
  final String meaningEn;

  const PaliSongLyricLine({
    required this.section,
    required this.startMs,
    required this.endMs,
    required this.paliMm,
    required this.paliRoman,
    required this.meaningMm,
    required this.meaningEn,
  });

  Duration get start => Duration(milliseconds: startMs);
  Duration get end => Duration(milliseconds: endMs);

  bool containsPosition(Duration position) {
    final ms = position.inMilliseconds;
    return ms >= startMs && ms < endMs;
  }

  factory PaliSongLyricLine.fromJson(Map<String, dynamic> json) {
    return PaliSongLyricLine(
      section: (json['section'] as String? ?? '').trim(),
      startMs: (json['startMs'] as num?)?.toInt() ?? 0,
      endMs: (json['endMs'] as num?)?.toInt() ?? 0,
      paliMm: (json['paliMm'] as String? ?? '').trim(),
      paliRoman: (json['paliRoman'] as String? ?? '').trim(),
      meaningMm: (json['meaningMm'] as String? ?? '').trim(),
      meaningEn: (json['meaningEn'] as String? ?? '').trim(),
    );
  }

  Map<String, dynamic> toJson() => {
    'section': section,
    'startMs': startMs,
    'endMs': endMs,
    'paliMm': paliMm,
    'paliRoman': paliRoman,
    'meaningMm': meaningMm,
    'meaningEn': meaningEn,
  };
}

/// A reusable spoken Pāḷi expression highlighted from a song and optionally
/// linked to an existing Pali Bank lesson category.
@immutable
class PaliSongPattern {
  final String paliMm;
  final String paliRoman;
  final String meaningMm;
  final String meaningEn;
  final String? linkedCategoryId;

  const PaliSongPattern({
    required this.paliMm,
    required this.paliRoman,
    required this.meaningMm,
    required this.meaningEn,
    this.linkedCategoryId,
  });

  factory PaliSongPattern.fromJson(Map<String, dynamic> json) {
    final linked = (json['linkedCategoryId'] as String? ?? '').trim();
    return PaliSongPattern(
      paliMm: (json['paliMm'] as String? ?? '').trim(),
      paliRoman: (json['paliRoman'] as String? ?? '').trim(),
      meaningMm: (json['meaningMm'] as String? ?? '').trim(),
      meaningEn: (json['meaningEn'] as String? ?? '').trim(),
      linkedCategoryId: linked.isEmpty ? null : linked,
    );
  }

  Map<String, dynamic> toJson() => {
    'paliMm': paliMm,
    'paliRoman': paliRoman,
    'meaningMm': meaningMm,
    'meaningEn': meaningEn,
    if (linkedCategoryId != null) 'linkedCategoryId': linkedCategoryId,
  };
}

/// Complete metadata, synced lyrics, and spoken patterns for a Pāḷi song.
@immutable
class PaliSong {
  final String id;
  final String titleMm;
  final String titleRoman;
  final String titleEn;
  final int level; // 1 = Beginner, 2 = Intermediate, 3 = Advanced
  final PaliSongTheme theme;
  final String genre;
  final int bpm;
  final int durationMs;
  final String audioUrl;
  final String? audioSha256;
  final int? audioBytes;
  final List<PaliSongLyricLine> lyrics;
  final List<PaliSongPattern> keyPatterns;

  const PaliSong({
    required this.id,
    required this.titleMm,
    required this.titleRoman,
    required this.titleEn,
    required this.level,
    required this.theme,
    required this.genre,
    required this.bpm,
    required this.durationMs,
    required this.audioUrl,
    this.audioSha256,
    this.audioBytes,
    required this.lyrics,
    required this.keyPatterns,
  });

  Duration get duration => Duration(milliseconds: durationMs);

  String levelLabel(bool isMm) {
    switch (level) {
      case 1:
        return isMm ? 'အဆင့် ၁ · အခြေခံ' : 'Level 1 · Beginner';
      case 2:
        return isMm ? 'အဆင့် ၂ · အလတ်' : 'Level 2 · Intermediate';
      case 3:
        return isMm ? 'အဆင့် ၃ · အဆင့်မြင့်' : 'Level 3 · Advanced';
      default:
        return isMm ? 'အဆင့် $level' : 'Level $level';
    }
  }

  String formattedDuration() {
    final totalSeconds = (durationMs / 1000).round();
    final mins = totalSeconds ~/ 60;
    final secs = totalSeconds % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  factory PaliSong.fromJson(Map<String, dynamic> json) {
    final rawLyrics = json['lyrics'] as List<dynamic>? ?? const [];
    final rawPatterns = json['keyPatterns'] as List<dynamic>? ?? const [];
    return PaliSong(
      id: (json['id'] as String? ?? '').trim(),
      titleMm: (json['titleMm'] as String? ?? '').trim(),
      titleRoman: (json['titleRoman'] as String? ?? '').trim(),
      titleEn: (json['titleEn'] as String? ?? '').trim(),
      level: ((json['level'] as num?)?.toInt() ?? 1).clamp(1, 3),
      theme: PaliSongTheme.fromId(json['theme'] as String? ?? 'daily_life'),
      genre: (json['genre'] as String? ?? 'Acoustic').trim(),
      bpm: (json['bpm'] as num?)?.toInt() ?? 80,
      durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
      audioUrl: (json['audioUrl'] as String? ?? '').trim(),
      audioSha256: (json['audioSha256'] as String?)?.trim(),
      audioBytes: (json['audioBytes'] as num?)?.toInt(),
      lyrics: [
        for (final item in rawLyrics)
          if (item is Map<String, dynamic>)
            PaliSongLyricLine.fromJson(item)
          else if (item is Map)
            PaliSongLyricLine.fromJson(Map<String, dynamic>.from(item)),
      ],
      keyPatterns: [
        for (final item in rawPatterns)
          if (item is Map<String, dynamic>)
            PaliSongPattern.fromJson(item)
          else if (item is Map)
            PaliSongPattern.fromJson(Map<String, dynamic>.from(item)),
      ],
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'titleMm': titleMm,
    'titleRoman': titleRoman,
    'titleEn': titleEn,
    'level': level,
    'theme': theme.id,
    'genre': genre,
    'bpm': bpm,
    'durationMs': durationMs,
    'audioUrl': audioUrl,
    if (audioSha256 != null) 'audioSha256': audioSha256,
    if (audioBytes != null) 'audioBytes': audioBytes,
    'lyrics': [for (final line in lyrics) line.toJson()],
    'keyPatterns': [for (final p in keyPatterns) p.toJson()],
  };
}

/// Top-level manifest loaded from bundled asset and refreshed remotely.
@immutable
class PaliSongsManifest {
  final int schemaVersion;
  final String version;
  final List<PaliSong> songs;

  const PaliSongsManifest({
    required this.schemaVersion,
    required this.version,
    required this.songs,
  });

  factory PaliSongsManifest.fromJson(Map<String, dynamic> json) {
    final rawSongs = json['songs'] as List<dynamic>? ?? const [];
    return PaliSongsManifest(
      schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 1,
      version: (json['version'] as String? ?? '').trim(),
      songs: [
        for (final item in rawSongs)
          if (item is Map<String, dynamic>)
            PaliSong.fromJson(item)
          else if (item is Map)
            PaliSong.fromJson(Map<String, dynamic>.from(item)),
      ],
    );
  }

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'version': version,
    'songs': [for (final song in songs) song.toJson()],
  };
}
