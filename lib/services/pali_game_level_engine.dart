import 'dart:math';

import 'package:flutter/material.dart';

import '../app_data.dart';
import '../data/pali_grammar_tables.dart';

/// Game play style used for a single progressive level.
enum PaliGameMode {
  wordMatch,
  listenPick,
  vocabSprint,
  fillBlank,
  sentenceOrder,
  grammarMaster,
  errorHunter,
}

class GameMcqItem {
  final String promptMm;
  final String promptEn;
  final String? highlightMm;
  final String? highlightEn;
  final String? speakRoman;
  final List<String> optionsMm;
  final List<String> optionsEn;
  final int correctIndex;
  final String explainMm;
  final String explainEn;

  const GameMcqItem({
    required this.promptMm,
    required this.promptEn,
    this.highlightMm,
    this.highlightEn,
    this.speakRoman,
    required this.optionsMm,
    required this.optionsEn,
    required this.correctIndex,
    required this.explainMm,
    required this.explainEn,
  });
}

/// Additional grammatically valid word orders for sentence-ordering puzzles
/// (keyed by the canonical single-spaced sentence).
const Map<String, List<String>> kAlternateAcceptedSentenceOrders = {
  'ဣဒံ မဟန္တံ ဂေဟံ ဟောတိ။': ['ဣဒံ ဂေဟံ မဟန္တံ ဟောတိ။'],
  'Idaṃ mahantaṃ gehaṃ hoti.': ['Idaṃ gehaṃ mahantaṃ hoti.'],
};

bool isAcceptedSentenceOrder(String built, String expected) {
  final cleanBuilt = built.trim();
  final cleanExpected = expected.trim();
  if (cleanBuilt == cleanExpected) return true;
  final alts = kAlternateAcceptedSentenceOrders[cleanExpected];
  return alts != null && alts.contains(cleanBuilt);
}

class GameOrderPuzzleItem {
  final String hintMm;
  final String hintEn;
  final List<String> tokensMm;
  final List<String> tokensRoman;
  final String speakRoman;

  const GameOrderPuzzleItem({
    required this.hintMm,
    required this.hintEn,
    required this.tokensMm,
    required this.tokensRoman,
    required this.speakRoman,
  });
}

class GameLevelStage {
  final String id; // e.g. beg_lvl_1, int_lvl_1, adv_lvl_1
  final int tier; // 0 = Beginner, 1 = Intermediate, 2 = Advanced
  final int levelNumber; // 1-based
  final PaliGameMode mode;
  final String modeTitleMm;
  final String modeTitleEn;
  final String subtitleMm;
  final String subtitleEn;
  final IconData icon;
  final Color color;
  final List<VocabItem> matchWords;
  final List<GameMcqItem> mcqItems;
  final List<GameOrderPuzzleItem> orderItems;

  const GameLevelStage({
    required this.id,
    required this.tier,
    required this.levelNumber,
    required this.mode,
    required this.modeTitleMm,
    required this.modeTitleEn,
    required this.subtitleMm,
    required this.subtitleEn,
    required this.icon,
    required this.color,
    this.matchWords = const [],
    this.mcqItems = const [],
    this.orderItems = const [],
  });
}

class _SentenceEntry {
  final String paliMm;
  final String paliRoman;
  final String translateMm;
  final String translateEn;

  const _SentenceEntry({
    required this.paliMm,
    required this.paliRoman,
    required this.translateMm,
    required this.translateEn,
  });
}

/// Builds progressive Level 1, 2, 3... stages for all 3 tiers dynamically from
/// [AppDataRepository.categories] and [kNounParadigms]/[kVerbGroupParadigms].
///
/// Explicitly excludes `pali_proverbs`, `pali_stories`, and
/// `pali_sentence_writing` per user design. Any new lessons added via Data
/// Update automatically expand the generated levels.
class PaliGameLevelEngine {
  PaliGameLevelEngine._();

  static const Set<String> _excludedCategoryIds = {
    'pali_proverbs',
    'pali_stories',
    'pali_sentence_writing',
    'pali_gatha_composition',
  };

  static const Set<String> _beginnerCategoryIds = {
    'nouns',
    'verbs',
    'adjectives',
    'adverbs',
    'pronouns',
    'particles',
    'prefixes',
    'everyday_phrases',
  };

  static final List<VocabItem> _fallbackVocab = [
    VocabItem(
      paliMm: 'ဗုဒ္ဓ',
      paliRoman: 'Buddha',
      translateMm: 'မြတ်စွာဘုရား',
      translateEn: 'The Awakened One',
    ),
    VocabItem(
      paliMm: 'ဓမ္မ',
      paliRoman: 'Dhamma',
      translateMm: 'တရားတော်',
      translateEn: 'Truth / Teaching',
    ),
    VocabItem(
      paliMm: 'သင်္ဃ',
      paliRoman: 'Saṅgha',
      translateMm: 'သံဃာတော်',
      translateEn: 'Noble Community',
    ),
    VocabItem(
      paliMm: 'မေတ္တာ',
      paliRoman: 'Mettā',
      translateMm: 'မေတ္တာ',
      translateEn: 'Loving-kindness',
    ),
    VocabItem(
      paliMm: 'ပညာ',
      paliRoman: 'Paññā',
      translateMm: 'ပညာ',
      translateEn: 'Wisdom',
    ),
    VocabItem(
      paliMm: 'သီလ',
      paliRoman: 'Sīla',
      translateMm: 'သီလ',
      translateEn: 'Virtue / Morality',
    ),
    VocabItem(
      paliMm: 'သတိ',
      paliRoman: 'Sati',
      translateMm: 'သတိ',
      translateEn: 'Mindfulness',
    ),
    VocabItem(
      paliMm: 'ဝိဟာရ',
      paliRoman: 'Vihāra',
      translateMm: 'ကျောင်းတိုက်',
      translateEn: 'Monastery',
    ),
  ];

