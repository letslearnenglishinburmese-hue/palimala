import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../pali_name_helper.dart';
import '../pali_transliteration.dart';
import '../services/media_upload_service.dart';
import '../services/pali_chat_service.dart';
import '../widgets/pali_moments_view.dart';
import '../widgets/pali_name_picker_sheet.dart';
import '../widgets/privacy_policy_dialog.dart';

class _MyanmarToWesternDigitsFormatter extends TextInputFormatter {
  const _MyanmarToWesternDigitsFormatter();

  static const _mmDigits = '၀၁၂၃၄၅၆၇၈၉';

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    var changed = false;
    final buf = StringBuffer();
    for (final rune in text.runes) {
      final ch = String.fromCharCode(rune);
      final idx = _mmDigits.indexOf(ch);
      if (idx >= 0) {
        buf.writeCharCode(48 + idx);
        changed = true;
      } else {
        buf.write(ch);
      }
    }
    if (!changed) return newValue;
    return newValue.copyWith(text: buf.toString());
  }
}

const TextStyle _kWesternInputStyle = TextStyle(
  fontFamily: 'Inter',
  fontFamilyFallback: ['Pyidaungsu'],
);

class _PlacementQuestion {
  final String tier; // 'beginner' | 'intermediate' | 'advanced'
  final String promptMm;
  final String promptEn;
  final String paliMm;
  final String paliRoman;
  final List<String> optionsMm;
  final List<String> optionsEn;
  final int correctIndex;
  final String explainMm;
  final String explainEn;

  const _PlacementQuestion({
    required this.tier,
    required this.promptMm,
    required this.promptEn,
    required this.paliMm,
    required this.paliRoman,
    required this.optionsMm,
    required this.optionsEn,
    required this.correctIndex,
    required this.explainMm,
    required this.explainEn,
  });
}

const List<_PlacementQuestion> _kPlacementQuestions = [
  // ── TIER 1: BEGINNER (1-3) ──
  _PlacementQuestion(
    tier: 'beginner',
    promptMm: 'အောက်ပါ ပါဠိဝါကျ၏ မှန်ကန်သော အဓိပ္ပာယ်ကို ရွေးပါ။',
    promptEn: 'Choose the correct meaning of this Pāḷi sentence.',
    paliMm: 'အဟံ ပေါတ္ထကံ ပဌာမိ။',
    paliRoman: 'Ahaṃ potthakaṃ paṭhāmi.',
    optionsMm: [
      'ကျွန်ုပ် စာအုပ်ကို ဖတ်နေပါသည်။',
      'ကျွန်ုပ် ကျောင်းသို့ သွားနေပါသည်။',
      'ကျွန်ုပ် ထမင်းကို စားနေပါသည်။',
      'ကျွန်ုပ် တရားကို ဟောနေပါသည်။',
    ],
    optionsEn: [
      'I am reading a book.',
      'I am going to the monastery.',
      'I am eating food.',
      'I am preaching the Dhamma.',
    ],
    correctIndex: 0,
    explainMm: 'ပေါတ္ထကံ = စာအုပ်ကို၊ ပဌာမိ = (ငါ) ဖတ်၏။',
    explainEn: 'potthakaṃ = book, paṭhāmi = I read.',
  ),
  _PlacementQuestion(
    tier: 'beginner',
    promptMm: '“ပုရိသော” (ယောက်ျားတစ်ဦး) ၏ ဗဟုဝုစ် (အများကိန်း) ပုဒ်မှန်မှာ အဘယ်နည်း?',
    promptEn: 'What is the plural nominative form of "puriso" (a man)?',
    paliMm: 'ပုရိသော → ?',
    paliRoman: 'puriso → ?',
    optionsMm: ['ပုရိသံ', 'ပုရိသာ', 'ပုရိသေ', 'ပုရိသဿ'],
    optionsEn: ['purisaṃ', 'purisā', 'purise', 'purisassa'],
    correctIndex: 1,
    explainMm: 'အ-ကာရန္တ ပုလ္လိင် ပထမာ ဗဟုဝုစ်သည် “အာ” ဖြစ်သဖြင့် “ပုရိသာ” ဖြစ်သည်။',
    explainEn: 'Masculine -a stem nominative plural ends in -ā: purisā.',
  ),
  _PlacementQuestion(
    tier: 'beginner',
    promptMm: '“သင် ဘယ်အရပ်မှ လာသနည်း?” ကို ပါဠိလို မည်သို့ မေးမည်နည်း?',
    promptEn: 'How do you ask "Where do you come from?" in Pāḷi?',
    paliMm: '?',
    paliRoman: '?',
    optionsMm: [
      'ကိံ နာမ တွံ?',
      'ကုတော အာဂစ္ဆသိ?',
      'ကဟံ ဝသသိ?',
      'အဇ္ဇ ကိံ ကရောသိ?',
    ],
    optionsEn: [
      'Kiṃ nāma tvaṃ?',
      'Kuto āgacchasi?',
      'Kahaṃ vasasi?',
      'Ajja kiṃ karosi?',
    ],
    correctIndex: 1,
    explainMm: 'ကုတော = အဘယ်မှ၊ အာဂစ္ဆသိ = (သင်) လာသနည်း။',
    explainEn: 'Kuto = from where, āgacchasi = you come.',
  ),

  // ── TIER 2: INTERMEDIATE (4-6) ──
  _PlacementQuestion(
    tier: 'intermediate',
    promptMm: 'အောက်ပါဝါကျရှိ “ဟတ္ထေန” သည် မည်သည့်ဝိဘတ် ဖြစ်သနည်း?',
    promptEn: 'Which grammatical case is "hatthena" in this sentence?',
    paliMm: 'သော ဟတ္ထေန ဒါနံ ဒေတိ။',
    paliRoman: 'So hatthena dānaṃ deti.',
    optionsMm: [
      'ဒုတိယာဝိဘတ် (ကံ)',
      'တတိယာဝိဘတ် (ကရိုဏ်း — ဖြင့်)',
      'ပဉ္စမီဝိဘတ် (အပါဒါန် — မှ)',
      'သတ္တမီဝိဘတ် (ဩကာသ — ၌)',
    ],
    optionsEn: [
      'Accusative (object)',
      'Instrumental (by / with)',
      'Ablative (from)',
      'Locative (in / on)',
    ],
    correctIndex: 1,
    explainMm: 'ဟတ္ထေန = လက်ဖြင့် (တတိယာဝိဘတ် ကရိုဏ်းအနက်)။',
    explainEn: 'hatthena = with the hand (Instrumental singular).',
  ),
  _PlacementQuestion(
    tier: 'intermediate',
    promptMm: 'အနာဂတ်ကာလ ကြိယာပုဒ်မှန်ကို ရွေးပါ။',
    promptEn: 'Select the verb form in the Future Tense.',
    paliMm: 'သုဝေ အဟံ ဝိဟာရံ _____။',
    paliRoman: 'Suve ahaṃ vihāraṃ _____.',
    optionsMm: ['ဂစ္ဆာမိ', 'အဂမာသိံ', 'ဂမိဿာမိ', 'ဂစ္ဆတု'],
    optionsEn: ['gacchāmi', 'agamāsiṃ', 'gamissāmi', 'gacchatu'],
    correctIndex: 2,
    explainMm: 'သုဝေ (မနက်ဖြန်) နှင့် တွဲသုံးရမည့် အနာဂတ်ကာလမှာ “ဂမိဿာမိ” (သွားအံ့) ဖြစ်သည်။',
    explainEn: 'gamissāmi = I will go (future tense with suve = tomorrow).',
  ),
  _PlacementQuestion(
    tier: 'intermediate',
    promptMm: 'အောက်ပါဝါကျတွင် “သုတွာ” ၏ အဓိပ္ပာယ်မှာ အဘယ်နည်း?',
    promptEn: 'What does the gerund "sutvā" mean in this sentence?',
    paliMm: 'ဥပါသကော ဓမ္မံ သုတွာ ပီတိံ လဘိ။',
    paliRoman: 'Upāsako dhammaṃ sutvā pītiṃ labhi.',
    optionsMm: [
      'ကြားနာလို၍',
      'ကြားနာပြီး၍',
      'ကြားနာဆဲ၌',
      'မကြားနာဘဲ',
    ],
    optionsEn: [
      'In order to hear',
      'Having heard',
      'While hearing',
      'Without hearing',
    ],
    correctIndex: 1,
    explainMm: 'တွာ-ပစ္စည်းသည် ပုဗ္ဗကာလကြိယာ (ပြီး၍) အနက်ဖြစ်သဖြင့် သုတွာ = ကြားနာပြီး၍။',
    explainEn: 'The -tvā suffix forms an absolutive/gerund: sutvā = having heard.',
  ),

  // ── TIER 3: ADVANCED (7-9) ──
  _PlacementQuestion(
    tier: 'advanced',
    promptMm: 'အောက်ပါ ကမ္မဝါစက ဝါကျ၏ အနက်မှန်ကို ရွေးပါ။',
    promptEn: 'Choose the accurate translation of this Passive Voice sentence.',
    paliMm: 'ဗုဒ္ဓေန ဓမ္မော ဒေသီယတိ။',
    paliRoman: 'Buddhena dhammo desīyati.',
    optionsMm: [
      'တရားတော်သည် ဘုရားရှင်ကို ဟော၏။',
      'မြတ်စွာဘုရားသည် တရားတော်ကို ဟောတော်မူအပ်၏။',
      'ဘုရားရှင်ထံမှ တရားတော်ကို နာယူ၏။',
      'တရားတော်ကို မြတ်စွာဘုရား ဟောတော်မူလိမ့်မည်။',
    ],
    optionsEn: [
      'The Dhamma teaches the Buddha.',
      'The Dhamma is taught by the Buddha.',
      'The Dhamma is heard from the Buddha.',
      'The Buddha will teach the Dhamma.',
    ],
    correctIndex: 1,
    explainMm: 'ဗုဒ္ဓေန (တတိယာ ကတ္တား) + ဓမ္မော (ပထမာ ဝုတ္တကံ) + ဒေသီယတိ (ကမ္မဝါစက)။',
    explainEn: 'Buddhena (agent in instrumental) + dhammo (subject) + desīyati (passive).',
  ),
  _PlacementQuestion(
    tier: 'advanced',
    promptMm: '“သူရိယေ အတ္ထင်္ဂတေ” သည် မည်သည့် သဒ္ဒါအသုံးအနှုန်း ဖြစ်သနည်း?',
    promptEn: 'What grammatical construction is "sūriye atthaṅgate"?',
    paliMm: 'သူရိယေ အတ္ထင်္ဂတေ ဘိက္ခူ သန္နိပတိံသု။',
    paliRoman: 'Sūriye atthaṅgate bhikkhū sannipatiṃsu.',
    optionsMm: [
      'သတ္တမီဝိဘတ် (နေဝင်သွားသည်ရှိသော်)',
      'အနာဒရဆဋ္ဌီ (မရိုသေဘဲ)',
      'ကမ္မဓာရယသမာသ်',
      'ဟေတုကတ္တားဝါကျ',
    ],
    optionsEn: [
      'Locative Absolute (when the sun had set)',
      'Genitive Absolute (in disregard of)',
      'Kammadhāraya compound',
      'Causative sentence',
    ],
    correctIndex: 0,
    explainMm: 'သူရိယေ အတ္ထင်္ဂတေ = နေဝင်သွားသည်ရှိသော် (သတ္တမီဝိဘတ်)။',
    explainEn: 'Both noun and participle in locative form a Locative Absolute: "when the sun had set".',
  ),
  _PlacementQuestion(
    tier: 'advanced',
    promptMm: '“ဓမ္မိကော” (တရားနှင့်ပြည့်စုံသောသူ) သည် မည်သည့်ပုဒ်ဖွဲ့စည်းပုံ ဖြစ်သနည်း?',
    promptEn: 'How is the word "dhammiko" (righteous person) formed?',
    paliMm: 'ဓမ္မ + ဏိက → ဓမ္မိကော',
    paliRoman: 'dhamma + -ika → dhammiko',
    optionsMm: [
      'ဒွန္ဒသမာသ်ပုဒ်',
      'တဒ္ဓိတ်ပုဒ်',
      'အာချာတ်ကြိယာပုဒ်',
      'နိပါတ်ပုဒ်',
    ],
    optionsEn: [
      'Dvanda compound',
      'Taddhita (secondary derivative)',
      'Finite verb (ākhyāta)',
      'Indeclinable particle (nipāta)',
    ],
    correctIndex: 1,
    explainMm: 'နာမ်ပုဒ် “ဓမ္မ” နောက်၌ “ဏိက” တဒ္ဓိတ်ပစ္စည်းဆက်ထားသော တဒ္ဓိတ်ပုဒ်ဖြစ်သည်။',
    explainEn: 'Adding secondary suffix -ika to noun dhamma forms the Taddhita derivative dhammiko.',
  ),
  // ── TIER 4-5: PAṆḌITA / MAHĀPAṆḌITA (10-12) ──
  _PlacementQuestion(
    tier: 'pandita',
    promptMm: 'အောက်ပါ သန္ဓိစပ်ပုံမှန်ကို ရွေးချယ်ပါ။',
    promptEn: 'Choose the correct Sandhi (euphonic combination).',
    paliMm: 'တထာ + ဧဝ → ?',
    paliRoman: 'tathā + eva → ?',
    optionsMm: ['တထေဝ', 'တထာဝ', 'တထောဝ', 'တထိဝ'],
    optionsEn: ['tatheva', 'tathāva', 'tathova', 'tathiva'],
    correctIndex: 0,
    explainMm: 'သရသန္ဓိအရ “အာ + ဧ” ပေါင်းလျှင် ရှေ့သရကျေ၍ “တထေဝ” (ထိုနည်းတူသာလျှင်) ဖြစ်သည်။',
    explainEn: 'By vowel sandhi, tathā + eva elides the preceding vowel to form tatheva.',
  ),
  _PlacementQuestion(
    tier: 'mahapandita',
    promptMm: '“မနောပုဗ္ဗင်္ဂမာ ဓမ္မာ” ဟူသော ဓမ္မပဒဂါထာ၌ “မနောပုဗ္ဗင်္ဂမာ” သည် မည်သည့်သမာသ်နည်း?',
    promptEn: 'In "Manopubbaṅgamā dhammā", what type of compound is "manopubbaṅgamā"?',
    paliMm: 'မနောပုဗ္ဗင်္ဂမာ ဓမ္မာ။',
    paliRoman: 'Manopubbaṅgamā dhammā.',
    optionsMm: [
      'ဒွန္ဒသမာသ်',
      'ဗဟုဗ္ဗီဟိသမာသ်',
      'အဗျယီဘာဝသမာသ်',
      'ဒိဂုသမာသ်',
    ],
    optionsEn: [
      'Dvanda (copulative)',
      'Bahubbīhi (possessive/relative)',
      'Avyayībhāva (adverbial)',
      'Digu (numerical)',
    ],
    correctIndex: 1,
    explainMm: 'စိတ်လျှင် ရှေ့သွားရှိကုန်သော (တရားတို့) ဟု အခြားပုဒ်အနက်ကို ပြသောကြောင့် ဗဟုဗ္ဗီဟိသမာသ်ဖြစ်သည်။',
    explainEn: 'It qualifies dhammā ("having mind as forerunner"), making it a Bahubbīhi compound.',
  ),
  _PlacementQuestion(
    tier: 'mahapandita',
    promptMm: 'ကမ္မဝါစက ဝါကျမှန်ကို ရွေးချယ်ပါ။',
    promptEn: 'Identify the grammatically correct Passive Voice sentence.',
    paliMm: '“ရဟန်းသည် တရားကို ဟောအပ်၏။”',
    paliRoman: '"The Dhamma is taught by the monk."',
    optionsMm: [
      'ဘိက္ခု ဓမ္မံ ဒေသေတိ။',
      'ဘိက္ခုနာ ဓမ္မော ဒေသီယတိ။',
      'ဘိက္ခုနာ ဓမ္မံ ဒေသီယတိ။',
      'ဘိက္ခုဿ ဓမ္မော ဒေသေတိ။',
    ],
    optionsEn: [
      'Bhikkhu dhammaṃ deseti.',
      'Bhikkhunā dhammo desīyati.',
      'Bhikkhunā dhammaṃ desīyati.',
      'Bhikkhussa dhammo deseti.',
    ],
    correctIndex: 1,
    explainMm: 'ကမ္မဝါစကဝါကျတွင် ကတ္တားကို တတိယာ (ဘိက္ခုနာ)၊ ကံကို ပထမာ (ဓမ္မော) နှင့် ကြိယာကို ယ-ပစ္စည်း (ဒေသီယတိ) ထားရသည်။',
    explainEn: 'In passive voice, the agent is Instrumental (bhikkhunā), subject is Nominative (dhammo), and verb takes passive -īya- (desīyati).',
  ),
];

