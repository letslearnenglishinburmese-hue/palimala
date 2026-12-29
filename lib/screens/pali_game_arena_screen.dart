import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../app_data.dart';
import '../services/pali_chat_service.dart';
import '../services/pali_game_level_engine.dart';
import '../services/tts_service.dart';

/// Pāḷi Game Arena — 100% App-Data-driven progressive Level 1, 2, 3... hub.
///
/// Automatically grows whenever new lessons are downloaded via Data Update,
/// while excluding `pali_proverbs` and `pali_stories`.
class PaliGameArenaScreen extends StatefulWidget {
  final bool isMyanmar;

  const PaliGameArenaScreen({super.key, required this.isMyanmar});

  @override
  State<PaliGameArenaScreen> createState() => _PaliGameArenaScreenState();
}

class _PaliGameArenaScreenState extends State<PaliGameArenaScreen> {
  int _selectedTier = 0; // 0 = Beginner, 1 = Intermediate, 2 = Advanced
  Map<String, int> _starsById = const {};
  int _totalXp = 0;
  List<List<GameLevelStage>> _tierLevels = const [[], [], []];

  @override
  void initState() {
    super.initState();
    _rebuildLevels();
    appDataRevision.addListener(_onAppDataChanged);
    unawaited(_loadProgress());
  }

  @override
  void dispose() {
    appDataRevision.removeListener(_onAppDataChanged);
    super.dispose();
  }

  void _onAppDataChanged() {
    if (!mounted) return;
    setState(_rebuildLevels);
  }

  void _rebuildLevels() {
    _tierLevels = [
      PaliGameLevelEngine.buildLevelsForTier(0),
      PaliGameLevelEngine.buildLevelsForTier(1),
      PaliGameLevelEngine.buildLevelsForTier(2),
    ];
  }

  Future<void> _loadProgress() async {
    final allStages = _tierLevels.expand((e) => e).toList();
    final starEntries = await Future.wait(
      allStages.map(
        (s) async => MapEntry(s.id, await PaliChatService.getGameBestStars(s.id)),
      ),
    );
    final stats = await PaliChatService.getStreakAndXp();
    if (!mounted) return;
    setState(() {
      _starsById = Map<String, int>.fromEntries(starEntries);
      _totalXp = stats.xp;
    });
  }

  bool _isStageUnlocked(List<GameLevelStage> stages, int index) {
    if (index <= 0) return true;
    final prev = stages[index - 1];
    final prevStars = _starsById[prev.id] ?? 0;
    return prevStars >= 1;
  }