  static const List<_SentenceEntry> _fallbackIntermediateSentences = [
    _SentenceEntry(
      paliMm: 'အဟံ ဝိဟာရံ ဂစ္ဆာမိ။',
      paliRoman: 'Ahaṃ vihāraṃ gacchāmi.',
      translateMm: 'ကျွန်ုပ် ကျောင်းတိုက်သို့ သွားပါသည်။',
      translateEn: 'I go to the monastery.',
    ),
    _SentenceEntry(
      paliMm: 'သိဿော ပေါတ္ထကံ ပဌတိ။',
      paliRoman: 'Sisso potthakaṃ paṭhati.',
      translateMm: 'တပည့်သည် စာအုပ်ကို ဖတ်နေသည်။',
      translateEn: 'The student reads the book.',
    ),
    _SentenceEntry(
      paliMm: 'အာစရိယော ဓမ္မံ ဒေသေတိ။',
      paliRoman: 'Ācariyo dhammaṃ deseti.',
      translateMm: 'ဆရာသည် တရားတော်ကို ဟောပြောနေသည်။',
      translateEn: 'The teacher teaches the Dhamma.',
    ),
    _SentenceEntry(
      paliMm: 'မယံ ပါဠိဘာသံ သိက္ခာမ။',
      paliRoman: 'Mayaṃ pāḷibhāsaṃ sikkhāma.',
      translateMm: 'ငါတို့ ပါဠိဘာသာကို လေ့လာနေကြသည်။',
      translateEn: 'We study the Pāḷi language.',
    ),
    _SentenceEntry(
      paliMm: 'သော ဓမ္မံ သုဏန္တော နိသီဒတိ။',
      paliRoman: 'So dhammaṃ suṇanto nisīdati.',
      translateMm: 'သူသည် တရားနာရင်း ထိုင်နေသည်။',
      translateEn: 'He sits while listening to the Dhamma.',
    ),
    _SentenceEntry(
      paliMm: 'ပဏ္ဍိတော သစ္စံ ဝဒတိ။',
      paliRoman: 'Paṇḍito saccaṃ vadati.',
      translateMm: 'ပညာရှိသည် မှန်သောစကားကို ပြောဆိုသည်။',
      translateEn: 'The wise person speaks the truth.',
    ),
  ];

