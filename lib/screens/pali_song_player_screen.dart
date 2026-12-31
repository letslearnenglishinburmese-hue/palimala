import 'dart:async';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../app_data.dart';
import '../main.dart' show AppLanguage, appData;
import '../models/pali_song_models.dart';
import '../services/pali_songs_service.dart';
import '../widgets/tap_to_lookup_text.dart';
import 'sub_category_screen.dart';

/// Interactive Pāḷi song player with synced lyrics, tap-to-replay, display
/// toggles, shadowing speed & line-loop controls, word lookup, and key spoken
/// pattern cards linked to Pali Bank lessons.
class PaliSongPlayerScreen extends StatefulWidget {
  final PaliSong song;
  final AppLanguage currentLang;
  final VoidCallback onLanguageToggle;
  final Set<String> savedWords;
  final ValueChanged<VocabItem> onSavedWordToggle;

  const PaliSongPlayerScreen({
    super.key,
    required this.song,
    required this.currentLang,
    required this.onLanguageToggle,
    required this.savedWords,
    required this.onSavedWordToggle,
  });

  @override
  State<PaliSongPlayerScreen> createState() => _PaliSongPlayerScreenState();
}

class _PaliSongPlayerScreenState extends State<PaliSongPlayerScreen> {
  final AudioPlayer _player = AudioPlayer();
  final ScrollController _scrollController = ScrollController();
  late final List<GlobalKey> _lineKeys;
  final GlobalKey _patternsSectionKey = GlobalKey();

  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration?>? _durationSub;
  StreamSubscription<PlayerState>? _playerStateSub;

  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _isPlaying = false;
  bool _isBuffering = true;
  String? _errorMessage;

  // Offline cache state
  bool _isCached = false;
  double? _downloadProgress;

  // Shadowing controls
  double _playbackSpeed = 1.0;
  bool _loopActiveLine = false;
  int _activeLineIndex = -1;
  bool _isSeekingLoop = false;

  // Display toggles
  bool _showPaliMm = true;
  bool _showPaliRoman = true;
  bool _showMeaningMm = true;
  bool _showMeaningEn = true;

  bool get _isMm => widget.currentLang == AppLanguage.myanmar;

  @override
  void initState() {
    super.initState();
    _duration = widget.song.duration;
    _lineKeys = List.generate(widget.song.lyrics.length, (_) => GlobalKey());
    _initAudio();
  }

  Future<void> _initAudio() async {
    setState(() {
      _isBuffering = true;
      _errorMessage = null;
    });

    _positionSub = _player.positionStream.listen(_onPositionChanged);
    _durationSub = _player.durationStream.listen((d) {
      if (d != null && d > Duration.zero && mounted) {
        setState(() => _duration = d);
      }
    });
    _playerStateSub = _player.playerStateStream.listen((state) {
      if (!mounted) return;
      final buffering = state.processingState == ProcessingState.loading ||
          state.processingState == ProcessingState.buffering;
      setState(() {
        _isPlaying = state.playing;
        _isBuffering = buffering;
      });
      if (state.processingState == ProcessingState.completed) {
        _player.seek(Duration.zero);
        _player.pause();
      }
    });

    await _loadAudioSource();
  }

