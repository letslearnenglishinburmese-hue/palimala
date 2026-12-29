import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../app_data.dart';
import '../services/learning_stats_service.dart';
import '../services/pali_game_level_engine.dart';
import '../services/tts_service.dart';

class SentenceBuilderItem {
  final String paliMm;
  final String paliRoman;
  final String translateMm;
  final String translateEn;

  const SentenceBuilderItem({
    required this.paliMm,
    required this.paliRoman,
    required this.translateMm,
    required this.translateEn,
  });

  /// Extracts playable multi-word Pāḷi sentences from any [SubCategory].
  static List<SentenceBuilderItem> fromSubCategory(SubCategory subCategory) {
    final results = <SentenceBuilderItem>[];

    if (subCategory.story != null) {
      for (final s in subCategory.story!.sentences) {
        if (_wordCount(s.paliRoman) >= 3) {
          results.add(
            SentenceBuilderItem(
              paliMm: s.paliMm,
              paliRoman: s.paliRoman,
              translateMm: s.translateMm,
              translateEn: s.translateEn,
            ),
          );
        }
      }
      return results;
    }

    if (subCategory.dialogueList != null) {
      for (final d in subCategory.dialogueList!) {
        if (_wordCount(d.paliRoman) >= 3) {
          results.add(
            SentenceBuilderItem(
              paliMm: d.paliMm,
              paliRoman: d.paliRoman,
              translateMm: d.translateMm,
              translateEn: d.translateEn,
            ),
          );
        }
      }
      return results;
    }

    for (final v in subCategory.vocabList ?? const <VocabItem>[]) {
      final ex = v.example;
      if (ex != null && _wordCount(ex.paliRoman) >= 3) {
        results.add(
          SentenceBuilderItem(
            paliMm: ex.paliMm,
            paliRoman: ex.paliRoman,
            translateMm: ex.translateMm,
            translateEn: ex.translateEn,
          ),
        );
      } else if (_wordCount(v.paliRoman) >= 3) {
        results.add(
          SentenceBuilderItem(
            paliMm: v.paliMm,
            paliRoman: v.paliRoman,
            translateMm: v.translateMm,
            translateEn: v.translateEn,
          ),
        );
      }
    }
    return results;
  }

  static int _wordCount(String text) =>
      text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
}

/// Interactive Duolingo-style Pāḷi word-order sentence builder exercise.
class SentenceBuilderScreen extends StatefulWidget {
  final List<SentenceBuilderItem> items;
  final bool isMyanmar;
  final Random? random;

  const SentenceBuilderScreen({
    super.key,
    required this.items,
    required this.isMyanmar,
    this.random,
  });

  @override
  State<SentenceBuilderScreen> createState() => _SentenceBuilderScreenState();
}

class _SentenceBuilderScreenState extends State<SentenceBuilderScreen> {
  late final Random _random;
  late List<SentenceBuilderItem> _sessionItems;
  final List<SentenceBuilderItem> _missedItems = [];

  int _index = 0;
  int _score = 0;
  bool _checked = false;
  bool _isCorrect = false;
  bool _isFinished = false;

  late List<String> _expectedTokens;
  late List<String> _bankTokens;
  final List<int> _selectedBankIndices = [];

  @override
  void initState() {
    super.initState();
    _random = widget.random ?? Random();
    _startSession(widget.items);
  }

  void _startSession(List<SentenceBuilderItem> source) {
    final pool = List<SentenceBuilderItem>.from(source);
    if (pool.length > 8) {
      pool.shuffle(_random);
      _sessionItems = pool.take(8).toList();
    } else {
      _sessionItems = pool;
    }
    _missedItems.clear();
    _index = 0;
    _score = 0;
    _isFinished = _sessionItems.isEmpty;
    if (!_isFinished) {
      _loadSentence(_sessionItems[0]);
    }
  }

  List<String> _tokenize(SentenceBuilderItem item) {
    final raw = widget.isMyanmar ? item.paliMm : item.paliRoman;
    return raw.trim().split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
  }

