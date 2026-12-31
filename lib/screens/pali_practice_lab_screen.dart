import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../app_data.dart';
import '../main.dart' show appData;
import '../services/learning_stats_service.dart';
import '../services/pali_chat_service.dart';
import '../services/tts_service.dart';
import 'flashcard_screen.dart';
import 'vocabulary_quiz_screen.dart';

/// Unified Pāḷi Practice Lab bringing together:
/// 1. ⚡ Daily 5-Question Mixed Sprint (3-minute quick workout)
/// 2. 🧠 Mistake Review Drill (auto-collected wrong words)
/// 3. 🎧 Listening Quiz (TTS Audio comprehension)
/// 4. 🗂️ Smart SRS Flashcard Review (due words)
class PaliPracticeLabScreen extends StatefulWidget {
  final bool isMyanmar;
  final bool embedded;

  const PaliPracticeLabScreen({
    super.key,
    required this.isMyanmar,
    this.embedded = false,
  });

  @override
  State<PaliPracticeLabScreen> createState() => _PaliPracticeLabScreenState();
}

class _PaliPracticeLabScreenState extends State<PaliPracticeLabScreen> {
  static const _excludedCategoryIds = {
    'dialogues',
    'conversation_patterns',
    'pali_stories',
    'pali_proverbs',
    'pali_gatha_composition',
  };

  List<VocabItem> _collectStudyVocab() {
    final seen = <String>{};
    final items = <VocabItem>[];
    for (final cat in appData) {
      if (_excludedCategoryIds.contains(cat.id)) continue;
      for (final sub in cat.subCategories) {
        for (final item in sub.vocabList ?? const <VocabItem>[]) {
          final key = item.paliRoman.trim();
          if (key.isEmpty || !seen.add(key)) continue;
          if (item.translateMm.trim().isEmpty &&
              item.translateEn.trim().isEmpty) {
            continue;
          }
          items.add(item);
        }
      }
    }
    return items;
  }

