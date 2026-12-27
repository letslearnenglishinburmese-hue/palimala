import 'dart:math';

import 'pali_transliteration.dart';
import 'pali_validator.dart';

class PaliNameSuggestion {
  final String roman;
  final String myanmar;
  final String meaningMm;
  final String meaningEn;
  final String gender; // 'male' | 'female'

  const PaliNameSuggestion({
    required this.roman,
    required this.myanmar,
    required this.meaningMm,
    required this.meaningEn,
    required this.gender,
  });
}

class PaliNameValidationResult {
  final bool isValid;
  final String reasonMm;
  final String reasonEn;
  final String? suggestedClean;
  final String? removedPrefix;

  const PaliNameValidationResult.valid()
      : isValid = true,
        reasonMm = '',
        reasonEn = '',
        suggestedClean = null,
        removedPrefix = null;

  const PaliNameValidationResult.invalid({
    required this.reasonMm,
    required this.reasonEn,
    this.suggestedClean,
    this.removedPrefix,
  }) : isValid = false;
}

class PaliNameHelper {
  PaliNameHelper._();

  /// Curated, authentic Pāḷi names for men (monastic & lay friendly).
  static const List<PaliNameSuggestion> maleNames = [
    PaliNameSuggestion(
      roman: 'Indaka',
      myanmar: 'ဣန္ဒက',
      meaningMm: 'ခေါင်းဆောင် / သိကြားနတ်မင်း',
      meaningEn: 'Leader / King of devas',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Ānanda',
      myanmar: 'အာနန္ဒ',
      meaningMm: 'ဝမ်းမြောက်ခြင်း / ပီတိ',
      meaningEn: 'Joy / Bliss',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Dhammapāla',
      myanmar: 'ဓမ္မပါလ',
      meaningMm: 'တရားတော်ကို စောင့်ရှောက်သူ',
      meaningEn: 'Guardian of the Dhamma',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Sumana',
      myanmar: 'သုမန',
      meaningMm: 'စိတ်နှလုံးကောင်းမွန်သူ',
      meaningEn: 'Good-hearted / Well-minded',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Vimala',
      myanmar: 'ဝိမလ',
      meaningMm: 'စင်ကြယ်သန့်ရှင်းသူ',
      meaningEn: 'Stainless / Pure',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Sobhita',
      myanmar: 'သောဘိတ',
      meaningMm: 'တင့်တယ်လှပသူ',
      meaningEn: 'Radiant / Graceful',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Sīla',
      myanmar: 'သီလ',
      meaningMm: 'ကိုယ်ကျင့်သီလ',
      meaningEn: 'Virtue / Moral conduct',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Dhammika',
      myanmar: 'ဓမ္မိက',
      meaningMm: 'တရားသဖြင့် နေထိုင်သူ',
      meaningEn: 'Righteous / Lawful',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Kalyāṇa',
      myanmar: 'ကလျာဏ',
      meaningMm: 'ကောင်းမြတ်သော မိတ်ဆွေ',
      meaningEn: 'Noble / Virtuous',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Piyadassī',
      myanmar: 'ပိယဒဿီ',
      meaningMm: 'မေတ္တာဖြင့် ကြည့်ရှုတတ်သူ',
      meaningEn: 'Loving observer',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Tejinda',
      myanmar: 'တေဇိန္ဒ',
      meaningMm: 'တန်ခိုးအာနုဘော် ကြီးမြတ်သူ',
      meaningEn: 'Lord of radiance',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Candima',
      myanmar: 'စန္ဒိမ',
      meaningMm: 'လမင်းကဲ့သို့ အေးမြသူ',
      meaningEn: 'Cool like the moon',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Nandaka',
      myanmar: 'နန္ဒက',
      meaningMm: 'ပျော်ရွှင်မှုကို ပေးစွမ်းသူ',
      meaningEn: 'Bringer of joy',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Ratanapāla',
      myanmar: 'ရတနပါလ',
      meaningMm: 'ရတနာသုံးပါးကို စောင့်ရှောက်သူ',
      meaningEn: 'Protector of the Triple Gem',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Sujāta',
      myanmar: 'သုဇာတ',
      meaningMm: 'ကောင်းစွာ ဖြစ်ထွန်းသူ',
      meaningEn: 'Well-born / Noble',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Uttama',
      myanmar: 'ဥတ္တမ',
      meaningMm: 'အမြတ်ဆုံး / အထူးချွန်ဆုံး',
      meaningEn: 'Supreme / Highest',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Vīriya',
      myanmar: 'ဝီရိယ',
      meaningMm: 'လုံ့လဝီရိယ ရှိသူ',
      meaningEn: 'Energetic / Persevering',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Khemaka',
      myanmar: 'ခေမက',
      meaningMm: 'ဘေးကင်းငြိမ်းချမ်းသူ',
      meaningEn: 'Secure / Peaceful',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Sāgara',
      myanmar: 'သာဂရ',
      meaningMm: 'သမုဒ္ဒရာကဲ့သို့ နက်ရှိုင်းသူ',
      meaningEn: 'Deep like the ocean',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Suriya',
      myanmar: 'သူရိယ',
      meaningMm: 'နေမင်းကဲ့သို့ တောက်ပသူ',
      meaningEn: 'Bright like the sun',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Dīpaṅkara',
      myanmar: 'ဒီပင်္ကရ',
      meaningMm: 'အလင်းရောင် ဆောင်ကြဉ်းသူ',
      meaningEn: 'Light-bringer',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Ariya',
      myanmar: 'အရိယ',
      meaningMm: 'မြင့်မြတ်သူ',
      meaningEn: 'Noble one',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Bodhi',
      myanmar: 'ဗောဓိ',
      meaningMm: 'သစ္စာလေးပါးကို သိမြင်ခြင်း',
      meaningEn: 'Awakening / Enlightenment',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Mahinda',
      myanmar: 'မဟိန္ဒ',
      meaningMm: 'ကြီးမြတ်သော ခေါင်းဆောင်',
      meaningEn: 'Great leader',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Pabhāsa',
      myanmar: 'ပဘာသ',
      meaningMm: 'အရောင်အဝါ တောက်ပသူ',
      meaningEn: 'Luminous / Shining',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Samādhi',
      myanmar: 'သမာဓိ',
      meaningMm: 'တည်ကြည်ငြိမ်သက်သော စိတ်',
      meaningEn: 'Mental stillness',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Rāhula',
      myanmar: 'ရာဟုလ',
      meaningMm: 'သိမ်မွေ့လိမ္မာသူ',
      meaningEn: 'Gentle / Disciplined',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Sāgata',
      myanmar: 'သာဂတ',
      meaningMm: 'ကောင်းစွာ ရောက်ရှိလာသူ',
      meaningEn: 'Welcome / Auspicious',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Paññāva',
      myanmar: 'ပညာဝ',
      meaningMm: 'ပညာဉာဏ်နှင့် ပြည့်စုံသူ',
      meaningEn: 'Endowed with wisdom',
      gender: 'male',
    ),
    PaliNameSuggestion(
      roman: 'Jina',
      myanmar: 'ဇိန',
      meaningMm: 'အောင်မြင်သူ',
      meaningEn: 'Victorious',
      gender: 'male',
    ),
  ];

