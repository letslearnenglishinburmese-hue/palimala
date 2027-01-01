import 'package:flutter/material.dart';

import '../data/grammar_course_data.dart';
import '../services/grammar_course_progress.dart';
import '../services/tts_service.dart';

/// Interactive reader for a single Guided Pāḷi Grammar Lesson:
/// - Concept & Formula banner
/// - Color-coded Stem + Ending table (tap to hear Pāḷi TTS)
/// - Trilingual example sentences with breakdown & TTS
/// - Quick Tip
/// - Interactive Mini Quiz with instant feedback & progress persistence
class GrammarLessonDetailScreen extends StatefulWidget {
  final GrammarLesson lesson;
  final bool isMyanmar;
  final GrammarCourseProgress initialProgress;

  const GrammarLessonDetailScreen({
    super.key,
    required this.lesson,
    required this.isMyanmar,
    required this.initialProgress,
  });

  @override
  State<GrammarLessonDetailScreen> createState() =>
      _GrammarLessonDetailScreenState();
}

class _GrammarLessonDetailScreenState extends State<GrammarLessonDetailScreen> {
  late GrammarCourseProgress _progress;
  late List<int?> _selectedAnswers;
  bool _quizSaved = false;

  @override
  void initState() {
    super.initState();
    _progress = widget.initialProgress;
    _selectedAnswers = List<int?>.filled(widget.lesson.quizzes.length, null);
  }

  @override
  void dispose() {
    TtsService.stop();
    super.dispose();
  }

  bool get _isCompleted => _progress.isCompleted(widget.lesson.id);

  bool get _allAnswered => _selectedAnswers.every((a) => a != null);

  int get _correctCount {
    var count = 0;
    for (var i = 0; i < widget.lesson.quizzes.length; i++) {
      if (_selectedAnswers[i] == widget.lesson.quizzes[i].correctIndex) {
        count++;
      }
    }
    return count;
  }

  Future<void> _onSelectOption(int qIndex, int optionIndex) async {
    if (_selectedAnswers[qIndex] != null) return;
    setState(() {
      _selectedAnswers[qIndex] = optionIndex;
    });
    if (_allAnswered && !_quizSaved) {
      _quizSaved = true;
      final updated = await GrammarCourseProgress.recordQuizResult(
        lessonId: widget.lesson.id,
        score: _correctCount,
        total: widget.lesson.quizzes.length,
      );
      if (mounted) {
        setState(() => _progress = updated);
      }
    }
  }

  void _resetQuiz() {
    setState(() {
      _selectedAnswers = List<int?>.filled(widget.lesson.quizzes.length, null);
      _quizSaved = false;
    });
  }

  Future<void> _toggleCompleted() async {
    final updated = await GrammarCourseProgress.setCompleted(
      widget.lesson.id,
      !_isCompleted,
    );
    if (mounted) {
      setState(() => _progress = updated);
    }
  }

