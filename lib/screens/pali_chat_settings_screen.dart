import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/chat_local_store.dart';
import '../services/haptic_service.dart';
import '../services/pali_ai_checker_service.dart';
import '../services/pali_chat_service.dart';
import '../services/tts_service.dart';
import 'chat_profile_screen.dart';

/// Resolves the background tint for a chat room wallpaper key.
Color? resolveChatWallpaperColor(String key, ColorScheme colors, bool isDark) {
  return switch (key) {
    'gold' => isDark ? const Color(0xFF241E14) : const Color(0xFFFFF8E8),
    'lotus' => isDark ? const Color(0xFF24171D) : const Color(0xFFFFF1F5),
    'forest' => isDark ? const Color(0xFF14221B) : const Color(0xFFF0FAF4),
    'midnight' => isDark ? const Color(0xFF111827) : const Color(0xFFEEF2F9),
    _ => null,
  };
}

class PaliChatSettingsScreen extends StatefulWidget {
  final bool isMyanmar;
  final VoidCallback? onOpenProfile;
  final Future<void> Function()? onSignedOut;
  final VoidCallback? onSettingsChanged;

  const PaliChatSettingsScreen({
    super.key,
    required this.isMyanmar,
    this.onOpenProfile,
    this.onSignedOut,
    this.onSettingsChanged,
  });

  @override
  State<PaliChatSettingsScreen> createState() => _PaliChatSettingsScreenState();
}

class _PaliChatSettingsScreenState extends State<PaliChatSettingsScreen> {
  bool _loading = true;
  bool _profilePublic = true;
  bool _showPersonalInfo = true;
  bool _allowDm = true;
  PaliChatScript _preferredScript = PaliChatScript.myanmar;
  ChatUserSettings _settings = const ChatUserSettings();
  double _ttsRate = 0.45;
  int _aiRemaining = PaliAiCheckerService.dailyLimit;
  List<String> _blockedUids = const [];
  int _hiddenDmCount = 0;
  QuietHoursConfig _quietHours = const QuietHoursConfig();
  bool _hapticsEnabled = true;

  bool get _isMm => widget.isMyanmar;
  String _t(String mm, String en) => _isMm ? mm : en;

  @override
  void initState() {
    super.initState();
    unawaited(_loadAll());
  }

  Future<void> _loadAll() async {
    final results = await Future.wait<dynamic>([
      PaliChatService.getProfilePublic(),
      PaliChatService.getShowPersonalInfo(),
      PaliChatService.getAllowDm(),
      PaliChatService.getPreferredScript(),
      PaliChatService.loadChatUserSettings(),
      PaliChatService.getBlockedUserIds(),
      PaliAiCheckerService.getRemainingToday(),
      PaliChatService.loadHiddenDmRooms(),
    ]);
    await TtsService.init();
    await HapticService.ensureLoaded();
    final quietHours = await ChatLocalStore.getQuietHours();
    if (!mounted) return;
    setState(() {
      _profilePublic = results[0] as bool;
      _showPersonalInfo = results[1] as bool;
      _allowDm = results[2] as bool;
      _preferredScript = results[3] as PaliChatScript;
      _settings = results[4] as ChatUserSettings;
      _blockedUids = (results[5] as Set<String>).toList();
      _aiRemaining = results[6] as int;
      _hiddenDmCount = PaliChatService.hiddenDmTimestamps.value.length;
      _ttsRate = TtsService.currentRate;
      _quietHours = quietHours;
      _hapticsEnabled = HapticService.enabledNotifier.value;
      _loading = false;
    });
  }

  Future<void> _updateSettings({
    bool? showOnlineStatus,
    bool? sendReadReceipts,
    double? chatFontScale,
    String? chatWallpaper,
    bool? liveScriptPreview,
    bool? mutePublicRoom,
  }) async {
    await PaliChatService.updateChatUserSettings(
      showOnlineStatus: showOnlineStatus,
      sendReadReceipts: sendReadReceipts,
      chatFontScale: chatFontScale,
      chatWallpaper: chatWallpaper,
      liveScriptPreview: liveScriptPreview,
      mutePublicRoom: mutePublicRoom,
    );
    if (!mounted) return;
    setState(() => _settings = PaliChatService.chatSettingsNotifier.value);
    widget.onSettingsChanged?.call();
  }