/// Extra elite questions for Level 5→6 (`မဟာပဏ္ဍိတ → အဂ္ဂမဟာပဏ္ဍိတ`) Monthly Exam.
const List<_PlacementQuestion> _kEliteScholarQuestions = [
  _PlacementQuestion(
    tier: 'aggamahapandita',
    promptMm: '“အပ္ပမာဒေါ အမတပဒံ” ၌ “အမတပဒံ” ၏ ဝိဂြိုဟ်မှန်မှာ အဘယ်နည်း?',
    promptEn: 'In "Appamādo amatapadaṃ", how is the compound "amatapadaṃ" analyzed?',
    paliMm: 'အပ္ပမာဒေါ အမတပဒံ။',
    paliRoman: 'Appamādo amatapadaṃ.',
    optionsMm: [
      'အမတဿ ပဒံ (ဆဋ္ဌီတပ္ပုရိသ် — နိဗ္ဗာန်၏ အကြောင်း)',
      'အမတဉ္စ ပဒဉ္စ (ဒွန္ဒသမာသ်)',
      'အမတေန ပဒံ (တတိယာတပ္ပုရိသ်)',
      'အမတမှာ ပဒံ (ပဉ္စမီတပ္ပုရိသ်)',
    ],
    optionsEn: [
      'amatassa padaṃ (Genitive Tappurisa — path/cause of the Deathless)',
      'amatañca padañca (Dvanda)',
      'amatena padaṃ (Instrumental Tappurisa)',
      'amatamhā padaṃ (Ablative Tappurisa)',
    ],
    correctIndex: 0,
    explainMm: 'အဋ္ဌကထာအရ အမတဿ ပဒံ (မသေရာနိဗ္ဗာန်၏ အကြောင်းတရား) ဟု ဆဋ္ဌီတပ္ပုရိသ်သမာသ် ဝိဂြိုဟ်ပြုသည်။',
    explainEn: 'According to the commentary, amatapadaṃ is a Genitive Tappurisa: amatassa padaṃ (path to the Deathless).',
  ),
  _PlacementQuestion(
    tier: 'aggamahapandita',
    promptMm: 'ကာရိတ်ကြိယာ ပါဝင်သော ဝါကျမှန်ကို ရွေးပါ။',
    promptEn: 'Choose the sentence containing a Causative (Kārita) verb.',
    paliMm: '“ဆရာသည် တပည့်ကို ပါဠိစာ သင်စေ၏။”',
    paliRoman: '"The teacher causes the student to study Pāḷi."',
    optionsMm: [
      'အာစရိယော သိဿံ ပါဠိံ ပဌတိ။',
      'အာစရိယော သိဿံ ပါဠိံ ပါဌေတိ။',
      'အာစရိယေန သိဿော ပါဠိံ ပဌိ။',
      'အာစရိယော သိဿဿ ပါဠိံ ပဌိဿတိ။',
    ],
    optionsEn: [
      'Ācariyo sissaṃ pāḷiṃ paṭhati.',
      'Ācariyo sissaṃ pāḷiṃ pāṭheti.',
      'Ācariyena sisso pāḷiṃ paṭhi.',
      'Ācariyo sissassa pāḷiṃ paṭhissati.',
    ],
    correctIndex: 1,
    explainMm: 'ပဌ်-ဓာတ်ကို ဏေ-ပစ္စည်းသက်၍ အာဒိဝုဒ္ဓိပြုလျှင် “ပါဌေတိ” (ဖတ်စေ၏/သင်စေ၏) ကာရိတ်ကြိယာ ဖြစ်သည်။',
    explainEn: 'Adding causative -e with root-vowel strengthening to √paṭh yields pāṭheti ("causes to read/study").',
  ),
  _PlacementQuestion(
    tier: 'aggamahapandita',
    promptMm: 'အောက်ပါဝါကျရှိ သဒ္ဒါအမှားကို ထောက်ပြပါ။',
    promptEn: 'Spot the grammatical error in this Pāḷi sentence.',
    paliMm: 'သဗ္ဗေ သတ္တာ သုခိတော ဟောန္တု။',
    paliRoman: 'Sabbe sattā sukhito hontu.',
    optionsMm: [
      'သဗ္ဗေ မှားသည် (သဗ္ဗော ဖြစ်ရမည်)',
      'သုခိတော မှားသည် (သုခိတာ ဗဟုဝုစ် ဖြစ်ရမည်)',
      'ဟောန္တု မှားသည် (ဟောတု ဖြစ်ရမည်)',
      'အမှားမရှိပါ',
    ],
    optionsEn: [
      'sabbe is wrong (should be sabbo)',
      'sukhito is wrong (must agree in plural: sukhitā)',
      'hontu is wrong (should be hotu)',
      'No error',
    ],
    correctIndex: 1,
    explainMm: '“သဗ္ဗေ သတ္တာ” သည် ဗဟုဝုစ်ဖြစ်သဖြင့် ဝိသေသနပုဒ်မှာလည်း “သုခိတာ” (ဗဟုဝုစ်) ဖြင့် လိင်ဝုစ်တူညီရမည်။',
    explainEn: 'The predicate adjective must agree in number with plural subject sabbe sattā → sukhitā.',
  ),
];