  /// Curated, authentic Pāḷi names for women (nun & lay friendly).
  static const List<PaliNameSuggestion> femaleNames = [
    PaliNameSuggestion(
      roman: 'Mettā',
      myanmar: 'မေတ္တာ',
      meaningMm: 'အေးချမ်းသော မေတ္တာတရား',
      meaningEn: 'Loving-kindness',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Karuṇā',
      myanmar: 'ကရုဏာ',
      meaningMm: 'သနားကြင်နာမှု',
      meaningEn: 'Compassion',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Muditā',
      myanmar: 'မုဒိတာ',
      meaningMm: 'ဝမ်းမြောက်နုမော်မှု',
      meaningEn: 'Sympathetic joy',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Upekkhā',
      myanmar: 'ဥပေက္ခာ',
      meaningMm: 'မျှတတည်ငြိမ်သော စိတ်',
      meaningEn: 'Equanimity',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Santi',
      myanmar: 'သန္တိ',
      meaningMm: 'ငြိမ်းချမ်းခြင်း',
      meaningEn: 'Peace / Serenity',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Puṇṇamī',
      myanmar: 'ပုဏ္ဏမီ',
      meaningMm: 'လပြည့်ညကဲ့သို့ ပြည့်စုံလှပသူ',
      meaningEn: 'Full moon',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Sumanā',
      myanmar: 'သုမနာ',
      meaningMm: 'စိတ်ထားကောင်းမွန်သူ / စံပယ်ပန်း',
      meaningEn: 'Good-hearted / Jasmine',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Padumā',
      myanmar: 'ပဒုမာ',
      meaningMm: 'ကြာပန်းကဲ့သို့ စင်ကြယ်သူ',
      meaningEn: 'Lotus flower',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Sujātā',
      myanmar: 'သုဇာတာ',
      meaningMm: 'ကောင်းမြတ်သော အမျိုးသမီး',
      meaningEn: 'Well-born / Noble lady',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Khemā',
      myanmar: 'ခေမာ',
      meaningMm: 'ဘေးကင်းငြိမ်းချမ်းသူ',
      meaningEn: 'Safe / Peaceful',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Visākhā',
      myanmar: 'ဝိသာခါ',
      meaningMm: 'ကဆုန်နက္ခတ် / ရက်ရောလှူဒါန်းသူ',
      meaningEn: 'Generous / Radiant',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Paññā',
      myanmar: 'ပညာ',
      meaningMm: 'ဉာဏ်ပညာ',
      meaningEn: 'Wisdom',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Saddhā',
      myanmar: 'သဒ္ဓါ',
      meaningMm: 'ယုံကြည်စိတ်ချမှု / သဒ္ဓါတရား',
      meaningEn: 'Faith / Confidence',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Nandā',
      myanmar: 'နန္ဒာ',
      meaningMm: 'နှစ်သက်ပျော်ရွှင်ခြင်း',
      meaningEn: 'Joy / Delight',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Dhammā',
      myanmar: 'ဓမ္မာ',
      meaningMm: 'တရားတော်ကို ချစ်မြတ်နိုးသူ',
      meaningEn: 'Devoted to Dhamma',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Kalyāṇī',
      myanmar: 'ကလျာဏီ',
      meaningMm: 'ကောင်းမြတ်တင့်တယ်သူ',
      meaningEn: 'Virtuous & graceful',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Ratanā',
      myanmar: 'ရတနာ',
      meaningMm: 'အဖိုးတန် ရတနာ',
      meaningEn: 'Precious gem',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Candā',
      myanmar: 'စန္ဒာ',
      meaningMm: 'လမင်းကဲ့သို့ အေးမြတောက်ပသူ',
      meaningEn: 'Moonlight',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Pabhā',
      myanmar: 'ပဘာ',
      meaningMm: 'တောက်ပသော အလင်းရောင်',
      meaningEn: 'Radiance / Light',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Sobhanā',
      myanmar: 'သောဘနာ',
      meaningMm: 'ကျက်သရေရှိ လှပသူ',
      meaningEn: 'Beautiful / Graceful',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Dhammadinnā',
      myanmar: 'ဓမ္မဒိန္နာ',
      meaningMm: 'တရားတော် ပေးကမ်းချီးမြှင့်သူ',
      meaningEn: 'Given to the Dhamma',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Sudhammā',
      myanmar: 'သုဓမ္မာ',
      meaningMm: 'တရားကောင်းမြတ်သူ',
      meaningEn: 'Of good Dhamma',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Mālā',
      myanmar: 'မာလာ',
      meaningMm: 'ပန်းကုံး / ပန်းပွင့်',
      meaningEn: 'Flower garland',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Vimalā',
      myanmar: 'ဝိမလာ',
      meaningMm: 'အညစ်အကြေးကင်း စင်ကြယ်သူ',
      meaningEn: 'Pure / Stainless',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Piyā',
      myanmar: 'ပိယာ',
      meaningMm: 'ချစ်ခင်မြတ်နိုးဖွယ်',
      meaningEn: 'Beloved / Dear',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Uppalā',
      myanmar: 'ဥပ္ပလာ',
      meaningMm: 'ကြာညိုပန်း',
      meaningEn: 'Blue lotus',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Suvaṇṇā',
      myanmar: 'သုဝဏ္ဏာ',
      meaningMm: 'ရွှေကဲ့သို့ ဝင်းလက်တင့်တယ်သူ',
      meaningEn: 'Golden',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Kumudā',
      myanmar: 'ကုမုဒါ',
      meaningMm: 'ကြာဖြူပန်း',
      meaningEn: 'White water-lily',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Sirī',
      myanmar: 'သိရီ',
      meaningMm: 'ကျက်သရေမင်္ဂလာ',
      meaningEn: 'Splendour / Grace',
      gender: 'female',
    ),
    PaliNameSuggestion(
      roman: 'Subhaddā',
      myanmar: 'သုဘဒ္ဒါ',
      meaningMm: 'ကောင်းမြတ်မင်္ဂလာရှိသူ',
      meaningEn: 'Auspicious / Noble',
      gender: 'female',
    ),
  ];

