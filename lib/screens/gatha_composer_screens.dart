import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../services/haptic_service.dart';
import '../services/learning_stats_service.dart';
import '../services/pali_chandas_engine.dart';
import '../services/tts_service.dart';

// ============================================================================
// GAME 4: Gāthā Word-Order Builder (ဂါထာစီ ပဟေဠိ)
// ============================================================================

class GathaWordOrderPuzzle {
  final ChandasMeter meter;
  final int padaNumber;
  final List<({String mm, String roman})> tokens;
  final String meaningMm;
  final String meaningEn;

  const GathaWordOrderPuzzle({
    required this.meter,
    required this.padaNumber,
    required this.tokens,
    required this.meaningMm,
    required this.meaningEn,
  });

  String get fullMm => tokens.map((t) => t.mm).join(' ');
  String get fullRoman => tokens.map((t) => t.roman).join(' ');
}

const List<GathaWordOrderPuzzle> kGathaWordOrderPuzzles = [
  GathaWordOrderPuzzle(
    meter: ChandasMeter.pathyavatta,
    padaNumber: 1,
    tokens: [
      (mm: 'န', roman: 'Na'),
      (mm: 'ဟိ', roman: 'hi'),
      (mm: 'ဝေရေန', roman: 'verena'),
      (mm: 'ဝေရာနိ', roman: 'verāni'),
    ],
    meaningMm: 'ရန်တုံ့မူခြင်းဖြင့် ရန်ငြိုးတို့သည် (မငြိမ်းကုန်)',
    meaningEn: 'Never by hatred do hatreds (cease)',
  ),
  GathaWordOrderPuzzle(
    meter: ChandasMeter.pathyavatta,
    padaNumber: 2,
    tokens: [
      (mm: 'ပမာဒေါ', roman: 'Pamādo'),
      (mm: 'မစ္စုနော', roman: 'maccuno'),
      (mm: 'ပဒံ', roman: 'padaṃ'),
    ],
    meaningMm: 'မေ့လျော့ခြင်းသည် သေခြင်း၏ အကြောင်းတည်း။',
    meaningEn: 'Heedlessness is the path to death.',
  ),
  GathaWordOrderPuzzle(
    meter: ChandasMeter.pathyavatta,
    padaNumber: 1,
    tokens: [
      (mm: 'အက္ကောဓေန', roman: 'Akkodhena'),
      (mm: 'ဇိနေ', roman: 'jine'),
      (mm: 'ကောဓံ', roman: 'kodhaṃ'),
    ],
    meaningMm: 'ဒေါသမထွက်ခြင်းဖြင့် ဒေါသကို အောင်ရာ၏။',
    meaningEn: 'Conquer anger with non-anger.',
  ),
  GathaWordOrderPuzzle(
    meter: ChandasMeter.pathyavatta,
    padaNumber: 2,
    tokens: [
      (mm: 'အသာဓုံ', roman: 'Asādhuṃ'),
      (mm: 'သာဓုနာ', roman: 'sādhunā'),
      (mm: 'ဇိနေ', roman: 'jine'),
    ],
    meaningMm: 'မကောင်းမှုကို ကောင်းမှုဖြင့် အောင်ရာ၏။',
    meaningEn: 'Conquer the unwholesome with goodness.',
  ),
  GathaWordOrderPuzzle(
    meter: ChandasMeter.pathyavatta,
    padaNumber: 1,
    tokens: [
      (mm: 'အသေဝနာ', roman: 'Asevanā'),
      (mm: 'စ', roman: 'ca'),
      (mm: 'ဗာလာနံ', roman: 'bālānaṃ'),
    ],
    meaningMm: 'လူမိုက်တို့ကို မမှီဝဲ မဆည်းကပ်ခြင်း',
    meaningEn: 'Not associating with the foolish',
  ),
  GathaWordOrderPuzzle(
    meter: ChandasMeter.indavajira,
    padaNumber: 1,
    tokens: [
      (mm: 'ဗုဒ္ဓံ', roman: 'Buddhaṃ'),
      (mm: 'ဝရံ', roman: 'varaṃ'),
      (mm: 'သဗ္ဗဝိဒုံ', roman: 'sabbaviduṃ'),
      (mm: 'နမာမိ', roman: 'namāmi'),
    ],
    meaningMm: 'မြတ်သော သဗ္ဗညုဘုရားရှင်ကို ရှိခိုးပါ၏။',
    meaningEn: 'I bow to the supreme All-Knowing Buddha.',
  ),
  GathaWordOrderPuzzle(
    meter: ChandasMeter.vamsattha,
    padaNumber: 1,
    tokens: [
      (mm: 'တထာဂတော', roman: 'Tathāgato'),
      (mm: 'ယော', roman: 'yo'),
      (mm: 'ကရုဏာကရော', roman: 'karuṇākaro'),
      (mm: 'ကရော', roman: 'karo'),
    ],
    meaningMm: 'ကရုဏာတော်၏ တည်ရာဖြစ်တော်မူသော မြတ်စွာဘုရား',
    meaningEn: 'The Tathāgata, mine of compassion',
  ),
  GathaWordOrderPuzzle(
    meter: ChandasMeter.indavamsa,
    padaNumber: 1,
    tokens: [
      (mm: 'မဂ္ဂင်္ဂနာဝံ', roman: 'Maggaṅganāvaṃ'),
      (mm: 'မုနိ', roman: 'muni'),
      (mm: 'ဒက္ခနာဝိကော', roman: 'dakkhanāviko'),
    ],
    meaningMm: 'မဂ္ဂင်လှေကြီးကို ကျွမ်းကျင်စွာ ပဲ့ကိုင်တော်မူသော မုနိဘုရားရှင်',
    meaningEn: 'The Sage, skilled helmsman of the Eightfold Path vessel',
  ),
  GathaWordOrderPuzzle(
    meter: ChandasMeter.rucira,
    padaNumber: 1,
    tokens: [
      (mm: 'အသင်္ခတံ', roman: 'Asaṅkhataṃ'),
      (mm: 'သိဝမမတံ', roman: 'sivamamataṃ'),
      (mm: 'သုဒုဒ္ဒသံ', roman: 'sududdasaṃ'),
    ],
    meaningMm: 'ပြုပြင်မှုကင်း၍ ငြိမ်းချမ်းမသေရာ မြင်နိုင်ခဲသော နိဗ္ဗာန်',
    meaningEn: 'The unconditioned, peaceful, deathless, hard-to-see Nibbāna',
  ),
  GathaWordOrderPuzzle(
    meter: ChandasMeter.vetaliya,
    padaNumber: 1,
    tokens: [
      (mm: 'ဥဒကံ', roman: 'Udakaṃ'),
      (mm: 'ဟိ', roman: 'hi'),
      (mm: 'နယန္တိ', roman: 'nayanti'),
      (mm: 'နေတ္တိကာ', roman: 'nettikā'),
    ],
    meaningMm: 'ရေမြောင်းတူးသူတို့သည် ရေကို အလိုရှိရာ ဆောင်ယူကြကုန်၏။',
    meaningEn: 'Irrigators lead water wherever they wish.',
  ),
];

