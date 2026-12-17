import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../app_data.dart';
import '../services/pali_chat_service.dart';
import '../services/tts_service.dart';

class _GameMeta {
  final String id;
  final int tier; // 0 = Beginner, 1 = Intermediate, 2 = Advanced
  final String titleMm;
  final String titleEn;
  final String subtitleMm;
  final String subtitleEn;
  final IconData icon;
  final Color color;

  const _GameMeta({
    required this.id,
    required this.tier,
    required this.titleMm,
    required this.titleEn,
    required this.subtitleMm,
    required this.subtitleEn,
    required this.icon,
    required this.color,
  });
}

const List<_GameMeta> _kArenaGames = [
  // Tier 0: Beginner
  _GameMeta(
    id: 'beg_match',
    tier: 0,
    titleMm: 'စကားလုံးတွဲကစားနည်း',
    titleEn: 'Word Match',
    subtitleMm: 'ပါဠိစကားလုံးနှင့် အဓိပ္ပာယ် ၅ တွဲကို အမြန်တွဲပါ',
    subtitleEn: 'Match 5 Pāḷi words with their meanings',
    icon: Icons.grid_view_rounded,
    color: Color(0xFF2E7D32),
  ),
  _GameMeta(
    id: 'beg_listen',
    tier: 0,
    titleMm: 'အသံနားထောင်ပြီး ရွေးမယ်',
    titleEn: 'Listen & Pick',
    subtitleMm: 'ပါဠိအသံထွက်ကို နားထောင်ပြီး အဓိပ္ပာယ်မှန် ရွေးပါ',
    subtitleEn: 'Listen to Pāḷi audio and pick the right meaning',
    icon: Icons.volume_up_rounded,
    color: Color(0xFF00838F),
  ),
  _GameMeta(
    id: 'beg_sprint',
    tier: 0,
    titleMm: 'အခြေခံ အမြန်ဖြေ',
    titleEn: 'Vocab Sprint',
    subtitleMm: 'အခြေခံဝေါဟာရ ၈ ခုကို အသက် ၃ ခုဖြင့် ဖြေပါ',
    subtitleEn: '8 rapid-fire vocabulary questions with 3 hearts',
    icon: Icons.bolt_rounded,
    color: Color(0xFF1565C0),
  ),
  // Tier 1: Intermediate
  _GameMeta(
    id: 'int_sentence',
    tier: 1,
    titleMm: 'ဝါကျစီကစားနည်း',
    titleEn: 'Sentence Builder',
    subtitleMm: 'ရောထွေးထားသော ပါဠိပုဒ်များကို ဝါကျမှန်အောင် စီပါ',
    subtitleEn: 'Arrange scrambled Pāḷi words into a proper sentence',
    icon: Icons.sort_by_alpha_rounded,
    color: Color(0xFFEF6C00),
  ),
  _GameMeta(
    id: 'int_blank',
    tier: 1,
    titleMm: 'ကွက်လပ်ဖြည့် သဒ္ဒါ',
    titleEn: 'Fill the Blank',
    subtitleMm: 'ဝါကျထဲ ပျောက်နေသော ဝိဘတ် / ကြိယာမှန်ကို ရွေးဖြည့်ပါ',
    subtitleEn: 'Complete sentences with the correct case or verb form',
    icon: Icons.edit_note_rounded,
    color: Color(0xFFD84315),
  ),
  _GameMeta(
    id: 'int_tense',
    tier: 1,
    titleMm: 'ဝိဘတ်နှင့် ကာလ ခွဲခြား',
    titleEn: 'Case & Tense Spotter',
    subtitleMm: 'ပစ္စုပ္ပန် / အတိတ် / အနာဂတ်နှင့် ဝိဘတ် ၇ သွယ် ခွဲခြားပါ',
    subtitleEn: 'Identify grammatical cases and verb tenses accurately',
    icon: Icons.school_rounded,
    color: Color(0xFF6A1B9A),
  ),
  // Tier 2: Advanced
  _GameMeta(
    id: 'adv_error',
    tier: 2,
    titleMm: 'ဝါကျအမှားရှာဂိမ်း',
    titleEn: 'Error Hunter',
    subtitleMm: 'ပါဠိဝါကျထဲမှ သဒ္ဒါအမှားကို ရှာဖွေပြင်ဆင်ပါ',
    subtitleEn: 'Spot and fix grammatical errors in Pāḷi sentences',
    icon: Icons.bug_report_rounded,
    color: Color(0xFFC62828),
  ),
  _GameMeta(
    id: 'adv_gatha',
    tier: 2,
    titleMm: 'ဂါထာတို ဝါကျဆက်',
    titleEn: 'Gāthā Puzzle',
    subtitleMm: 'ဓမ္မပဒနှင့် သုဘာသိတဂါထာများကို အစီအစဉ်မှန်အောင် ဆက်ပါ',
    subtitleEn: 'Reconstruct classic Dhammapada verses in order',
    icon: Icons.auto_stories_rounded,
    color: Color(0xFF880E4F),
  ),
  _GameMeta(
    id: 'adv_grammar',
    tier: 2,
    titleMm: 'သဒ္ဒါအဆင့်မြင့် စိန်ခေါ်မှု',
    titleEn: 'Grammar Master',
    subtitleMm: 'ကမ္မဝါစက၊ သတိသတ္တမီ၊ သမာသ်နှင့် တဒ္ဓိတ် စိန်ခေါ်မှု',
    subtitleEn: 'Master passive voice, locative absolute & compounds',
    icon: Icons.workspace_premium_rounded,
    color: Color(0xFF4A148C),
  ),
];

class _McqItem {
  final String promptMm;
  final String promptEn;
  final String highlightMm;
  final String highlightEn;
  final List<String> optionsMm;
  final List<String> optionsEn;
  final int correctIndex;
  final String explainMm;
  final String explainEn;
  final String? speakRoman;

  const _McqItem({
    required this.promptMm,
    required this.promptEn,
    required this.highlightMm,
    required this.highlightEn,
    required this.optionsMm,
    required this.optionsEn,
    required this.correctIndex,
    required this.explainMm,
    required this.explainEn,
    this.speakRoman,
  });
}

class _OrderPuzzleItem {
  final String meaningMm;
  final String meaningEn;
  final List<String> wordsMm;
  final List<String> wordsRoman;
  final String explainMm;
  final String explainEn;

  const _OrderPuzzleItem({
    required this.meaningMm,
    required this.meaningEn,
    required this.wordsMm,
    required this.wordsRoman,
    required this.explainMm,
    required this.explainEn,
  });
}

// ── Curated Intermediate & Advanced Game Content ──────────────────────────────