class PaliChatOnboardingScreen extends StatefulWidget {
  final bool initialMyanmar;
  final VoidCallback onCompleted;
  final VoidCallback? onExit;

  const PaliChatOnboardingScreen({
    super.key,
    required this.initialMyanmar,
    required this.onCompleted,
    this.onExit,
  });

  @override
  State<PaliChatOnboardingScreen> createState() =>
      _PaliChatOnboardingScreenState();
}

class _PaliChatOnboardingScreenState extends State<PaliChatOnboardingScreen> {
  static const int _totalSteps = 5;

  late bool _isMm;
  int _step = 0;

  // Step 0: Verified Email + Password
  bool _isSignInMode = false;
  bool _obscurePassword = true;
  bool _agreedToGuidelines = false;
  bool _authBusy = false;
  bool _awaitingEmailVerification = false;
  String? _authError;
  String? _authInfo;
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  // Step 1: Smart Identity & Role Profile
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _vassaController = TextEditingController();
  String _userRole = 'unspecified';
  bool _showPersonalInfo = true;
  bool _profilePublic = true;
  late PaliChatScript _preferredScript;
  String _avatarIcon = 'lotus';
  String _coverTheme = 'saffron';
  String? _avatarPhotoUrl;
  bool _uploadingAvatar = false;

  // Step 2: Fun Ice-Breakers
  final Set<String> _learningGoals = {'conversation'};
  int _dailyGoalMinutes = 15;
  final TextEditingController _bioController = TextEditingController();

  // Step 3: 3-Tier 9-Question Pāḷi Placement Quiz
  int _quizIndex = 0;
  int? _selectedOption;
  int _quizScore = 0;
  bool _quizCompleted = false;
  String _assignedLevel = 'vidu';
  int _earnedStarterXp = 20;

  // Step 4: Finishing
  bool _savingFinal = false;

  @override
  void initState() {
    super.initState();
    _isMm = widget.initialMyanmar;
    _preferredScript =
        _isMm ? PaliChatScript.myanmar : PaliChatScript.roman;
    unawaited(_prefillExisting());
  }

  Future<void> _prefillExisting() async {
    final savedName = await PaliChatService.getSavedDisplayName();
    final savedRole = await PaliChatService.getSavedUserRole();
    final savedBio = await PaliChatService.getSavedBio();
    final savedPublic = await PaliChatService.getProfilePublic();
    final savedPhoto = await PaliChatService.getSavedAvatarPhotoUrl();
    if (!mounted) return;
    setState(() {
      if (savedName != null && savedName.isNotEmpty) {
        _nameController.text = savedName;
      }
      if (kPaliUserRoles.contains(savedRole)) {
        _userRole = savedRole;
      }
      if (savedBio != null && savedBio.isNotEmpty) {
        _bioController.text = savedBio;
      }
      if (savedPhoto != null && savedPhoto.isNotEmpty) {
        _avatarPhotoUrl = savedPhoto;
      }
      _profilePublic = savedPublic;
    });
  }