  Future<void> _openDailySprint() async {
    final pool = _collectStudyVocab();
    if (pool.length < 4) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => _DailyMixedSprintScreen(
          isMyanmar: widget.isMyanmar,
          vocabPool: pool,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openMistakeReview() async {
    final isMm = widget.isMyanmar;
    final wrongKeys = await LearningStatsService.getWrongWordKeys();
    final pool = _collectStudyVocab();
    final wrongItems = pool
        .where((w) => wrongKeys.contains(w.paliRoman.trim()))
        .toList();
    if (!mounted) return;
    if (wrongItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMm
                ? 'မှားခဲ့သော စကားလုံး မရှိသေးပါ! Quiz များ ဖြေဆိုရင်း မှားမိသည့်စကားလုံးများ ဤနေရာတွင် အလိုအလျောက် စုပေးပါမည်။'
                : 'No mistakes saved yet! Any word missed in quizzes will automatically appear here.',
          ),
        ),
      );
      return;
    }
    // VocabularyQuizScreen needs at least 4 items to generate 4 choices; pad if needed
    final quizWords = <VocabItem>[...wrongItems];
    if (quizWords.length < 4) {
      final rng = Random();
      final extras = pool
          .where((w) => !wrongKeys.contains(w.paliRoman.trim()))
          .toList()
        ..shuffle(rng);
      quizWords.addAll(extras.take(4 - quizWords.length));
    }
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => VocabularyQuizScreen(
          words: quizWords,
          isMyanmar: isMm,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openListeningQuiz() async {
    final pool = _collectStudyVocab()..shuffle(Random());
    if (pool.length < 4) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => VocabularyQuizScreen(
          words: pool.take(10).toList(),
          isMyanmar: widget.isMyanmar,
          isListeningMode: true,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openSrsFlashcards() async {
    final dueKeys = await LearningStatsService.getDueWordKeys();
    final pool = _collectStudyVocab();
    final dueWords = pool
        .where((w) => dueKeys.contains(w.paliRoman.trim()))
        .toList();
    final deck = dueWords.isNotEmpty
        ? dueWords
        : ((pool..shuffle(Random())).take(15).toList());
    if (!mounted || deck.isEmpty) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => FlashcardScreen(
          words: deck,
          isMyanmar: widget.isMyanmar,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final content = ValueListenableBuilder<int>(
        valueListenable: LearningStatsService.statsRevision,
        builder: (context, _, _) {
          return FutureBuilder<LearningStats>(
            future: LearningStatsService.getStats(),
            builder: (context, snap) {
              final stats = snap.data ??
                  const LearningStats(
                    streakDays: 0,
                    masteredWordsCount: 0,
                    quizTotalAnswered: 0,
                    quizTotalCorrect: 0,
                  );
              return ListView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  12,
                  16,
                  widget.embedded
                      ? 100 + MediaQuery.paddingOf(context).bottom
                      : 28 + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  _PracticeLabCard(
                    icon: Icons.bolt_rounded,
                    accent: const Color(0xFFD97706),
                    title: isMm
                        ? '⚡ နေ့စဉ် ၃ မိနစ် အမြန်လေ့ကျင့်ခန်း'
                        : '⚡ Daily 3-Min Mixed Sprint',
                    subtitle: isMm
                        ? 'ဝေါဟာရ + အသံနားထောင် + အဓိပ္ပာယ် မေးခွန်း ၅ ပုဒ် (+25 XP)'
                        : '5 mixed vocab & audio listening questions (+25 XP)',
                    badgeText: isMm ? 'အကြံပြု' : 'Recommended',
                    onTap: _openDailySprint,
                  ),
                  const SizedBox(height: 12),
                  _PracticeLabCard(
                    icon: Icons.psychology_alt_rounded,
                    accent: const Color(0xFFDC2626),
                    title: isMm
                        ? '🧠 မှားခဲ့သော စကားလုံးများ ပြန်လေ့ကျင့်ခန်း'
                        : '🧠 Mistake Review Drill',
                    subtitle: isMm
                        ? 'Quiz တွင် မှားဖြေမိထားသော စကားလုံးများကို သီးသန့်ပြန်ကျက်မည်'
                        : 'Drill the exact words you missed in previous quizzes',
                    badgeText: stats.wrongWordsCount > 0
                        ? (isMm
                              ? '${stats.wrongWordsCount} လုံး ကျန်'
                              : '${stats.wrongWordsCount} to review')
                        : (isMm ? 'အမှားမရှိ' : 'All clear'),
                    onTap: _openMistakeReview,
                  ),
                  const SizedBox(height: 12),
                  _PracticeLabCard(
                    icon: Icons.headphones_rounded,
                    accent: const Color(0xFF0284C7),
                    title: isMm
                        ? '🎧 နားထောင်ပြီး ဖြေဆိုလေ့ကျင့်ခန်း'
                        : '🎧 Audio Listening Quiz',
                    subtitle: isMm
                        ? 'စာသားမပြဘဲ ပါဠိအသံ (TTS) နားထောင်၍ အနက်မှန် ရွေးချယ်ပါ'
                        : 'Hear Pāḷi pronunciation and pick the right meaning',
                    badgeText: isMm ? '၁၀ ပုဒ်' : '10 Qs',
                    onTap: _openListeningQuiz,
                  ),
                  const SizedBox(height: 12),
                  _PracticeLabCard(
                    icon: Icons.style_rounded,
                    accent: const Color(0xFF0F766E),
                    title: isMm
                        ? '🗂️ မေ့ခါနီး စကားလုံးများ (Smart SRS)'
                        : '🗂️ Smart SRS Flashcards',
                    subtitle: isMm
                        ? 'ခက်သည် (၁ ရက်) / သင့်တင့် (၃ ရက်) / ကျွမ်းကျင် (၇ ရက်) ဖြင့် ကျက်မှတ်ပါ'
                        : 'Spaced repetition review (Hard 1d / Good 3d / Easy 7d)',
                    badgeText: stats.dueWordsCount > 0
                        ? (isMm
                              ? '${stats.dueWordsCount} လုံး ရောက်ပြီ'
                              : '${stats.dueWordsCount} due')
                        : (isMm ? 'စတင်ကျက်' : 'Practice'),
                    onTap: _openSrsFlashcards,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    isMm
                        ? '🏆 ပါဠိပညာရှင် ဂုဏ်ပြုတံဆိပ် (၆) ဆင့်'
                        : '🏆 6 Pāḷi Scholar Badges',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final badge in stats.badges)
                    Card(
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 8),
                      color: colors.surfaceContainerLow,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: badge.unlocked
                              ? Colors.green.withValues(alpha: 0.45)
                              : colors.outlineVariant.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Opacity(
                              opacity: badge.unlocked ? 1.0 : 0.4,
                              child: Text(
                                badge.iconEmoji,
                                style: const TextStyle(fontSize: 28),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          isMm ? badge.titleMm : badge.titleEn,
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                        ),
                                      ),
                                      Text(
                                        '${(badge.progress * 100).round()}%',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                              color: badge.unlocked
                                                  ? Colors.green.shade700
                                                  : colors.primary,
                                            ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    isMm
                                        ? badge.descriptionMm
                                        : badge.descriptionEn,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(99),
                                    child: LinearProgressIndicator(
                                      value: badge.progress,
                                      minHeight: 5,
                                      color: badge.unlocked
                                          ? Colors.green.shade600
                                          : colors.primary,
                                      backgroundColor:
                                          colors.surfaceContainerHighest,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          );
        },
      );
    if (widget.embedded) return content;
    return Scaffold(
      appBar: AppBar(
        title: Text(isMm ? 'ပါဠိ လေ့ကျင့်ခန်းစင်တာ' : 'Pāḷi Practice Lab'),
      ),
      body: content,
    );
  }
}

class _PracticeLabCard extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final String badgeText;
  final VoidCallback onTap;

  const _PracticeLabCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: accent.withValues(alpha: 0.35), width: 1.2),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: accent, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            badgeText,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SprintQuestion {
  final VocabItem target;
  final List<VocabItem> choices;
  final int correctIndex;
  final String mode; // 'meaning' | 'listening' | 'reverse'

  const _SprintQuestion({
    required this.target,
    required this.choices,
    required this.correctIndex,
    required this.mode,
  });
}

class _DailyMixedSprintScreen extends StatefulWidget {
  final bool isMyanmar;
  final List<VocabItem> vocabPool;

  const _DailyMixedSprintScreen({
    required this.isMyanmar,
    required this.vocabPool,
  });

  @override
  State<_DailyMixedSprintScreen> createState() =>
      _DailyMixedSprintScreenState();
}

class _DailyMixedSprintScreenState extends State<_DailyMixedSprintScreen> {
  late final List<_SprintQuestion> _questions;
  int _index = 0;
  int? _selected;
  int _score = 0;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    final rng = Random();
    final pool = [...widget.vocabPool]..shuffle(rng);
    const modes = ['meaning', 'listening', 'reverse', 'meaning', 'listening'];
    final built = <_SprintQuestion>[];
    final count = min(5, pool.length);
    for (var i = 0; i < count; i++) {
      final target = pool[i];
      final distractors = pool
          .where((w) => w.paliRoman != target.paliRoman)
          .toList()
        ..shuffle(rng);
      final choices = <VocabItem>[target, ...distractors.take(3)]..shuffle(rng);
      built.add(
        _SprintQuestion(
          target: target,
          choices: choices,
          correctIndex: choices.indexOf(target),
          mode: modes[i % modes.length],
        ),
      );
    }
    _questions = built;
    if (_questions.isNotEmpty && _questions.first.mode == 'listening') {
      unawaited(TtsService.speakPali(_questions.first.target.paliRoman));
    }
  }

  void _pick(int idx) {
    if (_selected != null) return;
    final q = _questions[_index];
    final isCorrect = idx == q.correctIndex;
    if (isCorrect) {
      unawaited(LearningStatsService.removeWrongWord(q.target.paliRoman));
    } else {
      unawaited(LearningStatsService.recordWrongWord(q.target.paliRoman));
    }
    setState(() {
      _selected = idx;
      if (isCorrect) _score++;
    });
  }

  Future<void> _next() async {
    if (_index + 1 < _questions.length) {
      final nextIdx = _index + 1;
      setState(() {
        _index = nextIdx;
        _selected = null;
      });
      if (_questions[nextIdx].mode == 'listening') {
        unawaited(TtsService.speakPali(_questions[nextIdx].target.paliRoman));
      }
    } else {
      await LearningStatsService.recordQuizResult(
        total: _questions.length,
        correct: _score,
      );
      await PaliChatService.recordActivity(xpGain: 25);
      if (!mounted) return;
      setState(() => _completed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    if (_completed) {
      return Scaffold(
        appBar: AppBar(
          title: Text(isMm ? 'အမြန်လေ့ကျင့်ခန်း ရလဒ်' : 'Daily Sprint Result'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('🎉', style: TextStyle(fontSize: 54)),
                const SizedBox(height: 12),
                Text(
                  isMm
                      ? 'သာဓု! $_score / ${_questions.length} မှန်ပါသည်'
                      : 'Sādhu! $_score / ${_questions.length} Correct',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isMm
                      ? 'နေ့စဉ်လေ့ကျင့်မှု ပြီးမြောက်ပြီး +25 XP ရရှိပါပြီ!'
                      : 'Daily Sprint completed — +25 XP earned!',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.check_rounded),
                  label: Text(isMm ? 'ပြီးပါပြီ' : 'Done'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final q = _questions[_index];
    final paliText = isMm ? q.target.paliMm : q.target.paliRoman;
    final meaningText = isMm ? q.target.translateMm : q.target.translateEn;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isMm
              ? '⚡ အမြန်လေ့ကျင့်ခန်း (${_index + 1}/${_questions.length})'
              : '⚡ Daily Sprint (${_index + 1}/${_questions.length})',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: (_index + 1) / _questions.length,
              minHeight: 7,
              backgroundColor: colors.surfaceContainerHighest,
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  Text(
                    switch (q.mode) {
                      'listening' => isMm
                          ? '🎧 အသံနားထောင်ပြီး အနက်မှန် ရွေးပါ'
                          : '🎧 Listen and choose the meaning',
                      'reverse' => isMm
                          ? '✍️ အောက်ပါအနက်၏ ပါဠိစကားလုံး ရွေးပါ'
                          : '✍️ Choose the Pāḷi word for this meaning',
                      _ => isMm
                          ? '📖 အောက်ပါ ပါဠိစကားလုံး၏ အနက်မှန် ရွေးပါ'
                          : '📖 Choose the meaning of this Pāḷi word',
                    },
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (q.mode == 'listening') ...[
                    FilledButton.tonalIcon(
                      onPressed: () => TtsService.speakPali(q.target.paliRoman),
                      icon: const Icon(Icons.volume_up_rounded, size: 24),
                      label: Text(
                        isMm ? 'အသံ ပြန်နားထောင်မည်' : 'Play Pāḷi Audio',
                      ),
                    ),
                    if (_selected != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        paliText,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ] else
                    Text(
                      q.mode == 'reverse' ? meaningText : paliText,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < q.choices.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _selected != null ? null : () => _pick(i),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: _selected == null
                        ? colors.surface
                        : i == q.correctIndex
                        ? Colors.green.withValues(alpha: 0.14)
                        : _selected == i
                        ? colors.errorContainer.withValues(alpha: 0.6)
                        : colors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _selected == null
                          ? colors.outlineVariant
                          : i == q.correctIndex
                          ? Colors.green
                          : _selected == i
                          ? colors.error
                          : colors.outlineVariant,
                      width: _selected != null &&
                              (i == q.correctIndex || _selected == i)
                          ? 1.8
                          : 1.0,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          q.mode == 'reverse'
                              ? (isMm
                                    ? q.choices[i].paliMm
                                    : q.choices[i].paliRoman)
                              : (isMm
                                    ? q.choices[i].translateMm
                                    : q.choices[i].translateEn),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      if (_selected != null && i == q.correctIndex)
                        const Icon(
                          Icons.check_circle_rounded,
                          color: Colors.green,
                        )
                      else if (_selected == i && i != q.correctIndex)
                        Icon(Icons.cancel_rounded, color: colors.error),
                    ],
                  ),
                ),
              ),
            ),
          if (_selected != null) ...[
            const SizedBox(height: 6),
            FilledButton.icon(
              onPressed: _next,
              icon: const Icon(Icons.arrow_forward_rounded),
              label: Text(
                _index + 1 < _questions.length
                    ? (isMm ? 'နောက်မေးခွန်း' : 'Next')
                    : (isMm ? 'ရလဒ်ကြည့်မည်' : 'See Result'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