const List<_OrderPuzzleItem> _kSentencePuzzles = [
  _OrderPuzzleItem(
    meaningMm: 'ကျွန်ုပ်သည် ကျောင်းသို့ သွားနေပါသည်။',
    meaningEn: 'I am going to the monastery.',
    wordsMm: ['အဟံ', 'ဝိဟာရံ', 'ဂစ္ဆာမိ။'],
    wordsRoman: ['Ahaṃ', 'vihāraṃ', 'gacchāmi.'],
    explainMm: 'ပါဠိဝါကျအစီအစဉ်: ကတ္တား (အဟံ) + ကံ (ဝိဟာရံ) + ကြိယာ (ဂစ္ဆာမိ)။',
    explainEn: 'Standard Pāḷi SOV order: Subject (Ahaṃ) + Object (vihāraṃ) + Verb (gacchāmi).',
  ),
  _OrderPuzzleItem(
    meaningMm: 'သာမဏေသည် ပါဠိစာအုပ်ကို ဖတ်နေ၏။',
    meaningEn: 'The novice is reading a Pāḷi book.',
    wordsMm: ['သာမဏေရော', 'ပါဠိပေါတ္ထကံ', 'ပဌတိ။'],
    wordsRoman: ['Sāmaṇero', 'Pāḷipotthakaṃ', 'paṭhati.'],
    explainMm: 'သာမဏေရော (ကတ္တား) + ပါဠိပေါတ္ထကံ (ကံ) + ပဌတိ (ကြိယာ)။',
    explainEn: 'Sāmaṇero (subject) + Pāḷipotthakaṃ (object) + paṭhati (reads).',
  ),
  _OrderPuzzleItem(
    meaningMm: 'ဥပါသကာသည် ဘုရားရှင်အား ပန်းကို လှူဒါန်း၏။',
    meaningEn: 'The lay devotee offers a flower to the Buddha.',
    wordsMm: ['ဥပါသကော', 'ဗုဒ္ဓဿ', 'ပုပ္ဖံ', 'ပူဇေတိ။'],
    wordsRoman: ['Upāsako', 'Buddhassa', 'pupphaṃ', 'pūjeti.'],
    explainMm: 'ဗုဒ္ဓဿ = ဘုရားရှင်အား (စတုတ္ထီ)၊ ပုပ္ဖံ = ပန်းကို (ဒုတိယာ)။',
    explainEn: 'Buddhassa (dative: to the Buddha) + pupphaṃ (flower) + pūjeti (offers).',
  ),
  _OrderPuzzleItem(
    meaningMm: 'ရဟန်းတော်များသည် ကျောင်း၌ တရားဟောတော်မူကြ၏။',
    meaningEn: 'The monks teach the Dhamma in the monastery.',
    wordsMm: ['ဘိက္ခဝေါ', 'ဝိဟာရေ', 'ဓမ္မံ', 'ဒေသေန္တိ။'],
    wordsRoman: ['Bhikkhavo', 'vihāre', 'dhammaṃ', 'desenti.'],
    explainMm: 'ဘိက္ခဝေါ (ဗဟုဝုစ်) နှင့် တွဲသုံးသောကြိယာမှာ “ဒေသေန္တိ” ဖြစ်သည်။',
    explainEn: 'Plural subject Bhikkhavo agrees with plural verb desenti.',
  ),
  _OrderPuzzleItem(
    meaningMm: 'တပည့်သည် ဆရာထံမှ ပါဠိဘာသာကို သင်ယူ၏။',
    meaningEn: 'The student learns Pāḷi from the teacher.',
    wordsMm: ['သိဿော', 'အာစရိယမှာ', 'ပါဠိဘာသံ', 'သိက္ခတိ။'],
    wordsRoman: ['Sisso', 'ācariyamhā', 'Pāḷibhāsaṃ', 'sikkhati.'],
    explainMm: 'အာစရိယမှာ = ဆရာထံမှ (ပဉ္စမီ အပါဒါန်ဝိဘတ်)။',
    explainEn: 'ācariyamhā = from the teacher (Ablative case).',
  ),
  _OrderPuzzleItem(
    meaningMm: 'သူသည် တရားနာပြီး၍ အိမ်သို့ ပြန်သွား၏။',
    meaningEn: 'Having heard the Dhamma, he went home.',
    wordsMm: ['သော', 'ဓမ္မံ', 'သုတွာ', 'ဃရံ', 'အဂမာသိ။'],
    wordsRoman: ['So', 'dhammaṃ', 'sutvā', 'gharaṃ', 'agamāsi.'],
    explainMm: 'သုတွာ = ကြားနာပြီး၍ (ပုဗ္ဗကာလ)၊ အဂမာသိ = သွားခဲ့၏ (အတိတ်)။',
    explainEn: 'sutvā (having heard) precedes the past finite verb agamāsi (went).',
  ),
];

const List<_McqItem> _kFillBlankItems = [
  _McqItem(
    promptMm: 'ကွက်လပ်တွင် မှန်ကန်သော သတ္တမီဝိဘတ် (၌/တွင်) ပုဒ်ကို ရွေးပါ။',
    promptEn: 'Fill in the blank with the correct Locative (in/at) form.',
    highlightMm: 'အဟံ _____ ဓမ္မံ သုဏာမိ။',
    highlightEn: 'Ahaṃ _____ dhammaṃ suṇāmi.',
    optionsMm: ['ဝိဟာရော', 'ဝိဟာရေ', 'ဝိဟာရေန', 'ဝိဟာရဿ'],
    optionsEn: ['vihāro', 'vihāre', 'vihārena', 'vihārassa'],
    correctIndex: 1,
    explainMm: 'ဝိဟာရေ = ကျောင်း၌ (သတ္တမီဝိဘတ် ဧကဝုစ်)။',
    explainEn: 'vihāre = in the monastery (Locative singular).',
  ),
  _McqItem(
    promptMm: 'ကွက်လပ်တွင် “ငါ” (အဟံ) နှင့် ကိုက်ညီသော ကြိယာပုဒ်ကို ရွေးပါ။',
    promptEn: 'Choose the verb ending that agrees with "Ahaṃ" (I).',
    highlightMm: 'အဟံ ပါဠိဘာသံ _____။',
    highlightEn: 'Ahaṃ Pāḷibhāsaṃ _____.',
    optionsMm: ['သိက္ခတိ', 'သိက္ခသိ', 'သိက္ခာမိ', 'သိက္ခန္တိ'],
    optionsEn: ['sikkhati', 'sikkhasi', 'sikkhāmi', 'sikkhanti'],
    correctIndex: 2,
    explainMm: 'အဟံ (ဥတ္တမပုရိသ် ဧကဝုစ်) နှင့် “-မိ” ဆုံးသော “သိက္ခာမိ” တွဲရသည်။',
    explainEn: '1st person singular Ahaṃ takes the -mi ending: sikkhāmi.',
  ),
  _McqItem(
    promptMm: '“လက်ဖြင့်” ဟူသော တတိယာဝိဘတ်ပုဒ်မှန်ကို ဖြည့်ပါ။',
    promptEn: 'Fill in the Instrumental ("with the hand") form.',
    highlightMm: 'သော _____ ဒါနံ ဒေတိ။',
    highlightEn: 'So _____ dānaṃ deti.',
    optionsMm: ['ဟတ္ထေန', 'ဟတ္ထံ', 'ဟတ္ထဿ', 'ဟတ္ထေ'],
    optionsEn: ['hatthena', 'hatthaṃ', 'hatthassa', 'hatthe'],
    correctIndex: 0,
    explainMm: 'ဟတ္ထေန = လက်ဖြင့် (တတိယာဝိဘတ် ကရိုဏ်းအနက်)။',
    explainEn: 'hatthena = with the hand (Instrumental singular).',
  ),
  _McqItem(
    promptMm: '“မြို့မှ” ဟူသော ပဉ္စမီဝိဘတ်ပုဒ်မှန်ကို ဖြည့်ပါ။',
    promptEn: 'Fill in the Ablative ("from the city") form.',
    highlightMm: 'ပုရိသော _____ အာဂစ္ဆတိ။',
    highlightEn: 'Puriso _____ āgacchati.',
    optionsMm: ['နဂရံ', 'နဂရေ', 'နဂရမှာ', 'နဂရဿ'],
    optionsEn: ['nagaraṃ', 'nagare', 'nagaramhā', 'nagarassa'],
    correctIndex: 2,
    explainMm: 'နဂရမှာ = မြို့မှ (ပဉ္စမီ အပါဒါန်ဝိဘတ်)။',
    explainEn: 'nagaramhā = from the city (Ablative singular).',
  ),
  _McqItem(
    promptMm: '“မနက်ဖြန်” (သုဝေ) နှင့် ကိုက်ညီသော အနာဂတ်ကြိယာကို ဖြည့်ပါ။',
    promptEn: 'Fill in the Future Tense verb matching "Suve" (tomorrow).',
    highlightMm: 'သုဝေ မယံ ဝိဟာရံ _____။',
    highlightEn: 'Suve mayaṃ vihāraṃ _____.',
    optionsMm: ['ဂစ္ဆာမ', 'ဂမိဿာမ', 'အဂမိမှာ', 'ဂစ္ဆန္တိ'],
    optionsEn: ['gacchāma', 'gamissāma', 'agamimhā', 'gacchanti'],
    correctIndex: 1,
    explainMm: 'မယံ (ငါတို့) + အနာဂတ်ကာလ = ဂမိဿာမ (သွားကြကုန်အံ့)။',
    explainEn: 'Mayaṃ (we) + future tense = gamissāma (we will go).',
  ),
  _McqItem(
    promptMm: '“သင်တို့” (တုမှေ) နှင့် ကိုက်ညီသော ကြိယာပုဒ်မှန်ကို ဖြည့်ပါ။',
    promptEn: 'Fill in the verb form matching "Tumhe" (you all).',
    highlightMm: 'တုမှေ ဓမ္မံ _____။',
    highlightEn: 'Tumhe dhammaṃ _____.',
    optionsMm: ['သုဏာတိ', 'သုဏာသိ', 'သုဏာထ', 'သုဏာမ'],
    optionsEn: ['suṇāti', 'suṇāsi', 'suṇātha', 'suṇāma'],
    correctIndex: 2,
    explainMm: 'တုမှေ (မဇ္ဈိမပုရိသ် ဗဟုဝုစ်) နှင့် “-ထ” ဆုံးသော “သုဏာထ” တွဲရသည်။',
    explainEn: '2nd person plural Tumhe takes the -tha ending: suṇātha.',
  ),
];