  void _loadSentence(SentenceBuilderItem item) {
    _expectedTokens = _tokenize(item);
    _bankTokens = List<String>.from(_expectedTokens)..shuffle(_random);
    if (_bankTokens.length > 1 &&
        isAcceptedSentenceOrder(
          _bankTokens.join(' '),
          _expectedTokens.join(' '),
        )) {
      final first = _bankTokens.removeAt(0);
      _bankTokens.add(first);
    }
    _selectedBankIndices.clear();
    _checked = false;
    _isCorrect = false;
  }

  void _toggleBankToken(int bankIndex) {
    if (_checked) return;
    setState(() {
      if (_selectedBankIndices.contains(bankIndex)) {
        _selectedBankIndices.remove(bankIndex);
      } else {
        _selectedBankIndices.add(bankIndex);
      }
    });
  }

  @override
  void dispose() {
    unawaited(TtsService.stop());
    super.dispose();
  }

  void _useHint() {
    if (_checked || _expectedTokens.isEmpty) return;
    // Find the first index where the user's chosen token does not match
    // the expected token, and trim any wrong tail before placing the hint.
    var mismatchAt = 0;
    while (mismatchAt < _selectedBankIndices.length &&
        mismatchAt < _expectedTokens.length &&
        _bankTokens[_selectedBankIndices[mismatchAt]] ==
            _expectedTokens[mismatchAt]) {
      mismatchAt++;
    }
    if (mismatchAt >= _expectedTokens.length) return;
    final trimmedSelection = _selectedBankIndices.sublist(0, mismatchAt);
    final nextExpected = _expectedTokens[mismatchAt];
    for (var i = 0; i < _bankTokens.length; i++) {
      if (!trimmedSelection.contains(i) && _bankTokens[i] == nextExpected) {
        setState(() {
          _selectedBankIndices
            ..clear()
            ..addAll(trimmedSelection)
            ..add(i);
        });
        return;
      }
    }
  }

  void _checkAnswer() {
    if (_checked) return;
    final built = _selectedBankIndices.map((i) => _bankTokens[i]).join(' ');
    final expected = _expectedTokens.join(' ');
    final correct = isAcceptedSentenceOrder(built, expected);
    final current = _sessionItems[_index];

    setState(() {
      _checked = true;
      _isCorrect = correct;
      if (correct) {
        _score++;
      } else if (!_missedItems.contains(current)) {
        _missedItems.add(current);
      }
    });
    TtsService.speakPali(current.paliRoman);
  }

