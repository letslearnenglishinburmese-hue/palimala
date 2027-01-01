import 'dart:async';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:share_plus/share_plus.dart';

import '../app_data.dart';
import '../main.dart' show AppLanguage, appData;
import '../models/pali_podcast_models.dart';
import '../services/pali_podcasts_service.dart';
import '../widgets/tap_to_lookup_text.dart';
import 'sub_category_screen.dart';

/// Interactive two-speaker Pāḷi Podcast player with:
/// - Same-level playlist navigation (Prev / Next episode + Auto-Next)
/// - Continuous Episode Loop, Auto-Next, and Single-Line Shadowing Loop
/// - Shadowing Pause Mode (auto-pauses 2.5s after each sentence to repeat aloud)
/// - Sleep Timer (10m / 15m / 30m / End of Episode)
/// - Resume Position persistence
/// - Adjustable transcript font size (A- / A+) & persisted display toggles
/// - Listening-Only Mode, Word Lookup, Bookmark Sentence, Share Quote, Vocab & Quiz
class PaliPodcastPlayerScreen extends StatefulWidget {
  final PaliPodcastEpisode episode;
  final List<PaliPodcastEpisode> playlist;
  final AppLanguage currentLang;
  final VoidCallback onLanguageToggle;
  final Set<String> savedWords;
  final ValueChanged<VocabItem> onSavedWordToggle;

  const PaliPodcastPlayerScreen({
    super.key,
    required this.episode,
    this.playlist = const [],
    required this.currentLang,
    required this.onLanguageToggle,
    required this.savedWords,
    required this.onSavedWordToggle,
  });

  @override
  State<PaliPodcastPlayerScreen> createState() =>
      _PaliPodcastPlayerScreenState();
}

