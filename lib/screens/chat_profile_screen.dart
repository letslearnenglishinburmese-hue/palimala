import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/pali_chat_service.dart';
import '../widgets/pali_moments_view.dart';

/// Dedicated Telegram-style profile & chat settings screen for Pāḷi Chat.
class ChatProfileScreen extends StatefulWidget {
  final bool isMyanmar;

  const ChatProfileScreen({super.key, required this.isMyanmar});

  @override
  State<ChatProfileScreen> createState() => _ChatProfileScreenState();
}

class _ChatProfileScreenState extends State<ChatProfileScreen> {
  static const _avatarPalette = <int>[
    0xFF1565C0,
    0xFF2E7D32,
    0xFF6A1B9A,
    0xFFC62828,
    0xFFEF6C00,
    0xFF00838F,
  ];

  final _nameController = TextEditingController();
  final _bioController = TextEditingController();
  final _ageController = TextEditingController();
  final _vassaController = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  bool _allowDm = true;
  String _userRole = 'unspecified';
  bool _showPersonalInfo = true;
  bool _profilePublic = true;
  PaliChatScript _preferredScript = PaliChatScript.myanmar;
  String _paliLevel = 'beginner';
  int? _avatarColor;
  String? _avatarIcon;
  String _coverTheme = 'saffron';
  Set<String> _interests = {};
  Set<String> _blockedUids = {};
  Map<String, String> _blockedNames = {};
  int _profileTab = 0; // 0 = Profile, 1 = Account, 2 = Privacy
  int _sentCount = 0;
  int _correctionsCount = 0;
  int _savedCount = 0;
  int _streakDays = 0;
  int _xp = 0;

  @override
  void initState() {
    super.initState();
    _preferredScript = widget.isMyanmar
        ? PaliChatScript.myanmar
        : PaliChatScript.roman;
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final name = await PaliChatService.getSavedDisplayName();
    final bio = await PaliChatService.getSavedBio();
    final allowDm = await PaliChatService.getAllowDm();
    final script = await PaliChatService.getPreferredScript(
      defaultMyanmar: widget.isMyanmar,
    );
    final level = await PaliChatService.getSavedPaliLevel();
    final avatarColor = await PaliChatService.getSavedAvatarColor();
    final avatarIcon = await PaliChatService.getSavedAvatarIcon();
    final coverTheme = await PaliChatService.getSavedCoverTheme();
    final interests = await PaliChatService.getSavedInterests();
    final userRole = await PaliChatService.getSavedUserRole();
    final age = await PaliChatService.getSavedAge();
    final vassa = await PaliChatService.getSavedVassa();
    final showPersonal = await PaliChatService.getShowPersonalInfo();
    final profilePublic = await PaliChatService.getProfilePublic();
    final blocked = await PaliChatService.getBlockedUserIds();
    final blockedNames = await PaliChatService.getBlockedUserNames();
    final stats = await PaliChatService.getChatStats();
    final progress = await PaliChatService.getStreakAndXp();
    if (!mounted) return;
    _nameController.text = name ?? '';
    _bioController.text = bio ?? '';
    _ageController.text = age != null ? '$age' : '';
    _vassaController.text = vassa != null ? '$vassa' : '';
    setState(() {
      _allowDm = allowDm;
      _userRole = userRole;
      _showPersonalInfo = showPersonal;
      _profilePublic = profilePublic;
      _preferredScript = script;
      _paliLevel = level;
      _avatarColor = avatarColor;
      _avatarIcon = avatarIcon;
      _coverTheme = coverTheme;
      _interests = interests.toSet();
      _blockedUids = blocked;
      _blockedNames = blockedNames;
      _sentCount = stats.sentCount;
      _correctionsCount = stats.correctionsCount;
      _savedCount = stats.savedCount;
      _streakDays = progress.streakDays;
      _xp = progress.xp;
      _loading = false;
    });
  }