  static const List<GameMcqItem> _errorHunterBank = [
    GameMcqItem(
      promptMm: 'အောက်ပါဝါကျတွင် သဒ္ဒါမှားနေသော ပုဒ်ကို ပြင်ဆင်ရွေးချယ်ပါ။',
      promptEn: 'Spot the grammar error and pick the correct fix.',
      highlightMm: 'ပုရိသာ ဝိဟာရံ ဂစ္ဆတိ။',
      highlightEn: 'Purisā vihāraṃ gacchati.',
      optionsMm: [
        'ဂစ္ဆတိ → ဂစ္ဆန္တိ (ဗဟုဝုစ်ကြိယာ)',
        'ဝိဟာရံ → ဝိဟာရော',
        'ပုရိသာ → ပုရိသေန',
        'အမှားမရှိပါ',
      ],
      optionsEn: [
        'gacchati → gacchanti (plural verb)',
        'vihāraṃ → vihāro',
        'Purisā → Purisena',
        'No error',
      ],
      correctIndex: 0,
      explainMm: 'ကတ္တား “ပုရိသာ” သည် ဗဟုဝုစ်ဖြစ်၍ ကြိယာ “ဂစ္ဆန္တိ” ဖြစ်ရမည်။',
      explainEn: 'Plural subject Purisā requires the plural verb gacchanti.',
    ),
    GameMcqItem(
      promptMm: 'အောက်ပါဝါကျရှိ ပုရိသညီညွတ်မှု အမှားကို ပြင်ဆင်ပါ။',
      promptEn: 'Fix the person agreement error in this sentence.',
      highlightMm: 'အဟံ ဓမ္မံ သုဏာတိ။',
      highlightEn: 'Ahaṃ dhammaṃ suṇāti.',
      optionsMm: [
        'ဓမ္မံ → ဓမ္မော',
        'သုဏာတိ → သုဏာမိ',
        'အဟံ → မယံ',
        'သုဏာတိ → သုဏာသိ',
      ],
      optionsEn: [
        'dhammaṃ → dhammo',
        'suṇāti → suṇāmi',
        'Ahaṃ → Mayaṃ',
        'suṇāti → suṇāsi',
      ],
      correctIndex: 1,
      explainMm: '“အဟံ” (ဥတ္တမပုရိသ) နှင့် တွဲသုံးရမည့် ကြိယာမှာ “သုဏာမိ” ဖြစ်သည်။',
      explainEn: '1st person singular Ahaṃ requires suṇāmi.',
    ),
    GameMcqItem(
      promptMm: 'ကမ္မဝါစကဝါကျရှိ ကတ္တားဝိဘတ်အမှားကို ပြင်ပါ။',
      promptEn: 'Fix the agent case error in this passive sentence.',
      highlightMm: 'ဗုဒ္ဓေါ ဓမ္မော ဒေသီယတိ။',
      highlightEn: 'Buddho dhammo desīyati.',
      optionsMm: [
        'ဗုဒ္ဓေါ → ဗုဒ္ဓေန (တတိယာဝိဘတ်)',
        'ဓမ္မော → ဓမ္မံ',
        'ဒေသီယတိ → ဒေသေန္တိ',
        'ဗုဒ္ဓေါ → ဗုဒ္ဓဿ',
      ],
      optionsEn: [
        'Buddho → Buddhena (Instrumental)',
        'dhammo → dhammaṃ',
        'desīyati → desenti',
        'Buddho → Buddhassa',
      ],
      correctIndex: 0,
      explainMm: 'ကမ္မဝါစကဝါကျတွင် ဟောသူ (ကတ္တား) သည် တတိယာဝိဘတ် “ဗုဒ္ဓေန” ဖြစ်ရမည်။',
      explainEn: 'In passive voice, the agent takes Instrumental: Buddhena.',
    ),
    GameMcqItem(
      promptMm: 'နာမဝိသေသန လိင်ညီညွတ်မှုအမှားကို ပြင်ပါ။',
      promptEn: 'Fix the adjective-noun gender agreement error.',
      highlightMm: 'သုန္ဒရော ကညာ ဝိဟာရံ ဂစ္ဆတိ။',
      highlightEn: 'Sundaro kaññā vihāraṃ gacchati.',
      optionsMm: [
        'သုန္ဒရော → သုန္ဒရာ (ဣတ္ထိလိင်)',
        'ကညာ → ကညော',
        'ဝိဟာရံ → ဝိဟာရေ',
        'ဂစ္ဆတိ → ဂစ္ဆာမိ',
      ],
      optionsEn: [
        'Sundaro → Sundarā (feminine)',
        'kaññā → kañño',
        'vihāraṃ → vihāre',
        'gacchati → gacchāmi',
      ],
      correctIndex: 0,
      explainMm: '“ကညာ” သည် ဣတ္ထိလိင်ဖြစ်၍ ဝိသေသန “သုန္ဒရာ” ဖြစ်ရမည်။',
      explainEn: 'Feminine noun kaññā requires feminine adjective Sundarā.',
    ),
    GameMcqItem(
      promptMm: 'ကာလမကိုက်ညီသော အမှားကို ပြင်ဆင်ပါ။',
      promptEn: 'Fix the tense mismatch in this sentence.',
      highlightMm: 'ဟိယျော အဟံ ဝိဟာရံ ဂမိဿာမိ။',
      highlightEn: 'Hiyyo ahaṃ vihāraṃ gamissāmi.',
      optionsMm: [
        'ဂမိဿာမိ → အဂမာသိံ (အတိတ်ကာလ)',
        'ဟိယျော → အဇ္ဇ',
        'ဝိဟာရံ → ဝိဟာရဿ',
        'အဟံ → သော',
      ],
      optionsEn: [
        'gamissāmi → agamāsiṃ (past tense)',
        'Hiyyo → Ajja',
        'vihāraṃ → vihārassa',
        'Ahaṃ → So',
      ],
      correctIndex: 0,
      explainMm: '“ဟိယျော” (မနေ့က) သည် အတိတ်ကာလဖြစ်၍ “အဂမာသိံ” ဖြစ်ရမည်။',
      explainEn: 'Hiyyo (yesterday) requires past tense agamāsiṃ.',
    ),
    GameMcqItem(
      promptMm: '“သဟ” (နှင့်အတူ) နှင့် တွဲသုံးရမည့် ဝိဘတ်အမှားကို ပြင်ပါ။',
      promptEn: 'Fix the case error with the particle saha (with).',
      highlightMm: 'သော မိတ္တံ သဟ ဂါမံ ဂစ္ဆတိ။',
      highlightEn: 'So mittaṃ saha gāmaṃ gacchati.',
      optionsMm: [
        'မိတ္တံ → မိတ္တေန (တတိယာဝိဘတ်)',
        'ဂါမံ → ဂါမေန',
        'သော → တေ',
        'ဂစ္ဆတိ → ဂစ္ဆသိ',
      ],
      optionsEn: [
        'mittaṃ → mittena (Instrumental)',
        'gāmaṃ → gāmena',
        'So → Te',
        'gacchati → gacchasi',
      ],
      correctIndex: 0,
      explainMm: '“သဟ” (နှင့်အတူ) နှင့် တွဲသောပုဒ်သည် တတိယာဝိဘတ် “မိတ္တေန” ဖြစ်ရမည်။',
      explainEn: 'Saha governs the Instrumental case: mittena.',
    ),
    GameMcqItem(
      promptMm: '“ဒဒါတိ” (ပေးသည်) ကြိယာနှင့် တွဲသော လက်ခံသူ ဝိဘတ်အမှားကို ပြင်ပါ။',
      promptEn: 'Fix the recipient case error with dadāti (gives).',
      highlightMm: 'ဥပါသကော ဘိက္ခုံ ဒါနံ ဒဒါတိ။',
      highlightEn: 'Upāsako bhikkhuṃ dānaṃ dadāti.',
      optionsMm: [
        'ဘိက္ခုံ → ဘိက္ခုဿ (စတုတ္ထီဝိဘတ်)',
        'ဒါနံ → ဒါနေန',
        'ဥပါသကော → ဥပါသကာ',
        'ဒဒါတိ → ဒေန္တိ',
      ],
      optionsEn: [
        'bhikkhuṃ → bhikkhussa (Dative)',
        'dānaṃ → dānena',
        'Upāsako → Upāsakā',
        'dadāti → denti',
      ],
      correctIndex: 0,
      explainMm: 'အလှူလက်ခံသူ (သမ္ပဒါန်) သည် စတုတ္ထီဝိဘတ် “ဘိက္ခုဿ” ဖြစ်ရမည်။',
      explainEn: 'The recipient of giving takes the Dative case: bhikkhussa.',
    ),
    GameMcqItem(
      promptMm: '“နိက္ခမတိ” (ထွက်ခွာသည်) နှင့် တွဲသော ဝိဘတ်အမှားကို ပြင်ပါ။',
      promptEn: 'Fix the case error with nikkhamati (leaves/departs from).',
      highlightMm: 'သော ဃရေ နိက္ခမတိ။',
      highlightEn: 'So ghare nikkhamati.',
      optionsMm: [
        'ဃရေ → ဃရသ္မာ / ဃရမှာ (ပဉ္စမီဝိဘတ်)',
        'ဃရေ → ဃရဿ',
        'သော → တံ',
        'နိက္ခမတိ → နိက္ခမာမိ',
      ],
      optionsEn: [
        'ghare → gharasmā / gharamhā (Ablative)',
        'ghare → gharassa',
        'So → Taṃ',
        'nikkhamati → nikkhamāmi',
      ],
      correctIndex: 0,
      explainMm: 'ထွက်ခွာရာဌာန (အပါဒါန်) သည် ပဉ္စမီဝိဘတ် “ဃရသ္မာ / ဃရမှာ” ဖြစ်ရမည်။',
      explainEn: 'Source of departure takes the Ablative case: gharasmā / gharamhā.',
    ),
    GameMcqItem(
      promptMm: '“မာ” (မ-နှင့်) တားမြစ်စကားလုံးနှင့် တွဲသော ကြိယာအမှားကို ပြင်ပါ။',
      promptEn: 'Fix the verb form used with prohibitive mā (do not).',
      highlightMm: 'မာ ပါပံ ကရောတိ။',
      highlightEn: 'Mā pāpaṃ karoti.',
      optionsMm: [
        'ကရောတိ → ကရောဟိ / ကရိ (တားမြစ်/အဇ္ဇတနီ)',
        'ပါပံ → ပါပေါ',
        'မာ → နော',
        'ပါပံ → ပါပေန',
      ],
      optionsEn: [
        'karoti → karohi / kari (prohibitive)',
        'pāpaṃ → pāpo',
        'Mā → No',
        'pāpaṃ → pāpena',
      ],
      correctIndex: 0,
      explainMm: '“မာ” နှင့်တွဲလျှင် ပဉ္စမီ/အဇ္ဇတနီ (ဥပမာ - ကရိ / ကရောဟိ) ကို သုံးရသည်။',
      explainEn: 'Mā pairs with imperative/aorist forms like kari / karohi (not indicative karoti).',
    ),
    GameMcqItem(
      promptMm: 'နပုလ္လိင် ဗဟုဝုစ်ကတ္တားနှင့် ကြိယာညီညွတ်မှုအမှားကို ပြင်ပါ။',
      promptEn: 'Fix the verb agreement with a neuter plural subject.',
      highlightMm: 'ဖလာနိ ရုက္ခသ္မာ ပတတိ။',
      highlightEn: 'Phalāni rukkhasmā patati.',
      optionsMm: [
        'ပတတိ → ပတန္တိ (ဗဟုဝုစ်ကြိယာ)',
        'ဖလာနိ → ဖလေန',
        'ရုက္ခသ္မာ → ရုက္ခံ',
        'ပတတိ → ပတာမိ',
      ],
      optionsEn: [
        'patati → patanti (plural verb)',
        'Phalāni → Phalena',
        'rukkhasmā → rukkhaṃ',
        'patati → patāmi',
      ],
      correctIndex: 0,
      explainMm: '“ဖလာနိ” သည် ဗဟုဝုစ်ဖြစ်၍ ကြိယာ “ပတန္တိ” ဖြစ်ရမည်။',
      explainEn: 'Plural neuter subject Phalāni requires plural verb patanti.',
    ),
    GameMcqItem(
      promptMm: 'တည်နေရာပြ ဩကာသဝိဘတ်အမှားကို ပြင်ဆင်ပါ။',
      promptEn: 'Fix the Locative case error showing location.',
      highlightMm: 'ဘိက္ခု ဝိဟာရဿ ဝသတိ။',
      highlightEn: 'Bhikkhu vihārassa vasati.',
      optionsMm: [
        'ဝိဟာရဿ → ဝိဟာရေ (သတ္တမီဝိဘတ်)',
        'ဝိဟာရဿ → ဝိဟာရော',
        'ဘိက္ခု → ဘိက္ခုံ',
        'ဝသတိ → ဝသန္တိ',
      ],
      optionsEn: [
        'vihārassa → vihāre (Locative)',
        'vihārassa → vihāro',
        'Bhikkhu → Bhikkhuṃ',
        'vasati → vasanti',
      ],
      correctIndex: 0,
      explainMm: 'နေထိုင်ရာအရပ် (ဩကာသ) သည် သတ္တမီဝိဘတ် “ဝိဟာရေ” ဖြစ်ရမည်။',
      explainEn: 'Location with vasati takes the Locative case: vihāre.',
    ),
    GameMcqItem(
      promptMm: 'ဒုတိယပုရိသ (သင်တို့) နှင့် တွဲသော ကြိယာအမှားကို ပြင်ဆင်ပါ။',
      promptEn: 'Fix the 2nd person plural verb error.',
      highlightMm: 'တုမှေ ဓမ္မံ ပဌန္တိ။',
      highlightEn: 'Tumhe dhammaṃ paṭhanti.',
      optionsMm: [
        'ပဌန္တိ → ပဌထ (မဇ္ဈိမပုရိသ ဗဟုဝုစ်)',
        'ပဌန္တိ → ပဌာမ',
        'တုမှေ → မယံ',
        'ဓမ္မံ → ဓမ္မေ',
      ],
      optionsEn: [
        'paṭhanti → paṭhatha (2nd pl.)',
        'paṭhanti → paṭhāma',
        'Tumhe → Mayaṃ',
        'dhammaṃ → dhamme',
      ],
      correctIndex: 0,
      explainMm: '“တုမှေ” (သင်တို့) နှင့် တွဲသောကြိယာမှာ “ပဌထ” ဖြစ်ရမည်။',
      explainEn: '2nd person plural Tumhe requires the -tha ending: paṭhatha.',
    ),
  ];