const List<_McqItem> _kCaseTenseItems = [
  _McqItem(
    promptMm: '“အဂမာသိ” သည် မည်သည့်ကာလ (Tense) ဖြစ်သနည်း?',
    promptEn: 'Which tense is the verb "agamāsi"?',
    highlightMm: 'သော ဝိဟာရံ အဂမာသိ။',
    highlightEn: 'So vihāraṃ agamāsi.',
    optionsMm: [
      'ပစ္စုပ္ပန်ကာလ (Present)',
      'အတိတ်ကာလ (Past / Aorist)',
      'အနာဂတ်ကာလ (Future)',
      'အာဏာပေး (Imperative)',
    ],
    optionsEn: [
      'Present Tense',
      'Past / Aorist Tense',
      'Future Tense',
      'Imperative Mood',
    ],
    correctIndex: 1,
    explainMm: 'အဂမာသိ = သွားခဲ့ပြီ (အဇ္ဇတနီ အတိတ်ကာလ)။',
    explainEn: 'agamāsi = went (Aorist / Past tense).',
  ),
  _McqItem(
    promptMm: '“ဗုဒ္ဓဿ” သည် မည်သည့်ဝိဘတ် ဖြစ်သနည်း?',
    promptEn: 'Which case is "Buddhassa"?',
    highlightMm: 'နမော တဿ ဘဂဝတော... ဗုဒ္ဓဿ',
    highlightEn: 'Namo tassa Bhagavato... Buddhassa',
    optionsMm: [
      'ပထမာဝိဘတ်',
      'ဒုတိယာဝိဘတ်',
      'စတုတ္ထီ / ဆဋ္ဌီဝိဘတ်',
      'သတ္တမီဝိဘတ်',
    ],
    optionsEn: [
      'Nominative',
      'Accusative',
      'Dative / Genitive',
      'Locative',
    ],
    correctIndex: 2,
    explainMm: '“-ဿ” ဝိဘတ်သည် စတုတ္ထီ (အား) နှင့် ဆဋ္ဌီ (၏) ဧကဝုစ်ဖြစ်သည်။',
    explainEn: '-ssa marks Dative (to/for) and Genitive (of) singular.',
  ),
  _McqItem(
    promptMm: '“ဘဝတု” (ဖြစ်ပါစေ) သည် မည်သည့် ဝိဘတ်/မုဒ် ဖြစ်သနည်း?',
    promptEn: 'Which verbal mood is "bhavatu" (may it be)?',
    highlightMm: 'သဗ္ဗမင်္ဂလံ ဘဝတု။',
    highlightEn: 'Sabbamaṅgalaṃ bhavatu.',
    optionsMm: [
      'ပဉ္စမီ (အာသီသ/တောင်းဆု)',
      'အတိတ်ကာလ (Past)',
      'အနာဂတ်ကာလ (Future)',
      'ကမ္မဝါစက (Passive)',
    ],
    optionsEn: [
      'Imperative / Benediction',
      'Past Tense',
      'Future Tense',
      'Passive Voice',
    ],
    correctIndex: 0,
    explainMm: '“-တု” သည် ပဉ္စမီဝိဘတ် (တောင်းဆု/အမိန့်) ဖြစ်သည်။',
    explainEn: '-tu is the 3rd person singular Imperative / Benediction ending.',
  ),
  _McqItem(
    promptMm: '“ဘိက္ခူနံ” သည် မည်သည့်ဝုစ်နှင့် ဝိဘတ် ဖြစ်သနည်း?',
    promptEn: 'What case and number is "bhikkhūnaṃ"?',
    highlightMm: 'ဥပါသကော ဘိက္ခူနံ ဒါနံ ဒေတိ။',
    highlightEn: 'Upāsako bhikkhūnaṃ dānaṃ deti.',
    optionsMm: [
      'ပထမာ ဧကဝုစ်',
      'စတုတ္ထီ / ဆဋ္ဌီ ဗဟုဝုစ်',
      'တတိယာ ဗဟုဝုစ်',
      'သတ္တမီ ဗဟုဝုစ်',
    ],
    optionsEn: [
      'Nominative Singular',
      'Dative / Genitive Plural',
      'Instrumental Plural',
      'Locative Plural',
    ],
    correctIndex: 1,
    explainMm: '“-နံ” သည် စတုတ္ထီ/ဆဋ္ဌီ ဗဟုဝုစ် (ရဟန်းတော်တို့အား / တို့၏) ဖြစ်သည်။',
    explainEn: '-naṃ is the Dative/Genitive plural ending ("to/of the monks").',
  ),
  _McqItem(
    promptMm: '“ဂန္တုံ” (သွားခြင်းငှာ) သည် မည်သည့် ပုဒ်အမျိုးအစားနည်း?',
    promptEn: 'What verbal form is "gantuṃ" (in order to go)?',
    highlightMm: 'အဟံ ဝိဟာရံ ဂန္တုံ ဣစ္ဆာမိ။',
    highlightEn: 'Ahaṃ vihāraṃ gantuṃ icchāmi.',
    optionsMm: [
      'တုမတ္ထကြိယာ (Infinitive)',
      'ပုဗ္ဗကာလကြိယာ (Gerund)',
      'အတိတ်ကြိယာ (Past)',
      'ပစ္စုပ္ပန်ကြိယာ (Present)',
    ],
    optionsEn: [
      'Infinitive (-tuṃ)',
      'Gerund / Absolutive (-tvā)',
      'Past Verb',
      'Present Verb',
    ],
    correctIndex: 0,
    explainMm: '“-တုံ” ဆုံးသောပုဒ်သည် တုမတ္ထ (Infinitive — ခြင်းငှာ / ရန်) ဖြစ်သည်။',
    explainEn: '-tuṃ forms the Infinitive ("to go / in order to go").',
  ),
  _McqItem(
    promptMm: '“ရုက္ခေသု” သည် မည်သည့်ဝိဘတ် ဖြစ်သနည်း?',
    promptEn: 'Which case and number is "rukkhesu"?',
    highlightMm: 'သကုဏာ ရုက္ခေသု နိသီဒန္တိ။',
    highlightEn: 'Sakuṇā rukkhesu nisīdanti.',
    optionsMm: [
      'သတ္တမီ ဗဟုဝုစ် (သစ်ပင်တို့၌)',
      'တတိယာ ဗဟုဝုစ် (သစ်ပင်တို့ဖြင့်)',
      'ပဉ္စမီ ဧကဝုစ် (သစ်ပင်မှ)',
      'ဒုတိယာ ဗဟုဝုစ် (သစ်ပင်တို့ကို)',
    ],
    optionsEn: [
      'Locative Plural (in the trees)',
      'Instrumental Plural (by the trees)',
      'Ablative Singular (from the tree)',
      'Accusative Plural (trees)',
    ],
    correctIndex: 0,
    explainMm: '“-သု” သည် သတ္တမီ ဗဟုဝုစ် (တို့၌ / တို့တွင်) ဖြစ်သည်။',
    explainEn: '-su is the Locative plural ending ("in/on the trees").',
  ),
];

