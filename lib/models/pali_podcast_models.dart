import 'package:flutter/material.dart';

/// Voice source category for a Pāḷi Podcast episode.
enum PaliPodcastVoiceType {
  ai,
  human;

  String get id => name;

  String label(bool isMm) {
    switch (this) {
      case PaliPodcastVoiceType.ai:
        return isMm ? 'AI အသံ' : 'AI Voice';
      case PaliPodcastVoiceType.human:
        return isMm ? 'လူသားအစစ်အသံ' : 'Human Voice';
    }
  }

  static PaliPodcastVoiceType fromId(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'human':
      case 'real':
      case 'native':
        return PaliPodcastVoiceType.human;
      case 'ai':
      default:
        return PaliPodcastVoiceType.ai;
    }
  }
}

/// Playback repeat / continuation mode for the Pāḷi Podcast player.
enum PodcastPlaybackMode {
  off,
  loopEpisode,
  autoNext,
  loopLine;

  PodcastPlaybackMode get next {
    switch (this) {
      case PodcastPlaybackMode.off:
        return PodcastPlaybackMode.loopEpisode;
      case PodcastPlaybackMode.loopEpisode:
        return PodcastPlaybackMode.autoNext;
      case PodcastPlaybackMode.autoNext:
        return PodcastPlaybackMode.loopLine;
      case PodcastPlaybackMode.loopLine:
        return PodcastPlaybackMode.off;
    }
  }

  String label(bool isMm) {
    switch (this) {
      case PodcastPlaybackMode.off:
        return isMm ? 'ပုံမှန်' : 'Normal';
      case PodcastPlaybackMode.loopEpisode:
        return isMm ? 'တစ်ခန်းလုံး ကျော့' : 'Loop Episode';
      case PodcastPlaybackMode.autoNext:
        return isMm ? 'အဆင့်တူ ဆက်ဖွင့်' : 'Auto-Next';
      case PodcastPlaybackMode.loopLine:
        return isMm ? 'ဝါကျကျော့' : 'Loop Line';
    }
  }

  IconData get icon {
    switch (this) {
      case PodcastPlaybackMode.off:
        return Icons.repeat_rounded;
      case PodcastPlaybackMode.loopEpisode:
        return Icons.repeat_on_rounded;
      case PodcastPlaybackMode.autoNext:
        return Icons.playlist_play_rounded;
      case PodcastPlaybackMode.loopLine:
        return Icons.repeat_one_on_rounded;
    }
  }
}

/// A speaker participating in a Pāḷi Podcast episode.
@immutable
class PaliPodcastSpeaker {
  final String id;
  final String nameMm;
  final String nameRoman;
  final String roleMm;
  final String roleEn;

  /// Visual alignment hint in dialogue bubbles: 'left', 'right', or 'center'.
  final String side;

  const PaliPodcastSpeaker({
    required this.id,
    required this.nameMm,
    required this.nameRoman,
    this.roleMm = '',
    this.roleEn = '',
    this.side = 'left',
  });

  String displayName(bool isMm) =>
      isMm ? (nameMm.isNotEmpty ? nameMm : nameRoman) : nameRoman;