  /// Builds all progressive levels for a given [tier] (0 = Beginner, 1 = Intermediate, 2 = Advanced).
  static List<GameLevelStage> buildLevelsForTier(int tier) {
    final categories = AppDataRepository.categories
        .where((c) => !_excludedCategoryIds.contains(c.id))
        .toList();

    return switch (tier) {
      0 => _buildBeginnerLevels(categories),
      1 => _buildIntermediateLevels(categories),
      _ => _buildAdvancedLevels(categories),
    };
  }

  // ── Tier 0: Beginner (Vocabulary from AppData) ───────────────────────────────
  static List<GameLevelStage> _buildBeginnerLevels(
    List<MainCategory> categories,
  ) {
    final seen = <String>{};
    final pool = <VocabItem>[];
    for (final cat in categories) {
      if (!_beginnerCategoryIds.contains(cat.id)) continue;
      for (final sub in cat.subCategories) {
        for (final w in sub.vocabList ?? const <VocabItem>[]) {
          final key = w.paliRoman.trim().toLowerCase();
          if (key.isEmpty || w.paliMm.trim().isEmpty) continue;
          if (w.translateMm.trim().isEmpty || w.translateEn.trim().isEmpty) {
            continue;
          }
          // Keep beginner pool focused on concise words/short phrases (<= 3 words)
          if (w.paliRoman.trim().split(RegExp(r'\s+')).length > 3) continue;
          if (seen.add(key)) {
            pool.add(w);
          }
        }
      }
    }
    if (pool.length < 8) {
      for (final fb in _fallbackVocab) {
        if (seen.add(fb.paliRoman.toLowerCase())) pool.add(fb);
      }
    }

    const perLevel = 8;
    final totalLevels = (pool.length / perLevel).ceil().clamp(1, 50);
    final levels = <GameLevelStage>[];

    for (var i = 0; i < totalLevels; i++) {
      final start = i * perLevel;
      final end = min(start + perLevel, pool.length);
      final slice = pool.sublist(start, end);
      final lvlNum = i + 1;
      final cycle = i % 3;
      final rng = Random(1000 + lvlNum);

      if (cycle == 0) {
        // Word Match
        final matchSlice = slice.length >= 5
            ? slice.take(5).toList()
            : [...slice, ...pool.take(5 - slice.length)];
        levels.add(
          GameLevelStage(
            id: 'beg_lvl_$lvlNum',
            tier: 0,
            levelNumber: lvlNum,
            mode: PaliGameMode.wordMatch,
            modeTitleMm: 'စကားလုံးတွဲ',
            modeTitleEn: 'Word Match',
            subtitleMm: 'အခြေခံဝေါဟာရ ${matchSlice.length} တွဲ တွဲဖက်ပါ',
            subtitleEn: 'Match ${matchSlice.length} core Pāḷi words',
            icon: Icons.grid_view_rounded,
            color: const Color(0xFF2E7D32),
            matchWords: matchSlice,
          ),
        );
      } else if (cycle == 1) {
        // Listen & Pick
        final items = _buildVocabMcq(
          slice: slice,
          fullPool: pool,
          listenMode: true,
          rng: rng,
        );
        levels.add(
          GameLevelStage(
            id: 'beg_lvl_$lvlNum',
            tier: 0,
            levelNumber: lvlNum,
            mode: PaliGameMode.listenPick,
            modeTitleMm: 'အသံနားထောင်',
            modeTitleEn: 'Listen & Pick',
            subtitleMm: 'ပါဠိအသံထွက် ${items.length} ပုဒ် နားထောင်ဖြေပါ',
            subtitleEn: 'Listen and pick ${items.length} meanings',
            icon: Icons.volume_up_rounded,
            color: const Color(0xFF00838F),
            mcqItems: items,
          ),
        );
      } else {
        // Vocab Sprint
        final items = _buildVocabMcq(
          slice: slice,
          fullPool: pool,
          listenMode: false,
          rng: rng,
        );
        levels.add(
          GameLevelStage(
            id: 'beg_lvl_$lvlNum',
            tier: 0,
            levelNumber: lvlNum,
            mode: PaliGameMode.vocabSprint,
            modeTitleMm: 'အမြန်ဖြေ ဝေါဟာရ',
            modeTitleEn: 'Vocab Sprint',
            subtitleMm: 'ဝေါဟာရ ${items.length} ပုဒ်ကို အမြန်ရွေးဖြေပါ',
            subtitleEn: '${items.length} rapid-fire vocabulary questions',
            icon: Icons.bolt_rounded,
            color: const Color(0xFF1565C0),
            mcqItems: items,
          ),
        );
      }
    }
    return levels;
  }