  GrammarLesson? _nextLesson() {
    final all = kAllGrammarLessons;
    final idx = all.indexWhere((l) => l.id == widget.lesson.id);
    if (idx < 0 || idx + 1 >= all.length) return null;
    return all[idx + 1];
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final colors = Theme.of(context).colorScheme;
    final lesson = widget.lesson;
    final accent = lesson.level.accentColor(colors);
    final nextLesson = _nextLesson();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isMm
              ? '${lesson.level.label(true)} • သင်ခန်းစာ ${lesson.order}'
              : '${lesson.level.label(false)} • Lesson ${lesson.order}',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: _isCompleted
                ? (isMm ? 'ပြီးစီးပြီး' : 'Completed')
                : (isMm ? 'ပြီးစီးကြောင်း မှတ်မည်' : 'Mark Completed'),
            onPressed: _toggleCompleted,
            icon: Icon(
              _isCompleted
                  ? Icons.check_circle_rounded
                  : Icons.check_circle_outline_rounded,
              color: _isCompleted ? accent : colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          // ── Title & Formula Hero Card ──
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  accent.withValues(alpha: 0.14),
                  accent.withValues(alpha: 0.04),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: accent.withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        lesson.level.label(isMm),
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (_isCompleted)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.verified_rounded,
                              size: 13,
                              color: colors.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              isMm ? 'ပြီးစီးပြီး' : 'Completed',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: colors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  isMm ? lesson.titleMm : lesson.titleEn,
                  style: const TextStyle(
                    fontSize: 18.5,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isMm ? lesson.subtitleMm : lesson.subtitleEn,
                  style: TextStyle(
                    fontSize: 13,
                    color: colors.onSurfaceVariant,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: accent.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.auto_awesome_rounded, size: 17, color: accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isMm ? lesson.formulaMm : lesson.formulaEn,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: accent,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ── 1. Concept Section ──
          _sectionHeader(
            icon: Icons.lightbulb_outline_rounded,
            title: isMm ? 'သဘောတရား အနှစ်ချုပ်' : 'Core Concept',
            color: colors.primary,
          ),
          const SizedBox(height: 8),
          Card(
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: colors.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                isMm ? lesson.conceptMm : lesson.conceptEn,
                style: const TextStyle(fontSize: 14, height: 1.6),
              ),
            ),
          ),

          const SizedBox(height: 18),

          // ── 2. Color-Coded Stem + Ending Table ──
          _sectionHeader(
            icon: Icons.table_rows_rounded,
            title: isMm ? lesson.endingTableTitleMm : lesson.endingTableTitleEn,
            color: accent,
          ),
          const SizedBox(height: 4),
          Text(
            isMm
                ? 'အကွက်တစ်ခုချင်းကို နှိပ်၍ ပါဠိအသံထွက် နားထောင်နိုင်ပါသည်။'
                : 'Tap any row to hear Pāḷi pronunciation.',
            style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          for (final row in lesson.endingRows)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: colors.outlineVariant.withValues(alpha: 0.45),
                ),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  final speakText =
                      row.resultRoman.split('/').first.split('•').first.trim();
                  if (speakText.isNotEmpty) {
                    TtsService.speakPali(speakText);
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              isMm ? row.labelMm : row.labelEn,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: accent.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Text(
                              row.ending,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: accent,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isMm ? row.resultMm : row.resultRoman,
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isMm
                                      ? '${row.resultRoman}  •  ${row.meaningMm}'
                                      : '${row.resultMm}  •  ${row.meaningEn}',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.volume_up_rounded,
                            size: 19,
                            color: accent,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

          const SizedBox(height: 16),

          // ── 3. Example Sentences ──
          _sectionHeader(
            icon: Icons.format_quote_rounded,
            title: isMm ? 'နမူနာ ဝါကျများ' : 'Example Sentences',
            color: colors.primary,
          ),
          const SizedBox(height: 8),
          for (final ex in lesson.examples)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: colors.outlineVariant.withValues(alpha: 0.45),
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
                                isMm ? ex.paliMm : ex.paliRoman,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: colors.primary,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                isMm ? ex.paliRoman : ex.paliMm,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontStyle: isMm
                                      ? FontStyle.italic
                                      : FontStyle.normal,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: isMm ? 'အသံထွက်နားထောင်ရန်' : 'Listen',
                          onPressed: () => TtsService.speakPali(ex.paliRoman),
                          icon: Icon(
                            Icons.volume_up_rounded,
                            color: colors.primary,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 16),
                    Text(
                      isMm ? ex.meaningMm : ex.meaningEn,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isMm ? ex.meaningEn : ex.meaningMm,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colors.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                    if ((isMm ? ex.breakdownMm : ex.breakdownEn) != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: colors.secondaryContainer.withValues(
                            alpha: 0.55,
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          (isMm ? ex.breakdownMm : ex.breakdownEn)!,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: colors.onSecondaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

          const SizedBox(height: 14),

          // ── 4. Quick Tip Card ──
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.tertiaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: colors.tertiary.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.tips_and_updates_rounded, color: colors.tertiary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isMm ? 'အလွယ်မှတ်နည်း (Quick Tip)' : 'Quick Tip',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: colors.tertiary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isMm ? lesson.tipMm : lesson.tipEn,
                        style: const TextStyle(fontSize: 13.5, height: 1.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),

          // ── 5. Interactive Mini Quiz ──
          _sectionHeader(
            icon: Icons.quiz_rounded,
            title: isMm
                ? 'လေ့ကျင့်ခန်းအတို (${lesson.quizzes.length} ပုဒ်)'
                : 'Mini Check (${lesson.quizzes.length} Questions)',
            color: accent,
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < lesson.quizzes.length; i++)
            _buildQuizCard(i, lesson.quizzes[i], isMm, colors, accent),

          if (_allAnswered) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: accent.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  Icon(Icons.emoji_events_rounded, color: accent, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isMm
                              ? 'ရမှတ်: $_correctCount / ${lesson.quizzes.length}'
                              : 'Score: $_correctCount / ${lesson.quizzes.length}',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _correctCount == lesson.quizzes.length
                              ? (isMm
                                  ? 'အထူးကောင်းမွန်ပါသည်! သင်ခန်းစာ ပြီးစီးကြောင်း မှတ်သားပြီးပါပြီ။'
                                  : 'Perfect! Lesson marked as completed.')
                              : (isMm
                                  ? 'ကောင်းပါသည်! ထပ်မံလေ့ကျင့်လိုပါက ပြန်ဖြေနိုင်ပါသည်။'
                                  : 'Good effort! You can retry anytime.'),
                          style: TextStyle(
                            fontSize: 12.5,
                            color: colors.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: _resetQuiz,
                    child: Text(isMm ? 'ပြန်ဖြေမည်' : 'Retry'),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 20),

          // ── Bottom Actions: Mark Complete & Next Lesson ──
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _toggleCompleted,
                  icon: Icon(
                    _isCompleted
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                  ),
                  label: Text(
                    _isCompleted
                        ? (isMm ? 'ပြီးစီးပြီး' : 'Completed')
                        : (isMm ? 'ပြီးစီးမှတ်မည်' : 'Mark Done'),
                  ),
                ),
              ),
              if (nextLesson != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => GrammarLessonDetailScreen(
                            lesson: nextLesson,
                            isMyanmar: isMm,
                            initialProgress: _progress,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: Text(isMm ? 'နောက်သင်ခန်းစာ' : 'Next Lesson'),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader({
    required IconData icon,
    required String title,
    required Color color,
  }) {
    return Row(
      children: [
        Icon(icon, size: 19, color: color),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuizCard(
    int qIndex,
    GrammarMiniQuiz quiz,
    bool isMm,
    ColorScheme colors,
    Color accent,
  ) {
    final selected = _selectedAnswers[qIndex];
    final answered = selected != null;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${qIndex + 1}. ${isMm ? quiz.questionMm : quiz.questionEn}',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            for (var optIdx = 0; optIdx < quiz.options.length; optIdx++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: _buildOptionTile(
                  label: quiz.options[optIdx],
                  answered: answered,
                  isSelected: selected == optIdx,
                  isCorrect: quiz.correctIndex == optIdx,
                  onTap: () => _onSelectOption(qIndex, optIdx),
                  colors: colors,
                ),
              ),
            if (answered) ...[
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: (selected == quiz.correctIndex
                          ? const Color(0xFF1F7A5C)
                          : colors.error)
                      .withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  isMm ? quiz.explanationMm : quiz.explanationEn,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: colors.onSurface,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildOptionTile({
    required String label,
    required bool answered,
    required bool isSelected,
    required bool isCorrect,
    required VoidCallback onTap,
    required ColorScheme colors,
  }) {
    Color borderColor = colors.outlineVariant.withValues(alpha: 0.55);
    Color bgColor = colors.surfaceContainerLow;
    IconData? trailing;
    Color? trailingColor;

    if (answered) {
      if (isCorrect) {
        borderColor = const Color(0xFF1F7A5C);
        bgColor = const Color(0xFF1F7A5C).withValues(alpha: 0.12);
        trailing = Icons.check_circle_rounded;
        trailingColor = const Color(0xFF1F7A5C);
      } else if (isSelected) {
        borderColor = colors.error;
        bgColor = colors.error.withValues(alpha: 0.1);
        trailing = Icons.cancel_rounded;
        trailingColor = colors.error;
      }
    }

    return InkWell(
      borderRadius: BorderRadius.circular(11),
      onTap: answered ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: (isSelected || (answered && isCorrect))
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
}