  static List<PaliNameSuggestion> get allSuggestions => [
    ...maleNames,
    ...femaleNames,
  ];

  static PaliNameSuggestion pickRandom({String gender = 'all'}) {
    final pool = switch (gender) {
      'male' => maleNames,
      'female' => femaleNames,
      _ => allSuggestions,
    };
    return pool[Random().nextInt(pool.length)];
  }

  // Disallowed leading honorific prefixes (longest first so `အရှင်` matches before `ရှင်`).
  static const List<String> _myanmarHonorifics = [
    'ဆရာတော်ကြီး',
    'ဆရာတော်',
    'ဆရာလေး',
    'သီလရှင်',
    'အရှင်',
    'သာမဏေ',
    'ရှင်',
    'မောင်',
    'ဒေါ်',
    'ဦး',
    'ကို',
  ];

  static final RegExp _latinHonorificRe = RegExp(
    r'^(?:venerable|ven\.?|ashin|sayadaw|sayalay|s[aā]ma[nṇ]era|bhikkhu|bhante|thilashin|s[iī]lashin|sister|nun|maung|daw|mr\.?|mrs\.?|ms\.?|u|ko)\s+',
    caseSensitive: false,
  );

  // Also match `Ven.Indaka` (no space after dot).
  static final RegExp _dottedHonorificRe = RegExp(
    r'^(?:ven|mr|mrs|ms)\.\s*',
    caseSensitive: false,
  );

