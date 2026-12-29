import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../pali_name_helper.dart';
import '../pali_transliteration.dart';
import '../services/media_upload_service.dart';
import '../services/pali_chat_service.dart';
import '../widgets/pali_friends_sheet.dart';
import '../widgets/pali_moments_view.dart';
import '../widgets/pali_name_picker_sheet.dart';
import 'pali_chat_onboarding_screen.dart';

/// Dedicated Telegram-style profile & chat settings screen for Pāḷi Chat.
class ChatProfileScreen extends StatefulWidget {
  final bool isMyanmar;
  final bool requireVerifiedEmail;

  const ChatProfileScreen({
    super.key,
    required this.isMyanmar,
    this.requireVerifiedEmail = false,
  });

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
  bool _loading = true;
  bool _saving = false;
  bool _allowDm = true;
  String _userRole = 'unspecified';
  int? _savedAge;
  int? _savedVassa;
  int? _profileCreatedYear;
  DateTime? _lastLevelExamAt;
  bool _showPersonalInfo = true;
  bool _profilePublic = true;
  PaliChatScript _preferredScript = PaliChatScript.myanmar;
  String _paliLevel = 'vidu';
  DateTime? _rankAwardedAt;
  int? _avatarColor;
  String? _avatarIcon;
  String? _avatarPhotoUrl;
  bool _uploadingAvatar = false;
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

  String _formatProfileName(String text) =>
      PaliNameHelper.formatForScript(text, toMyanmar: widget.isMyanmar);

  String _formatProfileBio(String text) => PaliTransliteration.convertScript(
    text,
    toMyanmar: widget.isMyanmar,
    capitalizeSentences: true,
  );

  @override
  void initState() {
    super.initState();
    _preferredScript = widget.isMyanmar
        ? PaliChatScript.myanmar
        : PaliChatScript.roman;
    _loadProfile();
  }