  // ── Tier 1: Intermediate (Sentences, Patterns, Dialogues & Basic Grammar) ───
  static List<GameLevelStage> _buildIntermediateLevels(
    List<MainCategory> categories,
  ) {
    final seen = <String>{};
    final sentences = <_SentenceEntry>[];
    final wordDistractorsMm = <String>[];
    final wordDistractorsRoman = <String>[];

    void addSentence(
      String mm,
      String roman,
      String trMm,
      String trEn, {
      required int minWords,
      required int maxWords,
    }) {
      final cleanMm = mm.trim();
      final cleanRoman = roman.trim();
      final wordsMm = cleanMm.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
      final wordsRoman = cleanRoman.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
      if (wordsMm.length < minWords || wordsMm.length > maxWords) return;
      if (wordsMm.length != wordsRoman.length) return;
      if (trMm.trim().isEmpty || trEn.trim().isEmpty) return;
      if (seen.add(cleanRoman.toLowerCase())) {
        sentences.add(
          _SentenceEntry(
            paliMm: cleanMm,
            paliRoman: cleanRoman,
            translateMm: trMm.trim(),
            translateEn: trEn.trim(),
          ),
        );
        for (var i = 0; i < wordsMm.length; i++) {
          final wMm = _stripPunctuation(wordsMm[i]);
          final wRo = _stripPunctuation(wordsRoman[i]);
          if (wMm.length >= 2 && wRo.length >= 2) {
            wordDistractorsMm.add(wMm);
            wordDistractorsRoman.add(wRo);
          }
        }
      }
    }

    for (final cat in categories) {
      if (cat.id == 'conversation_patterns') {
        for (final sub in cat.subCategories) {
          if (sub.level == 'advanced') continue;
          for (final w in sub.vocabList ?? const <VocabItem>[]) {
            addSentence(
              w.paliMm,
              w.paliRoman,
              w.translateMm,
              w.translateEn,
              minWords: 3,
              maxWords: 7,
            );
          }
        }
      } else if (cat.id == 'dialogues') {
        for (final sub in cat.subCategories) {
          for (final d in sub.dialogueList ?? const []) {
            addSentence(
              d.paliMm,
              d.paliRoman,
              d.translateMm,
              d.translateEn,
              minWords: 3,
              maxWords: 7,
            );
          }
        }
      } else if (_beginnerCategoryIds.contains(cat.id)) {
        for (final sub in cat.subCategories) {
          for (final w in sub.vocabList ?? const <VocabItem>[]) {
            final ex = w.example;
            if (ex != null) {
              addSentence(
                ex.paliMm,
                ex.paliRoman,
                ex.translateMm,
                ex.translateEn,
                minWords: 3,
                maxWords: 6,
              );
            }
          }
        }
      }
    }

    if (sentences.length < 6) {
      for (final fb in _fallbackIntermediateSentences) {
        addSentence(
          fb.paliMm,
          fb.paliRoman,
          fb.translateMm,
          fb.translateEn,
          minWords: 3,
          maxWords: 7,
        );
      }
    }

    final grammarPool = _buildNounCaseMcq(
      paradigms: kNounParadigms.take(4).toList(),
      rng: Random(2025),
    );

    const perLevel = 6;
    final totalLevels = (sentences.length / perLevel).ceil().clamp(3, 45);
    final levels = <GameLevelStage>[];

    for (var i = 0; i < totalLevels; i++) {
      final lvlNum = i + 1;
      final cycle = i % 3;
      final start = (i * perLevel) % sentences.length;
      final slice = _circularSlice(sentences, start, perLevel);
      final rng = Random(2000 + lvlNum);

      if (cycle == 0) {
        // Fill the Blank from real App sentences
        final items = _buildFillBlankFromSentences(
          slice: slice,
          distractorsMm: wordDistractorsMm,
          distractorsRoman: wordDistractorsRoman,
          rng: rng,
        );
        levels.add(
          GameLevelStage(
            id: 'int_lvl_$lvlNum',
            tier: 1,
            levelNumber: lvlNum,
            mode: PaliGameMode.fillBlank,
            modeTitleMm: 'ကွက်လပ်ဖြည့် ဝါကျ',
            modeTitleEn: 'Fill the Blank',
            subtitleMm: 'ဝါကျ ${items.length} ကြောင်းမှ ပုဒ်မှန် ရွေးဖြည့်ပါ',
            subtitleEn: 'Complete ${items.length} real Pāḷi sentences',
            icon: Icons.edit_note_rounded,
            color: const Color(0xFFD84315),
            mcqItems: items,
          ),
        );
      } else if (cycle == 1) {
        // Sentence Order Puzzle from real App sentences
        final puzzles = [
          for (final s in slice.take(5))
            GameOrderPuzzleItem(
              hintMm: s.translateMm,
              hintEn: s.translateEn,
              tokensMm: s.paliMm.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList(),
              tokensRoman: s.paliRoman.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList(),
              speakRoman: s.paliRoman,
            ),
        ];
        levels.add(
          GameLevelStage(
            id: 'int_lvl_$lvlNum',
            tier: 1,
            levelNumber: lvlNum,
            mode: PaliGameMode.sentenceOrder,
            modeTitleMm: 'ဝါကျစီကစားနည်း',
            modeTitleEn: 'Sentence Builder',
            subtitleMm: 'ရောထွေးနေသော ပါဠိဝါကျ ${puzzles.length} ကြောင်း စီပါ',
            subtitleEn: 'Arrange ${puzzles.length} Pāḷi sentences in order',
            icon: Icons.sort_by_alpha_rounded,
            color: const Color(0xFFEF6C00),
            orderItems: puzzles,
          ),
        );
      } else {
        // Case & Inflection Spotter from Noun Paradigms
        final gStart = ((i ~/ 3) * 6) % grammarPool.length;
        final items = _circularSlice(grammarPool, gStart, 6);
        levels.add(
          GameLevelStage(
            id: 'int_lvl_$lvlNum',
            tier: 1,
            levelNumber: lvlNum,
            mode: PaliGameMode.grammarMaster,
            modeTitleMm: 'နာမ်ဝိဘတ် ခွဲခြား',
            modeTitleEn: 'Case Spotter',
            subtitleMm: 'နာမ်ဝိဘတ် ၇ ပါးနှင့် ကာရန္တ ${items.length} ပုဒ် ခွဲခြားပါ',
            subtitleEn: 'Identify ${items.length} Pāḷi noun case forms',
            icon: Icons.school_rounded,
            color: const Color(0xFF6A1B9A),
            mcqItems: items,
          ),
        );
      }
    }
    return levels;
  }