  void _nextSentence() {
    if (_index + 1 >= _sessionItems.length) {
      if (_sessionItems.isNotEmpty) {
        unawaited(
          LearningStatsService.recordQuizResult(
            total: _sessionItems.length,
            correct: _score,
          ),
        );
      }
      setState(() => _isFinished = true);
      return;
    }
    setState(() {
      _index++;
      _loadSentence(_sessionItems[_index]);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final colors = Theme.of(context).colorScheme;

    if (_isFinished) {
      return Scaffold(
        appBar: AppBar(
          title: Text(isMm ? 'ဝါကျစီ လေ့ကျင့်ခန်း' : 'Sentence Builder'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.emoji_events_rounded,
                  size: 64,
                  color: colors.primary,
                ),
                const SizedBox(height: 12),
                Text(
                  isMm ? 'လေ့ကျင့်ခန်း ပြီးဆုံးပါပြီ' : 'Practice Complete',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isMm
                      ? 'အဖြေမှန် $_score / ${_sessionItems.length} ကြောင်း'
                      : '$_score of ${_sessionItems.length} sentences correct',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 20),
                if (_missedItems.isNotEmpty) ...[
                  FilledButton.tonalIcon(
                    onPressed: () {
                      final retry = List<SentenceBuilderItem>.from(
                        _missedItems,
                      );
                      setState(() => _startSession(retry));
                    },
                    icon: const Icon(Icons.replay_rounded),
                    label: Text(
                      isMm
                          ? 'မှားသွားသော ဝါကျများ ပြန်လေ့ကျင့်ရန် (${_missedItems.length})'
                          : 'Retry missed sentences (${_missedItems.length})',
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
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

    final current = _sessionItems[_index];
    return Scaffold(
      appBar: AppBar(
        title: Text(isMm ? 'ဝါကျစီ လေ့ကျင့်ခန်း' : 'Sentence Builder'),
        actions: [
          IconButton(
            tooltip: isMm ? 'အသံနားထောင်ရန်' : 'Listen',
            icon: const Icon(Icons.volume_up_rounded),
            onPressed: () => TtsService.speakPali(current.paliRoman),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          LinearProgressIndicator(
            value: (_index + 1) / _sessionItems.length,
            minHeight: 7,
            borderRadius: BorderRadius.circular(8),
          ),
          const SizedBox(height: 12),
          Text(
            isMm
                ? 'ဝါကျ ${_index + 1} / ${_sessionItems.length}'
                : 'SENTENCE ${_index + 1} OF ${_sessionItems.length}',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 16),
          Card(
            color: colors.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isMm
                        ? 'အောက်ပါအဓိပ္ပာယ်နှင့် ကိုက်ညီအောင် ပါဠိဝါကျ စီပါ —'
                        : 'Arrange the Pāḷi words to match this meaning:',
                    style: TextStyle(
                      fontSize: 13,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isMm ? current.translateMm : current.translateEn,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            constraints: const BoxConstraints(minHeight: 84),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _checked
                  ? (_isCorrect
                        ? Colors.green.withValues(alpha: 0.12)
                        : colors.errorContainer.withValues(alpha: 0.45))
                  : colors.surfaceContainerHighest.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _checked
                    ? (_isCorrect ? Colors.green : colors.error)
                    : colors.outlineVariant,
              ),
            ),
            child: _selectedBankIndices.isEmpty
                ? Center(
                    child: Text(
                      isMm
                          ? 'အောက်က စကားလုံးတုံးလေးတွေကို အစဉ်လိုက် နှိပ်ပါ'
                          : 'Tap the word tiles below in order',
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                  )
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final bankIdx in _selectedBankIndices)
                        InputChip(
                          label: Text(
                            _bankTokens[bankIdx],
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onPressed: _checked
                              ? null
                              : () => _toggleBankToken(bankIdx),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < _bankTokens.length; i++)
                ActionChip(
                  label: Text(
                    _bankTokens[i],
                    style: TextStyle(
                      fontSize: 16,
                      color: _selectedBankIndices.contains(i)
                          ? colors.onSurface.withValues(alpha: 0.3)
                          : null,
                    ),
                  ),
                  onPressed: _checked || _selectedBankIndices.contains(i)
                      ? null
                      : () => _toggleBankToken(i),
                ),
            ],
          ),
          const SizedBox(height: 20),
          if (!_checked)
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _useHint,
                  icon: const Icon(Icons.lightbulb_outline_rounded),
                  label: Text(isMm ? 'အရိပ်အမြွက်' : 'Hint'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed:
                        _selectedBankIndices.length == _expectedTokens.length
                        ? _checkAnswer
                        : null,
                    icon: const Icon(Icons.check_rounded),
                    label: Text(isMm ? 'စစ်ဆေးရန်' : 'Check'),
                  ),
                ),
              ],
            )
          else ...[
            Text(
              _isCorrect
                  ? (isMm ? 'အဖြေမှန်ပါသည်!' : 'Correct!')
                  : (isMm
                        ? 'အဖြေမှန်: ${current.paliMm}'
                        : 'Correct: ${current.paliRoman}'),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: _isCorrect ? Colors.green.shade700 : colors.error,
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _nextSentence,
              icon: const Icon(Icons.arrow_forward_rounded),
              label: Text(
                _index + 1 >= _sessionItems.length
                    ? (isMm ? 'ရလဒ်ကြည့်ရန်' : 'See results')
                    : (isMm ? 'နောက်ဝါကျ' : 'Next sentence'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
