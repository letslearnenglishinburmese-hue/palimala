import 'package:flutter/material.dart';

import '../services/tts_service.dart';

enum WelcomeStartDestination { home, gameArena, chat }

class AppWelcomeScreen extends StatefulWidget {
  final bool isMyanmar;
  final bool isDarkMode;
  final double textScale;
  final ValueChanged<bool> onSelectMyanmar;
  final ValueChanged<bool> onThemeChanged;
  final ValueChanged<double> onTextScaleChanged;
  final Future<void> Function(
    WelcomeStartDestination destination, {
    required bool enableDailyReminder,
  }) onComplete;

  const AppWelcomeScreen({
    super.key,
    required this.isMyanmar,
    required this.isDarkMode,
    required this.textScale,
    required this.onSelectMyanmar,
    required this.onThemeChanged,
    required this.onTextScaleChanged,
    required this.onComplete,
  });

  @override
  State<AppWelcomeScreen> createState() => _AppWelcomeScreenState();
}

class _AppWelcomeScreenState extends State<AppWelcomeScreen> {
  final PageController _pageController = PageController();
  int _page = 0;
  bool _enableDailyReminder = true;
  bool _finishing = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPage(int index) {
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _finish(WelcomeStartDestination destination) async {
    if (_finishing) return;
    setState(() => _finishing = true);
    try {
      await widget.onComplete(
        destination,
        enableDailyReminder: _enableDailyReminder,
      );
    } finally {
      if (mounted) {
        setState(() => _finishing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Top bar with Skip button
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 12, 4),
              child: Row(
                children: [
                  Row(
                    children: [
                      for (var i = 0; i < 3; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          margin: const EdgeInsets.only(right: 6),
                          height: 7,
                          width: _page == i ? 24 : 7,
                          decoration: BoxDecoration(
                            color: _page == i
                                ? cs.primary
                                : cs.outlineVariant,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                    ],
                  ),
                  const Spacer(),
                  TextButton(
                    key: const Key('welcome_skip_btn'),
                    onPressed: _finishing
                        ? null
                        : () => _finish(WelcomeStartDestination.home),
                    child: Text(
                      isMm ? 'ကျော်မည်' : 'Skip',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),

            // 3-Step PageView
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  _buildPage1Language(cs, isMm),
                  _buildPage2Highlights(cs, isMm),
                  _buildPage3Personalize(cs, isMm),
                ],
              ),
            ),

            // Bottom Navigation Controls
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
              child: _page < 2
                  ? Row(
                      children: [
                        if (_page > 0)
                          OutlinedButton.icon(
                            onPressed: () => _goToPage(_page - 1),
                            icon: const Icon(Icons.arrow_back_rounded, size: 18),
                            label: Text(isMm ? 'နောက်သို့' : 'Back'),
                          ),
                        const Spacer(),
                        FilledButton.icon(
                          key: const Key('welcome_next_btn'),
                          onPressed: () => _goToPage(_page + 1),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 22,
                              vertical: 13,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                          label: Text(
                            isMm ? 'ရှေ့ဆက်မည်' : 'Next',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    )
                  : SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        key: const Key('welcome_start_btn'),
                        onPressed: _finishing
                            ? null
                            : () => _finish(WelcomeStartDestination.home),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        icon: const Icon(Icons.rocket_launch_rounded),
                        label: Text(
                          isMm ? 'စတင်လေ့လာမည်' : 'Start Learning',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // ── PAGE 1: Welcome + Audio Taste + Language Selector ─────────────────────
  Widget _buildPage1Language(ColorScheme cs, bool isMm) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      children: [
        Center(
          child: Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [
                  cs.primaryContainer,
                  cs.secondaryContainer,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(
                color: cs.primary.withValues(alpha: 0.35),
                width: 2,
              ),
            ),
            padding: const EdgeInsets.all(10),
            child: ClipOval(
              child: Image.asset(
                'assets/pali_bank_logo.png',
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Icon(
                  Icons.spa_rounded,
                  size: 44,
                  color: cs.primary,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          isMm ? 'Pali Bank မှ ကြိုဆိုပါသည်' : 'Welcome to Pali Bank',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          isMm
              ? 'ပါဠိဘာသာကို လွယ်ကူပျော်ရွှင်စွာ လေ့လာနိုင်မည့် ကိုယ်ပိုင်သင်ခန်းစာဘဏ်'
              : 'Your modern companion for learning Pāḷi vocabulary, grammar & conversation',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: cs.onSurfaceVariant,
            fontSize: 13.5,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 14),

        // Interactive First Pāḷi Audio Taste Pill
        Center(
          child: InkWell(
            key: const Key('welcome_audio_taste_pill'),
            borderRadius: BorderRadius.circular(24),
            onTap: () => TtsService.speakPali('Suvatthi hotu'),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: cs.secondaryContainer.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: cs.secondary.withValues(alpha: 0.45)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.volume_up_rounded, size: 18, color: cs.primary),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      isMm
                          ? 'သုဝတ္ထိ ဟောတု! (နှိပ်၍ အသံစမ်းနားထောင်ပါ)'
                          : 'Suvatthi hotu! (Tap to hear Pāḷi)',
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: cs.onSecondaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),

        Text(
          isMm ? 'အသုံးပြုလိုသော ဘာသာစကား ရွေးချယ်ပါ' : 'Choose your language',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
        ),
        const SizedBox(height: 10),
        _languageCard(
          cs: cs,
          key: const Key('welcome_lang_mm'),
          selected: isMm,
          badge: 'မြန်မာ',
          title: 'မြန်မာဘာသာ (Myanmar)',
          subtitle: 'မြန်မာပါဠိနှင့် မြန်မာဘာသာပြန်ဖြင့် လေ့လာမည်',
          onTap: () => widget.onSelectMyanmar(true),
        ),
        const SizedBox(height: 10),
        _languageCard(
          cs: cs,
          key: const Key('welcome_lang_en'),
          selected: !isMm,
          badge: 'EN',
          title: 'English',
          subtitle: 'Learn with Roman Pāḷi script & English translations',
          onTap: () => widget.onSelectMyanmar(false),
        ),
      ],
    );
  }

  Widget _languageCard({
    required ColorScheme cs,
    required Key key,
    required bool selected,
    required String badge,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected
              ? cs.primaryContainer.withValues(alpha: 0.72)
              : cs.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? cs.primary : cs.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: selected
                  ? cs.primary
                  : cs.surfaceContainerHighest,
              child: Text(
                badge,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: selected ? cs.onPrimary : cs.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              Icon(Icons.check_circle_rounded, color: cs.primary, size: 22),
          ],
        ),
      ),
    );
  }

  // ── PAGE 2: Feature Highlights ────────────────────────────────────────────
  Widget _buildPage2Highlights(ColorScheme cs, bool isMm) {
    final highlights = [
      (
        Icons.menu_book_rounded,
        const Color(0xFF2E7D32),
        isMm ? 'ဝေါဟာရ၊ ဝါကျ၊ ပုံပြင်နှင့် အသံထွက်' : 'Vocabulary, Stories & Audio',
        isMm
            ? 'အင်တာနက်မရှိချိန်တွင်ပင် ပါဠိဝေါဟာရများ၊ စကားပြောပုံစံများနှင့် ပုံပြင်များကို အသံထွက်နှင့်တကွ လေ့လာနိုင်ပါသည်။'
            : 'Study Pāḷi words, dialogues, proverbs, and stories with pronunciation—even offline.',
      ),
      (
        Icons.sports_esports_rounded,
        const Color(0xFFEF6C00),
        isMm ? 'အဆင့် ၃ ဆင့် ပါဠိပဟေဠိကွင်း' : '3-Level Pāḷi Game Arena',
        isMm
            ? 'စကားလုံးတွဲ၊ ဝါကျစီ၊ သဒ္ဒါကွက်လပ်ဖြည့်နှင့် ဂါထာဆက် ဂိမ်း ၉ မျိုး ကစားရင်း XP နှင့် ကြယ်များ စုဆောင်းပါ။'
            : 'Play 9 interactive games across Beginner, Intermediate & Advanced levels to earn XP & stars.',
      ),
      (
        Icons.forum_rounded,
        const Color(0xFF1565C0),
        isMm ? 'ကမ္ဘာတစ်ဝန်း ပါဠိစကားပြောခန်း' : 'Global Pāḷi Chat & Moments',
        isMm
            ? 'မြန်မာပါဠိ ⇄ ရိုမာန်ပါဠိ အလိုအလျောက်ပြောင်းပေးသော စကားပြောခန်းတွင် မိတ်ဆွေများနှင့် လက်တွေ့လေ့ကျင့်ပါ။'
            : 'Practice real conversations with auto Myanmar ⇄ Roman script conversion and community Moments.',
      ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      children: [
        Text(
          isMm
              ? 'Pali Bank ဖြင့် ဘာတွေလေ့လာနိုင်မလဲ?'
              : 'Everything you need to master Pāḷi',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          isMm
              ? 'စာဖတ်ခြင်း၊ ဂိမ်းကစားခြင်းနှင့် လက်တွေ့စကားပြောခြင်းတို့ကို တစ်နေရာတည်းတွင် စုစည်းထားပါသည်။'
              : 'Reading, interactive games, and live community practice—all in one place.',
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13.5),
        ),
        const SizedBox(height: 16),
        for (final item in highlights)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: item.$2.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(item.$1, color: item.$2, size: 26),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.$3,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.$4,
                          style: TextStyle(
                            color: cs.onSurfaceVariant,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // ── PAGE 3: Personalize + Live Preview + Quick-Start ──────────────────────
  Widget _buildPage3Personalize(ColorScheme cs, bool isMm) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      children: [
        Text(
          isMm
              ? 'သင့်အတွက် အဆင်ပြေဆုံး ချိန်ညှိပါ'
              : 'Personalize your reading comfort',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 12),

        // Live Preview Card
        Card(
          color: cs.primaryContainer.withValues(alpha: 0.45),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMm ? 'နမူနာ စာလုံးပုံစံ (Live Preview)' : 'Live Preview',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: cs.primary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isMm ? 'ဓမ္မော (ပု) — တရားတော်' : 'Dhammo (M) — Truth / Teaching',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isMm
                      ? 'ဓမ္မော ဟဝေ ရက္ခတိ ဓမ္မစာရိံ။ (တရားသည် တရားကျင့်သူကို စောင့်ရှောက်၏။)'
                      : 'Dhammo have rakkhati dhammacāriṃ. (Dhamma protects the one who practices it.)',
                  style: TextStyle(
                    color: cs.onSurfaceVariant,
                    fontSize: 13.5,
                  ),
                ),
              ],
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
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  secondary: Icon(
                    widget.isDarkMode
                        ? Icons.dark_mode_rounded
                        : Icons.light_mode_rounded,
                  ),
                  title: Text(
                    isMm ? 'အမှောင်မုဒ် (Dark Mode)' : 'Dark Mode',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  value: widget.isDarkMode,
                  onChanged: widget.onThemeChanged,
                ),
                const Divider(height: 16),
                Text(
                  isMm ? 'စာလုံးအရွယ်အစား' : 'Text Size',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final opt in [
                      (0.9, isMm ? 'သေး' : 'Small'),
                      (1.0, isMm ? 'ပုံမှန်' : 'Normal'),
                      (1.15, isMm ? 'ကြီး' : 'Large'),
                    ])
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: ChoiceChip(
                            label: Center(child: Text(opt.$2)),
                            selected: (widget.textScale - opt.$1).abs() < 0.06,
                            onSelected: (_) => widget.onTextScaleChanged(opt.$1),
                          ),
                        ),
                      ),
                  ],
                ),
                const Divider(height: 16),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.notifications_active_outlined),
                  title: Text(
                    isMm
                        ? 'နေ့စဉ် ပါဠိစကားလုံး အသိပေးချက်'
                        : 'Daily Pāḷi Word Reminder',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    isMm
                        ? 'နေ့စဉ် စကားလုံးအသစ်များ Noti ဖြင့် သတိပေးမည်'
                        : 'Get daily Pāḷi vocabulary notifications',
                    style: const TextStyle(fontSize: 12),
                  ),
                  value: _enableDailyReminder,
                  onChanged: (v) => setState(() => _enableDailyReminder = v),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Community & 15-Day Auto-Delete Notice
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: cs.secondaryContainer.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: cs.secondary.withValues(alpha: 0.3)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 18,
                color: cs.onSecondaryContainer,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isMm
                      ? 'အသိပေးချက်: ပါဠိစကားပြောခန်းသည် ပါဠိဘာသာ လေ့ကျင့်ရန်အတွက်သာ ရည်ရွယ်ပြီး စာများကို ၁၅ ရက် သိမ်းဆည်းမှု မူဝါဒ (retention policy) သတ်မှတ်ထားပါသည်။ အရေးကြီးမှတ်စုများကို သီးသန့်သိမ်းဆည်းထားပါ။'
                      : 'Notice: Pāḷi Chat is dedicated strictly to Pāḷi practice. Messages follow a 15-day retention policy — please save important notes separately.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    color: cs.onSecondaryContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Quick-Start Shortcuts
        Text(
          isMm ? 'သို့မဟုတ် တိုက်ရိုက်စတင်ရန်' : 'Or jump straight into',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _finishing
                    ? null
                    : () => _finish(WelcomeStartDestination.gameArena),
                icon: const Icon(Icons.sports_esports_rounded, size: 18),
                label: Text(
                  isMm ? 'ဂိမ်းကွင်း' : 'Game Arena',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _finishing
                    ? null
                    : () => _finish(WelcomeStartDestination.chat),
                icon: const Icon(Icons.forum_rounded, size: 18),
                label: Text(
                  isMm ? 'စကားပြောခန်း' : 'Pāḷi Chat',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
