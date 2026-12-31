import 'dart:math';

import 'package:flutter/material.dart';

import '../main.dart' show AppLanguage;
import '../services/haptic_service.dart';
import '../services/learning_stats_service.dart';
import '../services/pali_chandas_engine.dart';
import '../widgets/language_mode_switcher.dart';
import 'gatha_composer_screens.dart';

/// Dedicated practice & games hub for the `pali_gatha_composition` category.
class GathaPracticeHubScreen extends StatefulWidget {
  final AppLanguage currentLang;
  final VoidCallback? onLanguageToggle;

  const GathaPracticeHubScreen({
    super.key,
    required this.currentLang,
    this.onLanguageToggle,
  });

  @override
  State<GathaPracticeHubScreen> createState() => _GathaPracticeHubScreenState();
}

class _GathaPracticeHubScreenState extends State<GathaPracticeHubScreen> {
  late AppLanguage _currentLang;

  @override
  void initState() {
    super.initState();
    _currentLang = widget.currentLang;
  }

  void _toggleLanguage() {
    setState(() {
      _currentLang = _currentLang == AppLanguage.myanmar
          ? AppLanguage.english
          : AppLanguage.myanmar;
    });
    widget.onLanguageToggle?.call();
  }

  @override
  Widget build(BuildContext context) {
    final isMm = _currentLang == AppLanguage.myanmar;
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isMm ? 'ဂါထာစီ ဂိမ်းနှင့် လေ့ကျင့်ခန်း' : 'Gāthā Practice & Games',
        ),
        actions: [
          LanguageModeSwitcher(
            currentLang: _currentLang,
            onLanguageToggle: _toggleLanguage,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  colors.primaryContainer,
                  colors.secondaryContainer.withValues(alpha: 0.75),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    Icons.history_edu_rounded,
                    size: 30,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isMm
                            ? 'ဆန်းကျမ်း လက်တွေ့လေ့ကျင့်ခန်းများ'
                            : 'Interactive Chandas Drills',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isMm
                            ? 'လဟု-ဂရု ခွဲခြင်းမှစ၍ ဂိုဏ်း ၈ ပါးနှင့် ဆန်းကိုက်ဂါထာ ဖြည့်စွက်ခြင်းအထိ အဆင့်လိုက် လေ့ကျင့်ပါ။'
                            : 'Master Lahu/Garu weights, the 8 Gaṇas, and meter-accurate verse choices step by step.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _HubGameCard(
            icon: Icons.graphic_eq_rounded,
            accentColor: const Color(0xFF2E7D32),
            badge: isMm ? 'အခြေခံ • ဂိမ်း (၁)' : 'Beginner • Game 1',
            title: isMm ? 'ဂရု (+) / လဟု (-) အမြန်ခွဲဂိမ်း' : 'Garu (+) / Lahu (-) Tap Sprint',
            subtitle: isMm
                ? 'ဝဏ္ဏတစ်လုံးချင်းစီကို ဂရု (+) လား လဟု (-) လား အမြန်ခွဲခြားပြီး စည်းမျဉ်းအကြောင်းရင်း ချက်ချင်းလေ့လာပါ။'
                : 'Tap Garu (+) or Lahu (-) syllable by syllable with instant prosody rule explanations.',
            onTap: () {
              HapticService.selection();
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => LahuGaruSprintScreen(isMyanmar: isMm),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          _HubGameCard(
            icon: Icons.grid_view_rounded,
            accentColor: const Color(0xFFD97706),
            badge: isMm ? 'အခြေခံ–အလယ် • ဂိမ်း (၂)' : 'Core • Game 2',
            title: isMm ? 'ဂိုဏ်း ၈ ပါး ဖမ်းဂိမ်း' : '8-Gaṇa Matcher',
            subtitle: isMm
                ? '၃ လုံးပါ ပါဠိပုဒ်များကို ကြည့်၍ မ၊ ယ၊ ရ၊ သ၊ တ၊ ဇ၊ ဘ၊ န ဂိုဏ်း ၈ ပါးထဲမှ မှန်ကန်သောဂိုဏ်းကို ရွေးချယ်ပါ။'
                : 'Identify which of the 8 classical Gaṇas (Ma, Ya, Ra, Sa, Ta, Ja, Bha, Na) matches each 3-syllable phrase.',
            onTap: () {
              HapticService.selection();
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => GanaMatcherGameScreen(isMyanmar: isMm),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          _HubGameCard(
            icon: Icons.auto_fix_high_rounded,
            accentColor: const Color(0xFF7C3AED),
            badge: isMm ? 'အလယ်အလတ် • ဂိမ်း (၃)' : 'Intermediate • Game 3',
            title: isMm
                ? 'ဆန်းကိုက် ကွက်လပ်ဖြည့် ပဟေဠိ'
                : 'Meter Gap-Fill Puzzle',
            subtitle: isMm
                ? 'ပထျာဝတ္တ၊ ဣန္ဒဝဇိရာ၊ ဒေါဓက၊ ဝံသဋ္ဌ၊ တောဋက၊ ရုစိရာ၊ ဝေတာလီ ဂါထာပါဒများတွင် ဆန်းကိုက်ပုဒ်အမှန်ကို ရွေးဖြည့်ပါ။'
                : 'Complete Pathyāvatta, Indavajirā, Dodhaka, Vaṃsaṭṭha, Toṭaka, Rucirā & Vetālīya lines by picking the meter-valid word.',
            onTap: () {
              HapticService.selection();
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => MeterGapFillGameScreen(isMyanmar: isMm),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          _HubGameCard(
            icon: Icons.extension_rounded,
            accentColor: const Color(0xFF0284C7),
            badge: isMm ? 'အလယ်အလတ် • ဂိမ်း (၄)' : 'Intermediate • Game 4',
            title: isMm ? 'ဂါထာစီ ပဟေဠိ' : 'Gāthā Word-Order Builder',
            subtitle: isMm
                ? 'ရောနှောနေသော ပါဠိပုဒ်များကို အနက်နှင့် ဆန်းနှစ်မျိုးလုံး ကိုက်ညီအောင် အစီအစဉ်တကျ နှိပ်စီပါ။'
                : 'Arrange scrambled Pāḷi words into meter-valid verse lines with a live + / - rhythm bar.',
            onTap: () {
              HapticService.selection();
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => GathaWordOrderBuilderScreen(isMyanmar: isMm),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          _HubGameCard(
            icon: Icons.edit_note_rounded,
            accentColor: const Color(0xFFBE185D),
            badge: isMm ? 'အဆင့်မြင့် • စတူဒီယို (၅)' : 'Advanced • Studio 5',
            title: isMm
                ? 'ကိုယ်ပိုင် ဂါထာစီ စတူဒီယို'
                : 'Live Gāthā Composer Studio',
            subtitle: isMm
                ? 'မြန်မာစာ သို့မဟုတ် Roman ဖြင့် ကိုယ်တိုင်ဂါထာရိုက်စီပြီး ဆန်းကိုက်/မကိုက် အချိန်နှင့်တစ်ပြေးညီ စစ်ဆေး၊ အသံထွက်နားထောင်ပါ။'
                : 'Compose your own Pāḷi verses in Myanmar or Roman script with real-time meter checking, TTS chanting & sharing.',
            onTap: () {
              HapticService.selection();
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => GathaComposerStudioScreen(isMyanmar: isMm),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _HubGameCard extends StatelessWidget {
  final IconData icon;
  final Color accentColor;
  final String badge;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _HubGameCard({
    required this.icon,
    required this.accentColor,
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      elevation: 1.5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.45)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: accentColor, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        badge,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: accentColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Icon(
                  Icons.chevron_right_rounded,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// GAME 1: Lahu–Garu Tap Sprint (လဟု-ဂရု အမြန်ခွဲဂိမ်း)
// ============================================================================

class _LahuGaruPrompt {
  final String paliMm;
  final String paliRoman;
  final String meaningMm;
  final String meaningEn;

  const _LahuGaruPrompt({
    required this.paliMm,
    required this.paliRoman,
    required this.meaningMm,
    required this.meaningEn,
  });
}

const List<_LahuGaruPrompt> _kLahuGaruPrompts = [
  _LahuGaruPrompt(
    paliMm: 'နမော တဿ',
    paliRoman: 'Namo tassa',
    meaningMm: 'ထိုမြတ်စွာဘုရားအား ရှိခိုးပါ၏',
    meaningEn: 'Homage to Him',
  ),
  _LahuGaruPrompt(
    paliMm: 'ဧဝံ မေ သုတံ',
    paliRoman: 'Evaṃ me sutaṃ',
    meaningMm: 'ဤသို့ အကျွန်ုပ် ကြားနာခဲ့ရပါ၏',
    meaningEn: 'Thus have I heard',
  ),
  _LahuGaruPrompt(
    paliMm: 'ဘဂဝတော',
    paliRoman: 'Bhagavato',
    meaningMm: 'ဘုန်းတော်ကြီးတော်မူသော ဘုရားအား',
    meaningEn: 'to the Blessed One',
  ),
  _LahuGaruPrompt(
    paliMm: 'မုနိ',
    paliRoman: 'muni',
    meaningMm: 'ရဟန်း / မုနိ',
    meaningEn: 'sage',
  ),
  _LahuGaruPrompt(
    paliMm: 'ဒါနံ',
    paliRoman: 'dānaṃ',
    meaningMm: 'အလှူဒါန',
    meaningEn: 'generosity',
  ),
  _LahuGaruPrompt(
    paliMm: 'ဓမ္မော',
    paliRoman: 'dhammo',
    meaningMm: 'တရားတော်',
    meaningEn: 'Dhamma',
  ),
  _LahuGaruPrompt(
    paliMm: 'သုဂတော',
    paliRoman: 'sugato',
    meaningMm: 'ကောင်းသောစကားကို ဆိုတော်မူသောဘုရား',
    meaningEn: 'Well-gone One',
  ),
  _LahuGaruPrompt(
    paliMm: 'ဗုဒ္ဓဿ',
    paliRoman: 'buddhassa',
    meaningMm: 'မြတ်စွာဘုရားအား',
    meaningEn: 'to the Buddha',
  ),
  _LahuGaruPrompt(
    paliMm: 'နိဗ္ဗာနံ',
    paliRoman: 'nibbānaṃ',
    meaningMm: 'နိဗ္ဗာန်',
    meaningEn: 'Nibbāna',
  ),
  _LahuGaruPrompt(
    paliMm: 'မင်္ဂလံ',
    paliRoman: 'maṅgalaṃ',
    meaningMm: 'မင်္ဂလာတရား',
    meaningEn: 'blessing',
  ),
];

class LahuGaruSprintScreen extends StatefulWidget {
  final bool isMyanmar;
  final Random? random;

  const LahuGaruSprintScreen({
    super.key,
    required this.isMyanmar,
    this.random,
  });

  @override
  State<LahuGaruSprintScreen> createState() => _LahuGaruSprintScreenState();
}

class _LahuGaruSprintScreenState extends State<LahuGaruSprintScreen> {
  static const int _roundCount = 6;
  late List<_LahuGaruPrompt> _rounds;
  int _roundIndex = 0;
  int _syllableIndex = 0;
  late List<ChandasSyllable> _syllables;
  final List<bool?> _results = [];

  int _totalSyllables = 0;
  int _correctSyllables = 0;
  int _streak = 0;
  String? _feedbackText;
  bool _feedbackIsError = false;
  bool _roundComplete = false;
  bool _sessionFinished = false;

  @override
  void initState() {
    super.initState();
    _startNewSession();
  }

  void _startNewSession() {
    final rng = widget.random ?? Random();
    final pool = List<_LahuGaruPrompt>.from(_kLahuGaruPrompts)..shuffle(rng);
    _rounds = pool.take(_roundCount).toList();
    _roundIndex = 0;
    _totalSyllables = 0;
    _correctSyllables = 0;
    _streak = 0;
    _sessionFinished = false;
    _loadRound(0);
  }

  void _loadRound(int index) {
    _roundIndex = index;
    _syllables = PaliChandasEngine.scanLine(_rounds[index].paliRoman);
    _syllableIndex = 0;
    _results
      ..clear()
      ..addAll(List<bool?>.filled(_syllables.length, null));
    _feedbackText = null;
    _feedbackIsError = false;
    _roundComplete = false;
  }

  void _answer(SyllableWeight chosen) {
    if (_roundComplete || _sessionFinished) return;
    final current = _syllables[_syllableIndex];
    final isCorrect = current.weight == chosen;

    setState(() {
      _totalSyllables++;
      _results[_syllableIndex] = isCorrect;
      if (isCorrect) {
        _correctSyllables++;
        _streak++;
        HapticService.light();
        _feedbackIsError = false;
        _feedbackText = widget.isMyanmar
            ? 'မှန်ပါတယ်! "${current.text}" → ${current.displaySymbol} (${current.explanationMm()})'
            : 'Correct! "${current.text}" → ${current.displaySymbol} (${current.explanationEn()})';
      } else {
        _streak = 0;
        HapticService.warning();
        _feedbackIsError = true;
        _feedbackText = widget.isMyanmar
            ? '"${current.text}" သည် ${current.isGaru ? 'ဂရု (+)' : 'လဟု (-)'} ဖြစ်ပါတယ် — ${current.explanationMm()}'
            : '"${current.text}" is ${current.isGaru ? 'Garu (+)' : 'Lahu (-)'} — ${current.explanationEn()}';
      }

      if (_syllableIndex + 1 < _syllables.length) {
        _syllableIndex++;
      } else {
        _roundComplete = true;
        HapticService.success();
      }
    });
  }

  void _nextRound() {
    if (_roundIndex + 1 < _rounds.length) {
      setState(() => _loadRound(_roundIndex + 1));
    } else {
      LearningStatsService.recordQuizResult(
        total: _totalSyllables,
        correct: _correctSyllables,
      );
      setState(() => _sessionFinished = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final colors = Theme.of(context).colorScheme;

    if (_sessionFinished) {
      return _GathaGameSummaryScaffold(
        isMyanmar: isMm,
        title: isMm ? 'ဂရု (+) / လဟု (-) အမြန်ခွဲဂိမ်း' : 'Garu (+) / Lahu (-) Tap Sprint',
        correct: _correctSyllables,
        total: _totalSyllables,
        onReplay: () => setState(_startNewSession),
      );
    }

    final prompt = _rounds[_roundIndex];
    final progress = (_roundIndex + (_roundComplete ? 1 : 0)) / _rounds.length;

    return Scaffold(
      appBar: AppBar(
        title: Text(isMm ? 'ဂရု (+) / လဟု (-) အမြန်ခွဲဂိမ်း' : 'Garu (+) / Lahu (-) Tap Sprint'),
        actions: [
          if (_streak >= 2)
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Center(
                child: Chip(
                  avatar: const Icon(Icons.local_fire_department_rounded, size: 18),
                  label: Text('$_streak'),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LinearProgressIndicator(
                value: progress,
                borderRadius: BorderRadius.circular(8),
                minHeight: 8,
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isMm
                        ? 'ပုဒ် ${_roundIndex + 1} / ${_rounds.length}'
                        : 'Word ${_roundIndex + 1} / ${_rounds.length}',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  Text(
                    '$_correctSyllables / $_totalSyllables',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Card(
                elevation: 1,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Text(
                        prompt.paliMm,
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        prompt.paliRoman,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(color: colors.primary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isMm ? prompt.meaningMm : prompt.meaningEn,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        alignment: WrapAlignment.center,
                        children: [
                          for (var i = 0; i < _syllables.length; i++)
                            _SyllableWeightChip(
                              syllable: _syllables[i],
                              isActive: !_roundComplete && i == _syllableIndex,
                              result: _results[i],
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (_feedbackText != null)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _feedbackIsError
                        ? colors.errorContainer.withValues(alpha: 0.7)
                        : colors.primaryContainer.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    _feedbackText!,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: _feedbackIsError
                          ? colors.onErrorContainer
                          : colors.onPrimaryContainer,
                    ),
                  ),
                ),
              const Spacer(),
              if (_roundComplete)
                FilledButton.icon(
                  onPressed: _nextRound,
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: Text(
                    _roundIndex + 1 < _rounds.length
                        ? (isMm ? 'နောက်တစ်ပုဒ်' : 'Next Word')
                        : (isMm ? 'ရလဒ်ကြည့်မည်' : 'See Results'),
                  ),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonal(
                        key: const Key('lahu_button'),
                        onPressed: () => _answer(SyllableWeight.lahu),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 18),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              '-',
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(isMm ? 'လဟု (ပေါ့)' : 'Lahu (Light)'),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        key: const Key('garu_button'),
                        onPressed: () => _answer(SyllableWeight.garu),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 18),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              '+',
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(isMm ? 'ဂရု (လေး)' : 'Garu (Heavy)'),
                          ],
                        ),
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
}

class _SyllableWeightChip extends StatelessWidget {
  final ChandasSyllable syllable;
  final bool isActive;
  final bool? result;

  const _SyllableWeightChip({
    required this.syllable,
    required this.isActive,
    required this.result,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final Color bg;
    final Color border;
    if (result == true) {
      bg = const Color(0xFF2E7D32).withValues(alpha: 0.14);
      border = const Color(0xFF2E7D32);
    } else if (result == false) {
      bg = colors.errorContainer;
      border = colors.error;
    } else if (isActive) {
      bg = colors.primaryContainer;
      border = colors.primary;
    } else {
      bg = colors.surfaceContainerHighest.withValues(alpha: 0.5);
      border = colors.outlineVariant;
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border, width: isActive ? 2 : 1.2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            syllable.text,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            result == null ? '?' : syllable.displaySymbol,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w800,
              color: result == true
                  ? const Color(0xFF2E7D32)
                  : result == false
                  ? colors.error
                  : colors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// GAME 2: 8-Gaṇa Matcher (ဂိုဏ်း ၈ ပါး ဖမ်းဂိမ်း)
// ============================================================================

class _GanaPrompt {
  final String paliMm;
  final String paliRoman;
  final ChandasGana expected;

  const _GanaPrompt({
    required this.paliMm,
    required this.paliRoman,
    required this.expected,
  });
}

const List<_GanaPrompt> _kGanaPrompts = [
  _GanaPrompt(paliMm: 'သဗ္ဗညူ', paliRoman: 'sabbaññū', expected: ChandasGana.ma),
  _GanaPrompt(paliMm: 'နိဗ္ဗာနံ', paliRoman: 'nibbānaṃ', expected: ChandasGana.ma),
  _GanaPrompt(paliMm: 'ပရမ', paliRoman: 'parama', expected: ChandasGana.na),
  _GanaPrompt(paliMm: 'ကမလ', paliRoman: 'kamala', expected: ChandasGana.na),
  _GanaPrompt(paliMm: 'ခေမိက', paliRoman: 'khemika', expected: ChandasGana.bha),
  _GanaPrompt(paliMm: 'ဝန္ဒတိ', paliRoman: 'vandati', expected: ChandasGana.bha),
  _GanaPrompt(paliMm: 'သုမေဓာ', paliRoman: 'sumedhā', expected: ChandasGana.ya),
  _GanaPrompt(paliMm: 'နမော တေ', paliRoman: 'namo te', expected: ChandasGana.ya),
  _GanaPrompt(paliMm: 'ဝိဝေက', paliRoman: 'viveka', expected: ChandasGana.ja),
  _GanaPrompt(paliMm: 'နမာမိ', paliRoman: 'namāmi', expected: ChandasGana.ja),
  _GanaPrompt(paliMm: 'သုဂတော', paliRoman: 'sugato', expected: ChandasGana.sa),
  _GanaPrompt(paliMm: 'ယုဝတီ', paliRoman: 'yuvatī', expected: ChandasGana.sa),
  _GanaPrompt(paliMm: 'စေတနာ', paliRoman: 'cetanā', expected: ChandasGana.ra),
  _GanaPrompt(paliMm: 'ပါရမီ', paliRoman: 'pāramī', expected: ChandasGana.ra),
  _GanaPrompt(paliMm: 'အာစာရ', paliRoman: 'ācāra', expected: ChandasGana.ta),
  _GanaPrompt(paliMm: 'ဗုဒ္ဓဿ', paliRoman: 'buddhassa', expected: ChandasGana.ta),
];

class GanaMatcherGameScreen extends StatefulWidget {
  final bool isMyanmar;
  final Random? random;

  const GanaMatcherGameScreen({
    super.key,
    required this.isMyanmar,
    this.random,
  });

  @override
  State<GanaMatcherGameScreen> createState() => _GanaMatcherGameScreenState();
}

class _GanaMatcherGameScreenState extends State<GanaMatcherGameScreen> {
  static const int _questionCount = 8;
  late List<_GanaPrompt> _questions;
  int _index = 0;
  int _score = 0;
  bool _showWeightHint = true;
  ChandasGana? _selected;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _startSession();
  }

  void _startSession() {
    final rng = widget.random ?? Random();
    final pool = List<_GanaPrompt>.from(_kGanaPrompts)..shuffle(rng);
    _questions = pool.take(_questionCount).toList();
    _index = 0;
    _score = 0;
    _selected = null;
    _finished = false;
  }

  void _selectGana(ChandasGana gana) {
    if (_selected != null) return;
    final expected = _questions[_index].expected;
    final isCorrect = gana == expected;
    setState(() {
      _selected = gana;
      if (isCorrect) {
        _score++;
        HapticService.success();
      } else {
        HapticService.warning();
      }
    });
  }

  void _next() {
    if (_index + 1 < _questions.length) {
      setState(() {
        _index++;
        _selected = null;
      });
    } else {
      LearningStatsService.recordQuizResult(
        total: _questions.length,
        correct: _score,
      );
      setState(() => _finished = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final colors = Theme.of(context).colorScheme;

    if (_finished) {
      return _GathaGameSummaryScaffold(
        isMyanmar: isMm,
        title: isMm ? 'ဂိုဏ်း ၈ ပါး ဖမ်းဂိမ်း' : '8-Gaṇa Matcher',
        correct: _score,
        total: _questions.length,
        onReplay: () => setState(_startSession),
      );
    }

    final q = _questions[_index];
    final syllables = PaliChandasEngine.scanLine(q.paliRoman);

    return Scaffold(
      appBar: AppBar(
        title: Text(isMm ? 'ဂိုဏ်း ၈ ပါး ဖမ်းဂိမ်း' : '8-Gaṇa Matcher'),
        actions: [
          IconButton(
            tooltip: isMm ? '+ / - အကူအညီ ပြ/ဖျောက်' : 'Toggle + / - hint',
            icon: Icon(
              _showWeightHint
                  ? Icons.visibility_rounded
                  : Icons.visibility_off_rounded,
            ),
            onPressed: () => setState(() => _showWeightHint = !_showWeightHint),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LinearProgressIndicator(
                value: (_index + (_selected != null ? 1 : 0)) / _questions.length,
                borderRadius: BorderRadius.circular(8),
                minHeight: 8,
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isMm
                        ? 'မေးခွန်း ${_index + 1} / ${_questions.length}'
                        : 'Question ${_index + 1} / ${_questions.length}',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  Text(
                    '$_score / ${_questions.length}',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Card(
                elevation: 1,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Text(
                        q.paliMm,
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        q.paliRoman,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(color: colors.primary),
                      ),
                      if (_showWeightHint || _selected != null) ...[
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 10,
                          children: [
                            for (final s in syllables)
                              Chip(
                                label: Text(
                                  '${s.text}  ${s.displaySymbol}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              if (_selected != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: _selected == q.expected
                        ? const Color(0xFF2E7D32).withValues(alpha: 0.14)
                        : colors.errorContainer.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    isMm
                        ? '${q.expected.nameMm} — ${q.expected.ruleMm}'
                        : '${q.expected.nameEn}-gaṇa (${q.expected.displayPattern})',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              Expanded(
                child: GridView.count(
                  crossAxisCount: 4,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.05,
                  children: [
                    for (final g in ChandasGana.values)
                      _GanaChoiceTile(
                        gana: g,
                        isMyanmar: isMm,
                        isSelected: _selected == g,
                        isCorrectAnswer: _selected != null && g == q.expected,
                        isWrongSelection:
                            _selected == g && _selected != q.expected,
                        onTap: () => _selectGana(g),
                      ),
                  ],
                ),
              ),
              if (_selected != null)
                FilledButton.icon(
                  onPressed: _next,
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: Text(
                    _index + 1 < _questions.length
                        ? (isMm ? 'နောက်တစ်ခု' : 'Next')
                        : (isMm ? 'ရလဒ်ကြည့်မည်' : 'See Results'),
                  ),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GanaChoiceTile extends StatelessWidget {
  final ChandasGana gana;
  final bool isMyanmar;
  final bool isSelected;
  final bool isCorrectAnswer;
  final bool isWrongSelection;
  final VoidCallback onTap;

  const _GanaChoiceTile({
    required this.gana,
    required this.isMyanmar,
    required this.isSelected,
    required this.isCorrectAnswer,
    required this.isWrongSelection,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Color bg = colors.surfaceContainerHighest.withValues(alpha: 0.45);
    Color border = colors.outlineVariant;
    if (isCorrectAnswer) {
      bg = const Color(0xFF2E7D32).withValues(alpha: 0.18);
      border = const Color(0xFF2E7D32);
    } else if (isWrongSelection) {
      bg = colors.errorContainer;
      border = colors.error;
    }

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: Key('gana_choice_${gana.name}'),
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: border,
              width: (isCorrectAnswer || isWrongSelection) ? 2 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                isMyanmar ? gana.shortMm : gana.nameEn,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (isMyanmar)
                Text(
                  gana.nameEn,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// GAME 3: Meter Gap-Fill Puzzle (ဆန်းကိုက် ကွက်လပ်ဖြည့် ပဟေဠိ)
// ============================================================================

class MeterGapFillPuzzle {
  final ChandasMeter meter;
  final int padaNumber;
  final String prefixMm;
  final String prefixRoman;
  final String suffixMm;
  final String suffixRoman;
  final String correctOptionMm;
  final String correctOptionRoman;
  final List<({String mm, String roman})> distractors;
  final String hintMm;
  final String hintEn;

  const MeterGapFillPuzzle({
    required this.meter,
    required this.padaNumber,
    required this.prefixMm,
    required this.prefixRoman,
    this.suffixMm = '',
    this.suffixRoman = '',
    required this.correctOptionMm,
    required this.correctOptionRoman,
    required this.distractors,
    required this.hintMm,
    required this.hintEn,
  });

  String buildRoman(String optionRoman) =>
      '$prefixRoman $optionRoman $suffixRoman'.replaceAll(RegExp(r'\s+'), ' ').trim();

  String buildMm(String optionMm) =>
      '$prefixMm $optionMm $suffixMm'.replaceAll(RegExp(r'\s+'), ' ').trim();
}

const List<MeterGapFillPuzzle> kMeterGapFillPuzzles = [
  MeterGapFillPuzzle(
    meter: ChandasMeter.pathyavatta,
    padaNumber: 1,
    prefixMm: 'အသေဝနာ စ',
    prefixRoman: 'Asevanā ca',
    correctOptionMm: 'ဗာလာနံ',
    correctOptionRoman: 'bālānaṃ',
    distractors: [
      (mm: 'မုနိနော', roman: 'munino'),
      (mm: 'ကမလံ', roman: 'kamalaṃ'),
      (mm: 'မုနိ', roman: 'muni'),
    ],
    hintMm: 'ဝိသမပါဒ (၁) — အက္ခရာ ၅-၆-၇ သည် ယ-ဂိုဏ်း (- + +) ဖြစ်ရမည်။',
    hintEn: 'Odd pāda 1 — syllables 5-6-7 must form Ya-gaṇa (- + +).',
  ),
  MeterGapFillPuzzle(
    meter: ChandasMeter.pathyavatta,
    padaNumber: 2,
    prefixMm: 'ပဏ္ဍိတာနဉ္စ',
    prefixRoman: 'Paṇḍitānañca',
    correctOptionMm: 'သေဝနာ',
    correctOptionRoman: 'sevanā',
    distractors: [
      (mm: 'သုဂတော', roman: 'sugato'),
      (mm: 'နိဗ္ဗာနံ', roman: 'nibbānaṃ'),
      (mm: 'ကမလာ', roman: 'kamalā'),
    ],
    hintMm: 'သမပါဒ (၂) — အက္ခရာ ၅-၆-၇ သည် ဇ-ဂိုဏ်း (- + -) ဖြစ်ရမည်။',
    hintEn: 'Even pāda 2 — syllables 5-6-7 must form Ja-gaṇa (- + -).',
  ),
  MeterGapFillPuzzle(
    meter: ChandasMeter.indavajira,
    padaNumber: 1,
    prefixMm: 'ဗုဒ္ဓံ ဝရံ သဗ္ဗဝိဒုံ',
    prefixRoman: 'Buddhaṃ varaṃ sabbaviduṃ',
    correctOptionMm: 'နမာမိ',
    correctOptionRoman: 'namāmi',
    distractors: [
      (mm: 'ဝန္ဒာမိ', roman: 'vandāmi'),
      (mm: 'သုဂတော', roman: 'sugato'),
      (mm: 'မုနိ', roman: 'muni'),
    ],
    hintMm: 'ဣန္ဒဝဇိရာ (၁၁ လုံး) — နောက်ဆုံး ၃ လုံးသည် - + + ဖြစ်ရမည်။',
    hintEn: 'Indavajirā (11 syllables) — final 3 syllables must be - + +.',
  ),
  MeterGapFillPuzzle(
    meter: ChandasMeter.dodhaka,
    padaNumber: 1,
    prefixMm: 'ရာဂဝိရာဂမနေဇမ',
    prefixRoman: 'Rāgavirāgamanejama',
    correctOptionMm: 'သောကံ',
    correctOptionRoman: 'sokaṃ',
    distractors: [
      (mm: 'မုနိ', roman: 'muni'),
      (mm: 'သုဂတော', roman: 'sugato'),
      (mm: 'ကမလံ', roman: 'kamalaṃ'),
    ],
    hintMm: 'ဒေါဓက (၁၁ လုံး) — ဘ-ဘ-ဘ နောင် ဂရု ၂ လုံး (+ +) ဖြစ်ရမည်။',
    hintEn: 'Dodhaka (11 syllables) — Bha-Bha-Bha followed by two Garus (+ +).',
  ),
  MeterGapFillPuzzle(
    meter: ChandasMeter.vamsattha,
    padaNumber: 1,
    prefixMm: 'တထာဂတော ယော ကရုဏာကရော',
    prefixRoman: 'Tathāgato yo karuṇākaro',
    correctOptionMm: 'ကရော',
    correctOptionRoman: 'karo',
    distractors: [
      (mm: 'သာဓု', roman: 'sādhu'),
      (mm: 'ဗုဒ္ဓေါ', roman: 'buddho'),
      (mm: 'နိဗ္ဗာနံ', roman: 'nibbānaṃ'),
    ],
    hintMm: 'ဝံသဋ္ဌ (၁၂ လုံး) — နောက်ဆုံး ၃ လုံးသည် ရ-ဂိုဏ်း (+ - +) ဖြစ်ရမည်။',
    hintEn: 'Vaṃsaṭṭha (12 syllables) — final 3 syllables must form Ra-gaṇa (+ - +).',
  ),
  MeterGapFillPuzzle(
    meter: ChandasMeter.indavamsa,
    padaNumber: 1,
    prefixMm: 'မဂ္ဂင်္ဂနာဝံ မုနိဒက္ခ',
    prefixRoman: 'Maggaṅganāvaṃ munidakkha',
    correctOptionMm: 'နာဝိကော',
    correctOptionRoman: 'nāviko',
    distractors: [
      (mm: 'သုဂတော', roman: 'sugato'),
      (mm: 'နမာမိ', roman: 'namāmi'),
      (mm: 'နိဗ္ဗာနံ', roman: 'nibbānaṃ'),
    ],
    hintMm: 'ဣန္ဒဝံသ (၁၂ လုံး) — နောက်ဆုံး ၃ လုံးသည် ရ-ဂိုဏ်း (+ - +) ဖြစ်ရမည်။',
    hintEn: 'Indavaṃsa (12 syllables) — final 3 syllables must form Ra-gaṇa (+ - +).',
  ),
  MeterGapFillPuzzle(
    meter: ChandasMeter.totaka,
    padaNumber: 1,
    prefixMm: 'ပဌမံ သကလက္ခဏမေ',
    prefixRoman: 'Paṭhamaṃ sakalakkhaṇame',
    correctOptionMm: 'ကပဒံ',
    correctOptionRoman: 'kapadaṃ',
    distractors: [
      (mm: 'နိဗ္ဗာနံ', roman: 'nibbānaṃ'),
      (mm: 'ဒေသကံ', roman: 'desakaṃ'),
      (mm: 'ဗုဒ္ဓဿ', roman: 'buddhassa'),
    ],
    hintMm: 'တောဋက (၁၂ လုံး) — သ-ဂိုဏ်း ၄ ခု (- - +) ဖြစ်ရမည်။',
    hintEn: 'Toṭaka (12 syllables) — four Sa-gaṇas (- - +).',
  ),
  MeterGapFillPuzzle(
    meter: ChandasMeter.rucira,
    padaNumber: 1,
    prefixMm: 'အသင်္ခတံ သိဝမမတံ',
    prefixRoman: 'Asaṅkhataṃ sivamamataṃ',
    correctOptionMm: 'သုဒုဒ္ဒသံ',
    correctOptionRoman: 'sududdasaṃ',
    distractors: [
      (mm: 'နိဗ္ဗာနံ', roman: 'nibbānaṃ'),
      (mm: 'မဟာဓမ္မော', roman: 'mahādhammo'),
      (mm: 'သဗ္ဗညုတံ', roman: 'sabbaññutaṃ'),
    ],
    hintMm: 'ရုစိရာ (၁၃ လုံး) — နောက်ဆုံး ၄ လုံးသည် ဇ-ဂိုဏ်း (- + -) + ဂရု (+) ဖြစ်ရမည်။',
    hintEn: 'Rucirā (13 syllables) — final 4 syllables must form Ja (- + -) + Garu (+).',
  ),
  MeterGapFillPuzzle(
    meter: ChandasMeter.vasantatilaka,
    padaNumber: 1,
    prefixMm: '',
    prefixRoman: '',
    suffixMm: 'ဗုဒ္ဓမတုလံ ဂုဏသာဂရန္တံ',
    suffixRoman: 'buddhamatulaṃ guṇasāgarantaṃ',
    correctOptionMm: 'ဝန္ဒာမိ',
    correctOptionRoman: 'Vandāmi',
    distractors: [
      (mm: 'နမာမိ', roman: 'Namāmi'),
      (mm: 'သုဂတံ', roman: 'Sugataṃ'),
      (mm: 'ကမလံ', roman: 'Kamalaṃ'),
    ],
    hintMm: 'ဝသန္တတိလကာ (၁၄ လုံး) — ရှေ့ဆုံး ၃ လုံးသည် တ-ဂိုဏ်း (+ + -) ဖြစ်ရမည်။',
    hintEn: 'Vasantatilakā (14 syllables) — first 3 syllables must form Ta-gaṇa (+ + -).',
  ),
  MeterGapFillPuzzle(
    meter: ChandasMeter.vetaliya,
    padaNumber: 1,
    prefixMm: 'ဥဒကံ ဟိ နယန္တိ',
    prefixRoman: 'Udakaṃ hi nayanti',
    correctOptionMm: 'နေတ္တိကာ',
    correctOptionRoman: 'nettikā',
    distractors: [
      (mm: 'သုဂတော', roman: 'sugato'),
      (mm: 'နိဗ္ဗာနံ', roman: 'nibbānaṃ'),
      (mm: 'မုနိနော', roman: 'munino'),
    ],
    hintMm: 'ဝေတာလီ (ဝိသမပါဒ) — အစ ၆ မတြာ + ရ-ဂိုဏ်း (+ - +) + လ (-) + ဂ (+)။',
    hintEn: 'Vetālīya (odd pāda) — 6 mattā opening + Ra (+ - +) + Lahu (-) + Garu (+).',
  ),
];

class MeterGapFillGameScreen extends StatefulWidget {
  final bool isMyanmar;
  final Random? random;

  const MeterGapFillGameScreen({
    super.key,
    required this.isMyanmar,
    this.random,
  });

  @override
  State<MeterGapFillGameScreen> createState() => _MeterGapFillGameScreenState();
}

class _MeterGapFillGameScreenState extends State<MeterGapFillGameScreen> {
  late List<MeterGapFillPuzzle> _puzzles;
  late List<({String mm, String roman, bool isCorrect})> _currentOptions;
  int _index = 0;
  int _score = 0;
  ({String mm, String roman, bool isCorrect})? _selectedOption;
  MeterLineValidation? _liveValidation;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _startSession();
  }

  void _startSession() {
    final rng = widget.random ?? Random();
    _puzzles = List<MeterGapFillPuzzle>.from(kMeterGapFillPuzzles)..shuffle(rng);
    _index = 0;
    _score = 0;
    _finished = false;
    _prepareOptions(rng);
  }

  void _prepareOptions(Random rng) {
    final p = _puzzles[_index];
    final opts = <({String mm, String roman, bool isCorrect})>[
      (mm: p.correctOptionMm, roman: p.correctOptionRoman, isCorrect: true),
      for (final d in p.distractors)
        (mm: d.mm, roman: d.roman, isCorrect: false),
    ]..shuffle(rng);
    _currentOptions = opts;
    _selectedOption = null;
    _liveValidation = null;
  }

  void _choose(({String mm, String roman, bool isCorrect}) option) {
    if (_selectedOption != null) return;
    final puzzle = _puzzles[_index];
    final fullRoman = puzzle.buildRoman(option.roman);
    final validation = PaliChandasEngine.validateLine(
      fullRoman,
      meter: puzzle.meter,
      padaNumber: puzzle.padaNumber,
    );

    setState(() {
      _selectedOption = option;
      _liveValidation = validation;
      if (option.isCorrect) {
        _score++;
        HapticService.success();
      } else {
        HapticService.warning();
      }
    });
  }

  void _next() {
    if (_index + 1 < _puzzles.length) {
      setState(() {
        _index++;
        _prepareOptions(widget.random ?? Random());
      });
    } else {
      LearningStatsService.recordQuizResult(
        total: _puzzles.length,
        correct: _score,
      );
      setState(() => _finished = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final colors = Theme.of(context).colorScheme;

    if (_finished) {
      return _GathaGameSummaryScaffold(
        isMyanmar: isMm,
        title: isMm ? 'ဆန်းကိုက် ကွက်လပ်ဖြည့် ပဟေဠိ' : 'Meter Gap-Fill Puzzle',
        correct: _score,
        total: _puzzles.length,
        onReplay: () => setState(_startSession),
      );
    }

    final puzzle = _puzzles[_index];
    final displayMm = puzzle.buildMm(
      _selectedOption?.mm ?? '______',
    );
    final displayRoman = puzzle.buildRoman(
      _selectedOption?.roman ?? '______',
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isMm ? 'ဆန်းကိုက် ကွက်လပ်ဖြည့်' : 'Meter Gap-Fill Puzzle',
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            LinearProgressIndicator(
              value:
                  (_index + (_selectedOption != null ? 1 : 0)) / _puzzles.length,
              borderRadius: BorderRadius.circular(8),
              minHeight: 8,
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Chip(
                  label: Text(
                    isMm ? puzzle.meter.nameMm : puzzle.meter.nameEn,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  visualDensity: VisualDensity.compact,
                ),
                Text(
                  '${_index + 1} / ${_puzzles.length}  •  $_score ✓',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 1,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    Text(
                      displayMm,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.45,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      displayRoman,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: colors.primary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      isMm ? puzzle.hintMm : puzzle.hintEn,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
            if (_liveValidation != null) ...[
              const SizedBox(height: 12),
              _LiveMeterScanBar(
                validation: _liveValidation!,
                isMyanmar: isMm,
              ),
            ],
            const SizedBox(height: 16),
            for (var i = 0; i < _currentOptions.length; i++) ...[
              _GapFillOptionButton(
                key: Key('gap_fill_option_$i'),
                option: _currentOptions[i],
                selected: _selectedOption,
                onTap: () => _choose(_currentOptions[i]),
              ),
              const SizedBox(height: 10),
            ],
            if (_selectedOption != null) ...[
              const SizedBox(height: 6),
              FilledButton.icon(
                onPressed: _next,
                icon: const Icon(Icons.arrow_forward_rounded),
                label: Text(
                  _index + 1 < _puzzles.length
                      ? (isMm ? 'နောက်ပဟေဠိ' : 'Next Puzzle')
                      : (isMm ? 'ရလဒ်ကြည့်မည်' : 'See Results'),
                ),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LiveMeterScanBar extends StatelessWidget {
  final MeterLineValidation validation;
  final bool isMyanmar;

  const _LiveMeterScanBar({
    required this.validation,
    required this.isMyanmar,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final okColor = const Color(0xFF2E7D32);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: validation.isValid
            ? okColor.withValues(alpha: 0.12)
            : colors.errorContainer.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: validation.isValid ? okColor : colors.error,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                validation.isValid
                    ? Icons.check_circle_rounded
                    : Icons.error_outline_rounded,
                size: 18,
                color: validation.isValid ? okColor : colors.error,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  validation.isValid
                      ? (isMyanmar
                            ? 'ဆန်းကိုက်ညီပါတယ်! (${validation.syllableCount} လုံး)'
                            : 'Valid meter! (${validation.syllableCount} syllables)')
                      : (isMyanmar
                            ? validation.issuesMm.join(' ')
                            : validation.issuesEn.join(' ')),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: validation.isValid ? okColor : colors.onErrorContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < validation.syllables.length; i++)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: validation.mismatchedIndices.contains(i)
                        ? colors.error.withValues(alpha: 0.18)
                        : colors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: validation.mismatchedIndices.contains(i)
                          ? colors.error
                          : okColor.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        validation.syllables[i].text,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                      Text(
                        validation.syllables[i].displaySymbol,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: validation.mismatchedIndices.contains(i)
                              ? colors.error
                              : okColor,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GapFillOptionButton extends StatelessWidget {
  final ({String mm, String roman, bool isCorrect}) option;
  final ({String mm, String roman, bool isCorrect})? selected;
  final VoidCallback onTap;

  const _GapFillOptionButton({
    super.key,
    required this.option,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final revealed = selected != null;
    final isPicked = selected?.roman == option.roman;
    Color? bg;
    Color border = colors.outlineVariant;
    if (revealed && option.isCorrect) {
      bg = const Color(0xFF2E7D32).withValues(alpha: 0.14);
      border = const Color(0xFF2E7D32);
    } else if (revealed && isPicked && !option.isCorrect) {
      bg = colors.errorContainer;
      border = colors.error;
    }

    return Material(
      color: bg ?? colors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: border,
              width: (revealed && (option.isCorrect || isPicked)) ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      option.mm,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      option.roman,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (revealed && option.isCorrect)
                const Icon(Icons.check_circle_rounded, color: Color(0xFF2E7D32))
              else if (revealed && isPicked && !option.isCorrect)
                Icon(Icons.cancel_rounded, color: colors.error),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// SHARED SUMMARY VIEW
// ============================================================================

class _GathaGameSummaryScaffold extends StatelessWidget {
  final bool isMyanmar;
  final String title;
  final int correct;
  final int total;
  final VoidCallback onReplay;

  const _GathaGameSummaryScaffold({
    required this.isMyanmar,
    required this.title,
    required this.correct,
    required this.total,
    required this.onReplay,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final pct = total == 0 ? 0 : ((correct / total) * 100).round();

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                pct >= 80 ? Icons.emoji_events_rounded : Icons.auto_awesome_rounded,
                size: 68,
                color: colors.primary,
              ),
              const SizedBox(height: 16),
              Text(
                isMyanmar ? 'လေ့ကျင့်ခန်း ပြီးဆုံးပါပြီ!' : 'Session Complete!',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '$correct / $total ($pct%)',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded),
                    label: Text(isMyanmar ? 'ပြန်ထွက်မည်' : 'Back'),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    onPressed: onReplay,
                    icon: const Icon(Icons.replay_rounded),
                    label: Text(isMyanmar ? 'ထပ်ကစားမည်' : 'Play Again'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