  // Digits, @, URLs, hyphens, dashes, dots, bullets, zero-width chars, or
  // symbols disallowed in Pāḷi names.
  static final RegExp _disallowedSymbolsRe = RegExp(
    r'[0-9\u1040-\u1049@#\$%\^&\*\(\)_\+=\[\]\{\};:"<>,\.\?/\\|`~!\-\u2013\u2014\u00B7\u2022\u200B-\u200D\uFEFF]',
  );

  /// Strips a leading Myanmar or English honorific prefix if present.
  static ({String cleaned, String? removedPrefix}) stripHonorificPrefix(
    String raw,
  ) {
    final trimmed = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (trimmed.isEmpty) return (cleaned: '', removedPrefix: null);

    // Check Myanmar honorifics first.
    for (final prefix in _myanmarHonorifics) {
      if (trimmed.startsWith(prefix)) {
        final rest = trimmed.substring(prefix.length).trim();
        // Avoid stripping if nothing remains (user literally typed only the prefix).
        return (cleaned: rest, removedPrefix: prefix);
      }
    }
    // Single-char `မ` prefix only when followed by whitespace (`မ သုမနာ`).
    if (trimmed.startsWith('မ ')) {
      return (cleaned: trimmed.substring(2).trim(), removedPrefix: 'မ');
    }

    final dottedMatch = _dottedHonorificRe.firstMatch(trimmed);
    if (dottedMatch != null) {
      return (
        cleaned: trimmed.substring(dottedMatch.end).trim(),
        removedPrefix: dottedMatch.group(0)?.trim(),
      );
    }

    final latinMatch = _latinHonorificRe.firstMatch(trimmed);
    if (latinMatch != null) {
      return (
        cleaned: trimmed.substring(latinMatch.end).trim(),
        removedPrefix: latinMatch.group(0)?.trim(),
      );
    }

    return (cleaned: trimmed, removedPrefix: null);
  }

