import 'dart:math';

import 'package:flutter/material.dart';

import '../models/pali_song_models.dart';
import '../services/learning_stats_service.dart';
import '../services/tts_service.dart';

class _LyricQuizQuestion {
  final PaliSongLyricLine line;
  final String maskedRoman;
  final String maskedMm;
  final String answerRoman;
  final String answerMm;
  final List<String> optionsRoman;
  final List<String> optionsMm;

  const _LyricQuizQuestion({
    required this.line,
    required this.maskedRoman,
    required this.maskedMm,
    required this.answerRoman,
    required this.answerMm,
    required this.optionsRoman,
    required this.optionsMm,
  });
}

/// Fill-in-the-blank mini-quiz generated from a Pāḷi song's lyrics to reinforce
/// active vocabulary recall and spoken patterns.
class PaliSongQuizScreen extends StatefulWidget {
  final PaliSong song;
  final bool isMyanmar;

  const PaliSongQuizScreen({
    super.key,
    required this.song,
    required this.isMyanmar,
  });

  @override
  State<PaliSongQuizScreen> createState() => _PaliSongQuizScreenState();
}

class _PaliSongQuizScreenState extends State<PaliSongQuizScreen> {
  late final List<_LyricQuizQuestion> _questions;
  int _index = 0;
  int _score = 0;
  int? _selectedOptionIndex;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _questions = _buildQuestions(widget.song);
  }

  static List<String> _tokenize(String text) {
    return text
        .split(RegExp(r'\s+'))
        .map((w) => w.replaceAll(RegExp(r'[။၊.,?!“”"()\[\]—–-]'), '').trim())
        .where((w) => w.isNotEmpty)
        .toList();
  }

  static List<_LyricQuizQuestion> _buildQuestions(PaliSong song) {
    final rng = Random(song.id.hashCode);
    // Deduplicate repeated lines (e.g. Chorus repeats) so every question is fresh.
    final seenRoman = <String>{};
    final uniqueLines = <PaliSongLyricLine>[];
    for (final line in song.lyrics) {
      final key = line.paliRoman.toLowerCase();
      if (seenRoman.add(key)) {
        uniqueLines.add(line);
      }
    }

    // Build a pool of (roman, mm) word pairs from aligned lines.
    final wordPairs = <(String, String)>[];
    final candidateLines = <(PaliSongLyricLine, List<String>, List<String>)>[];
    for (final line in uniqueLines) {
      final romanWords = _tokenize(line.paliRoman);
      final mmWords = _tokenize(line.paliMm);
      if (romanWords.length >= 2 && romanWords.length == mmWords.length) {
        candidateLines.add((line, romanWords, mmWords));
        for (var i = 0; i < romanWords.length; i++) {
          if (romanWords[i].length >= 3) {
            wordPairs.add((romanWords[i], mmWords[i]));
          }
        }
      }
    }

    if (candidateLines.isEmpty || wordPairs.length < 4) {
      return const [];
    }

    candidateLines.shuffle(rng);
    final selected = candidateLines.take(5).toList();
    final questions = <_LyricQuizQuestion>[];

    for (final entry in selected) {
      final (line, romanWords, mmWords) = entry;
      // Prefer longer, content-rich words as the blank target.
      final validIndices = <int>[
        for (var i = 0; i < romanWords.length; i++)
          if (romanWords[i].length >= 3) i,
      ];
      if (validIndices.isEmpty) continue;
      final targetIdx = validIndices[rng.nextInt(validIndices.length)];
      final answerRoman = romanWords[targetIdx];
      final answerMm = mmWords[targetIdx];

      final maskedRoman = line.paliRoman.replaceFirst(answerRoman, '______');
      final maskedMm = line.paliMm.replaceFirst(answerMm, '______');

      // Pick 3 distinct distractors from the song's vocabulary.
      final distractors = <(String, String)>[];
      final usedLower = <String>{answerRoman.toLowerCase()};
      final shuffledPool = [...wordPairs]..shuffle(rng);
      for (final pair in shuffledPool) {
        if (usedLower.add(pair.$1.toLowerCase())) {
          distractors.add(pair);
          if (distractors.length == 3) break;
        }
      }
      if (distractors.length < 3) continue;

      final combined = [(answerRoman, answerMm), ...distractors]..shuffle(rng);
      questions.add(
        _LyricQuizQuestion(
          line: line,
          maskedRoman: maskedRoman,
          maskedMm: maskedMm,
          answerRoman: answerRoman,
          answerMm: answerMm,
          optionsRoman: [for (final p in combined) p.$1],
          optionsMm: [for (final p in combined) p.$2],
        ),
      );
    }

    return questions;
  }

  void _selectOption(int idx) {
    if (_selectedOptionIndex != null) return;
    final q = _questions[_index];
    final isCorrect = q.optionsRoman[idx] == q.answerRoman;
    setState(() {
      _selectedOptionIndex = idx;
      if (isCorrect) _score++;
    });
  }

  void _next() {
    if (_index + 1 >= _questions.length) {
      setState(() => _finished = true);
      LearningStatsService.recordQuizResult(
        total: _questions.length,
        correct: _score,
      );
    } else {
      setState(() {
        _index++;
        _selectedOptionIndex = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isMm = widget.isMyanmar;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isMm ? 'သီချင်းစာသား ကွက်လပ်ဖြည့်' : 'Lyric Fill-in-the-Blank',
        ),
      ),
      body: _questions.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  isMm
                      ? 'ဒီသီချင်းအတွက် ကွက်လပ်ဖြည့်မေးခွန်း မထုတ်နိုင်သေးပါ။'
                      : 'Not enough lyric lines to generate a quiz.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : _finished
          ? _buildSummary(colors, isMm)
          : _buildQuestionView(colors, isMm),
    );
  }

  Widget _buildQuestionView(ColorScheme colors, bool isMm) {
    final q = _questions[_index];
    final answered = _selectedOptionIndex != null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              isMm
                  ? 'မေးခွန်း ${_index + 1} / ${_questions.length}'
                  : 'Question ${_index + 1} / ${_questions.length}',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: colors.primary,
              ),
            ),
            Text(
              isMm ? 'ရမှတ်: $_score' : 'Score: $_score',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: (_index + (answered ? 1 : 0)) / _questions.length,
          borderRadius: BorderRadius.circular(8),
        ),
        const SizedBox(height: 20),
        Card(
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.6)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isMm
                            ? 'ကွက်လပ်ထဲတွင် မှန်ကန်သော ပါဠိစကားလုံး ရွေးပါ'
                            : 'Choose the missing Pāḷi word',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: colors.primary,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: isMm ? 'အသံနားထောင်ရန်' : 'Listen',
                      icon: const Icon(Icons.volume_up_rounded),
                      onPressed: () => TtsService.speakPali(q.line.paliRoman),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  q.maskedMm,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  q.maskedRoman,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        q.line.meaningMm,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        q.line.meaningEn,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontStyle: FontStyle.italic,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        for (var i = 0; i < q.optionsRoman.length; i++) ...[
          _buildOptionTile(q, i, colors),
          const SizedBox(height: 10),
        ],
        if (answered) ...[
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _next,
            icon: Icon(
              _index + 1 >= _questions.length
                  ? Icons.emoji_events_rounded
                  : Icons.arrow_forward_rounded,
            ),
            label: Text(
              _index + 1 >= _questions.length
                  ? (isMm ? 'ရလဒ်ကြည့်မည်' : 'See Results')
                  : (isMm ? 'နောက်မေးခွန်း' : 'Next Question'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildOptionTile(_LyricQuizQuestion q, int idx, ColorScheme colors) {
    final answered = _selectedOptionIndex != null;
    final isSelected = _selectedOptionIndex == idx;
    final isCorrect = q.optionsRoman[idx] == q.answerRoman;

    Color? bg;
    Color border = colors.outlineVariant;
    IconData? trailingIcon;

    if (answered) {
      if (isCorrect) {
        bg = Colors.teal.withValues(alpha: 0.14);
        border = Colors.teal;
        trailingIcon = Icons.check_circle_rounded;
      } else if (isSelected) {
        bg = colors.errorContainer.withValues(alpha: 0.65);
        border = colors.error;
        trailingIcon = Icons.cancel_rounded;
      }
    }

    return Material(
      color: bg ?? colors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: answered ? null : () => _selectOption(idx),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border, width: isSelected || (answered && isCorrect) ? 1.6 : 1),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      q.optionsMm[idx],
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      q.optionsRoman[idx],
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailingIcon != null)
                Icon(
                  trailingIcon,
                  color: isCorrect ? Colors.teal : colors.error,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummary(ColorScheme colors, bool isMm) {
    final percent = (_score / _questions.length * 100).round();
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              percent >= 80 ? Icons.emoji_events_rounded : Icons.music_note_rounded,
              size: 64,
              color: Colors.amber.shade700,
            ),
            const SizedBox(height: 14),
            Text(
              isMm
                  ? 'ရမှတ် $_score / ${_questions.length} ($percent%)'
                  : 'Score: $_score / ${_questions.length} ($percent%)',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              percent >= 80
                  ? (isMm
                      ? 'သာဓုပါ! ဒီသီချင်းထဲက ပါဠိစကားလုံးတွေကို ကောင်းကောင်းမှတ်မိနေပါပြီ။'
                      : 'Excellent! You have mastered the key Pāḷi words in this song.')
                  : (isMm
                      ? 'သီချင်းကို နောက်တစ်ခေါက် နားထောင်ပြီး ပြန်ဖြေကြည့်ပါဦး။'
                      : 'Listen once more and try again to master every line!'),
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 22),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                OutlinedButton.icon(
                  onPressed: () {
                    setState(() {
                      _index = 0;
                      _score = 0;
                      _selectedOptionIndex = null;
                      _finished = false;
                    });
                  },
                  icon: const Icon(Icons.replay_rounded),
                  label: Text(isMm ? 'ပြန်ဖြေမည်' : 'Try Again'),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(isMm ? 'သီချင်းဆီပြန်မည်' : 'Back to Song'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
