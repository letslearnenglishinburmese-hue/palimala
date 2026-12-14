import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../pali_transliteration.dart';
import '../services/pali_chat_service.dart';
import '../widgets/pali_moments_view.dart';

enum OnboardingLang { myanmar, english, pali }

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
        buf.writeCharCode(48 + idx); // '0' + idx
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

class _QuizQuestion {
  final String promptMm;
  final String promptEn;
  final String promptPali;
  final String paliQuote;
  final List<String> optionsMm;
  final List<String> optionsEn;
  final List<String> optionsPali;
  final int correctIndex;

  const _QuizQuestion({
    required this.promptMm,
    required this.promptEn,
    required this.promptPali,
    required this.paliQuote,
    required this.optionsMm,
    required this.optionsEn,
    required this.optionsPali,
    required this.correctIndex,
  });
}

const List<_QuizQuestion> _kPlacementQuestions = [
  _QuizQuestion(
    promptMm: 'ဤပါဠိနှုတ်ဆက်စကား၏ အဓိပ္ပာယ်မှာ အဘယ်နည်း?',
    promptEn: 'What does this Pāḷi greeting mean?',
    promptPali: 'Imassa Pāḷi-vacanassa ko attho?',
    paliQuote: 'Suvatthi hotu!',
    optionsMm: [
      'ချမ်းသာခြင်း ဖြစ်ပါစေ',
      'ဘယ်သွားမလို့လဲ',
      'ကျေးဇူးတင်ပါသည်',
      'နောက်မှ တွေ့မယ်',
    ],
    optionsEn: [
      'May there be well-being!',
      'Where are you going?',
      'Thank you very much',
      'See you later',
    ],
    optionsPali: [
      'Sukhaṃ maṅgalaṃ hotu',
      'Kahaṃ gacchasi',
      'Bahūpakāro asi',
      'Puna dassanāya',
    ],
    correctIndex: 0,
  ),
  _QuizQuestion(
    promptMm: 'အောက်ပါဝါကျတွင် "gacchāmi" ၏ အဓိပ္ပာယ်မှာ အဘယ်နည်း?',
    promptEn: 'What does "gacchāmi" mean in this sentence?',
    promptPali: '"Gacchāmi" iti padassa ko attho?',
    paliQuote: 'Ahaṃ vihāraṃ gacchāmi.',
    optionsMm: [
      'ငါ ဖတ်သည်',
      'ငါ သွားသည်',
      'ငါ စားသည်',
      'ငါ ပြောသည်',
    ],
    optionsEn: [
      'I read',
      'I go',
      'I eat',
      'I speak',
    ],
    optionsPali: [
      'Ahaṃ paṭhāmi',
      'Ahaṃ gamanaṃ karomi',
      'Ahaṃ bhuñjāmi',
      'Ahaṃ bhāsāmi',
    ],
    correctIndex: 1,
  ),
  _QuizQuestion(
    promptMm: '"Buddhassa" သည် မည်သည့်ဝိဘတ် (Case) ဖြစ်သနည်း?',
    promptEn: 'Which grammatical case is "Buddhassa"?',
    promptPali: '"Buddhassa" iti padaṃ kā vibhatti?',
    paliQuote: 'Namo tassa Bhagavato... Buddhassa',
    optionsMm: [
      'ပထမာဝိဘတ် (ကတ္တား)',
      'ဒုတိယာဝိဘတ် (ကံ)',
      'စတုတ္ထီ / ဆဋ္ဌီဝိဘတ် (အား / ၏)',
      'သတ္တမီဝိဘတ် (၌ / တွင်)',
    ],
    optionsEn: [
      'Nominative (Subject)',
      'Accusative (Object)',
      'Dative / Genitive (to / of)',
      'Locative (in / on)',
    ],
    optionsPali: [
      'Paṭhamā vibhatti',
      'Dutiyā vibhatti',
      'Catutthī / Chaṭṭhī vibhatti',
      'Sattamī vibhatti',
    ],
    correctIndex: 2,
  ),
  _QuizQuestion(
    promptMm: '"သင် ဘယ်အရပ်က လာသလဲ?" ကို ပါဠိလို ဘယ်လိုမေးမလဲ?',
    promptEn: 'How do you ask "Where do you come from?" in Pāḷi?',
    promptPali: '"Where do you come from?" — Pāḷibhāsāya kathaṃ pucchitabbaṃ?',
    paliQuote: '?',
    optionsMm: [
      'Kiṃ nāma tvaṃ?',
      'Kuto āgacchasi?',
      'Kahaṃ vasasi?',
      'Ajja kiṃ karosi?',
    ],
    optionsEn: [
      'Kiṃ nāma tvaṃ?',
      'Kuto āgacchasi?',
      'Kahaṃ vasasi?',
      'Ajja kiṃ karosi?',
    ],
    optionsPali: [
      'Kiṃ nāma tvaṃ?',
      'Kuto āgacchasi?',
      'Kahaṃ vasasi?',
      'Ajja kiṃ karosi?',
    ],
    correctIndex: 1,
  ),
  _QuizQuestion(
    promptMm: 'ဓမ္မပဒဂါထာပါ ဤစာသား၏ အနက်အဓိပ္ပာယ်မှာ အဘယ်နည်း?',
    promptEn: 'What does this famous Dhammapada line mean?',
    promptPali: 'Dhammapada-gāthāya imassa padassa ko attho?',
    paliQuote: 'Manopubbaṅgamā dhammā',
    optionsMm: [
      'ကံတရားသည် အမြတ်ဆုံးဖြစ်၏',
      'စိတ်သည်သာ ရှေ့သွားရှိကုန်၏',
      'သီလသည် ချမ်းသာကို ပေး၏',
      'ပညာသည် အလင်းရောင်ဖြစ်၏',
    ],
    optionsEn: [
      'Kamma is the highest law',
      'Mind is the forerunner of all states',
      'Virtue brings happiness',
      'Wisdom is the brightest light',
    ],
    optionsPali: [
      'Kammaṃ seṭṭhaṃ hoti',
      'Cittaṃ sabbadhammānaṃ pubbaṅgamaṃ',
      'Sīlaṃ sukhaṃ deti',
      'Paññā āloko hoti',
    ],
    correctIndex: 1,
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

  late OnboardingLang _lang;
  int _step = 0;

  // Step 0: Email / Password
  bool _isSignInMode = false;
  bool _obscurePassword = true;
  bool _authBusy = false;
  String? _authError;
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  // Step 1: Identity & Smart Role Profile
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _vassaController = TextEditingController();
  String _userRole = 'unspecified';
  bool _showPersonalInfo = true;
  late PaliChatScript _preferredScript;
  String _avatarIcon = 'lotus';
  String _coverTheme = 'saffron';

  // Step 2: Fun Ice-Breakers
  final Set<String> _learningGoals = {'conversation'};
  int _dailyGoalMinutes = 15;
  final TextEditingController _bioController = TextEditingController();

  // Step 3: Mini Pāḷi Placement Quiz
  int _quizIndex = 0;
  int? _selectedOption;
  int _quizScore = 0;
  bool _quizCompleted = false;
  String _assignedLevel = 'beginner';
  int _earnedStarterXp = 20;

  // Step 4: Finishing
  bool _savingFinal = false;

  @override
  void initState() {
    super.initState();
    _lang = widget.initialMyanmar
        ? OnboardingLang.myanmar
        : OnboardingLang.english;
    _preferredScript = widget.initialMyanmar
        ? PaliChatScript.myanmar
        : PaliChatScript.roman;
    unawaited(_prefillExisting());
  }

  Future<void> _prefillExisting() async {
    final savedName = await PaliChatService.getSavedDisplayName();
    final savedRole = await PaliChatService.getSavedUserRole();
    final savedBio = await PaliChatService.getSavedBio();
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
    });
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

  String _t(String mm, String en, String pali) {
    switch (_lang) {
      case OnboardingLang.myanmar:
        return mm;
      case OnboardingLang.english:
        return en;
      case OnboardingLang.pali:
        return _preferredScript == PaliChatScript.myanmar
            ? PaliTransliteration.romanToMyanmar(pali)
            : pali;
    }
  }

  String _formatPali(String roman) => _preferredScript == PaliChatScript.myanmar
      ? PaliTransliteration.romanToMyanmar(roman)
      : roman;

  String _roleLabel(String role) {
    switch (role) {
      case 'bhikkhu':
        return _t('ရဟန်းတော်', 'Bhikkhu (Monk)', 'Bhikkhu');
      case 'samanera':
        return _t('သာမဏေ', 'Sāmaṇera (Novice)', 'Sāmaṇera');
      case 'silashin':
        return _t('သီလရှင်', 'Sīlashin (Nun)', 'Sīlavatī');
      case 'upasaka':
        return _t('အမျိုးသား', 'Male (Upāsaka)', 'Upāsaka');
      case 'upasika':
        return _t('အမျိုးသမီး', 'Female (Upāsikā)', 'Upāsikā');
      default:
        return _t('မဖော်ပြလိုပါ', 'Prefer not to say', 'Avyākataṃ');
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
        return _t('ပါဠိစကားပြော လေ့ကျင့်ရန်', 'Practice Pāḷi conversation', 'Pāḷi-sallāpa-sikkhā');
      case 'tipitaka':
        return _t('ပိဋကတ်စာပေ ဖတ်ရှုရန်', 'Read Tipiṭaka & Dhamma texts', 'Tipiṭaka-paṭhanaṃ');
      case 'grammar':
        return _t('ပါဠိသဒ္ဒါ လေ့လာရန်', 'Master Pāḷi grammar', 'Pāḷi-vyākaraṇaṃ');
      case 'exam':
        return _t('စာမေးပွဲအတွက် ပြင်ဆင်ရန်', 'Prepare for Pāḷi exams', 'Parikkhā-sajjanā');
      case 'friends':
        return _t('ပါဠိမိတ်ဆွေကောင်း ရှာရန်', 'Meet Pāḷi study partners', 'Kalyāṇamitta-gavesanā');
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
    switch (level) {
      case 'advanced':
        return _t('အဆင့်မြင့် — ပဏ္ဍိတ', 'Advanced · Paṇḍita', 'Paṇḍita (Uttama)');
      case 'intermediate':
        return _t('အလယ်အလတ် — ဝိဒူ', 'Intermediate · Vidū', 'Vidū (Majjhima)');
      default:
        return _t('အခြေခံ — သိဿ', 'Beginner · Sissa', 'Sissa (Ādikammika)');
    }
  }

  String _friendlyAuthError(Object error) {
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'email-already-in-use':
          return _t(
            'ဤအီးမေးလ်ဖြင့် အကောင့်ရှိပြီးသားဖြစ်ပါသည်။ အကောင့်ဝင်ရန် ပြောင်းနှိပ်ပါ။',
            'This email is already registered. Switch to Sign In.',
            'Ayaṃ ī-mel pubbe katā. Pavisituṃ vāyamatu.',
          );
        case 'invalid-email':
          return _t(
            'အီးမေးလ်ပုံစံ မမှန်ကန်ပါ။',
            'Please enter a valid email address.',
            'Sammā ī-mel likhatu.',
          );
        case 'weak-password':
          return _t(
            'စကားဝှက်သည် အနည်းဆုံး ၆ လုံးရှိရပါမည်။',
            'Password must be at least 6 characters.',
            'Guhyapadaṃ cha-akkharādhikaṃ hotu.',
          );
        case 'wrong-password':
        case 'user-not-found':
        case 'invalid-credential':
          return _t(
            'အီးမေးလ် သို့မဟုတ် စကားဝှက် မှားယွင်းနေပါသည်။',
            'Incorrect email or password.',
            'Ī-mel vā guhyapadaṃ vā micchā hoti.',
          );
        case 'network-request-failed':
          return _t(
            'အင်တာနက်ချိတ်ဆက်မှုကို စစ်ဆေးပြီး ထပ်ကြိုးစားပါ။',
            'Please check your internet connection.',
            'Antajāla-sambandhaṃ parikkhatu.',
          );
      }
    }
    return _t(
      'အကောင့်ချိတ်ဆက်ရာတွင် အခက်အခဲရှိနေပါသည်။ ထပ်ကြိုးစားပါ။',
      'Could not complete authentication. Please try again.',
      'Sambandho na sijjhati. Puna vāyamatu.',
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
          'Sammā ī-mel likhatu.',
        );
      });
      return;
    }
    if (password.length < 6) {
      setState(() {
        _authError = _t(
          'စကားဝှက် အနည်းဆုံး ၆ လုံး ထည့်သွင်းပါ။',
          'Password must be at least 6 characters.',
          'Guhyapadaṃ cha-akkharādhikaṃ hotu.',
        );
      });
      return;
    }

    setState(() {
      _authBusy = true;
      _authError = null;
    });
    try {
      if (_isSignInMode) {
        await PaliChatService.signInWithEmail(
          email: email,
          password: password,
        );
        final alreadyDone = await PaliChatService.isOnboardingCompleted();
        if (!mounted) return;
        if (alreadyDone) {
          widget.onCompleted();
          return;
        }
        await _prefillExisting();
      } else {
        await PaliChatService.registerWithEmail(
          email: email,
          password: password,
        );
      }
      if (!mounted) return;
      setState(() {
        _authBusy = false;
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

  Future<void> _continueAsGuest() async {
    setState(() {
      _authError = null;
      _step = 1;
    });
    if (PaliChatService.isFirebaseReady) {
      unawaited(PaliChatService.ensureSignedIn().catchError((_) => null));
    }
  }

  Future<void> _sendForgotPassword() async {
    final email = _emailController.text.trim();
    if (!email.contains('@')) {
      setState(() {
        _authError = _t(
          'စကားဝှက်ပြန်ယူရန် အီးမေးလ်ကို အရင်ထည့်ပါ။',
          'Enter your email first to reset your password.',
          'Paṭhamaṃ ī-mel likhatu.',
        );
      });
      return;
    }
    try {
      await PaliChatService.sendPasswordReset(email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _t(
              'စကားဝှက်ပြန်ယူရန် လင့်ခ်ကို အီးမေးလ်သို့ ပို့ပြီးပါပြီ။',
              'Password reset email sent!',
              'Guhyapada-paṭisandhāna-lekho pesito.',
            ),
          ),
        ),
      );
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _authError = _friendlyAuthError(e));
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
      if (_quizScore >= 5) {
        level = 'advanced';
        xp = 100;
      } else if (_quizScore >= 3) {
        level = 'intermediate';
        xp = 50;
      } else {
        level = 'beginner';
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
                  'Choose your Pāḷi level',
                  'Attano Pāḷi-pamāṇaṃ uccinatu',
                ),
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              for (final lvl in const ['beginner', 'intermediate', 'advanced'])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(
                        color: Theme.of(ctx).colorScheme.outlineVariant,
                      ),
                    ),
                    leading: Icon(
                      lvl == 'advanced'
                          ? Icons.workspace_premium_rounded
                          : lvl == 'intermediate'
                              ? Icons.school_rounded
                              : Icons.spa_rounded,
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
      _earnedStarterXp = chosen == 'advanced'
          ? 60
          : chosen == 'intermediate'
              ? 40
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

    await PaliChatService.setSavedDisplayName(name);
    await PaliChatService.setSavedUserRole(_userRole);
    await PaliChatService.setSavedAge(age);
    await PaliChatService.setSavedVassa(vassa);
    await PaliChatService.setShowPersonalInfo(_showPersonalInfo);
    await PaliChatService.setPreferredScript(_preferredScript);
    await PaliChatService.setSavedAvatarIcon(_avatarIcon);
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
        coverTheme: _coverTheme,
        interests: goals,
        userRole: _userRole,
        age: age,
        vassa: vassa,
        showPersonalInfo: _showPersonalInfo,
        learningGoals: goals,
        dailyGoalMinutes: _dailyGoalMinutes,
        onboardingCompleted: true,
        isOnline: true,
      ),
    );

    if (!mounted) return;
    setState(() => _savingFinal = false);
    widget.onCompleted();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final progress = (_step + 1) / _totalSteps;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Top Header: Back + Progress + 3-Language Switcher
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_rounded),
                    tooltip: _t('နောက်သို့', 'Back', 'Paṭinivattatu'),
                    onPressed: () {
                      if (_step > 0) {
                        setState(() => _step--);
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
                duration: const Duration(milliseconds: 240),
                child: KeyedSubtree(
                  key: ValueKey('onboarding_step_${_step}_$_quizIndex'),
                  child: _buildCurrentStep(cs),
                ),
              ),
            ),
          ],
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
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _langChip(cs, OnboardingLang.myanmar, 'မြန်မာ'),
          _langChip(cs, OnboardingLang.english, 'EN'),
          _langChip(cs, OnboardingLang.pali, 'Pāḷi'),
        ],
      ),
    );
  }

  Widget _langChip(ColorScheme cs, OnboardingLang lang, String label) {
    final selected = _lang == lang;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => setState(() => _lang = lang),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? cs.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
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
        return _buildStep0Auth(cs);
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

  // ── STEP 0: Welcome + Email & Password Account ────────────────────────────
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
            borderRadius: BorderRadius.circular(24),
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
                        'Svāgataṃ Pāḷi-sallāpa-sālāyaṃ!',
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
                  'အကောင့်ဖွင့်ပြီး သင့်ပါဠိအဆင့်ကို စစ်ဆေးကာ ကမ္ဘာတစ်ဝန်းမှ ပါဠိလေ့လာသူများနှင့် စကားပြောလေ့ကျင့်လိုက်ပါ။',
                  'Create your account, discover your Pāḷi level, and practice speaking with learners worldwide.',
                  'Attano lekhanaṃ katvā, Pāḷi-pamāṇaṃ ñatvā, sabbaloka-sissāhi saddhiṃ sallapatu.',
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

        // Sign Up / Sign In Switcher
        SegmentedButton<bool>(
          segments: [
            ButtonSegment<bool>(
              value: false,
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
              label: Text(
                _t('အကောင့်ဖွင့်မည်', 'Create Account', 'Nava-lekhanaṃ'),
              ),
            ),
            ButtonSegment<bool>(
              value: true,
              icon: const Icon(Icons.login_rounded, size: 18),
              label: Text(
                _t('အကောင့်ဝင်မည်', 'Sign In', 'Pavisatu'),
              ),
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
            labelText: _t('အီးမေးလ်လိပ်စာ', 'Email Address', 'Ī-mel ṭhānaṃ'),
            hintText: 'name@example.com',
            hintStyle: _kWesternInputStyle,
            prefixIcon: const Icon(Icons.email_outlined),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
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
            labelText: _t('စကားဝှက် (အနည်းဆုံး ၆ လုံး)', 'Password (min 6 chars)', 'Guhyapadaṃ'),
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
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),

        if (_isSignInMode)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _authBusy ? null : _sendForgotPassword,
              child: Text(
                _t('စကားဝှက် မေ့နေပါသလား?', 'Forgot password?', 'Guhyapadaṃ pamuṭṭhaṃ?'),
              ),
            ),
          )
        else
          const SizedBox(height: 12),

        if (_authError != null)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: cs.errorContainer,
              borderRadius: BorderRadius.circular(12),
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
              : Icon(_isSignInMode ? Icons.login_rounded : Icons.arrow_forward_rounded),
          label: Text(
            _isSignInMode
                ? _t('အီးမေးလ်ဖြင့် ဝင်ရောက်မည်', 'Sign In with Email', 'Ī-melena pavisatu')
                : _t('အီးမေးလ်ဖြင့် အကောင့်ဖွင့်မည်', 'Sign Up with Email', 'Ī-melena paṭṭhapetu'),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 14),

        Row(
          children: [
            const Expanded(child: Divider()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                _t('သို့မဟုတ်', 'or', 'vā'),
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
              ),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        const SizedBox(height: 10),

        OutlinedButton.icon(
          key: const Key('onboarding_guest_btn'),
          onPressed: _authBusy ? null : _continueAsGuest,
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          icon: const Icon(Icons.explore_outlined, size: 18),
          label: Text(
            _t(
              'Guest အဖြစ် ခဏစမ်းသုံးမည် (နောက်မှ အီးမေးလ်ချိတ်နိုင်)',
              'Continue as Guest (link email anytime)',
              'Atithi-bhāvena gacchatu',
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
          _t(
            'သင့်ကိုယ်ရေးအချက်အလက်',
            'Tell us about yourself',
            'Attano paricayaṃ likhatu',
          ),
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _t(
            'စကားပြောခန်းတွင် မိတ်ဆွေများ သင့်ကို မှတ်မိနိုင်ရန် ဖြည့်သွင်းပါ။',
            'Help fellow Pāḷi learners get to know you.',
            'Kalyāṇamittānaṃ ñātuṃ attano nāmaṃ ca bhāvaṃ ca likhatu.',
          ),
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13.5),
        ),
        const SizedBox(height: 18),

        TextField(
          key: const Key('onboarding_name_field'),
          controller: _nameController,
          maxLength: 50,
          decoration: InputDecoration(
            labelText: _t('အမည် / ဘွဲ့အမည် *', 'Display Name *', 'Nāmaṃ *'),
            hintText: _t('ဥပမာ — အရှင်အာနန္ဒာ / ဓမ္မပါလ', 'e.g. Dhammapāla', 'Dhammapālo'),
            prefixIcon: const Icon(Icons.badge_outlined),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        const SizedBox(height: 8),

        // Role / Status Selector
        Text(
          _t('အမျိုးအစား (ရဟန်း / သီလရှင် / လူပုဂ္ဂိုလ်)', 'Role / Gender', 'Bhāvo / Ṭhānaṃ'),
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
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

        // Smart Dynamic Age / Vassa Row
        Row(
          children: [
            if (monastic) ...[
              Expanded(
                child: TextField(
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
                    labelText: _t('ဝါတော် (Optional)', 'Vassa (Optional)', 'Vassaṃ'),
                    hintText: _t('ဥပမာ ၅', 'e.g. 5', '5'),
                    prefixIcon: const Icon(Icons.calendar_today_rounded, size: 18),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: TextField(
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
                      ? _t('သက်တော် (Optional)', 'Age (Optional)', 'Vayo')
                      : _t('အသက် (Optional)', 'Age (Optional)', 'Vayo'),
                  hintText: _t('ဥပမာ ၂၅', 'e.g. 25', '25'),
                  prefixIcon: const Icon(Icons.cake_outlined, size: 18),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _showPersonalInfo,
          onChanged: (v) => setState(() => _showPersonalInfo = v),
          title: Text(
            _t(
              'အသက် / ဝါတော်ကို Profile တွင် ပြသမည်',
              'Show age / vassa on public profile',
              'Vayaṃ ca vassaṃ ca dassetu',
            ),
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 10),

        // Preferred Pāḷi Script
        Text(
          _t('နှစ်သက်ရာ ပါဠိစာလုံးပုံစံ', 'Preferred Pāḷi Script', 'Pāḷi-akkharā'),
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
        ),
        const SizedBox(height: 8),
        SegmentedButton<PaliChatScript>(
          segments: [
            ButtonSegment(
              value: PaliChatScript.myanmar,
              label: Text(_t('မြန်မာပါဠိ', 'Myanmar Script', 'Mramma-akkharā')),
            ),
            ButtonSegment(
              value: PaliChatScript.roman,
              label: Text(_t('ရိုမာန်ပါဠိ', 'Roman Script', 'Roma-akkharā')),
            ),
          ],
          selected: {_preferredScript},
          onSelectionChanged: (s) => setState(() => _preferredScript = s.first),
        ),
        const SizedBox(height: 14),

        // Avatar Icon & Cover Theme Picker
        Text(
          _t('ပရိုဖိုင်သင်္ကေတနှင့် နောက်ခံအရောင်', 'Avatar Icon & Cover Theme', 'Cihnaṃ ca Vaṇṇo ca'),
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
        ),
        const SizedBox(height: 8),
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
        const SizedBox(height: 10),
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
                          ? const Icon(Icons.check_rounded, color: Colors.white, size: 18)
                          : null,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),

        FilledButton.icon(
          key: const Key('onboarding_step1_next_btn'),
          onPressed: () {
            if (_nameController.text.trim().isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    _t(
                      'အမည်ကို ထည့်သွင်းပေးပါ။',
                      'Please enter your display name.',
                      'Nāmaṃ likhatu.',
                    ),
                  ),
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
            _t('ရှေ့ဆက်မည်', 'Continue', 'Agge gacchatu'),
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
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        Text(
          _t(
            'သင့်ရည်မှန်းချက်ကို ပြောပြပါ',
            'Your Pāḷi Learning Journey',
            'Pāḷi-sikkhāya ajjhāsayo',
          ),
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _t(
            'ပါဠိဘာသာကို ဘာကြောင့် လေ့လာနေပါသလဲ? (တစ်ခုထက်ပို ရွေးနိုင်)',
            'Why are you learning Pāḷi? (Select all that apply)',
            'Kasmā Pāḷibhāsaṃ sikkhasi?',
          ),
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13.5),
        ),
        const SizedBox(height: 14),

        for (final goal in kPaliLearningGoals)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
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
                      : cs.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(14),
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

        const SizedBox(height: 14),
        Text(
          _t(
            'တစ်နေ့ ဘယ်လောက်အချိန်ပေးနိုင်မလဲ?',
            'Daily practice goal',
            'Devasika-kāla-pamāṇaṃ',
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
                            ? _t('၅ မိနစ်', '5 min', '5 min')
                            : mins == 15
                                ? _t('၁၅ မိနစ်', '15 min', '15 min')
                                : _t('၃၀ မိနစ်+', '30+ min', '30+ min'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    selected: _dailyGoalMinutes == mins,
                    onSelected: (_) => setState(() => _dailyGoalMinutes = mins),
                  ),
                ),
              ),
          ],
        ),

        const SizedBox(height: 16),
        TextField(
          controller: _bioController,
          maxLength: 140,
          maxLines: 2,
          decoration: InputDecoration(
            labelText: _t('မိတ်ဆက်စကားတို (Bio)', 'Short Bio (Optional)', 'Attano vacanaṃ'),
            hintText: _formatPali('Ahaṃ Pāḷibhāsaṃ sikkhāmi.'),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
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
                onPressed: () =>
                    setState(() => _bioController.text = _formatPali(starter)),
              ),
          ],
        ),

        const SizedBox(height: 20),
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
              'ပါဠိအဆင့် စစ်ဆေးကြည့်မည် (၁ မိနစ်)',
              'Take 1-Minute Pāḷi Level Check',
              'Pāḷi-parikkhaṃ karotu',
            ),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  // ── STEP 3: Fun 1-Minute Mini Pāḷi Placement Quiz ─────────────────────────
  Widget _buildStep3Quiz(ColorScheme cs) {
    final q = _kPlacementQuestions[_quizIndex];
    final prompt = _lang == OnboardingLang.myanmar
        ? q.promptMm
        : _lang == OnboardingLang.english
            ? q.promptEn
            : _formatPali(q.promptPali);
    final options = _lang == OnboardingLang.myanmar
        ? q.optionsMm
        : _lang == OnboardingLang.english
            ? q.optionsEn
            : [for (final o in q.optionsPali) _formatPali(o)];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: cs.primaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${_t('မေးခွန်း', 'Question', 'Pañho')} ${_quizIndex + 1} / ${_kPlacementQuestions.length}',
                style: TextStyle(
                  color: cs.onPrimaryContainer,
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
                _t('ကျော်ပြီး ကိုယ်တိုင်ရွေးမည်', 'Skip Quiz', 'Vissajjetu'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        Text(
          prompt,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        if (q.paliQuote != '?') ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cs.secondaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cs.secondary.withValues(alpha: 0.3)),
            ),
            child: Center(
              child: Text(
                _formatPali(q.paliQuote),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: cs.onSurface,
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),

        for (var i = 0; i < options.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _buildQuizOptionCard(cs, i, options[i], q.correctIndex),
          ),

        if (_selectedOption != null) ...[
          const SizedBox(height: 8),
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
                  ? _t('နောက်မေးခွန်း', 'Next Question', 'Para-pañho')
                  : _t('ရလဒ်ကြည့်မည်', 'See My Pāḷi Level', 'Phalaṃ passatu'),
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

    Color bg = cs.surfaceContainerLow;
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
      borderRadius: BorderRadius.circular(14),
      onTap: answered ? null : () => _selectQuizOption(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border, width: answered && (isCorrect || isSelected) ? 1.8 : 1),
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
    final coverColors = kPaliCoverThemes[_coverTheme] ?? kPaliCoverThemes['saffron']!;
    final displayName = _nameController.text.trim().isEmpty
        ? 'Pāḷi Learner'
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
              _t('သာဓု! အားလုံးအဆင်သင့်ဖြစ်ပါပြီ', 'Sādhu! You are all set!', 'Sādhu! Sabbaṃ sampannaṃ!'),
              style: TextStyle(
                color: cs.primary,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Preview of the User's New Social Profile Card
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
                radius: 36,
              ),
              const SizedBox(height: 12),
              Text(
                displayName,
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
                  _welcomeBadge(Icons.workspace_premium_rounded, _levelTitle(_assignedLevel)),
                  if (_userRole != 'unspecified')
                    _welcomeBadge(_roleIcon(_userRole), _roleLabel(_userRole)),
                  if (_showPersonalInfo && vassa != null)
                    _welcomeBadge(
                      Icons.calendar_today_rounded,
                      _t('$vassa ဝါ', '$vassa Vassa', '$vassa Vassa'),
                    ),
                  if (_showPersonalInfo && age != null)
                    _welcomeBadge(
                      Icons.cake_outlined,
                      _t('အသက် $age', 'Age $age', 'Vayo $age'),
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
                    const Icon(Icons.auto_awesome_rounded, color: Colors.amberAccent, size: 18),
                    const SizedBox(width: 6),
                    Text(
                      _quizCompleted
                          ? _t(
                              'စစ်ဆေးချက် $_quizScore / ${_kPlacementQuestions.length} မှန် • +$_earnedStarterXp XP ရရှိ!',
                              'Quiz $_quizScore / ${_kPlacementQuestions.length} • +$_earnedStarterXp Starter XP!',
                              'Parikkhā $_quizScore / ${_kPlacementQuestions.length} • +$_earnedStarterXp XP!',
                            )
                          : _t(
                              '+$_earnedStarterXp စတင်ခြင်း XP လက်ဆောင် ရရှိပါပြီ!',
                              '+$_earnedStarterXp Starter XP unlocked!',
                              '+$_earnedStarterXp XP laddhaṃ!',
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
            _t(
              'ပါဠိစကားပြောခန်းထဲ ဝင်မည်',
              'Enter Pāḷi Chat',
              'Pāḷi-sallāpaṃ pavisatu',
            ),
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