  /// Validates a Pāḷi-only display name (no honorifics, no digits/@/symbols,
  /// no everyday Burmese marks or English words).
  static PaliNameValidationResult validatePaliName(String raw) {
    final trimmed = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (trimmed.isEmpty) {
      return const PaliNameValidationResult.invalid(
        reasonMm: 'ကျေးဇူးပြု၍ ပါဠိနာမည် ထည့်သွင်းပါ။',
        reasonEn: 'Please enter a Pāḷi display name.',
      );
    }

    final stripped = stripHonorificPrefix(trimmed);
    if (stripped.removedPrefix != null) {
      final clean = stripped.cleaned;
      return PaliNameValidationResult.invalid(
        reasonMm: clean.isNotEmpty
            ? '“${stripped.removedPrefix}” ကို နာမည်ထဲတွင် မထည့်ဘဲ “$clean” သက်သက်သာ ထားပေးပါ (Role မှ အလိုအလျောက် ပြန်ပြပေးပါမည်)။'
            : 'ဂုဏ်ပုဒ် (“${stripped.removedPrefix}”) မပါဘဲ ပါဠိနာမည် သက်သက်သာ ထည့်ပေးပါ။',
        reasonEn: clean.isNotEmpty
            ? 'Please omit “${stripped.removedPrefix}” and use “$clean” only (your title is shown automatically from your role).'
            : 'Please omit “${stripped.removedPrefix}” and enter a Pāḷi name only.',
        suggestedClean: clean.isNotEmpty ? clean : null,
        removedPrefix: stripped.removedPrefix,
      );
    }

    if (trimmed.length < 2 || trimmed.length > 50) {
      return const PaliNameValidationResult.invalid(
        reasonMm: 'ပါဠိနာမည်သည် အနည်းဆုံး စာလုံး ၂ လုံးမှ ၅၀ လုံးအတွင်း ဖြစ်ရပါမည်။',
        reasonEn: 'Pāḷi name must be between 2 and 50 characters.',
      );
    }

    if (_disallowedSymbolsRe.hasMatch(trimmed)) {
      return const PaliNameValidationResult.invalid(
        reasonMm: 'နာမည်ထဲတွင် ဂဏန်း သို့မဟုတ် @ သင်္ကေတများ မပါဝင်ရပါ။ ပါဠိစာလုံးသက်သက်သာ ရေးပါ။',
        reasonEn: 'Numbers and symbols (like @) are not allowed. Use Pāḷi letters only.',
      );
    }

    final paliCheck = PaliLanguageValidator.validate(trimmed);
    if (!paliCheck.isValid) {
      return const PaliNameValidationResult.invalid(
        reasonMm:
            'ပါဠိနာမည်စစ်စစ်သာ ထည့်သွင်းပါ (ဥပမာ - ဣန္ဒက, မေတ္တာ သို့မဟုတ် Indaka, Mettā)။ အောက်မှ အကြံပြုနာမည်များ ရွေးနိုင်ပါသည်။',
        reasonEn:
            'Please enter a pure Pāḷi name only (e.g. Indaka, Mettā, or ဣန္ဒက). You can pick one from the suggestions below.',
      );
    }

    if (!_passesStrictPaliNamePhonetics(trimmed)) {
      return const PaliNameValidationResult.invalid(
        reasonMm:
            'ပါဠိနာမည်စစ်စစ်သာ ထည့်သွင်းပါ (ဥပမာ - ဣန္ဒက, မေတ္တာ သို့မဟုတ် Indaka, Mettā)။ အောက်မှ အကြံပြုနာမည်များ ရွေးနိုင်ပါသည်။',
        reasonEn:
            'Please enter a pure Pāḷi name only (e.g. Indaka, Mettā, or ဣန္ဒက). You can pick one from the suggestions below.',
      );
    }

    return const PaliNameValidationResult.valid();
  }

  static final RegExp _myanmarScriptRe = RegExp(r'[\u1000-\u109F]');
  static final RegExp _latinScriptRe = RegExp(
    r'[A-Za-zĀāĪīŪūṀṁṂṃṄṅÑñṬṭḌḍṆṇḶḷ]',
  );
  static final RegExp _invalidPaliLatinClusterRe = RegExp(
    r'(?:ee|oo|sh|wh|ph(?=[^aeiouāīū])|ck|ng\b)',
    caseSensitive: false,
  );
  static final RegExp _validPaliLatinEndingRe = RegExp(
    r'[aāiīuūeoṃṁ]$',
    caseSensitive: false,
  );