  Future<void> _showAvatarPhotoOptions() async {
    if (_uploadingAvatar || !MediaUploadService.isImageUploadEnabled) return;
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(_t('Gallery မှ ပုံရွေးမည်', 'Choose from gallery')),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(_t('ကင်မရာဖြင့် ရိုက်မည်', 'Take a photo')),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
            if (_avatarPhotoUrl != null && _avatarPhotoUrl!.isNotEmpty)
              ListTile(
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: Theme.of(ctx).colorScheme.error,
                ),
                title: Text(
                  _t('ပရိုဖိုင်ပုံ ဖယ်ရှားမည်', 'Remove profile photo'),
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                ),
                onTap: () => Navigator.pop(ctx, 'remove'),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    if (action == 'remove') {
      setState(() {
        _uploadingAvatar = true;
        _avatarPhotoUrl = null;
      });
      final uid = PaliChatService.currentUid;
      if (uid != null) PaliChatService.updateCachedAvatarPhotoUrl(uid, null);
      await PaliChatService.setSavedAvatarPhotoUrl(null);
      if (uid != null) {
        unawaited(PaliChatService.syncPublicProfile(clearAvatarPhoto: true));
      }
      if (!mounted) return;
      setState(() => _uploadingAvatar = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _t('ပရိုဖိုင်ပုံ ဖယ်ရှားပြီးပါပြီ။', 'Profile photo removed.'),
          ),
        ),
      );
      return;
    }

    try {
      final picked = await MediaUploadService.pickImage(
        source: action == 'camera' ? ImageSource.camera : ImageSource.gallery,
      );
      if (picked == null || !mounted) return;
      setState(() => _uploadingAvatar = true);
      final url = await MediaUploadService.uploadImage(
        picked,
        folder: 'profile_avatars',
      );
      final uid = PaliChatService.currentUid;
      if (uid != null) PaliChatService.updateCachedAvatarPhotoUrl(uid, url);
      await PaliChatService.setSavedAvatarPhotoUrl(url);
      if (uid != null) {
        unawaited(PaliChatService.syncPublicProfile(avatarPhotoUrl: url));
      }
      if (!mounted) return;
      setState(() {
        _avatarPhotoUrl = url;
        _uploadingAvatar = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _t('ပရိုဖိုင်ပုံ တင်ပြီးပါပြီ။', 'Profile photo uploaded.'),
          ),
        ),
      );
    } on MediaUploadException catch (e) {
      if (!mounted) return;
      setState(() => _uploadingAvatar = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_isMm ? e.messageMm : e.messageEn)),
      );
    } on Object catch (_) {
      if (!mounted) return;
      setState(() => _uploadingAvatar = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _t(
              'ပုံတင်၍ မရပါ။ အင်တာနက်ချိတ်ဆက်မှုကို စစ်ဆေးပါ။',
              'Could not upload photo. Please check your connection.',
            ),
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    _ageController.dispose();
    _vassaController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  String _t(String mm, String en) => _isMm ? mm : en;

  String _formatPali(String text) => PaliTransliteration.convertScript(
    text,
    toMyanmar: _isMm,
    capitalizeSentences: true,
  );

  String _roleLabel(String role) {
    switch (role) {
      case 'bhikkhu':
        return _t('ရဟန်းတော်', 'Bhikkhu (Monk)');
      case 'samanera':
        return _t('သာမဏေ', 'Sāmaṇera (Novice)');
      case 'silashin':
        return _t('သီလရှင်', 'Sīlashin (Nun)');
      case 'upasaka':
        return _t('အမျိုးသား', 'Male (Upāsaka)');
      case 'upasika':
        return _t('အမျိုးသမီး', 'Female (Upāsikā)');
      default:
        return _t('မဖော်ပြလိုပါ', 'Prefer not to say');
    }
  }

  IconData _roleIcon(String role) {
    switch (role) {
      case 'bhikkhu':
        return Icons.temple_buddhist_rounded;
      case 'samanera':
        return Icons.auto_stories_rounded;
      case 'silashin':
        return Icons.spa_rounded;
      case 'upasaka':
        return Icons.person_rounded;
      case 'upasika':
        return Icons.person_2_rounded;
      default:
        return Icons.visibility_off_outlined;
    }
  }

  String _goalLabel(String goal) {
    switch (goal) {
      case 'conversation':
        return _t('ပါဠိစကားပြော လေ့ကျင့်ရန်', 'Practice Pāḷi conversation');
      case 'tipitaka':
        return _t('ပိဋကတ်စာပေ ဖတ်ရှုရန်', 'Read Tipiṭaka & Dhamma texts');
      case 'grammar':
        return _t('ပါဠိသဒ္ဒါ လေ့လာရန်', 'Master Pāḷi grammar');
      case 'exam':
        return _t('စာမေးပွဲအတွက် ပြင်ဆင်ရန်', 'Prepare for Pāḷi exams');
      case 'friends':
        return _t('ပါဠိမိတ်ဆွေကောင်း ရှာရန်', 'Meet Pāḷi study partners');
      default:
        return goal;
    }
  }

  IconData _goalIcon(String goal) {
    switch (goal) {
      case 'conversation':
        return Icons.forum_rounded;
      case 'tipitaka':
        return Icons.menu_book_rounded;
      case 'grammar':
        return Icons.school_rounded;
      case 'exam':
        return Icons.workspace_premium_rounded;
      case 'friends':
        return Icons.people_rounded;
      default:
        return Icons.star_rounded;
    }
  }

  String _levelTitle(String level) {
    final meta = paliRankMeta(level);
    return _t(
      'အဆင့် ${meta.tier} — ${meta.titleMm}',
      'Rank ${meta.tier} · ${meta.titleEn}',
    );
  }

  String _tierBadgeLabel(String tier) {
    final meta = paliRankMeta(tier);
    return _t(meta.titleMm, meta.titleEn);
  }

  Color _tierBadgeColor(String tier) => Color(paliRankMeta(tier).colorValue);

  String _friendlyAuthError(Object error) {
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'email-already-in-use':
          return _t(
            'ဤအီးမေးလ်ဖြင့် အကောင့်ရှိပြီးသားဖြစ်ပါသည်။ အကောင့်ဝင်ရန် ပြောင်းနှိပ်ပါ။',
            'This email is already registered. Switch to Sign In.',
          );
        case 'invalid-email':
          return _t(
            'အီးမေးလ်ပုံစံ မမှန်ကန်ပါ။',
            'Please enter a valid email address.',
          );
        case 'weak-password':
          return _t(
            'စကားဝှက်သည် အနည်းဆုံး ၆ လုံးရှိရပါမည်။',
            'Password must be at least 6 characters.',
          );
        case 'wrong-password':
        case 'user-not-found':
        case 'invalid-credential':
          return _t(
            'အီးမေးလ် သို့မဟုတ် စကားဝှက် မှားယွင်းနေပါသည်။',
            'Incorrect email or password.',
          );
        case 'too-many-requests':
          return _t(
            'ခဏစောင့်ပြီးမှ ထပ်မံကြိုးစားပါ။',
            'Too many attempts. Please wait a moment and try again.',
          );
        case 'network-request-failed':
          return _t(
            'အင်တာနက်ချိတ်ဆက်မှုကို စစ်ဆေးပြီး ထပ်ကြိုးစားပါ။',
            'Please check your internet connection.',
          );
      }
    }
    return _t(
      'အကောင့်ချိတ်ဆက်ရာတွင် အခက်အခဲရှိနေပါသည်။ ထပ်ကြိုးစားပါ။',
      'Could not complete authentication. Please try again.',
    );
  }

  Future<void> _submitEmailAuth() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (!email.contains('@') || !email.contains('.')) {
      setState(() {
        _authError = _t(
          'မှန်ကန်သော အီးမေးလ်လိပ်စာ ထည့်သွင်းပါ။',
          'Please enter a valid email address.',
        );
      });
      return;
    }
    if (!_isSignInMode && !_agreedToGuidelines) {
      setState(() {
        _authError = _t(
          'အကောင့်ဖွင့်ရန် စကားပြောခန်း စည်းကမ်းချက်နှင့် ၁၅ ရက် Auto-Delete မူဝါဒကို သဘောတူပေးပါ။',
          'Please agree to the Community Guidelines & 15-day auto-delete policy before registering.',
        );
      });
      return;
    }
    if (password.length < 6) {
      setState(() {
        _authError = _t(
          'စကားဝှက် အနည်းဆုံး ၆ လုံး ထည့်သွင်းပါ။',
          'Password must be at least 6 characters.',
        );
      });
      return;
    }

    setState(() {
      _authBusy = true;
      _authError = null;
      _authInfo = null;
    });
    try {
      if (_isSignInMode) {
        await PaliChatService.signInWithEmail(
          email: email,
          password: password,
        );
        final verified = await PaliChatService.reloadAndCheckEmailVerified();
        if (!mounted) return;
        if (!verified) {
          if (!mounted) return;
          setState(() {
            _authBusy = false;
            _awaitingEmailVerification = true;
            _authInfo = _t(
              'အီးမေးလ် အတည်ပြုမှု မပြီးသေးပါ။ Gmail / Inbox (သို့မဟုတ် Spam) ထဲရှိ လင့်ခ်ကို နှိပ်ပြီးမှ ရှေ့ဆက်ပါ။ လင့်ခ်မရပါက အောက်မှ ပြန်ပို့နိုင်ပါသည်။',
              'Email not verified yet. Please tap the link in your inbox (or Spam), or use Resend below.',
            );
          });
          return;
        }
        final alreadyDone = await PaliChatService.isOnboardingCompleted();
        if (!mounted) return;
        if (alreadyDone) {
          widget.onCompleted();
          return;
        }
        await _prefillExisting();
        if (!mounted) return;
        setState(() {
          _authBusy = false;
          _step = 1;
        });
      } else {
        await PaliChatService.registerWithEmail(
          email: email,
          password: password,
        );
        await PaliChatService.sendEmailVerification();
        if (!mounted) return;
        setState(() {
          _authBusy = false;
          _awaitingEmailVerification = true;
          _authInfo = _t(
            'အတည်ပြုလင့်ခ်ကို $email သို့ ပို့ပြီးပါပြီ။ အီးမေးလ်ထဲဝင်၍ Confirm နှိပ်ပြီးမှ ရှေ့ဆက်ပါ။',
            'We sent a verification link to $email. Please open your inbox and verify before continuing.',
          );
        });
      }
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _authBusy = false;
        _authError = _friendlyAuthError(e);
      });
    }
  }

  Future<void> _checkEmailVerifiedAndProceed() async {
    setState(() {
      _authBusy = true;
      _authError = null;
    });
    try {
      final verified = await PaliChatService.reloadAndCheckEmailVerified();
      if (!mounted) return;
      if (!verified) {
        setState(() {
          _authBusy = false;
          _authError = _t(
            'အီးမေးလ် အတည်ပြုမှု မပြီးသေးပါ။ Gmail / Inbox (သို့မဟုတ် Spam) ထဲရှိ လင့်ခ်ကို အရင်နှိပ်ပေးပါ။',
            'Email not verified yet. Please tap the link in your inbox (or Spam folder) first.',
          );
        });
        return;
      }
      final alreadyDone = await PaliChatService.isOnboardingCompleted();
      if (!mounted) return;
      if (alreadyDone) {
        widget.onCompleted();
        return;
      }
      await _prefillExisting();
      if (!mounted) return;
      setState(() {
        _authBusy = false;
        _awaitingEmailVerification = false;
        _step = 1;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _authBusy = false;
        _authError = _friendlyAuthError(e);
      });
    }
  }

  Future<void> _resendVerificationEmail() async {
    setState(() {
      _authBusy = true;
      _authError = null;
    });
    try {
      await PaliChatService.sendEmailVerification();
      if (!mounted) return;
      setState(() {
        _authBusy = false;
        _authInfo = _t(
          'အတည်ပြုလင့်ခ်အသစ် ပြန်ပို့ပြီးပါပြီ။',
          'Verification email resent!',
        );
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _authBusy = false;
        _authError = _friendlyAuthError(e);
      });
    }
  }

  Future<void> _sendForgotPassword() async {
    if (_authBusy) return;
    final email = _emailController.text.trim();
    final emailValid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);
    if (!emailValid) {
      setState(() {
        _authError = _t(
          'စကားဝှက်ပြန်ယူရန် မှန်ကန်သော အီးမေးလ်ကို အရင်ထည့်ပါ။',
          'Enter a valid email first to reset your password.',
        );
      });
      return;
    }
    setState(() {
      _authBusy = true;
      _authError = null;
    });
    try {
      await PaliChatService.sendPasswordReset(email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _t(
              'စကားဝှက်ပြန်ယူရန် လင့်ခ်ကို အီးမေးလ်သို့ ပို့ပြီးပါပြီ။',
              'Password reset email sent!',
            ),
          ),
        ),
      );
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _authError = _friendlyAuthError(e));
    } finally {
      if (mounted) setState(() => _authBusy = false);
    }
  }

  void _selectQuizOption(int index) {
    if (_selectedOption != null) return;
    final q = _kPlacementQuestions[_quizIndex];
    final isCorrect = index == q.correctIndex;
    setState(() {
      _selectedOption = index;
      if (isCorrect) _quizScore++;
    });
  }

  void _nextQuizQuestion() {
    if (_quizIndex + 1 < _kPlacementQuestions.length) {
      setState(() {
        _quizIndex++;
        _selectedOption = null;
      });
    } else {
      String level;
      int xp;
      if (_quizScore >= 8) {
        level = 'pandita';
        xp = _quizScore >= 10 ? 110 : 90;
      } else if (_quizScore >= 6) {
        level = 'aggamahavidu';
        xp = 70;
      } else if (_quizScore >= 4) {
        level = 'mahavidu';
        xp = 45;
      } else {
        level = 'vidu';
        xp = 20;
      }
      setState(() {
        _quizCompleted = true;
        _assignedLevel = level;
        _earnedStarterXp = xp;
        _step = 4;
      });
    }
  }

  Future<void> _showSkipQuizSheet() async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _t(
                  'ကိုယ်တိုင် ပါဠိအဆင့် ရွေးချယ်ပါ',
                  'Choose your starting Pāḷi rank',
                ),
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _t(
                  'မဟာပဏ္ဍိတနှင့် အဂ္ဂမဟာပဏ္ဍိတ အဆင့်များကို စာမေးပွဲဖြေဆိုအောင်မြင်မှ ရရှိနိုင်ပါသည်။',
                  'Mahāpaṇḍita & Aggamahāpaṇḍita require passing the exam.',
                ),
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              for (final lvl in const ['vidu', 'mahavidu', 'aggamahavidu'])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: Theme.of(ctx).colorScheme.outlineVariant,
                      ),
                    ),
                    leading: Icon(
                      paliRankMeta(lvl).icon,
                      color: Color(paliRankMeta(lvl).colorValue),
                    ),
                    title: Text(
                      _levelTitle(lvl),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    onTap: () => Navigator.of(ctx).pop(lvl),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    setState(() {
      _assignedLevel = chosen;
      _earnedStarterXp = chosen == 'aggamahavidu'
          ? 50
          : chosen == 'mahavidu'
              ? 35
              : 20;
      _quizCompleted = false;
      _step = 4;
    });
  }

  Future<void> _completeOnboarding() async {
    if (_savingFinal) return;
    setState(() => _savingFinal = true);
    final name = _nameController.text.trim().isEmpty
        ? 'Pāḷi Learner'
        : _nameController.text.trim();
    final age = int.tryParse(_ageController.text.trim());
    final vassa = isMonasticRole(_userRole)
        ? int.tryParse(_vassaController.text.trim())
        : null;
    final bio = _bioController.text.trim();
    final goals = _learningGoals.toList();

    try {
      final nowYear = DateTime.now().year;
      await PaliChatService.setSavedDisplayName(name);
      await PaliChatService.setSavedUserRole(_userRole);
      await PaliChatService.setSavedAge(age);
      await PaliChatService.setSavedVassa(vassa);
      await PaliChatService.setSavedProfileCreatedYear(nowYear);
      await PaliChatService.setShowPersonalInfo(_showPersonalInfo);
      await PaliChatService.setProfilePublic(_profilePublic);
      await PaliChatService.setPreferredScript(_preferredScript);
      await PaliChatService.setSavedAvatarIcon(_avatarIcon);
      await PaliChatService.setSavedAvatarPhotoUrl(_avatarPhotoUrl);
      await PaliChatService.setSavedCoverTheme(_coverTheme);
      await PaliChatService.setSavedLearningGoals(goals);
      await PaliChatService.setSavedInterests(goals);
      await PaliChatService.setSavedDailyGoalMinutes(_dailyGoalMinutes);
      await PaliChatService.setSavedBio(bio);
      await PaliChatService.setSavedPaliLevel(_assignedLevel);
      await PaliChatService.recordActivity(xpGain: _earnedStarterXp);
      await PaliChatService.setOnboardingCompleted(true);

      unawaited(
        PaliChatService.syncPublicProfile(
          displayName: name,
          paliLevel: _assignedLevel,
          bio: bio,
          avatarIcon: _avatarIcon,
          avatarPhotoUrl: _avatarPhotoUrl,
          clearAvatarPhoto: _avatarPhotoUrl == null,
          coverTheme: _coverTheme,
          interests: goals,
          userRole: _userRole,
          age: age,
          vassa: vassa,
          profileCreatedYear: nowYear,
          showPersonalInfo: _showPersonalInfo,
          profilePublic: _profilePublic,
          learningGoals: goals,
          dailyGoalMinutes: _dailyGoalMinutes,
          onboardingCompleted: true,
          isOnline: true,
        ),
      );

      if (!mounted) return;
      widget.onCompleted();
    } on Object catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _t(
              'ပရိုဖိုင်သိမ်း၍ မရပါ။ ပြန်ကြိုးစားပါ ($e)',
              'Could not save profile. Please retry ($e)',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _savingFinal = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final progress = (_step + 1) / _totalSteps;

    return PopScope(
      canPop: _step == 0 && !_awaitingEmailVerification,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_step > 0) {
          setState(() => _step--);
        } else if (_awaitingEmailVerification) {
          setState(() {
            _awaitingEmailVerification = false;
            _authError = null;
            _authInfo = null;
          });
        }
      },
      child: Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Top Header: Back + Progress + 2-Language Switcher (Myanmar / English)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_rounded),
                    tooltip: _t('နောက်သို့', 'Back'),
                    onPressed: () {
                      if (_step > 0) {
                        setState(() => _step--);
                      } else if (_awaitingEmailVerification) {
                        setState(() {
                          _awaitingEmailVerification = false;
                          _authError = null;
                          _authInfo = null;
                        });
                      } else if (widget.onExit != null) {
                        widget.onExit!();
                      } else if (Navigator.of(context).canPop()) {
                        Navigator.of(context).pop();
                      }
                    },
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 7,
                              backgroundColor: cs.surfaceContainerHighest,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${_step + 1} / $_totalSteps',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  _buildLanguagePill(cs),
                ],
              ),
            ),

            // Step Content
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: KeyedSubtree(
                  key: ValueKey(
                    'onboarding_${_step}_${_quizIndex}_$_awaitingEmailVerification',
                  ),
                  child: _buildCurrentStep(cs),
                ),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildLanguagePill(ColorScheme cs) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _langChip(cs, true, 'မြန်မာ'),
          _langChip(cs, false, 'English'),
        ],
      ),
    );
  }

  Widget _langChip(ColorScheme cs, bool myanmar, String label) {
    final selected = _isMm == myanmar;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => setState(() {
        _isMm = myanmar;
        _preferredScript =
            myanmar ? PaliChatScript.myanmar : PaliChatScript.roman;
      }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? cs.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? cs.onPrimary : cs.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Widget _buildCurrentStep(ColorScheme cs) {
    switch (_step) {
      case 0:
        return _awaitingEmailVerification
            ? _buildEmailVerificationView(cs)
            : _buildStep0Auth(cs);
      case 1:
        return _buildStep1Profile(cs);
      case 2:
        return _buildStep2IceBreakers(cs);
      case 3:
        return _buildStep3Quiz(cs);
      default:
        return _buildStep4Welcome(cs);
    }
  }

  // ── STEP 0A: Verified Email & Password Gate (No Guest) ────────────────────
  Widget _buildStep0Auth(ColorScheme cs) {
    final coverColors = kPaliCoverThemes[_coverTheme]!;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: coverColors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.spa_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _t(
                        'ပါဠိစကားပြောခန်းမှ ကြိုဆိုပါသည်',
                        'Welcome to Pāḷi Chat',
                      ),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                _t(
                  'အီးမေးလ်အကောင့်စစ်ဖြင့် ဝင်ရောက်ပြီး သင့်ပါဠိအဆင့်ကို စစ်ဆေးကာ ပါဠိလေ့လာသူများနှင့် စကားပြောလေ့ကျင့်လိုက်ပါ။',
                  'Sign in with a verified email account, take your Pāḷi level check, and practice with learners worldwide.',
                ),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.92),
                  fontSize: 13.5,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Sign Up / Sign In Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment<bool>(
                      value: false,
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                      label: Text(_t('အကောင့်ဖွင့်မည်', 'Create Account')),
                    ),
                    ButtonSegment<bool>(
                      value: true,
                      icon: const Icon(Icons.login_rounded, size: 18),
                      label: Text(_t('အကောင့်ဝင်မည်', 'Sign In')),
                    ),
                  ],
                  selected: {_isSignInMode},
                  onSelectionChanged: (sel) => setState(() {
                    _isSignInMode = sel.first;
                    _authError = null;
                  }),
                ),
                const SizedBox(height: 16),

                TextField(
                  key: const Key('onboarding_email_field'),
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  enableSuggestions: false,
                  style: _kWesternInputStyle,
                  inputFormatters: const [_MyanmarToWesternDigitsFormatter()],
                  decoration: InputDecoration(
                    labelText: _t('အီးမေးလ်လိပ်စာ (အစစ်)', 'Verified Email Address'),
                    hintText: 'name@gmail.com',
                    hintStyle: _kWesternInputStyle,
                    prefixIcon: const Icon(Icons.email_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('onboarding_password_field'),
                  controller: _passwordController,
                  keyboardType: TextInputType.visiblePassword,
                  obscureText: _obscurePassword,
                  autocorrect: false,
                  enableSuggestions: false,
                  style: _kWesternInputStyle,
                  inputFormatters: const [_MyanmarToWesternDigitsFormatter()],
                  decoration: InputDecoration(
                    labelText: _t('စကားဝှက် (အနည်းဆုံး ၆ လုံး)', 'Password (min 6 chars)'),
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                ),

                if (_isSignInMode)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _authBusy ? null : _sendForgotPassword,
                      child: Text(
                        _t('စကားဝှက် မေ့နေပါသလား?', 'Forgot password?'),
                      ),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.verified_user_outlined,
                              size: 16,
                              color: cs.primary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                _t(
                                  'အကောင့်ဖွင့်ပြီးလျှင် အီးမေးလ်အစစ် အတည်ပြုလင့်ခ် ပို့ပေးပါမည်။',
                                  'A verification link will be sent to confirm your real email.',
                                ),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        CheckboxListTile(
                          key: const Key('onboarding_guidelines_checkbox'),
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: _agreedToGuidelines,
                          onChanged: (v) => setState(
                            () => _agreedToGuidelines = v ?? false,
                          ),
                          title: Text(
                            _t(
                              'ဤစကားပြောခန်းသည် ပါဠိဘာသာ လေ့ကျင့်ရန်အတွက်သာဖြစ်ပြီး ယဉ်ကျေးသော စည်းကမ်းများနှင့် ၁၅ ရက် သိမ်းဆည်းမှု မူဝါဒ (retention policy) ကို သဘောတူပါသည်။',
                              'I agree to the respectful Pāḷi learning guidelines and the 15-day message retention policy.',
                            ),
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.3,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: () => showPaliPrivacyPolicyDialog(
                              context,
                              isMyanmar: _isMm,
                            ),
                            icon: const Icon(
                              Icons.privacy_tip_outlined,
                              size: 15,
                            ),
                            label: Text(
                              _t(
                                'ကိုယ်ရေးလုံခြုံမှု မူဝါဒ ဖတ်ရန်',
                                'Read Privacy Policy',
                              ),
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                if (_authError != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cs.errorContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      _authError!,
                      style: TextStyle(color: cs.onErrorContainer, fontSize: 13),
                    ),
                  ),

                FilledButton.icon(
                  key: const Key('onboarding_email_submit_btn'),
                  onPressed: _authBusy ? null : _submitEmailAuth,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: _authBusy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          _isSignInMode
                              ? Icons.login_rounded
                              : Icons.mark_email_read_outlined,
                        ),
                  label: Text(
                    _isSignInMode
                        ? _t('အီးမေးလ်ဖြင့် ဝင်ရောက်မည်', 'Sign In with Email')
                        : _t('အီးမေးလ်ဖြင့် အကောင့်ဖွင့်မည်', 'Sign Up & Verify Email'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ── STEP 0B: Email Verification Confirmation Card ─────────────────────────
  Widget _buildEmailVerificationView(ColorScheme cs) {
    final email = _emailController.text.trim();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cs.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.mark_email_unread_rounded,
                      size: 38,
                      color: cs.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  _t(
                    'အီးမေးလ် အတည်ပြုပေးပါ',
                    'Verify Your Email Address',
                  ),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text.rich(
                  TextSpan(
                    style: TextStyle(
                      color: cs.onSurfaceVariant,
                      fontSize: 13.5,
                      height: 1.45,
                    ),
                    children: _isMm
                        ? [
                            const TextSpan(text: 'Pali Bank ('),
                            const TextSpan(
                              text: 'palimalafamily@gmail.com',
                              style: TextStyle(fontFamily: 'Inter'),
                            ),
                            const TextSpan(text: ') မှ အတည်ပြုလင့်ခ်ကို '),
                            TextSpan(
                              text: email,
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const TextSpan(
                              text: ' သို့ ပို့ပေးထားပါသည်။ သင့် Gmail / Inbox ထဲဝင်၍ Confirm လင့်ခ်ကို နှိပ်ပြီးနောက် အောက်ပါခလုတ်ကို နှိပ်ပါ။',
                            ),
                          ]
                        : [
                            const TextSpan(
                              text: 'Pali Bank (palimalafamily@gmail.com) sent an official verification link to ',
                            ),
                            TextSpan(
                              text: email,
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const TextSpan(
                              text: '. Open your inbox, tap the verification link, and then tap the button below.',
                            ),
                          ],
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                if (_authInfo != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cs.secondaryContainer.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      _authInfo!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: cs.onSecondaryContainer,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                if (_authError != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cs.errorContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      _authError!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: cs.onErrorContainer, fontSize: 13),
                    ),
                  ),
                FilledButton.icon(
                  key: const Key('onboarding_verify_continue_btn'),
                  onPressed: _authBusy ? null : _checkEmailVerifiedAndProceed,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: _authBusy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.verified_rounded),
                  label: Text(
                    _t(
                      'အတည်ပြုပြီးပါပြီ — ရှေ့ဆက်မည်',
                      'I Have Verified — Continue',
                    ),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _authBusy ? null : _resendVerificationEmail,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(
                    _t('အတည်ပြုလင့်ခ် ပြန်ပို့မည်', 'Resend Verification Email'),
                  ),
                ),
                TextButton(
                  onPressed: _authBusy
                      ? null
                      : () async {
                          await PaliChatService.signOutAccount();
                          if (!mounted) return;
                          setState(() {
                            _awaitingEmailVerification = false;
                            _authError = null;
                            _authInfo = null;
                          });
                        },
                  child: Text(
                    _t('အခြားအီးမေးလ်ဖြင့် ပြောင်းဝင်မည်', 'Use a different email'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ── STEP 1: Smart Identity & Role Profile ─────────────────────────────────
  Widget _buildStep1Profile(ColorScheme cs) {
    final monastic = isMonasticRole(_userRole);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        Text(
          _t('သင့်ကိုယ်ရေးအချက်အလက်', 'Tell us about yourself'),
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _t(
            'စကားပြောခန်းတွင် မိတ်ဆွေများ သင့်ကို မှတ်မိနိုင်ရန် ဖြည့်သွင်းပါ။',
            'Help fellow Pāḷi learners get to know you.',
          ),
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13.5),
        ),
        const SizedBox(height: 14),

        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (MediaUploadService.isImageUploadEnabled) ...[
                  Center(
                    child: Column(
                      children: [
                        GestureDetector(
                          onTap: _uploadingAvatar
                              ? null
                              : _showAvatarPhotoOptions,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              buildPaliAvatar(
                                context: context,
                                name: _nameController.text.trim().isEmpty
                                    ? 'P'
                                    : _nameController.text.trim(),
                                avatarIcon: _avatarIcon,
                                avatarColor: (kPaliCoverThemes[_coverTheme] ??
                                        kPaliCoverThemes.values.first)
                                    .last
                                    .toARGB32(),
                                avatarPhotoUrl: _avatarPhotoUrl,
                                radius: 40,
                              ),
                              if (_uploadingAvatar)
                                Container(
                                  width: 80,
                                  height: 80,
                                  decoration: const BoxDecoration(
                                    color: Colors.black45,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Center(
                                    child: SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                )
                              else
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: cs.primary,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: cs.surface,
                                        width: 2,
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.photo_camera_outlined,
                                      size: 15,
                                      color: cs.onPrimary,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextButton.icon(
                          onPressed: _uploadingAvatar
                              ? null
                              : _showAvatarPhotoOptions,
                          icon: Icon(
                            _avatarPhotoUrl != null
                                ? Icons.photo_library_outlined
                                : Icons.photo_camera_outlined,
                            size: 17,
                          ),
                          label: Text(
                            _avatarPhotoUrl != null
                                ? _t('ပရိုဖိုင်ပုံ ပြောင်းရန်', 'Change Photo')
                                : _t(
                                    'ပရိုဖိုင်ဓာတ်ပုံ ထည့်ရန် (Optional)',
                                    'Add Profile Photo (Optional)',
                                  ),
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                TextField(
                  key: const Key('onboarding_name_field'),
                  controller: _nameController,
                  maxLength: 50,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: _t('ပါဠိအမည် / ဘွဲ့အမည် *', 'Pāḷi Display Name *'),
                    hintText: _t(
                      'ဥပမာ — ဣန္ဒက, မေတ္တာ သို့မဟုတ် Indaka',
                      'e.g. Indaka, Mettā, Dhammapāla',
                    ),
                    prefixIcon: const Icon(Icons.badge_outlined),
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ActionChip(
                      avatar: const Icon(Icons.auto_awesome_rounded, size: 16),
                      label: Text(
                        _t('ပါဠိနာမည် ရွေးချယ်ရန်', 'Choose a Pāḷi Name'),
                        style: const TextStyle(fontSize: 12.5),
                      ),
                      onPressed: () async {
                        final picked = await PaliNamePickerSheet.show(
                          context,
                          isMyanmar: _isMm,
                          userRole: _userRole,
                        );
                        if (picked == null || !mounted) return;
                        setState(() {
                          _nameController.text = picked;
                          _nameController.selection =
                              TextSelection.fromPosition(
                                TextPosition(offset: picked.length),
                              );
                        });
                      },
                    ),
                  ],
                ),
                Builder(
                  builder: (_) {
                    final raw = _nameController.text.trim();
                    if (raw.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          _t(
                            'ဂုဏ်ပုဒ် (အရှင် / Ven.) မပါဘဲ ပါဠိနာမည် သက်သက်သာ ရေးပါ။ Role မှ အလိုအလျောက် ရှေ့က ပြပေးပါမည်။',
                            'Enter a pure Pāḷi name without titles (Ven./Ashin). Your title is displayed automatically from your role.',
                          ),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      );
                    }
                    final check = PaliNameHelper.validatePaliName(raw);
                    if (!check.isValid) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isMm ? check.reasonMm : check.reasonEn,
                              style: TextStyle(
                                fontSize: 12,
                                color: cs.error,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (check.suggestedClean != null) ...[
                              const SizedBox(height: 6),
                              ActionChip(
                                avatar: const Icon(
                                  Icons.check_circle_rounded,
                                  size: 16,
                                ),
                                label: Text(
                                  _t(
                                    '“${check.suggestedClean}” ဟု ပြောင်းသုံးမည်',
                                    'Use “${check.suggestedClean}”',
                                  ),
                                  style: const TextStyle(fontSize: 12),
                                ),
                                onPressed: () {
                                  final clean = check.suggestedClean!;
                                  setState(() {
                                    _nameController.text = clean;
                                    _nameController.selection =
                                        TextSelection.fromPosition(
                                          TextPosition(offset: clean.length),
                                        );
                                  });
                                },
                              ),
                            ],
                          ],
                        ),
                      );
                    }
                    final mmPreview = PaliNameHelper.formatDisplayNameWithRole(
                      rawName: raw,
                      userRole: _userRole,
                      isMyanmar: true,
                    );
                    final enPreview = PaliNameHelper.formatDisplayNameWithRole(
                      rawName: raw,
                      userRole: _userRole,
                      isMyanmar: false,
                    );
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: cs.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${_t('ပြသမည့်ပုံစံ', 'Preview')}:  $mmPreview  ·  $enPreview',
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 8),
                Text(
                  _t(
                    'အမျိုးအစား (ရဟန်း / သီလရှင် / လူပုဂ္ဂိုလ်)',
                    'Role / Status',
                  ),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final role in kPaliUserRoles)
                      ChoiceChip(
                        avatar: Icon(_roleIcon(role), size: 16),
                        label: Text(_roleLabel(role)),
                        selected: _userRole == role,
                        onSelected: (_) => setState(() => _userRole = role),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                if (monastic) ...[
                  TextField(
                    key: const Key('onboarding_vassa_field'),
                    controller: _vassaController,
                    keyboardType: TextInputType.number,
                    style: _kWesternInputStyle,
                    inputFormatters: [
                      const _MyanmarToWesternDigitsFormatter(),
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(2),
                    ],
                    decoration: InputDecoration(
                      labelText: _t(
                        'ဝါတော် (မဖြစ်မနေမဟုတ်ပါ)',
                        'Vassa (Optional)',
                      ),
                      hintText: '5',
                      hintStyle: _kWesternInputStyle,
                      prefixIcon: const Icon(
                        Icons.calendar_today_rounded,
                        size: 18,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  key: const Key('onboarding_age_field'),
                  controller: _ageController,
                  keyboardType: TextInputType.number,
                  style: _kWesternInputStyle,
                  inputFormatters: [
                    const _MyanmarToWesternDigitsFormatter(),
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(3),
                  ],
                  decoration: InputDecoration(
                    labelText: monastic
                        ? _t(
                            'သက်တော် (မဖြစ်မနေမဟုတ်ပါ)',
                            'Age (Optional)',
                          )
                        : _t(
                            'အသက် (မဖြစ်မနေမဟုတ်ပါ)',
                            'Age (Optional)',
                          ),
                    hintText: '25',
                    hintStyle: _kWesternInputStyle,
                    prefixIcon: const Icon(Icons.cake_outlined, size: 18),
                  ),
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _profilePublic,
                  onChanged: (v) => setState(() => _profilePublic = v),
                  title: Text(
                    _t(
                      'ပရိုဖိုင်အချက်အလက်ကို အခြားသူများ ကြည့်ခွင့်ပြုမည်',
                      'Allow others to view my full profile',
                    ),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    _t(
                      'ပိတ်ထားပါက အမည်လောက်သာ အခြားသူများ မြင်ရမည်။',
                      'When off, others only see your display name.',
                    ),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _showPersonalInfo,
                  onChanged: (v) => setState(() => _showPersonalInfo = v),
                  title: Text(
                    _t(
                      'အသက် / ဝါတော်ကို Profile တွင် ပြသမည်',
                      'Show age / vassa on profile',
                    ),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _t(
                    'ပရိုဖိုင်သင်္ကေတနှင့် နောက်ခံအရောင်',
                    'Avatar Icon & Cover Theme',
                  ),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final entry in kPaliAvatarIcons.entries)
                      InkWell(
                        borderRadius: BorderRadius.circular(24),
                        onTap: () => setState(() => _avatarIcon = entry.key),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _avatarIcon == entry.key
                                ? cs.primary
                                : cs.surfaceContainerHighest,
                          ),
                          child: Icon(
                            entry.value,
                            size: 20,
                            color: _avatarIcon == entry.key
                                ? cs.onPrimary
                                : cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (final entry in kPaliCoverThemes.entries)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => setState(() => _coverTheme = entry.key),
                            child: Container(
                              height: 36,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(colors: entry.value),
                                borderRadius: BorderRadius.circular(12),
                                border: _coverTheme == entry.key
                                    ? Border.all(color: cs.onSurface, width: 2.5)
                                    : null,
                              ),
                              child: _coverTheme == entry.key
                                  ? const Icon(
                                      Icons.check_rounded,
                                      color: Colors.white,
                                      size: 18,
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),

        FilledButton.icon(
          key: const Key('onboarding_step1_next_btn'),
          onPressed: () {
            final check = PaliNameHelper.validatePaliName(_nameController.text);
            if (!check.isValid) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(_isMm ? check.reasonMm : check.reasonEn),
                ),
              );
              return;
            }
            setState(() => _step = 2);
          },
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          icon: const Icon(Icons.arrow_forward_rounded),
          label: Text(
            _t('ရှေ့ဆက်မည်', 'Continue'),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  // ── STEP 2: Fun Ice-Breaker Questions ─────────────────────────────────────
  Widget _buildStep2IceBreakers(ColorScheme cs) {
    const bioStarters = [
      'Ahaṃ Pāḷibhāsaṃ sikkhāmi.',
      'Tipiṭakadhammaṃ jānituṃ icchāmi.',
      'Kalyāṇamittehi saddhiṃ sallapituṃ icchāmi.',
      'Devasikaṃ Pāḷivākyaṃ likhituṃ vāyamāmi.',
      'Saddāñca atthañca sammā uggaṇhituṃ icchāmi.',
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        Text(
          _t('သင့်ရည်မှန်းချက်ကို ပြောပြပါ', 'Your Pāḷi Learning Journey'),
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _t(
            'ပါဠိဘာသာကို ဘာကြောင့် လေ့လာနေပါသလဲ? (တစ်ခုထက်ပို ရွေးနိုင်)',
            'Why are you learning Pāḷi? (Select all that apply)',
          ),
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13.5),
        ),
        const SizedBox(height: 14),

        for (final goal in kPaliLearningGoals)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => setState(() {
                if (_learningGoals.contains(goal)) {
                  if (_learningGoals.length > 1) _learningGoals.remove(goal);
                } else {
                  _learningGoals.add(goal);
                }
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: _learningGoals.contains(goal)
                      ? cs.primaryContainer.withValues(alpha: 0.65)
                      : cs.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _learningGoals.contains(goal)
                        ? cs.primary
                        : cs.outlineVariant,
                    width: _learningGoals.contains(goal) ? 1.6 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _goalIcon(goal),
                      color: _learningGoals.contains(goal)
                          ? cs.primary
                          : cs.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _goalLabel(goal),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    if (_learningGoals.contains(goal))
                      Icon(Icons.check_circle_rounded, color: cs.primary, size: 20),
                  ],
                ),
              ),
            ),
          ),

        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _t(
                    'တစ်နေ့ ဘယ်လောက်အချိန်ပေးနိုင်မလဲ?',
                    'Daily practice goal',
                  ),
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final mins in kPaliDailyGoalOptions)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: ChoiceChip(
                            label: Center(
                              child: Text(
                                mins == 5
                                    ? _t('၅ မိနစ်', '5 min')
                                    : mins == 15
                                        ? _t('၁၅ မိနစ်', '15 min')
                                        : _t('၃၀ မိနစ်+', '30+ min'),
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                            selected: _dailyGoalMinutes == mins,
                            onSelected: (_) =>
                                setState(() => _dailyGoalMinutes = mins),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _bioController,
                  maxLength: 140,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: _t('မိတ်ဆက်စကားတို (Bio)', 'Short Bio (Optional)'),
                    hintText: _formatPali('Ahaṃ Pāḷibhāsaṃ sikkhāmi.'),
                  ),
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final starter in bioStarters)
                      ActionChip(
                        label: Text(
                          _formatPali(starter),
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        onPressed: () => setState(
                          () => _bioController.text = _formatPali(starter),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 18),
        FilledButton.icon(
          key: const Key('onboarding_step2_next_btn'),
          onPressed: () => setState(() => _step = 3),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          icon: const Icon(Icons.quiz_rounded),
          label: Text(
            _t(
              'ပါဠိအဆင့် စစ်ဆေးကြည့်မည် (မေးခွန်း ၁၂ ခု)',
              'Take 3-Tier Pāḷi Level Check (12 Questions)',
            ),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  // ── STEP 3: 3-Tier, 9-Question Pāḷi Placement Quiz ────────────────────────
  Widget _buildStep3Quiz(ColorScheme cs) {
    final q = _kPlacementQuestions[_quizIndex];
    final prompt = _isMm ? q.promptMm : q.promptEn;
    final quote = _isMm ? q.paliMm : q.paliRoman;
    final options = _isMm ? q.optionsMm : q.optionsEn;
    final explain = _isMm ? q.explainMm : q.explainEn;
    final tierColor = _tierBadgeColor(q.tier);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: tierColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: tierColor.withValues(alpha: 0.45)),
              ),
              child: Text(
                '${_tierBadgeLabel(q.tier)} • ${_quizIndex + 1}/${_kPlacementQuestions.length}',
                style: TextStyle(
                  color: tierColor,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ),
            const Spacer(),
            TextButton(
              key: const Key('onboarding_skip_quiz_btn'),
              onPressed: _showSkipQuizSheet,
              child: Text(
                _t('ကျော်ပြီး ကိုယ်တိုင်ရွေးမည်', 'Skip Quiz'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  prompt,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (quote != '?') ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cs.secondaryContainer.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: cs.secondary.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Center(
                      child: Text(
                        quote,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: cs.onSurface,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        for (var i = 0; i < options.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _buildQuizOptionCard(cs, i, options[i], q.correctIndex),
          ),

        if (_selectedOption != null) ...[
          Container(
            margin: const EdgeInsets.only(top: 4, bottom: 12),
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
                    explain,
                    style: const TextStyle(fontSize: 13, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
          FilledButton.icon(
            key: const Key('onboarding_quiz_next_btn'),
            onPressed: _nextQuizQuestion,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.arrow_forward_rounded),
            label: Text(
              _quizIndex + 1 < _kPlacementQuestions.length
                  ? _t('နောက်မေးခွန်း', 'Next Question')
                  : _t('ရလဒ်ကြည့်မည်', 'See My Pāḷi Level'),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildQuizOptionCard(
    ColorScheme cs,
    int index,
    String label,
    int correctIndex,
  ) {
    final answered = _selectedOption != null;
    final isSelected = _selectedOption == index;
    final isCorrect = index == correctIndex;

    Color bg = cs.surface;
    Color border = cs.outlineVariant;
    IconData? trailing;
    Color? trailingColor;

    if (answered) {
      if (isCorrect) {
        bg = Colors.green.withValues(alpha: 0.14);
        border = Colors.green;
        trailing = Icons.check_circle_rounded;
        trailingColor = Colors.green;
      } else if (isSelected) {
        bg = cs.errorContainer.withValues(alpha: 0.6);
        border = cs.error;
        trailing = Icons.cancel_rounded;
        trailingColor = cs.error;
      }
    }

    return InkWell(
      key: Key('onboarding_quiz_opt_$index'),
      borderRadius: BorderRadius.circular(16),
      onTap: answered ? null : () => _selectQuizOption(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: border,
            width: answered && (isCorrect || isSelected) ? 1.8 : 1,
          ),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 13,
              backgroundColor: cs.surfaceContainerHighest,
              child: Text(
                String.fromCharCode(65 + index),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: cs.onSurface,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
              ),
            ),
            if (trailing != null) Icon(trailing, color: trailingColor, size: 22),
          ],
        ),
      ),
    );
  }

  // ── STEP 4: Celebration & Welcome Card ────────────────────────────────────
  Widget _buildStep4Welcome(ColorScheme cs) {
    final coverColors =
        kPaliCoverThemes[_coverTheme] ?? kPaliCoverThemes['saffron']!;
    final displayName = _nameController.text.trim().isEmpty
        ? (_isMm ? 'ပါဠိသင်ယူသူ' : 'Pāḷi Learner')
        : _nameController.text.trim();
    final age = int.tryParse(_ageController.text.trim());
    final vassa = isMonasticRole(_userRole)
        ? int.tryParse(_vassaController.text.trim())
        : null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
      children: [
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              _t('သာဓု! အားလုံးအဆင်သင့်ဖြစ်ပါပြီ', 'Sādhu! You are all set!'),
              style: TextStyle(
                color: cs.primary,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              colors: coverColors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: coverColors.first.withValues(alpha: 0.3),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              buildPaliAvatar(
                context: context,
                name: displayName,
                avatarIcon: _avatarIcon,
                avatarColor: coverColors.last.toARGB32(),
                avatarPhotoUrl: _avatarPhotoUrl,
                radius: 36,
              ),
              const SizedBox(height: 12),
              Text(
                PaliNameHelper.formatDisplayNameWithRole(
                  rawName: displayName,
                  userRole: _userRole,
                  isMyanmar: _isMm,
                ),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  _welcomeBadge(
                    Icons.workspace_premium_rounded,
                    _levelTitle(_assignedLevel),
                  ),
                  if (_userRole != 'unspecified')
                    _welcomeBadge(_roleIcon(_userRole), _roleLabel(_userRole)),
                  if (_showPersonalInfo && vassa != null)
                    _welcomeBadge(
                      Icons.calendar_today_rounded,
                      _t('$vassa ဝါ', '$vassa Vassa'),
                    ),
                  if (_showPersonalInfo && age != null)
                    _welcomeBadge(
                      Icons.cake_outlined,
                      _t('အသက် $age', 'Age $age'),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.auto_awesome_rounded,
                      color: Colors.amberAccent,
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _quizCompleted
                          ? _t(
                              'စစ်ဆေးချက် $_quizScore / ${_kPlacementQuestions.length} မှန် • +$_earnedStarterXp XP ရရှိ!',
                              'Quiz $_quizScore / ${_kPlacementQuestions.length} • +$_earnedStarterXp Starter XP!',
                            )
                          : _t(
                              '+$_earnedStarterXp စတင်ခြင်း XP လက်ဆောင် ရရှိပါပြီ!',
                              '+$_earnedStarterXp Starter XP unlocked!',
                            ),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        FilledButton.icon(
          key: const Key('onboarding_finish_btn'),
          onPressed: _savingFinal ? null : _completeOnboarding,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          icon: _savingFinal
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.forum_rounded),
          label: Text(
            _t('ပါဠိစကားပြောခန်းထဲ ဝင်မည်', 'Enter Pāḷi Chat'),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }

  Widget _welcomeBadge(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 14),
          const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Standalone 10-question Monthly Level-Up Exam targeting the next Pāḷi Scholar Rank.
/// Pass threshold: >= 8/10 (80%). Cooldown: 30 days (synced to Firestore).
class PaliLevelExamScreen extends StatefulWidget {
  final bool isMyanmar;
  final String currentLevel;

  const PaliLevelExamScreen({
    super.key,
    required this.isMyanmar,
    required this.currentLevel,
  });

  @override
  State<PaliLevelExamScreen> createState() => _PaliLevelExamScreenState();
}

class _PaliLevelExamScreenState extends State<PaliLevelExamScreen> {
  late final PaliRankMeta? _targetRank;
  late final List<_PlacementQuestion> _questions;
  int _index = 0;
  int? _selected;
  int _score = 0;

  @override
  void initState() {
    super.initState();
    _targetRank = nextPaliRank(widget.currentLevel);
    if (_targetRank == null) {
      _questions = const [];
      return;
    }
    final tier = _targetRank.tier;
    final pool = <_PlacementQuestion>[
      ..._kPlacementQuestions,
      ..._kEliteScholarQuestions,
    ];
    // Pick 10 progressively harder questions tailored to the target rank
    if (tier <= 2) {
      _questions = pool.take(10).toList();
    } else if (tier <= 4) {
      _questions = pool.skip(2).take(10).toList();
    } else {
      _questions = pool.skip(pool.length - 10).toList();
    }
  }

  void _pick(int idx) {
    if (_selected != null) return;
    final correct = idx == _questions[_index].correctIndex;
    setState(() {
      _selected = idx;
      if (correct) _score++;
    });
  }

  void _next() {
    if (_index + 1 < _questions.length) {
      setState(() {
        _index++;
        _selected = null;
      });
    } else {
      final passNeeded = (_questions.length * 0.8).ceil(); // 8/10
      final passed = _score >= passNeeded && _targetRank != null;
      final earnedLevel = passed
          ? _targetRank.id
          : normalizePaliLevel(widget.currentLevel);
      Navigator.of(context).pop((level: earnedLevel, score: _score));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final cs = Theme.of(context).colorScheme;
    if (_targetRank == null || _questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: Text(isMm ? 'လစဉ်စာမေးပွဲ' : 'Monthly Exam'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              isMm
                  ? 'သင်သည် အမြင့်ဆုံးအဆင့်သို့ ရောက်ရှိပြီး ဖြစ်ပါသည်။'
                  : 'You have already reached the highest rank.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    final q = _questions[_index];
    final options = isMm ? q.optionsMm : q.optionsEn;
    final quote = isMm ? q.paliMm : q.paliRoman;
    final targetLabel = _targetRank.label(isMm);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isMm
              ? 'လစဉ်စာမေးပွဲ (${_index + 1}/${_questions.length})'
              : 'Monthly Exam (${_index + 1}/${_questions.length})',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          if (targetLabel.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Color(_targetRank.colorValue).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Color(_targetRank.colorValue).withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _targetRank.icon,
                    size: 18,
                    color: Color(_targetRank.colorValue),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isMm
                          ? 'ရည်မှန်းအဆင့် — $targetLabel (အောင်မှတ် ၈/၁၀)'
                          : 'Target Rank: $targetLabel (Pass: 8/10)',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: Color(_targetRank.colorValue),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: (_index + 1) / _questions.length,
              minHeight: 7,
              backgroundColor: cs.surfaceContainerHighest,
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isMm ? q.promptMm : q.promptEn,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (quote != '?') ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: cs.secondaryContainer.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: cs.secondary.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Center(
                        child: Text(
                          quote,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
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
                        : i == q.correctIndex
                            ? Colors.green.withValues(alpha: 0.14)
                            : _selected == i
                                ? cs.errorContainer.withValues(alpha: 0.6)
                                : cs.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _selected == null
                          ? cs.outlineVariant
                          : i == q.correctIndex
                              ? Colors.green
                              : _selected == i
                                  ? cs.error
                                  : cs.outlineVariant,
                      width: _selected != null &&
                              (i == q.correctIndex || _selected == i)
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
                      if (_selected != null && i == q.correctIndex)
                        const Icon(
                          Icons.check_circle_rounded,
                          color: Colors.green,
                        )
                      else if (_selected == i && i != q.correctIndex)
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
              child: Text(
                isMm ? q.explainMm : q.explainEn,
                style: const TextStyle(fontSize: 13),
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
                _index + 1 < _questions.length
                    ? (isMm ? 'နောက်မေးခွန်း' : 'Next Question')
                    : (isMm ? 'ရလဒ်ကြည့်မည်' : 'See Result'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
