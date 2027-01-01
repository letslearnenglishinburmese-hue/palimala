import 'package:flutter/material.dart';

import '../app_data.dart';
import '../main.dart' show AppLanguage;
import '../models/pali_song_models.dart';
import '../services/pali_songs_service.dart';
import 'pali_song_player_screen.dart';

/// Hub screen for Pāḷi Learning Songs with Level & Theme filters, Genre tags,
/// and offline Cloudflare R2 audio caching.
class PaliSongsHubScreen extends StatefulWidget {
  final AppLanguage currentLang;
  final VoidCallback onLanguageToggle;
  final Set<String> savedWords;
  final ValueChanged<VocabItem> onSavedWordToggle;

  const PaliSongsHubScreen({
    super.key,
    required this.currentLang,
    required this.onLanguageToggle,
    required this.savedWords,
    required this.onSavedWordToggle,
  });

  @override
  State<PaliSongsHubScreen> createState() => _PaliSongsHubScreenState();
}

class _PaliSongsHubScreenState extends State<PaliSongsHubScreen> {
  List<PaliSong> _songs = const [];
  bool _loading = true;
  bool _refreshing = false;
  int? _selectedLevel; // null = all
  PaliSongTheme? _selectedTheme; // null = all
  bool _favoritesOnly = false;
  final Set<String> _favoriteIds = {};
  final Map<String, bool> _cachedMap = {};
  final Map<String, double> _downloadProgress = {};

  bool get _isMm => widget.currentLang == AppLanguage.myanmar;

  @override
  void initState() {
    super.initState();
    _loadSongs();
  }

