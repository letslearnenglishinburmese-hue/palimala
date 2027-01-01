import 'dart:async';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../app_data.dart';
import '../main.dart' show AppLanguage, appData;
import '../models/pali_song_models.dart';
import '../services/pali_songs_service.dart';
import '../widgets/lyric_share_dialog.dart';
import '../widgets/tap_to_lookup_text.dart';
import 'pali_song_quiz_screen.dart';
import 'sub_category_screen.dart';

enum _SongRepeatMode { songLoop, autoNext, lineLoop, off }

class _SectionLoopSpan {
  final int blockStartIndex;
  final String label;
  final int startMs;
  final int endMs;

  const _SectionLoopSpan({
    required this.blockStartIndex,
    required this.label,
    required this.startMs,
    required this.endMs,
  });
}

/// Interactive Pāḷi song player with synced lyrics, tap-to-replay, display
/// toggles, shadowing speed, full-song / auto-next / section / single-line
/// loop, same-level & favorites playlist skip, sleep timer, background
/// playback with lock-screen controls, lyric quote card sharing, word lookup,
/// fill-in-the-blank quiz, and key spoken patterns linked to Pali Bank lessons.
class PaliSongPlayerScreen extends StatefulWidget {
  final PaliSong song;
  final List<PaliSong>? playlist;
  final int initialIndex;
  final AppLanguage currentLang;
  final VoidCallback onLanguageToggle;
  final Set<String> savedWords;
  final ValueChanged<VocabItem> onSavedWordToggle;