  // ── Tier 2: Advanced (Advanced Patterns, Long Examples, 6 Kāranta, 8 Verb Groups & Error Hunter)
  // Explicitly EXCLUDES pali_proverbs and pali_stories.
  static List<GameLevelStage> _buildAdvancedLevels(
    List<MainCategory> categories,
  ) {
    final seen = <String>{};
    final advSentences = <_SentenceEntry>[];
    final wordDistractorsMm = <String>[];
    final wordDistractorsRoman = <String>[];

    void addAdv(
      String mm,
      String roman,
      String trMm,
      String trEn, {
      required int minWords,
      required int maxWords,
    }) {
      final cleanMm = mm.trim();
      final cleanRoman = roman.trim();
      final wordsMm = cleanMm.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
      final wordsRoman = cleanRoman.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
      if (wordsMm.length < minWords || wordsMm.length > maxWords) return;
      if (wordsMm.length != wordsRoman.length) return;
      if (trMm.trim().isEmpty || trEn.trim().isEmpty) return;
      if (seen.add(cleanRoman.toLowerCase())) {
        advSentences.add(
          _SentenceEntry(
            paliMm: cleanMm,
            paliRoman: cleanRoman,
            translateMm: trMm.trim(),
            translateEn: trEn.trim(),
          ),
        );
        for (var i = 0; i < wordsMm.length; i++) {
          final wMm = _stripPunctuation(wordsMm[i]);
          final wRo = _stripPunctuation(wordsRoman[i]);
          if (wMm.length >= 2 && wRo.length >= 2) {
            wordDistractorsMm.add(wMm);
            wordDistractorsRoman.add(wRo);
          }
        }
      }
    }

    for (final cat in categories) {
      if (cat.id == 'conversation_patterns') {
        for (final sub in cat.subCategories) {
          if (sub.level != 'advanced') continue;
          for (final w in sub.vocabList ?? const <VocabItem>[]) {
            addAdv(
              w.paliMm,
              w.paliRoman,
              w.translateMm,
              w.translateEn,
              minWords: 4,
              maxWords: 9,
            );
          }
        }
      } else if (_beginnerCategoryIds.contains(cat.id)) {
        for (final sub in cat.subCategories) {
          for (final w in sub.vocabList ?? const <VocabItem>[]) {
            final ex = w.example;
            if (ex != null) {
              addAdv(
                ex.paliMm,
                ex.paliRoman,
                ex.translateMm,
                ex.translateEn,
                minWords: 6,
                maxWords: 9,
              );
            }
          }
        }
      }
    }

    if (advSentences.length < 5) {
      for (final fb in _fallbackIntermediateSentences) {
        addAdv(
          fb.paliMm,
          fb.paliRoman,
          fb.translateMm,
          fb.translateEn,
          minWords: 3,
          maxWords: 9,
        );
      }
    }

    final grammarAdvPool = <GameMcqItem>[
      ..._buildVerbGroupMcq(rng: Random(3030)),
      ..._buildNounCaseMcq(
        paradigms: kNounParadigms.skip(3).toList(),
        rng: Random(3031),
      ),
    ];

    const perLevel = 6;
    final totalLevels = max(
      6,
      (advSentences.length / perLevel).ceil().clamp(6, 35),
    );
    final levels = <GameLevelStage>[];

    for (var i = 0; i < totalLevels; i++) {
      final lvlNum = i + 1;
      final cycle = i % 3;
      final start = (i * perLevel) % advSentences.length;
      final slice = _circularSlice(advSentences, start, perLevel);
      final rng = Random(3000 + lvlNum);

      if (cycle == 0) {
        // Kāranta + 8 Verb Groups Master
        final gStart = ((i ~/ 3) * 6) % grammarAdvPool.length;
        final items = _circularSlice(grammarAdvPool, gStart, 6);
        levels.add(
          GameLevelStage(
            id: 'adv_lvl_$lvlNum',
            tier: 2,
            levelNumber: lvlNum,
            mode: PaliGameMode.grammarMaster,
            modeTitleMm: 'ဓာတ်ဂိုဏ်းနှင့် ကာရန္တ',
            modeTitleEn: 'Verb Groups & Stems',
            subtitleMm: 'ဓာတ်ဂိုဏ်း ၈ ဂိုဏ်းနှင့် ကာရန္တ ၆ မျိုး (${items.length} ပုဒ်)',
            subtitleEn: '8 Verb Groups & 6 Kāranta stems (${items.length} Qs)',
            icon: Icons.workspace_premium_rounded,
            color: const Color(0xFF4527A0),
            mcqItems: items,
          ),
        );
      } else if (cycle == 1) {
        // Advanced Sentence Order Puzzle (from Advanced Patterns & long examples)
        final puzzles = [
          for (final s in slice.take(5))
            GameOrderPuzzleItem(
              hintMm: s.translateMm,
              hintEn: s.translateEn,
              tokensMm: s.paliMm.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList(),
              tokensRoman: s.paliRoman.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList(),
              speakRoman: s.paliRoman,
            ),
        ];
        levels.add(
          GameLevelStage(
            id: 'adv_lvl_$lvlNum',
            tier: 2,
            levelNumber: lvlNum,
            mode: PaliGameMode.sentenceOrder,
            modeTitleMm: 'အဆင့်မြင့် ဝါကျစီ',
            modeTitleEn: 'Advanced Sentence Order',
            subtitleMm: 'အဆင့်မြင့်ဝါကျရှည် ${puzzles.length} ကြောင်း စီပါ',
            subtitleEn: 'Reconstruct ${puzzles.length} advanced Pāḷi sentences',
            icon: Icons.auto_stories_rounded,
            color: const Color(0xFF880E4F),
            orderItems: puzzles,
          ),
        );
      } else {
        // Error Hunter + Advanced Fill-in-the-Blank mix
        final blankItems = _buildFillBlankFromSentences(
          slice: slice.take(3).toList(),
          distractorsMm: wordDistractorsMm,
          distractorsRoman: wordDistractorsRoman,
          rng: rng,
        );
        final errStart = ((i ~/ 3) * 3) % _errorHunterBank.length;
        final errItems = _circularSlice(_errorHunterBank, errStart, 3);
        final combined = [...errItems, ...blankItems];
        levels.add(
          GameLevelStage(
            id: 'adv_lvl_$lvlNum',
            tier: 2,
            levelNumber: lvlNum,
            mode: PaliGameMode.errorHunter,
            modeTitleMm: 'အမှားရှာနှင့် ကွက်လပ်ဖြည့်',
            modeTitleEn: 'Error Hunter & Cloze',
            subtitleMm: 'သဒ္ဒါအမှားရှာနှင့် အဆင့်မြင့်ဝါကျ (${combined.length} ပုဒ်)',
            subtitleEn: 'Grammar error hunt & advanced cloze (${combined.length} Qs)',
            icon: Icons.bug_report_rounded,
            color: const Color(0xFFC62828),
            mcqItems: combined,
          ),
        );
      }
    }
    return levels;
  }