const List<_McqItem> _kErrorHunterItems = [
  _McqItem(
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
    explainMm: 'ကတ္တား “ပုရိသာ” သည် ဗဟုဝုစ်ဖြစ်သဖြင့် ကြိယာလည်း “ဂစ္ဆန္တိ” ဖြစ်ရမည်။',
    explainEn: 'Plural subject Purisā requires the plural verb gacchanti.',
  ),
  _McqItem(
    promptMm: 'အောက်ပါဝါကျရှိ သဒ္ဒါအမှားကို ပြင်ဆင်ပါ။',
    promptEn: 'Fix the grammatical agreement error in this sentence.',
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
    explainMm: '“အဟံ” (ငါ) နှင့် တွဲသုံးရမည့် ကြိယာမှာ “သုဏာမိ” ဖြစ်သည်။',
    explainEn: '1st person singular Ahaṃ requires suṇāmi (not 3rd person suṇāti).',
  ),
  _McqItem(
    promptMm: 'ကမ္မဝါစက (Passive) ဝါကျရှိ ကတ္တားဝိဘတ်အမှားကို ပြင်ပါ။',
    promptEn: 'Fix the agent case error in this Passive Voice sentence.',
    highlightMm: 'ဗုဒ္ဓေါ ဓမ္မော ဒေသိယတိ။',
    highlightEn: 'Buddho dhammo desiyati.',
    optionsMm: [
      'ဗုဒ္ဓေါ → ဗုဒ္ဓေန (တတိယာ ကတ္တား)',
      'ဓမ္မော → ဓမ္မံ',
      'ဒေသိယတိ → ဒေသေန္တိ',
      'ဗုဒ္ဓေါ → ဗုဒ္ဓဿ',
    ],
    optionsEn: [
      'Buddho → Buddhena (Instrumental agent)',
      'dhammo → dhammaṃ',
      'desiyati → desenti',
      'Buddho → Buddhassa',
    ],
    correctIndex: 0,
    explainMm: 'ကမ္မဝါစကဝါကျတွင် ဟောသူ (ကတ္တား) သည် တတိယာဝိဘတ် “ဗုဒ္ဓေန” ဖြစ်ရမည်။',
    explainEn: 'In Passive voice, the agent must be Instrumental: Buddhena.',
  ),
  _McqItem(
    promptMm: 'နာမဝိသေသန လိင်/ဝိဘတ် ညီညွတ်မှုအမှားကို ပြင်ပါ။',
    promptEn: 'Fix the adjective-noun agreement error.',
    highlightMm: 'သုန္ဒရော ကညာ ဝိဟာရံ ဂစ္ဆတိ။',
    highlightEn: 'Sundaro kaññā vihāraṃ gacchati.',
    optionsMm: [
      'သုန္ဒရော → သုန္ဒရာ / သုန္ဒရီ (ဣတ္ထိလိင်)',
      'ကညာ → ကညော',
      'ဝိဟာရံ → ဝိဟာရေ',
      'ဂစ္ဆတိ → ဂစ္ဆာမိ',
    ],
    optionsEn: [
      'Sundaro → Sundarā / Sundarī (feminine)',
      'kaññā → kañño',
      'vihāraṃ → vihāre',
      'gacchati → gacchāmi',
    ],
    correctIndex: 0,
    explainMm: '“ကညာ” သည် ဣတ္ထိလိင်ဖြစ်သဖြင့် ဝိသေသနလည်း “သုန္ဒရာ / သုန္ဒရီ” ဖြစ်ရမည်။',
    explainEn: 'Feminine noun kaññā requires a feminine adjective: Sundarā / Sundarī.',
  ),
  _McqItem(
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
      'ahaṃ → so',
    ],
    correctIndex: 0,
    explainMm: '“ဟိယျော” (မနေ့က) သည် အတိတ်ဖြစ်သဖြင့် “အဂမာသိံ” (သွားခဲ့၏) သုံးရမည်။',
    explainEn: 'Hiyyo (yesterday) requires past tense agamāsiṃ instead of future gamissāmi.',
  ),
  _McqItem(
    promptMm: '“သဒ္ဓိံ” (နှင့်အတူ) နှင့် တွဲသုံးရမည့် ဝိဘတ်အမှားကို ပြင်ပါ။',
    promptEn: 'Fix the case governed by "saddhiṃ" (together with).',
    highlightMm: 'သိဿော အာစရိယံ သဒ္ဓိံ ဂစ္ဆတိ။',
    highlightEn: 'Sisso ācariyaṃ saddhiṃ gacchati.',
    optionsMm: [
      'အာစရိယံ → အာစရိယေန (တတိယာဝိဘတ်)',
      'သိဿော → သိဿံ',
      'ဂစ္ဆတိ → ဂစ္ဆန္တိ',
      'သဒ္ဓိံ → ဝိနာ',
    ],
    optionsEn: [
      'ācariyaṃ → ācariyena (Instrumental)',
      'Sisso → Sissaṃ',
      'gacchati → gacchanti',
      'saddhiṃ → vinā',
    ],
    correctIndex: 0,
    explainMm: '“သဒ္ဓိံ” (နှင့်အတူ) သည် တတိယာဝိဘတ် “အာစရိယေန” နှင့်သာ တွဲသုံးရသည်။',
    explainEn: 'The indeclinable saddhiṃ ("with") governs the Instrumental case: ācariyena.',
  ),
];

const List<_OrderPuzzleItem> _kGathaPuzzles = [
  _OrderPuzzleItem(
    meaningMm: 'စိတ်သည်သာ တရားအားလုံးတို့၏ ရှေ့သွား၊ အကြီးအမှူးဖြစ်၍ စိတ်ဖြင့်ပြီးကုန်၏။',
    meaningEn: 'Mind is the forerunner of all states; mind is chief, and they are mind-made.',
    wordsMm: ['မနောပုဗ္ဗင်္ဂမာ ဓမ္မာ၊', 'မနောသေဋ္ဌာ', 'မနောမယာ။'],
    wordsRoman: ['Manopubbaṅgamā dhammā,', 'manoseṭṭhā', 'manomayā.'],
    explainMm: 'ဓမ္မပဒ ဂါထာ (၁) — ယမကဝဂ်။',
    explainEn: 'Dhammapada Verse 1 (Yamakavagga).',
  ),
  _OrderPuzzleItem(
    meaningMm: 'မကောင်းမှုဟူသမျှ ရှောင်ကြဉ်ရာ၏၊ ကုသိုလ်ကို ပြည့်စုံစေရာ၏၊ မိမိစိတ်ကို ဖြူစင်စေရာ၏။',
    meaningEn: 'To avoid all evil, to cultivate good, and to purify one’s mind.',
    wordsMm: ['သဗ္ဗပါပဿ အကရဏံ၊', 'ကုသလဿ ဥပသမ္ပဒါ၊', 'သစိတ္တပရိယောဒပနံ။'],
    wordsRoman: ['Sabbapāpassa akaraṇaṃ,', 'kusalassa upasampadā,', 'sacittapariyodapanaṃ.'],
    explainMm: 'ဓမ္မပဒ ဂါထာ (၁၈၃) — ဩဝါဒပါတိမောက်ဂါထာ။',
    explainEn: 'Dhammapada Verse 183 — Teaching of all Buddhas.',
  ),
  _OrderPuzzleItem(
    meaningMm: 'မမေ့မလျော့ခြင်းသည် အမြိုက်နိဗ္ဗာန်၏ လမ်းကြောင်းဖြစ်၍ မေ့လျော့ခြင်းသည် သေခြင်း၏ လမ်းကြောင်းဖြစ်၏။',
    meaningEn: 'Heedfulness is the path to the Deathless; heedlessness is the path to death.',
    wordsMm: ['အပ္ပမာဒေါ အမတပဒံ၊', 'ပမာဒေါ', 'မစ္စုနော ပဒံ။'],
    wordsRoman: ['Appamādo amatapadaṃ,', 'pamādo', 'maccuno padaṃ.'],
    explainMm: 'ဓမ္မပဒ ဂါထာ (၂၁) — အပ္ပမာဒဝဂ်။',
    explainEn: 'Dhammapada Verse 21 (Appamādavagga).',
  ),
  _OrderPuzzleItem(
    meaningMm: 'ရန်ကို ရန်တုံ့ပြန်ခြင်းဖြင့် ဤလောက၌ မငြိမ်းနိုင်၊ မေတ္တာဖြင့်သာ ငြိမ်းအေးနိုင်၏။',
    meaningEn: 'Hatred is never appeased by hatred in this world; by non-hatred alone is it appeased.',
    wordsMm: ['န ဟိ ဝေရေန ဝေရာနိ၊', 'သမ္မန္တီဓ ကုဒါစနံ၊', 'အဝေရေန စ သမ္မန္တိ။'],
    wordsRoman: ['Na hi verena verāni,', 'sammantīdha kudācanaṃ,', 'averena ca sammanti.'],
    explainMm: 'ဓမ္မပဒ ဂါထာ (၅) — ယမကဝဂ်။',
    explainEn: 'Dhammapada Verse 5 (Yamakavagga).',
  ),
  _OrderPuzzleItem(
    meaningMm: 'မိမိသည်သာ မိမိ၏ ကိုးကွယ်ရာ ဖြစ်၏၊ အခြားမည်သူသည် ကိုးကွယ်ရာ ဖြစ်နိုင်အံ့နည်း။',
    meaningEn: 'One truly is the protector of oneself; who else could the protector be?',
    wordsMm: ['အတ္တာ ဟိ အတ္တနော နာထော၊', 'ကော ဟိ နာထော', 'ပရော သိယာ။'],
    wordsRoman: ['Attā hi attano nātho,', 'ko hi nātho', 'paro siyā.'],
    explainMm: 'ဓမ္မပဒ ဂါထာ (၁၆၀) — အတ္တဝဂ်။',
    explainEn: 'Dhammapada Verse 160 (Attavagga).',
  ),
];

