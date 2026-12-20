import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/pali_ai_checker_service.dart';
import '../services/pali_chat_service.dart';
import '../services/tts_service.dart';
import '../widgets/pali_diacritic_bar.dart';

/// Dedicated AI Pāḷi Grammar Checker screen (Free Cloudflare Worker + Gemini Flash).
class PaliAiCheckerScreen extends StatefulWidget {
  final bool isMyanmar;
  final String? initialText;

  const PaliAiCheckerScreen({
    super.key,
    required this.isMyanmar,
    this.initialText,
  });

  @override
  State<PaliAiCheckerScreen> createState() => _PaliAiCheckerScreenState();
}

class _PaliAiCheckerScreenState extends State<PaliAiCheckerScreen> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialText ?? '',
  );
  bool _checking = false;
  int _remainingToday = PaliAiCheckerService.dailyLimit;
  PaliAiCheckResult? _result;
  String? _error;

  static const _sampleSentences = [
    (
      mm: 'ပုရိသာ ဝိဟာရံ ဂစ္ဆတိ။',
      roman: 'Purisā vihāraṃ gacchati.',
      hintMm: 'ဝုစ်အမှား စမ်းစစ်ရန်',
      hintEn: 'Test plural agreement',
    ),
    (
      mm: 'အဟံ ဓမ္မံ သုဏာတိ။',
      roman: 'Ahaṃ dhammaṃ suṇāti.',
      hintMm: 'ပုရိသအမှား စမ်းစစ်ရန်',
      hintEn: 'Test 1st person verb',
    ),
    (
      mm: 'အဟံ အဇ္ဇ ပါဠိဘာသံ သိက္ခာမိ။',
      roman: 'Ahaṃ ajja pāḷibhāsaṃ sikkhāmi.',
      hintMm: 'ဝါကျအမှန် စမ်းစစ်ရန်',
      hintEn: 'Test valid sentence',
    ),
  ];

  @override
  void initState() {
    super.initState();
    unawaited(_loadRemaining());
  }

  @override
  void dispose() {
    _controller.dispose();
    unawaited(TtsService.stop().catchError((_) {}));
    super.dispose();
  }

  Future<void> _loadRemaining() async {
    final rem = await PaliAiCheckerService.getRemainingToday();
    if (mounted) setState(() => _remainingToday = rem);
  }

  Future<void> _runCheck() async {
    if (_checking) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final res = await PaliAiCheckerService.checkSentence(
        text: _controller.text,
        isMyanmar: widget.isMyanmar,
      );
      final rem = await PaliAiCheckerService.getRemainingToday();
      if (!mounted) return;
      setState(() {
        _result = res;
        _remainingToday = rem;
      });
    } on PaliAiCheckerException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.localized(widget.isMyanmar));
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  void _copyText(String text, bool isMm) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(
            isMm ? 'ကူးယူပြီးပါပြီ။' : 'Copied to clipboard.',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isMm ? 'AI ပါဠိသဒ္ဒါ စစ်ဆေးခန်း' : 'AI Pāḷi Grammar Checker',
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  isMm
                      ? '$_remainingToday/${PaliAiCheckerService.dailyLimit} ကျန်'
                      : '$_remainingToday/${PaliAiCheckerService.dailyLimit} left',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: cs.onPrimaryContainer,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          // Intro Banner
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF4338CA).withValues(alpha: 0.12),
                  const Color(0xFF0F766E).withValues(alpha: 0.10),
                ],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: const Color(0xFF4338CA).withValues(alpha: 0.28),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4338CA),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    isMm
                        ? 'မြန်မာပါဠိ သို့မဟုတ် ရိုမာန်ပါဠိဝါကျ ရေးထည့်ပြီး သဒ္ဒါမှန်/မှားနှင့် ပြင်ဆင်ချက်ကို AI ဖြင့် ချက်ချင်းစစ်ဆေးနိုင်ပါသည်။'
                        : 'Enter a Pāḷi sentence in Myanmar or Roman script to check grammar, get corrections, and see word breakdowns.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: cs.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Collapsible Roman Pāḷi Diacritic Bar
          PaliDiacriticBar(
            controller: _controller,
            isMyanmar: isMm,
          ),
          const SizedBox(height: 6),

          // Input Field
          TextField(
            controller: _controller,
            minLines: 3,
            maxLines: 5,
            maxLength: 600,
            decoration: InputDecoration(
              hintText: isMm
                  ? 'ဥပမာ — အဟံ အဇ္ဇ ပါဠိဘာသံ သိက္ခာမိ။'
                  : 'e.g. Ahaṃ ajja pāḷibhāsaṃ sikkhāmi.',
              filled: true,
              fillColor: cs.surfaceContainerLow,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          const SizedBox(height: 6),

          // Quick Sample Chips
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final s in _sampleSentences)
                ActionChip(
                  label: Text(
                    isMm ? s.hintMm : s.hintEn,
                    style: const TextStyle(fontSize: 12),
                  ),
                  onPressed: () {
                    _controller.text = isMm ? s.mm : s.roman;
                    setState(() {
                      _result = null;
                      _error = null;
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 14),

          // Check Button
          FilledButton.icon(
            onPressed: _checking ? null : _runCheck,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: _checking
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.auto_awesome_rounded),
            label: Text(
              _checking
                  ? (isMm ? 'AI ဖြင့် စစ်ဆေးနေပါသည်...' : 'Checking with AI...')
                  : (isMm ? 'AI ဖြင့် စစ်ဆေးမည်' : 'Check Pāḷi with AI'),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ),

          if (_error != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cs.errorContainer.withValues(alpha: 0.75),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded, color: cs.onErrorContainer),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: cs.onErrorContainer,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (_result != null) ...[
            const SizedBox(height: 18),
            _buildResultCards(_result!, isMm, cs),
          ],
        ],
      ),
    );
  }

  Widget _buildResultCards(
    PaliAiCheckResult res,
    bool isMm,
    ColorScheme cs,
  ) {
    final statusColor = res.isCorrect
        ? const Color(0xFF15803D)
        : const Color(0xFFD97706);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Status + Corrected Sentence Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: statusColor.withValues(alpha: 0.4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    res.isCorrect
                        ? Icons.check_circle_rounded
                        : Icons.edit_note_rounded,
                    color: statusColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      res.isCorrect
                          ? (isMm
                                ? 'သဒ္ဒါ မှန်ကန်ပါသည်!'
                                : 'Grammatically Correct!')
                          : (isMm
                                ? 'ပြင်ဆင်ထားသော ပါဠိဝါကျအမှန်'
                                : 'Suggested Grammar Correction'),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: statusColor,
                      ),
                    ),
                  ),
                ],
              ),
              if (res.correctedPaliMm.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  res.correctedPaliMm,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
              if (res.correctedPaliRoman.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  res.correctedPaliRoman,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  if (res.correctedPaliRoman.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () =>
                          TtsService.speakPali(res.correctedPaliRoman),
                      icon: const Icon(Icons.volume_up_rounded, size: 17),
                      label: Text(isMm ? 'အသံနားထောင်' : 'Listen'),
                    ),
                  OutlinedButton.icon(
                    onPressed: () => _copyText(
                      isMm ? res.correctedPaliMm : res.correctedPaliRoman,
                      isMm,
                    ),
                    icon: const Icon(Icons.copy_rounded, size: 17),
                    label: Text(isMm ? 'ကူးယူမည်' : 'Copy'),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      try {
                        final ok = await PaliChatService.reportAiOutput(
                          inputText: _controller.text.trim(),
                          aiOutput: isMm
                              ? res.correctedPaliMm
                              : res.correctedPaliRoman,
                          reason: 'User flagged AI grammar result',
                        );
                        if (!mounted) return;
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              ok
                                  ? (isMm
                                        ? 'AI ရလဒ်ကို စစ်ဆေးရန် တိုင်ကြားပြီးပါပြီ။'
                                        : 'AI output flagged for review.')
                                  : (isMm
                                        ? 'တိုင်ကြားရန် ပါဠိစကားပြောခန်း အကောင့်ဖြင့် အရင်ဝင်ပါ။ (သို့မဟုတ် palimalafamily@gmail.com သို့ ပေးပို့နိုင်ပါသည်။)'
                                        : 'Please sign in to report AI output (or email palimalafamily@gmail.com).'),
                            ),
                          ),
                        );
                      } catch (_) {
                        if (!mounted) return;
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              isMm
                                  ? 'တိုင်ကြားချက် ပေးပို့၍ မရပါ။ အင်တာနက်လိုင်း စစ်ဆေးပါ။'
                                  : 'Could not submit report. Please check your connection.',
                            ),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.flag_outlined, size: 17),
                    label: Text(isMm ? 'တိုင်ကြား' : 'Flag AI'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                isMm
                    ? 'မှတ်ချက် — AI မှ ထုတ်ပေးသော အဖြေဖြစ်၍ အမှားပါနိုင်ပါသည်။ ဆရာများနှင့် သဒ္ဒါကျမ်းများတွင် တိုက်ဆိုင်စစ်ဆေးပါ။'
                    : 'Note: AI-generated output may contain errors. Please verify with teachers and Pāḷi grammars.',
                style: TextStyle(
                  fontSize: 11.5,
                  color: cs.onSurfaceVariant,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2. Explanation Card
        if (res.explanation.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLow,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: cs.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMm ? '💡 သဒ္ဒါ ရှင်းလင်းချက်' : '💡 Grammar Explanation',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: cs.primary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  res.explanation,
                  style: const TextStyle(fontSize: 13.5, height: 1.5),
                ),
              ],
            ),
          ),

        // 3. Word-by-word Breakdown
        if (res.breakdown.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLow,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: cs.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMm ? '🔍 ပုဒ်အလိုက် ခွဲခြမ်းစိတ်ဖြာချက်' : '🔍 Word Breakdown',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: cs.primary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final b in res.breakdown)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: cs.secondaryContainer.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${b.word} — ${b.grammar}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: cs.onSecondaryContainer,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],

        // 4. Natural Suggestion Card
        if (res.naturalSuggestionMm.isNotEmpty ||
            res.naturalSuggestionRoman.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF0F766E).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFF0F766E).withValues(alpha: 0.3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMm
                      ? '✨ ပိုမိုသဘာဝကျသော အသုံးအနှုန်း'
                      : '✨ More Natural Pāḷi Phrasing',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: Color(0xFF0F766E),
                  ),
                ),
                const SizedBox(height: 6),
                if (res.naturalSuggestionMm.isNotEmpty)
                  Text(
                    res.naturalSuggestionMm,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                if (res.naturalSuggestionRoman.isNotEmpty)
                  Text(
                    res.naturalSuggestionRoman,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