class _PaliPodcastPlayerScreenState extends State<PaliPodcastPlayerScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final AudioPlayer _player = AudioPlayer();
  final ScrollController _scrollController = ScrollController();

  late List<PaliPodcastEpisode> _playlist;
  late int _currentIndex;
  late List<GlobalKey> _lineKeys;

  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration?>? _durationSub;
  StreamSubscription<PlayerState>? _playerStateSub;

  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _isPlaying = false;
  bool _isBuffering = false;
  String? _errorMessage;

  // Offline cache & completion state
  bool _isCached = false;
  bool _isCompleted = false;
  double? _downloadProgress;

  // Playback & Shadowing controls
  double _playbackSpeed = 1.0;
  PodcastPlaybackMode _playbackMode = PodcastPlaybackMode.off;
  bool _shadowingPauseEnabled = false;
  bool _isShadowingPaused = false;
  int _lastShadowPausedLine = -1;
  Timer? _shadowResumeTimer;

  int _activeLineIndex = -1;
  bool _isSeekingLoop = false;
  bool _isHandlingCompletion = false;
  DateTime _lastPositionSaveTime = DateTime.fromMillisecondsSinceEpoch(0);

  // Sleep Timer state
  Timer? _sleepTimer;
  Duration? _sleepRemaining;
  bool _sleepAtEpisodeEnd = false;

  // Persisted display preferences
  PodcastDisplayPrefs _displayPrefs = const PodcastDisplayPrefs();

  // Quiz state: questionIndex -> selectedOptionIndex
  final Map<int, int> _quizAnswers = {};

  PaliPodcastEpisode get _episode => _playlist[_currentIndex];
  bool get _isMm => widget.currentLang == AppLanguage.myanmar;
  bool get _hasPrevEpisode => _currentIndex > 0;
  bool get _hasNextEpisode => _currentIndex < _playlist.length - 1;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _playlist = widget.playlist.isNotEmpty
        ? List<PaliPodcastEpisode>.from(widget.playlist)
        : [widget.episode];
    _currentIndex = _playlist.indexWhere((e) => e.id == widget.episode.id);
    if (_currentIndex < 0) {
      _playlist.insert(0, widget.episode);
      _currentIndex = 0;
    }
    _resetEpisodeUiState();
    _attachPlayerStreams();
    _loadPrefsAndProgress();
    if (_episode.hasAudio) {
      _loadAudioSource();
    }
  }

  void _resetEpisodeUiState() {
    _duration = _episode.duration;
    _position = Duration.zero;
    _activeLineIndex = -1;
    _lastShadowPausedLine = -1;
    _isShadowingPaused = false;
    _shadowResumeTimer?.cancel();
    _errorMessage = null;
    _downloadProgress = null;
    _quizAnswers.clear();
    _lineKeys = List.generate(_episode.transcript.length, (_) => GlobalKey());
  }

  void _attachPlayerStreams() {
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
        _handleEpisodeCompleted();
      }
    });
  }

  Future<void> _handleEpisodeCompleted() async {
    if (_isHandlingCompletion) return;
    _isHandlingCompletion = true;
    try {
      await _markCompleted();
      await PaliPodcastsService.savePositionMs(_episode.id, 0);

      if (_sleepAtEpisodeEnd) {
        if (mounted) {
          setState(() => _sleepAtEpisodeEnd = false);
        }
        await _player.seek(Duration.zero);
        await _player.pause();
        return;
      }

      if (_playbackMode == PodcastPlaybackMode.loopEpisode) {
        _lastShadowPausedLine = -1;
        await _player.seek(Duration.zero);
        await _player.play();
      } else if (_playbackMode == PodcastPlaybackMode.autoNext &&
          _hasNextEpisode) {
        await _switchToEpisode(_currentIndex + 1, autoPlay: true);
      } else {
        await _player.seek(Duration.zero);
        await _player.pause();
      }
    } finally {
      _isHandlingCompletion = false;
    }
  }

  Future<void> _loadPrefsAndProgress() async {
    final prefs = await PaliPodcastsService.loadDisplayPrefs(
      defaultMyanmar: _isMm,
    );
    final completedIds = await PaliPodcastsService.loadCompletedEpisodeIds();
    if (!mounted) return;
    setState(() {
      _displayPrefs = prefs;
      _isCompleted = completedIds.contains(_episode.id);
    });
  }

  Future<void> _updateDisplayPrefs(PodcastDisplayPrefs next) async {
    setState(() => _displayPrefs = next);
    await PaliPodcastsService.saveDisplayPrefs(next);
  }

  Future<void> _markCompleted() async {
    if (_isCompleted) return;
    await PaliPodcastsService.markEpisodeCompleted(_episode.id);
    if (!mounted) return;
    setState(() => _isCompleted = true);
  }

  Future<void> _saveCurrentPositionNow() async {
    if (!_episode.hasAudio) return;
    final posMs = _position.inMilliseconds;
    final durMs = _duration.inMilliseconds;
    if (posMs > 3000 && (durMs <= 0 || posMs < durMs - 3000)) {
      await PaliPodcastsService.savePositionMs(_episode.id, posMs);
    }
  }

  Future<void> _switchToEpisode(int newIndex, {bool autoPlay = false}) async {
    if (newIndex < 0 || newIndex >= _playlist.length || newIndex == _currentIndex) {
      return;
    }
    await _saveCurrentPositionNow();
    await _player.stop();
    if (!mounted) return;
    final completedIds = await PaliPodcastsService.loadCompletedEpisodeIds();
    if (!mounted) return;
    setState(() {
      _currentIndex = newIndex;
      _isCompleted = completedIds.contains(_episode.id);
      _resetEpisodeUiState();
    });
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    if (_episode.hasAudio) {
      await _loadAudioSource(autoPlay: autoPlay);
    }
  }

  Future<void> _loadAudioSource({bool autoPlay = false}) async {
    if (!mounted) return;
    setState(() {
      _isBuffering = true;
      _errorMessage = null;
    });
    try {
      final cachedPath =
          await PaliPodcastsService.getCachedAudioPath(_episode);
      final savedMs = await PaliPodcastsService.loadSavedPositionMs(_episode.id);
      if (!mounted) return;
      setState(() => _isCached = cachedPath != null);

      final mediaTag = MediaItem(
        id: 'podcast_${_episode.id}',
        album: 'Pali Bank · Pāḷi Podcasts',
        title: _isMm ? _episode.titleMm : _episode.titleEn,
        artist: _episode.levelLabel(_isMm),
        duration: _episode.duration > Duration.zero ? _episode.duration : null,
      );
      if (cachedPath != null) {
        await _player.setAudioSource(
          AudioSource.file(cachedPath, tag: mediaTag),
        );
      } else {
        await _player.setAudioSource(
          AudioSource.uri(Uri.parse(_episode.audioUrl), tag: mediaTag),
        );
      }
      await _player.setSpeed(_playbackSpeed);

      if (!autoPlay &&
          savedMs > 3000 &&
          (_duration.inMilliseconds <= 0 ||
              savedMs < _duration.inMilliseconds - 3000)) {
        await _player.seek(Duration(milliseconds: savedMs));
      }

      if (autoPlay) {
        await _player.play();
      }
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
    }
  }

  void _onPositionChanged(Duration pos) {
    if (!mounted) return;

    // Persist resume position every 5 seconds while playing
    final now = DateTime.now();
    if (_isPlaying &&
        now.difference(_lastPositionSaveTime).inSeconds >= 5 &&
        pos.inMilliseconds > 3000) {
      _lastPositionSaveTime = now;
      PaliPodcastsService.savePositionMs(_episode.id, pos.inMilliseconds);
    }

    // Handle single-line loop for shadowing practice
    if (_playbackMode == PodcastPlaybackMode.loopLine &&
        _isPlaying &&
        !_isSeekingLoop &&
        _activeLineIndex >= 0 &&
        _activeLineIndex < _episode.transcript.length) {
      final line = _episode.transcript[_activeLineIndex];
      if (pos.inMilliseconds >= line.endMs - 80) {
        _isSeekingLoop = true;
        _player.seek(line.start).whenComplete(() {
          _isSeekingLoop = false;
        });
        return;
      }
    }

    // Handle Shadowing Pause Mode: pause 2.5s at the end of each line
    if (_shadowingPauseEnabled &&
        _playbackMode != PodcastPlaybackMode.loopLine &&
        _isPlaying &&
        !_isShadowingPaused &&
        _activeLineIndex >= 0 &&
        _activeLineIndex < _episode.transcript.length &&
        _activeLineIndex != _lastShadowPausedLine) {
      final line = _episode.transcript[_activeLineIndex];
      if (pos.inMilliseconds >= line.endMs - 90) {
        _triggerShadowingPause(_activeLineIndex);
        return;
      }
    }

    final newIndex = _findLineIndex(pos);
    final lineChanged = newIndex != _activeLineIndex && newIndex >= 0;

    setState(() {
      _position = pos;
      if (_playbackMode != PodcastPlaybackMode.loopLine ||
          _activeLineIndex < 0) {
        _activeLineIndex = newIndex;
      }
    });

    if (lineChanged && _playbackMode != PodcastPlaybackMode.loopLine) {
      _scrollToLine(newIndex);
    }
  }

  Future<void> _triggerShadowingPause(int lineIndex) async {
    _lastShadowPausedLine = lineIndex;
    setState(() => _isShadowingPaused = true);
    await _player.pause();
    _shadowResumeTimer?.cancel();
    _shadowResumeTimer = Timer(const Duration(milliseconds: 2500), () async {
      if (!mounted) return;
      setState(() => _isShadowingPaused = false);
      if (_shadowingPauseEnabled) {
        await _player.play();
      }
    });
  }

  int _findLineIndex(Duration pos) {
    final lines = _episode.transcript;
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].containsPosition(pos)) return i;
    }
    return -1;
  }

  void _scrollToLine(int index) {
    if (index < 0 || index >= _lineKeys.length) return;
    final ctx = _lineKeys[index].currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      alignment: 0.35,
    );
  }

  Future<void> _tapLine(int index) async {
    _shadowResumeTimer?.cancel();
    setState(() {
      _activeLineIndex = index;
      _isShadowingPaused = false;
      _lastShadowPausedLine = -1;
    });
    if (!_episode.hasAudio) return;
    final line = _episode.transcript[index];
    await _player.seek(line.start);
    if (!_isPlaying) {
      await _player.play();
    }
  }

  Future<void> _jumpLine(int delta) async {
    if (_episode.transcript.isEmpty) return;
    final base = _activeLineIndex < 0 ? 0 : _activeLineIndex;
    final next = (base + delta).clamp(0, _episode.transcript.length - 1);
    await _tapLine(next);
    _scrollToLine(next);
  }

  Future<void> _setSpeed(double speed) async {
    setState(() => _playbackSpeed = speed);
    if (_episode.hasAudio) {
      await _player.setSpeed(speed);
    }
  }

  void _cyclePlaybackMode() {
    final next = _playbackMode.next;
    setState(() => _playbackMode = next);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 1400),
        content: Text(
          _isMm
              ? 'ဖွင့်ပုံ: ${next.label(true)}'
              : 'Playback mode: ${next.label(false)}',
        ),
      ),
    );
  }

  void _setSleepTimer({int? minutes, bool endOfEpisode = false}) {
    _sleepTimer?.cancel();
    if (minutes == null && !endOfEpisode) {
      setState(() {
        _sleepRemaining = null;
        _sleepAtEpisodeEnd = false;
      });
      return;
    }
    if (endOfEpisode) {
      setState(() {
        _sleepRemaining = null;
        _sleepAtEpisodeEnd = true;
      });
      return;
    }
    setState(() {
      _sleepAtEpisodeEnd = false;
      _sleepRemaining = Duration(minutes: minutes!);
    });
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final rem = _sleepRemaining;
      if (rem == null || rem.inSeconds <= 1) {
        timer.cancel();
        setState(() => _sleepRemaining = null);
        _player.pause();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isMm
                  ? 'Sleep Timer ပြည့်၍ အသံပိတ်လိုက်ပါပြီ'
                  : 'Sleep timer ended — playback paused',
            ),
          ),
        );
      } else {
        setState(() {
          _sleepRemaining = Duration(seconds: rem.inSeconds - 1);
        });
      }
    });
  }

  Future<void> _openSleepTimerSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.bedtime_rounded),
                title: Text(
                  _isMm ? 'Sleep Timer (အလိုအလျောက်ပိတ်ချိန်)' : 'Sleep Timer',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              for (final mins in [10, 15, 30])
                ListTile(
                  leading: const Icon(Icons.timer_outlined),
                  title: Text(_isMm ? '$mins မိနစ်' : '$mins minutes'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _setSleepTimer(minutes: mins);
                  },
                ),
              ListTile(
                leading: const Icon(Icons.stop_circle_outlined),
                title: Text(
                  _isMm ? 'လက်ရှိအပိုင်းဆုံးချိန်' : 'End of current episode',
                ),
                trailing: _sleepAtEpisodeEnd
                    ? const Icon(Icons.check_rounded, color: Colors.green)
                    : null,
                onTap: () {
                  Navigator.pop(ctx);
                  _setSleepTimer(endOfEpisode: true);
                },
              ),
              if (_sleepRemaining != null || _sleepAtEpisodeEnd)
                ListTile(
                  leading: const Icon(Icons.timer_off_outlined),
                  title: Text(_isMm ? 'Timer ပိတ်မည်' : 'Turn off timer'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _setSleepTimer();
                  },
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Future<void> _togglePlayPause() async {
    if (!_episode.hasAudio) return;
    _shadowResumeTimer?.cancel();
    if (_isShadowingPaused) {
      setState(() => _isShadowingPaused = false);
      await _player.play();
      return;
    }
    if (_errorMessage != null) {
      await _loadAudioSource();
      if (_errorMessage != null) return;
    }
    if (_isPlaying) {
      await _player.pause();
      await _saveCurrentPositionNow();
    } else {
      await _player.play();
    }
  }

  Future<void> _skipBy(int seconds) async {
    if (!_episode.hasAudio) return;
    final targetMs = (_position.inMilliseconds + seconds * 1000).clamp(
      0,
      _duration.inMilliseconds > 0 ? _duration.inMilliseconds : 0,
    );
    await _player.seek(Duration(milliseconds: targetMs));
  }

  Future<void> _downloadForOffline() async {
    if (!_episode.hasAudio || _downloadProgress != null) return;
    setState(() => _downloadProgress = 0.05);
    try {
      final path = await PaliPodcastsService.downloadEpisode(
        _episode,
        onProgress: (p) {
          if (mounted) setState(() => _downloadProgress = p);
        },
      );
      if (!mounted) return;
      final resumePos = _position;
      final wasPlaying = _isPlaying;
      final mediaTag = MediaItem(
        id: 'podcast_${_episode.id}',
        album: 'Pali Bank · Pāḷi Podcasts',
        title: _isMm ? _episode.titleMm : _episode.titleEn,
        artist: _episode.levelLabel(_isMm),
        duration: _episode.duration > Duration.zero ? _episode.duration : null,
      );
      await _player.setAudioSource(AudioSource.file(path, tag: mediaTag));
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

  void _openWordLookup(PaliPodcastLine line) {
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

  Future<void> _shareLineQuote(PaliPodcastLine line) async {
    final buf = StringBuffer()
      ..writeln(line.paliMm)
      ..writeln(line.paliRoman)
      ..writeln()
      ..writeln(line.meaningMm)
      ..writeln(line.meaningEn)
      ..writeln()
      ..write('— Pali Bank Podcast (${_episode.titleRoman})');
    await SharePlus.instance.share(ShareParams(text: buf.toString().trim()));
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
    final totalSecs = d.inSeconds;
    final mins = totalSecs ~/ 60;
    final secs = totalSecs % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _saveCurrentPositionNow();
    _sleepTimer?.cancel();
    _shadowResumeTimer?.cancel();
    _positionSub?.cancel();
    _durationSub?.cancel();
    _playerStateSub?.cancel();
    _player.dispose();
    _scrollController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ep = _episode;
    final hasSleep = _sleepRemaining != null || _sleepAtEpisodeEnd;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _isMm ? ep.titleMm : ep.titleEn,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
            ),
            Text(
              'EP ${ep.episodeNumber} · ${ep.levelLabel(_isMm)}',
              style: TextStyle(
                fontSize: 11.5,
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          if (ep.hasAudio)
            IconButton(
              tooltip: _isMm ? 'Sleep Timer' : 'Sleep Timer',
              icon: hasSleep
                  ? Badge(
                      label: Text(
                        _sleepAtEpisodeEnd
                            ? 'EP'
                            : '${(_sleepRemaining!.inSeconds / 60).ceil()}m',
                        style: const TextStyle(fontSize: 9.5),
                      ),
                      child: Icon(Icons.bedtime_rounded, color: colors.primary),
                    )
                  : const Icon(Icons.bedtime_outlined),
              onPressed: _openSleepTimerSheet,
            ),
          if (ep.hasAudio) ...[
            if (_downloadProgress != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      value: _downloadProgress,
                      strokeWidth: 2.2,
                    ),
                  ),
                ),
              )
            else if (_isCached)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Icon(
                  Icons.offline_pin_rounded,
                  color: Colors.teal.shade600,
                ),
              )
            else
              IconButton(
                tooltip: _isMm
                    ? 'Offline သိမ်းဆည်းရန်'
                    : 'Download for offline',
                icon: const Icon(Icons.download_rounded),
                onPressed: _downloadForOffline,
              ),
          ],
          IconButton(
            tooltip: _isCompleted
                ? (_isMm ? 'ပြီးစီးပြီး' : 'Completed')
                : (_isMm ? 'ပြီးစီးကြောင်း မှတ်သားရန်' : 'Mark as completed'),
            icon: Icon(
              _isCompleted
                  ? Icons.check_circle_rounded
                  : Icons.check_circle_outline_rounded,
              color: _isCompleted ? Colors.green : colors.onSurfaceVariant,
            ),
            onPressed: _markCompleted,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(
              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
              text: _isMm ? 'စကားပြော' : 'Transcript',
            ),
            Tab(
              icon: const Icon(Icons.book_outlined, size: 18),
              text: _isMm
                  ? 'ဝေါဟာရ (${ep.vocab.length})'
                  : 'Vocab (${ep.vocab.length})',
            ),
            Tab(
              icon: const Icon(Icons.quiz_outlined, size: 18),
              text: _isMm
                  ? 'Quiz (${ep.quiz.length})'
                  : 'Quiz (${ep.quiz.length})',
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          if (_playlist.length > 1) _buildSameLevelEpisodeStrip(colors),
          if (!ep.hasAudio) _buildScriptPreviewBanner(colors),
          if (_isShadowingPaused) _buildShadowingPauseBanner(colors),
          if (_errorMessage != null) _buildErrorBanner(colors),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildTranscriptTab(colors),
                _buildVocabTab(colors),
                _buildQuizTab(colors),
              ],
            ),
          ),
          if (ep.hasAudio) _buildPlayerControlsDeck(colors),
        ],
      ),
    );
  }

  Widget _buildSameLevelEpisodeStrip(ColorScheme colors) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.45),
        border: Border(
          bottom: BorderSide(
            color: colors.outlineVariant.withValues(alpha: 0.4),
          ),
        ),
      ),
      child: Row(
        children: [
          TextButton.icon(
            key: const Key('podcast_prev_episode_btn'),
            onPressed: _hasPrevEpisode
                ? () => _switchToEpisode(_currentIndex - 1, autoPlay: _isPlaying)
                : null,
            icon: const Icon(Icons.chevron_left_rounded, size: 18),
            label: Text(
              _isMm ? 'ရှေ့အခန်း' : 'Prev',
              style: const TextStyle(fontSize: 12),
            ),
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 6),
            ),
          ),
          Expanded(
            child: Text(
              _isMm
                  ? 'အဆင့်တူ အခန်း ${_currentIndex + 1} / ${_playlist.length}'
                  : 'Same Level ${_currentIndex + 1} / ${_playlist.length}',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          TextButton.icon(
            key: const Key('podcast_next_episode_btn'),
            onPressed: _hasNextEpisode
                ? () => _switchToEpisode(_currentIndex + 1, autoPlay: _isPlaying)
                : null,
            iconAlignment: IconAlignment.end,
            icon: const Icon(Icons.chevron_right_rounded, size: 18),
            label: Text(
              _isMm ? 'နောက်အခန်း' : 'Next',
              style: const TextStyle(fontSize: 12),
            ),
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShadowingPauseBanner(ColorScheme colors) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      color: Colors.teal.withValues(alpha: 0.14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.record_voice_over_rounded, size: 16, color: Colors.teal),
          const SizedBox(width: 8),
          Text(
            _isMm
                ? '🗣️ အသံထွက် လိုက်ပြောကြည့်ပါ...'
                : '🗣️ Repeat the sentence aloud...',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: Colors.teal,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScriptPreviewBanner(ColorScheme colors) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      color: Colors.indigo.withValues(alpha: 0.1),
      child: Row(
        children: [
          const Icon(Icons.graphic_eq_rounded, size: 18, color: Colors.indigo),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _isMm
                  ? 'အသံဖိုင် မကြာမီ ထည့်သွင်းပေးပါမည် · စကားပြောစာသား၊ ဝေါဟာရနှင့် Quiz ကို ယခုလေ့လာနိုင်ပါသည်။'
                  : 'Audio coming soon · You can study the transcript, vocabulary & quiz now.',
              style: TextStyle(fontSize: 12, color: colors.onSurface),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner(ColorScheme colors) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      color: colors.errorContainer,
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, size: 18, color: colors.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _errorMessage!,
              style: TextStyle(fontSize: 12, color: colors.onErrorContainer),
            ),
          ),
          TextButton(
            onPressed: _loadAudioSource,
            child: Text(_isMm ? 'ပြန်စမ်းရန်' : 'Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildTranscriptTab(ColorScheme colors) {
    return Column(
      children: [
        _buildDisplayToggleBar(colors),
        Expanded(
          child: _displayPrefs.listeningOnlyMode
              ? _buildListeningOnlyView(colors)
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
                  itemCount: _episode.transcript.length,
                  itemBuilder: (context, index) {
                    return _buildDialogueBubble(index, colors);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildDisplayToggleBar(ColorScheme colors) {
    final prefs = _displayPrefs;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 7, 12, 7),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        border: Border(
          bottom: BorderSide(
            color: colors.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            // Listening-only quick toggle
            FilterChip(
              avatar: Icon(
                prefs.listeningOnlyMode
                    ? Icons.visibility_off_rounded
                    : Icons.headphones_rounded,
                size: 16,
              ),
              label: Text(
                _isMm ? 'စာတန်းဖျောက်' : 'Listen Only',
                style: const TextStyle(fontSize: 11.5),
              ),
              selected: prefs.listeningOnlyMode,
              onSelected: (selected) {
                setState(() {
                  _displayPrefs =
                      _displayPrefs.copyWith(listeningOnlyMode: selected);
                });
              },
            ),
            const SizedBox(width: 6),
            // Shadowing Pause Mode toggle
            if (_episode.hasAudio) ...[
              FilterChip(
                avatar: const Icon(Icons.record_voice_over_rounded, size: 15),
                label: Text(
                  _isMm ? 'လိုက်ပြောရန် ခဏရပ်' : 'Shadow Pause',
                  style: const TextStyle(fontSize: 11.5),
                ),
                selected: _shadowingPauseEnabled,
                onSelected: (selected) {
                  _shadowResumeTimer?.cancel();
                  setState(() {
                    _shadowingPauseEnabled = selected;
                    _isShadowingPaused = false;
                    _lastShadowPausedLine = -1;
                  });
                },
              ),
              const SizedBox(width: 6),
            ],
            // Font size controls (A- / A+)
            ActionChip(
              label: const Text('A-', style: TextStyle(fontSize: 11.5)),
              onPressed: prefs.fontScale <= 0.86
                  ? null
                  : () => _updateDisplayPrefs(
                        prefs.copyWith(fontScale: prefs.fontScale - 0.1),
                      ),
            ),
            const SizedBox(width: 4),
            ActionChip(
              label: const Text('A+', style: TextStyle(fontSize: 11.5)),
              onPressed: prefs.fontScale >= 1.39
                  ? null
                  : () => _updateDisplayPrefs(
                        prefs.copyWith(fontScale: prefs.fontScale + 0.1),
                      ),
            ),
            const SizedBox(width: 8),
            // Script mode selector
            ChoiceChip(
              label: Text(
                _isMm ? 'ပါဠိ: မြန်မာ' : 'Pāḷi: MM',
                style: const TextStyle(fontSize: 11.5),
              ),
              selected: !prefs.listeningOnlyMode &&
                  prefs.scriptMode == PodcastScriptMode.mm,
              onSelected: (_) => _updateDisplayPrefs(
                prefs.copyWith(
                  scriptMode: PodcastScriptMode.mm,
                  listeningOnlyMode: false,
                ),
              ),
            ),
            const SizedBox(width: 6),
            ChoiceChip(
              label: const Text('Roman', style: TextStyle(fontSize: 11.5)),
              selected: !prefs.listeningOnlyMode &&
                  prefs.scriptMode == PodcastScriptMode.roman,
              onSelected: (_) => _updateDisplayPrefs(
                prefs.copyWith(
                  scriptMode: PodcastScriptMode.roman,
                  listeningOnlyMode: false,
                ),
              ),
            ),
            const SizedBox(width: 6),
            ChoiceChip(
              label: Text(
                _isMm ? 'ပါဠိ ၂ မျိုး' : 'Both Scripts',
                style: const TextStyle(fontSize: 11.5),
              ),
              selected: !prefs.listeningOnlyMode &&
                  prefs.scriptMode == PodcastScriptMode.both,
              onSelected: (_) => _updateDisplayPrefs(
                prefs.copyWith(
                  scriptMode: PodcastScriptMode.both,
                  listeningOnlyMode: false,
                ),
              ),
            ),
            const SizedBox(width: 8),
            // Translation mode selector
            ChoiceChip(
              label: Text(
                _isMm ? 'မြန်မာပြန်' : 'MM Trans',
                style: const TextStyle(fontSize: 11.5),
              ),
              selected: !prefs.listeningOnlyMode &&
                  prefs.translationMode == PodcastTranslationMode.mm,
              onSelected: (_) => _updateDisplayPrefs(
                prefs.copyWith(
                  translationMode: PodcastTranslationMode.mm,
                  listeningOnlyMode: false,
                ),
              ),
            ),
            const SizedBox(width: 6),
            ChoiceChip(
              label: const Text('English', style: TextStyle(fontSize: 11.5)),
              selected: !prefs.listeningOnlyMode &&
                  prefs.translationMode == PodcastTranslationMode.en,
              onSelected: (_) => _updateDisplayPrefs(
                prefs.copyWith(
                  translationMode: PodcastTranslationMode.en,
                  listeningOnlyMode: false,
                ),
              ),
            ),
            const SizedBox(width: 6),
            ChoiceChip(
              label: Text(
                _isMm ? 'ဘာသာ ၂ မျိုး' : 'MM + EN',
                style: const TextStyle(fontSize: 11.5),
              ),
              selected: !prefs.listeningOnlyMode &&
                  prefs.translationMode == PodcastTranslationMode.both,
              onSelected: (_) => _updateDisplayPrefs(
                prefs.copyWith(
                  translationMode: PodcastTranslationMode.both,
                  listeningOnlyMode: false,
                ),
              ),
            ),
            const SizedBox(width: 6),
            ChoiceChip(
              label: Text(
                _isMm ? 'ဘာသာပြန်ဖျောက်' : 'No Trans',
                style: const TextStyle(fontSize: 11.5),
              ),
              selected: !prefs.listeningOnlyMode &&
                  prefs.translationMode == PodcastTranslationMode.hidden,
              onSelected: (_) => _updateDisplayPrefs(
                prefs.copyWith(
                  translationMode: PodcastTranslationMode.hidden,
                  listeningOnlyMode: false,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildListeningOnlyView(ColorScheme colors) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.indigo.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.headphones_rounded,
                size: 46,
                color: Colors.indigo,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _isMm
                  ? 'နားထောင်စွမ်းရည် လေ့ကျင့်မှု Mode'
                  : 'Listening Practice Mode',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _isMm
                  ? 'စာတန်းမကြည့်ဘဲ အသံကို အာရုံစိုက်နားထောင်ပြီး ဘယ်လောက်နားလည်လဲ စမ်းသပ်ပါ။'
                  : 'Focus purely on the spoken Pāḷi audio without reading the transcript.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 18),
            FilledButton.tonalIcon(
              onPressed: () {
                setState(() {
                  _displayPrefs =
                      _displayPrefs.copyWith(listeningOnlyMode: false);
                });
              },
              icon: const Icon(Icons.visibility_rounded, size: 18),
              label: Text(
                _isMm ? 'စာတန်း ပြန်ဖွင့်ကြည့်ရန်' : 'Show Transcript',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDialogueBubble(int index, ColorScheme colors) {
    final line = _episode.transcript[index];
    final speaker = _episode.speakerById(line.speakerId);
    final isRight = speaker?.side == 'right';
    final isActive = index == _activeLineIndex;
    final speakerName = speaker != null
        ? speaker.displayName(_isMm)
        : (_isMm && line.speakerMm.isNotEmpty
            ? line.speakerMm
            : line.speakerRoman);
    final accent = isRight ? Colors.indigo : Colors.teal;
    final scale = _displayPrefs.fontScale;
    final isSaved = widget.savedWords.contains(line.paliRoman);

    return Padding(
      key: _lineKeys[index],
      padding: EdgeInsets.only(
        bottom: 10,
        left: isRight ? 18 : 0,
        right: isRight ? 0 : 18,
      ),
      child: Material(
        color: isActive
            ? accent.withValues(alpha: 0.14)
            : colors.surfaceContainerLow,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: Radius.circular(isRight ? 16 : 4),
          bottomRight: Radius.circular(isRight ? 4 : 16),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _tapLine(index),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 8, 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(16),
                topRight: const Radius.circular(16),
                bottomLeft: Radius.circular(isRight ? 16 : 4),
                bottomRight: Radius.circular(isRight ? 4 : 16),
              ),
              border: Border.all(
                color: isActive ? accent : accent.withValues(alpha: 0.25),
                width: isActive ? 1.6 : 1.0,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 11,
                      backgroundColor: accent,
                      child: Text(
                        speakerName.isNotEmpty
                            ? speakerName.substring(0, 1)
                            : '?',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        speakerName,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                    ),
                    if (isActive &&
                        _playbackMode == PodcastPlaybackMode.loopLine)
                      Padding(
                        padding: const EdgeInsets.only(right: 2),
                        child: Icon(
                          Icons.repeat_one_rounded,
                          size: 16,
                          color: accent,
                        ),
                      ),
                    IconButton(
                      tooltip: _isMm
                          ? 'စကားလုံး အဓိပ္ပာယ်ကြည့်ရန်'
                          : 'Look up words',
                      icon: Icon(
                        Icons.menu_book_outlined,
                        size: 17,
                        color: colors.primary,
                      ),
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(),
                      padding: const EdgeInsets.all(4),
                      onPressed: () => _openWordLookup(line),
                    ),
                    IconButton(
                      tooltip: isSaved
                          ? (_isMm ? 'သိမ်းထားပြီး' : 'Saved')
                          : (_isMm ? 'ဝါကျသိမ်းရန်' : 'Save sentence'),
                      icon: Icon(
                        isSaved
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        size: 17,
                        color: isSaved
                            ? colors.primary
                            : colors.onSurfaceVariant,
                      ),
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(),
                      padding: const EdgeInsets.all(4),
                      onPressed: () {
                        widget.onSavedWordToggle(
                          VocabItem(
                            paliMm: line.paliMm,
                            paliRoman: line.paliRoman,
                            translateMm: line.meaningMm,
                            translateEn: line.meaningEn,
                          ),
                        );
                        setState(() {});
                      },
                    ),
                    IconButton(
                      tooltip: _isMm ? 'ဝါကျမျှဝေရန်' : 'Share sentence',
                      icon: Icon(
                        Icons.share_outlined,
                        size: 16,
                        color: colors.onSurfaceVariant,
                      ),
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(),
                      padding: const EdgeInsets.all(4),
                      onPressed: () => _shareLineQuote(line),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (_displayPrefs.showPaliMm && line.paliMm.isNotEmpty)
                  Text(
                    line.paliMm,
                    style: TextStyle(
                      fontSize: 15.5 * scale,
                      height: 1.45,
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                if (_displayPrefs.showPaliRoman &&
                    line.paliRoman.isNotEmpty) ...[
                  if (_displayPrefs.showPaliMm) const SizedBox(height: 3),
                  Text(
                    line.paliRoman,
                    style: TextStyle(
                      fontSize: 14 * scale,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                      color: isActive
                          ? accent
                          : colors.onSurface.withValues(alpha: 0.85),
                    ),
                  ),
                ],
                if (_displayPrefs.showMeaningMm &&
                    line.meaningMm.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    line.meaningMm,
                    style: TextStyle(
                      fontSize: 13 * scale,
                      height: 1.4,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
                if (_displayPrefs.showMeaningEn &&
                    line.meaningEn.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    line.meaningEn,
                    style: TextStyle(
                      fontSize: 12.5 * scale,
                      fontStyle: FontStyle.italic,
                      color: colors.onSurfaceVariant.withValues(alpha: 0.85),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVocabTab(ColorScheme colors) {
    final vocabList = _episode.vocab;
    if (vocabList.isEmpty) {
      return Center(
        child: Text(
          _isMm ? 'ဝေါဟာရစာရင်း မရှိသေးပါ။' : 'No vocabulary listed yet.',
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      itemCount: vocabList.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final v = vocabList[index];
        final isSaved = widget.savedWords.contains(v.paliRoman);
        final vocabItem = VocabItem(
          paliMm: v.paliMm,
          paliRoman: v.paliRoman,
          translateMm: v.meaningMm,
          translateEn: v.meaningEn,
        );
        return Card(
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: colors.outlineVariant.withValues(alpha: 0.55),
            ),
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
                            v.paliMm,
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            v.paliRoman,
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
                          : (_isMm ? 'ဝေါဟာရသိမ်းရန်' : 'Save word'),
                      icon: Icon(
                        isSaved
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        color:
                            isSaved ? colors.primary : colors.onSurfaceVariant,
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
                  v.meaningMm,
                  style: TextStyle(fontSize: 13, color: colors.onSurfaceVariant),
                ),
                Text(
                  v.meaningEn,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontStyle: FontStyle.italic,
                    color: colors.onSurfaceVariant.withValues(alpha: 0.85),
                  ),
                ),
                if (v.linkedCategoryId != null) ...[
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () =>
                          _openLinkedCategory(v.linkedCategoryId!),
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
      },
    );
  }

  Widget _buildQuizTab(ColorScheme colors) {
    final questions = _episode.quiz;
    if (questions.isEmpty) {
      return Center(
        child: Text(
          _isMm ? 'မေးခွန်းတို မရှိသေးပါ။' : 'No quiz questions yet.',
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
      );
    }

    final answeredAll = _quizAnswers.length == questions.length;
    var correctCount = 0;
    for (var i = 0; i < questions.length; i++) {
      if (_quizAnswers[i] == questions[i].correctIndex) {
        correctCount++;
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        for (var qIndex = 0; qIndex < questions.length; qIndex++) ...[
          _buildQuizCard(qIndex, questions[qIndex], colors),
          const SizedBox(height: 12),
        ],
        if (answeredAll)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.green.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.green.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                const Icon(Icons.emoji_events_rounded, color: Colors.green),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _isMm
                        ? 'ရမှတ်: $correctCount / ${questions.length} မှန်ကန်ပါသည်!'
                        : 'Score: $correctCount / ${questions.length} correct!',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _quizAnswers.clear()),
                  child: Text(_isMm ? 'ပြန်ဖြေရန်' : 'Retry'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildQuizCard(
    int qIndex,
    PaliPodcastQuizQuestion q,
    ColorScheme colors,
  ) {
    final selected = _quizAnswers[qIndex];
    final hasAnswered = selected != null;
    final options = q.options(_isMm);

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
            Text(
              '${qIndex + 1}. ${q.question(_isMm)}',
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            for (var optIdx = 0; optIdx < options.length; optIdx++) ...[
              _buildQuizOptionTile(
                qIndex: qIndex,
                optIdx: optIdx,
                label: options[optIdx],
                correctIndex: q.correctIndex,
                selected: selected,
                colors: colors,
              ),
              const SizedBox(height: 6),
            ],
            if (hasAnswered && q.explanation(_isMm).isNotEmpty) ...[
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.secondaryContainer.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  q.explanation(_isMm),
                  style: TextStyle(
                    fontSize: 12.5,
                    color: colors.onSecondaryContainer,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildQuizOptionTile({
    required int qIndex,
    required int optIdx,
    required String label,
    required int correctIndex,
    required int? selected,
    required ColorScheme colors,
  }) {
    final hasAnswered = selected != null;
    final isSelected = selected == optIdx;
    final isCorrect = optIdx == correctIndex;

    Color? bg;
    Color border = colors.outlineVariant.withValues(alpha: 0.6);
    IconData? trailing;
    Color? trailingColor;

    if (hasAnswered) {
      if (isCorrect) {
        bg = Colors.green.withValues(alpha: 0.14);
        border = Colors.green;
        trailing = Icons.check_circle_rounded;
        trailingColor = Colors.green;
      } else if (isSelected) {
        bg = colors.errorContainer.withValues(alpha: 0.7);
        border = colors.error;
        trailing = Icons.cancel_rounded;
        trailingColor = colors.error;
      }
    }

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: hasAnswered
          ? null
          : () {
              setState(() => _quizAnswers[qIndex] = optIdx);
              if (_quizAnswers.length == _episode.quiz.length) {
                _markCompleted();
              }
            },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: bg ?? colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: border),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: isSelected || (hasAnswered && isCorrect)
                      ? FontWeight.w700
                      : FontWeight.w500,
                ),
              ),
            ),
            if (trailing != null)
              Icon(trailing, size: 18, color: trailingColor),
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
    final modeActive = _playbackMode != PodcastPlaybackMode.off;

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
        decoration: BoxDecoration(
          color: colors.surfaceContainer,
          border: Border(
            top: BorderSide(
              color: colors.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text(
                  _formatDuration(_position),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: colors.onSurfaceVariant,
                  ),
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
                  style: TextStyle(
                    fontSize: 11.5,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                PopupMenuButton<double>(
                  tooltip: _isMm ? 'အနှေးအမြန်ချိန်ရန်' : 'Playback speed',
                  initialValue: _playbackSpeed,
                  onSelected: _setSpeed,
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 0.75, child: Text('0.75× (Slow)')),
                    PopupMenuItem(value: 0.85, child: Text('0.85× (Practice)')),
                    PopupMenuItem(value: 1.0, child: Text('1.0× (Normal)')),
                    PopupMenuItem(value: 1.25, child: Text('1.25× (Fast)')),
                  ],
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: colors.secondaryContainer.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$_playbackSpeed×',
                      style: TextStyle(
                        fontSize: 12,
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
                      tooltip: _isMm ? 'ရှေ့ဝါကျ' : 'Previous line',
                      icon: const Icon(Icons.skip_previous_rounded, size: 22),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _jumpLine(-1),
                    ),
                    IconButton(
                      tooltip: '-5s',
                      icon: const Icon(Icons.replay_5_rounded, size: 22),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _skipBy(-5),
                    ),
                    const SizedBox(width: 2),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        shape: const CircleBorder(),
                        padding: const EdgeInsets.all(12),
                      ),
                      onPressed: _togglePlayPause,
                      child: _isBuffering
                          ? SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: colors.onPrimary,
                              ),
                            )
                          : Icon(
                              _isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 26,
                            ),
                    ),
                    const SizedBox(width: 2),
                    IconButton(
                      tooltip: '+5s',
                      icon: const Icon(Icons.forward_5_rounded, size: 22),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _skipBy(5),
                    ),
                    IconButton(
                      tooltip: _isMm ? 'နောက်ဝါကျ' : 'Next line',
                      icon: const Icon(Icons.skip_next_rounded, size: 22),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _jumpLine(1),
                    ),
                  ],
                ),
                // Playback Mode cycle: Normal -> Loop Episode -> Auto-Next -> Loop Line
                Tooltip(
                  message: _playbackMode.label(_isMm),
                  child: InkWell(
                    key: const Key('podcast_playback_mode_btn'),
                    borderRadius: BorderRadius.circular(10),
                    onTap: _cyclePlaybackMode,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: modeActive
                            ? colors.primary
                            : colors.secondaryContainer.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        _playbackMode.icon,
                        size: 20,
                        color: modeActive
                            ? colors.onPrimary
                            : colors.onSecondaryContainer,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