  Future<void> _launchStage(
    List<GameLevelStage> stages,
    int index,
  ) async {
    final stage = stages[index];
    final hasNext = index + 1 < stages.length;

    Widget screen;
    switch (stage.mode) {
      case PaliGameMode.wordMatch:
        screen = _WordMatchGameScreen(
          stage: stage,
          isMyanmar: widget.isMyanmar,
          hasNextLevel: hasNext,
        );
      case PaliGameMode.sentenceOrder:
        screen = _OrderPuzzleGameScreen(
          stage: stage,
          isMyanmar: widget.isMyanmar,
          hasNextLevel: hasNext,
        );
      case PaliGameMode.listenPick:
      case PaliGameMode.vocabSprint:
      case PaliGameMode.fillBlank:
      case PaliGameMode.grammarMaster:
      case PaliGameMode.errorHunter:
        screen = _McqGameScreen(
          stage: stage,
          isMyanmar: widget.isMyanmar,
          hasNextLevel: hasNext,
        );
    }

    final goNext = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(builder: (_) => screen),
    );
    await _loadProgress();
    if (goNext == true && mounted && index + 1 < stages.length) {
      if (_isStageUnlocked(stages, index + 1)) {
        await _launchStage(stages, index + 1);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final cs = Theme.of(context).colorScheme;
    final currentStages = _tierLevels[_selectedTier];

    final allStages = _tierLevels.expand((e) => e).toList();
    var totalStars = 0;
    var completedLevels = 0;
    for (final s in allStages) {
      final st = _starsById[s.id] ?? 0;
      totalStars += st;
      if (st >= 1) completedLevels++;
    }

    var tierStars = 0;
    var tierCompleted = 0;
    for (final s in currentStages) {
      final st = _starsById[s.id] ?? 0;
      tierStars += st;
      if (st >= 1) tierCompleted++;
    }

    final tierLabels = [
      (
        icon: Icons.eco_rounded,
        label: isMm ? 'အခြေခံ' : 'Beginner',
        color: const Color(0xFF2E7D32),
        desc: isMm
            ? 'App ဝေါဟာရများမှ အလိုအလျောက်ဖွဲ့စည်းသော စကားလုံးတွဲ၊ အသံနားထောင်နှင့် အမြန်ဖြေ အဆင့်များ'
            : 'Auto-generated Word Match, Listen & Pick, and Vocab Sprint levels from app lessons',
      ),
      (
        icon: Icons.park_rounded,
        label: isMm ? 'အလယ်အလတ်' : 'Intermediate',
        color: const Color(0xFFEF6C00),
        desc: isMm
            ? 'စကားပြောပုံစံ၊ စကားပြောခန်း၊ ဥပမာဝါကျနှင့် နာမ်ဝိဘတ်များမှ ကွက်လပ်ဖြည့်နှင့် ဝါကျစီ အဆင့်များ'
            : 'Fill-the-Blank, Sentence Builder, and Case Spotter levels built from app sentences',
      ),
      (
        icon: Icons.workspace_premium_rounded,
        label: isMm ? 'အဆင့်မြင့်' : 'Advanced',
        color: const Color(0xFF6A1B9A),
        desc: isMm
            ? 'ကာရန္တ ၆ မျိုး၊ ဓာတ်ဂိုဏ်း ၈ ဂိုဏ်း၊ အဆင့်မြင့်ဝါကျပုံစံနှင့် သဒ္ဒါအမှားရှာ စိန်ခေါ်မှုများ'
            : '6 Kāranta stems, 8 Verb Groups, advanced sentence patterns & Grammar Error Hunter',
      ),
    ];

    final activeTier = tierLabels[_selectedTier];

    return Scaffold(
      appBar: AppBar(
        title: Text(isMm ? 'ပါဠိဂိမ်းကွင်း' : 'Pāḷi Game Arena'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          // Top Hero Summary Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  cs.primaryContainer,
                  cs.secondaryContainer.withValues(alpha: 0.75),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: cs.primary.withValues(alpha: 0.25),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: cs.primary,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.sports_esports_rounded,
                        color: cs.onPrimary,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isMm
                                ? 'အဆင့်ဆင့်တက် ပါဠိဂိမ်းကစားကွင်း'
                                : 'Progressive Pāḷi Level Journey',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isMm
                                ? 'Data Update လုပ်တိုင်း Level အသစ်များ အလိုအလျောက် တိုးလာမည်'
                                : 'New levels unlock automatically with every Data Update',
                            style: TextStyle(
                              fontSize: 12,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _statChip(
                        icon: Icons.star_rounded,
                        iconColor: Colors.amber.shade700,
                        label: isMm ? 'စုစုပေါင်းကြယ်' : 'Stars',
                        value: '$totalStars',
                        cs: cs,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _statChip(
                        icon: Icons.flag_rounded,
                        iconColor: const Color(0xFF2E7D32),
                        label: isMm ? 'အောင်မြင်ပြီး' : 'Cleared',
                        value: '$completedLevels/${allStages.length}',
                        cs: cs,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _statChip(
                        icon: Icons.bolt_rounded,
                        iconColor: cs.primary,
                        label: 'XP',
                        value: '$_totalXp',
                        cs: cs,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 3 Tier Selector Tabs
          Row(
            children: [
              for (var i = 0; i < tierLabels.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setState(() => _selectedTier = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        vertical: 11,
                        horizontal: 8,
                      ),
                      decoration: BoxDecoration(
                        color: _selectedTier == i
                            ? tierLabels[i].color
                            : cs.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _selectedTier == i
                              ? tierLabels[i].color
                              : cs.outlineVariant.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            tierLabels[i].icon,
                            size: 16,
                            color: _selectedTier == i
                                ? Colors.white
                                : tierLabels[i].color,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              tierLabels[i].label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: _selectedTier == i
                                    ? Colors.white
                                    : cs.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),

          // Tier Progress Banner
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: activeTier.color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: activeTier.color.withValues(alpha: 0.28),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isMm
                            ? '${activeTier.label} — စုစုပေါင်း အဆင့် ${currentStages.length} ဆင့်'
                            : '${activeTier.label} — ${currentStages.length} Progressive Levels',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                          color: activeTier.color,
                        ),
                      ),
                    ),
                    Text(
                      '⭐ $tierStars/${currentStages.length * 3}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                        color: activeTier.color,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  activeTier.desc,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    color: cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: currentStages.isEmpty
                        ? 0
                        : tierCompleted / currentStages.length,
                    minHeight: 6,
                    color: activeTier.color,
                    backgroundColor: cs.surfaceContainerHighest,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Progressive Level 1, 2, 3... Path
          for (var i = 0; i < currentStages.length; i++)
            _buildLevelNodeCard(
              stage: currentStages[i],
              index: i,
              stages: currentStages,
              unlocked: _isStageUnlocked(currentStages, i),
              stars: _starsById[currentStages[i].id] ?? 0,
              isMm: isMm,
              cs: cs,
            ),
        ],
      ),
    );
  }

  Widget _statChip({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
    required ColorScheme cs,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: cs.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLevelNodeCard({
    required GameLevelStage stage,
    required int index,
    required List<GameLevelStage> stages,
    required bool unlocked,
    required int stars,
    required bool isMm,
    required ColorScheme cs,
  }) {
    final completed = stars >= 1;
    final accent = unlocked ? stage.color : cs.outline;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        key: Key('game_level_${stage.id}'),
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          if (!unlocked) {
            ScaffoldMessenger.of(context)
              ..clearSnackBars()
              ..showSnackBar(
                SnackBar(
                  content: Text(
                    isMm
                        ? 'အဆင့် ${stage.levelNumber - 1} ကို အနည်းဆုံး ⭐ ၁ ပွင့်ရအောင် အရင်အောင်မြင်ပါ။'
                        : 'Earn at least 1 star in Level ${stage.levelNumber - 1} to unlock.',
                  ),
                ),
              );
            return;
          }
          unawaited(_launchStage(stages, index));
        },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: unlocked
                ? (completed
                      ? stage.color.withValues(alpha: 0.06)
                      : cs.surfaceContainerLow)
                : cs.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: unlocked
                  ? (completed
                        ? stage.color.withValues(alpha: 0.45)
                        : stage.color.withValues(alpha: 0.35))
                  : cs.outlineVariant.withValues(alpha: 0.4),
              width: unlocked && !completed ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              // Level Number Circle
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: unlocked
                      ? (completed
                            ? stage.color
                            : stage.color.withValues(alpha: 0.14))
                      : cs.surfaceContainerHighest,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: accent.withValues(alpha: 0.5),
                    width: 1.5,
                  ),
                ),
                alignment: Alignment.center,
                child: unlocked
                    ? (completed
                          ? const Icon(
                              Icons.check_rounded,
                              color: Colors.white,
                              size: 24,
                            )
                          : Text(
                              '${stage.levelNumber}',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 17,
                                color: stage.color,
                              ),
                            ))
                    : Icon(
                        Icons.lock_rounded,
                        size: 20,
                        color: cs.onSurfaceVariant,
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          isMm
                              ? 'အဆင့် ${stage.levelNumber}'
                              : 'Level ${stage.levelNumber}',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: unlocked
                                ? cs.onSurface
                                : cs.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.13),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(stage.icon, size: 13, color: accent),
                              const SizedBox(width: 4),
                              Text(
                                isMm ? stage.modeTitleMm : stage.modeTitleEn,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isMm ? stage.subtitleMm : stage.subtitleEn,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        for (var s = 1; s <= 3; s++)
                          Icon(
                            s <= stars
                                ? Icons.star_rounded
                                : Icons.star_border_rounded,
                            size: 18,
                            color: s <= stars
                                ? Colors.amber.shade700
                                : cs.outlineVariant,
                          ),
                        const Spacer(),
                        if (unlocked)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: completed
                                  ? stage.color.withValues(alpha: 0.14)
                                  : stage.color,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              completed
                                  ? (isMm ? 'ထပ်ကစား' : 'Replay')
                                  : (isMm ? 'ကစားမည်' : 'Play'),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: completed ? stage.color : Colors.white,
                              ),
                            ),
                          )
                        else
                          Text(
                            isMm ? 'သော့ခတ်ထားသည်' : 'Locked',
                            style: TextStyle(
                              fontSize: 11,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Shared Result View ────────────────────────────────────────────────────────

Widget _buildGameResultView({
  required BuildContext context,
  required bool isMyanmar,
  required int stars,
  required int score,
  required int xp,
  required bool hasNextLevel,
  required int nextLevelNumber,
  required VoidCallback onReplay,
  required VoidCallback onNextLevel,
  required VoidCallback onDone,
}) {
  final cs = Theme.of(context).colorScheme;
  final passed = stars >= 1;
  return Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: cs.surfaceContainerLow,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.45)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 1; i <= 3; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Icon(
                      i <= stars
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      size: 46,
                      color: i <= stars
                          ? Colors.amber.shade700
                          : cs.outlineVariant,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              stars == 3
                  ? (isMyanmar ? 'အထူးကောင်းမွန်ပါသည်!' : 'Outstanding!')
                  : passed
                  ? (isMyanmar ? 'အဆင့် အောင်မြင်ပါပြီ!' : 'Level Cleared!')
                  : (isMyanmar ? 'ထပ်မံကြိုးစားကြည့်ပါ' : 'Keep Practicing!'),
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              isMyanmar
                  ? 'ရမှတ် $score • +$xp XP ရရှိသည်'
                  : 'Score $score · +$xp XP earned',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: cs.primary,
              ),
            ),
            if (passed && hasNextLevel) ...[
              const SizedBox(height: 6),
              Text(
                isMyanmar
                    ? '🔓 အဆင့် $nextLevelNumber သော့ပွင့်သွားပါပြီ!'
                    : '🔓 Level $nextLevelNumber unlocked!',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Colors.green.shade700,
                ),
              ),
            ],
            const SizedBox(height: 20),
            if (passed && hasNextLevel) ...[
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onNextLevel,
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: Text(
                    isMyanmar
                        ? 'အဆင့် $nextLevelNumber ဆက်ကစားမည်'
                        : 'Play Level $nextLevelNumber',
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onReplay,
                    icon: const Icon(Icons.replay_rounded, size: 18),
                    label: Text(isMyanmar ? 'ထပ်ကစားမည်' : 'Replay'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: onDone,
                    icon: const Icon(Icons.map_rounded, size: 18),
                    label: Text(isMyanmar ? 'အဆင့်များ' : 'Levels'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

// ── 1. Word Match Game ────────────────────────────────────────────────────────

class _WordMatchGameScreen extends StatefulWidget {
  final GameLevelStage stage;
  final bool isMyanmar;
  final bool hasNextLevel;

  const _WordMatchGameScreen({
    required this.stage,
    required this.isMyanmar,
    required this.hasNextLevel,
  });

  @override
  State<_WordMatchGameScreen> createState() => _WordMatchGameScreenState();
}

class _WordMatchGameScreenState extends State<_WordMatchGameScreen> {
  late List<VocabItem> _pairs;
  late List<MapEntry<int, VocabItem>> _shuffledMeanings;
  int? _selectedPaliKey;
  final Set<int> _matchedKeys = {};
  int _hearts = 3;
  int _score = 0;
  bool _finished = false;
  bool _savingResult = false;
  int _earnedXp = 0;

  @override
  void initState() {
    super.initState();
    _setup();
  }

  @override
  void dispose() {
    unawaited(TtsService.stop());
    super.dispose();
  }

  void _setup() {
    final rng = Random();
    _pairs = List<VocabItem>.from(widget.stage.matchWords)..shuffle(rng);
    _shuffledMeanings = _pairs.asMap().entries.toList()..shuffle(rng);
    _selectedPaliKey = null;
    _matchedKeys.clear();
    _hearts = 3;
    _score = 0;
    _finished = false;
    _earnedXp = 0;
  }

  Future<void> _onTapMeaning(int pairIndex, VocabItem meaningItem) async {
    if (_selectedPaliKey == null || _finished) return;
    if (_selectedPaliKey == pairIndex) {
      unawaited(TtsService.speakPali(meaningItem.paliRoman));
      setState(() {
        _matchedKeys.add(pairIndex);
        _selectedPaliKey = null;
        _score += 20;
      });
      if (_matchedKeys.length == _pairs.length) {
        await _finishGame();
      }
    } else {
      setState(() {
        _hearts--;
        _selectedPaliKey = null;
      });
      if (_hearts <= 0) {
        await _finishGame();
      }
    }
  }

  Future<void> _finishGame() async {
    if (_savingResult || _finished) return;
    _savingResult = true;
    final ratio = _pairs.isEmpty ? 0.0 : _matchedKeys.length / _pairs.length;
    final stars = ratio >= 1.0
        ? (_hearts == 3 ? 3 : 2)
        : (ratio >= 0.6 ? 1 : 0);
    final xp = 10 + _matchedKeys.length * 5 + (stars == 3 ? 15 : 0);
    try {
      await PaliChatService.saveGameResult(
        gameId: widget.stage.id,
        stars: stars,
        score: _score,
        xpGain: xp,
      );
    } on Object catch (e) {
      debugPrint('saveGameResult failed: $e');
    } finally {
      _savingResult = false;
    }
    if (!mounted) return;
    setState(() {
      _earnedXp = xp;
      _finished = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final cs = Theme.of(context).colorScheme;
    final ratio = _pairs.isEmpty ? 0.0 : _matchedKeys.length / _pairs.length;
    final stars = ratio >= 1.0
        ? (_hearts == 3 ? 3 : 2)
        : (ratio >= 0.6 ? 1 : 0);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isMm
              ? 'အဆင့် ${widget.stage.levelNumber} • ${widget.stage.modeTitleMm}'
              : 'Level ${widget.stage.levelNumber} • ${widget.stage.modeTitleEn}',
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Row(
              children: [
                for (var i = 0; i < 3; i++)
                  Icon(
                    i < _hearts
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: Colors.redAccent,
                    size: 20,
                  ),
              ],
            ),
          ),
        ],
      ),
      body: _finished
          ? _buildGameResultView(
              context: context,
              isMyanmar: isMm,
              stars: stars,
              score: _score,
              xp: _earnedXp,
              hasNextLevel: widget.hasNextLevel,
              nextLevelNumber: widget.stage.levelNumber + 1,
              onReplay: () => setState(_setup),
              onNextLevel: () => Navigator.pop(context, true),
              onDone: () => Navigator.pop(context, false),
            )
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isMm
                        ? 'ဘယ်ဘက်မှ ပါဠိစကားလုံးကို ရွေးပြီး ညာဘက်မှ အဓိပ္ပာယ်မှန်နှင့် တွဲပါ။'
                        : 'Tap a Pāḷi word on the left, then tap its matching meaning on the right.',
                    style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: Row(
                      children: [
                        Expanded(
                          child: ListView.separated(
                            itemCount: _pairs.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (_, idx) {
                              final item = _pairs[idx];
                              final matched = _matchedKeys.contains(idx);
                              final selected = _selectedPaliKey == idx;
                              return InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: matched
                                    ? null
                                    : () {
                                        unawaited(
                                          TtsService.speakPali(item.paliRoman),
                                        );
                                        setState(() => _selectedPaliKey = idx);
                                      },
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: matched
                                        ? Colors.green.withValues(alpha: 0.14)
                                        : selected
                                        ? cs.primaryContainer
                                        : cs.surfaceContainerLow,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: matched
                                          ? Colors.green
                                          : selected
                                          ? cs.primary
                                          : cs.outlineVariant.withValues(
                                              alpha: 0.5,
                                            ),
                                      width: selected ? 2 : 1,
                                    ),
                                  ),
                                  child: Text(
                                    isMm ? item.paliMm : item.paliRoman,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                      decoration: matched
                                          ? TextDecoration.lineThrough
                                          : null,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ListView.separated(
                            itemCount: _shuffledMeanings.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (_, idx) {
                              final entry = _shuffledMeanings[idx];
                              final pairIndex = entry.key;
                              final item = entry.value;
                              final matched = _matchedKeys.contains(pairIndex);
                              return InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: matched
                                    ? null
                                    : () => _onTapMeaning(pairIndex, item),
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: matched
                                        ? Colors.green.withValues(alpha: 0.14)
                                        : cs.surfaceContainerLow,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: matched
                                          ? Colors.green
                                          : cs.outlineVariant.withValues(
                                              alpha: 0.5,
                                            ),
                                    ),
                                  ),
                                  child: Text(
                                    isMm ? item.translateMm : item.translateEn,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13.5,
                                      decoration: matched
                                          ? TextDecoration.lineThrough
                                          : null,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

// ── 2. MCQ Game (Listen, Vocab Sprint, Fill Blank, Grammar & Error Hunter) ───

class _McqGameScreen extends StatefulWidget {
  final GameLevelStage stage;
  final bool isMyanmar;
  final bool hasNextLevel;

  const _McqGameScreen({
    required this.stage,
    required this.isMyanmar,
    required this.hasNextLevel,
  });

  @override
  State<_McqGameScreen> createState() => _McqGameScreenState();
}

class _McqGameScreenState extends State<_McqGameScreen> {
  int _index = 0;
  int? _selected;
  int _hearts = 3;
  int _score = 0;
  int _correctCount = 0;
  int _combo = 0;
  bool _finished = false;
  bool _savingResult = false;
  int _earnedXp = 0;

  List<GameMcqItem> get _items => widget.stage.mcqItems;

  @override
  void initState() {
    super.initState();
    if (widget.stage.mode == PaliGameMode.listenPick) {
      _autoSpeakCurrent();
    }
  }

  @override
  void dispose() {
    unawaited(TtsService.stop());
    super.dispose();
  }

  void _autoSpeakCurrent() {
    if (_index < _items.length) {
      final speak = _items[_index].speakRoman;
      if (speak != null && speak.isNotEmpty) {
        unawaited(TtsService.speakPali(speak));
      }
    }
  }

  void _reset() {
    setState(() {
      _index = 0;
      _selected = null;
      _hearts = 3;
      _score = 0;
      _correctCount = 0;
      _combo = 0;
      _finished = false;
      _earnedXp = 0;
    });
    if (widget.stage.mode == PaliGameMode.listenPick) {
      _autoSpeakCurrent();
    }
  }

  void _choose(int optIdx) {
    if (_selected != null || _finished) return;
    final current = _items[_index];
    final correct = optIdx == current.correctIndex;
    setState(() {
      _selected = optIdx;
      if (correct) {
        _correctCount++;
        _combo++;
        _score += _combo >= 3 ? 20 : 10;
      } else {
        _combo = 0;
        _hearts--;
      }
    });
  }

  Future<void> _next() async {
    if (_hearts <= 0 || _index + 1 >= _items.length) {
      if (_savingResult || _finished) return;
      _savingResult = true;
      try {
        final ratio = _items.isEmpty ? 0.0 : _correctCount / _items.length;
        final stars = ratio >= 0.9
            ? 3
            : ratio >= 0.75
            ? 2
            : ratio >= 0.6
            ? 1
            : 0;
        final xp = 10 + _correctCount * 6 + (stars == 3 ? 15 : 0);
        await PaliChatService.saveGameResult(
          gameId: widget.stage.id,
          stars: stars,
          score: _score,
          xpGain: xp,
        );
        if (!mounted) return;
        setState(() {
          _earnedXp = xp;
          _finished = true;
        });
      } finally {
        _savingResult = false;
      }
    } else {
      setState(() {
        _index++;
        _selected = null;
      });
      if (widget.stage.mode == PaliGameMode.listenPick) {
        _autoSpeakCurrent();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final cs = Theme.of(context).colorScheme;
    final ratio = _items.isEmpty ? 0.0 : _correctCount / _items.length;
    final stars = ratio >= 0.9
        ? 3
        : ratio >= 0.75
        ? 2
        : ratio >= 0.6
        ? 1
        : 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isMm
              ? 'အဆင့် ${widget.stage.levelNumber} • ${widget.stage.modeTitleMm}'
              : 'Level ${widget.stage.levelNumber} • ${widget.stage.modeTitleEn}',
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Row(
              children: [
                for (var i = 0; i < 3; i++)
                  Icon(
                    i < _hearts
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: Colors.redAccent,
                    size: 20,
                  ),
              ],
            ),
          ),
        ],
      ),
      body: _finished || _items.isEmpty
          ? _buildGameResultView(
              context: context,
              isMyanmar: isMm,
              stars: stars,
              score: _score,
              xp: _earnedXp,
              hasNextLevel: widget.hasNextLevel,
              nextLevelNumber: widget.stage.levelNumber + 1,
              onReplay: _reset,
              onNextLevel: () => Navigator.pop(context, true),
              onDone: () => Navigator.pop(context, false),
            )
          : _buildQuestionBody(isMm, cs),
    );
  }

  Widget _buildQuestionBody(bool isMm, ColorScheme cs) {
    final item = _items[_index];
    final options = isMm ? item.optionsMm : item.optionsEn;
    final highlight = isMm ? item.highlightMm : item.highlightEn;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                '${_index + 1} / ${_items.length}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: cs.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: (_index + 1) / _items.length,
                    minHeight: 7,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLow,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: cs.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              children: [
                Text(
                  isMm ? item.promptMm : item.promptEn,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
                if (highlight != null && highlight.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    highlight,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: cs.primary,
                    ),
                  ),
                ],
                if (item.speakRoman != null && item.speakRoman!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  FilledButton.tonalIcon(
                    onPressed: () => TtsService.speakPali(item.speakRoman!),
                    icon: const Icon(Icons.volume_up_rounded),
                    label: Text(isMm ? 'အသံနားထောင်မည်' : 'Listen'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < options.length; i++) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: _selected == null ? () => _choose(i) : null,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: _selected == null
                        ? cs.surfaceContainerLow
                        : i == item.correctIndex
                        ? Colors.green.withValues(alpha: 0.16)
                        : i == _selected
                        ? Colors.red.withValues(alpha: 0.15)
                        : cs.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _selected == null
                          ? cs.outlineVariant.withValues(alpha: 0.5)
                          : i == item.correctIndex
                          ? Colors.green
                          : i == _selected
                          ? Colors.red
                          : cs.outlineVariant.withValues(alpha: 0.35),
                      width: _selected != null &&
                              (i == item.correctIndex || i == _selected)
                          ? 1.8
                          : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          options[i],
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (_selected != null && i == item.correctIndex)
                        const Icon(
                          Icons.check_circle_rounded,
                          color: Colors.green,
                        )
                      else if (_selected != null && i == _selected)
                        const Icon(Icons.cancel_rounded, color: Colors.red),
                    ],
                  ),
                ),
              ),
            ),
          ],
          if (_selected != null) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.secondaryContainer.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                isMm ? item.explainMm : item.explainEn,
                style: const TextStyle(fontSize: 13.5, height: 1.4),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _next,
              icon: const Icon(Icons.arrow_forward_rounded),
              label: Text(
                (_hearts <= 0 || _index + 1 >= _items.length)
                    ? (isMm ? 'ရလဒ်ကြည့်မည်' : 'See Result')
                    : (isMm ? 'နောက်တစ်ခု' : 'Next'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── 3. Sentence Order Puzzle Game ─────────────────────────────────────────────

class _OrderPuzzleGameScreen extends StatefulWidget {
  final GameLevelStage stage;
  final bool isMyanmar;
  final bool hasNextLevel;

  const _OrderPuzzleGameScreen({
    required this.stage,
    required this.isMyanmar,
    required this.hasNextLevel,
  });

  @override
  State<_OrderPuzzleGameScreen> createState() => _OrderPuzzleGameScreenState();
}

class _OrderPuzzleGameScreenState extends State<_OrderPuzzleGameScreen> {
  int _index = 0;
  int _hearts = 3;
  int _score = 0;
  int _correctCount = 0;
  bool _checked = false;
  bool _isCorrect = false;
  bool _finished = false;
  bool _savingResult = false;
  int _earnedXp = 0;
  late List<String> _bank;
  final List<int> _picked = [];

  List<GameOrderPuzzleItem> get _puzzles => widget.stage.orderItems;

  @override
  void initState() {
    super.initState();
    _preparePuzzle();
  }

  @override
  void dispose() {
    unawaited(TtsService.stop());
    super.dispose();
  }

  List<String> get _expectedTokens {
    if (_puzzles.isEmpty) return const [];
    final p = _puzzles[_index];
    return widget.isMyanmar ? p.tokensMm : p.tokensRoman;
  }

  void _preparePuzzle() {
    if (_puzzles.isEmpty) return;
    _bank = List<String>.from(_expectedTokens)..shuffle(Random());
    if (_bank.length > 1 &&
        isAcceptedSentenceOrder(_bank.join(' '), _expectedTokens.join(' '))) {
      final first = _bank.removeAt(0);
      _bank.add(first);
    }
    _picked.clear();
    _checked = false;
    _isCorrect = false;
  }

  void _check() {
    if (_checked || _picked.length != _expectedTokens.length) return;
    final built = _picked.map((i) => _bank[i]).join(' ');
    final ok = isAcceptedSentenceOrder(built, _expectedTokens.join(' '));
    unawaited(TtsService.speakPali(_puzzles[_index].speakRoman));
    setState(() {
      _checked = true;
      _isCorrect = ok;
      if (ok) {
        _correctCount++;
        _score += 20;
      } else {
        _hearts--;
      }
    });
  }

  Future<void> _next() async {
    if (_hearts <= 0 || _index + 1 >= _puzzles.length) {
      if (_savingResult || _finished) return;
      _savingResult = true;
      try {
        final ratio = _puzzles.isEmpty ? 0.0 : _correctCount / _puzzles.length;
        final stars = ratio >= 0.9
            ? 3
            : ratio >= 0.75
            ? 2
            : ratio >= 0.6
            ? 1
            : 0;
        final xp = 12 + _correctCount * 8 + (stars == 3 ? 15 : 0);
        await PaliChatService.saveGameResult(
          gameId: widget.stage.id,
          stars: stars,
          score: _score,
          xpGain: xp,
        );
        if (!mounted) return;
        setState(() {
          _earnedXp = xp;
          _finished = true;
        });
      } finally {
        _savingResult = false;
      }
    } else {
      setState(() {
        _index++;
        _preparePuzzle();
      });
    }
  }

  void _reset() {
    setState(() {
      _index = 0;
      _hearts = 3;
      _score = 0;
      _correctCount = 0;
      _finished = false;
      _earnedXp = 0;
      _preparePuzzle();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final cs = Theme.of(context).colorScheme;
    final ratio = _puzzles.isEmpty ? 0.0 : _correctCount / _puzzles.length;
    final stars = ratio >= 0.9
        ? 3
        : ratio >= 0.75
        ? 2
        : ratio >= 0.6
        ? 1
        : 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isMm
              ? 'အဆင့် ${widget.stage.levelNumber} • ${widget.stage.modeTitleMm}'
              : 'Level ${widget.stage.levelNumber} • ${widget.stage.modeTitleEn}',
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Row(
              children: [
                for (var i = 0; i < 3; i++)
                  Icon(
                    i < _hearts
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: Colors.redAccent,
                    size: 20,
                  ),
              ],
            ),
          ),
        ],
      ),
      body: _finished || _puzzles.isEmpty
          ? _buildGameResultView(
              context: context,
              isMyanmar: isMm,
              stars: stars,
              score: _score,
              xp: _earnedXp,
              hasNextLevel: widget.hasNextLevel,
              nextLevelNumber: widget.stage.levelNumber + 1,
              onReplay: _reset,
              onNextLevel: () => Navigator.pop(context, true),
              onDone: () => Navigator.pop(context, false),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(
                        '${_index + 1} / ${_puzzles.length}',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: cs.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: (_index + 1) / _puzzles.length,
                            minHeight: 7,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cs.primaryContainer.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      isMm ? _puzzles[_index].hintMm : _puzzles[_index].hintEn,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    constraints: const BoxConstraints(minHeight: 72),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _checked
                            ? (_isCorrect ? Colors.green : Colors.red)
                            : cs.outlineVariant.withValues(alpha: 0.5),
                        width: _checked ? 1.8 : 1,
                      ),
                    ),
                    child: _picked.isEmpty
                        ? Center(
                            child: Text(
                              isMm
                                  ? 'အောက်မှ ပါဠိပုဒ်များကို အစီအစဉ်အတိုင်း နှိပ်စီပါ'
                                  : 'Tap the Pāḷi words below in order',
                              style: TextStyle(
                                color: cs.onSurfaceVariant,
                                fontSize: 13,
                              ),
                            ),
                          )
                        : Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final idx in _picked)
                                InputChip(
                                  label: Text(
                                    _bank[idx],
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  onPressed: _checked
                                      ? null
                                      : () =>
                                            setState(() => _picked.remove(idx)),
                                ),
                            ],
                          ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      for (var i = 0; i < _bank.length; i++)
                        ActionChip(
                          label: Text(
                            _bank[i],
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: _picked.contains(i)
                                  ? cs.onSurfaceVariant.withValues(alpha: 0.4)
                                  : cs.onSurface,
                            ),
                          ),
                          onPressed: _checked || _picked.contains(i)
                              ? null
                              : () => setState(() => _picked.add(i)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (_checked) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: (_isCorrect ? Colors.green : Colors.red)
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _isCorrect
                            ? (isMm ? '✅ မှန်ကန်ပါသည်!' : '✅ Correct!')
                            : '${isMm ? 'အဖြေမှန် — ' : 'Answer: '}${_expectedTokens.join(' ')}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _next,
                      icon: const Icon(Icons.arrow_forward_rounded),
                      label: Text(
                        (_hearts <= 0 || _index + 1 >= _puzzles.length)
                            ? (isMm ? 'ရလဒ်ကြည့်မည်' : 'See Result')
                            : (isMm ? 'နောက်တစ်ခု' : 'Next'),
                      ),
                    ),
                  ] else
                    FilledButton.icon(
                      onPressed: _picked.length == _expectedTokens.length
                          ? _check
                          : null,
                      icon: const Icon(Icons.check_rounded),
                      label: Text(isMm ? 'စစ်ဆေးမည်' : 'Check'),
                    ),
                ],
              ),
            ),
    );
  }
}
