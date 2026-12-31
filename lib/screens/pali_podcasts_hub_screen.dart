import 'package:flutter/material.dart';

import '../app_data.dart';
import '../main.dart' show AppLanguage;
import '../models/pali_podcast_models.dart';
import '../services/pali_podcasts_service.dart';
import 'pali_podcast_player_screen.dart';

/// Hub screen for Pāḷi Podcast episodes with AI vs Real Human Voice tabs,
/// automatic background remote manifest refresh (zero app-update rollout),
/// Level filters, completion badges, and offline Cloudflare R2 audio caching.
class PaliPodcastsHubScreen extends StatefulWidget {
  final AppLanguage currentLang;
  final VoidCallback onLanguageToggle;
  final Set<String> savedWords;
  final ValueChanged<VocabItem> onSavedWordToggle;

  const PaliPodcastsHubScreen({
    super.key,
    required this.currentLang,
    required this.onLanguageToggle,
    required this.savedWords,
    required this.onSavedWordToggle,
  });

  @override
  State<PaliPodcastsHubScreen> createState() => _PaliPodcastsHubScreenState();
}

class _PaliPodcastsHubScreenState extends State<PaliPodcastsHubScreen> {
  List<PaliPodcastEpisode> _episodes = const [];
  Set<String> _completedIds = const {};
  bool _loading = true;
  bool _refreshing = false;
  PaliPodcastVoiceType _selectedVoiceType = PaliPodcastVoiceType.ai;
  int? _selectedLevel; // null = all
  final Map<String, bool> _cachedMap = {};
  final Map<String, double> _downloadProgress = {};

  bool get _isMm => widget.currentLang == AppLanguage.myanmar;

  @override
  void initState() {
    super.initState();
    _initLoad();
  }

  Future<void> _initLoad() async {
    await _loadEpisodes(refreshRemote: false);
    // Silently check GitHub manifest in background so newly uploaded Human
    // Voice or AI episodes appear automatically without an app update.
    if (mounted) {
      _loadEpisodes(refreshRemote: true, silent: true);
    }
  }

  Future<void> _loadEpisodes({
    bool refreshRemote = false,
    bool silent = false,
  }) async {
    if (refreshRemote && !silent && mounted) {
      setState(() => _refreshing = true);
    }
    try {
      final manifest = await PaliPodcastsService.loadManifest(
        refreshRemote: refreshRemote,
      );
      final completed = await PaliPodcastsService.loadCompletedEpisodeIds();
      final cached = <String, bool>{};
      for (final ep in manifest.episodes) {
        cached[ep.id] = await PaliPodcastsService.isEpisodeCached(ep);
      }
      if (!mounted) return;
      setState(() {
        _episodes = manifest.episodes;
        _completedIds = completed;
        _cachedMap
          ..clear()
          ..addAll(cached);
        _loading = false;
        _refreshing = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _refreshing = false;
      });
    }
  }