  Widget _sectionHeader(String title) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 16, 6, 8),
      child: Text(
        title,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  Widget _iosCard(List<Widget> children) {
    final colors = Theme.of(context).colorScheme;
    final separated = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        separated.add(
          Divider(
            height: 1,
            indent: 52,
            color: colors.outlineVariant.withValues(alpha: 0.55),
          ),
        );
      }
      separated.add(children[i]);
    }
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.7),
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(mainAxisSize: MainAxisSize.min, children: separated),
    );
  }

  Widget _iconBadge(IconData icon, Color color) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 18, color: color),
    );
  }

  Future<void> _showBlockedUsersSheet() async {
    final profiles = await PaliChatService.getUsersByUids(_blockedUids);
    final nameByUid = {
      for (final p in profiles) p.uid: p.displayName.trim(),
    };
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final colors = Theme.of(ctx).colorScheme;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _t('ပိတ်ပင်ထားသူများ စာရင်း', 'Blocked Users'),
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_blockedUids.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      child: Center(
                        child: Text(
                          _t(
                            'ပိတ်ပင်ထားသူ မရှိပါ။',
                            'No blocked users.',
                          ),
                          style: TextStyle(color: colors.onSurfaceVariant),
                        ),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 320),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: _blockedUids.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (_, idx) {
                          final uid = _blockedUids[idx];
                          final name =
                              nameByUid[uid] ??
                              (uid.length > 8 ? uid.substring(0, 8) : uid);
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              radius: 18,
                              backgroundColor: colors.errorContainer,
                              child: Icon(
                                Icons.block_rounded,
                                size: 18,
                                color: colors.onErrorContainer,
                              ),
                            ),
                            title: Text(name),
                            trailing: OutlinedButton(
                              onPressed: () async {
                                await PaliChatService.unblockUser(uid);
                                if (!mounted) return;
                                setState(() {
                                  _blockedUids = _blockedUids
                                      .where((e) => e != uid)
                                      .toList();
                                });
                                if (ctx.mounted) {
                                  setSheetState(() {});
                                }
                                widget.onSettingsChanged?.call();
                              },
                              child: Text(_t('ပြန်ဖွင့်မည်', 'Unblock')),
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

  Future<void> _showRulesDialog() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          _t('စကားပြောခန်း စည်းကမ်းနှင့် ဒေတာမူဝါဒ', 'Chat Rules & Data Policy'),
        ),
        content: Text(
          _t(
            '• ပါဠိစကားပြောခန်းသည် ပါဠိဘာသာ လေ့ကျင့်ရန် ရည်ရွယ်ထားပါသည်။\n'
            '• အများသုံးအခန်းနှင့် တစ်ဦးချင်းအခန်းများတွင် ပါဠိဘာသာဖြင့်သာ စာပို့နိုင်ပါသည်။\n'
            '• အချင်းချင်း ရိုသေလေးစားစွာ ဆွေးနွေးပါ။\n'
            '• စကားပြောစာများအတွက် ၁၅ ရက်၊ ပုံမှန်ပို့စ်များအတွက် ၆၀ ရက် သိမ်းဆည်းမှု မူဝါဒ (retention policy) သတ်မှတ်ထားပြီး၊ သင်ကိုယ်တိုင် မိမိစာ/ပို့စ် သို့မဟုတ် အကောင့်ကို အချိန်မရွေး ဖျက်သိမ်းနိုင်ပါသည်။',
            '• Pāḷi Chat is dedicated to practicing Pāḷi conversation.\n'
            '• Public and 1-on-1 rooms accept Pāḷi-only messages.\n'
            '• Please communicate respectfully with all learners.\n'
            '• Messages follow a 15-day retention policy and standard posts follow a 60-day retention policy. You can delete your own messages, posts, or entire account at any time.',
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_t('နားလည်ပါပြီ', 'Got it')),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(_t('အကောင့်မှ ထွက်မည်လား?', 'Sign out of Pāḷi Chat?')),
        content: Text(
          _t(
            'အကောင့်မှ ထွက်လိုက်ပါက နောက်တစ်ကြိမ် အီးမေးလ်ဖြင့် ပြန်ဝင်မှ စာပို့နိုင်ပါမည်။',
            'You will need to sign in again with your verified email to send messages.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(_t('မလုပ်တော့ပါ', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_t('ထွက်မည်', 'Sign out')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await PaliChatService.signOutAccount();
    if (!mounted) return;
    if (widget.onSignedOut != null) {
      await widget.onSignedOut!();
    }
    if (mounted) Navigator.pop(context, true);
  }

  Future<String?> _promptPasswordForDelete() async {
    final ctrl = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          _t(
            'လုံခြုံရေးအတွက် စကားဝှက် ပြန်ရိုက်ထည့်ပါ',
            'Confirm your password',
          ),
        ),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          autofocus: true,
          decoration: InputDecoration(
            labelText: _t('လက်ရှိ စကားဝှက်', 'Current password'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_t('မလုပ်တော့ပါ', 'Cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: Text(_t('အပြီးဖျက်မည်', 'Delete permanently')),
          ),
        ],
      ),
    );
    ctrl.dispose();
    return (result == null || result.isEmpty) ? null : result;
  }

  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          _t('အကောင့်ကို အပြီးဖျက်မည်လား?', 'Permanently delete account?'),
        ),
        content: Text(
          _t(
            'သင့်အကောင့်၊ စကားပြောစာများနှင့် ပါဠိပို့စ်များအားလုံး အပြီးတိုင် ဖျက်သိမ်းသွားမည်ဖြစ်ပြီး ပြန်ယူ၍ မရနိုင်ပါ။',
            'Your account, chat messages, and Pāḷi posts will be permanently deleted and cannot be recovered.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(_t('မလုပ်တော့ပါ', 'Cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_t('အပြီးဖျက်မည်', 'Delete permanently')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await PaliChatService.deleteAccount();
      if (!mounted) return;
      if (widget.onSignedOut != null) {
        await widget.onSignedOut!();
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      final needsReauth =
          (e is FirebaseAuthException && e.code == 'requires-recent-login') ||
          e.toString().contains('requires-recent-login');
      if (needsReauth) {
        final pw = await _promptPasswordForDelete();
        if (pw == null || !mounted) return;
        try {
          await PaliChatService.deleteAccount(currentPassword: pw);
          if (!mounted) return;
          if (widget.onSignedOut != null) {
            await widget.onSignedOut!();
          }
          if (mounted) Navigator.pop(context, true);
          return;
        } catch (_) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                _t(
                  'စကားဝှက် မှားနေပါသည် သို့မဟုတ် အကောင့်ဖျက်၍ မရပါ။',
                  'Incorrect password or unable to delete account.',
                ),
              ),
            ),
          );
          return;
        }
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _t(
              'အကောင့်ဖျက်ရန် မအောင်မြင်ပါ။ လတ်တလော ပြန်ဝင်ပြီးမှ ထပ်စမ်းကြည့်ပါ။',
              'Could not delete account. Please sign in again and retry.',
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final previewBg =
        resolveChatWallpaperColor(_settings.chatWallpaper, colors, isDark) ??
        colors.surfaceContainerLow;

    final wallpapers = const [
      ('default', 'မူလ', 'Default', Color(0xFF9E9E9E)),
      ('bodhi', 'ဗောဓိရွက်', 'Bodhi', Color(0xFFC09A52)),
      ('lotus_art', 'ကြာပွင့်', 'Lotus Art', Color(0xFFCB6F8A)),
      ('gold', 'ရွှေဝါနု', 'Soft Gold', Color(0xFFD99B26)),
      ('lotus', 'ကြာပန်းနု', 'Lotus', Color(0xFFD86C8A)),
      ('forest', 'စိမ်းနု', 'Forest', Color(0xFF2E8B57)),
      ('midnight', 'ညအမှောင်', 'Midnight', Color(0xFF3B5998)),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(_t('စကားပြောခန်း ဆက်တင်', 'Chat Settings')),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 32),
              children: [
                // 1. Privacy & Safety
                _sectionHeader(_t('ကိုယ်ရေးလုံခြုံမှုနှင့် ခွင့်ပြုချက်', 'Privacy & Safety')),
                _iosCard([
                  SwitchListTile.adaptive(
                    secondary: _iconBadge(
                      Icons.public_rounded,
                      const Color(0xFF1565C0),
                    ),
                    title: Text(_t('ပရိုဖိုင် အများမြင်ခွင့်', 'Public profile')),
                    subtitle: Text(
                      _t(
                        'ပိတ်ထားပါက အမည်နှင့် အဆင့်သာ မြင်ရမည်',
                        'When off, only name and rank are visible',
                      ),
                    ),
                    value: _profilePublic,
                    onChanged: (v) async {
                      setState(() => _profilePublic = v);
                      await PaliChatService.setProfilePublic(v);
                      unawaited(
                        PaliChatService.syncPublicProfile(profilePublic: v),
                      );
                    },
                  ),
                  SwitchListTile.adaptive(
                    secondary: _iconBadge(
                      Icons.visibility_outlined,
                      const Color(0xFF00838F),
                    ),
                    title: Text(_t('အသက် / ဝါတော် ပြသမည်', 'Show age & vassa')),
                    value: _showPersonalInfo,
                    onChanged: (v) async {
                      setState(() => _showPersonalInfo = v);
                      await PaliChatService.setShowPersonalInfo(v);
                      unawaited(
                        PaliChatService.syncPublicProfile(showPersonalInfo: v),
                      );
                    },
                  ),
                  SwitchListTile.adaptive(
                    secondary: _iconBadge(
                      Icons.chat_bubble_outline_rounded,
                      const Color(0xFF2E7D32),
                    ),
                    title: Text(_t('တစ်ဦးချင်း စာပို့ခွင့် (DM)', 'Allow direct messages')),
                    value: _allowDm,
                    onChanged: (v) async {
                      setState(() => _allowDm = v);
                      await PaliChatService.setAllowDm(v);
                      unawaited(PaliChatService.syncPublicProfile(allowDm: v));
                    },
                  ),
                  SwitchListTile.adaptive(
                    secondary: _iconBadge(
                      Icons.person_outline_rounded,
                      const Color(0xFF0F766E),
                    ),
                    title: Text(
                      _t('အွန်လိုင်း / နောက်ဆုံးဝင်ချိန် ပြသမည်', 'Show online status'),
                    ),
                    value: _settings.showOnlineStatus,
                    onChanged: (v) => _updateSettings(showOnlineStatus: v),
                  ),
                  SwitchListTile.adaptive(
                    secondary: _iconBadge(
                      Icons.done_all_rounded,
                      const Color(0xFF1976D2),
                    ),
                    title: Text(
                      _t('စာဖတ်ပြီးကြောင်း အမှန်ခြစ် (✓✓)', 'Read receipts'),
                    ),
                    value: _settings.sendReadReceipts,
                    onChanged: (v) => _updateSettings(sendReadReceipts: v),
                  ),
                  ListTile(
                    leading: _iconBadge(Icons.block_rounded, colors.error),
                    title: Text(_t('ပိတ်ပင်ထားသူများ စာရင်း', 'Blocked users')),
                    subtitle: Text(
                      _t(
                        '${_blockedUids.length} ဦး ပိတ်ပင်ထားသည်',
                        '${_blockedUids.length} blocked',
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _showBlockedUsersSheet,
                  ),
                ]),

                // 2. Chat Appearance
                _sectionHeader(_t('စကားပြောခန်း အပြင်အဆင်', 'Chat Appearance')),
                _iosCard([
                  // Live Preview Box
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    color: previewBg,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: colors.outlineVariant.withValues(
                                  alpha: 0.6,
                                ),
                              ),
                            ),
                            child: Text(
                              _preferredScript == PaliChatScript.myanmar
                                  ? 'သုခီ ဟောတု ဘန္တေ။'
                                  : 'Sukhī hotu bhante.',
                              style: TextStyle(
                                fontSize: 14.5 * _settings.chatFontScale,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: colors.primaryContainer,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              _preferredScript == PaliChatScript.myanmar
                                  ? 'အဟံ အဇ္ဇ ပါဠိဘာသံ သိက္ခာမိ။'
                                  : 'Ahaṃ ajja Pāḷibhāsaṃ sikkhāmi.',
                              style: TextStyle(
                                fontSize: 14.5 * _settings.chatFontScale,
                                color: colors.onPrimaryContainer,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _iconBadge(
                              Icons.text_fields_rounded,
                              const Color(0xFF6A1B9A),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              _t('စာလုံးအရွယ်အစား', 'Chat font size'),
                              style: theme.textTheme.bodyLarge,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: SegmentedButton<double>(
                            segments: [
                              ButtonSegment(
                                value: 0.9,
                                label: Text(_t('သေး', 'Small')),
                              ),
                              ButtonSegment(
                                value: 1.0,
                                label: Text(_t('ပုံမှန်', 'Normal')),
                              ),
                              ButtonSegment(
                                value: 1.15,
                                label: Text(_t('ကြီး', 'Large')),
                              ),
                            ],
                            selected: {
                              _settings.chatFontScale <= 0.94
                                  ? 0.9
                                  : (_settings.chatFontScale >= 1.08
                                        ? 1.15
                                        : 1.0),
                            },
                            onSelectionChanged: (s) =>
                                _updateSettings(chatFontScale: s.first),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _iconBadge(
                              Icons.palette_outlined,
                              const Color(0xFFD84315),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              _t('စကားပြောခန်း နောက်ခံအရောင်', 'Chat wallpaper'),
                              style: theme.textTheme.bodyLarge,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final wp in wallpapers)
                              ChoiceChip(
                                avatar: CircleAvatar(
                                  radius: 7,
                                  backgroundColor: wp.$4,
                                ),
                                label: Text(_t(wp.$2, wp.$3)),
                                selected: _settings.chatWallpaper == wp.$1,
                                onSelected: (_) =>
                                    _updateSettings(chatWallpaper: wp.$1),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _iconBadge(
                              Icons.translate_rounded,
                              const Color(0xFF00695C),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              _t('မူလ ပါဠိစာလုံးပုံစံ', 'Default Pāḷi script'),
                              style: theme.textTheme.bodyLarge,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: SegmentedButton<PaliChatScript>(
                            segments: [
                              ButtonSegment(
                                value: PaliChatScript.myanmar,
                                label: Text(_t('မြန်မာပါဠိ', 'Myanmar Pāḷi')),
                              ),
                              ButtonSegment(
                                value: PaliChatScript.roman,
                                label: Text(_t('ရိုမာန်ပါဠိ', 'Roman Pāḷi')),
                              ),
                            ],
                            selected: {_preferredScript},
                            onSelectionChanged: (s) async {
                              final next = s.first;
                              setState(() => _preferredScript = next);
                              await PaliChatService.setPreferredScript(next);
                              widget.onSettingsChanged?.call();
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  SwitchListTile.adaptive(
                    secondary: _iconBadge(
                      Icons.bedtime_outlined,
                      const Color(0xFF3949AB),
                    ),
                    title: Text(
                      _t(
                        'ညအိပ်ချိန် Noti ပိတ်ချိန် (Quiet Hours)',
                        'Quiet Hours (DND)',
                      ),
                    ),
                    subtitle: Text(
                      _quietHours.enabled
                          ? _quietHours.formatWindow()
                          : _t(
                              'ပိတ်ထားသည် — ဥပမာ 22:00 – 05:00',
                              'Off — e.g. 22:00 – 05:00',
                            ),
                    ),
                    value: _quietHours.enabled,
                    onChanged: (val) async {
                      final next = QuietHoursConfig(
                        enabled: val,
                        startHour: _quietHours.startHour,
                        startMinute: _quietHours.startMinute,
                        endHour: _quietHours.endHour,
                        endMinute: _quietHours.endMinute,
                      );
                      setState(() => _quietHours = next);
                      await ChatLocalStore.setQuietHours(next);
                    },
                  ),
                  if (_quietHours.enabled)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () async {
                                final picked = await showTimePicker(
                                  context: context,
                                  initialTime: TimeOfDay(
                                    hour: _quietHours.startHour,
                                    minute: _quietHours.startMinute,
                                  ),
                                );
                                if (picked == null) return;
                                final next = QuietHoursConfig(
                                  enabled: true,
                                  startHour: picked.hour,
                                  startMinute: picked.minute,
                                  endHour: _quietHours.endHour,
                                  endMinute: _quietHours.endMinute,
                                );
                                setState(() => _quietHours = next);
                                await ChatLocalStore.setQuietHours(next);
                              },
                              child: Text(
                                '${_t('စတင်', 'Start')}: ${_quietHours.startHour.toString().padLeft(2, '0')}:${_quietHours.startMinute.toString().padLeft(2, '0')}',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () async {
                                final picked = await showTimePicker(
                                  context: context,
                                  initialTime: TimeOfDay(
                                    hour: _quietHours.endHour,
                                    minute: _quietHours.endMinute,
                                  ),
                                );
                                if (picked == null) return;
                                final next = QuietHoursConfig(
                                  enabled: true,
                                  startHour: _quietHours.startHour,
                                  startMinute: _quietHours.startMinute,
                                  endHour: picked.hour,
                                  endMinute: picked.minute,
                                );
                                setState(() => _quietHours = next);
                                await ChatLocalStore.setQuietHours(next);
                              },
                              child: Text(
                                '${_t('ပြီးဆုံး', 'End')}: ${_quietHours.endHour.toString().padLeft(2, '0')}:${_quietHours.endMinute.toString().padLeft(2, '0')}',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  SwitchListTile.adaptive(
                    secondary: _iconBadge(
                      Icons.vibration_rounded,
                      const Color(0xFF00897B),
                    ),
                    title: Text(
                      _t('ညင်သာသော တုန်ခါမှု (Haptics)', 'Haptic feedback'),
                    ),
                    value: _hapticsEnabled,
                    onChanged: (val) async {
                      setState(() => _hapticsEnabled = val);
                      await HapticService.setEnabled(val);
                      if (val) HapticService.light();
                    },
                  ),
                  SwitchListTile.adaptive(
                    secondary: _iconBadge(
                      Icons.edit_note_rounded,
                      const Color(0xFF4527A0),
                    ),
                    title: Text(
                      _t(
                        'စာရိုက်စဉ် အခြားစာလုံး ကြိုတင်ပြသမည်',
                        'Live dual-script preview',
                      ),
                    ),
                    value: _settings.liveScriptPreview,
                    onChanged: (v) => _updateSettings(liveScriptPreview: v),
                  ),
                ]),

                // 3. Notifications & Audio
                _sectionHeader(
                  _t('အသိပေးချက်နှင့် အသံ', 'Notifications & Audio'),
                ),
                _iosCard([
                  SwitchListTile.adaptive(
                    secondary: _iconBadge(
                      _settings.mutePublicRoom
                          ? Icons.volume_off_rounded
                          : Icons.notifications_active_outlined,
                      const Color(0xFFE65100),
                    ),
                    title: Text(
                      _t('အများသုံးအခန်း အသံပိတ်မည်', 'Mute public chat room'),
                    ),
                    subtitle: Text(
                      _t(
                        'အများသုံးအခန်း မဖတ်ရသေးသော အစက်မပြပါ',
                        'Hide unread dot for the public room',
                      ),
                    ),
                    value: _settings.mutePublicRoom,
                    onChanged: (v) => _updateSettings(mutePublicRoom: v),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _iconBadge(
                              Icons.speed_rounded,
                              const Color(0xFF283593),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              _t('ပါဠိအသံထွက် အမြန်နှုန်း', 'Pāḷi audio speed'),
                              style: theme.textTheme.bodyLarge,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: SegmentedButton<double>(
                            segments: [
                              ButtonSegment(
                                value: 0.35,
                                label: Text(_t('နှေး', 'Slow')),
                              ),
                              ButtonSegment(
                                value: 0.45,
                                label: Text(_t('ပုံမှန်', 'Normal')),
                              ),
                              ButtonSegment(
                                value: 0.60,
                                label: Text(_t('မြန်', 'Fast')),
                              ),
                            ],
                            selected: {
                              _ttsRate <= 0.39
                                  ? 0.35
                                  : (_ttsRate >= 0.53 ? 0.60 : 0.45),
                            },
                            onSelectionChanged: (s) async {
                              final rate = s.first;
                              setState(() => _ttsRate = rate);
                              await TtsService.setSpeechRate(rate);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ]),

                // 4. AI & Chat Tools
                _sectionHeader(_t('AI နှင့် စာရင်းစီမံမှု', 'AI & Chat Tools')),
                _iosCard([
                  ListTile(
                    leading: _iconBadge(
                      Icons.auto_awesome_rounded,
                      colors.primary,
                    ),
                    title: Text(
                      _t(
                        'ယနေ့ AI ပါဠိသဒ္ဒါ စစ်ဆေးခွင့်',
                        'Daily AI grammar checks',
                      ),
                    ),
                    subtitle: Text(
                      _t(
                        'ယနေ့ $_aiRemaining / ${PaliAiCheckerService.dailyLimit} ကြိမ် ကျန်ရှိသည်',
                        '$_aiRemaining / ${PaliAiCheckerService.dailyLimit} remaining today',
                      ),
                    ),
                  ),
                  ListTile(
                    leading: _iconBadge(
                      Icons.mark_chat_unread_outlined,
                      const Color(0xFF00695C),
                    ),
                    title: Text(
                      _t(
                        'ဖျောက်ထားသော DM စာရင်းများ ပြန်ဖော်ရန်',
                        'Restore hidden DM chats',
                      ),
                    ),
                    subtitle: Text(
                      _hiddenDmCount > 0
                          ? _t(
                              'ဖျောက်ထားသော စကားပြောခန်း $_hiddenDmCount ခု ရှိသည်',
                              '$_hiddenDmCount hidden chat(s)',
                            )
                          : _t('ဖျောက်ထားသော စာရင်း မရှိပါ', 'No hidden chats'),
                    ),
                    enabled: _hiddenDmCount > 0,
                    onTap: _hiddenDmCount == 0
                        ? null
                        : () async {
                            final messenger = ScaffoldMessenger.of(context);
                            await PaliChatService.restoreAllHiddenDmRooms();
                            if (!mounted) return;
                            setState(() => _hiddenDmCount = 0);
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  _t(
                                    'ဖျောက်ထားသော DM စာရင်းများ ပြန်ဖော်ပြီးပါပြီ။',
                                    'Restored all hidden DM chats.',
                                  ),
                                ),
                              ),
                            );
                          },
                  ),
                ]),

                // 5. Account & Rules
                _sectionHeader(_t('အကောင့်နှင့် စည်းကမ်းချက်များ', 'Account & Info')),
                _iosCard([
                  ListTile(
                    leading: _iconBadge(
                      Icons.person_rounded,
                      const Color(0xFF1565C0),
                    ),
                    title: Text(_t('ကိုယ်ရေးအချက်အလက် ပြင်ဆင်ရန်', 'Edit profile')),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      if (widget.onOpenProfile != null) {
                        Navigator.pop(context);
                        widget.onOpenProfile!();
                      } else {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                ChatProfileScreen(isMyanmar: _isMm),
                          ),
                        );
                      }
                    },
                  ),
                  ListTile(
                    leading: _iconBadge(
                      Icons.info_outline_rounded,
                      const Color(0xFF5D4037),
                    ),
                    title: Text(
                      _t(
                        'စည်းကမ်းချက်နှင့် ၁၅-ရက် သိမ်းဆည်းမှု မူဝါဒ',
                        'Chat rules & 15-day retention policy',
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _showRulesDialog,
                  ),
                  ListTile(
                    leading: _iconBadge(
                      Icons.logout_rounded,
                      const Color(0xFFE65100),
                    ),
                    title: Text(_t('အကောင့်မှ ထွက်ရန်', 'Sign out')),
                    onTap: _confirmSignOut,
                  ),
                  ListTile(
                    leading: _iconBadge(
                      Icons.delete_outline_rounded,
                      colors.error,
                    ),
                    title: Text(
                      _t('အကောင့် အပြီးဖျက်ရန်', 'Delete account permanently'),
                      style: TextStyle(color: colors.error),
                    ),
                    onTap: _confirmDeleteAccount,
                  ),
                ]),
              ],
            ),
    );
  }
}