const List<_McqItem> _kAdvancedGrammarItems = [
  _McqItem(
    promptMm: '“ဗုဒ္ဓဝစနံ” (မြတ်စွာဘုရား၏ စကားတော်) သည် မည်သည့်သမာသ် ဖြစ်သနည်း?',
    promptEn: 'Which type of compound (Samāsa) is "Buddhavacanaṃ"?',
    highlightMm: 'ဗုဒ္ဓဿ ဝစနံ → ဗုဒ္ဓဝစနံ',
    highlightEn: 'Buddhassa vacanaṃ → Buddhavacanaṃ',
    optionsMm: [
      'ဆဋ္ဌီတပ္ပုရိသ်သမာသ်',
      'ဒွန္ဒသမာသ်',
      'ဒိဂုသမာသ်',
      'အဗျယီဘာဝသမာသ်',
    ],
    optionsEn: [
      'Genitive Tappurisa compound',
      'Dvanda compound',
      'Digu compound',
      'Avyayībhāva compound',
    ],
    correctIndex: 0,
    explainMm: 'ဗုဒ္ဓဿ (ဆဋ္ဌီဝိဘတ်) + ဝစနံ ပေါင်းထားသော ဆဋ္ဌီတပ္ပုရိသ်သမာသ်ဖြစ်သည်။',
    explainEn: 'A Genitive Tappurisa: "the word of the Buddha".',
  ),
  _McqItem(
    promptMm: '“ကာရေတိ” (ပြုစေ၏) သည် မည်သည့်ကြိယာအမျိုးအစား ဖြစ်သနည်း?',
    promptEn: 'What verbal category is "kāreti" (causes to do)?',
    highlightMm: 'အာစရိယော သိဿံ ကမ္မံ ကာရေတိ။',
    highlightEn: 'Ācariyo sissaṃ kammaṃ kāreti.',
    optionsMm: [
      'ဟေတုကတ္တား / ကာရိတ်ကြိယာ (Causative)',
      'ကမ္မဝါစက (Passive)',
      'အတိတ်ကြိယာ (Aorist)',
      'ပုဗ္ဗကာလကြိယာ (Gerund)',
    ],
    optionsEn: [
      'Causative Verb (Kārita)',
      'Passive Verb',
      'Aorist Past Verb',
      'Gerund',
    ],
    correctIndex: 0,
    explainMm: 'ကရ-ဓာတ် + ဏေ-ကာရိတ်ပစ္စည်း → ကာရေတိ (ပြုစေ၏)။',
    explainEn: 'kāreti is the Causative of karoti ("causes to do / makes build").',
  ),
  _McqItem(
    promptMm: '“မာတာပိတရော” (အမိနှင့် အဖတို့) သည် မည်သည့်သမာသ် ဖြစ်သနည်း?',
    promptEn: 'Which compound type is "mātāpitaro" (mother and father)?',
    highlightMm: 'မာတာ စ ပိတာ စ → မာတာပိတရော',
    highlightEn: 'mātā ca pitā ca → mātāpitaro',
    optionsMm: [
      'ဒွန္ဒသမာသ် (Copulative Compound)',
      'ကမ္မဓာရယသမာသ်',
      'ဗဟုဗ္ဗီဟိသမာသ်',
      'တပ္ပုရိသ်သမာသ်',
    ],
    optionsEn: [
      'Dvanda (Copulative) Compound',
      'Kammadhāraya Compound',
      'Bahubbīhi Compound',
      'Tappurisa Compound',
    ],
    correctIndex: 0,
    explainMm: '“စ” သဒ္ဒါဖြင့် အနက်တူညီမျှ ပေါင်းစပ်ထားသော ဒွန္ဒသမာသ်ဖြစ်သည်။',
    explainEn: 'Two coordinate nouns joined by "and" form a Dvanda compound.',
  ),
  _McqItem(
    promptMm: '“တိလောကံ” (လောကသုံးပါး) သည် မည်သည့်သမာသ် ဖြစ်သနည်း?',
    promptEn: 'Which compound type is "tilokaṃ" (the three worlds)?',
    highlightMm: 'တယော လောကာ → တိလောကံ',
    highlightEn: 'tayo lokā → tilokaṃ',
    optionsMm: [
      'ဒိဂုသမာသ် (Numerical Compound)',
      'ဒွန္ဒသမာသ်',
      'အဗျယီဘာဝသမာသ်',
      'တဒ္ဓိတ်ပုဒ်',
    ],
    optionsEn: [
      'Digu (Numerical) Compound',
      'Dvanda Compound',
      'Avyayībhāva Compound',
      'Taddhita Derivative',
    ],
    correctIndex: 0,
    explainMm: 'ရှေ့ပုဒ်၌ သင်္ချာပုဒ် (တိ = ၃) ပါသော ကမ္မဓာရယကို ဒိဂုသမာသ် ခေါ်သည်။',
    explainEn: 'A compound beginning with a numeral (ti = three) is a Digu compound.',
  ),
  _McqItem(
    promptMm: '“ပစိတဗ္ဗံ” (ချက်အပ်၏ / ချက်သင့်၏) သည် မည်သည့်ပစ္စည်းဆုံးပုဒ်နည်း?',
    promptEn: 'What grammatical form is "pacitabbaṃ" (should be cooked)?',
    highlightMm: 'ပစ + တဗ္ဗ → ပစိတဗ္ဗံ',
    highlightEn: 'paca + -tabba → pacitabbaṃ',
    optionsMm: [
      'ကိစ္စပစ္စည်း (Future Passive Participle)',
      'ပုဗ္ဗကာလကြိယာ',
      'တုမတ္ထကြိယာ',
      'အတိတ်ကိတ္တက',
    ],
    optionsEn: [
      'Future Passive Participle / Gerundive',
      'Absolutive / Gerund',
      'Infinitive',
      'Past Participle',
    ],
    correctIndex: 0,
    explainMm: '“-တဗ္ဗ” သည် “အပ်၏ / သင့်၏” အနက်ဟော ကိစ္စပစ္စည်း (Gerundive) ဖြစ်သည်။',
    explainEn: '-tabba forms the Future Passive Participle ("ought to be done").',
  ),
  _McqItem(
    promptMm: '“ယထာဗလံ” (အားအစွမ်းရှိသလောက်) သည် မည်သည့်သမာသ် ဖြစ်သနည်း?',
    promptEn: 'Which compound type is "yathābalaṃ" (according to one’s strength)?',
    highlightMm: 'ယထာ + ဗလံ → ယထာဗလံ',
    highlightEn: 'yathā + balaṃ → yathābalaṃ',
    optionsMm: [
      'အဗျယီဘာဝသမာသ် (Adverbial Compound)',
      'ဒိဂုသမာသ်',
      'ဒွန္ဒသမာသ်',
      'ဗဟုဗ္ဗီဟိသမာသ်',
    ],
    optionsEn: [
      'Avyayībhāva (Adverbial) Compound',
      'Digu Compound',
      'Dvanda Compound',
      'Bahubbīhi Compound',
    ],
    correctIndex: 0,
    explainMm: 'ရှေ့ပုဒ်၌ နိပါတ်/ဥပသာရ (ယထာ) ပြဓာန်းသော အဗျယီဘာဝသမာသ်ဖြစ်သည်။',
    explainEn: 'An indeclinable prefix (yathā) + noun acting as an adverb is Avyayībhāva.',
  ),
];

// ── Main Game Arena Hub Screen ────────────────────────────────────────────────

class PaliGameArenaScreen extends StatefulWidget {
  final bool isMyanmar;

  const PaliGameArenaScreen({super.key, required this.isMyanmar});

  @override
  State<PaliGameArenaScreen> createState() => _PaliGameArenaScreenState();
}

