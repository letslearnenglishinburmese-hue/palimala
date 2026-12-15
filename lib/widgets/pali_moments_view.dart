import 'package:flutter/material.dart';

import '../services/pali_chat_service.dart';
import '../services/tts_service.dart';

/// Renders a polished Pāḷi avatar using either a curated Pāḷi theme icon or
/// the user's initial, with an optional glowing online ring.
Widget buildPaliAvatar({
  required BuildContext context,
  required String name,
  String? avatarIcon,
  int? avatarColor,
  double radius = 22,
  bool isOnline = false,
  bool showOnlineRing = false,
}) {
  final colors = Theme.of(context).colorScheme;
  final bg = avatarColor != null ? Color(avatarColor) : colors.primaryContainer;
  final fg = avatarColor != null ? Colors.white : colors.onPrimaryContainer;
  final iconData = avatarIcon != null ? kPaliAvatarIcons[avatarIcon] : null;
  final initial = name.trim().isNotEmpty
      ? name.trim().characters.first.toUpperCase()
      : 'P';

  Widget avatar = CircleAvatar(
    radius: radius,
    backgroundColor: bg,
    child: iconData != null
        ? Icon(iconData, color: fg, size: radius * 0.95)
        : Text(
            initial,
            style: TextStyle(
              color: fg,
              fontWeight: FontWeight.bold,
              fontSize: radius * 0.72,
            ),
          ),
  );

  if (showOnlineRing && isOnline) {
    avatar = Container(
      padding: const EdgeInsets.all(2.5),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [Color(0xFF26A69A), Color(0xFFD4882A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(1.5),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colors.surface,
        ),
        child: avatar,
      ),
    );
  }

  return Stack(
    clipBehavior: Clip.none,
    children: [
      avatar,
      if (isOnline && !showOnlineRing)
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            width: radius * 0.48,
            height: radius * 0.48,
            decoration: BoxDecoration(
              color: Colors.green,
              shape: BoxShape.circle,
              border: Border.all(color: colors.surface, width: 1.8),
            ),
          ),
        ),
    ],
  );
}

/// Subtle lotus-geometric chat wallpaper background.
class PaliChatWallpaper extends StatelessWidget {
  final String themeId;
  final Widget child;