  factory PaliPodcastSpeaker.fromJson(Map<String, dynamic> json) {
    return PaliPodcastSpeaker(
      id: (json['id'] as String? ?? '').trim(),
      nameMm: (json['nameMm'] as String? ?? '').trim(),
      nameRoman: (json['nameRoman'] as String? ?? '').trim(),
      roleMm: (json['roleMm'] as String? ?? '').trim(),
      roleEn: (json['roleEn'] as String? ?? '').trim(),
      side: (json['side'] as String? ?? 'left').trim().toLowerCase(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'nameMm': nameMm,
    'nameRoman': nameRoman,
    if (roleMm.isNotEmpty) 'roleMm': roleMm,
    if (roleEn.isNotEmpty) 'roleEn': roleEn,
    'side': side,
  };
}

/// A single timestamped dialogue line in a Pāḷi Podcast episode.
@immutable
class PaliPodcastLine {
  final String speakerId;
  final String speakerMm;
  final String speakerRoman;
  final int startMs;
  final int endMs;
  final String paliMm;
  final String paliRoman;
  final String meaningMm;
  final String meaningEn;
  final bool isIntro;

  const PaliPodcastLine({
    required this.speakerId,
    this.speakerMm = '',
    this.speakerRoman = '',
    required this.startMs,
    required this.endMs,
    required this.paliMm,
    required this.paliRoman,
    required this.meaningMm,
    required this.meaningEn,
    this.isIntro = false,
  });

  Duration get start => Duration(milliseconds: startMs);
  Duration get end => Duration(milliseconds: endMs);

  bool containsPosition(Duration position) {
    final ms = position.inMilliseconds;
    return ms >= startMs && ms < endMs;
  }

  factory PaliPodcastLine.fromJson(Map<String, dynamic> json) {
    return PaliPodcastLine(
      speakerId: (json['speakerId'] as String? ?? '').trim(),
      speakerMm: (json['speakerMm'] as String? ?? '').trim(),
      speakerRoman: (json['speakerRoman'] as String? ?? '').trim(),
      startMs: (json['startMs'] as num?)?.toInt() ?? 0,
      endMs: (json['endMs'] as num?)?.toInt() ?? 0,
      paliMm: (json['paliMm'] as String? ?? '').trim(),
      paliRoman: (json['paliRoman'] as String? ?? '').trim(),
      meaningMm: (json['meaningMm'] as String? ?? '').trim(),
      meaningEn: (json['meaningEn'] as String? ?? '').trim(),
      isIntro: json['isIntro'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
    'speakerId': speakerId,
    if (speakerMm.isNotEmpty) 'speakerMm': speakerMm,
    if (speakerRoman.isNotEmpty) 'speakerRoman': speakerRoman,
    'startMs': startMs,
    'endMs': endMs,
    'paliMm': paliMm,
    'paliRoman': paliRoman,
    'meaningMm': meaningMm,
    'meaningEn': meaningEn,
    if (isIntro) 'isIntro': isIntro,
  };
}

/// Key vocabulary item highlighted from a Pāḷi Podcast episode.
@immutable
class PaliPodcastVocab {
  final String paliMm;
  final String paliRoman;
  final String meaningMm;
  final String meaningEn;
  final String? linkedCategoryId;

  const PaliPodcastVocab({
    required this.paliMm,
    required this.paliRoman,
    required this.meaningMm,
    required this.meaningEn,
    this.linkedCategoryId,
  });

  factory PaliPodcastVocab.fromJson(Map<String, dynamic> json) {
    final linked = (json['linkedCategoryId'] as String? ?? '').trim();
    return PaliPodcastVocab(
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

/// Short comprehension quiz question for an episode.
@immutable
class PaliPodcastQuizQuestion {
  final String questionMm;
  final String questionEn;
  final List<String> optionsMm;
  final List<String> optionsEn;
  final int correctIndex;
  final String explanationMm;
  final String explanationEn;

  const PaliPodcastQuizQuestion({
    required this.questionMm,
    required this.questionEn,
    required this.optionsMm,
    required this.optionsEn,
    required this.correctIndex,
    this.explanationMm = '',
    this.explanationEn = '',
  });

  String question(bool isMm) => isMm ? questionMm : questionEn;
  List<String> options(bool isMm) => isMm ? optionsMm : optionsEn;
  String explanation(bool isMm) => isMm ? explanationMm : explanationEn;

  factory PaliPodcastQuizQuestion.fromJson(Map<String, dynamic> json) {
    final rawOptsMm = json['optionsMm'] as List<dynamic>? ?? const [];
    final rawOptsEn = json['optionsEn'] as List<dynamic>? ?? const [];
    return PaliPodcastQuizQuestion(
      questionMm: (json['questionMm'] as String? ?? '').trim(),
      questionEn: (json['questionEn'] as String? ?? '').trim(),
      optionsMm: [for (final o in rawOptsMm) '$o'.trim()],
      optionsEn: [for (final o in rawOptsEn) '$o'.trim()],
      correctIndex: (json['correctIndex'] as num?)?.toInt() ?? 0,
      explanationMm: (json['explanationMm'] as String? ?? '').trim(),
      explanationEn: (json['explanationEn'] as String? ?? '').trim(),
    );
  }

  Map<String, dynamic> toJson() => {
    'questionMm': questionMm,
    'questionEn': questionEn,
    'optionsMm': optionsMm,
    'optionsEn': optionsEn,
    'correctIndex': correctIndex,
    if (explanationMm.isNotEmpty) 'explanationMm': explanationMm,
    if (explanationEn.isNotEmpty) 'explanationEn': explanationEn,
  };
}

/// Complete metadata, speakers, synced transcript, vocabulary, and quiz for a
/// Pāḷi Podcast episode.
@immutable
class PaliPodcastEpisode {
  final String id;
  final int episodeNumber;
  final String seriesMm;
  final String seriesEn;
  final String titleMm;
  final String titleRoman;
  final String titleEn;
  final String summaryMm;
  final String summaryEn;
  final int level; // 1 = Beginner, 2 = Intermediate, 3 = Advanced
  final PaliPodcastVoiceType voiceType;
  final int durationMs;
  final String audioUrl;
  final String? audioSha256;
  final int? audioBytes;
  final List<PaliPodcastSpeaker> speakers;
  final List<PaliPodcastLine> transcript;
  final List<PaliPodcastVocab> vocab;
  final List<PaliPodcastQuizQuestion> quiz;

  const PaliPodcastEpisode({
    required this.id,
    required this.episodeNumber,
    required this.seriesMm,
    required this.seriesEn,
    required this.titleMm,
    required this.titleRoman,
    required this.titleEn,
    required this.summaryMm,
    required this.summaryEn,
    required this.level,
    this.voiceType = PaliPodcastVoiceType.ai,
    required this.durationMs,
    required this.audioUrl,
    this.audioSha256,
    this.audioBytes,
    required this.speakers,
    required this.transcript,
    required this.vocab,
    required this.quiz,
  });

  Duration get duration => Duration(milliseconds: durationMs);
  bool get hasAudio => audioUrl.trim().isNotEmpty;

  PaliPodcastSpeaker? speakerById(String speakerId) {
    for (final s in speakers) {
      if (s.id == speakerId) return s;
    }
    return null;
  }

  String levelLabel(bool isMm) {
    switch (level) {
      case 1:
        return isMm ? 'အဆင့် ၁ · အခြေခံ' : 'Level 1 · Beginner';
      case 2:
        return isMm ? 'အဆင့် ၂ · အလယ်အလတ်' : 'Level 2 · Intermediate';
      case 3:
        return isMm ? 'အဆင့် ၃ · အဆင့်မြင့်' : 'Level 3 · Advanced';
      default:
        return isMm ? 'အဆင့် $level' : 'Level $level';
    }
  }

  String formattedDuration() {
    if (durationMs <= 0) return '--:--';
    final totalSeconds = (durationMs / 1000).round();
    final mins = totalSeconds ~/ 60;
    final secs = totalSeconds % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  factory PaliPodcastEpisode.fromJson(Map<String, dynamic> json) {
    final rawSpeakers = json['speakers'] as List<dynamic>? ?? const [];
    final rawTranscript = json['transcript'] as List<dynamic>? ?? const [];
    final rawVocab = json['vocab'] as List<dynamic>? ?? const [];
    final rawQuiz = json['quiz'] as List<dynamic>? ?? const [];
    return PaliPodcastEpisode(
      id: (json['id'] as String? ?? '').trim(),
      episodeNumber: (json['episodeNumber'] as num?)?.toInt() ?? 1,
      seriesMm: (json['seriesMm'] as String? ?? '').trim(),
      seriesEn: (json['seriesEn'] as String? ?? '').trim(),
      titleMm: (json['titleMm'] as String? ?? '').trim(),
      titleRoman: (json['titleRoman'] as String? ?? '').trim(),
      titleEn: (json['titleEn'] as String? ?? '').trim(),
      summaryMm: (json['summaryMm'] as String? ?? '').trim(),
      summaryEn: (json['summaryEn'] as String? ?? '').trim(),
      level: ((json['level'] as num?)?.toInt() ?? 1).clamp(1, 3),
      voiceType: PaliPodcastVoiceType.fromId(json['voiceType'] as String?),
      durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
      audioUrl: (json['audioUrl'] as String? ?? '').trim(),
      audioSha256: (json['audioSha256'] as String?)?.trim(),
      audioBytes: (json['audioBytes'] as num?)?.toInt(),
      speakers: [
        for (final item in rawSpeakers)
          if (item is Map<String, dynamic>)
            PaliPodcastSpeaker.fromJson(item)
          else if (item is Map)
            PaliPodcastSpeaker.fromJson(Map<String, dynamic>.from(item)),
      ],
      transcript: [
        for (final item in rawTranscript)
          if (item is Map<String, dynamic>)
            PaliPodcastLine.fromJson(item)
          else if (item is Map)
            PaliPodcastLine.fromJson(Map<String, dynamic>.from(item)),
      ],
      vocab: [
        for (final item in rawVocab)
          if (item is Map<String, dynamic>)
            PaliPodcastVocab.fromJson(item)
          else if (item is Map)
            PaliPodcastVocab.fromJson(Map<String, dynamic>.from(item)),
      ],
      quiz: [
        for (final item in rawQuiz)
          if (item is Map<String, dynamic>)
            PaliPodcastQuizQuestion.fromJson(item)
          else if (item is Map)
            PaliPodcastQuizQuestion.fromJson(Map<String, dynamic>.from(item)),
      ],
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'episodeNumber': episodeNumber,
    'seriesMm': seriesMm,
    'seriesEn': seriesEn,
    'titleMm': titleMm,
    'titleRoman': titleRoman,
    'titleEn': titleEn,
    'summaryMm': summaryMm,
    'summaryEn': summaryEn,
    'level': level,
    'voiceType': voiceType.id,
    'durationMs': durationMs,
    'audioUrl': audioUrl,
    if (audioSha256 != null) 'audioSha256': audioSha256,
    if (audioBytes != null) 'audioBytes': audioBytes,
    'speakers': [for (final s in speakers) s.toJson()],
    'transcript': [for (final l in transcript) l.toJson()],
    'vocab': [for (final v in vocab) v.toJson()],
    'quiz': [for (final q in quiz) q.toJson()],
  };
}

/// Top-level manifest loaded from bundled asset and refreshed remotely.
@immutable
class PaliPodcastsManifest {
  final int schemaVersion;
  final String version;
  final List<PaliPodcastEpisode> episodes;

  const PaliPodcastsManifest({
    required this.schemaVersion,
    required this.version,
    required this.episodes,
  });

  factory PaliPodcastsManifest.fromJson(Map<String, dynamic> json) {
    final rawEpisodes = json['episodes'] as List<dynamic>? ?? const [];
    return PaliPodcastsManifest(
      schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 1,
      version: (json['version'] as String? ?? '').trim(),
      episodes: [
        for (final item in rawEpisodes)
          if (item is Map<String, dynamic>)
            PaliPodcastEpisode.fromJson(item)
          else if (item is Map)
            PaliPodcastEpisode.fromJson(Map<String, dynamic>.from(item)),
      ],
    );
  }

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'version': version,
    'episodes': [for (final ep in episodes) ep.toJson()],
  };
}

/// Script display mode for the Podcast transcript.
enum PodcastScriptMode { mm, roman, both }

/// Translation display mode for the Podcast transcript.
enum PodcastTranslationMode { mm, en, both, hidden }

/// Persisted display preferences for the Pāḷi Podcast player.
@immutable
class PodcastDisplayPrefs {
  final PodcastScriptMode scriptMode;
  final PodcastTranslationMode translationMode;
  final bool listeningOnlyMode;
  final double fontScale;

  const PodcastDisplayPrefs({
    this.scriptMode = PodcastScriptMode.both,
    this.translationMode = PodcastTranslationMode.mm,
    this.listeningOnlyMode = false,
    this.fontScale = 1.0,
  });

  bool get showPaliMm =>
      !listeningOnlyMode &&
      (scriptMode == PodcastScriptMode.mm ||
          scriptMode == PodcastScriptMode.both);

  bool get showPaliRoman =>
      !listeningOnlyMode &&
      (scriptMode == PodcastScriptMode.roman ||
          scriptMode == PodcastScriptMode.both);

  bool get showMeaningMm =>
      !listeningOnlyMode &&
      (translationMode == PodcastTranslationMode.mm ||
          translationMode == PodcastTranslationMode.both);

  bool get showMeaningEn =>
      !listeningOnlyMode &&
      (translationMode == PodcastTranslationMode.en ||
          translationMode == PodcastTranslationMode.both);

  PodcastDisplayPrefs copyWith({
    PodcastScriptMode? scriptMode,
    PodcastTranslationMode? translationMode,
    bool? listeningOnlyMode,
    double? fontScale,
  }) {
    return PodcastDisplayPrefs(
      scriptMode: scriptMode ?? this.scriptMode,
      translationMode: translationMode ?? this.translationMode,
      listeningOnlyMode: listeningOnlyMode ?? this.listeningOnlyMode,
      fontScale: (fontScale ?? this.fontScale).clamp(0.85, 1.4),
    );
  }
}