  const PaliSongPlayerScreen({
    super.key,
    required this.song,
    this.playlist,
    this.initialIndex = 0,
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
  late List<PaliSong> _playlist;
  late int _currentIndex;
  late List<GlobalKey> _lineKeys;
  final GlobalKey _patternsSectionKey = GlobalKey();

  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration?>? _durationSub;
  StreamSubscription<PlayerState>? _playerStateSub;

  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _isPlaying = false;
  bool _isBuffering = true;
  String? _errorMessage;

  // Offline cache & favorites state
  bool _isCached = false;
  bool _isFavorite = false;
  double? _downloadProgress;

  // Shadowing, section loop & repeat controls
  double _playbackSpeed = 1.0;
  _SongRepeatMode _repeatMode = _SongRepeatMode.songLoop;
  _SectionLoopSpan? _activeSectionLoop;
  int _activeLineIndex = -1;
  bool _isSeekingLoop = false;

  // Sleep timer state
  Timer? _sleepTimer;
  int _sleepRemainingSec = 0;
  bool _stopAtSongEnd = false;

  // Display toggles
  bool _showPaliMm = true;
  bool _showPaliRoman = true;
  bool _showMeaningMm = true;
  bool _showMeaningEn = true;

  bool get _isMm => widget.currentLang == AppLanguage.myanmar;
  PaliSong get _song => _playlist[_currentIndex];
  bool get _hasSiblings => _playlist.length > 1;
  bool get _loopActiveLine => _repeatMode == _SongRepeatMode.lineLoop;
  bool get _hasSleepTimer => _sleepRemainingSec > 0 || _stopAtSongEnd;

  @override
  void initState() {
    super.initState();
    final incoming = widget.playlist;
    if (incoming != null && incoming.isNotEmpty) {
      _playlist = incoming;
      _currentIndex = widget.initialIndex.clamp(0, incoming.length - 1);
    } else {
      _playlist = [widget.song];
      _currentIndex = 0;
    }
    _duration = _song.duration;
    _lineKeys = List.generate(_song.lyrics.length, (_) => GlobalKey());
    _loadFavoriteState();
    _initAudio();
  }

  Future<void> _loadFavoriteState() async {
    final favs = await PaliSongsService.getFavoriteSongIds();
    if (!mounted) return;
    setState(() => _isFavorite = favs.contains(_song.id));
  }

  Future<void> _toggleFavorite() async {
    final added = await PaliSongsService.toggleFavoriteSong(_song.id);
    if (!mounted) return;
    setState(() => _isFavorite = added);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 1),
        content: Text(
          added
              ? (_isMm ? 'အကြိုက်ဆုံးစာရင်းထဲ ထည့်ပြီးပါပြီ' : 'Added to favorites')
              : (_isMm ? 'အကြိုက်ဆုံးစာရင်းမှ ဖြုတ်ပြီးပါပြီ' : 'Removed from favorites'),
        ),
      ),
    );
  }

  MediaItem _buildMediaItem(PaliSong song) {
    return MediaItem(
      id: 'song_${song.id}',
      album: 'Pali Bank · Pāḷi Songs',
      title: _isMm ? song.titleMm : song.titleRoman,
      artist: '${song.levelLabel(_isMm)} · ${song.genre}',
      duration: song.duration > Duration.zero ? song.duration : null,
    );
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
        _handleTrackCompleted();
      }
    });

    await _loadAudioSource();
  }

  void _handleTrackCompleted() {
    if (_stopAtSongEnd) {
      setState(() => _stopAtSongEnd = false);
      _player.seek(Duration.zero);
      _player.pause();
      return;
    }
    switch (_repeatMode) {
      case _SongRepeatMode.songLoop:
        _player.seek(Duration.zero);
        _player.play();
      case _SongRepeatMode.autoNext:
        if (_hasSiblings) {
          _switchSongByOffset(1);
        } else {
          _player.seek(Duration.zero);
          _player.play();
        }
      case _SongRepeatMode.lineLoop:
      case _SongRepeatMode.off:
        _player.seek(Duration.zero);
        _player.pause();
    }
  }

  Future<void> _loadAudioSource({bool autoPlay = false}) async {
    try {
      final currentSong = _song;
      final cachedPath = await PaliSongsService.getCachedAudioPath(currentSong);
      if (!mounted || _song.id != currentSong.id) return;
      setState(() => _isCached = cachedPath != null);

      final mediaTag = _buildMediaItem(currentSong);
      if (cachedPath != null) {
        await _player.setAudioSource(
          AudioSource.file(cachedPath, tag: mediaTag),
        );
      } else {
        await _player.setAudioSource(
          AudioSource.uri(Uri.parse(currentSong.audioUrl), tag: mediaTag),
        );
      }
      await _player.setSpeed(_playbackSpeed);
      if (autoPlay && mounted && _song.id == currentSong.id) {
        await _player.play();
      }
      if (mounted && _song.id == currentSong.id) {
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

  Future<void> _switchSongByOffset(int delta) async {
    if (!_hasSiblings) return;
    final nextIndex = (_currentIndex + delta) % _playlist.length;
    final resolvedIndex = nextIndex < 0 ? nextIndex + _playlist.length : nextIndex;
    await _player.stop();
    if (!mounted) return;
    setState(() {
      _currentIndex = resolvedIndex;
      _lineKeys = List.generate(_song.lyrics.length, (_) => GlobalKey());
      _position = Duration.zero;
      _duration = _song.duration;
      _activeLineIndex = -1;
      _activeSectionLoop = null;
      _isBuffering = true;
      _errorMessage = null;
      _downloadProgress = null;
      _isCached = false;
    });
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    await _loadFavoriteState();
    await _loadAudioSource(autoPlay: true);
  }

  void _cycleRepeatMode() {
    setState(() {
      _activeSectionLoop = null;
      switch (_repeatMode) {
        case _SongRepeatMode.songLoop:
          _repeatMode = _hasSiblings
              ? _SongRepeatMode.autoNext
              : _SongRepeatMode.lineLoop;
        case _SongRepeatMode.autoNext:
          _repeatMode = _SongRepeatMode.lineLoop;
        case _SongRepeatMode.lineLoop:
          _repeatMode = _SongRepeatMode.off;
        case _SongRepeatMode.off:
          _repeatMode = _SongRepeatMode.songLoop;
      }
    });
    final msg = switch (_repeatMode) {
      _SongRepeatMode.songLoop =>
        _isMm ? 'တစ်ပုဒ်လုံး အလိုလို ပြန်ကျော့ဖွင့်မည်' : 'Repeating full song',
      _SongRepeatMode.autoNext =>
        _isMm
            ? 'ပြီးရင် နောက်တစ်ပုဒ် အလိုအလျောက် ဆက်ဖွင့်မည်'
            : 'Auto-playing next song',
      _SongRepeatMode.lineLoop =>
        _isMm ? 'လက်ရှိစာကြောင်း ထပ်ကျော့ဖွင့်မည်' : 'Repeating current line',
      _SongRepeatMode.off =>
        _isMm ? 'ထပ်ကျော့ဖွင့်ခြင်း ပိတ်လိုက်ပါပြီ' : 'Repeat off',
    };
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(duration: const Duration(seconds: 1), content: Text(msg)),
    );
  }

  Future<void> _toggleSectionLoop(_SectionLoopSpan span) async {
    final isSame = _activeSectionLoop?.blockStartIndex == span.blockStartIndex;
    if (isSame) {
      setState(() => _activeSectionLoop = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 1),
          content: Text(
            _isMm ? 'အပိုင်းလိုက် ထပ်ကျော့မှု ပိတ်လိုက်ပါပြီ' : 'Section loop off',
          ),
        ),
      );
      return;
    }

    setState(() {
      _activeSectionLoop = span;
      if (_repeatMode == _SongRepeatMode.lineLoop) {
        _repeatMode = _SongRepeatMode.songLoop;
      }
    });
    await _player.seek(Duration(milliseconds: span.startMs));
    if (!_isPlaying) {
      await _player.play();
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 1),
        content: Text(
          _isMm
              ? '${span.label} အပိုင်းကို ထပ်ကျော့ဖွင့်နေပါသည်'
              : 'Looping ${span.label}',
        ),
      ),
    );
  }

  // ── Sleep Timer ────────────────────────────────────────────────────────────

  void _setSleepTimerMinutes(int minutes) {
    _sleepTimer?.cancel();
    setState(() {
      _stopAtSongEnd = false;
      _sleepRemainingSec = minutes * 60;
    });
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_sleepRemainingSec <= 1) {
        timer.cancel();
        setState(() => _sleepRemainingSec = 0);
        _player.pause();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isMm
                  ? 'Sleep Timer ပြည့်၍ သီချင်းရပ်နားလိုက်ပါပြီ'
                  : 'Sleep timer ended — playback paused',
            ),
          ),
        );
      } else {
        setState(() => _sleepRemainingSec--);
      }
    });
  }

  void _cancelSleepTimer() {
    _sleepTimer?.cancel();
    setState(() {
      _sleepRemainingSec = 0;
      _stopAtSongEnd = false;
    });
  }

  void _showSleepTimerSheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isMm ? 'အိပ်ရာဝင် Sleep Timer' : 'Sleep Timer',
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                for (final mins in [10, 20, 30])
                  ListTile(
                    leading: const Icon(Icons.timer_outlined),
                    title: Text(_isMm ? '$mins မိနစ်' : '$mins minutes'),
                    onTap: () {
                      Navigator.pop(ctx);
                      _setSleepTimerMinutes(mins);
                    },
                  ),
                ListTile(
                  leading: const Icon(Icons.music_off_rounded),
                  title: Text(
                    _isMm ? 'ဒီသီချင်းဆုံးရင် ရပ်မည်' : 'End of current song',
                  ),
                  trailing: _stopAtSongEnd ? const Icon(Icons.check_rounded) : null,
                  onTap: () {
                    Navigator.pop(ctx);
                    _sleepTimer?.cancel();
                    setState(() {
                      _sleepRemainingSec = 0;
                      _stopAtSongEnd = true;
                    });
                  },
                ),
                if (_hasSleepTimer)
                  ListTile(
                    leading: Icon(
                      Icons.close_rounded,
                      color: Theme.of(ctx).colorScheme.error,
                    ),
                    title: Text(
                      _isMm ? 'Sleep Timer ပိတ်မည်' : 'Turn off timer',
                      style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _cancelSleepTimer();
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatSleepBadge() {
    if (_stopAtSongEnd) return 'END';
    final mins = _sleepRemainingSec ~/ 60;
    final secs = _sleepRemainingSec % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  // ── Playback Position & Synced Lyrics ─────────────────────────────────────

  void _onPositionChanged(Duration pos) {
    if (!mounted) return;

    // Handle active section loop (e.g. Chorus loop)
    final sectionLoop = _activeSectionLoop;
    if (sectionLoop != null && _isPlaying && !_isSeekingLoop) {
      if (pos.inMilliseconds >= sectionLoop.endMs - 80) {
        _isSeekingLoop = true;
        _player
            .seek(Duration(milliseconds: sectionLoop.startMs))
            .whenComplete(() => _isSeekingLoop = false);
        return;
      }
    }

    // Handle single-line loop for shadowing practice
    if (_loopActiveLine &&
        _isPlaying &&
        !_isSeekingLoop &&
        _activeLineIndex >= 0 &&
        _activeLineIndex < _song.lyrics.length) {
      final line = _song.lyrics[_activeLineIndex];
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
    final lyrics = _song.lyrics;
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
    final line = _song.lyrics[index];
    setState(() {
      _activeLineIndex = index;
      if (_activeSectionLoop != null &&
          (line.startMs < _activeSectionLoop!.startMs ||
              line.startMs >= _activeSectionLoop!.endMs)) {
        _activeSectionLoop = null;
      }
    });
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
    final targetSong = _song;
    setState(() => _downloadProgress = 0.05);
    try {
      final path = await PaliSongsService.downloadSong(
        targetSong,
        onProgress: (p) {
          if (mounted && _song.id == targetSong.id) {
            setState(() => _downloadProgress = p);
          }
        },
      );
      if (!mounted || _song.id != targetSong.id) return;
      final resumePos = _position;
      final wasPlaying = _isPlaying;
      await _player.setAudioSource(
        AudioSource.file(path, tag: _buildMediaItem(targetSong)),
      );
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

  void _openLyricShare(PaliSongLyricLine line) {
    showDialog<void>(
      context: context,
      builder: (_) => LyricShareDialog(
        song: _song,
        line: line,
        isMyanmar: _isMm,
      ),
    );
  }

  void _openQuiz() {
    _player.pause();
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PaliSongQuizScreen(song: _song, isMyanmar: _isMm),
      ),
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
    _sleepTimer?.cancel();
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
    final song = _song;
    final trackLabel = _hasSiblings
        ? ' · ${_currentIndex + 1}/${_playlist.length}'
        : '';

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
              '${song.levelLabel(_isMm)}$trackLabel · ${song.genre}',
              style: TextStyle(fontSize: 11.5, color: colors.onSurfaceVariant),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: _isFavorite
                ? (_isMm ? 'အကြိုက်ဆုံးမှ ဖြုတ်ရန်' : 'Remove favorite')
                : (_isMm ? 'အကြိုက်ဆုံး မှတ်ရန်' : 'Add to favorites'),
            icon: Icon(
              _isFavorite
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              color: _isFavorite ? Colors.pink : null,
            ),
            onPressed: _toggleFavorite,
          ),
          IconButton(
            tooltip: _isMm ? 'Sleep Timer' : 'Sleep Timer',
            onPressed: _showSleepTimerSheet,
            icon: _hasSleepTimer
                ? Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _formatSleepBadge(),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                  )
                : const Icon(Icons.bedtime_outlined),
          ),
          IconButton(
            tooltip: _isMm ? 'ကွက်လပ်ဖြည့် Quiz' : 'Lyric Quiz',
            icon: const Icon(Icons.quiz_outlined),
            onPressed: _openQuiz,
          ),
          if (_downloadProgress != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    value: _downloadProgress,
                    strokeWidth: 2.4,
                  ),
                ),
              ),
            )
          else if (_isCached)
            Padding(
              padding: const EdgeInsets.only(right: 10),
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
                const SizedBox(height: 20),
                _buildQuizBannerCard(colors),
                if (song.keyPatterns.isNotEmpty) ...[
                  const SizedBox(height: 20),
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
    final lyrics = _song.lyrics;
    String? lastSection;

    for (var i = 0; i < lyrics.length; i++) {
      final line = lyrics[i];
      if (line.section.isNotEmpty && line.section != lastSection) {
        lastSection = line.section;
        // Compute contiguous section span for 1-tap Section Loop.
        var endIdx = i;
        while (endIdx + 1 < lyrics.length &&
            lyrics[endIdx + 1].section == line.section) {
          endIdx++;
        }
        final span = _SectionLoopSpan(
          blockStartIndex: i,
          label: line.section,
          startMs: lyrics[i].startMs,
          endMs: lyrics[endIdx].endMs,
        );
        final isLoopingThisSection =
            _activeSectionLoop?.blockStartIndex == i;

        items.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
            child: Row(
              children: [
                Text(
                  line.section.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: colors.primary,
                  ),
                ),
                const Spacer(),
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => _toggleSectionLoop(span),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isLoopingThisSection
                          ? colors.primary
                          : colors.surfaceContainerHighest.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.repeat_rounded,
                          size: 13,
                          color: isLoopingThisSection
                              ? colors.onPrimary
                              : colors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isLoopingThisSection
                              ? (_isMm ? 'အပိုင်းကျော့နေသည်' : 'Looping')
                              : (_isMm ? 'အပိုင်းကျော့' : 'Loop section'),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isLoopingThisSection
                                ? colors.onPrimary
                                : colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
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
                padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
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
                            size: 18,
                            color: colors.primary,
                          ),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _openWordLookup(line),
                        ),
                        IconButton(
                          tooltip: _isMm
                              ? 'စာသားကတ် မျှဝေရန်'
                              : 'Share lyric card',
                          icon: Icon(
                            Icons.share_outlined,
                            size: 17,
                            color: colors.onSurfaceVariant,
                          ),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _openLyricShare(line),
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

  Widget _buildQuizBannerCard(ColorScheme colors) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.primary.withValues(alpha: 0.3)),
      ),
      child: InkWell(
        onTap: _openQuiz,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                colors.primaryContainer.withValues(alpha: 0.65),
                colors.secondaryContainer.withValues(alpha: 0.5),
              ],
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.quiz_rounded,
                  color: colors.onPrimary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isMm
                          ? 'သီချင်းစာသား ကွက်လပ်ဖြည့် စစ်ဆေးမည်'
                          : 'Lyric Fill-in-the-Blank Quiz',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _isMm
                          ? 'ဒီသီချင်းထဲက အဓိကပါဠိစကားလုံး ၅ ခုကို ပြန်စစ်ပါ'
                          : 'Test your recall of 5 key Pāḷi words from this song',
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.onPrimaryContainer.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: colors.onPrimaryContainer,
              ),
            ],
          ),
        ),
      ),
    );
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
        for (final pattern in _song.keyPatterns) ...[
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
                    if (_hasSiblings)
                      IconButton(
                        key: const Key('song_skip_previous_button'),
                        tooltip: _isMm
                            ? 'အဆင့်တူ ရှေ့သီချင်း'
                            : 'Previous song in playlist',
                        icon: const Icon(Icons.skip_previous_rounded),
                        onPressed: () => _switchSongByOffset(-1),
                      ),
                    IconButton(
                      tooltip: '-5s',
                      icon: const Icon(Icons.replay_5_rounded),
                      onPressed: () => _skipBy(-5),
                    ),
                    const SizedBox(width: 2),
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
                    const SizedBox(width: 2),
                    IconButton(
                      tooltip: '+5s',
                      icon: const Icon(Icons.forward_5_rounded),
                      onPressed: () => _skipBy(5),
                    ),
                    if (_hasSiblings)
                      IconButton(
                        key: const Key('song_skip_next_button'),
                        tooltip: _isMm
                            ? 'အဆင့်တူ နောက်သီချင်း'
                            : 'Next song in playlist',
                        icon: const Icon(Icons.skip_next_rounded),
                        onPressed: () => _switchSongByOffset(1),
                      ),
                  ],
                ),
                // Repeat mode cycle: Full Song Loop -> Auto-Next -> Single Line Loop -> Off
                IconButton.filledTonal(
                  key: const Key('song_repeat_mode_button'),
                  tooltip: switch (_repeatMode) {
                    _SongRepeatMode.songLoop =>
                      _isMm
                          ? 'တစ်ပုဒ်လုံး အလိုလို ပြန်ကျော့နေသည်'
                          : 'Repeating full song',
                    _SongRepeatMode.autoNext =>
                      _isMm
                          ? 'နောက်တစ်ပုဒ် အလိုအလျောက် ဆက်ဖွင့်မည်'
                          : 'Auto-next playlist',
                    _SongRepeatMode.lineLoop =>
                      _isMm
                          ? 'လက်ရှိစာကြောင်း ထပ်ကျော့နေသည်'
                          : 'Repeating current line',
                    _SongRepeatMode.off =>
                      _isMm ? 'ထပ်ကျော့ဖွင့်ရန်' : 'Repeat off',
                  },
                  style: IconButton.styleFrom(
                    backgroundColor: _repeatMode != _SongRepeatMode.off
                        ? colors.primary
                        : colors.secondaryContainer.withValues(alpha: 0.65),
                    foregroundColor: _repeatMode != _SongRepeatMode.off
                        ? colors.onPrimary
                        : colors.onSecondaryContainer,
                  ),
                  icon: Icon(
                    switch (_repeatMode) {
                      _SongRepeatMode.songLoop => Icons.repeat_rounded,
                      _SongRepeatMode.autoNext => Icons.playlist_play_rounded,
                      _SongRepeatMode.lineLoop => Icons.repeat_one_rounded,
                      _SongRepeatMode.off => Icons.repeat_rounded,
                    },
                  ),
                  onPressed: _cycleRepeatMode,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