  @override
  void didUpdateWidget(covariant ChatProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isMyanmar != widget.isMyanmar) {
      _preferredScript = widget.isMyanmar
          ? PaliChatScript.myanmar
          : PaliChatScript.roman;
      _nameController.text = _formatProfileName(_nameController.text);
      _bioController.text = _formatProfileBio(_bioController.text);
    }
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
    final avatarPhotoUrl = await PaliChatService.getSavedAvatarPhotoUrl();
    final coverTheme = await PaliChatService.getSavedCoverTheme();
    final interests = await PaliChatService.getSavedInterests();
    final userRole = await PaliChatService.getSavedUserRole();
    final age = await PaliChatService.getSavedAge();
    final vassa = await PaliChatService.getSavedVassa();
    final createdYear = await PaliChatService.getSavedProfileCreatedYear();
    final lastExamAt = await PaliChatService.getLastLevelExamAt();
    final awardedAt = await PaliChatService.getRankAwardedAt();
    final showPersonal = await PaliChatService.getShowPersonalInfo();
    final profilePublic = await PaliChatService.getProfilePublic();
    final blocked = await PaliChatService.getBlockedUserIds();
    final blockedNames = await PaliChatService.getBlockedUserNames();
    final stats = await PaliChatService.getChatStats();
    final progress = await PaliChatService.getStreakAndXp();
    if (!mounted) return;
    _nameController.text = _formatProfileName(name ?? '');
    _bioController.text = _formatProfileBio(bio ?? '');
    setState(() {
      _allowDm = allowDm;
      _userRole = userRole;
      _savedAge = age;
      _savedVassa = vassa;
      _profileCreatedYear = createdYear;
      _lastLevelExamAt = lastExamAt;
      _rankAwardedAt = awardedAt;
      _showPersonalInfo = showPersonal;
      _profilePublic = profilePublic;
      _preferredScript = script;
      _paliLevel = level;
      _avatarColor = avatarColor;
      _avatarIcon = avatarIcon;
      _avatarPhotoUrl = avatarPhotoUrl;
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

  bool get _needsVerifiedSignIn =>
      (widget.requireVerifiedEmail || PaliChatService.isFirebaseReady) &&
      !PaliChatService.hasVerifiedEmailSession;

  Future<void> _saveProfile() async {
    final isMm = widget.isMyanmar;
    if (_needsVerifiedSignIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMm
                ? 'အီးမေးလ်အကောင့် အတည်ပြုဝင်ရောက်ပြီးမှ ပရိုဖိုင် သိမ်းဆည်းနိုင်ပါသည်။'
                : 'Please sign in with a verified email account to save your profile.',
          ),
        ),
      );
      return;
    }
    final name = _nameController.text.trim().replaceAll(RegExp(r'\s+'), ' ');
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
    // Strictly enforce pure Pāḷi display names for everyone (no legacy bypass).
    final check = PaliNameHelper.validatePaliName(name);
    if (!check.isValid) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(isMm ? check.reasonMm : check.reasonEn)),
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
    await PaliChatService.setSavedAvatarPhotoUrl(_avatarPhotoUrl);
    await PaliChatService.setSavedCoverTheme(_coverTheme);
    await PaliChatService.setSavedInterests(_interests.toList());
    await PaliChatService.setShowPersonalInfo(_showPersonalInfo);
    await PaliChatService.setProfilePublic(_profilePublic);
    await PaliChatService.syncPublicProfile(
      displayName: name,
      paliLevel: _paliLevel,
      bio: _bioController.text,
      avatarColor: _avatarColor,
      avatarIcon: _avatarIcon,
      avatarPhotoUrl: _avatarPhotoUrl,
      clearAvatarPhoto: _avatarPhotoUrl == null,
      coverTheme: _coverTheme,
      interests: _interests.toList(),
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

  Future<String?> _promptPasswordForDelete(bool isMm) async {
    final ctrl = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isMm
              ? 'လုံခြုံရေးအတွက် စကားဝှက် ပြန်ရိုက်ထည့်ပါ'
              : 'Confirm your password',
        ),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          autofocus: true,
          decoration: InputDecoration(
            labelText: isMm ? 'လက်ရှိ စကားဝှက်' : 'Current password',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(isMm ? 'မဖျက်ပါ' : 'Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: Text(isMm ? 'အပြီးဖျက်မည်' : 'Delete permanently'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    return (result == null || result.isEmpty) ? null : result;
  }

  Future<void> _confirmDeleteAccount() async {
    final isMm = widget.isMyanmar;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isMm ? 'အကောင့် ဖျက်မလား?' : 'Delete Account?'),
        content: Text(
          isMm
              ? 'သင့်ပရိုဖိုင်၊ စကားပြောစာများ၊ DM နှင့် ပို့စ်များအားလုံးကို အပြီးတိုင် ဖျက်ပစ်ပါမည်။'
              : 'Your profile, chat messages, DMs, and posts will be permanently deleted.',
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
    } on Exception catch (e) {
      if (!mounted) return;
      final needsReauth =
          (e is FirebaseAuthException && e.code == 'requires-recent-login') ||
          e.toString().contains('requires-recent-login');
      if (needsReauth) {
        final pw = await _promptPasswordForDelete(isMm);
        if (pw == null || !mounted) return;
        try {
          await PaliChatService.deleteAccount(currentPassword: pw);
          if (!mounted) return;
          Navigator.pop(context, true);
          return;
        } catch (retryErr) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isMm
                    ? 'စကားဝှက် မှားနေပါသည် သို့မဟုတ် အကောင့်ဖျက်၍ မရပါ: $retryErr'
                    : 'Wrong password or could not delete account: $retryErr',
              ),
            ),
          );
          return;
        }
      }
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

  Future<void> _launchLevelUpExam() async {
    final isMm = widget.isMyanmar;
    if (_lastLevelExamAt != null) {
      final daysPassed = DateTime.now().difference(_lastLevelExamAt!).inDays;
      if (daysPassed < kLevelExamCooldownDays) {
        final remaining = kLevelExamCooldownDays - daysPassed;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isMm
                  ? 'လစဉ် အဆင့်တက်စာမေးပွဲကို နောက် $remaining ရက်အကြာမှ ထပ်ဖြေနိုင်ပါမည်။'
                  : 'You can retake the Monthly Level-Up Exam in $remaining day(s).',
            ),
          ),
        );
        return;
      }
    }
    final result = await Navigator.of(context)
        .push<({String level, int score})>(
          MaterialPageRoute(
            builder: (_) => PaliLevelExamScreen(
              isMyanmar: isMm,
              currentLevel: _paliLevel,
            ),
          ),
        );
    if (result == null || !mounted) return;
    final oldRank = paliRankIndex(_paliLevel);
    final newRank = paliRankIndex(result.level);
    final upgraded = newRank > oldRank;
    if (upgraded) {
      await PaliChatService.setSavedPaliLevel(result.level);
      await PaliChatService.recordActivity(xpGain: 50);
    }
    await PaliChatService.setLastLevelExamNow(rankUpgraded: upgraded);
    if (!mounted) return;
    if (upgraded) {
      final meta = paliRankMeta(result.level);
      setState(() {
        _paliLevel = result.level;
        _lastLevelExamAt = DateTime.now();
        _rankAwardedAt = DateTime.now();
        _xp += 50;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMm
                ? 'သာဓု! (${result.score}/10 မှန်) ${meta.titleMm} အဆင့်သို့ တက်လှမ်းပြီး +50 XP ရရှိပါပြီ!'
                : 'Sādhu! (${result.score}/10) Promoted to ${meta.titleEn} (+50 XP)!',
          ),
        ),
      );
    } else {
      setState(() => _lastLevelExamAt = DateTime.now());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMm
                ? 'ရမှတ် ${result.score}/10 (အောင်မှတ် ၈/၁၀) — နောက် ၁ လအကြာတွင် ထပ်မံဖြေဆိုနိုင်ပါသည်။'
                : 'Score ${result.score}/10 (need 8/10) — Keep studying and try again next month!',
          ),
        ),
      );
    }
  }

  Future<void> _showManageFriendsSheet(bool isMm) async {
    final following = await PaliChatService.getSavedFollowingUids();
    final profiles = await PaliChatService.getUsersByUids(following.toList());
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final theme = Theme.of(ctx);
          final colors = theme.colorScheme;
          return SafeArea(
            child: SizedBox(
              height: MediaQuery.sizeOf(ctx).height * 0.58,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
                    child: Row(
                      children: [
                        Icon(Icons.group_rounded, color: colors.primary),
                        const SizedBox(width: 8),
                        Text(
                          isMm
                              ? 'မိတ်ဆွေစာရင်း (${profiles.length})'
                              : 'My Friends (${profiles.length})',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: profiles.isEmpty
                        ? Center(
                            child: Text(
                              isMm
                                  ? 'ထည့်သွင်းထားသော မိတ်ဆွေ မရှိသေးပါ။\nပါဠိပို့စ်များမှ “+ မိတ်ဆွေ” နှိပ်၍ ထည့်နိုင်ပါသည်။'
                                  : 'No friends added yet.\nTap "+ Add" on any Pāḷi Post to prioritize their posts!',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(14),
                            itemCount: profiles.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, i) {
                              final u = profiles[i];
                              final rank = paliRankMeta(u.paliLevel);
                              return Card(
                                elevation: 0,
                                margin: EdgeInsets.zero,
                                color: colors.surfaceContainerLow,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: BorderSide(
                                    color: colors.outlineVariant.withValues(
                                      alpha: 0.5,
                                    ),
                                  ),
                                ),
                                child: ListTile(
                                  leading: buildPaliAvatar(
                                    context: ctx,
                                    name: _formatProfileName(u.displayName),
                                    avatarIcon: u.avatarIcon,
                                    avatarColor: u.avatarColor,
                                    avatarPhotoUrl: u.avatarPhotoUrl,
                                    radius: 19,
                                  ),
                                  title: Text(
                                    _formatProfileName(u.displayName),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    rank.label(isMm),
                                    style: TextStyle(
                                      color: Color(rank.colorValue),
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                  ),
                                  trailing: OutlinedButton(
                                    onPressed: () async {
                                      await PaliChatService.toggleFollowUser(
                                        u.uid,
                                      );
                                      setSheetState(
                                        () => profiles.removeAt(i),
                                      );
                                    },
                                    child: Text(
                                      isMm ? 'ဖြုတ်မည်' : 'Unfriend',
                                      style: const TextStyle(fontSize: 12),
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
          );
        },
      ),
    );
  }

  Future<void> _showAvatarPhotoOptions() async {
    if (_uploadingAvatar || !MediaUploadService.isImageUploadEnabled) return;
    final isMm = widget.isMyanmar;
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(isMm ? 'Gallery မှ ပုံရွေးမည်' : 'Choose from gallery'),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(isMm ? 'ကင်မရာဖြင့် ရိုက်မည်' : 'Take a photo'),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
            if (_avatarPhotoUrl != null && _avatarPhotoUrl!.isNotEmpty)
              ListTile(
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: Theme.of(ctx).colorScheme.error,
                ),
                title: Text(
                  isMm ? 'ပရိုဖိုင်ပုံ ဖယ်ရှားမည်' : 'Remove profile photo',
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
      await PaliChatService.syncPublicProfile(clearAvatarPhoto: true);
      if (!mounted) return;
      setState(() => _uploadingAvatar = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMm ? 'ပရိုဖိုင်ပုံ ဖယ်ရှားပြီးပါပြီ။' : 'Profile photo removed.',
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
      await PaliChatService.syncPublicProfile(avatarPhotoUrl: url);
      if (!mounted) return;
      setState(() {
        _avatarPhotoUrl = url;
        _uploadingAvatar = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMm ? 'ပရိုဖိုင်ပုံ တင်ပြီးပါပြီ။' : 'Profile photo updated.',
          ),
        ),
      );
    } on MediaUploadException catch (e) {
      if (!mounted) return;
      setState(() => _uploadingAvatar = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(isMm ? e.messageMm : e.messageEn)),
      );
    } on Object catch (_) {
      if (!mounted) return;
      setState(() => _uploadingAvatar = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMm
                ? 'ဓာတ်ပုံတင်၍ မရပါ။ ပြန်ကြိုးစားပါ။'
                : 'Could not upload photo. Please retry.',
          ),
        ),
      );
    }
  }

  Future<void> _showChangePasswordDialog() async {
    final isMm = widget.isMyanmar;
    final currentCtrl = TextEditingController();
    final nextCtrl = TextEditingController();
    var busy = false;
    String? err;
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isMm ? 'စကားဝှက် ပြောင်းရန်' : 'Change Password'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: currentCtrl,
                keyboardType: TextInputType.visiblePassword,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontFamilyFallback: ['Pyidaungsu'],
                ),
                decoration: InputDecoration(
                  labelText: isMm ? 'လက်ရှိ စကားဝှက်' : 'Current Password',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: nextCtrl,
                keyboardType: TextInputType.visiblePassword,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontFamilyFallback: ['Pyidaungsu'],
                ),
                decoration: InputDecoration(
                  labelText: isMm
                      ? 'စကားဝှက်အသစ် (အနည်းဆုံး ၆ လုံး)'
                      : 'New Password (min 6 chars)',
                ),
              ),
              if (err != null) ...[
                const SizedBox(height: 8),
                Text(
                  err!,
                  style: TextStyle(
                    color: Theme.of(ctx).colorScheme.error,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.pop(dialogCtx),
              child: Text(isMm ? 'ပယ်ဖျက်မည်' : 'Cancel'),
            ),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (currentCtrl.text.isEmpty ||
                          nextCtrl.text.length < 6) {
                        setDialogState(
                          () => err = isMm
                              ? 'စကားဝှက်အသစ်သည် အနည်းဆုံး ၆ လုံးရှိရမည်။'
                              : 'New password must be at least 6 characters.',
                        );
                        return;
                      }
                      setDialogState(() {
                        busy = true;
                        err = null;
                      });
                      try {
                        await PaliChatService.changePassword(
                          currentPassword: currentCtrl.text,
                          newPassword: nextCtrl.text,
                        );
                        if (!dialogCtx.mounted) return;
                        Navigator.pop(dialogCtx);
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isMm
                                  ? 'စကားဝှက် ပြောင်းလဲပြီးပါပြီ။'
                                  : 'Password updated successfully.',
                            ),
                          ),
                        );
                      } catch (e) {
                        setDialogState(() {
                          busy = false;
                          err = isMm
                              ? 'လက်ရှိစကားဝှက် မမှန်ကန်ပါ။'
                              : 'Current password is incorrect.';
                        });
                      }
                    },
              child: Text(isMm ? 'ပြောင်းမည်' : 'Update'),
            ),
          ],
        ),
      ),
    );
    currentCtrl.dispose();
    nextCtrl.dispose();
  }

  Future<void> _confirmSignOut() async {
    final isMm = widget.isMyanmar;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isMm ? 'အကောင့်မှ ထွက်မည်လား?' : 'Sign Out?'),
        content: Text(
          isMm
              ? 'အကောင့်မှ ထွက်လိုက်ပါက အီးမေးလ်ဖြင့် ပြန်ဝင်မှ စကားပြောခန်းနှင့် စာပို့ခြင်းကို အသုံးပြုနိုင်ပါမည်။'
              : 'After signing out, you will need to sign in with your verified email again to access chat.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(isMm ? 'မထွက်ပါ' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isMm ? 'ထွက်မည်' : 'Sign Out'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await PaliChatService.signOutAccount();
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final uid = PaliChatService.currentUid;
    final previewName = PaliNameHelper.formatDisplayNameWithRole(
      rawName: _nameController.text.trim(),
      userRole: _userRole,
      isMyanmar: isMm,
    );
    final initialBase = PaliNameHelper.cleanNameForInitial(previewName);
    final initialChar = initialBase.isNotEmpty
        ? initialBase.characters.first.toUpperCase()
        : 'P';

    return Scaffold(
      appBar: AppBar(
        title: Text(isMm ? 'စကားပြောခန်း ပရိုဖိုင်' : 'Chat Profile'),
        actions: [
          if (!_needsVerifiedSignIn)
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
          : _needsVerifiedSignIn
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 52,
                      color: colors.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isMm
                          ? 'ပရိုဖိုင် ပြင်ဆင်ရန် အီးမေးလ်အကောင့် ဝင်ပါ'
                          : 'Sign in with email to manage your profile',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isMm
                          ? 'ပါဠိစကားပြောခန်းနှင့် ပို့စ်များတွင် အသုံးပြုရန် အတည်ပြုပြီး အီးမေးလ်အကောင့်ဖြင့် ဝင်ရောက်ပေးပါ။'
                          : 'Please register or sign in with a verified email account to create and edit your Pali Bank profile.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () async {
                        final ok = await Navigator.of(context).push<bool>(
                          MaterialPageRoute<bool>(
                            builder: (routeCtx) => PaliChatOnboardingScreen(
                              initialMyanmar: isMm,
                              onCompleted: () =>
                                  Navigator.of(routeCtx).pop(true),
                              onExit: () => Navigator.of(routeCtx).pop(false),
                            ),
                          ),
                        );
                        if (ok == true && mounted) {
                          setState(() => _loading = true);
                          await _loadProfile();
                        }
                      },
                      icon: const Icon(Icons.login_rounded),
                      label: Text(
                        isMm ? 'အကောင့်ဝင်ရန် / ဖွင့်ရန်' : 'Sign in / Register',
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Rich Social Profile Cover Card
                Builder(
                  builder: (context) {
                    final coverColors =
                        kPaliCoverThemes[_coverTheme] ??
                        kPaliCoverThemes['saffron']!;
                    final rankMeta = paliRankMeta(_paliLevel);
                    final rankTitle = isMm
                        ? 'အဆင့် ${rankMeta.tier} • ${rankMeta.titleMm}'
                        : 'Rank ${rankMeta.tier} · ${rankMeta.titleEn}';
                    final nextGoal = _xp >= 500
                        ? ((_xp ~/ 250) + 1) * 250
                        : (_xp >= 300 ? 500 : (_xp >= 100 ? 300 : 100));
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
                                GestureDetector(
                                  onTap: MediaUploadService.isImageUploadEnabled
                                      ? _showAvatarPhotoOptions
                                      : null,
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      buildPaliAvatar(
                                        context: context,
                                        name: previewName.isNotEmpty
                                            ? previewName
                                            : initialChar,
                                        avatarIcon: _avatarIcon,
                                        avatarColor: _avatarColor,
                                        avatarPhotoUrl: _avatarPhotoUrl,
                                        radius: 34,
                                        isOnline: true,
                                      ),
                                      if (_uploadingAvatar)
                                        Positioned.fill(
                                          child: Container(
                                            decoration: const BoxDecoration(
                                              color: Colors.black45,
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Center(
                                              child: SizedBox(
                                                width: 22,
                                                height: 22,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2.5,
                                                      color: Colors.white,
                                                    ),
                                              ),
                                            ),
                                          ),
                                        )
                                      else if (MediaUploadService
                                          .isImageUploadEnabled)
                                        Positioned(
                                          right: -2,
                                          bottom: -2,
                                          child: Container(
                                            padding: const EdgeInsets.all(5),
                                            decoration: BoxDecoration(
                                              color: colors.primary,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: Colors.white,
                                                width: 2,
                                              ),
                                            ),
                                            child: const Icon(
                                              Icons.photo_camera_rounded,
                                              size: 14,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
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
                                    _formatProfileBio(
                                      _bioController.text.trim(),
                                    ),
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
                                if (PaliChatService.hasVerifiedEmailSession) ...[
                                  const SizedBox(height: 10),
                                  StreamBuilder<List<FriendRelation>>(
                                    stream:
                                        PaliChatService.watchMyFriendRelations(),
                                    builder: (ctx, fSnap) {
                                      final rels =
                                          fSnap.data ?? const <FriendRelation>[];
                                      final myUid =
                                          PaliChatService.currentUid ?? '';
                                      final friendsCount = rels
                                          .where((r) => r.isAccepted)
                                          .length;
                                      final incomingCount = rels
                                          .where((r) => r.isIncomingFor(myUid))
                                          .length;
                                      return InkWell(
                                        borderRadius: BorderRadius.circular(12),
                                        onTap: () => PaliFriendsSheet.show(
                                          context,
                                          isMyanmar: isMm,
                                          formatName: _formatProfileName,
                                          initialTabIndex:
                                              incomingCount > 0 ? 1 : 0,
                                          onOpenProfile: (_, _, _) {},
                                          onStartDm: (_, _) =>
                                              Navigator.pop(context),
                                        ),
                                        child: Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: colors.primaryContainer
                                                .withValues(alpha: 0.45),
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(
                                                Icons.group_rounded,
                                                size: 17,
                                                color: colors.primary,
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                incomingCount > 0
                                                    ? (isMm
                                                          ? 'သူငယ်ချင်း $friendsCount ဦး · တောင်းဆိုမှု $incomingCount'
                                                          : '$friendsCount Friends · $incomingCount Requests')
                                                    : (isMm
                                                          ? 'သူငယ်ချင်း $friendsCount ဦး'
                                                          : '$friendsCount Friends'),
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: colors.primary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ],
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
                  if (MediaUploadService.isImageUploadEnabled) ...[
                    Center(
                      child: OutlinedButton.icon(
                        onPressed: _uploadingAvatar
                            ? null
                            : _showAvatarPhotoOptions,
                        icon: const Icon(Icons.photo_camera_outlined, size: 18),
                        label: Text(
                          isMm
                              ? (_avatarPhotoUrl != null
                                    ? 'ပရိုဖိုင်ပုံ ပြောင်းလဲရန်'
                                    : 'ပရိုဖိုင်ပုံ တင်ရန်')
                              : (_avatarPhotoUrl != null
                                    ? 'Change Profile Photo'
                                    : 'Upload Profile Photo'),
                        ),
                      ),
                    ),
                    if (_avatarPhotoUrl == null || _avatarPhotoUrl!.isEmpty) ...[
                      const SizedBox(height: 4),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          isMm
                              ? 'ဓာတ်ပုံတင်ခြင်းမှာ မဖြစ်မနေမဟုတ်ပါ — မတင်လိုပါက အောက်မှ ပါဠိ Icon Avatar များ ရွေးနိုင်ပါသည်။ (ပုံထည့်ထားလျှင် မိတ်ဆွေများ ပိုမှတ်မိလွယ်ပါမည်။)'
                              : 'Photo is optional — add one so friends recognize you, or pick a Pāḷi icon avatar below.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                  ],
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
                  maxLength: 50,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: isMm
                        ? 'ပါဠိအမည် / ဘွဲ့အမည်'
                        : 'Pāḷi Display Name',
                    hintText: isMm
                        ? 'ဥပမာ - ဣန္ဒက, မေတ္တာ သို့မဟုတ် Indaka'
                        : 'e.g. Indaka, Mettā, Dhammapāla',
                    prefixIcon: const Icon(Icons.person_outline_rounded),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ActionChip(
                    avatar: const Icon(Icons.auto_awesome_rounded, size: 16),
                    label: Text(
                      isMm ? 'ပါဠိနာမည် ရွေးချယ်ရန်' : 'Choose a Pāḷi Name',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    onPressed: () async {
                      final picked = await PaliNamePickerSheet.show(
                        context,
                        isMyanmar: isMm,
                        userRole: _userRole,
                      );
                      if (picked == null || !mounted) return;
                      setState(() {
                        _nameController.text = picked;
                        _nameController.selection = TextSelection.fromPosition(
                          TextPosition(offset: picked.length),
                        );
                      });
                    },
                  ),
                ),
                Builder(
                  builder: (_) {
                    final raw = _nameController.text.trim();
                    if (raw.isEmpty) return const SizedBox.shrink();
                    final check = PaliNameHelper.validatePaliName(raw);
                    if (!check.isValid) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isMm ? check.reasonMm : check.reasonEn,
                              style: TextStyle(
                                fontSize: 12,
                                color: colors.error,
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
                                  isMm
                                      ? '“${check.suggestedClean}” ဟု ပြောင်းသုံးမည်'
                                      : 'Use “${check.suggestedClean}”',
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
                          color: colors.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${isMm ? 'ပြသမည့်ပုံစံ' : 'Preview'}:  $mmPreview  ·  $enPreview',
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    );
                  },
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
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                isMm
                                    ? 'အမျိုးအစား / အသက် / ဝါတော်'
                                    : 'Role, Age & Vassa',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.lock_outline_rounded,
                              size: 16,
                              color: colors.onSurfaceVariant,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            Chip(
                              avatar: const Icon(Icons.person_outline_rounded, size: 16),
                              label: Text(_roleDisplayLabel(_userRole, isMm)),
                            ),
                            if (isMonasticRole(_userRole) &&
                                PaliChatService.computeEffectiveYears(
                                      _savedVassa,
                                      _profileCreatedYear,
                                    ) !=
                                    null)
                              Chip(
                                avatar: const Icon(Icons.calendar_today_rounded, size: 15),
                                label: Text(
                                  isMm
                                      ? '${PaliChatService.computeEffectiveYears(_savedVassa, _profileCreatedYear)} ဝါ'
                                      : '${PaliChatService.computeEffectiveYears(_savedVassa, _profileCreatedYear)} Vassa',
                                ),
                              ),
                            if (PaliChatService.computeEffectiveYears(
                                  _savedAge,
                                  _profileCreatedYear,
                                ) !=
                                null)
                              Chip(
                                avatar: const Icon(Icons.cake_outlined, size: 15),
                                label: Text(
                                  isMm
                                      ? 'အသက် ${PaliChatService.computeEffectiveYears(_savedAge, _profileCreatedYear)}'
                                      : 'Age ${PaliChatService.computeEffectiveYears(_savedAge, _profileCreatedYear)}',
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isMm
                              ? 'အကောင့်ဖွင့်စဉ် သတ်မှတ်ထားပြီး နှစ်စဉ် အလိုအလျောက် တိုးပေးပါမည်။'
                              : 'Locked from onboarding and automatically incremented each year.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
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
                        Builder(
                          builder: (context) {
                            final rank = paliRankMeta(_paliLevel);
                            final rankColor = Color(rank.colorValue);
                            final nextRank = nextPaliRank(_paliLevel);
                            final daysLeft = _lastLevelExamAt == null
                                ? 0
                                : (kLevelExamCooldownDays -
                                          DateTime.now()
                                              .difference(_lastLevelExamAt!)
                                              .inDays)
                                      .clamp(0, kLevelExamCooldownDays);
                            return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: rankColor.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: rankColor.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(7),
                                        decoration: BoxDecoration(
                                          color: rankColor.withValues(
                                            alpha: 0.16,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: Icon(
                                          rank.icon,
                                          color: rankColor,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              isMm
                                                  ? '📜 ပါဠိပညာရှင် ဘွဲ့လက်မှတ်'
                                                  : '📜 Pāḷi Scholar Rank Card',
                                              style: theme.textTheme.labelSmall
                                                  ?.copyWith(
                                                    color:
                                                        colors.onSurfaceVariant,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                            ),
                                            Text(
                                              isMm
                                                  ? 'အဆင့် ${rank.tier}/6 — ${rank.titleMm}'
                                                  : 'Rank ${rank.tier}/6 · ${rank.titleEn}',
                                              style: theme.textTheme.titleMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w800,
                                                    color: rankColor,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Icon(
                                        Icons.lock_outline_rounded,
                                        size: 16,
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(99),
                                    child: LinearProgressIndicator(
                                      value: rank.tier / kPaliRanks.length,
                                      minHeight: 7,
                                      color: rankColor,
                                      backgroundColor:
                                          rankColor.withValues(alpha: 0.16),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: rank.canPublishPosts
                                              ? Colors.green.withValues(
                                                  alpha: 0.14,
                                                )
                                              : colors.surfaceContainerHighest,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Text(
                                          rank.canPublishPosts
                                              ? (isMm
                                                    ? '✅ ပါဠိပို့စ် တင်ခွင့် ပွင့်ပြီး'
                                                    : '✅ Pāḷi Posts unlocked')
                                              : (isMm
                                                    ? '🔒 မဟာပဏ္ဍိတ (အဆင့် ၅) တွင် ပို့စ်တင်ခွင့် ပွင့်မည်'
                                                    : '🔒 Posts unlock at Mahāpaṇḍita (Rank 5)'),
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                color: rank.canPublishPosts
                                                    ? Colors.green.shade800
                                                    : colors.onSurfaceVariant,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                      if (_rankAwardedAt != null)
                                        Text(
                                          isMm
                                              ? 'ရရှိရက်: ${_rankAwardedAt!.day}/${_rankAwardedAt!.month}/${_rankAwardedAt!.year}'
                                              : 'Awarded: ${_rankAwardedAt!.day}/${_rankAwardedAt!.month}/${_rankAwardedAt!.year}',
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                color: colors.onSurfaceVariant,
                                              ),
                                        ),
                                    ],
                                  ),
                                  if (nextRank != null) ...[
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            daysLeft > 0
                                                ? (isMm
                                                      ? 'နောက်စာမေးပွဲ (${nextRank.titleMm}) — နောက် $daysLeft ရက်အကြာ'
                                                      : 'Next exam (${nextRank.titleEn}) in $daysLeft day(s)')
                                                : (isMm
                                                      ? 'နောက်အဆင့် (${nextRank.titleMm}) စာမေးပွဲ ဖြေဆိုနိုင်ပြီ'
                                                      : 'Ready for ${nextRank.titleEn} Monthly Exam'),
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                                  color:
                                                      colors.onSurfaceVariant,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        FilledButton.tonalIcon(
                                          key: const Key(
                                            'chat_profile_level_exam_btn',
                                          ),
                                          onPressed: _launchLevelUpExam,
                                          icon: const Icon(
                                            Icons.quiz_rounded,
                                            size: 16,
                                          ),
                                          label: Text(
                                            isMm ? 'စာမေးပွဲ' : 'Exam',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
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
                      ListTile(
                        leading: Icon(
                          Icons.group_rounded,
                          color: colors.primary,
                        ),
                        title: Text(
                          isMm ? 'မိတ်ဆွေစာရင်း စီမံရန်' : 'Manage Friends',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          isMm
                              ? 'ပို့စ်များမှ Add ထားသူများကို ကြည့်ရှု/Unfriend လုပ်နိုင်သည်'
                              : 'View or unfriend people whose posts you prioritized',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _showManageFriendsSheet(isMm),
                      ),
                      const Divider(height: 1),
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
                                  fontFamily: PaliChatService.isAnonymous
                                      ? null
                                      : 'Inter',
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
                              FilledButton.tonalIcon(
                                onPressed: _showChangePasswordDialog,
                                icon: const Icon(Icons.lock_reset_rounded, size: 18),
                                label: Text(
                                  isMm ? 'စကားဝှက်ပြောင်းမည်' : 'Change Password',
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: _confirmSignOut,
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
                                _blockedNames[blockedUid] != null
                                    ? _formatProfileName(
                                        _blockedNames[blockedUid]!,
                                      )
                                    : (blockedUid.length >= 10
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