  Future<void> _downloadEpisode(PaliPodcastEpisode ep) async {
    if (!ep.hasAudio || _downloadProgress.containsKey(ep.id)) return;
    setState(() => _downloadProgress[ep.id] = 0.05);
    try {
      await PaliPodcastsService.downloadEpisode(
        ep,
        onProgress: (p) {
          if (!mounted) return;
          setState(() => _downloadProgress[ep.id] = p);
        },
      );
      if (!mounted) return;
      setState(() {
        _downloadProgress.remove(ep.id);
        _cachedMap[ep.id] = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isMm
                ? 'Offline နားထောင်ရန် သိမ်းဆည်းပြီးပါပြီ'
                : 'Saved for offline listening',
          ),
        ),
      );
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _downloadProgress.remove(ep.id));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isMm
                ? 'အသံဖိုင်ဒေါင်းလုဒ်မအောင်မြင်ပါ: $e'
                : 'Download failed: $e',
          ),
        ),
      );
    }
  }

  List<PaliPodcastEpisode> get _voiceEpisodes {
    return _episodes
        .where((ep) => ep.voiceType == _selectedVoiceType)
        .toList();
  }

  List<PaliPodcastEpisode> get _filteredEpisodes {
    return _voiceEpisodes.where((ep) {
      if (_selectedLevel != null && ep.level != _selectedLevel) return false;
      return true;
    }).toList();
  }

  List<PaliPodcastEpisode> _sameLevelPlaylist(PaliPodcastEpisode ep) {
    return _episodes
        .where((e) => e.voiceType == ep.voiceType && e.level == ep.level)
        .toList();
  }

  int _countByVoice(PaliPodcastVoiceType type) {
    return _episodes.where((ep) => ep.voiceType == type).length;
  }

  Color _levelColor(int level, ColorScheme colors) {
    switch (level) {
      case 1:
        return Colors.teal;
      case 2:
        return Colors.indigo;
      case 3:
        return Colors.deepOrange;
      default:
        return colors.primary;
    }
  }

  String _levelChipLabel(int? lvl) {
    if (lvl == null) return _isMm ? 'အဆင့်အားလုံး' : 'All Levels';
    if (!_isMm) {
      switch (lvl) {
        case 1:
          return 'Beginner';
        case 2:
          return 'Intermediate';
        case 3:
          return 'Advanced';
        default:
          return 'Level $lvl';
      }
    }
    switch (lvl) {
      case 1:
        return 'အခြေခံ (၁)';
      case 2:
        return 'အလယ်အလတ် (၂)';
      case 3:
        return 'အဆင့်မြင့် (၃)';
      default:
        return 'အဆင့် $lvl';
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final filtered = _filteredEpisodes;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isMm ? 'ပါဠိ Podcast' : 'Pāḷi Podcast'),
        actions: [
          IconButton(
            tooltip: _isMm
                ? 'အပိုင်းအသစ် စစ်ဆေးရန်'
                : 'Check for new episodes',
            onPressed:
                _refreshing ? null : () => _loadEpisodes(refreshRemote: true),
            icon: _refreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => _loadEpisodes(refreshRemote: true),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: [
                  _buildVoiceTypeSwitcher(colors),
                  const SizedBox(height: 12),
                  _buildHeroBanner(colors),
                  const SizedBox(height: 14),
                  _buildLevelFilterRow(colors),
                  const SizedBox(height: 16),
                  if (filtered.isEmpty)
                    _buildEmptyState(colors)
                  else
                    for (final ep in filtered) ...[
                      _buildEpisodeCard(ep, colors),
                      const SizedBox(height: 12),
                    ],
                ],
              ),
            ),
    );
  }

  Widget _buildVoiceTypeSwitcher(ColorScheme colors) {
    final aiCount = _countByVoice(PaliPodcastVoiceType.ai);
    final humanCount = _countByVoice(PaliPodcastVoiceType.human);

    return SegmentedButton<PaliPodcastVoiceType>(
      key: const Key('podcast_voice_type_switcher'),
      showSelectedIcon: false,
      segments: [
        ButtonSegment<PaliPodcastVoiceType>(
          value: PaliPodcastVoiceType.ai,
          icon: const Icon(Icons.auto_awesome_rounded, size: 18),
          label: Text(
            _isMm ? 'AI အသံ ($aiCount)' : 'AI Voice ($aiCount)',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        ButtonSegment<PaliPodcastVoiceType>(
          value: PaliPodcastVoiceType.human,
          icon: const Icon(Icons.record_voice_over_rounded, size: 18),
          label: Text(
            _isMm
                ? 'လူသားအစစ်အသံ ($humanCount)'
                : 'Human Voice ($humanCount)',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
      selected: {_selectedVoiceType},
      onSelectionChanged: (selection) {
        if (selection.isNotEmpty) {
          setState(() => _selectedVoiceType = selection.first);
        }
      },
    );
  }

  Widget _buildHeroBanner(ColorScheme colors) {
    final voiceList = _voiceEpisodes;
    final completedCount =
        voiceList.where((ep) => _completedIds.contains(ep.id)).length;
    final isHuman = _selectedVoiceType == PaliPodcastVoiceType.human;
    final accent = isHuman ? Colors.deepOrange : Colors.indigo;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: [
            accent.withValues(alpha: 0.16),
            colors.tertiaryContainer.withValues(alpha: 0.65),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: accent.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              isHuman ? Icons.mic_rounded : Icons.podcasts_rounded,
              color: Colors.white,
              size: 28,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isHuman
                      ? (_isMm
                          ? 'လူသားအစစ်အသံ ပါဠိ Podcast'
                          : 'Real Human Voice Pāḷi Podcast')
                      : (_isMm
                          ? 'AI အသံ ၂ ယောက်ပြော ပါဠိ Podcast'
                          : 'AI Two-Speaker Pāḷi Conversations'),
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isHuman
                      ? (_isMm
                          ? 'သဘာဝလူသားအစစ်အသံဖြင့် အသံသွင်းတင်ပေးသည်နှင့် App Update မလိုဘဲ အလိုအလျောက် ပေါ်လာပါမည်။'
                          : 'Authentic human recordings appear here automatically as soon as they are published.')
                      : (_isMm
                          ? 'စာတန်း ၂ မျိုး၊ ဘာသာပြန် ၂ မျိုး၊ ဝေါဟာရနှင့် Quiz များဖြင့် နားထောင်စွမ်းရည် လေ့ကျင့်ပါ။'
                          : 'Train listening with dual scripts, translations, vocab lookup & mini quizzes.'),
                  style: TextStyle(
                    fontSize: 12.5,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                if (voiceList.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    _isMm
                        ? 'ပြီးစီးမှု: $completedCount / ${voiceList.length} ပိုင်း'
                        : 'Completed: $completedCount / ${voiceList.length} episodes',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLevelFilterRow(ColorScheme colors) {
    final levels = <int?>[null, 1, 2, 3];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final lvl in levels) ...[
            ChoiceChip(
              label: Text(_levelChipLabel(lvl)),
              selected: _selectedLevel == lvl,
              onSelected: (_) => setState(() => _selectedLevel = lvl),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState(ColorScheme colors) {
    final isHumanEmpty = _selectedVoiceType == PaliPodcastVoiceType.human &&
        _voiceEpisodes.isEmpty;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      alignment: Alignment.center,
      child: Column(
        children: [
          Icon(
            isHumanEmpty ? Icons.mic_none_rounded : Icons.podcasts_outlined,
            size: 46,
            color: isHumanEmpty
                ? Colors.deepOrange.withValues(alpha: 0.8)
                : colors.onSurfaceVariant.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 12),
          Text(
            isHumanEmpty
                ? (_isMm
                    ? 'လူသားအစစ်အသံများ မကြာမီ လာမည်'
                    : 'Human Voice Episodes Coming Soon')
                : (_isMm
                    ? 'ရွေးချယ်ထားသော အဆင့်အတွက် Podcast အပိုင်း မရှိသေးပါ။'
                    : 'No episodes match this level yet.'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isHumanEmpty
                ? (_isMm
                    ? 'လူသားအစစ်အသံသွင်းပြီး တင်ပေးလိုက်သည်နှင့် App ပြန်သွင်းစရာမလိုဘဲ ဤနေရာတွင် အလိုအလျောက် ပေါ်လာပါမည်။'
                    : 'Once human recordings are uploaded, they will load here automatically without updating the app.')
                : (_isMm
                    ? 'တခြားအဆင့်တစ်ခုကို ပြောင်းရွေးကြည့်ပါ။'
                    : 'Try selecting another level filter.'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          if (isHumanEmpty)
            FilledButton.tonalIcon(
              onPressed: _refreshing
                  ? null
                  : () => _loadEpisodes(refreshRemote: true),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(
                _isMm ? 'အသံအသစ် စစ်ဆေးရန်' : 'Check for New Recordings',
              ),
            )
          else
            TextButton(
              onPressed: () => setState(() => _selectedLevel = null),
              child: Text(_isMm ? 'အားလုံးပြန်ပြရန်' : 'Show all episodes'),
            ),
        ],
      ),
    );
  }

  Widget _buildEpisodeCard(PaliPodcastEpisode ep, ColorScheme colors) {
    final isCached = _cachedMap[ep.id] ?? false;
    final isCompleted = _completedIds.contains(ep.id);
    final progress = _downloadProgress[ep.id];
    final lvlColor = _levelColor(ep.level, colors);
    final speakerNames =
        ep.speakers.map((s) => s.displayName(_isMm)).join(' · ');

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: isCompleted
              ? Colors.green.withValues(alpha: 0.45)
              : colors.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: InkWell(
        onTap: () async {
          final playlist = _sameLevelPlaylist(ep);
          await Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => PaliPodcastPlayerScreen(
                episode: ep,
                playlist: playlist,
                currentLang: widget.currentLang,
                onLanguageToggle: widget.onLanguageToggle,
                savedWords: widget.savedWords,
                onSavedWordToggle: widget.onSavedWordToggle,
              ),
            ),
          );
          if (!mounted) return;
          final completed = await PaliPodcastsService.loadCompletedEpisodeIds();
          final cachedMap = <String, bool>{};
          for (final item in _episodes) {
            cachedMap[item.id] = await PaliPodcastsService.isEpisodeCached(item);
          }
          if (!mounted) return;
          setState(() {
            _completedIds = completed;
            _cachedMap
              ..clear()
              ..addAll(cachedMap);
          });
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: lvlColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'EP ${ep.episodeNumber} · ${ep.levelLabel(_isMm)}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: lvlColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if ((_isMm ? ep.seriesMm : ep.seriesEn).isNotEmpty)
                    Expanded(
                      child: Text(
                        _isMm ? ep.seriesMm : ep.seriesEn,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    )
                  else
                    const Spacer(),
                  if (isCompleted)
                    const Icon(
                      Icons.check_circle_rounded,
                      size: 18,
                      color: Colors.green,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                _isMm ? ep.titleMm : ep.titleEn,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: colors.onSurface,
                ),
              ),
              if (ep.titleRoman.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  ep.titleRoman,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colors.primary,
                  ),
                ),
              ],
              if ((_isMm ? ep.summaryMm : ep.summaryEn).isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  _isMm ? ep.summaryMm : ep.summaryEn,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  if (speakerNames.isNotEmpty) ...[
                    Icon(
                      Icons.record_voice_over_rounded,
                      size: 15,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        speakerNames,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Icon(
                    Icons.schedule_rounded,
                    size: 14,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    ep.formattedDuration(),
                    style: TextStyle(
                      fontSize: 11.5,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Icon(
                    Icons.quiz_outlined,
                    size: 14,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    '${ep.quiz.length}',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  if (!ep.hasAudio)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: colors.secondaryContainer.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _isMm ? 'စာသားလေ့လာရန်' : 'Script Ready',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: colors.onSecondaryContainer,
                        ),
                      ),
                    )
                  else if (progress != null)
                    SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 2.2,
                      ),
                    )
                  else if (isCached)
                    Icon(
                      Icons.offline_pin_rounded,
                      size: 20,
                      color: Colors.teal.shade600,
                    )
                  else
                    IconButton(
                      tooltip: _isMm
                          ? 'Offline သိမ်းဆည်းရန်'
                          : 'Download for offline',
                      icon: const Icon(Icons.download_rounded, size: 20),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _downloadEpisode(ep),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