  /// Extra phonetic guards specifically for Pāḷi display names so Burmese
  /// romanizations like `yee mon`, `aung`, `khin` are never misread as Pāḷi.
  static bool _passesStrictPaliNamePhonetics(String trimmed) {
    final hasMm = _myanmarScriptRe.hasMatch(trimmed);
    final hasLatin = _latinScriptRe.hasMatch(trimmed);
    // Reject mixed Myanmar + Latin inside one display name.
    if (hasMm && hasLatin) return false;
    if (hasLatin) {
      if (_invalidPaliLatinClusterRe.hasMatch(trimmed)) return false;
      final tokens = trimmed
          .split(RegExp(r'\s+'))
          .where((t) => t.isNotEmpty)
          .toList();
      for (final token in tokens) {
        final clean = token.replaceAll(RegExp(r"['’]"), '');
        if (clean.length < 2) return false;
        if (!_validPaliLatinEndingRe.hasMatch(clean)) return false;
      }
    }
    return true;
  }

  /// Strips leading honorifics, symbols, digits, and whitespace so callers can
  /// safely pick `.characters.first` for avatar initials (e.g. `Ven. Indaka` ->
  /// `Indaka`, `အရှင် ဣန္ဒက` -> `ဣန္ဒက`).
  static String cleanNameForInitial(String rawName) {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) return '';
    final stripped = stripHonorificPrefix(trimmed);
    final candidate =
        stripped.removedPrefix != null && stripped.cleaned.isNotEmpty
            ? stripped.cleaned
            : trimmed;
    final cleaned = candidate.replaceFirst(
      RegExp(
        r'^[\s0-9\u1040-\u1049@#\$%\^&\*\(\)_\+=\[\]\{\};:"<>,\.\?/\\|`~!\-\u2013\u2014\u00B7\u2022\u200B-\u200D\uFEFF]+',
      ),
      '',
    );
    return cleaned.isNotEmpty ? cleaned : trimmed;
  }

  /// Returns `true` when [rawName] is already a clean Pāḷi name suitable for
  /// safe MM ↔ Roman auto-conversion (leaves legacy tester names untouched).
  static bool isPurePaliName(String rawName) {
    final trimmed = rawName.trim();
    if (trimmed.length < 2) return false;
    if (_disallowedSymbolsRe.hasMatch(trimmed)) return false;
    final stripped = stripHonorificPrefix(trimmed);
    if (stripped.removedPrefix != null) return false;
    return PaliLanguageValidator.validate(trimmed).isValid &&
        _passesStrictPaliNamePhonetics(trimmed);
  }

  /// Converts pure Pāḷi names cleanly between Myanmar & Roman scripts.
  /// Non-Pāḷi legacy names are returned untouched so they never look garbled.
  static String formatForScript(String rawName, {required bool toMyanmar}) {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) return trimmed;
    if (!isPurePaliName(trimmed)) return trimmed;
    return PaliTransliteration.convertScript(
      trimmed,
      toMyanmar: toMyanmar,
      capitalizeSentences: true,
    );
  }

  /// Returns the respectful honorific prefix derived strictly from [userRole].
  static String roleHonorificPrefix(String? userRole, {required bool isMyanmar}) {
    switch (userRole) {
      case 'bhikkhu':
        return isMyanmar ? 'အရှင် ' : 'Ven. ';
      case 'samanera':
        return isMyanmar ? 'ရှင် ' : 'Sāmaṇera ';
      case 'silashin':
        return isMyanmar ? 'ဆရာလေး ' : 'Ven. ';
      default:
        return '';
    }
  }

  /// Formats a user's display name with the automatic role honorific prefix
  /// and safe MM ↔ Roman conversion for pure Pāḷi names.
  static String formatDisplayNameWithRole({
    required String rawName,
    String? userRole,
    required bool isMyanmar,
  }) {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) return trimmed;
    final stripped = stripHonorificPrefix(trimmed);
    final baseRaw =
        stripped.removedPrefix != null && stripped.cleaned.isNotEmpty
            ? stripped.cleaned
            : trimmed;
    final formatted = formatForScript(baseRaw, toMyanmar: isMyanmar);
    final prefix = roleHonorificPrefix(userRole, isMyanmar: isMyanmar);
    if (prefix.isEmpty) {
      return isPurePaliName(trimmed) ? formatted : trimmed;
    }
    return '$prefix$formatted';
  }
}
