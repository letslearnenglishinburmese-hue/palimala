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

/// HelloTalk-style Pāḷi Moments Feed where learners share daily sentences,
/// grammar questions, and Dhamma quotes and give each other Sādhu & corrections.
class PaliMomentsView extends StatefulWidget {
  final bool isMyanmar;
  final String Function(String) formatPali;
  final String Function(String) formatName;
  final void Function(String uid, String name) onAuthorTap;
  final bool isAdmin;

  const PaliMomentsView({
    super.key,
    required this.isMyanmar,
    required this.formatPali,
    required this.formatName,
    required this.onAuthorTap,
    this.isAdmin = false,
  });

  static Future<void> showCreateMomentSheet(
    BuildContext context, {
    required bool isMyanmar,
  }) async {
    final paliCtrl = TextEditingController();
    final transCtrl = TextEditingController();
    var selectedTag = 'daily';
    var posting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final isMm = isMyanmar;
          final theme = Theme.of(ctx);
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
                  Text(
                    isMm ? 'ပါဠိစကားဝိုင်း ပို့စ်အသစ်' : 'New Pāḷi Moment',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final tag in const [
                        ('daily', 'နေ့စဉ်ဝါကျ', 'Daily'),
                        ('grammar', 'သဒ္ဒါ', 'Grammar'),
                        ('dhamma', 'ဓမ္မ', 'Dhamma'),
                        ('question', 'အမေးအဖြေ', 'Question'),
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
                    controller: paliCtrl,
                    maxLines: 3,
                    maxLength: 800,
                    decoration: InputDecoration(
                      labelText: isMm ? 'ပါဠိဝါကျ ရေးသားပါ' : 'Write in Pāḷi',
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
                          ? 'အဓိပ္ပာယ် / မှတ်ချက် (မထည့်လည်းရ)'
                          : 'Translation / Note (optional)',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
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
                                  text: paliCtrl.text,
                                  translation: transCtrl.text,
                                  tag: selectedTag,
                                );
                                if (!sheetCtx.mounted) return;
                                Navigator.pop(sheetCtx);
                              } catch (e) {
                                setSheetState(() => posting = false);
                                if (!sheetCtx.mounted) return;
                                ScaffoldMessenger.of(sheetCtx).showSnackBar(
                                  SnackBar(content: Text('$e')),
                                );
                              }
                            },
                      icon: posting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.send_rounded, size: 18),
                      label: Text(isMm ? 'မျှဝေမည်' : 'Share Moment'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    paliCtrl.dispose();
    transCtrl.dispose();
  }

  @override
  State<PaliMomentsView> createState() => _PaliMomentsViewState();
}

class _PaliMomentsViewState extends State<PaliMomentsView> {
  String _selectedTag = 'all';

  String _tagLabel(String tag, bool isMm) => switch (tag) {
    'grammar' => isMm ? 'သဒ္ဒါ' : 'Grammar',
    'dhamma' => isMm ? 'ဓမ္မ' : 'Dhamma',
    'question' => isMm ? 'အမေးအဖြေ' : 'Question',
    _ => isMm ? 'နေ့စဉ်ဝါကျ' : 'Daily',
  };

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
                height: MediaQuery.sizeOf(ctx).height * 0.65,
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
                                    ? 'ပထမဆုံး မှတ်ချက် သို့မဟုတ် ပြင်ဆင်ချက် ရေးပေးလိုက်ပါ။'
                                    : 'Be the first to comment or suggest a correction.',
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
                                    Row(
                                      children: [
                                        Text(
                                          widget.formatName(c.authorName),
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                                color: colors.primary,
                                              ),
                                        ),
                                        if (c.isCorrection) ...[
                                          const SizedBox(width: 6),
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
                                        ? 'မှတ်ချက် ရေးပါ...'
                                        : 'Write a comment...',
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

    return Column(
      children: [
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
                ('question', 'အမေးအဖြေ', 'Q&A'),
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
              final moments = _selectedTag == 'all'
                  ? all
                  : all.where((m) => m.tag == _selectedTag).toList();
              if (moments.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          size: 44,
                          color: colors.primary.withValues(alpha: 0.6),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          isMm
                              ? 'ပါဠိစကားဝိုင်း ပို့စ် မရှိသေးပါ။\nညာဘက်အောက်ခြေ + ဖြင့် ပထမဆုံး ပါဠိဝါကျ မျှဝေလိုက်ပါ!'
                              : 'No Pāḷi Moments yet.\nTap + below to share your first Pāḷi sentence!',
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
                  return Card(
                    elevation: 0,
                    color: colors.surfaceContainerLow,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(
                        color: colors.outlineVariant.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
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
                                    Text(
                                      widget.formatName(m.authorName),
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.bold,
                                          ),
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
                              if (isMine ||
                                  widget.isAdmin ||
                                  PaliChatService.isSuperAdmin)
                                IconButton(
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
                          const SizedBox(height: 10),
                          Text(
                            widget.formatPali(m.text),
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                              height: 1.45,
                            ),
                          ),
                          if (m.translation.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              m.translation,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.onSurfaceVariant,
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
                              const SizedBox(width: 12),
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
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: isMm ? 'နားထောင်ရန်' : 'Listen',
                                icon: const Icon(
                                  Icons.volume_up_rounded,
                                  size: 19,
                                ),
                                onPressed: () => TtsService.speakPali(m.text),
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