  // ── Generators ───────────────────────────────────────────────────────────────

  static List<GameMcqItem> _buildVocabMcq({
    required List<VocabItem> slice,
    required List<VocabItem> fullPool,
    required bool listenMode,
    required Random rng,
  }) {
    bool isSentenceLike(VocabItem v) {
      final mm = v.translateMm.trim();
      final en = v.translateEn.trim();
      return mm.endsWith('။') ||
          mm.endsWith('?') ||
          en.endsWith('?') ||
          en.endsWith('!');
    }

    String posTag(VocabItem v) {
      final p = v.paliMm.trim();
      if (p.contains('(ပု') || p.contains('(ထီ') || p.contains('(န')) {
        return 'noun';
      }
      if (v.translateMm.trim().endsWith('သည်။') ||
          v.translateMm.trim().endsWith('သည်')) {
        return 'verb';
      }
      if (isSentenceLike(v)) return 'sentence';
      return 'other';
    }

    final items = <GameMcqItem>[];
    for (final word in slice) {
      final targetSent = isSentenceLike(word);
      final targetPos = posTag(word);
      final baseCandidates = fullPool
          .where(
            (w) =>
                w.paliRoman != word.paliRoman &&
                w.translateMm.trim() != word.translateMm.trim() &&
                w.translateEn.trim() != word.translateEn.trim(),
          )
          .toList();

      // Prefer distractors matching the same POS / word-vs-sentence shape so
      // single nouns never get full-sentence distractors like "Have a safe trip!".
      final samePos = baseCandidates
          .where((w) => isSentenceLike(w) == targetSent && posTag(w) == targetPos)
          .toList()
        ..shuffle(rng);
      final sameShape = baseCandidates
          .where((w) => isSentenceLike(w) == targetSent && posTag(w) != targetPos)
          .toList()
        ..shuffle(rng);
      final fallback = baseCandidates
          .where((w) => isSentenceLike(w) != targetSent)
          .toList()
        ..shuffle(rng);

      final distractors = <VocabItem>[];
      final seenMm = <String>{word.translateMm.trim()};
      final seenEn = <String>{word.translateEn.trim()};
      for (final pool in [samePos, sameShape, fallback]) {
        for (final cand in pool) {
          if (distractors.length >= 3) break;
          final mm = cand.translateMm.trim();
          final en = cand.translateEn.trim();
          if (seenMm.add(mm) && seenEn.add(en)) {
            distractors.add(cand);
          }
        }
      }

      final choices = [word, ...distractors]..shuffle(rng);
      final correctIdx = choices.indexOf(word);
      items.add(
        GameMcqItem(
          promptMm: listenMode
              ? 'အသံထွက်ကို နားထောင်ပြီး အဓိပ္ပာယ်မှန်ကို ရွေးပါ။'
              : 'အောက်ပါ ပါဠိစကားလုံး၏ အဓိပ္ပာယ်မှန်ကို ရွေးပါ။',
          promptEn: listenMode
              ? 'Listen carefully and choose the matching meaning.'
              : 'Pick the correct meaning for this Pāḷi word.',
          highlightMm: listenMode ? null : word.paliMm,
          highlightEn: listenMode ? null : word.paliRoman,
          speakRoman: word.paliRoman,
          optionsMm: choices.map((c) => c.translateMm).toList(),
          optionsEn: choices.map((c) => c.translateEn).toList(),
          correctIndex: correctIdx,
          explainMm: '${word.paliMm} = ${word.translateMm}',
          explainEn: '${word.paliRoman} = ${word.translateEn}',
        ),
      );
    }
    return items;
  }

  static List<GameMcqItem> _buildFillBlankFromSentences({
    required List<_SentenceEntry> slice,
    required List<String> distractorsMm,
    required List<String> distractorsRoman,
    required Random rng,
  }) {
    final items = <GameMcqItem>[];
    for (final s in slice) {
      final tokensMm = s.paliMm.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
      final tokensRoman = s.paliRoman.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
      if (tokensMm.length < 3 || tokensMm.length != tokensRoman.length) {
        continue;
      }
      // Pick an interior/final content word to blank out
      final blankIdx = 1 + rng.nextInt(tokensMm.length - 1);
      final answerMm = _stripPunctuation(tokensMm[blankIdx]);
      final answerRoman = _stripPunctuation(tokensRoman[blankIdx]);

      String maskTokenPreservingPunct(String token) {
        final match = RegExp(
          r'^([“"\(]*)([^.,;!?“”"()။၊—–]+)([.,;!?“”"()။၊—–]*)$',
        ).firstMatch(token);
        if (match == null) return '______';
        return '${match.group(1)}______${match.group(3)}';
      }

      final maskedMm = [
        for (var i = 0; i < tokensMm.length; i++)
          i == blankIdx ? maskTokenPreservingPunct(tokensMm[i]) : tokensMm[i],
      ].join(' ');
      final maskedRoman = [
        for (var i = 0; i < tokensRoman.length; i++)
          i == blankIdx
              ? maskTokenPreservingPunct(tokensRoman[i])
              : tokensRoman[i],
      ].join(' ');

      final pairs = <(String, String)>[(answerMm, answerRoman)];
      final seen = <String>{answerRoman.toLowerCase()};
      final indices = List<int>.generate(distractorsRoman.length, (i) => i)
        ..shuffle(rng);
      for (final idx in indices) {
        if (pairs.length >= 4) break;
        final candRo = distractorsRoman[idx];
        final candMm = distractorsMm[idx];
        if (seen.add(candRo.toLowerCase())) {
          pairs.add((candMm, candRo));
        }
      }
      // Fallback distractors if pool was tiny
      const fallbackPairs = [
        ('ဓမ္မံ', 'dhammaṃ'),
        ('ဝိဟာရံ', 'vihāraṃ'),
        ('ဂစ္ဆတိ', 'gacchati'),
        ('သုခံ', 'sukhaṃ'),
      ];
      for (final fp in fallbackPairs) {
        if (pairs.length >= 4) break;
        if (seen.add(fp.$2.toLowerCase())) pairs.add(fp);
      }

      pairs.shuffle(rng);
      final correctIdx = pairs.indexWhere((p) => p.$2 == answerRoman);

      items.add(
        GameMcqItem(
          promptMm: 'ကွက်လပ်တွင် မှန်ကန်သော ပါဠိပုဒ်ကို ရွေးဖြည့်ပါ။\n“${s.translateMm}”',
          promptEn: 'Fill in the missing Pāḷi word.\n“${s.translateEn}”',
          highlightMm: maskedMm,
          highlightEn: maskedRoman,
          speakRoman: s.paliRoman,
          optionsMm: pairs.map((p) => p.$1).toList(),
          optionsEn: pairs.map((p) => p.$2).toList(),
          correctIndex: correctIdx,
          explainMm: '${s.paliMm}\n(${s.translateMm})',
          explainEn: '${s.paliRoman}\n(${s.translateEn})',
        ),
      );
    }
    return items;
  }