  Future<void> _loadSongs({bool refreshRemote = false}) async {
    if (refreshRemote && mounted) {
      setState(() => _refreshing = true);
    }
    try {
      final manifest = await PaliSongsService.loadManifest(
        refreshRemote: refreshRemote,
      );
      final favorites = await PaliSongsService.getFavoriteSongIds();
      final cached = <String, bool>{};
      for (final song in manifest.songs) {
        cached[song.id] = await PaliSongsService.isSongCached(song);
      }
      if (!mounted) return;
      setState(() {
        _songs = manifest.songs;
        _favoriteIds
          ..clear()
          ..addAll(favorites);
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

  Future<void> _downloadSong(PaliSong song) async {
    if (_downloadProgress.containsKey(song.id)) return;
    setState(() => _downloadProgress[song.id] = 0.05);
    try {
      await PaliSongsService.downloadSong(
        song,
        onProgress: (p) {
          if (!mounted) return;
          setState(() => _downloadProgress[song.id] = p);
        },
      );
      if (!mounted) return;
      setState(() {
        _downloadProgress.remove(song.id);
        _cachedMap[song.id] = true;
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
      setState(() => _downloadProgress.remove(song.id));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isMm
                ? 'သီချင်းဒေါင်းလုဒ်မအောင်မြင်ပါ: $e'
                : 'Download failed: $e',
          ),
        ),
      );
    }
  }

  Future<void> _toggleFavorite(PaliSong song) async {
    final added = await PaliSongsService.toggleFavoriteSong(song.id);
    if (!mounted) return;
    setState(() {
      if (added) {
        _favoriteIds.add(song.id);
      } else {
        _favoriteIds.remove(song.id);
      }
    });
  }

  List<PaliSong> get _filteredSongs {
    return _songs.where((song) {
      if (_favoritesOnly && !_favoriteIds.contains(song.id)) return false;
      if (_selectedLevel != null && song.level != _selectedLevel) return false;
      if (_selectedTheme != null && song.theme != _selectedTheme) return false;
      return true;
    }).toList();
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

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final filtered = _filteredSongs;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isMm ? 'ပါဠိဂီတ' : 'Pāḷi Songs'),
        actions: [
          IconButton(
            tooltip: _isMm ? 'သီချင်းအသစ် စစ်ဆေးရန်' : 'Check for new songs',
            onPressed: _refreshing ? null : () => _loadSongs(refreshRemote: true),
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
              onRefresh: () => _loadSongs(refreshRemote: true),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: [
                  _buildHeroBanner(colors),
                  const SizedBox(height: 14),
                  _buildLevelFilterRow(colors),
                  const SizedBox(height: 8),
                  _buildThemeFilterRow(colors),
                  const SizedBox(height: 16),
                  if (filtered.isEmpty)
                    _buildEmptyState(colors)
                  else
                    for (final song in filtered) ...[
                      _buildSongCard(song, colors),
                      const SizedBox(height: 12),
                    ],
                ],
              ),
            ),
    );
  }

  Widget _buildHeroBanner(ColorScheme colors) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: [
            colors.primaryContainer.withValues(alpha: 0.9),
            colors.tertiaryContainer.withValues(alpha: 0.7),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: colors.primary.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.primary,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              Icons.music_note_rounded,
              color: colors.onPrimary,
              size: 28,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isMm
                      ? 'သံစဉ်ဖြင့် ပါဠိစကားပြော လေ့ကျင့်ပါ'
                      : 'Learn Spoken Pāḷi Through Music',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: colors.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _isMm
                      ? 'စာကြောင်းအလိုက် ထိနားထောင်ခြင်း၊ အနှေးချိန် လိုက်ဆိုခြင်းနှင့် ဝေါဟာရ ချက်ချင်းရှာဖွေနိုင်ပါသည်။'
                      : 'Tap lines to replay, slow down for shadowing, and tap any Pāḷi word for instant lookup.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: colors.onPrimaryContainer.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _levelChipLabel(int? lvl) {
    if (lvl == null) return _isMm ? 'အဆင့်အားလုံး' : 'All Levels';
    if (!_isMm) return 'Level $lvl';
    const mmDigits = {1: '၁', 2: '၂', 3: '၃'};
    return 'အဆင့် ${mmDigits[lvl] ?? lvl}';
  }

  Widget _buildLevelFilterRow(ColorScheme colors) {
    final levels = <int?>[null, 1, 2, 3];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          FilterChip(
            key: const Key('songs_favorites_filter_chip'),
            avatar: Icon(
              _favoritesOnly ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              size: 16,
              color: _favoritesOnly ? Colors.pink : null,
            ),
            label: Text(
              _isMm
                  ? 'အကြိုက်ဆုံး (${_favoriteIds.length})'
                  : 'Favorites (${_favoriteIds.length})',
            ),
            selected: _favoritesOnly,
            onSelected: (v) => setState(() => _favoritesOnly = v),
          ),
          const SizedBox(width: 8),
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

  Widget _buildThemeFilterRow(ColorScheme colors) {
    final themes = <PaliSongTheme?>[null, ...PaliSongTheme.values];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final theme in themes) ...[
            FilterChip(
              avatar: theme == null
                  ? null
                  : Icon(theme.icon, size: 16),
              label: Text(
                theme == null
                    ? (_isMm ? 'အကြောင်းအရာအားလုံး' : 'All Themes')
                    : theme.shortLabel(_isMm),
              ),
              selected: _selectedTheme == theme,
              onSelected: (_) => setState(() => _selectedTheme = theme),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState(ColorScheme colors) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      alignment: Alignment.center,
      child: Column(
        children: [
          Icon(
            Icons.library_music_outlined,
            size: 46,
            color: colors.onSurfaceVariant.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 10),
          Text(
            _isMm
                ? 'ရွေးချယ်ထားသော အဆင့်/အကြောင်းအရာအတွက် သီချင်းမရှိသေးပါ။'
                : 'No songs match this filter yet.',
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => setState(() {
              _favoritesOnly = false;
              _selectedLevel = null;
              _selectedTheme = null;
            }),
            child: Text(_isMm ? 'အားလုံးပြန်ပြရန်' : 'Show all songs'),
          ),
        ],
      ),
    );
  }

  Widget _buildSongCard(PaliSong song, ColorScheme colors) {
    final isCached = _cachedMap[song.id] ?? false;
    final progress = _downloadProgress[song.id];
    final lvlColor = _levelColor(song.level, colors);

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: InkWell(
        onTap: () async {
          final playlist = _favoritesOnly
              ? _filteredSongs
              : _songs.where((s) => s.level == song.level).toList();
          final initialIndex = playlist.indexWhere(
            (s) => s.id == song.id,
          );
          await Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => PaliSongPlayerScreen(
                song: song,
                playlist: playlist,
                initialIndex: initialIndex >= 0 ? initialIndex : 0,
                currentLang: widget.currentLang,
                onLanguageToggle: widget.onLanguageToggle,
                savedWords: widget.savedWords,
                onSavedWordToggle: widget.onSavedWordToggle,
              ),
            ),
          );
          // Refresh cache & favorite status after returning from player.
          final favorites = await PaliSongsService.getFavoriteSongIds();
          final updated = <String, bool>{};
          for (final s in playlist) {
            updated[s.id] = await PaliSongsService.isSongCached(s);
          }
          if (mounted) {
            setState(() {
              _favoriteIds
                ..clear()
                ..addAll(favorites);
              _cachedMap.addAll(updated);
            });
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: lvlColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.play_arrow_rounded,
                      color: lvlColor,
                      size: 32,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isMm ? song.titleMm : song.titleRoman,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: colors.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _isMm
                              ? '${song.titleRoman} · ${song.titleEn}'
                              : song.titleEn,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: _favoriteIds.contains(song.id)
                        ? (_isMm ? 'အကြိုက်ဆုံးမှ ဖြုတ်ရန်' : 'Remove favorite')
                        : (_isMm ? 'အကြိုက်ဆုံး မှတ်ရန်' : 'Add to favorites'),
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      _favoriteIds.contains(song.id)
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: _favoriteIds.contains(song.id)
                          ? Colors.pink
                          : colors.onSurfaceVariant,
                    ),
                    onPressed: () => _toggleFavorite(song),
                  ),
                  if (progress != null)
                    SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 2.6,
                      ),
                    )
                  else if (isCached)
                    Tooltip(
                      message: _isMm ? 'Offline သိမ်းပြီး' : 'Cached offline',
                      child: Icon(
                        Icons.offline_pin_rounded,
                        color: Colors.teal.shade600,
                      ),
                    )
                  else
                    IconButton(
                      tooltip: _isMm ? 'Offline သိမ်းရန်' : 'Download offline',
                      icon: const Icon(Icons.download_for_offline_outlined),
                      onPressed: () => _downloadSong(song),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _tagChip(
                    label: song.levelLabel(_isMm),
                    color: lvlColor,
                  ),
                  _tagChip(
                    label: song.theme.shortLabel(_isMm),
                    color: colors.secondary,
                    icon: song.theme.icon,
                  ),
                  _tagChip(
                    label: song.genre,
                    color: colors.tertiary,
                  ),
                  _tagChip(
                    label: '${song.formattedDuration()} · ${song.bpm} BPM',
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tagChip({
    required String label,
    required Color color,
    IconData? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