class _PaliGameArenaScreenState extends State<PaliGameArenaScreen> {
  int _selectedTier = 0; // 0 = Beginner, 1 = Intermediate, 2 = Advanced
  Map<String, int> _starsByGame = {};
  Map<String, int> _scoreByGame = {};
  int _totalXp = 0;
  int _streakDays = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_loadProgress());
  }

  Future<void> _loadProgress() async {
    final stars = <String, int>{};
    final scores = <String, int>{};
    for (final g in _kArenaGames) {
      stars[g.id] = await PaliChatService.getGameBestStars(g.id);
      scores[g.id] = await PaliChatService.getGameBestScore(g.id);
    }
    final progress = await PaliChatService.getStreakAndXp();
    if (!mounted) return;
    setState(() {
      _starsByGame = stars;
      _scoreByGame = scores;
      _totalXp = progress.xp;
      _streakDays = progress.streakDays;
    });
  }

  List<VocabItem> _collectVocabPool() {
    final pool = <VocabItem>[];
    final seen = <String>{};
    for (final cat in AppDataRepository.categories) {
      if (cat.id == 'pali_stories' ||
          cat.id == 'dialogues' ||
          cat.id == 'pali_proverbs') {
        continue;
      }
      for (final sub in cat.subCategories) {
        for (final item in sub.vocabList ?? const <VocabItem>[]) {
          if (item.paliMm.trim().isNotEmpty &&
              item.paliRoman.trim().isNotEmpty &&
              item.translateMm.trim().isNotEmpty &&
              item.translateEn.trim().isNotEmpty &&
              seen.add(item.paliRoman)) {
            pool.add(item);
          }
        }
      }
    }
    return pool;
  }

  Future<void> _launchGame(_GameMeta game) async {
    Widget page;
    switch (game.id) {
      case 'beg_match':
        page = _WordMatchGameScreen(
          meta: game,
          isMyanmar: widget.isMyanmar,
          vocabPool: _collectVocabPool(),
        );
      case 'beg_listen':
        page = _McqGameScreen(
          meta: game,
          isMyanmar: widget.isMyanmar,
          items: _buildVocabMcqItems(_collectVocabPool(), listenMode: true, count: 6),
        );
      case 'beg_sprint':
        page = _McqGameScreen(
          meta: game,
          isMyanmar: widget.isMyanmar,
          items: _buildVocabMcqItems(_collectVocabPool(), listenMode: false, count: 8),
        );
      case 'int_sentence':
        page = _OrderPuzzleGameScreen(
          meta: game,
          isMyanmar: widget.isMyanmar,
          puzzles: _kSentencePuzzles,
        );
      case 'int_blank':
        page = _McqGameScreen(
          meta: game,
          isMyanmar: widget.isMyanmar,
          items: _kFillBlankItems,
        );
      case 'int_tense':
        page = _McqGameScreen(
          meta: game,
          isMyanmar: widget.isMyanmar,
          items: _kCaseTenseItems,
        );
      case 'adv_error':
        page = _McqGameScreen(
          meta: game,
          isMyanmar: widget.isMyanmar,
          items: _kErrorHunterItems,
        );
      case 'adv_gatha':
        page = _OrderPuzzleGameScreen(
          meta: game,
          isMyanmar: widget.isMyanmar,
          puzzles: _kGathaPuzzles,
        );
      default:
        page = _McqGameScreen(
          meta: game,
          isMyanmar: widget.isMyanmar,
          items: _kAdvancedGrammarItems,
        );
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => page),
    );
    await _loadProgress();
  }

  List<_McqItem> _buildVocabMcqItems(
    List<VocabItem> pool, {
    required bool listenMode,
    required int count,
  }) {
    if (pool.length < 4) return _kFillBlankItems;
    final rng = Random();
    final shuffled = [...pool]..shuffle(rng);
    final selected = shuffled.take(count).toList();
    final items = <_McqItem>[];
    for (final target in selected) {
      final distractors = shuffled
          .where((v) => v.paliRoman != target.paliRoman && v.translateEn != target.translateEn)
          .take(3)
          .toList();
      if (distractors.length < 3) continue;
      final choices = [target, ...distractors]..shuffle(rng);
      final correctIdx = choices.indexOf(target);
      items.add(
        _McqItem(
          promptMm: listenMode
              ? 'အသံထွက်ကို နားထောင်ပြီး မှန်ကန်သော အဓိပ္ပာယ်ကို ရွေးပါ။'
              : 'အောက်ပါ ပါဠိစကားလုံး၏ အဓိပ္ပာယ်မှန်ကို ရွေးပါ။',
          promptEn: listenMode
              ? 'Listen to the Pāḷi audio and choose the correct meaning.'
              : 'Choose the correct meaning of this Pāḷi word.',
          highlightMm: listenMode ? '🔊 နှိပ်၍ နားထောင်ပါ' : target.paliMm,
          highlightEn: listenMode ? '🔊 Tap to listen' : target.paliRoman,
          optionsMm: [for (final c in choices) c.translateMm],
          optionsEn: [for (final c in choices) c.translateEn],
          correctIndex: correctIdx,
          explainMm: '${target.paliMm} = ${target.translateMm}',
          explainEn: '${target.paliRoman} = ${target.translateEn}',
          speakRoman: listenMode ? target.paliRoman : null,
        ),
      );
    }
    return items.isEmpty ? _kFillBlankItems : items;
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final cs = Theme.of(context).colorScheme;
    final totalStars = _starsByGame.values.fold<int>(0, (a, b) => a + b);
    final maxStars = _kArenaGames.length * 3;
    final tierGames =
        _kArenaGames.where((g) => g.tier == _selectedTier).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isMm ? 'ပါဠိဂိမ်းကွင်း' : 'Pāḷi Game Arena',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // Top Progress Hero Banner
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF7A2818), Color(0xFFC26D2E)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.sports_esports_rounded,
                    color: Colors.white,
                    size: 30,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isMm
                            ? 'ကစားရင်း ပါဠိကျွမ်းကျင်အောင် လေ့ကျင့်ပါ'
                            : 'Play & Master Pāḷi Across 3 Levels',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _heroPill('⭐ $totalStars / $maxStars'),
                          _heroPill('✨ $_totalXp XP'),
                          if (_streakDays > 0) _heroPill('🔥 $_streakDays'),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 3-Level Tier Selector
          SegmentedButton<int>(
            segments: [
              ButtonSegment<int>(
                value: 0,
                label: Text(isMm ? 'အခြေခံ' : 'Beginner'),
              ),
              ButtonSegment<int>(
                value: 1,
                label: Text(isMm ? 'အလယ်အလတ်' : 'Intermediate'),
              ),
              ButtonSegment<int>(
                value: 2,
                label: Text(isMm ? 'အဆင့်မြင့်' : 'Advanced'),
              ),
            ],
            selected: {_selectedTier},
            onSelectionChanged: (sel) =>
                setState(() => _selectedTier = sel.first),
          ),
          const SizedBox(height: 14),

          for (final game in tierGames) ...[
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: InkWell(
                key: Key('game_card_${game.id}'),
                borderRadius: BorderRadius.circular(18),
                onTap: () => _launchGame(game),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: game.color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: game.color.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Icon(game.icon, color: game.color, size: 28),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isMm ? game.titleMm : game.titleEn,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15.5,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              isMm ? game.subtitleMm : game.subtitleEn,
                              style: TextStyle(
                                color: cs.onSurfaceVariant,
                                fontSize: 12.5,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                for (var s = 1; s <= 3; s++)
                                  Icon(
                                    s <= (_starsByGame[game.id] ?? 0)
                                        ? Icons.star_rounded
                                        : Icons.star_border_rounded,
                                    size: 18,
                                    color: s <= (_starsByGame[game.id] ?? 0)
                                        ? Colors.amber.shade700
                                        : cs.outlineVariant,
                                  ),
                                if ((_scoreByGame[game.id] ?? 0) > 0) ...[
                                  const SizedBox(width: 8),
                                  Text(
                                    isMm
                                        ? 'အမြင့်ဆုံး: ${_scoreByGame[game.id]}'
                                        : 'Best: ${_scoreByGame[game.id]}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: cs.primary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.play_circle_fill_rounded,
                        color: game.color,
                        size: 34,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _heroPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

// ── Shared Result Dialog/View ─────────────────────────────────────────────────

Widget _buildGameResultView({
  required BuildContext context,
  required bool isMyanmar,
  required int score,
  required int correctCount,
  required int totalCount,
  required int stars,
  required int xpEarned,
  required VoidCallback onReplay,
}) {
  final cs = Theme.of(context).colorScheme;
  return Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var s = 1; s <= 3; s++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Icon(
                        s <= stars
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        size: 44,
                        color: s <= stars
                            ? Colors.amber.shade600
                            : cs.outlineVariant,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                stars == 3
                    ? (isMyanmar ? 'သာဓု! အလွန်တော်ပါသည်!' : 'Sādhu! Outstanding!')
                    : stars >= 2
                        ? (isMyanmar ? 'အလွန်ကောင်းပါသည်!' : 'Great Job!')
                        : (isMyanmar ? 'ဆက်ကြိုးစားပါ!' : 'Keep Practicing!'),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  Chip(
                    avatar: const Icon(Icons.check_circle_outline, size: 18),
                    label: Text('$correctCount / $totalCount'),
                  ),
                  Chip(
                    avatar: const Icon(Icons.emoji_events_outlined, size: 18),
                    label: Text(isMyanmar ? 'ရမှတ် $score' : 'Score $score'),
                  ),
                  Chip(
                    avatar: const Icon(Icons.auto_awesome_rounded, size: 18),
                    label: Text('+$xpEarned XP'),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(isMyanmar ? 'ဂိမ်းကွင်းသို့' : 'Arena'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: onReplay,
                      icon: const Icon(Icons.replay_rounded, size: 18),
                      label: Text(isMyanmar ? 'ထပ်ကစားမည်' : 'Play Again'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

// ── 1. Word Match Game (Beginner) ─────────────────────────────────────────────

class _WordMatchGameScreen extends StatefulWidget {
  final _GameMeta meta;
  final bool isMyanmar;
  final List<VocabItem> vocabPool;

  const _WordMatchGameScreen({
    required this.meta,
    required this.isMyanmar,
    required this.vocabPool,
  });

  @override
  State<_WordMatchGameScreen> createState() => _WordMatchGameScreenState();
}

class _WordMatchGameScreenState extends State<_WordMatchGameScreen> {
  List<VocabItem> _pairs = [];
  List<VocabItem> _rightChoices = [];
  String? _selectedPaliKey;
  final Set<String> _matchedKeys = {};
  int _hearts = 3;
  int _score = 0;
  int _combo = 0;
  bool _finished = false;
  int _earnedXp = 0;

  @override
  void initState() {
    super.initState();
    _setupRound();
  }

  void _setupRound() {
    final rng = Random();
    final shuffled = [...widget.vocabPool]..shuffle(rng);
    _pairs = shuffled.take(5).toList();
    _rightChoices = [..._pairs]..shuffle(rng);
    _selectedPaliKey = null;
    _matchedKeys.clear();
    _hearts = 3;
    _score = 0;
    _combo = 0;
    _finished = false;
    _earnedXp = 0;
  }

  Future<void> _handleMeaningTap(VocabItem meaningItem) async {
    if (_selectedPaliKey == null || _finished) return;
    if (_selectedPaliKey == meaningItem.paliRoman) {
      _combo++;
      final pts = _combo >= 3 ? 20 : 10;
      setState(() {
        _matchedKeys.add(meaningItem.paliRoman);
        _selectedPaliKey = null;
        _score += pts;
      });
      if (_matchedKeys.length == _pairs.length) {
        await _finishGame();
      }
    } else {
      setState(() {
        _combo = 0;
        _hearts--;
        _selectedPaliKey = null;
      });
      if (_hearts <= 0) {
        await _finishGame();
      }
    }
  }

  bool _savingResult = false;

  Future<void> _finishGame() async {
    if (_savingResult || _finished) return;
    _savingResult = true;
    try {
      final stars = _matchedKeys.length == _pairs.length
          ? (_hearts == 3 ? 3 : 2)
          : (_matchedKeys.length >= 3 ? 1 : 0);
      final xp = 10 + _matchedKeys.length * 5 + (stars == 3 ? 15 : 0);
      await PaliChatService.saveGameResult(
        gameId: widget.meta.id,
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
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final cs = Theme.of(context).colorScheme;
    final stars = _matchedKeys.length == _pairs.length
        ? (_hearts == 3 ? 3 : 2)
        : (_matchedKeys.length >= 3 ? 1 : 0);

    return Scaffold(
      appBar: AppBar(
        title: Text(isMm ? widget.meta.titleMm : widget.meta.titleEn),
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
              score: _score,
              correctCount: _matchedKeys.length,
              totalCount: _pairs.length,
              stars: stars,
              xpEarned: _earnedXp,
              onReplay: () => setState(_setupRound),
            )
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isMm
                            ? 'ဘယ်ဘက် ပါဠိစကားလုံးကို နှိပ်ပြီး ညာဘက် အဓိပ္ပာယ်နှင့် တွဲပါ'
                            : 'Tap a Pāḷi word on the left, then its meaning on the right',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      if (_combo >= 2)
                        Text(
                          '🔥 ${_combo}x',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: Row(
                      children: [
                        // Left column: Pāḷi words
                        Expanded(
                          child: ListView.separated(
                            itemCount: _pairs.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (_, idx) {
                              final item = _pairs[idx];
                              final matched =
                                  _matchedKeys.contains(item.paliRoman);
                              final selected =
                                  _selectedPaliKey == item.paliRoman;
                              return InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: matched
                                    ? null
                                    : () => setState(
                                          () => _selectedPaliKey = item.paliRoman,
                                        ),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: matched
                                        ? Colors.green.withValues(alpha: 0.14)
                                        : selected
                                            ? cs.primaryContainer
                                            : cs.surface,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: matched
                                          ? Colors.green
                                          : selected
                                              ? cs.primary
                                              : cs.outlineVariant,
                                      width: selected || matched ? 1.8 : 1,
                                    ),
                                  ),
                                  child: Text(
                                    isMm ? item.paliMm : item.paliRoman,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Right column: Meanings
                        Expanded(
                          child: ListView.separated(
                            itemCount: _rightChoices.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (_, idx) {
                              final item = _rightChoices[idx];
                              final matched =
                                  _matchedKeys.contains(item.paliRoman);
                              return InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: matched
                                    ? null
                                    : () => _handleMeaningTap(item),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: matched
                                        ? Colors.green.withValues(alpha: 0.14)
                                        : cs.surface,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: matched
                                          ? Colors.green
                                          : cs.outlineVariant,
                                      width: matched ? 1.8 : 1,
                                    ),
                                  ),
                                  child: Text(
                                    isMm ? item.translateMm : item.translateEn,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13.5,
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

// ── 2. MCQ Game (Listen & Pick, Vocab Sprint, Fill Blank, Tense, Error, Adv) ─

class _McqGameScreen extends StatefulWidget {
  final _GameMeta meta;
  final bool isMyanmar;
  final List<_McqItem> items;

  const _McqGameScreen({
    required this.meta,
    required this.isMyanmar,
    required this.items,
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

  @override
  void initState() {
    super.initState();
    _autoSpeakCurrent();
  }

  @override
  void dispose() {
    unawaited(TtsService.stop());
    super.dispose();
  }

  void _autoSpeakCurrent() {
    if (_index < widget.items.length) {
      final speak = widget.items[_index].speakRoman;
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
    _autoSpeakCurrent();
  }

  void _pick(int optIdx) {
    if (_selected != null) return;
    final item = widget.items[_index];
    final correct = optIdx == item.correctIndex;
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
    if (_hearts <= 0 || _index + 1 >= widget.items.length) {
      if (_savingResult || _finished) return;
      _savingResult = true;
      try {
        final ratio =
            widget.items.isEmpty ? 0.0 : _correctCount / widget.items.length;
        final stars = ratio >= 0.85
            ? 3
            : ratio >= 0.6
                ? 2
                : ratio >= 0.3
                    ? 1
                    : 0;
        final xp = 10 + _correctCount * 6 + (stars == 3 ? 15 : 0);
        await PaliChatService.saveGameResult(
          gameId: widget.meta.id,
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
      _autoSpeakCurrent();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final cs = Theme.of(context).colorScheme;
    final ratio = widget.items.isEmpty ? 0.0 : _correctCount / widget.items.length;
    final stars = ratio >= 0.85
        ? 3
        : ratio >= 0.6
            ? 2
            : ratio >= 0.3
                ? 1
                : 0;

    if (_finished) {
      return Scaffold(
        appBar: AppBar(
          title: Text(isMm ? widget.meta.titleMm : widget.meta.titleEn),
        ),
        body: _buildGameResultView(
          context: context,
          isMyanmar: isMm,
          score: _score,
          correctCount: _correctCount,
          totalCount: widget.items.length,
          stars: stars,
          xpEarned: _earnedXp,
          onReplay: _reset,
        ),
      );
    }

    final item = widget.items[_index];
    final options = isMm ? item.optionsMm : item.optionsEn;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${isMm ? widget.meta.titleMm : widget.meta.titleEn} (${_index + 1}/${widget.items.length})',
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Row(
              children: [
                if (_combo >= 2)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(
                      '🔥${_combo}x',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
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
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: (_index + 1) / widget.items.length,
              minHeight: 7,
              backgroundColor: cs.surfaceContainerHighest,
            ),
          ),
          const SizedBox(height: 14),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text(
                    isMm ? item.promptMm : item.promptEn,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: item.speakRoman != null
                        ? () => TtsService.speakPali(item.speakRoman!)
                        : null,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cs.secondaryContainer.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: cs.secondary.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        isMm ? item.highlightMm : item.highlightEn,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          for (var i = 0; i < options.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _selected != null ? null : () => _pick(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: _selected == null
                        ? cs.surface
                        : i == item.correctIndex
                            ? Colors.green.withValues(alpha: 0.14)
                            : _selected == i
                                ? cs.errorContainer.withValues(alpha: 0.6)
                                : cs.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _selected == null
                          ? cs.outlineVariant
                          : i == item.correctIndex
                              ? Colors.green
                              : _selected == i
                                  ? cs.error
                                  : cs.outlineVariant,
                      width: _selected != null &&
                              (i == item.correctIndex || _selected == i)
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
                            fontWeight: FontWeight.w600,
                            fontSize: 14.5,
                          ),
                        ),
                      ),
                      if (_selected != null && i == item.correctIndex)
                        const Icon(
                          Icons.check_circle_rounded,
                          color: Colors.green,
                        )
                      else if (_selected == i && i != item.correctIndex)
                        Icon(Icons.cancel_rounded, color: cs.error),
                    ],
                  ),
                ),
              ),
            ),

          if (_selected != null) ...[
            Container(
              margin: const EdgeInsets.only(top: 4, bottom: 14),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: cs.outlineVariant),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lightbulb_outline_rounded, size: 18, color: cs.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isMm ? item.explainMm : item.explainEn,
                      style: const TextStyle(fontSize: 13, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
            FilledButton.icon(
              onPressed: _next,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.arrow_forward_rounded),
              label: Text(
                (_hearts <= 0 || _index + 1 >= widget.items.length)
                    ? (isMm ? 'ရလဒ်ကြည့်မည်' : 'See Result')
                    : (isMm ? 'နောက်တစ်ခု' : 'Next'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── 3. Order Puzzle Game (Sentence Builder & Gāthā Puzzle) ────────────────────

class _OrderPuzzleGameScreen extends StatefulWidget {
  final _GameMeta meta;
  final bool isMyanmar;
  final List<_OrderPuzzleItem> puzzles;

  const _OrderPuzzleGameScreen({
    required this.meta,
    required this.isMyanmar,
    required this.puzzles,
  });

  @override
  State<_OrderPuzzleGameScreen> createState() => _OrderPuzzleGameScreenState();
}

class _OrderPuzzleGameScreenState extends State<_OrderPuzzleGameScreen> {
  int _index = 0;
  List<int> _bankIndices = [];
  final List<int> _pickedIndices = [];
  bool? _isCorrect;
  int _hearts = 3;
  int _score = 0;
  int _correctCount = 0;
  bool _finished = false;
  int _earnedXp = 0;

  @override
  void initState() {
    super.initState();
    _preparePuzzle();
  }

  void _preparePuzzle() {
    final len = widget.puzzles[_index].wordsMm.length;
    _bankIndices = List<int>.generate(len, (i) => i)..shuffle(Random());
    _pickedIndices.clear();
    _isCorrect = null;
  }

  void _checkAnswer() {
    final expected =
        List<int>.generate(widget.puzzles[_index].wordsMm.length, (i) => i);
    var ok = _pickedIndices.length == expected.length;
    for (var i = 0; ok && i < expected.length; i++) {
      if (_pickedIndices[i] != expected[i]) ok = false;
    }
    setState(() {
      _isCorrect = ok;
      if (ok) {
        _correctCount++;
        _score += 20;
      } else {
        _hearts--;
      }
    });
  }

  bool _savingResult = false;

  Future<void> _next() async {
    if (_hearts <= 0 || _index + 1 >= widget.puzzles.length) {
      if (_savingResult || _finished) return;
      _savingResult = true;
      try {
        final ratio = _correctCount / widget.puzzles.length;
        final stars = ratio >= 0.85
            ? 3
            : ratio >= 0.6
                ? 2
                : ratio >= 0.3
                    ? 1
                    : 0;
        final xp = 12 + _correctCount * 8 + (stars == 3 ? 15 : 0);
        await PaliChatService.saveGameResult(
          gameId: widget.meta.id,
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

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final cs = Theme.of(context).colorScheme;
    final ratio = _correctCount / widget.puzzles.length;
    final stars = ratio >= 0.85
        ? 3
        : ratio >= 0.6
            ? 2
            : ratio >= 0.3
                ? 1
                : 0;

    if (_finished) {
      return Scaffold(
        appBar: AppBar(
          title: Text(isMm ? widget.meta.titleMm : widget.meta.titleEn),
        ),
        body: _buildGameResultView(
          context: context,
          isMyanmar: isMm,
          score: _score,
          correctCount: _correctCount,
          totalCount: widget.puzzles.length,
          stars: stars,
          xpEarned: _earnedXp,
          onReplay: () => setState(() {
            _index = 0;
            _hearts = 3;
            _score = 0;
            _correctCount = 0;
            _finished = false;
            _preparePuzzle();
          }),
        ),
      );
    }

    final puzzle = widget.puzzles[_index];
    final words = isMm ? puzzle.wordsMm : puzzle.wordsRoman;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${isMm ? widget.meta.titleMm : widget.meta.titleEn} (${_index + 1}/${widget.puzzles.length})',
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
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isMm ? 'အဓိပ္ပာယ်' : 'Target Meaning',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: cs.primary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isMm ? puzzle.meaningMm : puzzle.meaningEn,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Answer drop zone
          Container(
            constraints: const BoxConstraints(minHeight: 84),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _isCorrect == null
                  ? cs.surfaceContainerLow
                  : _isCorrect!
                      ? Colors.green.withValues(alpha: 0.12)
                      : cs.errorContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: _isCorrect == null
                    ? cs.outlineVariant
                    : _isCorrect!
                        ? Colors.green
                        : cs.error,
                width: 1.5,
              ),
            ),
            child: _pickedIndices.isEmpty
                ? Center(
                    child: Text(
                      isMm
                          ? 'အောက်မှ ပါဠိပုဒ်များကို အစီအစဉ်အတိုင်း နှိပ်စီပါ'
                          : 'Tap Pāḷi phrases below in the right order',
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                  )
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final idx in _pickedIndices)
                        ActionChip(
                          label: Text(
                            words[idx],
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          onPressed: _isCorrect != null
                              ? null
                              : () => setState(() {
                                    _pickedIndices.remove(idx);
                                    _bankIndices.add(idx);
                                  }),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 16),

          // Word Bank
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final idx in _bankIndices)
                ChoiceChip(
                  label: Text(
                    words[idx],
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                    ),
                  ),
                  selected: false,
                  onSelected: _isCorrect != null
                      ? null
                      : (_) => setState(() {
                            _bankIndices.remove(idx);
                            _pickedIndices.add(idx);
                          }),
                ),
            ],
          ),
          const SizedBox(height: 18),

          if (_isCorrect == null)
            FilledButton.icon(
              onPressed: _bankIndices.isEmpty ? _checkAnswer : null,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.check_rounded),
              label: Text(
                isMm ? 'အဖြေစစ်မည်' : 'Check Answer',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          else ...[
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: cs.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${isMm ? 'အဖြေမှန်' : 'Correct'}: ${words.join(' ')}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isMm ? puzzle.explainMm : puzzle.explainEn,
                    style: const TextStyle(fontSize: 13),
                  ),
                ],
              ),
            ),
            FilledButton.icon(
              onPressed: _next,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.arrow_forward_rounded),
              label: Text(
                (_hearts <= 0 || _index + 1 >= widget.puzzles.length)
                    ? (isMm ? 'ရလဒ်ကြည့်မည်' : 'See Result')
                    : (isMm ? 'နောက်တစ်ခု' : 'Next'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