  Future<void> _loadAudioSource() async {
    try {
      final cachedPath = await PaliSongsService.getCachedAudioPath(widget.song);
      if (!mounted) return;
      setState(() => _isCached = cachedPath != null);

      if (cachedPath != null) {
        await _player.setFilePath(cachedPath);
      } else {
        await _player.setUrl(widget.song.audioUrl);
      }
      await _player.setSpeed(_playbackSpeed);
      if (mounted) {
        setState(() {
          _isBuffering = false;
          _errorMessage = null;
        });
      }
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _isBuffering = false;
        _errorMessage = _isMm
            ? 'အသံဖိုင် ဖွင့်၍မရသေးပါ ($error)'
            : 'Unable to load audio: $error';
      });
      debugPrint('PaliSongPlayerScreen audio load error: $error');
    }
  }

  void _onPositionChanged(Duration pos) {
    if (!mounted) return;

    // Handle single-line loop for shadowing practice
    if (_loopActiveLine &&
        _isPlaying &&
        !_isSeekingLoop &&
        _activeLineIndex >= 0 &&
        _activeLineIndex < widget.song.lyrics.length) {
      final line = widget.song.lyrics[_activeLineIndex];
      if (pos.inMilliseconds >= line.endMs - 80) {
        _isSeekingLoop = true;
        _player.seek(line.start).whenComplete(() {
          _isSeekingLoop = false;
        });
        return;
      }
    }

    final newIndex = _findLyricIndex(pos);
    final lineChanged = newIndex != _activeLineIndex && newIndex >= 0;

    setState(() {
      _position = pos;
      if (!_loopActiveLine || _activeLineIndex < 0) {
        _activeLineIndex = newIndex;
      }
    });

    if (lineChanged && !_loopActiveLine) {
      _scrollToLine(newIndex);
    }
  }

  int _findLyricIndex(Duration pos) {
    final lyrics = widget.song.lyrics;
    for (var i = 0; i < lyrics.length; i++) {
      if (lyrics[i].containsPosition(pos)) return i;
    }
    return -1;
  }

  void _scrollToLine(int index) {
    if (index < 0 || index >= _lineKeys.length) return;
    final ctx = _lineKeys[index].currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      alignment: 0.35,
    );
  }

  Future<void> _tapLyricLine(int index) async {
    final line = widget.song.lyrics[index];
    setState(() => _activeLineIndex = index);
    await _player.seek(line.start);
    if (!_isPlaying) {
      await _player.play();
    }
  }

  Future<void> _setSpeed(double speed) async {
    setState(() => _playbackSpeed = speed);
    await _player.setSpeed(speed);
  }

  Future<void> _togglePlayPause() async {
    if (_errorMessage != null) {
      await _loadAudioSource();
      if (_errorMessage != null) return;
    }
    if (_isPlaying) {
      await _player.pause();
    } else {
      await _player.play();
    }
  }

  Future<void> _skipBy(int seconds) async {
    final targetMs = (_position.inMilliseconds + seconds * 1000).clamp(
      0,
      _duration.inMilliseconds > 0 ? _duration.inMilliseconds : 0,
    );
    await _player.seek(Duration(milliseconds: targetMs));
  }

  Future<void> _downloadForOffline() async {
    if (_downloadProgress != null) return;
    setState(() => _downloadProgress = 0.05);
    try {
      final path = await PaliSongsService.downloadSong(
        widget.song,
        onProgress: (p) {
          if (mounted) setState(() => _downloadProgress = p);
        },
      );
      if (!mounted) return;
      final resumePos = _position;
      final wasPlaying = _isPlaying;
      await _player.setFilePath(path);
      await _player.seek(resumePos);
      await _player.setSpeed(_playbackSpeed);
      if (wasPlaying) {
        await _player.play();
      }
      if (!mounted) return;
      setState(() {
        _downloadProgress = null;
        _isCached = true;
        _errorMessage = null;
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
      setState(() => _downloadProgress = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isMm
                ? 'Offline သိမ်းဆည်းမှု မအောင်မြင်ပါ: $e'
                : 'Offline download failed: $e',
          ),
        ),
      );
    }
  }

  void _openWordLookup(PaliSongLyricLine line) {
    TapToLookupPaliText.showSentenceLookupSheet(
      context,
      sentence: _isMm ? line.paliMm : line.paliRoman,
      isMyanmar: _isMm,
      savedWords: widget.savedWords,
      onSavedWordToggle: (item) {
        widget.onSavedWordToggle(item);
        if (mounted) setState(() {});
      },
    );
  }

  void _openLinkedCategory(String categoryId) {
    MainCategory? target;
    for (final cat in appData) {
      if (cat.id == categoryId) {
        target = cat;
        break;
      }
    }
    if (target == null) return;
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => SubCategoryScreen(
          category: target!,
          currentLang: widget.currentLang,
          onLanguageToggle: widget.onLanguageToggle,
          savedWords: widget.savedWords,
          onSavedWordToggle: widget.onSavedWordToggle,
        ),
      ),
    );
  }

  String _formatDuration(Duration d) {
    final total = d.inSeconds;
    final mins = total ~/ 60;
    final secs = total % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _durationSub?.cancel();
    _playerStateSub?.cancel();
    _player.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final song = widget.song;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _isMm ? song.titleMm : song.titleRoman,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            Text(
              '${song.levelLabel(_isMm)} · ${song.genre}',
              style: TextStyle(fontSize: 11.5, color: colors.onSurfaceVariant),
            ),
          ],
        ),
        actions: [
          if (song.keyPatterns.isNotEmpty)
            IconButton(
              tooltip: _isMm ? 'စကားပြောပုံစံများ' : 'Key Spoken Patterns',
              icon: const Icon(Icons.school_outlined),
              onPressed: () {
                final ctx = _patternsSectionKey.currentContext;
                if (ctx != null) {
                  Scrollable.ensureVisible(
                    ctx,
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeOutCubic,
                  );
                }
              },
            ),
          if (_downloadProgress != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    value: _downloadProgress,
                    strokeWidth: 2.4,
                  ),
                ),
              ),
            )
          else if (_isCached)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Tooltip(
                message: _isMm ? 'Offline သိမ်းပြီး' : 'Saved offline',
                child: Icon(
                  Icons.offline_pin_rounded,
                  color: Colors.teal.shade600,
                ),
              ),
            )
          else
            IconButton(
              tooltip: _isMm ? 'Offline သိမ်းရန်' : 'Download offline',
              icon: const Icon(Icons.download_for_offline_outlined),
              onPressed: _downloadForOffline,
            ),
        ],
      ),
      body: Column(
        children: [
          _buildDisplayToggleBar(colors),
          Expanded(
            child: ListView(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
              children: [
                if (_errorMessage != null) _buildErrorBanner(colors),
                if (!_showPaliMm &&
                    !_showPaliRoman &&
                    !_showMeaningMm &&
                    !_showMeaningEn)
                  _buildListeningModeNotice(colors),
                ..._buildLyricsItems(colors),
                if (song.keyPatterns.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  _buildKeyPatternsSection(colors),
                ],
              ],
            ),
          ),
          _buildPlayerControlsDeck(colors),
        ],
      ),
    );
  }

  Widget _buildDisplayToggleBar(ColorScheme colors) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        border: Border(
          bottom: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.4)),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            FilterChip(
              label: const Text('ပါဠိမြန်မာ'),
              selected: _showPaliMm,
              visualDensity: VisualDensity.compact,
              onSelected: (v) => setState(() => _showPaliMm = v),
            ),
            const SizedBox(width: 6),
            FilterChip(
              label: const Text('Roman'),
              selected: _showPaliRoman,
              visualDensity: VisualDensity.compact,
              onSelected: (v) => setState(() => _showPaliRoman = v),
            ),
            const SizedBox(width: 6),
            FilterChip(
              label: const Text('မြန်မာ'),
              selected: _showMeaningMm,
              visualDensity: VisualDensity.compact,
              onSelected: (v) => setState(() => _showMeaningMm = v),
            ),
            const SizedBox(width: 6),
            FilterChip(
              label: const Text('English'),
              selected: _showMeaningEn,
              visualDensity: VisualDensity.compact,
              onSelected: (v) => setState(() => _showMeaningEn = v),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorBanner(ColorScheme colors) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.wifi_off_rounded, color: colors.onErrorContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _errorMessage!,
              style: TextStyle(color: colors.onErrorContainer, fontSize: 13),
            ),
          ),
          TextButton(
            onPressed: _loadAudioSource,
            child: Text(_isMm ? 'ပြန်စမ်း' : 'Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildListeningModeNotice(ColorScheme colors) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.secondaryContainer.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.headphones_rounded, color: colors.onSecondaryContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _isMm
                  ? 'နားထောင်စစ်ဆေးမှုမုဒ် — စာသားပြန်ကြည့်လိုပါက အပေါ်မှ ခလုတ်များကို ဖွင့်ပါ။'
                  : 'Listening test mode — toggle any chip above to reveal lyrics.',
              style: TextStyle(
                fontSize: 13,
                color: colors.onSecondaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildLyricsItems(ColorScheme colors) {
    final items = <Widget>[];
    String? lastSection;

    for (var i = 0; i < widget.song.lyrics.length; i++) {
      final line = widget.song.lyrics[i];
      if (line.section.isNotEmpty && line.section != lastSection) {
        lastSection = line.section;
        items.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
            child: Text(
              line.section.toUpperCase(),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: colors.primary,
              ),
            ),
          ),
        );
      }

      final isActive = i == _activeLineIndex;
      items.add(
        Container(
          key: _lineKeys[i],
          margin: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: isActive
                ? colors.primaryContainer.withValues(alpha: 0.55)
                : colors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _tapLyricLine(i),
              onLongPress: () => _openWordLookup(line),
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isActive
                        ? colors.primary
                        : colors.outlineVariant.withValues(alpha: 0.45),
                    width: isActive ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_showPaliMm)
                            Text(
                              line.paliMm,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: isActive
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: isActive
                                    ? colors.onPrimaryContainer
                                    : colors.onSurface,
                              ),
                            ),
                          if (_showPaliRoman) ...[
                            if (_showPaliMm) const SizedBox(height: 3),
                            Text(
                              line.paliRoman,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: isActive
                                    ? colors.primary
                                    : colors.onSurface.withValues(alpha: 0.85),
                              ),
                            ),
                          ],
                          if (_showMeaningMm) ...[
                            const SizedBox(height: 4),
                            Text(
                              line.meaningMm,
                              style: TextStyle(
                                fontSize: 13,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                          if (_showMeaningEn) ...[
                            const SizedBox(height: 2),
                            Text(
                              line.meaningEn,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontStyle: FontStyle.italic,
                                color: colors.onSurfaceVariant.withValues(
                                  alpha: 0.85,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: _isMm
                              ? 'စကားလုံး အဓိပ္ပာယ်ကြည့်ရန်'
                              : 'Look up words',
                          icon: Icon(
                            Icons.menu_book_outlined,
                            size: 19,
                            color: colors.primary,
                          ),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _openWordLookup(line),
                        ),
                        if (isActive && _loopActiveLine)
                          Icon(
                            Icons.repeat_one_rounded,
                            size: 16,
                            color: colors.primary,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return items;
  }

  Widget _buildKeyPatternsSection(ColorScheme colors) {
    return Column(
      key: _patternsSectionKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.auto_awesome_rounded, color: colors.primary, size: 20),
            const SizedBox(width: 8),
            Text(
              _isMm
                  ? 'အဓိက ပါဠိစကားပြောပုံစံများ'
                  : 'Key Spoken Pāḷi Patterns',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: colors.onSurface,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final pattern in widget.song.keyPatterns) ...[
          _buildPatternCard(pattern, colors),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _buildPatternCard(PaliSongPattern pattern, ColorScheme colors) {
    final isSaved = widget.savedWords.contains(pattern.paliRoman);
    final vocabItem = VocabItem(
      paliMm: pattern.paliMm,
      paliRoman: pattern.paliRoman,
      translateMm: pattern.meaningMm,
      translateEn: pattern.meaningEn,
    );

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.55)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pattern.paliMm,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        pattern.paliRoman,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: colors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: isSaved
                      ? (_isMm ? 'သိမ်းထားပြီး' : 'Saved')
                      : (_isMm ? 'ဝေါဟာရသိမ်းရန်' : 'Save phrase'),
                  icon: Icon(
                    isSaved
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    color: isSaved ? colors.primary : colors.onSurfaceVariant,
                  ),
                  onPressed: () {
                    widget.onSavedWordToggle(vocabItem);
                    setState(() {});
                  },
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              pattern.meaningMm,
              style: TextStyle(fontSize: 13, color: colors.onSurfaceVariant),
            ),
            Text(
              pattern.meaningEn,
              style: TextStyle(
                fontSize: 12.5,
                fontStyle: FontStyle.italic,
                color: colors.onSurfaceVariant.withValues(alpha: 0.85),
              ),
            ),
            if (pattern.linkedCategoryId != null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () =>
                      _openLinkedCategory(pattern.linkedCategoryId!),
                  icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                  label: Text(
                    _isMm ? 'သက်ဆိုင်ရာသင်ခန်းစာသို့' : 'Related Lesson',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPlayerControlsDeck(ColorScheme colors) {
    final maxMs = _duration.inMilliseconds > 0
        ? _duration.inMilliseconds.toDouble()
        : 1.0;
    final currentMs = _position.inMilliseconds.toDouble().clamp(0.0, maxMs);

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        decoration: BoxDecoration(
          color: colors.surfaceContainer,
          border: Border(
            top: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.5)),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text(
                  _formatDuration(_position),
                  style: TextStyle(fontSize: 11.5, color: colors.onSurfaceVariant),
                ),
                Expanded(
                  child: Slider(
                    value: currentMs,
                    max: maxMs,
                    onChanged: (v) {
                      _player.seek(Duration(milliseconds: v.round()));
                    },
                  ),
                ),
                Text(
                  _formatDuration(_duration),
                  style: TextStyle(fontSize: 11.5, color: colors.onSurfaceVariant),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Speed selector for shadowing
                PopupMenuButton<double>(
                  tooltip: _isMm ? 'အနှေးအမြန်ချိန်ရန်' : 'Playback speed',
                  initialValue: _playbackSpeed,
                  onSelected: _setSpeed,
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 0.75, child: Text('0.75× (Slow)')),
                    PopupMenuItem(value: 0.85, child: Text('0.85× (Practice)')),
                    PopupMenuItem(value: 1.0, child: Text('1.0× (Normal)')),
                  ],
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: colors.secondaryContainer.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$_playbackSpeed×',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: colors.onSecondaryContainer,
                      ),
                    ),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: '-5s',
                      icon: const Icon(Icons.replay_5_rounded),
                      onPressed: () => _skipBy(-5),
                    ),
                    const SizedBox(width: 4),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        shape: const CircleBorder(),
                        padding: const EdgeInsets.all(14),
                      ),
                      onPressed: _togglePlayPause,
                      child: _isBuffering
                          ? SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: colors.onPrimary,
                              ),
                            )
                          : Icon(
                              _isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 28,
                            ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: '+5s',
                      icon: const Icon(Icons.forward_5_rounded),
                      onPressed: () => _skipBy(5),
                    ),
                  ],
                ),
                // Line Loop toggle for shadowing a single line repeatedly
                IconButton.filledTonal(
                  tooltip: _isMm
                      ? 'လက်ရှိစာကြောင်း ထပ်ကျော့ရန်'
                      : 'Repeat current line',
                  style: IconButton.styleFrom(
                    backgroundColor: _loopActiveLine
                        ? colors.primary
                        : colors.secondaryContainer.withValues(alpha: 0.65),
                    foregroundColor: _loopActiveLine
                        ? colors.onPrimary
                        : colors.onSecondaryContainer,
                  ),
                  icon: const Icon(Icons.repeat_one_rounded),
                  onPressed: () {
                    setState(() => _loopActiveLine = !_loopActiveLine);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        duration: const Duration(seconds: 1),
                        content: Text(
                          _loopActiveLine
                              ? (_isMm
                                  ? 'လက်ရှိစာကြောင်း ထပ်ကျော့ဖွင့်မည်'
                                  : 'Repeating current line')
                              : (_isMm
                                  ? 'စာကြောင်းထပ်ကျော့မှု ပိတ်လိုက်ပါပြီ'
                                  : 'Line repeat off'),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