  static List<GameMcqItem> _buildNounCaseMcq({
    required List<NounParadigm> paradigms,
    required Random rng,
  }) {
    Set<String> splitForms(String raw) => raw
        .split('/')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toSet();

    final items = <GameMcqItem>[];
    for (final p in paradigms) {
      // Include ALL 8 cases and BOTH singular (ဧကဝုစ်) and plural (ဗဟုဝုစ်)
      // so learners must genuinely recognize both case and number.
      for (final row in p.rows) {
        for (final isPlural in const [false, true]) {
          final formMm = (isPlural ? row.plMm : row.sgMm)
              .split('/')
              .first
              .trim();
          final formRoman = (isPlural ? row.plRoman : row.sgRoman)
              .split('/')
              .first
              .trim();
          if (formMm.isEmpty || formRoman.isEmpty) continue;

          final numLabelMm = isPlural ? 'ဗဟုဝုစ်' : 'ဧကဝုစ်';
          final numLabelEn = isPlural ? 'pl.' : 'sg.';
          final target = (
            labelMm: '${row.nameMm} $numLabelMm',
            labelEn: '${row.nameEn} $numLabelEn',
          );

          // Exclude EVERY case+number whose declension form matches the asked
          // word (e.g., kaññāya matches Inst/Dat/Abl/Gen/Loc sg., phalaṃ matches
          // Nom/Acc sg., phalassa matches Dat/Gen sg., kaññā matches Nom/Acc/Voc pl.)
          // so EXACTLY ONE option is grammatically correct.
          final candidates = <({String labelMm, String labelEn})>[];
          for (final other in p.rows) {
            final sgMmForms = splitForms(other.sgMm);
            final sgRoForms = splitForms(other.sgRoman);
            if (!sgMmForms.contains(formMm) && !sgRoForms.contains(formRoman)) {
              final cand = (
                labelMm: '${other.nameMm} ဧကဝုစ်',
                labelEn: '${other.nameEn} sg.',
              );
              if (cand.labelMm != target.labelMm) candidates.add(cand);
            }
            final plMmForms = splitForms(other.plMm);
            final plRoForms = splitForms(other.plRoman);
            if (!plMmForms.contains(formMm) && !plRoForms.contains(formRoman)) {
              final cand = (
                labelMm: '${other.nameMm} ဗဟုဝုစ်',
                labelEn: '${other.nameEn} pl.',
              );
              if (cand.labelMm != target.labelMm) candidates.add(cand);
            }
          }
          if (candidates.length < 3) continue;
          candidates.shuffle(rng);
          final choices = [target, ...candidates.take(3)]..shuffle(rng);
          final correctIdx = choices.indexOf(target);
          items.add(
            GameMcqItem(
              promptMm: '${p.chipLabelMm} (${p.karantaMm}) ၏ အောက်ပါရုပ်သည် မည်သည့်ဝိဘတ်နည်း?',
              promptEn: 'Which case is this form of ${p.chipLabelEn}?',
              highlightMm: formMm,
              highlightEn: formRoman,
              speakRoman: formRoman,
              optionsMm: choices.map((c) => c.labelMm).toList(),
              optionsEn: choices.map((c) => c.labelEn).toList(),
              correctIndex: correctIdx,
              explainMm: '$formMm = ${target.labelMm} (${row.meaningMm})',
              explainEn: '$formRoman = ${target.labelEn} (${row.meaningEn})',
            ),
          );
        }
      }
    }
    items.shuffle(rng);
    return items;
  }

  static List<GameMcqItem> _buildVerbGroupMcq({required Random rng}) {
    final items = <GameMcqItem>[];
    for (final g in kVerbGroupParadigms) {
      for (final ex in g.examples.take(2)) {
        final others = kVerbGroupParadigms.where((o) => o.id != g.id).toList()
          ..shuffle(rng);
        final choices = [g, ...others.take(3)]..shuffle(rng);
        final correctIdx = choices.indexOf(g);
        items.add(
          GameMcqItem(
            promptMm: 'အောက်ပါ အာချာတ်ကြိယာသည် မည်သည့်ဓာတ်ဂိုဏ်းဝင် ဖြစ်သနည်း?',
            promptEn: 'Which conjugation group does this Pāḷi verb belong to?',
            highlightMm: '${ex.paliMm} (${ex.meaningMm})',
            highlightEn: '${ex.paliRoman} (${ex.meaningEn})',
            speakRoman: ex.paliRoman,
            optionsMm: choices.map((c) => '${c.nameMm} (${c.signMm})').toList(),
            optionsEn: choices.map((c) => '${c.nameEn} (${c.signEn})').toList(),
            correctIndex: correctIdx,
            explainMm: '${ex.paliMm} သည် ${g.nameMm} (${g.signMm}) ဖြစ်သည်။',
            explainEn: '${ex.paliRoman} belongs to ${g.nameEn} (${g.signEn}).',
          ),
        );
      }
    }
    items.shuffle(rng);
    return items;
  }

  static List<T> _circularSlice<T>(List<T> source, int start, int count) {
    if (source.isEmpty) return const [];
    final out = <T>[];
    for (var i = 0; i < count && i < source.length; i++) {
      out.add(source[(start + i) % source.length]);
    }
    return out;
  }

  static String _stripPunctuation(String raw) {
    return raw.replaceAll(RegExp(r'[.,;!?“”"()။၊—–]'), '').trim();
  }
}