  const PaliChatWallpaper({
    super.key,
    required this.themeId,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (bgColor, patternColor) = switch (themeId) {
      'emerald' => isDark
          ? (const Color(0xFF0E1B18), const Color(0xFF2B8A72))
          : (const Color(0xFFF1F8F5), const Color(0xFF1F7A63)),
      'saffron' => isDark
          ? (const Color(0xFF1D1510), const Color(0xFFC26D2E))
          : (const Color(0xFFFDF7F0), const Color(0xFFB35D22)),
      'midnight' => (const Color(0xFF101522), const Color(0xFF6B85D6)),
      _ => isDark
          ? (const Color(0xFF141311), const Color(0xFFC9A063))
          : (const Color(0xFFFAF7F2), const Color(0xFF9A6D38)),
    };

    return ColoredBox(
      color: bgColor,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: _LotusPatternPainter(
              color: patternColor.withValues(alpha: isDark ? 0.065 : 0.055),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _LotusPatternPainter extends CustomPainter {
  final Color color;
  const _LotusPatternPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    const step = 76.0;
    for (double y = 24; y < size.height + step; y += step) {
      final offsetX = ((y ~/ step).isOdd) ? step / 2 : 0.0;
      for (double x = -step; x < size.width + step; x += step) {
        final center = Offset(x + offsetX, y);
        canvas.drawCircle(center, 11, paint);
        final path = Path()
          ..moveTo(center.dx, center.dy - 17)
          ..quadraticBezierTo(center.dx + 8, center.dy - 8, center.dx, center.dy)
          ..quadraticBezierTo(center.dx - 8, center.dy - 8, center.dx, center.dy - 17);
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LotusPatternPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Community Pāḷi Posts Feed (Option 2: Qualification-gated publishing).
/// Intermediate (`ဝိဒူ`), Advanced (`ပဏ္ဍိတ`), Verified Teachers, and Admins
/// can publish Pāḷi posts (max 2/day for non-admins; 60-day TTL; Super Admin
/// Featured posts never expire). Beginners can read, react, comment, listen,
/// look up words, bookmark, and take the Level-Up Exam to unlock posting.
class PaliMomentsView extends StatefulWidget {
  final bool isMyanmar;
  final String Function(String) formatPali;
  final String Function(String) formatName;
  final void Function(String uid, String name) onAuthorTap;
  final void Function(String text)? onLookupText;
  final VoidCallback? onTakeLevelExam;
  final bool isAdmin;
  final int refreshTick;

  const PaliMomentsView({
    super.key,
    required this.isMyanmar,
    required this.formatPali,
    required this.formatName,
    required this.onAuthorTap,
    this.onLookupText,
    this.onTakeLevelExam,
    this.isAdmin = false,
    this.refreshTick = 0,
  });

  static Future<void> showCreateMomentSheet(
    BuildContext context, {
    required bool isMyanmar,
    VoidCallback? onTakeLevelExam,
  }) async {
    final eligibility = await PaliChatService.checkPostEligibility();
    if (!context.mounted) return;

    if (!eligibility.canPost) {
      await _showEligibilityBlockedDialog(
        context,
        eligibility: eligibility,
        isMyanmar: isMyanmar,
        onTakeLevelExam: onTakeLevelExam,
      );
      return;
    }

    final titleCtrl = TextEditingController();
    final paliCtrl = TextEditingController();
    final transCtrl = TextEditingController();
    var selectedTag = 'daily';
    var needsCorrection = false;
    var isFeatured = false;
    var posting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final isMm = isMyanmar;
          final theme = Theme.of(ctx);
          final colors = theme.colorScheme;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              MediaQuery.viewInsetsOf(ctx).bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          isMm ? 'ပါဠိပို့စ်အသစ် ရေးသားရန်' : 'New Pāḷi Post',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          eligibility.isUnlimited
                              ? (isMm ? 'Admin • အကန့်အသတ်မရှိ' : 'Admin • Unlimited')
                              : (isMm
                                    ? 'ယနေ့ ${eligibility.remainingToday}/${eligibility.dailyLimit} ကျန်'
                                    : '${eligibility.remainingToday}/${eligibility.dailyLimit} left today'),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onPrimaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final tag in const [
                        ('daily', 'နေ့စဉ်ဝါကျ', 'Daily'),
                        ('grammar', 'သဒ္ဒါ', 'Grammar'),
                        ('dhamma', 'ဓမ္မ', 'Dhamma'),
                        ('gatha', 'ဂါထာ', 'Gāthā'),
                        ('question', 'အမေးအဖြေ', 'Q&A'),
                      ])
                        ChoiceChip(
                          label: Text(isMm ? tag.$2 : tag.$3),
                          selected: selectedTag == tag.$1,
                          onSelected: (_) =>
                              setSheetState(() => selectedTag = tag.$1),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: titleCtrl,
                    maxLength: 100,
                    decoration: InputDecoration(
                      labelText: isMm
                          ? 'ခေါင်းစဉ် (မထည့်လည်းရ)'
                          : 'Headline / Title (optional)',
                      hintText: isMm
                          ? 'ဥပမာ - ယနေ့ ဓမ္မပဒဂါထာ'
                          : 'e.g. Today’s Dhammapada verse',
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: paliCtrl,
                    maxLines: 4,
                    maxLength: 800,
                    decoration: InputDecoration(
                      labelText: isMm ? 'ပါဠိစာသား ရေးသားပါ' : 'Write in Pāḷi',
                      hintText: isMm
                          ? 'ဥပမာ - အဟံ အဇ္ဇ ပါဠိဘာသံ သိက္ခာမိ။'
                          : 'e.g. Ahaṃ ajja Pāḷibhāsaṃ sikkhāmi.',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: transCtrl,
                    maxLines: 2,
                    maxLength: 400,
                    decoration: InputDecoration(
                      labelText: isMm
                          ? 'မြန်မာဘာသာပြန် / မှတ်ချက် (မထည့်လည်းရ)'
                          : 'Translation / Note (optional)',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(
                      isMm
                          ? 'သဒ္ဒါစစ်ဆေးပေးရန် တောင်းဆိုမည်'
                          : 'Request grammar check',
                      style: theme.textTheme.bodyMedium,
                    ),
                    subtitle: Text(
                      isMm
                          ? 'ဆရာများနှင့် ပညာရှင်များ ပြင်ဆင်အကြံပြုပေးနိုင်ရန်'
                          : 'Invite teachers and peers to suggest corrections',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    value: needsCorrection,
                    onChanged: (v) => setSheetState(() => needsCorrection = v),
                  ),
                  if (PaliChatService.isSuperAdmin)
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text(
                        isMm
                            ? 'အထူးပို့စ်အဖြစ် Pin ထားမည် (မပျက်ပါ)'
                            : 'Pin as Featured Post (never expires)',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: Colors.amber.shade800,
                        ),
                      ),
                      value: isFeatured,
                      onChanged: (v) => setSheetState(() => isFeatured = v),
                    ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: posting
                          ? null
                          : () async {
                              if (paliCtrl.text.trim().isEmpty) return;
                              setSheetState(() => posting = true);
                              try {
                                await PaliChatService.createMoment(
                                  title: titleCtrl.text,
                                  text: paliCtrl.text,
                                  translation: transCtrl.text,
                                  tag: selectedTag,
                                  needsCorrection: needsCorrection,
                                  isFeatured: isFeatured,
                                );
                                if (!sheetCtx.mounted) return;
                                Navigator.pop(sheetCtx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      isMm
                                          ? 'ပါဠိပို့စ် တင်ပြီးပါပြီ! (+15 XP)'
                                          : 'Pāḷi post published! (+15 XP)',
                                    ),
                                  ),
                                );
                              } catch (e) {
                                setSheetState(() => posting = false);
                                if (!sheetCtx.mounted) return;
                                final msg = e.toString().contains(
                                      'POST_DAILY_LIMIT_REACHED',
                                    )
                                    ? (isMm
                                          ? 'ယနေ့အတွက် ပို့စ်တင်ခွင့် (၂ ပုဒ်) ပြည့်သွားပါပြီ။ မနက်ဖြန် ထပ်တင်နိုင်ပါသည်။'
                                          : 'Daily limit (2 posts/day) reached. Try again tomorrow.')
                                    : (isMm
                                          ? 'ပို့စ်တင်၍ မရပါ။ ခွင့်ပြုချက်နှင့် ချိတ်ဆက်မှုကို စစ်ဆေးပါ။'
                                          : 'Unable to publish post. Check permissions and connection.');
                                ScaffoldMessenger.of(
                                  sheetCtx,
                                ).showSnackBar(SnackBar(content: Text(msg)));
                              }
                            },
                      icon: posting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.send_rounded, size: 18),
                      label: Text(isMm ? 'ပို့စ်တင်မည်' : 'Publish Post'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    titleCtrl.dispose();
    paliCtrl.dispose();
    transCtrl.dispose();
  }

  static Future<void> _showEligibilityBlockedDialog(
    BuildContext context, {
    required PaliPostEligibility eligibility,
    required bool isMyanmar,
    VoidCallback? onTakeLevelExam,
  }) async {
    final isMm = isMyanmar;
    final isDailyLimit = eligibility.reason == 'daily_limit';
    await showDialog<void>(
      context: context,
      builder: (dlgCtx) {
        final theme = Theme.of(dlgCtx);
        final colors = theme.colorScheme;
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          icon: Icon(
            isDailyLimit
                ? Icons.hourglass_bottom_rounded
                : Icons.workspace_premium_rounded,
            size: 40,
            color: colors.primary,
          ),
          title: Text(
            isDailyLimit
                ? (isMm ? 'ယနေ့ ပို့စ်တင်ခွင့် ပြည့်ပါပြီ' : 'Daily Post Limit Reached')
                : (isMm
                      ? 'ပါဠိပို့စ် တင်ခွင့်ရရန် အဆင့်တက်ပါ'
                      : 'Unlock Pāḷi Post Publishing'),
            textAlign: TextAlign.center,
          ),
          content: Text(
            isDailyLimit
                ? (isMm
                      ? 'အရည်အသွေးကောင်းသော ပါဠိပို့စ်များဖြစ်စေရန် တစ်ရက်လျှင် အများဆုံး ${eligibility.dailyLimit} ပုဒ် သတ်မှတ်ထားပါသည်။ မနက်ဖြန်တွင် ထပ်မံတင်နိုင်ပါသည်။'
                      : 'To keep the community focused and high-quality, members can publish up to ${eligibility.dailyLimit} posts per day. Come back tomorrow!')
                : (isMm
                      ? 'ပါဠိပို့စ်များကို အလယ်အလတ် (ဝိဒူ)၊ အဆင့်မြင့် (ပဏ္ဍိတ)၊ ဆရာ (Verified Teacher) နှင့် Admin များသာ တင်ခွင့်ရှိပါသည်။\n\nအခြေခံ (သိဿ) အဆင့်တွင် ပို့စ်အားလုံးကို ဖတ်ခြင်း၊ သာဓုပေးခြင်း၊ မှတ်ချက်/မေးခွန်းမေးခြင်း၊ အသံနားထောင်ခြင်းနှင့် သိမ်းဆည်းခြင်းများ ပြုလုပ်နိုင်ပါသည်။'
                      : 'Publishing Pāḷi posts is unlocked for Intermediate (Vidū), Advanced (Paṇḍita), Verified Teachers, and Admins.\n\nAs a Beginner (Sissa), you can read all posts, react with Sādhu, ask questions in comments, listen to audio, look up words, and bookmark posts.'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dlgCtx),
              child: Text(isMm ? 'ပိတ်မည်' : 'Close'),
            ),
            if (!isDailyLimit && onTakeLevelExam != null)
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(dlgCtx);
                  onTakeLevelExam();
                },
                icon: const Icon(Icons.school_rounded, size: 18),
                label: Text(
                  isMm ? 'အဆင့်တက်စာမေးပွဲ ဖြေမည်' : 'Take Level-Up Exam',
                ),
              ),
          ],
        );
      },
    );
  }

  @override
  State<PaliMomentsView> createState() => _PaliMomentsViewState();
}

class _PaliMomentsViewState extends State<PaliMomentsView> {
  String _selectedTag = 'all';
  Set<String> _savedIds = <String>{};
  PaliPostEligibility? _eligibility;

  @override
  void initState() {
    super.initState();
    _loadLocalState();
  }

  @override
  void didUpdateWidget(covariant PaliMomentsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTick != widget.refreshTick) {
      _loadLocalState();
    }
  }

  Future<void> _loadLocalState() async {
    final saved = await PaliChatService.getSavedMomentIds();
    final elig = await PaliChatService.checkPostEligibility();
    if (!mounted) return;
    setState(() {
      _savedIds = saved;
      _eligibility = elig;
    });
  }

  String _tagLabel(String tag, bool isMm) => switch (tag) {
    'grammar' => isMm ? 'သဒ္ဒါ' : 'Grammar',
    'dhamma' => isMm ? 'ဓမ္မ' : 'Dhamma',
    'gatha' => isMm ? 'ဂါထာ' : 'Gāthā',
    'question' => isMm ? 'အမေးအဖြေ' : 'Q&A',
    _ => isMm ? 'နေ့စဉ်ဝါကျ' : 'Daily',
  };

  Widget _buildAuthorBadge({
    required String? authorRole,
    required String authorLevel,
    required bool isMm,
  }) {
    if (authorRole == 'super_admin') {
      return _badgePill(
        label: 'Super Admin',
        icon: Icons.verified_rounded,
        bg: const Color(0xFFB45309),
        fg: Colors.white,
      );
    }
    if (authorRole == 'admin') {
      return _badgePill(
        label: 'Admin',
        icon: Icons.shield_rounded,
        bg: const Color(0xFF1D4ED8),
        fg: Colors.white,
      );
    }
    if (authorRole == 'teacher') {
      return _badgePill(
        label: isMm ? 'ဆရာ ✓' : 'Teacher ✓',
        icon: Icons.school_rounded,
        bg: const Color(0xFF0F766E),
        fg: Colors.white,
      );
    }
    if (authorLevel == 'advanced') {
      return _badgePill(
        label: isMm ? 'ပဏ္ဍိတ' : 'Paṇḍita',
        bg: const Color(0xFF6D28D9).withValues(alpha: 0.14),
        fg: const Color(0xFF6D28D9),
      );
    }
    if (authorLevel == 'intermediate') {
      return _badgePill(
        label: isMm ? 'ဝိဒူ' : 'Vidū',
        bg: const Color(0xFF0369A1).withValues(alpha: 0.14),
        fg: const Color(0xFF0369A1),
      );
    }
    return const SizedBox.shrink();
  }

  Widget _badgePill({
    required String label,
    IconData? icon,
    required Color bg,
    required Color fg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: fg),
            const SizedBox(width: 3),
          ],
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showCommentsSheet(PaliMoment moment, bool isMm) async {
    final commentCtrl = TextEditingController();
    var isCorrection = false;
    var sending = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final theme = Theme.of(ctx);
          final colors = theme.colorScheme;
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: SafeArea(
              child: SizedBox(
                height: MediaQuery.sizeOf(ctx).height * 0.68,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          Text(
                            isMm
                                ? 'မှတ်ချက်နှင့် ပြင်ဆင်ချက်များ'
                                : 'Comments & Corrections',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: StreamBuilder<List<PaliMomentComment>>(
                        stream: PaliChatService.watchMomentComments(moment.id),
                        builder: (context, snap) {
                          final comments =
                              snap.data ?? const <PaliMomentComment>[];
                          if (comments.isEmpty) {
                            return Center(
                              child: Text(
                                isMm
                                    ? 'ပထမဆုံး မှတ်ချက်၊ မေးခွန်း သို့မဟုတ် ပြင်ဆင်ချက် ရေးပေးလိုက်ပါ။'
                                    : 'Be the first to comment, ask a question, or suggest a correction.',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            );
                          }
                          return ListView.separated(
                            padding: const EdgeInsets.all(14),
                            itemCount: comments.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, i) {
                              final c = comments[i];
                              return Container(
                                padding: const EdgeInsets.all(11),
                                decoration: BoxDecoration(
                                  color: c.isCorrection
                                      ? Colors.green.withValues(alpha: 0.1)
                                      : colors.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: c.isCorrection
                                        ? Colors.green.withValues(alpha: 0.4)
                                        : colors.outlineVariant.withValues(
                                            alpha: 0.4,
                                          ),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          widget.formatName(c.authorName),
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                                color: colors.primary,
                                              ),
                                        ),
                                        if (c.authorRole != null)
                                          _buildAuthorBadge(
                                            authorRole: c.authorRole,
                                            authorLevel: '',
                                            isMm: isMm,
                                          ),
                                        if (c.isCorrection)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 1,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.green.shade700,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              isMm ? 'ပြင်ဆင်ချက်' : 'Correction',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(widget.formatPali(c.text)),
                                  ],
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              FilterChip(
                                visualDensity: VisualDensity.compact,
                                avatar: const Icon(
                                  Icons.edit_note_rounded,
                                  size: 16,
                                ),
                                label: Text(
                                  isMm
                                      ? 'ပြင်ဆင်အကြံပြုချက်အဖြစ် ပို့မည်'
                                      : 'Mark as correction',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                selected: isCorrection,
                                onSelected: (v) =>
                                    setSheetState(() => isCorrection = v),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: commentCtrl,
                                  decoration: InputDecoration(
                                    hintText: isMm
                                        ? 'မှတ်ချက် / မေးခွန်း ရေးပါ...'
                                        : 'Write a comment or question...',
                                    isDense: true,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(22),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton.filled(
                                onPressed: sending
                                    ? null
                                    : () async {
                                        if (commentCtrl.text.trim().isEmpty) {
                                          return;
                                        }
                                        setSheetState(() => sending = true);
                                        try {
                                          await PaliChatService.addMomentComment(
                                            momentId: moment.id,
                                            text: commentCtrl.text,
                                            isCorrection: isCorrection,
                                          );
                                          commentCtrl.clear();
                                          setSheetState(() {
                                            sending = false;
                                            isCorrection = false;
                                          });
                                        } catch (_) {
                                          setSheetState(() => sending = false);
                                        }
                                      },
                                icon: const Icon(Icons.send_rounded, size: 18),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    commentCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final myUid = PaliChatService.currentUid;
    final isBeginnerLocked = _eligibility?.reason == 'beginner_locked';

    return Column(
      children: [
        if (isBeginnerLocked)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 2),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: colors.primaryContainer.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: colors.primary.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.workspace_premium_rounded,
                    color: colors.primary,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isMm
                          ? 'အလယ်အလတ် (ဝိဒူ) အဆင့်သို့ တက်လှမ်းပြီးသည်နှင့် ကိုယ်ပိုင် ပါဠိပို့စ်များ တင်နိုင်ပါပြီ။'
                          : 'Reach Intermediate (Vidū) to unlock publishing your own Pāḷi posts.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (widget.onTakeLevelExam != null) ...[
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      onPressed: widget.onTakeLevelExam,
                      child: Text(
                        isMm ? 'စာမေးပွဲ' : 'Exam',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          child: Row(
            children: [
              for (final t in const [
                ('all', 'အားလုံး', 'All'),
                ('daily', 'နေ့စဉ်ဝါကျ', 'Daily'),
                ('grammar', 'သဒ္ဒါ', 'Grammar'),
                ('dhamma', 'ဓမ္မ', 'Dhamma'),
                ('gatha', 'ဂါထာ', 'Gāthā'),
                ('question', 'အမေးအဖြေ', 'Q&A'),
                ('saved', 'သိမ်းထားသည်', 'Saved'),
              ]) ...[
                ChoiceChip(
                  label: Text(isMm ? t.$2 : t.$3),
                  selected: _selectedTag == t.$1,
                  onSelected: (_) => setState(() => _selectedTag = t.$1),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<List<PaliMoment>>(
            stream: PaliChatService.watchMoments(),
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting &&
                  !snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final all = snap.data ?? const <PaliMoment>[];
              final moments = switch (_selectedTag) {
                'all' => all,
                'saved' => all.where((m) => _savedIds.contains(m.id)).toList(),
                _ => all.where((m) => m.tag == _selectedTag).toList(),
              };
              if (moments.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _selectedTag == 'saved'
                              ? Icons.bookmark_border_rounded
                              : Icons.article_outlined,
                          size: 44,
                          color: colors.primary.withValues(alpha: 0.6),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _selectedTag == 'saved'
                              ? (isMm
                                    ? 'သိမ်းဆည်းထားသော ပါဠိပို့စ် မရှိသေးပါ။'
                                    : 'No bookmarked Pāḷi posts yet.')
                              : (isMm
                                    ? 'ပါဠိပို့စ် မရှိသေးပါ။\nဝိဒူ / ပဏ္ဍိတ / ဆရာများ ညာဘက်အောက်ခြေ ခလုတ်ဖြင့် ပထမဆုံး ပါဠိပို့စ် တင်နိုင်ပါသည်။'
                                    : 'No Pāḷi posts yet.\nQualified learners (Vidū/Paṇḍita) and teachers can tap the button below to publish the first post!'),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 92),
                itemCount: moments.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, idx) {
                  final m = moments[idx];
                  final liked = myUid != null && m.likes.contains(myUid);
                  final isMine = myUid != null && m.authorId == myUid;
                  final isSaved = _savedIds.contains(m.id);
                  return Card(
                    elevation: 0,
                    color: m.isFeatured
                        ? colors.primaryContainer.withValues(alpha: 0.22)
                        : colors.surfaceContainerLow,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(
                        color: m.isFeatured
                            ? Colors.amber.shade700.withValues(alpha: 0.65)
                            : colors.outlineVariant.withValues(alpha: 0.45),
                        width: m.isFeatured ? 1.4 : 1.0,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (m.isFeatured) ...[
                            Row(
                              children: [
                                Icon(
                                  Icons.push_pin_rounded,
                                  size: 14,
                                  color: Colors.amber.shade800,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  isMm ? 'အထူးပို့စ် (Featured)' : 'Featured Post',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: Colors.amber.shade800,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                          ],
                          Row(
                            children: [
                              InkWell(
                                borderRadius: BorderRadius.circular(20),
                                onTap: isMine
                                    ? null
                                    : () => widget.onAuthorTap(
                                        m.authorId,
                                        m.authorName,
                                      ),
                                child: buildPaliAvatar(
                                  context: context,
                                  name: m.authorName,
                                  avatarIcon: m.authorAvatarIcon,
                                  avatarColor: m.authorAvatarColor,
                                  radius: 19,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 2,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          widget.formatName(m.authorName),
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                        ),
                                        _buildAuthorBadge(
                                          authorRole: m.authorRole,
                                          authorLevel: m.authorLevel,
                                          isMm: isMm,
                                        ),
                                      ],
                                    ),
                                    Text(
                                      '${m.createdAt.day}/${m.createdAt.month} • '
                                      '${m.createdAt.hour.toString().padLeft(2, '0')}:'
                                      '${m.createdAt.minute.toString().padLeft(2, '0')}',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.primaryContainer,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  _tagLabel(m.tag, isMm),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colors.onPrimaryContainer,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (PaliChatService.isSuperAdmin)
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: m.isFeatured
                                      ? (isMm ? 'Pin ဖြုတ်မည်' : 'Unpin')
                                      : (isMm ? 'Featured Pin ထားမည်' : 'Pin Featured'),
                                  icon: Icon(
                                    m.isFeatured
                                        ? Icons.push_pin_rounded
                                        : Icons.push_pin_outlined,
                                    size: 18,
                                    color: m.isFeatured
                                        ? Colors.amber.shade800
                                        : colors.onSurfaceVariant,
                                  ),
                                  onPressed: () =>
                                      PaliChatService.toggleMomentFeatured(
                                        m.id,
                                        featured: !m.isFeatured,
                                      ),
                                ),
                              if (isMine ||
                                  widget.isAdmin ||
                                  PaliChatService.isSuperAdmin)
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: isMine ? null : colors.error,
                                  ),
                                  onPressed: () async {
                                    await PaliChatService.deleteMoment(m.id);
                                    if (!isMine) {
                                      await PaliChatService.logAdminAction(
                                        action: 'admin_delete_moment',
                                        targetUid: m.authorId,
                                        targetName: m.authorName,
                                        details: m.text,
                                      );
                                    }
                                  },
                                ),
                            ],
                          ),
                          if (m.title.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              widget.formatPali(m.title),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: colors.primary,
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Text(
                            widget.formatPali(m.text),
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                              height: 1.5,
                            ),
                          ),
                          if (m.translation.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              m.translation,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                                height: 1.4,
                              ),
                            ),
                          ],
                          if (m.needsCorrection) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.teal.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: Colors.teal.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.spellcheck_rounded,
                                    size: 14,
                                    color: Colors.teal.shade700,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    isMm
                                        ? 'သဒ္ဒါစစ်ဆေးပေးရန် တောင်းဆိုထားသည်'
                                        : 'Grammar check requested',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: Colors.teal.shade700,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const Divider(height: 20),
                          Row(
                            children: [
                              InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () =>
                                    PaliChatService.toggleMomentLike(m.id),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '🙏',
                                        style: TextStyle(
                                          fontSize: 16,
                                          color: liked ? colors.primary : null,
                                        ),
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        '${m.likes.length}',
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(
                                              color: liked
                                                  ? colors.primary
                                                  : colors.onSurfaceVariant,
                                              fontWeight: liked
                                                  ? FontWeight.bold
                                                  : null,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => _showCommentsSheet(m, isMm),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.mode_comment_outlined,
                                        size: 17,
                                        color: colors.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        '${m.commentCount}',
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(
                                              color: colors.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const Spacer(),
                              if (widget.onLookupText != null)
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: isMm
                                      ? 'စကားလုံးအဓိပ္ပာယ်ရှာရန်'
                                      : 'Word lookup',
                                  icon: const Icon(
                                    Icons.menu_book_rounded,
                                    size: 19,
                                  ),
                                  onPressed: () => widget.onLookupText!(m.text),
                                ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: isMm ? 'နားထောင်ရန်' : 'Listen',
                                icon: const Icon(
                                  Icons.volume_up_rounded,
                                  size: 19,
                                ),
                                onPressed: () => TtsService.speakPali(m.text),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: isSaved
                                    ? (isMm ? 'သိမ်းထားပြီး' : 'Saved')
                                    : (isMm ? 'သိမ်းဆည်းရန်' : 'Bookmark'),
                                icon: Icon(
                                  isSaved
                                      ? Icons.bookmark_rounded
                                      : Icons.bookmark_border_rounded,
                                  size: 19,
                                  color: isSaved ? colors.primary : null,
                                ),
                                onPressed: () async {
                                  final next =
                                      await PaliChatService.toggleSavedMoment(
                                        m.id,
                                      );
                                  if (!mounted) return;
                                  setState(() => _savedIds = next);
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