  Future<void> _saveProfile() async {
    final isMm = widget.isMyanmar;
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMm ? 'ကျေးဇူးပြု၍ အမည်ထည့်သွင်းပါ။' : 'Please enter a display name.',
          ),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    await PaliChatService.setSavedDisplayName(name);
    await PaliChatService.setSavedBio(_bioController.text);
    await PaliChatService.setAllowDm(_allowDm);
    await PaliChatService.setPreferredScript(_preferredScript);
    await PaliChatService.setSavedPaliLevel(_paliLevel);
    await PaliChatService.setSavedAvatarColor(_avatarColor);
    await PaliChatService.setSavedAvatarIcon(_avatarIcon);
    await PaliChatService.setSavedCoverTheme(_coverTheme);
    await PaliChatService.setSavedInterests(_interests.toList());
    final parsedAge = int.tryParse(_ageController.text.trim());
    final parsedVassa = isMonasticRole(_userRole)
        ? int.tryParse(_vassaController.text.trim())
        : null;
    await PaliChatService.setSavedUserRole(_userRole);
    await PaliChatService.setSavedAge(parsedAge);
    await PaliChatService.setSavedVassa(parsedVassa);
    await PaliChatService.setShowPersonalInfo(_showPersonalInfo);
    await PaliChatService.setProfilePublic(_profilePublic);
    await PaliChatService.syncPublicProfile(
      displayName: name,
      paliLevel: _paliLevel,
      bio: _bioController.text,
      avatarColor: _avatarColor,
      avatarIcon: _avatarIcon,
      coverTheme: _coverTheme,
      interests: _interests.toList(),
      userRole: _userRole,
      age: parsedAge,
      vassa: parsedVassa,
      showPersonalInfo: _showPersonalInfo,
      profilePublic: _profilePublic,
      allowDm: _allowDm,
      isOnline: true,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isMm ? 'ပရိုဖိုင်ကို သိမ်းဆည်းပြီးပါပြီ။' : 'Profile saved.',
        ),
      ),
    );
    Navigator.pop(context, true);
  }

  Future<void> _showEmailAuthDialog({required bool isLink}) async {
    final isMm = widget.isMyanmar;
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    var busy = false;
    String? errorMsg;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(
            isLink
                ? (isMm ? 'အကောင့် ချိတ်ဆက်ရန်' : 'Link Email Account')
                : (isMm ? 'အကောင့်သို့ ဝင်ရောက်ရန်' : 'Sign In'),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                enableSuggestions: false,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontFamilyFallback: ['Pyidaungsu'],
                ),
                decoration: InputDecoration(
                  labelText: isMm ? 'အီးမေးလ် (Email)' : 'Email',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: passCtrl,
                keyboardType: TextInputType.visiblePassword,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontFamilyFallback: ['Pyidaungsu'],
                ),
                decoration: InputDecoration(
                  labelText: isMm ? 'စကားဝှက် (Password)' : 'Password (min 6 chars)',
                  border: const OutlineInputBorder(),
                ),
              ),
              if (errorMsg != null) ...[
                const SizedBox(height: 8),
                Text(
                  errorMsg!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 12.5,
                  ),
                ),
              ],
              if (!isLink)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: busy
                        ? null
                        : () async {
                            final email = emailCtrl.text.trim();
                            if (email.isEmpty) {
                              setDialogState(
                                () => errorMsg = isMm
                                    ? 'အီးမေးလ် အရင်ထည့်ပါ။'
                                    : 'Enter your email first.',
                              );
                              return;
                            }
                            try {
                              await PaliChatService.sendPasswordReset(email);
                              if (!dialogContext.mounted) return;
                              ScaffoldMessenger.of(dialogContext).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isMm
                                        ? 'Password reset link ပို့ပေးပြီးပါပြီ။'
                                        : 'Password reset email sent.',
                                  ),
                                ),
                              );
                            } catch (e) {
                              setDialogState(() => errorMsg = e.toString());
                            }
                          },
                    child: Text(
                      isMm ? 'စကားဝှက်မေ့နေပါသလား?' : 'Forgot password?',
                    ),
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.pop(dialogContext),
              child: Text(isMm ? 'ပယ်ဖျက်မည်' : 'Cancel'),
            ),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      final email = emailCtrl.text.trim();
                      final pass = passCtrl.text;
                      if (!email.contains('@') || pass.length < 6) {
                        setDialogState(
                          () => errorMsg = isMm
                              ? 'မှန်ကန်သော Email နှင့် အနည်းဆုံး ၆ လုံးပါ Password ထည့်ပါ။'
                              : 'Enter a valid email and at least 6 characters.',
                        );
                        return;
                      }
                      setDialogState(() {
                        busy = true;
                        errorMsg = null;
                      });
                      try {
                        if (isLink) {
                          await PaliChatService.linkEmailAccount(
                            email: email,
                            password: pass,
                          );
                        } else {
                          await PaliChatService.signInWithEmail(
                            email: email,
                            password: pass,
                          );
                        }
                        if (!dialogContext.mounted) return;
                        Navigator.pop(dialogContext);
                        await _loadProfile();
                        if (!mounted) return;
                        ScaffoldMessenger.of(this.context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isLink
                                  ? (isMm
                                        ? 'အကောင့် ချိတ်ဆက်ပြီးပါပြီ။'
                                        : 'Account linked!')
                                  : (isMm
                                        ? 'အကောင့်သို့ ဝင်ရောက်ပြီးပါပြီ။'
                                        : 'Signed in!'),
                            ),
                          ),
                        );
                      } catch (e) {
                        setDialogState(() {
                          busy = false;
                          errorMsg = e.toString();
                        });
                      }
                    },
              child: busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      isLink
                          ? (isMm ? 'ချိတ်ဆက်မည်' : 'Link')
                          : (isMm ? 'ဝင်မည်' : 'Sign In'),
                    ),
            ),
          ],
        ),
      ),
    );
    emailCtrl.dispose();
    passCtrl.dispose();
  }

  Future<void> _confirmDeleteAccount() async {
    final isMm = widget.isMyanmar;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isMm ? 'အကောင့် ဖျက်မလား?' : 'Delete Account?'),
        content: Text(
          isMm
              ? 'သင့်ပရိုဖိုင်နှင့် အကောင့်အချက်အလက်များကို အပြီးတိုင် ဖျက်ပစ်ပါမည်။'
              : 'Your profile and account will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(isMm ? 'မဖျက်ပါ' : 'Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isMm ? 'ဖျက်မည်' : 'Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await PaliChatService.deleteAccount();
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMm
                ? 'လုံခြုံရေးအရ အကောင့်ပြန်ဝင်ပြီးမှ ထပ်ကြိုးစားပါ: $e'
                : 'Please sign in again before deleting: $e',
          ),
        ),
      );
    }
  }

  String _roleDisplayLabel(String role, bool isMm) {
    switch (role) {
      case 'bhikkhu':
        return isMm ? 'ရဟန်းတော်' : 'Bhikkhu';
      case 'samanera':
        return isMm ? 'သာမဏေ' : 'Sāmaṇera';
      case 'silashin':
        return isMm ? 'သီလရှင်' : 'Sīlashin';
      case 'upasaka':
        return isMm ? 'အမျိုးသား' : 'Male';
      case 'upasika':
        return isMm ? 'အမျိုးသမီး' : 'Female';
      default:
        return isMm ? 'မဖော်ပြလိုပါ' : 'Unspecified';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    _ageController.dispose();
    _vassaController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final uid = PaliChatService.currentUid;
    final previewName = _nameController.text.trim();
    final initialChar = previewName.isNotEmpty
        ? previewName.characters.first.toUpperCase()
        : 'P';

    final levelTitle = switch (_paliLevel) {
      'intermediate' => isMm ? 'အလယ်အလတ်' : 'Intermediate',
      'advanced' => isMm ? 'ကျွမ်းကျင်' : 'Advanced',
      _ => isMm ? 'အခြေခံ' : 'Beginner',
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(isMm ? 'စကားပြောခန်း ပရိုဖိုင်' : 'Chat Profile'),
        actions: [
          FilledButton(
            onPressed: _saving || _loading ? null : _saveProfile,
            child: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(isMm ? 'သိမ်းမည်' : 'Save'),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Rich Social Profile Cover Card
                Builder(
                  builder: (context) {
                    final coverColors =
                        kPaliCoverThemes[_coverTheme] ??
                        kPaliCoverThemes['saffron']!;
                    final rankTitle = _xp >= 300
                        ? (isMm ? 'ပဏ္ဍိတ (Wise)' : 'Paṇḍita (Wise)')
                        : (_xp >= 100
                              ? (isMm ? 'ဝိဒူ (Scholar)' : 'Vidū (Scholar)')
                              : (isMm ? 'သိဿ (Learner)' : 'Sissa (Learner)'));
                    final nextGoal = _xp >= 300 ? 500 : (_xp >= 100 ? 300 : 100);
                    final progress = (_xp / nextGoal).clamp(0.0, 1.0);
                    return Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        color: colors.surfaceContainerLow,
                        border: Border.all(
                          color: colors.outlineVariant.withValues(alpha: 0.45),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: coverColors,
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                            child: Row(
                              children: [
                                buildPaliAvatar(
                                  context: context,
                                  name: previewName.isNotEmpty
                                      ? previewName
                                      : initialChar,
                                  avatarIcon: _avatarIcon,
                                  avatarColor: _avatarColor,
                                  radius: 34,
                                  isOnline: true,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        previewName.isNotEmpty
                                            ? previewName
                                            : (isMm
                                                  ? 'ပါဠိသင်ယူသူ'
                                                  : 'Pāḷi Learner'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.titleLarge
                                            ?.copyWith(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                            ),
                                      ),
                                      const SizedBox(height: 4),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          _coverBadge(
                                            rankTitle,
                                            Icons.workspace_premium_rounded,
                                          ),
                                          _coverBadge(
                                            '🔥 $_streakDays${isMm ? ' ရက်' : 'd'}',
                                            null,
                                          ),
                                          _coverBadge(levelTitle, null),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (_bioController.text.trim().isNotEmpty) ...[
                                  Text(
                                    _bioController.text.trim(),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      isMm
                                          ? 'လေ့လာမှု အဆင့်တိုးတက်မှု'
                                          : 'Rank Progress',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                    ),
                                    Text(
                                      '$_xp / $nextGoal XP',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: colors.primary,
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: progress,
                                    minHeight: 7,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                // Achievement Badges
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    if (_sentCount >= 1)
                                      _achievementPill(
                                        context,
                                        isMm ? '💬 ပထမစာပို့သူ' : '💬 First Chat',
                                      ),
                                    if (_correctionsCount >= 1)
                                      _achievementPill(
                                        context,
                                        isMm
                                            ? '✏️ သဒ္ဒါကူညီသူ'
                                            : '✏️ Helper',
                                      ),
                                    if (_streakDays >= 3)
                                      _achievementPill(
                                        context,
                                        isMm
                                            ? '🔥 ဇွဲကောင်းသူ'
                                            : '🔥 Consistent',
                                      ),
                                    if (!PaliChatService.isAnonymous)
                                      _achievementPill(
                                        context,
                                        isMm
                                            ? '✅ ချိတ်ဆက်ပြီး'
                                            : '✅ Verified',
                                      ),
                                  ],
                                ),
                                const Divider(height: 22),
                                Row(
                                  children: [
                                    _statCol(
                                      context,
                                      '$_sentCount',
                                      isMm ? 'ပို့ပြီးစာ' : 'Messages',
                                    ),
                                    _statCol(
                                      context,
                                      '$_correctionsCount',
                                      isMm ? 'ပြင်ဆင်ချက်' : 'Corrections',
                                    ),
                                    _statCol(
                                      context,
                                      '$_savedCount',
                                      isMm ? 'မှတ်ထားသည်' : 'Saved',
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 14),
                SegmentedButton<int>(
                  segments: [
                    ButtonSegment(
                      value: 0,
                      icon: const Icon(Icons.person_outline_rounded, size: 17),
                      label: Text(isMm ? 'ပရိုဖိုင်' : 'Profile'),
                    ),
                    ButtonSegment(
                      value: 1,
                      icon: const Icon(
                        Icons.manage_accounts_outlined,
                        size: 17,
                      ),
                      label: Text(isMm ? 'အကောင့်' : 'Account'),
                    ),
                    ButtonSegment(
                      value: 2,
                      icon: const Icon(Icons.shield_outlined, size: 17),
                      label: Text(isMm ? 'ကိုယ်ရေး' : 'Privacy'),
                    ),
                  ],
                  selected: {_profileTab},
                  onSelectionChanged: (val) =>
                      setState(() => _profileTab = val.first),
                ),
                const SizedBox(height: 14),
                if (_profileTab == 0) ...[
                  Center(
                    child: Wrap(
                      spacing: 10,
                      children: [
                        for (final c in _avatarPalette)
                          InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () => setState(() => _avatarColor = c),
                            child: Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: Color(c),
                                shape: BoxShape.circle,
                                border: _avatarColor == c
                                    ? Border.all(
                                        color: colors.onSurface,
                                        width: 2.5,
                                      )
                                    : null,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Curated Pāḷi Avatar Icon Picker
                  Center(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: Text(isMm ? 'စာလုံး' : 'Letter'),
                          selected: _avatarIcon == null,
                          onSelected: (_) => setState(() => _avatarIcon = null),
                        ),
                        for (final entry in kPaliAvatarIcons.entries)
                          ChoiceChip(
                            label: Icon(entry.value, size: 18),
                            selected: _avatarIcon == entry.key,
                            onSelected: (_) =>
                                setState(() => _avatarIcon = entry.key),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Cover Theme Picker
                  Center(
                    child: Wrap(
                      spacing: 8,
                      children: [
                        for (final entry in kPaliCoverThemes.entries)
                          InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () =>
                                setState(() => _coverTheme = entry.key),
                            child: Container(
                              width: 42,
                              height: 24,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(colors: entry.value),
                                borderRadius: BorderRadius.circular(12),
                                border: _coverTheme == entry.key
                                    ? Border.all(
                                        color: colors.onSurface,
                                        width: 2.2,
                                      )
                                    : null,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                TextField(
                  key: const Key('chat_profile_name_field'),
                  controller: _nameController,
                  maxLength: 40,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: isMm ? 'ပြသမည့် အမည်' : 'Display Name',
                    hintText: isMm
                        ? 'ဥပမာ - မောင်မောင် / ဓမ္မပါလ'
                        : 'e.g. Dhammapāla',
                    prefixIcon: const Icon(Icons.person_outline_rounded),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _bioController,
                  maxLength: 100,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: isMm ? 'ကိုယ်ရေးအကျဉ်း' : 'Bio / Status',
                    hintText: isMm
                        ? 'ဥပမာ - ပါဠိစကားပြော လေ့ကျင့်နေသူ'
                        : 'e.g. Practicing daily Pāḷi conversation',
                    prefixIcon: const Icon(Icons.notes_rounded),
                    border: const OutlineInputBorder(),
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
                          isMm
                              ? 'အမျိုးအစား / အသက် / ဝါတော်'
                              : 'Role, Age & Vassa',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final r in kPaliUserRoles)
                              ChoiceChip(
                                label: Text(_roleDisplayLabel(r, isMm)),
                                selected: _userRole == r,
                                onSelected: (_) =>
                                    setState(() => _userRole = r),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            if (isMonasticRole(_userRole)) ...[
                              Expanded(
                                child: TextField(
                                  controller: _vassaController,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(2),
                                  ],
                                  decoration: InputDecoration(
                                    labelText: isMm ? 'ဝါတော်' : 'Vassa',
                                    border: const OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: TextField(
                                controller: _ageController,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(3),
                                ],
                                decoration: InputDecoration(
                                  labelText: isMonasticRole(_userRole)
                                      ? (isMm ? 'သက်တော်' : 'Age')
                                      : (isMm ? 'အသက်' : 'Age'),
                                  border: const OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _showPersonalInfo,
                          onChanged: (v) =>
                              setState(() => _showPersonalInfo = v),
                          title: Text(
                            isMm
                                ? 'အသက် / ဝါတော်ကို Profile တွင် ပြသမည်'
                                : 'Show age / vassa publicly',
                            style: const TextStyle(fontSize: 13),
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
                        Text(
                          isMm
                              ? 'ဖတ်ရှုမည့် ပါဠိစာလုံးပုံစံ'
                              : 'Preferred Pāḷi Script',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isMm
                              ? 'အခြားသူများ ပို့လာသော စာနှင့် အမည်များကို ဤပုံစံဖြင့် ပြပေးပါမည်။'
                              : 'Incoming messages and sender names will be shown in this script.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          children: [
                            ChoiceChip(
                              label: Text(isMm ? 'မြန်မာပါဠိ' : 'Myanmar Pāḷi'),
                              selected:
                                  _preferredScript == PaliChatScript.myanmar,
                              onSelected: (_) => setState(
                                () => _preferredScript = PaliChatScript.myanmar,
                              ),
                            ),
                            ChoiceChip(
                              label: Text(isMm ? 'ရိုမာန်ပါဠိ' : 'Roman Pāḷi'),
                              selected:
                                  _preferredScript == PaliChatScript.roman,
                              onSelected: (_) => setState(
                                () => _preferredScript = PaliChatScript.roman,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 24),
                        Text(
                          isMm ? 'ပါဠိလေ့လာမှု အဆင့်' : 'Pāḷi Level',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            ChoiceChip(
                              label: Text(isMm ? 'အခြေခံ' : 'Beginner'),
                              selected: _paliLevel == 'beginner',
                              onSelected: (_) =>
                                  setState(() => _paliLevel = 'beginner'),
                            ),
                            ChoiceChip(
                              label: Text(isMm ? 'အလယ်အလတ်' : 'Intermediate'),
                              selected: _paliLevel == 'intermediate',
                              onSelected: (_) =>
                                  setState(() => _paliLevel = 'intermediate'),
                            ),
                            ChoiceChip(
                              label: Text(isMm ? 'ကျွမ်းကျင်' : 'Advanced'),
                              selected: _paliLevel == 'advanced',
                              onSelected: (_) =>
                                  setState(() => _paliLevel = 'advanced'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                ],
                if (_profileTab == 2) ...[
                Card(
                  child: Column(
                    children: [
                      SwitchListTile.adaptive(
                        title: Text(
                          isMm
                              ? 'ပရိုဖိုင်ကို အခြားသူများ ကြည့်ခွင့်ပြုမည်'
                              : 'Public Profile',
                        ),
                        subtitle: Text(
                          isMm
                              ? 'ပိတ်ထားပါက အခြားသူများသည် သင့်အမည်လောက်သာ မြင်နိုင်ပါမည်။'
                              : 'When off, other users only see your display name.',
                        ),
                        value: _profilePublic,
                        onChanged: (v) => setState(() => _profilePublic = v),
                      ),
                      const Divider(height: 1),
                      SwitchListTile.adaptive(
                        title: Text(
                          isMm
                              ? 'သီးသန့်စာ လက်ခံမည်'
                              : 'Allow Direct Messages',
                        ),
                        subtitle: Text(
                          isMm
                              ? 'အခြားသူများက သီးသန့်စကားပြောခွင့် တောင်းဆိုနိုင်ပါမည်။'
                              : 'Allow others to send you 1-on-1 message requests.',
                        ),
                        value: _allowDm,
                        onChanged: (v) => setState(() => _allowDm = v),
                      ),
                      if (uid != null && uid.isNotEmpty) ...[
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.fingerprint_rounded),
                          title: Text(
                            isMm ? 'အသုံးပြုသူ အမှတ်' : 'User ID',
                          ),
                          subtitle: Text(
                            uid.length >= 12
                                ? '${uid.substring(0, 12)}...'
                                : uid,
                          ),
                          trailing: IconButton(
                            tooltip: isMm ? 'ကူးယူရန်' : 'Copy ID',
                            icon: const Icon(Icons.copy_rounded, size: 18),
                            onPressed: () async {
                              await Clipboard.setData(ClipboardData(text: uid));
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isMm
                                        ? 'အမှတ်ကို ကူးယူပြီးပါပြီ။'
                                        : 'Copied ID.',
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                ],
                if (_profileTab == 1) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              PaliChatService.isAnonymous
                                  ? Icons.person_outline_rounded
                                  : Icons.verified_user_rounded,
                              color: PaliChatService.isAnonymous
                                  ? colors.primary
                                  : Colors.green.shade700,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                PaliChatService.isAnonymous
                                    ? (isMm
                                          ? 'ဧည့်သည်အကောင့် (Guest)'
                                          : 'Guest Account')
                                    : (PaliChatService.currentEmail ??
                                          (isMm ? 'ချိတ်ဆက်ပြီး အကောင့်' : 'Signed-in Account')),
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          PaliChatService.isAnonymous
                              ? (isMm
                                    ? 'ဖုန်းပြောင်းသုံးသည့်အခါ Chat နှင့် အခန်းများ မပျောက်စေရန် Email ဖြင့် ချိတ်ဆက်ထားနိုင်ပါသည်။'
                                    : 'Link an email & password to keep your chats and rooms across devices.')
                              : (isMm
                                    ? 'သင့်အကောင့်ကို လုံခြုံစွာ ချိတ်ဆက်ထားပြီး ဖြစ်ပါသည်။'
                                    : 'Your account is synced and secured.'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (PaliChatService.isAnonymous)
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              FilledButton.tonalIcon(
                                onPressed: () =>
                                    _showEmailAuthDialog(isLink: true),
                                icon: const Icon(Icons.link_rounded, size: 18),
                                label: Text(
                                  isMm
                                      ? 'အကောင့်ချိတ်ဆက်မည်'
                                      : 'Link Email',
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: () =>
                                    _showEmailAuthDialog(isLink: false),
                                icon: const Icon(Icons.login_rounded, size: 18),
                                label: Text(
                                  isMm ? 'အကောင့်ဟောင်းဝင်မည်' : 'Sign In',
                                ),
                              ),
                            ],
                          )
                        else
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () async {
                                  await PaliChatService.signOutAccount();
                                  if (!mounted) return;
                                  Navigator.pop(this.context, true);
                                },
                                icon: const Icon(Icons.logout_rounded, size: 18),
                                label: Text(isMm ? 'ထွက်မည်' : 'Sign Out'),
                              ),
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: colors.error,
                                ),
                                onPressed: _confirmDeleteAccount,
                                icon: const Icon(
                                  Icons.delete_forever_rounded,
                                  size: 18,
                                ),
                                label: Text(
                                  isMm ? 'အကောင့်ဖျက်မည်' : 'Delete Account',
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
                ],
                if (_profileTab == 2 && _blockedUids.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isMm
                                ? 'ပိတ်ပင်ထားသူများ (${_blockedUids.length})'
                                : 'Blocked Users (${_blockedUids.length})',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          for (final blockedUid in _blockedUids)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.block_rounded),
                              title: Text(
                                _blockedNames[blockedUid] ??
                                    (blockedUid.length >= 10
                                        ? '${blockedUid.substring(0, 10)}...'
                                        : blockedUid),
                              ),
                              trailing: TextButton(
                                onPressed: () async {
                                  await PaliChatService.unblockUser(blockedUid);
                                  if (!mounted) return;
                                  setState(() {
                                    _blockedUids.remove(blockedUid);
                                  });
                                },
                                child: Text(isMm ? 'ပြန်ဖွင့်မည်' : 'Unblock'),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (_profileTab == 2 && _blockedUids.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Center(
                      child: Text(
                        isMm
                            ? 'ပိတ်ပင်ထားသူ မရှိသေးပါ။'
                            : 'No blocked users.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                if (_profileTab == 1)
                  const SizedBox.shrink(),
              ],
            ),
    );
  }

  Widget _coverBadge(String text, IconData? icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: Colors.white),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _achievementPill(BuildContext context, String label) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: colors.secondaryContainer.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: colors.onSecondaryContainer,
        ),
      ),
    );
  }

  Widget _statCol(BuildContext context, String value, String label) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
