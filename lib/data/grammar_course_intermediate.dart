import '../models/grammar_course_models.dart';

/// Intermediate Level (အလယ်အလတ်အဆင့်) — 9 structured lessons extending the
/// Stem + Ending method to Participles, Voice, Pronouns, Suffixes, and Sandhi.
const List<GrammarLesson> kIntermediateGrammarLessons = [
  // ── Lesson 1 ──
  GrammarLesson(
    id: 'inter_01',
    level: GrammarLevel.intermediate,
    order: 1,
    titleMm: 'ပြုပြီးကိစ္စပြ ပုဗ္ဗကာလကြိယာ (-tvā / -ya)',
    titleEn: 'Absolutive / Gerund (-tvā / -tvāna / -ya)',
    subtitleMm: '"...ပြီး၍ / ...ပြီးနောက်" ဝါကျနှစ်ခုကို တစ်ကြောင်းတည်းတွဲနည်း',
    subtitleEn: 'Linking Actions Together ("Having done X, he did Y")',
    formulaMm: 'ဓာတ်/Stem + -tvā (သို့) ဥပသာရ + ဓာတ် + -ya  =  "...ပြီး၍" (ဝိဘတ်မပြောင်း)',
    formulaEn: 'Verb Stem + -tvā  |  Prefix + Root + -ya  = "Having ...ed" (Indeclinable)',
    conceptMm:
        'ပါဠိဝါကျများတွင် လုပ်ဆောင်ချက်တစ်ခုပြီးမှ နောက်တစ်ခုဆက်လုပ်ပုံ ("သွားပြီး၍၊ စားပြီးနောက်") ကိုပြရန် `-tvā` (သို့မဟုတ် ရှေ့မှ ဥပသာရပါလျှင် `-ya`) ကို သုံးပါသည်။ '
        'အလွန်လွယ်ကူသောအချက်မှာ ဤပုဒ်များသည် လိင်/ဝိဘတ်/ဝုစ် လုံးဝမပြောင်းလဲဘဲ ကတ္တားမည်သူဖြစ်စေ တစ်ပုံစံတည်း သုံးနိုင်ခြင်းဖြစ်ပါသည်။',
    conceptEn:
        'The Absolutive (Gerund) expresses an action completed before the main verb ("having gone, having eaten"). '
        'Best of all, it is completely indeclinable—the same form works for singular, plural, masculine, or feminine subjects!',
    endingTableTitleMm: 'ပုဗ္ဗကာလ (-tvā / -ya) တည်ဆောက်ပုံ ဇယား',
    endingTableTitleEn: 'Absolutive (-tvā / -ya) Formation Table',
    endingRows: [
      GrammarEndingRow(
        labelMm: 'ရိုးရိုး -tvā',
        labelEn: 'Regular -tvā',
        ending: '-tvā',
        baseStem: 'gam / su / dā',
        resultMm: 'ဂန္တွာ / သုတွာ / ဒတွာ',
        resultRoman: 'gantvā / sutvā / datvā',
        meaningMm: 'သွားပြီး၍ / ကြားပြီး၍ / ပေးပြီး၍',
        meaningEn: 'having gone / heard / given',
      ),
      GrammarEndingRow(
        labelMm: '-i- ခံသော -itvā',
        labelEn: 'Connecting -itvā',
        ending: '-itvā',
        baseStem: 'pac / vand / bhuñj',
        resultMm: 'ပစိတွာ / ဝန္ဒိတွာ / ဘုဉ္ဇိတွာ',
        resultRoman: 'pacitvā / vanditvā / bhuñjitvā',
        meaningMm: 'ချက်ပြီး၍ / ရှိခိုးပြီး၍ / စားပြီး၍',
        meaningEn: 'having cooked / paid homage / eaten',
      ),
      GrammarEndingRow(
        labelMm: 'ဥပသာရ + -ya',
        labelEn: 'Prefix + -ya',
        ending: '-ya / -cca',
        baseStem: 'ā-dā / upa-gam',
        resultMm: 'အာဒါယ / ဥပသင်္ကမိတွာ',
        resultRoman: 'ādāya / upasaṅkamitvā',
        meaningMm: 'ယူပြီး၍ / ချဉ်းကပ်ပြီး၍',
        meaningEn: 'having taken / having approached',
      ),
      GrammarEndingRow(
        labelMm: 'အထူးသုံးများ',
        labelEn: 'High-Frequency Forms',
        ending: '-svā / -tvā',
        baseStem: 'dis / kar / ñā',
        resultMm: 'ဒိသွာ / ကတွာ / ဉတွာ',
        resultRoman: 'disvā / katvā / ñatvā',
        meaningMm: 'မြင်ပြီး၍ / ပြုပြီး၍ / သိပြီး၍',
        meaningEn: 'having seen / done / known',
      ),
    ],
    examples: [
      GrammarExampleSentence(
        paliMm: 'ဘိက္ခု ဗုဒ္ဓံ ဝန္ဒိတွာ ဧကမန္တံ နိသီဒိ။',
        paliRoman: 'Bhikkhu buddhaṃ vanditvā ekamantaṃ nisīdi.',
        meaningMm: 'ရဟန်းသည် မြတ်စွာဘုရားကို ရှိခိုးပြီး၍ တစ်ခုသောနေရာ၌ ထိုင်နေခဲ့၏။',
        meaningEn: 'Having paid homage to the Buddha, the monk sat down to one side.',
        breakdownMm: 'vand-itvā (ရှိခိုးပြီး၍) → nisīdi (ထိုင်ခဲ့၏)',
        breakdownEn: 'vanditvā (action 1) → nisīdi (main action)',
      ),
      GrammarExampleSentence(
        paliMm: 'မယံ ဘတ္တံ ဘုဉ္ဇိတွာ ဝိဟာရံ ဂမိဿာမ။',
        paliRoman: 'Mayaṃ bhattaṃ bhuñjitvā vihāraṃ gamissāma.',
        meaningMm: 'ငါတို့သည် ထမင်းစားပြီးနောက် ကျောင်းသို့ သွားကြမည်။',
        meaningEn: 'Having eaten food, we will go to the monastery.',
        breakdownMm: 'bhuñjitvā သည် ဗဟုဝုစ် Mayaṃ နှင့်လည်း ပုံစံမပြောင်းပါ',
        breakdownEn: 'bhuñjitvā stays unchanged even with plural Mayaṃ',
      ),
    ],
    tipMm:
        'သုတ္တန်တိုင်းလိုလိုမှာ `upasaṅkamitvā` (ချဉ်းကပ်ပြီး၍)၊ `abhivādetvā` (ရှိခိုးပြီး၍)၊ `sutvā` (ကြားပြီး၍) တွေကို တွေ့ရပါမယ်။ `-tvā` တွေ့တိုင်း "...ပြီး၍" ဟု ချက်ချင်းကောက်ပါ။',
    tipEn:
        'In Suttas, you will constantly see chains of -tvā verbs leading up to one final finite verb at the end of the sentence!',
    quizzes: [
      GrammarMiniQuiz(
        questionMm: '"တရားတော်ကို နာကြားပြီး၍" (having heard the Dhamma) ကို ရွေးပါ။',
        questionEn: 'Choose the Pāḷi for "having heard the Dhamma".',
        options: ['dhammaṃ suṇāti', 'dhammaṃ sutvā', 'dhammaṃ sotuṃ', 'dhammaṃ sutaṃ'],
        correctIndex: 1,
        explanationMm: '√su (ကြားသည်) + -tvā = sutvā (ကြားပြီး၍) ဖြစ်ပါသည်။',
        explanationEn: 'sutvā is the Absolutive of √su ("having heard").',
      ),
      GrammarMiniQuiz(
        questionMm: '"disvā" ၏ အဓိပ္ပာယ်မှာ အဘယ်နည်း။',
        questionEn: 'What does "disvā" mean?',
        options: ['ပေးပြီး၍', 'ပြုပြီး၍', 'မြင်ပြီး၍', 'သွားပြီး၍'],
        correctIndex: 2,
        explanationMm: 'disvā သည် √dis (မြင်သည်) ၏ ပုဗ္ဗကာလပုံစံ ("မြင်ပြီး၍") ဖြစ်ပါသည်။',
        explanationEn: 'disvā is the high-frequency absolutive of √dis ("having seen").',
      ),
    ],
  ),

  // ── Lesson 2 ──
  GrammarLesson(
    id: 'inter_02',
    level: GrammarLevel.intermediate,
    order: 2,
    titleMm: 'ရည်ရွယ်ချက်ပြ ကြိယာ (Infinitive: -tuṃ)',
    titleEn: 'Infinitive of Purpose (-tuṃ / -ituṃ)',
    subtitleMm: '"...ခြင်းငှာ / ...ဖို့ / ...ရန်" နှင့် icchati / sakkoti တွဲသုံးနည်း',
    subtitleEn: '"To do / In order to" + Auxiliary Verbs (icchati, sakkoti)',
    formulaMm: 'ဓာတ်/Stem + -tuṃ / -ituṃ  =  "...ရန် / ...ခြင်းငှာ" (ဝိဘတ်မပြောင်း)',
    formulaEn: 'Root/Stem + -tuṃ / -ituṃ = "to [verb] / in order to" (Indeclinable)',
    conceptMm:
        'ရည်ရွယ်ချက် ("နားထောင်ရန် / သွားဖို့ / ချက်ခြင်းငှာ") ကိုပြရန် `-tuṃ` (သို့မဟုတ် `-ituṃ`) ကို ဓာတ်နောက်မှ ကပ်သုံးပါသည်။ '
        'ဤပုဒ်သည်လည်း ဝိဘတ်မပြောင်းပါ။ အထူးသဖြင့် `icchati` (အလိုရှိ၏)၊ `sakkoti` (စွမ်းနိုင်၏)၊ `ārabhati` (အားထုတ်၏) စသော ကြိယာများနှင့် အမြဲတွဲသုံးလေ့ရှိပါသည်။',
    conceptEn:
        'The Infinitive (-tuṃ / -ituṃ) expresses purpose ("in order to...") or pairs with helper verbs like icchati (wants to), sakkoti (is able to), and labhati (gets to). Like -tvā, it never changes its ending.',
    endingTableTitleMm: 'Infinitive (-tuṃ / -ituṃ) နှင့် တွဲဖက်ကြိယာ ဇယား',
    endingTableTitleEn: 'Infinitive Forms & Common Helper Verbs',
    endingRows: [
      GrammarEndingRow(
        labelMm: 'ရိုးရိုး -tuṃ',
        labelEn: 'Direct -tuṃ',
        ending: '-tuṃ',
        baseStem: 'gam / dā / su / kar',
        resultMm: 'ဂန္တုံ / ဒါတုံ / သောတုံ / ကာတုံ',
        resultRoman: 'gantuṃ / dātuṃ / sotuṃ / kātuṃ',
        meaningMm: 'သွားရန် / ပေးရန် / နားထောင်ရန် / ပြုရန်',
        meaningEn: 'to go / to give / to hear / to do',
      ),
      GrammarEndingRow(
        labelMm: '-i- ခံသော -ituṃ',
        labelEn: 'Connecting -ituṃ',
        ending: '-ituṃ',
        baseStem: 'pac / pass / vand',
        resultMm: 'ပစိတုံ / ပဿိတုံ / ဝန္ဒိတုံ',
        resultRoman: 'pacituṃ / passituṃ / vandituṃ',
        meaningMm: 'ချက်ရန် / ဖူးမြင်ရန် / ရှိခိုးရန်',
        meaningEn: 'to cook / to see / to venerate',
      ),
      GrammarEndingRow(
        labelMm: 'တွဲဖက်ကြိယာ ၃ ခု',
        labelEn: '3 Key Helper Verbs',
        ending: '-tuṃ + V',
        baseStem: 'icch / sak / labh',
        resultMm: 'ဣစ္ဆတိ / သက္ကောတိ / လဘတိ',
        resultRoman: 'icchati / sakkoti / labhati',
        meaningMm: 'အလိုရှိ၏ / စွမ်းနိုင်၏ / ရ၏',
        meaningEn: 'wants to / is able to / gets to',
      ),
    ],
    examples: [
      GrammarExampleSentence(
        paliMm: 'အဟံ ဓမ္မံ သောတုံ ဣစ္ဆာမိ။',
        paliRoman: 'Ahaṃ dhammaṃ sotuṃ icchāmi.',
        meaningMm: 'ငါသည် တရားတော်ကို နာယူလို၏ (နာယူရန် အလိုရှိ၏)။',
        meaningEn: 'I want to listen to the Dhamma.',
        breakdownMm: 'so-tuṃ (နာယူရန်) + icchāmi (အလိုရှိ၏)',
        breakdownEn: 'sotuṃ (Infinitive) + icchāmi (want)',
      ),
      GrammarExampleSentence(
        paliMm: 'ပုရိသော ဗုဒ္ဓံ ပဿိတုံ ဝိဟာရံ အဂစ္ဆိ။',
        paliRoman: 'Puriso buddhaṃ passituṃ vihāraṃ agacchi.',
        meaningMm: 'ယောက်ျားသည် မြတ်စွာဘုရားကို ဖူးမြင်ရန် ကျောင်းသို့ သွားခဲ့၏။',
        meaningEn: 'The man went to the monastery in order to see the Buddha.',
        breakdownMm: 'pass-ituṃ = ရည်ရွယ်ချက်ပြ ("ဖူးမြင်ရန်")',
        breakdownEn: 'passituṃ = Infinitive of purpose',
      ),
    ],
    tipMm:
        '`-tvā` ("ပြီး၍") နှင့် `-tuṃ` ("ရန်/ဖို့") နှစ်ခုသည် အလွန်တူညီစွာ ဖွဲ့စည်းထားပါသည် — `gantvā / gantuṃ`, `datvā / dātuṃ`, `pacitvā / pacituṃ` ဟု အတွဲလိုက်မှတ်လျှင် တစ်ခါတည်း ၂ မျိုးလုံး ရသွားပါမည်။',
    tipEn:
        'Learn -tvā and -tuṃ in pairs: gantvā/gantuṃ (having gone / to go), pacitvā/pacituṃ (having cooked / to cook)!',
    quizzes: [
      GrammarMiniQuiz(
        questionMm: '"ငါသည် အလှူပေးနိုင်၏" (I am able to give alms) ကို မှန်ကန်စွာ ရွေးပါ။',
        questionEn: 'Choose the Pāḷi for "I am able to give alms."',
        options: [
          'Ahaṃ dānaṃ datvā sakkomi.',
          'Ahaṃ dānaṃ dātuṃ sakkomi.',
          'Ahaṃ dānaṃ dassāmi sakkomi.',
          'Ahaṃ dānaṃ dātā sakkomi.',
        ],
        correctIndex: 1,
        explanationMm: 'sakkoti/sakkomi (စွမ်းနိုင်၏) သည် -tuṃ Infinitive (dātuṃ) နှင့် တွဲသုံးရပါသည်။',
        explanationEn: 'sakkomi pairs with the Infinitive dātuṃ ("to give").',
      ),
      GrammarMiniQuiz(
        questionMm: '"kātuṃ" ၏ အဓိပ္ပာယ်မှာ အဘယ်နည်း။',
        questionEn: 'What does "kātuṃ" mean?',
        options: ['ပြုပြီး၍', 'ပြုရန် / ပြုခြင်းငှာ', 'ပြုနေသော', 'ပြုခဲ့၏'],
        correctIndex: 1,
        explanationMm: 'kātuṃ သည် √kar (ပြုသည်) + -tuṃ ဖြစ်ပြီး "ပြုရန်/ပြုခြင်းငှာ" ဟု အနက်ထွက်ပါသည်။',
        explanationEn: 'kātuṃ is the Infinitive of √kar ("to do / to make").',
      ),
    ],
  ),

  // ── Lesson 3 ──
  GrammarLesson(
    id: 'inter_03',
    level: GrammarLevel.intermediate,
    order: 3,
    titleMm: 'ပစ္စုပ္ပန် ကိတ်ပုဒ် (Present Participle: -nta / -māna)',
    titleEn: 'Present Participle (-nta / -māna)',
    subtitleMm: '"...နေသော / ...နေစဉ်" (ဂစ္ဆန္တော၊ ပစမာနာ)',
    subtitleEn: 'Ongoing Action Adjectives ("going / while cooking")',
    formulaMm: 'ကြိယာ Stem + -nta / -māna + နာမ်ဝိဘတ် Ending (လိင်/ဝိဘတ်/ဝုစ် ကတ္တားနှင့် ညှိပါ)',
    formulaEn: 'Verb Stem + -nta / -māna + Noun Ending (agrees with the noun it describes)',
    conceptMm:
        'လက်ရှိဖြစ်ပျက်နေဆဲ လုပ်ဆောင်ချက် ("သွားနေသော၊ တရားဟောနေစဉ်") ကိုပြရန် ကြိယာ Stem နောက်မှာ **`-nta`** သို့မဟုတ် **`-māna`** ကပ်ပေးရပါသည်။ '
        'ဤပုဒ်သည် ဝိသေသန (Adjective) ကဲ့သို့ အလုပ်လုပ်သဖြင့် မိမိအထူးပြုသော နာမ်ပုဒ်၏ လိင်၊ ဝိဘတ်၊ ဝုစ် အတိုင်း Ending လိုက်ပြောင်းပေးရပါသည်။',
    conceptEn:
        'Present Participles (-nta / -māna) work like English "-ing" ("going", "while preaching"). '
        'Because they act like adjectives, they take noun endings to match the Gender, Case, and Number of the person performing the action.',
    endingTableTitleMm: '-nta နှင့် -māna ဝိဘတ်ပြောင်းပုံ ဇယား',
    endingTableTitleEn: 'Present Participle Endings (-nta / -māna)',
    endingRows: [
      GrammarEndingRow(
        labelMm: 'ပုလ္လိင် ကတ္တား (ဧ / ဗ)',
        labelEn: 'Masc. Nom. (Sg. / Pl.)',
        ending: '-nto / -ntā',
        baseStem: 'gaccha-',
        resultMm: 'ဂစ္ဆန္တော (ဂစ္ဆံ) / ဂစ္ဆန္တာ',
        resultRoman: 'gacchanto (gacchaṃ) / gacchantā',
        meaningMm: 'သွားနေသော (သူ / သူတို့)',
        meaningEn: 'going (masc. sg. / pl.)',
      ),
      GrammarEndingRow(
        labelMm: 'ဣတ္ထိလိင် ကတ္တား (ဧ)',
        labelEn: 'Fem. Nom. (Sg.)',
        ending: '-ntī / -mānā',
        baseStem: 'paca-',
        resultMm: 'ပစန္တီ / ပစမာနာ',
        resultRoman: 'pacantī / pacamānā',
        meaningMm: 'ချက်နေသော (မိန်းမ)',
        meaningEn: 'cooking (fem. sg.)',
      ),
      GrammarEndingRow(
        labelMm: 'နပုလ္လိင် ကတ္တား (ဧ)',
        labelEn: 'Neut. Nom. (Sg.)',
        ending: '-ntaṃ / -mānaṃ',
        baseStem: 'pata-',
        resultMm: 'ပတန္တံ / ပတမာနံ',
        resultRoman: 'patantaṃ / patamānaṃ',
        meaningMm: 'ကျနေသော (အသီး)',
        meaningEn: 'falling (neut. sg.)',
      ),
      GrammarEndingRow(
        labelMm: 'ကံ/တတိယာ/သတ္တမီ (M)',
        labelEn: 'Acc. / Inst. / Loc. (M)',
        ending: '-ntaṃ / -ntena / -nte',
        baseStem: 'dese-',
        resultMm: 'ဒေသေန္တံ / ဒေသေန္တေ',
        resultRoman: 'desentaṃ / desente',
        meaningMm: 'ဟောနေသောသူကို / ဟောနေစဉ်၌',
        meaningEn: 'teaching (Acc.) / while teaching (Loc.)',
      ),
    ],
    examples: [
      GrammarExampleSentence(
        paliMm: 'ပုရိသော ဂါမံ ဂစ္ဆန္တော ဗုဒ္ဓံ ပဿိ။',
        paliRoman: 'Puriso gāmaṃ gacchanto buddhaṃ passi.',
        meaningMm: 'ယောက်ျားသည် ရွာသို့ သွားနေစဉ် မြတ်စွာဘုရားကို ဖူးမြင်ခဲ့၏။',
        meaningEn: 'While going to the village, the man saw the Buddha.',
        breakdownMm: 'Puriso (M Nom Sg) ↔ gacchanto (M Nom Sg)',
        breakdownEn: 'gacchanto agrees with Puriso in Gender, Case, Number',
      ),
      GrammarExampleSentence(
        paliMm: 'ကညာ ယာဂုံ ပစမာနာ ဂီတံ ဂါယတိ။',
        paliRoman: 'Kaññā yāguṃ pacamānā gītaṃ gāyati.',
        meaningMm: 'မိန်းကလေးသည် ယာဂုချက်နေစဉ် သီချင်းဆိုနေ၏။',
        meaningEn: 'While cooking porridge, the girl sings a song.',
        breakdownMm: 'Kaññā (F Nom Sg) ↔ pacamānā (F Nom Sg)',
        breakdownEn: 'pacamānā takes feminine -ā to match Kaññā',
      ),
    ],
    tipMm:
        'စကားလုံးထဲမှာ `-nt-` (`gacchanto, suṇantā, pacantī`) သို့မဟုတ် `-mān-` (`pacamānā, nisīdamāno`) တွေ့တာနဲ့ "...နေသော / ...နေစဉ်" (Present Participle) မှန်း ချက်ချင်းမှတ်မိနိုင်ပါတယ်။',
    tipEn:
        'Spot "-nt-" or "-mān-" inside a declined word and immediately translate it as "-ing / while ...ing"!',
    quizzes: [
      GrammarMiniQuiz(
        questionMm: '"မိန်းကလေးသည် တရားနာနေစဉ် ဝမ်းမြောက်၏" တွင် ကွက်လပ်ဖြည့်ပါ — Kaññā dhammaṃ ____ modati.',
        questionEn: 'Complete: "Kaññā dhammaṃ ____ modati." (The girl rejoices while listening to the Dhamma.)',
        options: ['suṇanto', 'suṇantī', 'suṇantā', 'suṇantaṃ'],
        correctIndex: 1,
        explanationMm: 'Kaññā သည် ဣတ္ထိလိင် ဧကဝုစ်ဖြစ်၍ -ntī (suṇantī) နှင့် ညှိပေးရပါမည်။',
        explanationEn: 'Kaññā is Feminine Singular, so the participle must be suṇantī.',
      ),
      GrammarMiniQuiz(
        questionMm: '"gacchantā bhikkhavo" ၏ အဓိပ္ပာယ်မှာ အဘယ်နည်း။',
        questionEn: 'What does "gacchantā bhikkhavo" mean?',
        options: ['သွားခဲ့သော ရဟန်း', 'သွားနေကြသော ရဟန်းတို့', 'သွားပြီး၍', 'သွားရန်'],
        correctIndex: 1,
        explanationMm: 'gacchantā သည် ဗဟုဝုစ် ပစ္စုပ္ပန်ကိတ်ပုဒ် ဖြစ်ပြီး bhikkhavo (ရဟန်းတို့) ကို အထူးပြုပါသည်။',
        explanationEn: 'gacchantā (Masc. Nom. Pl.) modifies bhikkhavo ("the monks who are going").',
      ),
    ],
  ),

  // ── Lesson 4 ──
  GrammarLesson(
    id: 'inter_04',
    level: GrammarLevel.intermediate,
    order: 4,
    titleMm: 'အတိတ် ကမ္မကိတ်ပုဒ် (Past Passive Participle: -ta / -ita / -na)',
    titleEn: 'Past Participle (-ta / -ita / -na) & Passive Sentences',
    subtitleMm: 'ကံဝါကျတည်ဆောက်ပုံ (Mayā bhattaṃ bhuñjitaṃ) နှင့် အတိတ်ဝိသေသန',
    subtitleEn: 'How Pāḷi Builds Past Passive Sentences ("By me, food was eaten")',
    formulaMm: 'ကတ္တား (တတိယာ -ena/mayā) + ကံ (ပထမာ) + PPP (-ta/-ita, ကံနှင့် လိင်/ဝုစ်ညှိ)',
    formulaEn: 'Agent (Instrumental) + Patient (Nominative) + PPP (-ta/-ita agreeing with Patient)',
    conceptMm:
        'ပါဠိစာပေတွင် အတိတ်ကာလကို ပြောရာ၌ Past Passive Participle (`-ta / -ita / -na`) ကို အလွန်အသုံးများပါသည်။ '
        'ကံပါသောကြိယာ (Transitive — ဥပမာ ချက်သည်၊ ဟောသည်၊ စားသည်) တွင် ပြုလုပ်သူကို **တတိယာဝိဘတ်** ဖြင့်ထားပြီး၊ အပြုခံရသောအရာကို **ပထမာဝိဘတ်** ဖြင့်ထားကာ PPP ကို အပြုခံရသောအရာနှင့် လိင်/ဝုစ်ညှိပေးရသည် — ဥပမာ `Buddhena dhammo desito` (မြတ်စွာဘုရားသည် တရားကို ဟောတော်မူအပ်ပြီ)။ '
        'ကံမလိုသောကြိယာ (Intransitive — ဥပမာ `gato` သွားပြီ၊ `thito` ရပ်ပြီ) တွင်မူ ကတ္တားနှင့် တိုက်ရိုက်ညှိနိုင်သည် (`So gāmaṃ gato`)။',
    conceptEn:
        'The Past Participle (-ta / -ita / -na) is everywhere in Pāḷi. '
        'With transitive verbs, it is passive: put the doer in Instrumental (Buddhena), the object in Nominative (dhammo), and match the PPP to the object (desito). '
        'With intransitive verbs of motion/state (gata, ṭhita, nisinna), it is active and matches the subject (So gāmaṃ gato = He went to the village).',
    endingTableTitleMm: 'အသုံးအများဆုံး PPP (-ta / -ita / -na) ပုံစံများ',
    endingTableTitleEn: 'High-Frequency Past Participles (-ta / -ita / -na)',
    endingRows: [
      GrammarEndingRow(
        labelMm: '-ita ပုံစံ (အများဆုံး)',
        labelEn: 'Regular -ita',
        ending: '-ito / -itā / -itaṃ',
        baseStem: 'dese / pac / bhās',
        resultMm: 'ဒေသိတော / ပစိတံ / ဘာသိတံ',
        resultRoman: 'desito / pacitaṃ / bhāsitaṃ',
        meaningMm: 'ဟောအပ်ပြီး / ချက်အပ်ပြီး / ပြောအပ်ပြီး',
        meaningEn: 'preached / cooked / spoken',
      ),
      GrammarEndingRow(
        labelMm: '-ta ပုံစံ',
        labelEn: 'Direct -ta',
        ending: '-to / -tā / -taṃ',
        baseStem: 'gam / su / kar',
        resultMm: 'ဂတော / သုတံ / ကတံ',
        resultRoman: 'gato / sutaṃ / kataṃ',
        meaningMm: 'သွားပြီး / ကြားအပ်ပြီး / ပြုအပ်ပြီး',
        meaningEn: 'gone / heard / done',
      ),
      GrammarEndingRow(
        labelMm: '-na ပုံစံ',
        labelEn: '-na Form',
        ending: '-nno / -nnā / -nnaṃ',
        baseStem: 'ni-sad / dā / chid',
        resultMm: 'နိသိန္နော / ဒိန္နံ / ဆိန္နံ',
        resultRoman: 'nisinno / dinnaṃ / chinnaṃ',
        meaningMm: 'ထိုင်နေပြီး / ပေးအပ်ပြီး / ဖြတ်အပ်ပြီး',
        meaningEn: 'seated / given / cut',
      ),
    ],
    examples: [
      GrammarExampleSentence(
        paliMm: 'မယာ ဘတ္တံ ဘုဉ္ဇိတံ။',
        paliRoman: 'Mayā bhattaṃ bhuñjitaṃ.',
        meaningMm: 'ငါသည် ထမင်းစားပြီးပြီ (ငါ့အားဖြင့် ထမင်းကို စားအပ်ပြီ)။',
        meaningEn: 'The food has been eaten by me (I ate the food).',
        breakdownMm: 'Mayā (တတိယာ) + bhattaṃ (N Nom) ↔ bhuñjitaṃ (N Nom)',
        breakdownEn: 'Agent in Inst. + Object & PPP in Neut. Nom. Sg.',
      ),
      GrammarExampleSentence(
        paliMm: 'ဗုဒ္ဓေန ဓမ္မော ဒေသိတော။',
        paliRoman: 'Buddhena dhammo desito.',
        meaningMm: 'မြတ်စွာဘုရားသည် တရားတော်ကို ဟောတော်မူခဲ့ပြီ။',
        meaningEn: 'The Dhamma was taught by the Buddha.',
        breakdownMm: 'Buddhena (တတိယာ) + dhammo (M) ↔ desito (M)',
        breakdownEn: 'desito matches masculine dhammo',
      ),
      GrammarExampleSentence(
        paliMm: 'ဧဝံ မေ သုတံ။',
        paliRoman: 'Evaṃ me sutaṃ.',
        meaningMm: 'ဤသို့ အကျွန်ုပ် ကြားနာခဲ့ရပါ၏။',
        meaningEn: 'Thus have I heard.',
        breakdownMm: 'me (တတိယာ-ငါဖြင့်) + sutaṃ (ကြားအပ်ပြီ)',
        breakdownEn: 'Classic Sutta opening using PPP sutaṃ!',
      ),
    ],
    tipMm:
        'သတိပြုရန် — "ငါ ထမင်းစားပြီးပြီ" ကို `Ahaṃ bhattaṃ bhuñjito` ဟု မရေးဘဲ `Mayā bhattaṃ bhuñjitaṃ` (ကံဝါကျ) သို့မဟုတ် `Ahaṃ bhattaṃ bhuñjiṃ` (အတိတ်ကြိယာ) ဟု ရေးမှ သဒ္ဒါမှန်ကန်ပါသည်။',
    tipEn:
        'Watch out! For transitive verbs like "eat", use Instrumental + Nominative ("Mayā bhattaṃ bhuñjitaṃ"), NOT "Ahaṃ bhattaṃ bhuñjito".',
    quizzes: [
      GrammarMiniQuiz(
        questionMm: '"မြတ်စွာဘုရားသည် တရားတော်ကို ဟောတော်မူပြီ" (PPP သုံး၍) မှန်ကန်သောဝါကျကို ရွေးပါ။',
        questionEn: 'Choose the grammatically correct PPP sentence for "The Dhamma was taught by the Buddha."',
        options: [
          'Buddho dhammaṃ desito.',
          'Buddhena dhammo desito.',
          'Buddhena dhammaṃ desitaṃ.',
          'Buddhassa dhammo desito.',
        ],
        correctIndex: 1,
        explanationMm: 'ပြုလုပ်သူ Buddhena (တတိယာ) + အဟောခံ dhammo (ပထမာ-ပု) + desito (ပထမာ-ပု) ဖြစ်ရပါမည်။',
        explanationEn: 'Agent takes Instrumental (Buddhena), and desito agrees with dhammo.',
      ),
      GrammarMiniQuiz(
        questionMm: 'သုတ္တန်အစ "Evaṃ me sutaṃ" တွင် "sutaṃ" သည် မည်သည့်ပုဒ်ဖြစ်သနည်း။',
        questionEn: 'In "Evaṃ me sutaṃ", what grammatical form is "sutaṃ"?',
        options: ['Present Participle', 'Past Passive Participle (PPP)', 'Infinitive', 'Absolutive'],
        correctIndex: 1,
        explanationMm: 'sutaṃ သည် √su + -ta (Neuter Nom. Sg. PPP — "ကြားအပ်ပြီ") ဖြစ်ပါသည်။',
        explanationEn: 'sutaṃ is the Neuter Nom. Sg. Past Passive Participle of √su.',
      ),
    ],
  ),

  // ── Lesson 5 ──
  GrammarLesson(
    id: 'inter_05',
    level: GrammarLevel.intermediate,
    order: 5,
    titleMm: 'အနာဂတ် ကမ္မကိတ်ပုဒ် (Future Passive Participle: -tabba / -anīya)',
    titleEn: 'Future Passive Participle / Gerundive (-tabba / -anīya)',
    subtitleMm: '"...အပ်သော / ...သင့်သော" (ကာတဗ္ဗံ၊ ပူဇနေယျော)',
    subtitleEn: 'Expressing Duty & Worthiness ("should be done / worthy of")',
    formulaMm: 'ဓာတ် + -tabba / -anīya  =  "...အပ်၏ / ...သင့်၏" (ကတ္တားကို တတိယာဖြင့် ထားပါ)',
    formulaEn: 'Root + -tabba / -anīya = "ought to be / worthy of" (Agent in Instrumental)',
    conceptMm:
        'ပြုသင့်ပြုထိုက်သော၊ ရှုအပ်သော၊ ပူဇော်ထိုက်သော အနက် ("...အပ်၏ / ...သင့်၏ / ...ထိုက်၏") ကိုပြရန် **`-tabba`** သို့မဟုတ် **`-anīya` (`-eyya`)** ပစ္စည်းကို သုံးပါသည်။ '
        'PPP ကဲ့သို့ပင် ပြုလုပ်ရမည့်သူကို တတိယာဝိဘတ် (`tayā / purisena`) ဖြင့်ထားပြီး၊ `-tabba` ပုဒ်ကို အပြုခံရမည့် နာမ်နှင့် လိင်/ဝုစ် ညှိပေးရပါသည်။',
    conceptEn:
        'The Gerundive (-tabba / -anīya / -ya) expresses obligation ("must/should be done") or worthiness ("worthy of"). '
        'Just like PPP, the person who should do it goes in the Instrumental case, while the gerundive agrees with the thing to be done.',
    endingTableTitleMm: '-tabba နှင့် -anīya ပုံစံ ဇယား',
    endingTableTitleEn: 'Gerundive (-tabba / -anīya) Forms',
    endingRows: [
      GrammarEndingRow(
        labelMm: '-tabba (ပြုအပ်/သွားအပ်)',
        labelEn: '-tabba (Should be)',
        ending: '-tabbo / -tabbā / -tabbaṃ',
        baseStem: 'kar / gam / dā',
        resultMm: 'ကာတဗ္ဗံ / ဂန္တဗ္ဗံ / ဒါတဗ္ဗံ',
        resultRoman: 'kātabbaṃ / gantabbaṃ / dātabbaṃ',
        meaningMm: 'ပြုအပ်၏ / သွားအပ်၏ / ပေးအပ်၏',
        meaningEn: 'should be done / gone / given',
      ),
      GrammarEndingRow(
        labelMm: '-itabba (သတိပြု/နာယူအပ်)',
        labelEn: '-itabba',
        ending: '-itabbaṃ',
        baseStem: 'bhāve / vedit',
        resultMm: 'ဘာဝေတဗ္ဗံ / ဝေဒိတဗ္ဗော',
        resultRoman: 'bhāvetabbaṃ / veditabbo',
        meaningMm: 'ပွားများအပ်၏ / သိအပ်၏',
        meaningEn: 'should be cultivated / to be known',
      ),
      GrammarEndingRow(
        labelMm: '-anīya / -eyya',
        labelEn: '-anīya (Worthy of)',
        ending: '-anīyo / -eyyo',
        baseStem: 'pūj / dass',
        resultMm: 'ပူဇနီယော / ဒဿနီယော',
        resultRoman: 'pūjanīyo / dassanīyo',
        meaningMm: 'ပူဇော်ထိုက်သော / ကြည့်ရှုဖွယ်ကောင်းသော',
        meaningEn: 'worthy of honor / pleasant to see',
      ),
    ],
    examples: [
      GrammarExampleSentence(
        paliMm: 'တယာ ကုသလံ ကမ္မံ ကာတဗ္ဗံ။',
        paliRoman: 'Tayā kusalaṃ kammaṃ kātabbaṃ.',
        meaningMm: 'သင်သည် ကုသိုလ်ကံကို ပြုသင့်၏ (သင့်အားဖြင့် ပြုအပ်၏)။',
        meaningEn: 'Wholesome action should be done by you.',
        breakdownMm: 'Tayā (တတိယာ) + kammaṃ (N) ↔ kātabbaṃ (N)',
        breakdownEn: 'Agent in Inst. + Object & -tabba in Neut. Nom.',
      ),
      GrammarExampleSentence(
        paliMm: 'ဒုက္ခံ ပရိညေယျံ၊ မဂ္ဂေါ ဘာဝေတဗ္ဗော။',
        paliRoman: 'Dukkhaṃ pariññeyyaṃ, maggo bhāvetabbo.',
        meaningMm: 'ဒုက္ခကို ပိုင်းခြားသိအပ်၏၊ မဂ္ဂင်ကို ပွားများအပ်၏။',
        meaningEn: 'Suffering is to be understood; the Path is to be cultivated.',
        breakdownMm: 'maggo (M) ↔ bhāvetabbo (M)',
        breakdownEn: 'Famous Four Noble Truths gerundive pattern!',
      ),
    ],
    tipMm:
        'သစ္စာလေးပါး ပါဠိတော်များ (`pariññeyyaṃ, pahātabbaṃ, sacchikātabbaṃ, bhāvetabbaṃ`) သည် ဤ `-tabba / -eyya` ပုံစံများချည်းဖြစ်ပါသည်။ `-tabba` တွေ့တိုင်း "...အပ်၏ / ...သင့်၏" ဟု ကောက်ပါ။',
    tipEn:
        'The Four Noble Truths tasks (pariññeyyaṃ, pahātabbaṃ, sacchikātabbaṃ, bhāvetabbaṃ) are all Gerundives!',
    quizzes: [
      GrammarMiniQuiz(
        questionMm: '"ပွားများအပ်၏" (should be developed) ၏ ပါဠိပုဒ်မှာ အဘယ်နည်း။',
        questionEn: 'Which word means "should be cultivated/developed"?',
        options: ['bhāvetvā', 'bhāvetuṃ', 'bhāvetabbaṃ', 'bhāvitaṃ'],
        correctIndex: 2,
        explanationMm: '-tabba သည် "အပ်သော/သင့်သော" အနက်ရှိ၍ bhāvetabbaṃ ဖြစ်ပါသည်။',
        explanationEn: '-tabba expresses "should be done" → bhāvetabbaṃ.',
      ),
      GrammarMiniQuiz(
        questionMm: '"ပူဇော်ထိုက်သောသူ" (worthy of veneration) ကို ရွေးပါ။',
        questionEn: 'Which word means "worthy of honor/veneration"?',
        options: ['pūjitvā', 'pūjanīyo', 'pūjituṃ', 'pūjesi'],
        correctIndex: 1,
        explanationMm: '√pūj + -anīya = pūjanīyo (ပူဇော်ထိုက်သောသူ) ဖြစ်ပါသည်။',
        explanationEn: 'pūjanīyo (from √pūj + -anīya) means "worthy of veneration".',
      ),
    ],
  ),

  // ── Lesson 6 ──
  GrammarLesson(
    id: 'inter_06',
    level: GrammarLevel.intermediate,
    order: 6,
    titleMm: 'ကမ္မဝါစက (Passive) နှင့် ဟေတုကတ္တား (Causative)',
    titleEn: 'Passive (-ya / -īya) & Causative (-e / -āpe) Verbs',
    subtitleMm: '"...အပ်၏" (ကရီယတိ) နှင့် "...စေ၏" (ကာရေတိ / ဂမေတိ)',
    subtitleEn: 'How to Say "Is Done" vs "Makes Someone Do"',
    formulaMm: 'Passive: ဓာတ် + -īya / -ya + -ti  |  Causative: ဓာတ် + -e / -aya / -āpe + -ti',
    formulaEn: 'Passive: Root + -īya/-ya + Ending  |  Causative: Root + -e/-aya/-āpe + Ending',
    conceptMm:
        'ကြိယာတစ်ခုကို **ကမ္မဝါစက (Passive — "အပြုခံရ၏")** ပြောင်းလိုလျှင် ဓာတ်နှင့် Ending ကြားတွင် **`-īya`** သို့မဟုတ် **`-ya`** ထည့်ပါ (`kar -> karīyati` = ပြုအပ်၏၊ `pac -> paccati` = ချက်အပ်၏)။ '
        'သူတစ်ပါးကို **ခိုင်းစေခြင်း (Causative — "...စေ၏")** ပြလိုလျှင် **`-e / -aya`** သို့မဟုတ် **`-āpe / -āpaya`** ထည့်ပါ (`kar -> kāreti / kārāpeti` = ပြုစေ၏)။',
    conceptEn:
        'To make a verb Passive ("is done"), insert -īya or -ya before the tense ending (karīyati = is done). '
        'To make a verb Causative ("causes someone to do"), insert -e/-aya or -āpe/-āpaya (kāreti / kārāpeti = causes to make/build).',
    endingTableTitleMm: 'Active → Passive နှင့် Causative ပြောင်းပုံ ဇယား',
    endingTableTitleEn: 'Active vs. Passive vs. Causative Comparison',
    endingRows: [
      GrammarEndingRow(
        labelMm: 'Passive (-īya)',
        labelEn: 'Passive (-īya)',
        ending: '-īyati',
        baseStem: 'kar / dā / su',
        resultMm: 'ကရီယတိ / ဒီယတိ / သုယျတိ',
        resultRoman: 'karīyati / dīyati / suyyati',
        meaningMm: 'ပြုအပ်၏ / ပေးအပ်၏ / ကြားအပ်၏',
        meaningEn: 'is done / is given / is heard',
      ),
      GrammarEndingRow(
        labelMm: 'Passive (-ya ပေါင်း)',
        labelEn: 'Assimilated Passive',
        ending: '-ccati / -ccate',
        baseStem: 'vac / pac',
        resultMm: 'ဝုစ္စတိ / ပစ္စတိ',
        resultRoman: 'vuccati / paccati',
        meaningMm: 'ဆိုအပ်၏ (ခေါ်၏) / ချက်အပ်၏',
        meaningEn: 'is called/said / is cooked',
      ),
      GrammarEndingRow(
        labelMm: 'Causative (-e / -aya)',
        labelEn: 'Causative (-e / -aya)',
        ending: '-eti / -ayati',
        baseStem: 'kar / pac / bhū',
        resultMm: 'ကာရေတိ / ပါစေတိ / ဘာဝေတိ',
        resultRoman: 'kāreti / pāceti / bhāveti',
        meaningMm: 'ပြုစေ၏ / ချက်စေ၏ / ဖြစ်စေ(ပွားများ)၏',
        meaningEn: 'causes to do / cook / develop',
      ),
      GrammarEndingRow(
        labelMm: 'Causative (-āpe)',
        labelEn: 'Causative (-āpe)',
        ending: '-āpeti',
        baseStem: 'kar / dā / gah',
        resultMm: 'ကာရာပေတိ / ဒါပေတိ / ဂဏှာပေတိ',
        resultRoman: 'kārāpeti / dāpeti / gaṇhāpeti',
        meaningMm: 'ဆောက်လုပ်စေ၏ / ပေးစေ၏ / ယူစေ၏',
        meaningEn: 'has built / makes give / makes take',
      ),
    ],
    examples: [
      GrammarExampleSentence(
        paliMm: 'အယံ ဓမ္မော သတိပဋ္ဌာနံ ဝုစ္စတိ။',
        paliRoman: 'Ayaṃ dhammo satipaṭṭhānaṃ vuccati.',
        meaningMm: 'ဤတရားကို သတိပဋ္ဌာန်ဟု ဆိုအပ်၏ (ခေါ်၏)။',
        meaningEn: 'This teaching is called the foundation of mindfulness.',
        breakdownMm: 'vuccati = Passive of √vac ("ဆိုအပ်၏")',
        breakdownEn: 'vuccati = Passive ("is called")',
      ),
      GrammarExampleSentence(
        paliMm: 'ရာဇာ ဝိဟာရံ ကာရာပေသိ။',
        paliRoman: 'Rājā vihāraṃ kārāpesi.',
        meaningMm: 'မင်းကြီးသည် ကျောင်းတော်ကို ဆောက်လုပ်စေခဲ့၏။',
        meaningEn: 'The king had a monastery built.',
        breakdownMm: 'kār-āpe-si = Causative + Past ("ဆောက်လုပ်စေခဲ့၏")',
        breakdownEn: '-āpe- (Causative) + -si (Past)',
      ),
    ],
    tipMm:
        'ကြိယာထဲမှာ `-āpe-` (`kārāpeti, dāpeti, desāpeti`) ပါတာနဲ့ "စေ၏" (Causative) ဖြစ်ပြီး၊ `-īya-` သို့မဟုတ် `vuccati` တွေ့တာနဲ့ "အပ်၏" (Passive) မှန်း ချက်ချင်းသိနိုင်ပါတယ်။',
    tipEn:
        'Spot "-āpe-" for Causative ("makes/has someone do") and "-īya-" or "vuccati" for Passive ("is done / is called")!',
    quizzes: [
      GrammarMiniQuiz(
        questionMm: '"kārāpeti" ၏ အဓိပ္ပာယ်မှာ အဘယ်နည်း။',
        questionEn: 'What does "kārāpeti" mean?',
        options: ['ပြု၏', 'ပြုအပ်၏', 'ပြုစေ၏ / ဆောက်လုပ်စေ၏', 'ပြုပြီး၍'],
        correctIndex: 2,
        explanationMm: '-āpe- သည် ဟေတုကတ္တား (Causative) အမှတ်အသားဖြစ်၍ "ပြုစေ၏" ဟု အနက်ထွက်ပါသည်။',
        explanationEn: '-āpe- marks the Causative: "causes to do / has built".',
      ),
      GrammarMiniQuiz(
        questionMm: '"ဆိုအပ်၏ / ခေါ်ဝေါ်အပ်၏" (is called) ၏ ပါဠိပုဒ်မှာ အဘယ်နည်း။',
        questionEn: 'Which passive verb means "is called / is said"?',
        options: ['vadati', 'vuccati', 'vāceti', 'vatvā'],
        correctIndex: 1,
        explanationMm: 'vuccati သည် √vac ၏ ကမ္မဝါစက (Passive) ပုံစံဖြစ်ပါသည်။',
        explanationEn: 'vuccati is the passive form of √vac ("is called/said").',
      ),
    ],
  ),

  // ── Lesson 7 ──
  GrammarLesson(
    id: 'inter_07',
    level: GrammarLevel.intermediate,
    order: 7,
    titleMm: 'သဗ္ဗနာမ် (Ta, Ima, Sabba) နှင့် ဝိသေသန ညှိနှိုင်းနည်း',
    titleEn: 'Demonstrative Pronouns (Ta, Ima, Sabba) & Adjectives',
    subtitleMm: '"ထို / ဤ / အလုံးစုံ" နှင့် နာမ်-ဝိသေသန လိင်/ဝိဘတ်/ဝုစ် ညှိနည်း',
    subtitleEn: '"That / This / All" & Adjective Agreement Rules',
    formulaMm: 'ဝိသေသန (Adjective) သည် နာမ်နှင့် လိင် + ဝိဘတ် + ဝုစ် (၃) မျိုးလုံး တူညီရမည်',
    formulaEn: 'Adjective / Pronoun MUST match its Noun in Gender + Case + Number',
    conceptMm:
        'ပါဠိတွင် ညွှန်ပြသဗ္ဗနာမ် `ta` (ထို/သူ)၊ `ima` (ဤ)၊ `sabba` (အလုံးစုံ) နှင့် ဝိသေသနများ (`mahanta` ကြီးသော၊ `kusala` ကောင်းသော၊ `navā` အသစ်ဖြစ်သော) သည် မိမိအထူးပြုသော နာမ်ပုဒ်၏ **လိင်၊ ဝိဘတ်၊ ဝုစ်** ၃ မျိုးလုံးနှင့် ထပ်တူလိုက်ညှိရပါသည်။ '
        'သဗ္ဗနာမ်များ၏ ထူးခြားသော Ending မှာ ပုလ္လိင် ဗဟုဝုစ်တွင် `-e` (`te, sabbe`) နှင့် ဣတ္ထိလိင် ဆဋ္ဌီ/သတ္တမီတွင် `-ssā / -ssaṃ` (`tassā / tassaṃ`) ဖြစ်ပါသည်။',
    conceptEn:
        'Demonstratives (ta "that", ima "this", sabba "all") and adjectives always mirror the Gender, Case, and Number of the noun they modify. '
        'Notice two special pronoun endings: Masc. Nom. Pl. uses -e (te, sabbe, ime), and Fem. Gen./Loc. Sg. uses -ssā / -ssaṃ (tassā, tassaṃ).',
    endingTableTitleMm: 'Ta (ထို)၊ Ima (ဤ) နှင့် Sabba (အားလုံး) အချုပ်ဇယား',
    endingTableTitleEn: 'Key Forms of Ta (That), Ima (This) & Sabba (All)',
    endingRows: [
      GrammarEndingRow(
        labelMm: 'Ta — ကတ္တား (M/F/N ဧ)',
        labelEn: 'Ta — Nom. Sg. (M/F/N)',
        ending: 'so / sā / taṃ',
        baseStem: 'ta',
        resultMm: 'သော / သာ / တံ',
        resultRoman: 'so / sā / taṃ',
        meaningMm: 'ထို(ယောက်ျား) / ထို(မိန်းမ) / ထို(အရာ)',
        meaningEn: 'he (that) / she (that) / it (that)',
      ),
      GrammarEndingRow(
        labelMm: 'Ta — ဗဟုဝုစ် (M/F/N)',
        labelEn: 'Ta — Nom. Pl. (M/F/N)',
        ending: 'te / tā / tāni',
        baseStem: 'ta',
        resultMm: 'တေ / တာ / တာနိ',
        resultRoman: 'te / tā / tāni',
        meaningMm: 'ထိုသူတို့ / ထိုမိန်းမတို့ / ထိုအရာတို့',
        meaningEn: 'they / those (M / F / N)',
      ),
      GrammarEndingRow(
        labelMm: 'Ima — ဤ (M/F/N ဧ)',
        labelEn: 'Ima — "This" (M/F/N Sg.)',
        ending: 'ayaṃ / idaṃ',
        baseStem: 'ima',
        resultMm: 'အယံ (M/F) / ဣဒံ (N)',
        resultRoman: 'ayaṃ (M/F) / idaṃ (N)',
        meaningMm: 'ဤသူ/ဤမိန်းမ • ဤအရာ',
        meaningEn: 'this (M/F) • this (N)',
      ),
      GrammarEndingRow(
        labelMm: 'Sabba — အလုံးစုံ (ဗ)',
        labelEn: 'Sabba — "All" (Pl.)',
        ending: '-e / -ā / -āni',
        baseStem: 'sabba',
        resultMm: 'သဗ္ဗေ / သဗ္ဗာ / သဗ္ဗာနိ',
        resultRoman: 'sabbe / sabbā / sabbāni',
        meaningMm: 'အားလုံးသော (M / F / N)',
        meaningEn: 'all (Masc. / Fem. / Neut.)',
      ),
    ],
    examples: [
      GrammarExampleSentence(
        paliMm: 'တသ္မိံ နဂရေ သဗ္ဗေ မနုဿာ သုခိတာ ဟောန္တိ။',
        paliRoman: 'Tasmiṃ nagare sabbe manussā sukhitā honti.',
        meaningMm: 'ထိုမြို့၌ လူအားလုံး ချမ်းသာကြ၏။',
        meaningEn: 'In that city, all people are happy.',
        breakdownMm: 'tasmiṃ ↔ nagare (Loc Sg) • sabbe ↔ manussā ↔ sukhitā (M Nom Pl)',
        breakdownEn: 'Every modifier matches its noun in Gender, Case & Number',
      ),
      GrammarExampleSentence(
        paliMm: 'သာ ပညဝတီ ဣတ္ထီ ဣမံ ဓမ္မံ ဇာနာတိ။',
        paliRoman: 'Sā paññavatī itthī imaṃ dhammaṃ jānāti.',
        meaningMm: 'ထိုပညာရှိမိန်းမသည် ဤတရားကို သိ၏။',
        meaningEn: 'That wise woman knows this Dhamma.',
        breakdownMm: 'Sā paññavatī itthī (F Nom Sg) • imaṃ dhammaṃ (M Acc Sg)',
        breakdownEn: 'Feminine agreement on subject; Masculine Acc. on object',
      ),
    ],
    tipMm:
        'သဗ္ဗနာမ် ဗဟုဝုစ် ပထမာမှာ `-ā` မဟုတ်ဘဲ `-e` ဖြစ်တာကို အထူးမှတ်ထားပါ — `sabbe sattā` ("သတ္တဝါအားလုံး" — `sabbā sattā` မဟုတ်ပါ)၊ `te bhikkhū` ("ထိုရဟန်းတို့")။',
    tipEn:
        'Remember: Pronouns take -e (not -ā) in Masculine Nominative Plural — "sabbe sattā", "te bhikkhū", "ime dhammā"!',
    quizzes: [
      GrammarMiniQuiz(
        questionMm: '"ထိုမိန်းမသည်" (that woman) ကို မှန်ကန်စွာ ရွေးပါ။',
        questionEn: 'Choose the correct Pāḷi for "that woman" (Nominative Sg.).',
        options: ['so itthī', 'sā itthī', 'taṃ itthī', 'te itthī'],
        correctIndex: 1,
        explanationMm: 'itthī သည် ဣတ္ထိလိင် ဧကဝုစ်ဖြစ်၍ sā (Feminine Nom. Sg.) နှင့် တွဲရပါသည်။',
        explanationEn: 'Feminine Nominative Singular of "ta" is "sā".',
      ),
      GrammarMiniQuiz(
        questionMm: '"ဤတရားတို့သည်" (these Dhammas — M Pl.) ကို ရွေးပါ။',
        questionEn: 'Choose the Pāḷi for "these Dhammas" (Masc. Nom. Pl.).',
        options: ['ayaṃ dhammā', 'idaṃ dhammā', 'ime dhammā', 'imāni dhammā'],
        correctIndex: 2,
        explanationMm: 'ima ၏ ပုလ္လိင် ဗဟုဝုစ် ပထမာမှာ ime ဖြစ်ပါသည်။',
        explanationEn: 'Masc. Nom. Pl. of ima is "ime" (ime dhammā).',
      ),
    ],
  ),

  // ── Lesson 8 ──
  GrammarLesson(
    id: 'inter_08',
    level: GrammarLevel.intermediate,
    order: 8,
    titleMm: 'အသုံးများသော တဒ္ဓိတ်ပစ္စည်းများ (-tta/-tā, -vantu, -ika, -maya)',
    titleEn: 'Useful Noun Suffixes (-tta/-tā, -vantu/-mantu, -ika, -maya)',
    subtitleMm: 'ဘာဝအဖြစ် (-tta/-tā)၊ ရှိသူ (-vantu/-mantu) နှင့် ပြုလုပ်ထားသော (-maya)',
    subtitleEn: 'Turning Words into Abstract Nouns & Rich Adjectives',
    formulaMm: '-tta (N) / -tā (F) = အဖြစ်  |  -vantu/-mantu = ရှိသော  |  -ika = ဆိုင်သော  |  -maya = ဖြင့်ပြီးသော',
    formulaEn: '-tta/-tā ("-ness/-hood") | -vantu/-mantu ("having") | -ika ("-ic/-al") | -maya ("made of")',
    conceptMm:
        'နာမ် သို့မဟုတ် ဝိသေသနပုဒ်များ၏ နောက်မှ ပစ္စည်းတစ်ခုကပ်လိုက်ရုံဖြင့် စကားလုံးအသစ်များစွာ ဖန်တီးနိုင်ပါသည် — '
        '(၁) **`-tta` (နပုံ) / `-tā` (ဣတ္ထိ)** = အဖြစ်/သဘော (`buddhattaṃ` ဘုရားအဖြစ်၊ `aniccatā` မမြဲခြင်းသဘော)၊ '
        '(၂) **`-vantu / -mantu`** = ရှိသော/ပြည့်စုံသော (`sīlavā` သီလရှိသူ၊ `satimā` သတိရှိသူ)၊ '
        '(၃) **`-ika`** = ဆိုင်သော (`lokiya/lokika` လောကနှင့်ဆိုင်သော)၊ '
        '(၄) **`-maya`** = ဖြင့်ပြီးသော (`manomaya` စိတ်ဖြင့်ပြီးသော၊ `suvaṇṇamaya` ရွှေဖြင့်ပြီးသော)။',
    conceptEn:
        'Pāḷi builds rich vocabulary with just four high-yield suffixes: '
        '-tta (N) / -tā (F) creates abstract nouns ("-ness/-hood"); -vantu/-mantu means "possessing"; '
        '-ika means "related to"; and -maya means "made of".',
    endingTableTitleMm: 'တဒ္ဓိတ်ပစ္စည်း (၄) မျိုး ဥပမာဇယား',
    endingTableTitleEn: 'Four High-Yield Secondary Suffixes (Taddhita)',
    endingRows: [
      GrammarEndingRow(
        labelMm: 'ဘာဝ (-tta / -tā)',
        labelEn: 'Abstract (-tta / -tā)',
        ending: '-ttaṃ (N) / -tā (F)',
        baseStem: 'manussa / anicca',
        resultMm: 'မနုဿတ္တံ / အနိစ္စတာ',
        resultRoman: 'manussattaṃ / aniccatā',
        meaningMm: 'လူ့ဘဝ(အဖြစ်) / မမြဲခြင်းသဘော',
        meaningEn: 'humanity / impermanence',
      ),
      GrammarEndingRow(
        labelMm: 'ရှိသူ (-vantu / -mantu)',
        labelEn: 'Possessing (-vā / -mā)',
        ending: '-vā / -mā',
        baseStem: 'sīla / sati / paññā',
        resultMm: 'သီလဝါ / သတိမာ / ပညဝါ',
        resultRoman: 'sīlavā / satimā / paññavā',
        meaningMm: 'သီလရှိသူ / သတိရှိသူ / ပညာရှိသူ',
        meaningEn: 'virtuous / mindful / wise',
      ),
      GrammarEndingRow(
        labelMm: 'ဆိုင်သော (-ika)',
        labelEn: 'Related to (-ika)',
        ending: '-iko / -ikaṃ',
        baseStem: 'dhamma / kāya',
        resultMm: 'ဓမ္မိကော / ကာယိကံ',
        resultRoman: 'dhammiko / kāyikaṃ',
        meaningMm: 'တရားနှင့်လျော်သော / ကိုယ်၌ဖြစ်သော',
        meaningEn: 'righteous / bodily (physical)',
      ),
      GrammarEndingRow(
        labelMm: 'ဖြင့်ပြီးသော (-maya)',
        labelEn: 'Made of (-maya)',
        ending: '-mayo / -mayaṃ',
        baseStem: 'mano / suvaṇṇa',
        resultMm: 'မနောမယံ / သုဝဏ္ဏမယံ',
        resultRoman: 'manomayaṃ / suvaṇṇamayaṃ',
        meaningMm: 'စိတ်ဖြင့်ပြီးသော / ရွှေဖြင့်ပြီးသော',
        meaningEn: 'mind-made / made of gold',
      ),
    ],
    examples: [
      GrammarExampleSentence(
        paliMm: 'မနုဿတ္တံ အတိဒုလ္လဘံ ဟောတိ။',
        paliRoman: 'Manussattaṃ atidullabhaṃ hoti.',
        meaningMm: 'လူ့ဘဝ (လူ၏အဖြစ်) သည် အလွန်ရခဲလှ၏။',
        meaningEn: 'Human life (the state of being human) is extremely rare.',
        breakdownMm: 'manussa + ttaṃ (နပုံ-ဘာဝ)',
        breakdownEn: 'manussa + -ttaṃ = "humanhood / human life"',
      ),
      GrammarExampleSentence(
        paliMm: 'ကလျာဏမိတ္တတာ ဓမ္မဿ ဝဍ္ဎိယာ ဟေတု ဟောတိ။',
        paliRoman: 'Kalyāṇamittatā dhammassa vaḍḍhiyā hetu hoti.',
        meaningMm: 'မိတ်ကောင်းဆွေကောင်းရှိခြင်းသည် တရားတိုးတက်မှု၏ အကြောင်းဖြစ်၏။',
        meaningEn: 'Good friendship is the cause for spiritual growth.',
        breakdownMm: 'kalyāṇamitta + tā (ဣတ္ထိ-ဘာဝ)',
        breakdownEn: '-tā forms a Feminine abstract noun',
      ),
    ],
    tipMm:
        'အလွယ်မှတ်နည်း — `-a / -ā` အဆုံးပုဒ်တွေနောက် `-vantu` (`sīlavā, guṇavā`) ကပ်ပြီး၊ `-i / -u` အဆုံးပုဒ်တွေနောက် `-mantu` (`satimā, cakkhumā`) ကပ်လေ့ရှိပါတယ်။',
    tipEn:
        'Rule of thumb: -a/-ā stems usually take -vantu (sīlavā, guṇavā), while -i/-u stems take -mantu (satimā, cakkhumā)!',
    quizzes: [
      GrammarMiniQuiz(
        questionMm: '"မမြဲခြင်းသဘော" (impermanence) ကို ဘာဝပစ္စည်းဖြင့် ဖွဲ့ထားသောပုဒ်မှာ အဘယ်နည်း။',
        questionEn: 'Which word means "impermanence" using an abstract suffix?',
        options: ['aniccā', 'aniccatā', 'aniccamaya', 'anicciko'],
        correctIndex: 1,
        explanationMm: 'anicca + -tā = aniccatā (မမြဲခြင်းသဘော) ဖြစ်ပါသည်။',
        explanationEn: 'anicca + -tā (abstract suffix) = aniccatā.',
      ),
      GrammarMiniQuiz(
        questionMm: '"စိတ်ဖြင့်ပြီးသော" (mind-made) ၏ ပါဠိပုဒ်မှာ အဘယ်နည်း။',
        questionEn: 'Which word means "mind-made" (as in Dhammapada v.1)?',
        options: ['manomaya', 'manovā', 'manotā', 'manika'],
        correctIndex: 0,
        explanationMm: '-maya သည် "ဖြင့်ပြီးသော" အနက်ရှိ၍ manomaya ဖြစ်ပါသည်။',
        explanationEn: '-maya means "made of" → manomaya ("mind-made").',
      ),
    ],
  ),

  // ── Lesson 9 ──
  GrammarLesson(
    id: 'inter_09',
    level: GrammarLevel.intermediate,
    order: 9,
    titleMm: 'ခေတ်သစ် သန္ဓိဖြေနည်း (Practical Sandhi Shortcuts)',
    titleEn: 'Practical Sandhi Shortcuts (Joining & Splitting Words)',
    subtitleMm: 'သုတ်ကြီးတွေမကျက်ဘဲ စာဖတ်ရာမှာ အတွေ့အများဆုံး သန္ဓိ ၅ မျိုး',
    subtitleEn: '5 Simple Patterns to Split Joined Pāḷi Words Instantly',
    formulaMm: 'a+a→ā • a+i→e • a+u→o • ṃ+ဗျည်း→ṅ/ñ/ṇ/n/m • ṃ+သရ→m',
    formulaEn: 'a+a→ā  |  a+i→e  |  a+u→o  |  ṃ+vowel→m  |  i/u+vowel→y/v',
    conceptMm:
        'ပါဠိစာပိုဒ်များဖတ်ရာတွင် စကားလုံးနှစ်လုံး ပေါင်းစပ်သွားခြင်းကို **သန္ဓိ (Sandhi)** ဟုခေါ်ပါသည်။ '
        'ရှေးသန္ဓိသုတ်ပေါင်းများစွာ မကျက်ဘဲ အောက်ပါ အသုံးအများဆုံး ပုံစံ (၅) မျိုးကို သိထားရုံဖြင့် ပိဋကတ်စာပေ ၉၀% ကျော်၏ သန္ဓိကို အလွယ်တကူ ဖြေဖတ်နိုင်ပါသည်။',
    conceptEn:
        'Sandhi is simply how neighboring sounds merge when spoken smoothly. '
        'You do not need dozens of ancient rules—mastering just 5 practical patterns lets you split over 90% of joined words in Pāḷi texts!',
    endingTableTitleMm: 'အတွေ့အများဆုံး သန္ဓိပုံစံ (၅) မျိုး ဇယား',
    endingTableTitleEn: '5 High-Frequency Sandhi Patterns',
    endingRows: [
      GrammarEndingRow(
        labelMm: '၁။ သရတူပေါင်း (ရှည်)',
        labelEn: '1. Same Vowel Lengthens',
        ending: 'a + a → ā',
        baseStem: 'tatra + ayaṃ',
        resultMm: 'တတြာယံ',
        resultRoman: 'tatrāyaṃ',
        meaningMm: 'tatra + ayaṃ (ထိုအရပ်၌ ဤ...)',
        meaningEn: 'tatra + ayaṃ',
      ),
      GrammarEndingRow(
        labelMm: '၂။ a+i→e / a+u→o',
        labelEn: '2. Vowel Blending',
        ending: 'a+i→e • a+u→o',
        baseStem: 'na + idha / na + upeti',
        resultMm: 'နေဓ / နောပေတိ',
        resultRoman: 'nedha / nopeti',
        meaningMm: 'na + idha / na + upeti',
        meaningEn: 'na + idha / na + upeti',
      ),
      GrammarEndingRow(
        labelMm: '၃။ ရှေ့သရချေ (Elision)',
        labelEn: '3. First Vowel Drops',
        ending: 'V₁ + V₂ → V₂',
        baseStem: 'yassa + indriyāni',
        resultMm: 'ယဿိန္ဒြိယာနိ',
        resultRoman: 'yassindriyāni',
        meaningMm: 'yassa + indriyāni (အကြင်သူ၏ ဣန္ဒြေတို့)',
        meaningEn: 'yassa + indriyāni',
      ),
      GrammarEndingRow(
        labelMm: '၄။ ṃ + သရ → m',
        labelEn: '4. ṃ + Vowel → m',
        ending: 'ṃ + V → mV',
        baseStem: 'taṃ + ahaṃ',
        resultMm: 'တမဟံ',
        resultRoman: 'tamahaṃ',
        meaningMm: 'taṃ + ahaṃ (ထိုသူကို ငါသည်)',
        meaningEn: 'taṃ + ahaṃ',
      ),
      GrammarEndingRow(
        labelMm: '၅။ ṃ + ဗျည်း → ဝဂ်နောက်ဆုံး',
        labelEn: '5. ṃ + Consonant → Nasal',
        ending: 'ṃ + c/t/p → ñ/n/m',
        baseStem: 'evaṃ + ca / kiṃ + ti',
        resultMm: 'ဧဝဉ္စ / ကိန္တိ',
        resultRoman: 'evañca / kinti',
        meaningMm: 'evaṃ + ca / kiṃ + ti',
        meaningEn: 'evaṃ + ca / kiṃ + ti',
      ),
    ],
    examples: [
      GrammarExampleSentence(
        paliMm: 'တမဟံ ဗြူမိ ဗြာဟ္မဏံ။',
        paliRoman: 'Tamahaṃ brūmi brāhmaṇaṃ.',
        meaningMm: 'ထိုသူကို ဗြာဟ္မဏဟု ငါဆို၏။',
        meaningEn: 'Him I call a true Brahmin.',
        breakdownMm: 'tamahaṃ = taṃ + ahaṃ (ṃ + a → ma)',
        breakdownEn: 'Split tamahaṃ → taṃ ("him") + ahaṃ ("I")',
      ),
      GrammarExampleSentence(
        paliMm: 'သဗ္ဗပါပဿ အကရဏံ၊ ဧဝဉ္စ ဝဒေယျ။',
        paliRoman: 'Sabbapāpassa akaraṇaṃ, evañca vadeyya.',
        meaningMm: 'မကောင်းမှုအားလုံး မပြုခြင်း၊ ဤသို့လည်း ဆိုရာ၏။',
        meaningEn: 'Not doing any evil, and thus one should speak.',
        breakdownMm: 'evañca = evaṃ + ca (ṃ + c → ñc)',
        breakdownEn: 'Split evañca → evaṃ + ca',
      ),
    ],
    tipMm:
        'စာဖတ်ရင်း နားမလည်တဲ့ စကားလုံးရှည်တွေ့လျှင် အလယ်က `m` (`tamahaṃ -> taṃ + ahaṃ`)၊ `ñc` (`evañca -> evaṃ + ca`)၊ `nt` (`kinti -> kiṃ + ti`) သို့မဟုတ် `ā` (`tatrāyaṃ`) နေရာကနေ ဓားနဲ့ဖြတ်သလို ခွဲကြည့်လိုက်ပါ။',
    tipEn:
        'When stuck on a long word, look for seams like "-m-" (→ ṃ + vowel), "-ñc-" (→ ṃ + ca), or "-nt-" (→ ṃ + ti) and split right there!',
    quizzes: [
      GrammarMiniQuiz(
        questionMm: '"tamahaṃ" ကို သန္ဓိခွဲလျှင် မည်သို့ ဖြစ်သနည်း။',
        questionEn: 'How do you split the sandhi word "tamahaṃ"?',
        options: ['ta + mahaṃ', 'taṃ + ahaṃ', 'tama + haṃ', 'taṃ + mahaṃ'],
        correctIndex: 1,
        explanationMm: 'နိဂ္ဂဟိတ် (ṃ) နောက် သရ (a) လာသောအခါ m ပြောင်း၍ taṃ + ahaṃ → tamahaṃ ဖြစ်ပါသည်။',
        explanationEn: 'ṃ + vowel becomes m: taṃ + ahaṃ → tamahaṃ.',
      ),
      GrammarMiniQuiz(
        questionMm: '"evaṃ + ca" ကို သန္ဓိစပ်လျှင် မည်သို့ ဖြစ်သနည်း။',
        questionEn: 'What is the sandhi result of "evaṃ + ca"?',
        options: ['evanca', 'evañca', 'evamca', 'evaṅca'],
        correctIndex: 1,
        explanationMm: 'c-vagga (စ-ဝဂ်) ရှေ့တွင် ṃ သည် ñ (ည) ပြောင်း၍ evañca ဖြစ်ပါသည်။',
        explanationEn: 'Before c, ṃ assimilates to palatal ñ → evañca.',
      ),
    ],
  ),
];