class GathaWordOrderBuilderScreen extends StatefulWidget {
  final bool isMyanmar;
  final Random? random;

  const GathaWordOrderBuilderScreen({
    super.key,
    required this.isMyanmar,
    this.random,
  });

  @override
  State<GathaWordOrderBuilderScreen> createState() =>
      _GathaWordOrderBuilderScreenState();
}

class _GathaWordOrderBuilderScreenState
    extends State<GathaWordOrderBuilderScreen> {
  late List<GathaWordOrderPuzzle> _puzzles;
  late List<({String mm, String roman})> _bank;
  final List<int> _selectedIndices = [];

  int _index = 0;
  int _score = 0;
  bool _checked = false;
  bool _isCorrect = false;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _startSession();
  }

  void _startSession() {
    final rng = widget.random ?? Random();
    _puzzles = List<GathaWordOrderPuzzle>.from(kGathaWordOrderPuzzles)
      ..shuffle(rng);
    _index = 0;
    _score = 0;
    _finished = false;
    _loadPuzzle(rng);
  }

  void _loadPuzzle(Random rng) {
    final p = _puzzles[_index];
    final shuffled = List<({String mm, String roman})>.from(p.tokens);
    // Ensure bank is visibly scrambled when possible.
    if (shuffled.length > 1) {
      var tries = 0;
      do {
        shuffled.shuffle(rng);
        tries++;
      } while (tries < 6 &&
          shuffled.map((t) => t.roman).join(' ') == p.fullRoman);
    }
    _bank = shuffled;
    _selectedIndices.clear();
    _checked = false;
    _isCorrect = false;
  }

  void _tapBankToken(int bankIdx) {
    if (_checked || _selectedIndices.contains(bankIdx)) return;
    HapticService.selection();
    setState(() => _selectedIndices.add(bankIdx));
  }

  void _removeSelectedAt(int pos) {
    if (_checked) return;
    HapticService.light();
    setState(() => _selectedIndices.removeAt(pos));
  }

  String get _currentRoman =>
      _selectedIndices.map((i) => _bank[i].roman).join(' ');

  void _checkAnswer() {
    if (_checked || _selectedIndices.length != _bank.length) return;
    final puzzle = _puzzles[_index];
    final builtRoman = _currentRoman;
    final validation = PaliChandasEngine.validateLine(
      builtRoman,
      meter: puzzle.meter,
      padaNumber: puzzle.padaNumber,
    );
    final exactMatch =
        builtRoman.toLowerCase() == puzzle.fullRoman.toLowerCase();
    final correct = exactMatch || validation.isValid;

    setState(() {
      _checked = true;
      _isCorrect = correct;
      if (correct) {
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
        _loadPuzzle(widget.random ?? Random());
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
      final pct = _puzzles.isEmpty ? 0 : ((_score / _puzzles.length) * 100).round();
      return Scaffold(
        appBar: AppBar(
          title: Text(isMm ? 'ဂါထာစီ ပဟေဠိ' : 'Gāthā Word-Order Builder'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  pct >= 80
                      ? Icons.emoji_events_rounded
                      : Icons.auto_awesome_rounded,
                  size: 68,
                  color: colors.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  isMm ? 'ဂါထာစီ ပဟေဠိ ပြီးဆုံးပါပြီ!' : 'Builder Complete!',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '$_score / ${_puzzles.length} ($pct%)',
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
                      label: Text(isMm ? 'ပြန်ထွက်မည်' : 'Back'),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: () => setState(_startSession),
                      icon: const Icon(Icons.replay_rounded),
                      label: Text(isMm ? 'ထပ်ကစားမည်' : 'Play Again'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    final puzzle = _puzzles[_index];
    final liveValidation = _selectedIndices.isEmpty
        ? null
        : PaliChandasEngine.validateLine(
            _currentRoman,
            meter: puzzle.meter,
            padaNumber: puzzle.padaNumber,
          );
    final allPlaced = _selectedIndices.length == _bank.length;

    return Scaffold(
      appBar: AppBar(
        title: Text(isMm ? 'ဂါထာစီ ပဟေဠိ' : 'Gāthā Word-Order Builder'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            LinearProgressIndicator(
              value: (_index + (_checked ? 1 : 0)) / _puzzles.length,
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
                borderRadius: BorderRadius.circular(18),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isMm ? 'အနက်အဓိပ္ပာယ်' : 'Target Meaning',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isMm ? puzzle.meaningMm : puzzle.meaningEn,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            // Answer Drop Zone
            Container(
              constraints: const BoxConstraints(minHeight: 76),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _checked
                      ? (_isCorrect ? const Color(0xFF2E7D32) : colors.error)
                      : colors.outlineVariant,
                  width: _checked ? 2 : 1.2,
                ),
              ),
              child: _selectedIndices.isEmpty
                  ? Center(
                      child: Text(
                        isMm
                            ? 'အောက်ပါ ပါဠိပုဒ်များကို အစီအစဉ်တကျ နှိပ်စီပါ'
                            : 'Tap Pāḷi words below in metrical order',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    )
                  : Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (var pos = 0; pos < _selectedIndices.length; pos++)
                          InputChip(
                            label: Text(
                              isMm
                                  ? _bank[_selectedIndices[pos]].mm
                                  : _bank[_selectedIndices[pos]].roman,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: _checked
                                ? null
                                : () => _removeSelectedAt(pos),
                          ),
                      ],
                    ),
            ),
            // Live Meter Bar
            if (liveValidation != null) ...[
              const SizedBox(height: 12),
              _ChandasLiveBar(
                validation: liveValidation,
                isMyanmar: isMm,
                showErrors: _checked || allPlaced,
              ),
            ],
            const SizedBox(height: 16),
            // Word Bank
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                for (var i = 0; i < _bank.length; i++)
                  Opacity(
                    opacity: _selectedIndices.contains(i) ? 0.35 : 1.0,
                    child: ActionChip(
                      key: Key('builder_bank_$i'),
                      label: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _bank[i].mm,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            _bank[i].roman,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: colors.onSurfaceVariant),
                          ),
                        ],
                      ),
                      onPressed: _selectedIndices.contains(i) || _checked
                          ? null
                          : () => _tapBankToken(i),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            if (_checked) ...[
              if (!_isCorrect)
                Container(
                  padding: const EdgeInsets.all(14),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: colors.secondaryContainer.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isMm ? 'စံပုံစံ အဖြေမှန်' : 'Model Answer',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        puzzle.fullMm,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        puzzle.fullRoman,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: () => TtsService.speakPali(puzzle.fullRoman),
                    icon: const Icon(Icons.volume_up_rounded),
                    label: Text(isMm ? 'နားထောင်မည်' : 'Listen'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('builder_next_button'),
                      onPressed: _next,
                      icon: const Icon(Icons.arrow_forward_rounded),
                      label: Text(
                        _index + 1 < _puzzles.length
                            ? (isMm ? 'နောက်တစ်ပုဒ်' : 'Next Verse')
                            : (isMm ? 'ရလဒ်ကြည့်မည်' : 'See Results'),
                      ),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                ],
              ),
            ] else
              FilledButton.icon(
                key: const Key('builder_check_button'),
                onPressed: allPlaced ? _checkAnswer : null,
                icon: const Icon(Icons.check_rounded),
                label: Text(isMm ? 'ဆန်းစစ်ဆေးမည်' : 'Check Meter'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// STUDIO (5): Interactive Live Gāthā Composer (ကိုယ်ပိုင် ဂါထာစီ စတူဒီယို)
// ============================================================================

const Map<ChandasMeter, String> _kMeterSampleVerses = {
  ChandasMeter.pathyavatta:
      'အသေဝနာ စ ဗာလာနံ၊\nပဏ္ဍိတာနဉ္စ သေဝနာ။\nပူဇာ စ ပူဇနေယျာနံ၊\nဧတံ မင်္ဂလမုတ္တမံ။',
  ChandasMeter.indavajira: 'ယံ ဒုန္နိမိတ္တံ အဝမင်္ဂလဉ္စ။',
  ChandasMeter.upendavajira: 'ဥပေတပုညော ဝရဗောဓိမူလေ။',
  ChandasMeter.upajati:
      'ယံ ကိဉ္စိ ဝိတ္တံ ဣဓ ဝါ ဟုရံ ဝါ၊\nသဂ္ဂေသု ဝါ ယံ ရတနံ ပဏီတံ။\nန နော သမံ အတ္ထိ တထာဂတေန၊\nဣဒမ္ပိ ဗုဒ္ဓေ ရတနံ ပဏီတံ။',
  ChandasMeter.dodhaka: 'ရာဂဝိရာဂမနေဇမသောကံ။',
  ChandasMeter.vamsattha: 'တထာဂတော ယော ကရုဏာကရော ကရော။',
  ChandasMeter.indavamsa: 'မဂ္ဂင်္ဂနာဝံ မုနိဒက္ခနာဝိကော။',
  ChandasMeter.totaka: 'ပဌမံ သကလက္ခဏမေကပဒံ။',
  ChandasMeter.rucira: 'အသင်္ခတံ သိဝမမတံ သုဒုဒ္ဒသံ။',
  ChandasMeter.vasantatilaka: 'သေဋ္ဌံ တိလောကမဟိတံ အဘိဝန္ဒိယဂ္ဂံ။',
  ChandasMeter.malini: 'Munivaracaraṇāni vandāmi te sadā',
  ChandasMeter.saddulavikkilita:
      'Sabbaññū sugato mahākaruṇiko lokuttamo nāyako',
  ChandasMeter.saddhara: 'ယေ သန္တာ သန္တစိတ္တာ တိသရဏ သရဏာ ဧတ္ထ လောကန္တရေ ဝါ။',
  ChandasMeter.ariya:
      'ကရုဏာသီတလဟဒယံ၊\nပညာပဇ္ဇောတဝိဟတမောဟတမံ။\nသနရာမရလောကဂရုံ၊\nဝန္ဒေ သုဂတံ ဂတိဝိမုတ္တံ။',
  ChandasMeter.giti:
      'ကရဏီယမတ္ထကုသလေန၊\nယန္တံ သန္တံ ပဒံ အဘိသမေစ္စ။\nသက္ကော ဥဇူ စ သုဟုဇူ စာ၊\nသုဝစော စဿ မုဒု အနတိမာနီ။',
  ChandasMeter.vetaliya:
      'ဥဒကံ ဟိ နယန္တိ နေတ္တိကာ၊\nဥသုကာရာ နမယန္တိ တေဇနံ။\nဒါရုံ နမယန္တိ တစ္ဆကာ၊\nအတ္တာနံ ဒမယန္တိ ပဏ္ဍိတာ။',
};

class GathaComposerStudioScreen extends StatefulWidget {
  final bool isMyanmar;
  final ChandasMeter initialMeter;

  const GathaComposerStudioScreen({
    super.key,
    required this.isMyanmar,
    this.initialMeter = ChandasMeter.pathyavatta,
  });

  @override
  State<GathaComposerStudioScreen> createState() =>
      _GathaComposerStudioScreenState();
}

class _GathaComposerStudioScreenState extends State<GathaComposerStudioScreen> {
  late ChandasMeter _selectedMeter;
  final TextEditingController _controller = TextEditingController();
  bool _allowPadantaGaru = true;

  @override
  void initState() {
    super.initState();
    _selectedMeter = widget.initialMeter;
    _controller.addListener(_onTextChanged);
  }

  void _onTextChanged() => setState(() {});

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    TtsService.stop();
    super.dispose();
  }

  void _loadSample() {
    HapticService.selection();
    final sample = _kMeterSampleVerses[_selectedMeter] ?? '';
    _controller.text = sample;
  }

  String _meterFormulaHint(ChandasMeter meter, bool isMm) {
    if (meter == ChandasMeter.pathyavatta) {
      return isMm
          ? '၈ လုံး × ၄ ပါဒ • ဝိသမ (၁၊ ၃) ၅-၆-၇ = ယ (- + +) • သမ (၂၊ ၄) ၅-၆-၇ = ဇ (- + -)'
          : '8 syllables × 4 pādas • Odd 5-6-7 = Ya (- + +) • Even 5-6-7 = Ja (- + -)';
    }
    if (meter == ChandasMeter.upajati) {
      return isMm
          ? '၁၁ လုံးဖွဲ့ • ဣန္ဒဝဇိရာ (++ -...) နှင့် ဥပေန္ဒဝဇိရာ (-+-...) ရောစပ်နိုင်'
          : '11 syllables • Mix of Indavajirā (++ -...) & Upendavajirā (-+-...)';
    }
    if (meter == ChandasMeter.ariya) {
      return isMm
          ? 'မတြာဝုတ္တိ — ပါဒ(၁) ၁၂ • ပါဒ(၂) ၁၈ • ပါဒ(၃) ၁၂ • ပါဒ(၄) ၁၅ မတြာ'
          : 'Mora meter — Pāda 1: 12 • Pāda 2: 18 • Pāda 3: 12 • Pāda 4: 15 morae';
    }
    if (meter == ChandasMeter.giti) {
      return isMm
          ? 'ဂီတိ — ပါဒ(၁) ၁၂ • ပါဒ(၂) ၁၈ • ပါဒ(၃) ၁၂ • ပါဒ(၄) ၁၈ မတြာ (၃၀ + ၃၀)'
          : 'Gīti — Pāda 1: 12 • Pāda 2: 18 • Pāda 3: 12 • Pāda 4: 18 morae (30 + 30)';
    }
    if (meter == ChandasMeter.vetaliya) {
      return isMm
          ? 'ဝေတာလီ — ဝိသမ ၆ မတြာ / သမ ၈ မတြာ + အဆုံး ရ (+ - +) + လ (-) + ဂ (+)'
          : 'Vetālīya — Odd 6 / Even 8 morae + Ra (+ - +) + Lahu (-) + Garu (+)';
    }
    final pat = meter.fixedPattern ?? '';
    final grouped = <String>[];
    for (var i = 0; i < pat.length; i += 3) {
      final end = (i + 3 <= pat.length) ? i + 3 : pat.length;
      grouped.add(pat.substring(i, end));
    }
    return '${meter.expectedSyllables} ${isMm ? 'လုံး' : 'syllables'} • ${grouped.join(' | ')}';
  }

  Future<void> _speakVerse() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    HapticService.light();
    final roman = PaliChandasEngine.myanmarPaliToRoman(text);
    if (roman.isNotEmpty) {
      await TtsService.speakPali(roman);
    }
  }

  Future<void> _copyVerse() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.isMyanmar ? 'ဂါထာကို ကူးယူပြီးပါပြီ။' : 'Verse copied to clipboard.',
        ),
      ),
    );
  }

  Future<void> _shareVerse(List<MeterLineValidation> results) async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    final buf = StringBuffer()
      ..writeln(text)
      ..writeln()
      ..writeln(
        '— ${widget.isMyanmar ? _selectedMeter.nameMm : _selectedMeter.nameEn}',
      );
    for (final r in results) {
      buf.writeln('Pāda ${r.padaNumber}: ${r.displayPattern}');
    }
    await SharePlus.instance.share(ShareParams(text: buf.toString().trim()));
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final colors = Theme.of(context).colorScheme;
    final rawText = _controller.text.trim();
    final results = rawText.isEmpty
        ? const <MeterLineValidation>[]
        : PaliChandasEngine.validateStanza(
            rawText,
            meter: _selectedMeter,
            allowPadantaGaru: _allowPadantaGaru,
          );
    final allValid = results.isNotEmpty && results.every((r) => r.isValid);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isMm ? 'ကိုယ်ပိုင် ဂါထာစီ စတူဒီယို' : 'Live Gāthā Composer Studio',
        ),
        actions: [
          IconButton(
            tooltip: isMm ? 'နမူနာထည့်မည်' : 'Load sample',
            icon: const Icon(Icons.auto_fix_high_rounded),
            onPressed: _loadSample,
          ),
          if (rawText.isNotEmpty)
            IconButton(
              tooltip: isMm ? 'အသံထွက်နားထောင်မည်' : 'Chant verse (TTS)',
              icon: const Icon(Icons.volume_up_rounded),
              onPressed: _speakVerse,
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
          children: [
            Text(
              isMm ? 'ဆန်းအမျိုးအစား ရွေးချယ်ပါ' : 'Select Meter',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: ChandasMeter.values.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final m = ChandasMeter.values[idx];
                  final selected = m == _selectedMeter;
                  return ChoiceChip(
                    key: Key('meter_chip_${m.id}'),
                    label: Text(isMm ? m.nameMm : m.nameEn),
                    selected: selected,
                    onSelected: (_) {
                      HapticService.selection();
                      setState(() => _selectedMeter = m);
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: colors.secondaryContainer.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.rule_rounded, size: 18, color: colors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _meterFormulaHint(_selectedMeter, isMm),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('gatha_composer_input'),
              controller: _controller,
              maxLines: 5,
              minLines: 3,
              decoration: InputDecoration(
                hintText: isMm
                    ? 'ပါဠိဂါထာကို မြန်မာစာ သို့မဟုတ် Roman ဖြင့် ရိုက်ထည့်ပါ…\n(တစ်ပါဒလျှင် တစ်ကြောင်းစီ သို့မဟုတ် ၊ / ။ ဖြင့် ခွဲရေးပါ)'
                    : 'Type your Pāḷi verse in Myanmar or Roman script…\n(Separate pādas with new lines or ၊ / ။)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                filled: true,
                fillColor: colors.surfaceContainerHighest.withValues(alpha: 0.25),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _allowPadantaGaru,
                    onChanged: (v) =>
                        setState(() => _allowPadantaGaru = v ?? true),
                    title: Text(
                      isMm
                          ? 'ပါဒန္တဂရု (ပါဒအဆုံး ဂရုယူခွင့်)'
                          : 'Allow Pādanta Garu (anceps final)',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _loadSample,
                  icon: const Icon(Icons.lightbulb_outline_rounded, size: 18),
                  label: Text(isMm ? 'နမူနာ' : 'Sample'),
                ),
              ],
            ),
            if (rawText.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _speakVerse,
                    icon: const Icon(Icons.volume_up_rounded, size: 18),
                    label: Text(isMm ? 'အသံထွက်' : 'Chant'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _copyVerse,
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: Text(isMm ? 'ကူးယူ' : 'Copy'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    onPressed: () => _shareVerse(results),
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: Text(isMm ? 'မျှဝေ' : 'Share'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (allValid)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2E7D32).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFF2E7D32)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.verified_rounded,
                        color: Color(0xFF2E7D32),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isMm
                              ? 'သာဓု! ပါဒအားလုံး ${_selectedMeter.nameMm} ဆန်းကိုက်ညီပါသည်။'
                              : 'Excellent! All pādas satisfy ${_selectedMeter.nameEn}.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF2E7D32),
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              for (final r in results) ...[
                _ChandasLiveBar(
                  validation: r,
                  isMyanmar: isMm,
                  showErrors: true,
                  showPadaHeader: true,
                ),
                const SizedBox(height: 10),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _ChandasLiveBar extends StatelessWidget {
  final MeterLineValidation validation;
  final bool isMyanmar;
  final bool showErrors;
  final bool showPadaHeader;

  const _ChandasLiveBar({
    required this.validation,
    required this.isMyanmar,
    required this.showErrors,
    this.showPadaHeader = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const okColor = Color(0xFF2E7D32);
    final isOk = validation.isValid;
    final statusColor = isOk
        ? okColor
        : (showErrors ? colors.error : colors.primary);

    final countLabel = validation.meter.isMoraMeter
        ? '${validation.totalMorae} ${isMyanmar ? 'မတြာ' : 'morae'}'
        : '${validation.syllableCount}/${validation.meter.expectedSyllables ?? '?'} ${isMyanmar ? 'လုံး' : 'syl'}';
    final ganaLabel = validation.ganas.isEmpty
        ? ''
        : ' • ${validation.ganas.map((g) => isMyanmar ? g.shortMm : g.nameEn).join('-')}';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isOk
            ? okColor.withValues(alpha: 0.1)
            : (showErrors
                  ? colors.errorContainer.withValues(alpha: 0.45)
                  : colors.surfaceContainerHighest.withValues(alpha: 0.35)),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: statusColor.withValues(alpha: 0.65),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isOk
                    ? Icons.check_circle_rounded
                    : (showErrors
                          ? Icons.error_outline_rounded
                          : Icons.graphic_eq_rounded),
                size: 18,
                color: statusColor,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  showPadaHeader
                      ? '${isMyanmar ? 'ပါဒ' : 'Pāda'} (${validation.padaNumber}) • $countLabel$ganaLabel'
                      : '$countLabel$ganaLabel',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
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
                    color: showErrors && validation.mismatchedIndices.contains(i)
                        ? colors.error.withValues(alpha: 0.18)
                        : colors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color:
                          showErrors && validation.mismatchedIndices.contains(i)
                          ? colors.error
                          : okColor.withValues(alpha: 0.5),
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
                          color:
                              showErrors &&
                                  validation.mismatchedIndices.contains(i)
                              ? colors.error
                              : okColor,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (showErrors && !isOk && validation.issuesMm.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              isMyanmar
                  ? validation.issuesMm.join('\n')
                  : validation.issuesEn.join('\n'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colors.onErrorContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
