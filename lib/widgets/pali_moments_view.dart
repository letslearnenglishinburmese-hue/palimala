import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../pali_name_helper.dart';
import '../pali_validator.dart';
import '../services/media_upload_service.dart';
import '../services/notification_service.dart';
import '../services/pali_chat_service.dart';
import '../services/tts_service.dart';
import 'pali_diacritic_bar.dart';
import 'pali_image_attachment.dart';

/// Renders a Pāḷi avatar that automatically resolves and displays the user's
/// live `avatarPhotoUrl` from `user_profiles/{uid}` (cached 10 minutes).
class PaliLiveAvatar extends StatefulWidget {
  final String uid;
  final String name;
  final String? avatarIcon;
  final int? avatarColor;
  final String? initialPhotoUrl;
  final double radius;
  final bool isOnline;
  final bool showOnlineRing;

  const PaliLiveAvatar({
    super.key,
    required this.uid,
    required this.name,
    this.avatarIcon,
    this.avatarColor,
    this.initialPhotoUrl,
    this.radius = 22,
    this.isOnline = false,
    this.showOnlineRing = false,
  });

  @override
  State<PaliLiveAvatar> createState() => _PaliLiveAvatarState();
}

class _PaliLiveAvatarState extends State<PaliLiveAvatar> {
  String? _photoUrl;
  String? _avatarIcon;
  int? _avatarColor;
  bool _isOnline = false;

  @override
  void initState() {
    super.initState();
    _photoUrl = widget.initialPhotoUrl;
    _avatarIcon = widget.avatarIcon;
    _avatarColor = widget.avatarColor;
    _isOnline = widget.isOnline;
    _loadPresence();
  }

  @override
  void didUpdateWidget(covariant PaliLiveAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid ||
        oldWidget.initialPhotoUrl != widget.initialPhotoUrl ||
        oldWidget.avatarIcon != widget.avatarIcon ||
        oldWidget.avatarColor != widget.avatarColor ||
        oldWidget.isOnline != widget.isOnline) {
      _photoUrl = widget.initialPhotoUrl;
      _avatarIcon = widget.avatarIcon;
      _avatarColor = widget.avatarColor;
      _isOnline = widget.isOnline;
      _loadPresence();
    }
  }

  Future<void> _loadPresence() async {
    if (widget.uid.trim().isEmpty) return;
    final info = await PaliChatService.getUserPresence(widget.uid);
    if (!mounted) return;
    final nextIcon = info.avatarIcon ?? widget.avatarIcon;
    final nextColor = info.avatarColor ?? widget.avatarColor;
    final nextOnline = info.isActivelyOnline;
    if (info.avatarPhotoUrl == _photoUrl &&
        nextIcon == _avatarIcon &&
        nextColor == _avatarColor &&
        nextOnline == _isOnline) {
      return;
    }
    setState(() {
      _photoUrl = info.avatarPhotoUrl;
      _avatarIcon = nextIcon;
      _avatarColor = nextColor;
      _isOnline = nextOnline;
    });
  }

  @override
  Widget build(BuildContext context) {
    return buildPaliAvatar(
      context: context,
      name: widget.name,
      avatarIcon: _avatarIcon,
      avatarColor: _avatarColor,
      avatarPhotoUrl: _photoUrl,
      radius: widget.radius,
      isOnline: _isOnline,
      showOnlineRing: widget.showOnlineRing,
    );
  }
}

/// Renders a polished Pāḷi avatar using either a curated Pāḷi theme icon or
/// the user's initial, with an optional glowing online ring.
Widget buildPaliAvatar({
  required BuildContext context,
  required String name,
  String? avatarIcon,
  int? avatarColor,
  String? avatarPhotoUrl,
  double radius = 22,
  bool isOnline = false,
  bool showOnlineRing = false,
}) {
  final colors = Theme.of(context).colorScheme;
  final bg = avatarColor != null ? Color(avatarColor) : colors.primaryContainer;
  final fg = avatarColor != null ? Colors.white : colors.onPrimaryContainer;
  final iconData = avatarIcon != null ? kPaliAvatarIcons[avatarIcon] : null;
  final initialBase = PaliNameHelper.cleanNameForInitial(name);
  final initial = initialBase.isNotEmpty
      ? initialBase.characters.first.toUpperCase()
      : 'P';
  final cleanPhoto = avatarPhotoUrl?.trim();
  final hasPhoto =
      cleanPhoto != null &&
      cleanPhoto.isNotEmpty &&
      cleanPhoto.startsWith('https://');

  final Widget fallbackChild = iconData != null
      ? Icon(iconData, color: fg, size: radius * 0.95)
      : Text(
          initial,
          style: TextStyle(
            color: fg,
            fontWeight: FontWeight.bold,
            fontSize: radius * 0.72,
          ),
        );

  Widget avatar = CircleAvatar(
    radius: radius,
    backgroundColor: bg,
    child: hasPhoto
        ? ClipOval(
            child: CachedNetworkImage(
              imageUrl: cleanPhoto,
              width: radius * 2,
              height: radius * 2,
              fit: BoxFit.cover,
              placeholder: (_, _) => Center(child: fallbackChild),
              errorWidget: (_, _, _) => Center(child: fallbackChild),
            ),
          )
        : fallbackChild,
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
      'sapphire' => isDark
          ? (const Color(0xFF0D1726), const Color(0xFF38BDF8))
          : (const Color(0xFFF0F7FF), const Color(0xFF0284C7)),
      'amethyst' => isDark
          ? (const Color(0xFF181126), const Color(0xFFA855F7))
          : (const Color(0xFFF7F2FF), const Color(0xFF7E22CE)),
      'rose' => isDark
          ? (const Color(0xFF221219), const Color(0xFFF472B6))
          : (const Color(0xFFFFF3F7), const Color(0xFFDB2777)),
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
  final Set<String> blockedUids;
  final void Function(String uid)? onUserBlocked;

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
    this.blockedUids = const <String>{},
    this.onUserBlocked,
  });

  static Future<void> showCreateMomentSheet(
    BuildContext context, {
    required bool isMyanmar,
    VoidCallback? onTakeLevelExam,
    PaliMoment? editingMoment,
  }) async {
    final isEditing = editingMoment != null;
    PaliPostEligibility? eligibility;
    if (!isEditing) {
      eligibility = await PaliChatService.checkPostEligibility();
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
    }

    final titleCtrl = TextEditingController(text: editingMoment?.title ?? '');
    final paliCtrl = TextEditingController(text: editingMoment?.text ?? '');
    final transCtrl = TextEditingController(
      text: editingMoment?.translation ?? '',
    );
    final selectedTag = editingMoment?.tag ?? 'daily';
    var selectedVisibility = editingMoment?.visibility ?? 'public';
    var needsCorrection = editingMoment?.needsCorrection ?? false;
    var isFeatured = editingMoment?.isFeatured ?? false;
    var posting = false;
    String? paliError;
    XFile? selectedImage;
    Uint8List? selectedImageBytes;
    final canFeature =
        (eligibility?.isAdmin ?? false) ||
        (eligibility?.isSuperAdmin ?? false) ||
        PaliChatService.isSuperAdmin;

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
                          isEditing
                              ? (isMm ? 'ပါဠိပို့စ် ပြင်ဆင်ရန်' : 'Edit Pāḷi Post')
                              : (isMm ? 'ပါဠိပို့စ်အသစ် ရေးသားရန်' : 'New Pāḷi Post'),
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (!isEditing && eligibility != null)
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
                  // Audience selector
                  SegmentedButton<String>(
                    segments: [
                      ButtonSegment(
                        value: 'public',
                        icon: const Icon(Icons.public_rounded, size: 16),
                        label: Text(
                          isMm ? 'အားလုံးမြင်နိုင်' : 'Public',
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                      ButtonSegment(
                        value: 'friends',
                        icon: const Icon(Icons.group_rounded, size: 16),
                        label: Text(
                          isMm ? 'မိတ်ဆွေများသာ' : 'Friends only',
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ],
                    selected: {selectedVisibility},
                    onSelectionChanged: (v) =>
                        setSheetState(() => selectedVisibility = v.first),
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
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: PaliDiacriticBar(
                      controller: paliCtrl,
                      isMyanmar: isMm,
                      onTextChanged: (_) {
                        if (paliError != null) {
                          setSheetState(() => paliError = null);
                        }
                      },
                    ),
                  ),
                  TextField(
                    controller: paliCtrl,
                    maxLines: 4,
                    maxLength: 800,
                    onChanged: (_) {
                      if (paliError != null) {
                        setSheetState(() => paliError = null);
                      }
                    },
                    decoration: InputDecoration(
                      labelText: isMm
                          ? 'ပါဠိစာသားသီးသန့် ရေးသားပါ (Pāḷi Only)'
                          : 'Write in Pāḷi only',
                      hintText: isMm
                          ? 'ဥပမာ - အဟံ အဇ္ဇ ပါဠိဘာသံ သိက္ခာမိ။'
                          : 'e.g. Ahaṃ ajja Pāḷibhāsaṃ sikkhāmi.',
                      errorText: paliError,
                      errorMaxLines: 3,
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
                          ? 'မြန်မာဘာသာပြန် / အနက် (မထည့်လည်းရ)'
                          : 'Translation / Meaning (optional)',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(
                      isMm
                          ? '✏️ သဒ္ဒါစစ်ပေးပါ (Please Correct Me)'
                          : '✏️ Please Correct Me (Grammar Check)',
                      style: theme.textTheme.bodyMedium,
                    ),
                    subtitle: Text(
                      isMm
                          ? 'ဆရာများနှင့် အဆင့်မြင့်သူများ အစိမ်းရောင်ဘောက်စ်ဖြင့် ပြင်ပေးနိုင်ရန် (+20 XP)'
                          : 'Invite teachers & advanced learners to correct your Pāḷi (+20 XP)',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    value: needsCorrection,
                    onChanged: (v) => setSheetState(() => needsCorrection = v),
                  ),
                  if (!isEditing && canFeature)
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text(
                        isMm
                            ? '📌 ထူးချွန်ပို့စ်အဖြစ် Pin တင်မည် (မပျက်ပါ)'
                            : '📌 Pin as Featured Post (never expires)',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: Colors.amber.shade800,
                        ),
                      ),
                      value: isFeatured,
                      onChanged: (v) => setSheetState(() => isFeatured = v),
                    ),
                  if (!isEditing && MediaUploadService.isImageUploadEnabled) ...[
                    const SizedBox(height: 8),
                    if (selectedImageBytes != null) ...[
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.memory(
                              selectedImageBytes!,
                              height: 160,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            top: 6,
                            right: 6,
                            child: IconButton.filled(
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.black54,
                                foregroundColor: Colors.white,
                              ),
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: posting
                                  ? null
                                  : () => setSheetState(() {
                                      selectedImage = null;
                                      selectedImageBytes = null;
                                    }),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],
                    OutlinedButton.icon(
                      onPressed: posting
                          ? null
                          : () async {
                              final picked =
                                  await MediaUploadService.pickImage();
                              if (picked == null) return;
                              final bytes = await picked.readAsBytes();
                              if (!ctx.mounted) return;
                              setSheetState(() {
                                selectedImage = picked;
                                selectedImageBytes = bytes;
                              });
                            },
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      label: Text(
                        selectedImageBytes == null
                            ? (isMm ? 'ဓာတ်ပုံ ထည့်ရန် (ရွေးချယ်နိုင်)' : 'Add Photo (Optional)')
                            : (isMm ? 'ဓာတ်ပုံ ပြောင်းရန်' : 'Change Photo'),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: posting
                          ? null
                          : () async {
                              if (paliCtrl.text.trim().isEmpty) return;
                              final check = PaliLanguageValidator.validate(
                                paliCtrl.text,
                              );
                              if (!check.isValid) {
                                setSheetState(
                                  () => paliError = isMm
                                      ? check.reasonMm
                                      : check.reasonEn,
                                );
                                return;
                              }
                              if (titleCtrl.text.trim().isNotEmpty) {
                                final titleCheck =
                                    PaliLanguageValidator.validate(
                                      titleCtrl.text,
                                    );
                                if (!titleCheck.isValid) {
                                  setSheetState(
                                    () => paliError = isMm
                                        ? 'ခေါင်းစဉ်ကိုလည်း ပါဠိဘာသာဖြင့်သာ ရေးသားပါ။'
                                        : 'Please write the headline in Pāḷi only.',
                                  );
                                  return;
                                }
                              }
                              setSheetState(() {
                                paliError = null;
                                posting = true;
                              });
                              try {
                                if (isEditing) {
                                  await PaliChatService.updateMoment(
                                    momentId: editingMoment.id,
                                    title: titleCtrl.text,
                                    text: paliCtrl.text,
                                    translation: transCtrl.text,
                                    tag: selectedTag,
                                    visibility: selectedVisibility,
                                    needsCorrection: needsCorrection,
                                  );
                                } else {
                                  String? uploadedImageUrl;
                                  if (selectedImage != null) {
                                    uploadedImageUrl =
                                        await MediaUploadService.uploadImage(
                                          selectedImage!,
                                          folder: 'moment_images',
                                        );
                                  }
                                  await PaliChatService.createMoment(
                                    title: titleCtrl.text,
                                    text: paliCtrl.text,
                                    imageUrl: uploadedImageUrl,
                                    translation: transCtrl.text,
                                    tag: selectedTag,
                                    visibility: selectedVisibility,
                                    needsCorrection: needsCorrection,
                                    isFeatured: isFeatured,
                                  );
                                }
                                if (!sheetCtx.mounted) return;
                                Navigator.pop(sheetCtx);
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      isEditing
                                          ? (isMm
                                                ? 'ပါဠိပို့စ် ပြင်ဆင်ပြီးပါပြီ။'
                                                : 'Pāḷi post updated.')
                                          : (isMm
                                                ? 'ပါဠိပို့စ် တင်ပြီးပါပြီ! (+15 XP)'
                                                : 'Pāḷi post published! (+15 XP)'),
                                    ),
                                  ),
                                );
                              } catch (e) {
                                if (!ctx.mounted) return;
                                setSheetState(() => posting = false);
                                if (!sheetCtx.mounted) return;
                                final err = e.toString();
                                final codeMatch = RegExp(
                                  r'\[cloud_firestore/([a-z-]+)\]',
                                ).firstMatch(err);
                                final errCode = codeMatch?.group(1);
                                final codeSuffix = errCode != null
                                    ? ' ($errCode)'
                                    : '';
                                final msg = e is MediaUploadException
                                    ? (isMm ? e.messageMm : e.messageEn)
                                    : err.contains('POST_DAILY_LIMIT_REACHED')
                                    ? (isMm
                                          ? 'ယနေ့အတွက် ပို့စ်တင်ခွင့် (၂ ပုဒ်) ပြည့်သွားပါပြီ။ မနက်ဖြန် ထပ်တင်နိုင်ပါသည်။'
                                          : 'Daily limit (2 posts/day) reached. Try again tomorrow.')
                                    : err.contains('POST_EMAIL_UNVERIFIED')
                                    ? (isMm
                                          ? 'အီးမေးလ် အတည်ပြုပြီးမှ ပါဠိပို့စ် တင်နိုင်ပါသည်။'
                                          : 'Please verify your email address before publishing.')
                                    : (isMm
                                          ? 'ပို့စ်တင်၍ မရပါ။ ခွင့်ပြုချက်နှင့် ချိတ်ဆက်မှုကို စစ်ဆေးပါ။$codeSuffix'
                                          : 'Unable to publish post. Check permissions and connection.$codeSuffix');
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
                          : Icon(
                              isEditing
                                  ? Icons.check_rounded
                                  : Icons.send_rounded,
                              size: 18,
                            ),
                      label: Text(
                        isEditing
                            ? (isMm ? 'ပြင်ဆင်ချက် သိမ်းမည်' : 'Save Changes')
                            : (isMm ? 'ပို့စ်တင်မည်' : 'Publish Post'),
                      ),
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
    final isUnverified = eligibility.reason == 'email_unverified';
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
                : isUnverified
                ? Icons.mark_email_unread_rounded
                : Icons.workspace_premium_rounded,
            size: 40,
            color: colors.primary,
          ),
          title: Text(
            isDailyLimit
                ? (isMm ? 'ယနေ့ ပို့စ်တင်ခွင့် ပြည့်ပါပြီ' : 'Daily Post Limit Reached')
                : isUnverified
                ? (isMm ? 'အီးမေးလ် အတည်ပြုရန် လိုအပ်ပါသည်' : 'Email Verification Required')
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
                : isUnverified
                ? (isMm
                      ? 'လုံခြုံရေးအတွက် အီးမေးလ် အတည်ပြုပြီးသော အကောင့်များသာ ပါဠိပို့စ် တင်ခွင့်ရှိပါသည်။'
                      : 'For community safety, only accounts with a verified email can publish Pāḷi posts.')
                : (isMm
                      ? 'ပါဠိပို့စ်များကို မဟာပဏ္ဍိတ (အဆင့် ၅)၊ အဂ္ဂမဟာပဏ္ဍိတ (အဆင့် ၆)၊ ဆရာ (Verified Teacher) နှင့် Admin များသာ တင်ခွင့်ရှိပါသည်။\n\nကျန်အဆင့်များတွင် ပို့စ်အားလုံးကို ဖတ်ခြင်း၊ သာဓုပေးခြင်း၊ မှတ်ချက်/မေးခွန်းမေးခြင်း၊ အသံနားထောင်ခြင်းနှင့် သိမ်းဆည်းခြင်းများ ပြုလုပ်နိုင်ပါသည်။\n\nလစဉ်စာမေးပွဲ (၁ လ ၁ ကြိမ်) ဖြေဆိုပြီး အဆင့်တက်နိုင်ပါသည်။'
                      : 'Publishing Pāḷi posts is unlocked for Mahāpaṇḍita (Rank 5), Aggamahāpaṇḍita (Rank 6), Verified Teachers, and Admins.\n\nAll members can read posts, react with Sādhu, ask questions in comments, listen to audio, look up words, and bookmark posts. Take the Monthly Exam to advance your rank!'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dlgCtx),
              child: Text(isMm ? 'ပိတ်မည်' : 'Close'),
            ),
            if (!isDailyLimit && !isUnverified && onTakeLevelExam != null)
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
  int _momentsLimit = 25;
  int _streamEpoch = 0;
  int _cachedMomentsLimit = -1;
  int _cachedStreamEpoch = -1;
  Stream<List<FriendRelation>>? _friendRelStream;
  Stream<Set<String>>? _friendStream;
  Stream<List<PaliMoment>>? _momentsStream;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  Set<String> _savedIds = <String>{};
  final Set<String> _expandedTranslations = <String>{};
  PaliPostEligibility? _eligibility;

  void _ensureStreams() {
    if (_cachedStreamEpoch != _streamEpoch) {
      _cachedStreamEpoch = _streamEpoch;
      _friendRelStream = PaliChatService.watchMyFriendRelations();
      _friendStream = PaliChatService.watchFriendUids();
      _cachedMomentsLimit = -1;
    }
    if (_cachedMomentsLimit != _momentsLimit || _momentsStream == null) {
      _cachedMomentsLimit = _momentsLimit;
      _momentsStream = PaliChatService.watchMoments(
        limit: _momentsLimit,
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _ensureStreams();
    _loadLocalState();
    NotificationService.pendingMomentId.addListener(
      _consumePendingMomentNotification,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _consumePendingMomentNotification();
    });
  }

  @override
  void dispose() {
    NotificationService.pendingMomentId.removeListener(
      _consumePendingMomentNotification,
    );
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _consumePendingMomentNotification() async {
    final momentId = NotificationService.pendingMomentId.value;
    if (momentId == null || momentId.isEmpty || !mounted) return;
    NotificationService.pendingMomentId.value = null;
    final moment = await PaliChatService.fetchMomentById(momentId);
    if (moment == null || !mounted) return;
    await _showCommentsSheet(moment, widget.isMyanmar);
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

  String _formatRelativeTime(DateTime createdAt, bool isMm) {
    final diff = DateTime.now().difference(createdAt);
    if (diff.inSeconds < 60) return isMm ? 'ခုလေးတင်' : 'Just now';
    if (diff.inMinutes < 60) {
      return isMm ? '${diff.inMinutes} မိနစ်အကြာ' : '${diff.inMinutes}m ago';
    }
    if (diff.inHours < 24) {
      return isMm ? '${diff.inHours} နာရီအကြာ' : '${diff.inHours}h ago';
    }
    if (diff.inDays == 1) return isMm ? 'မနေ့က' : 'Yesterday';
    if (diff.inDays < 7) {
      return isMm ? '${diff.inDays} ရက်အကြာ' : '${diff.inDays}d ago';
    }
    return '${createdAt.day}/${createdAt.month} • '
        '${createdAt.hour.toString().padLeft(2, '0')}:'
        '${createdAt.minute.toString().padLeft(2, '0')}';
  }

  Widget _buildLevelBadge(String authorLevel, bool isMm) {
    final rank = paliRankMeta(authorLevel);
    final color = Color(rank.colorValue);
    return _badgePill(
      label: rank.label(isMm),
      icon: rank.tier >= 5 ? rank.icon : null,
      bg: color.withValues(alpha: rank.tier >= 5 ? 0.18 : 0.12),
      fg: color,
    );
  }

  Widget _buildRoleBadge(String? authorRole, bool isMm) {
    if (authorRole == 'super_admin') {
      return _badgePill(
        label: '👑 Super Admin',
        bg: const Color(0xFFB45309),
        fg: Colors.white,
      );
    }
    if (authorRole == 'admin') {
      return _badgePill(
        label: '🛡️ Admin',
        bg: const Color(0xFF1D4ED8),
        fg: Colors.white,
      );
    }
    if (authorRole == 'teacher') {
      return _badgePill(
        label: isMm ? '✓ ဆရာ' : '✓ Teacher',
        bg: const Color(0xFF0F766E),
        fg: Colors.white,
      );
    }
    return const SizedBox.shrink();
  }

  Widget _buildAuthorBadge({
    required String? authorRole,
    required String authorLevel,
    required bool isMm,
  }) {
    // Smart Single Badge: show highest prestige badge only so header stays clean
    if (authorRole != null) {
      return _buildRoleBadge(authorRole, isMm);
    }
    if (authorLevel.isNotEmpty) {
      return _buildLevelBadge(authorLevel, isMm);
    }
    return const SizedBox.shrink();
  }

  Future<void> _confirmAndDeleteMoment(PaliMoment m, bool isMine, bool isMm) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: Text(isMm ? 'ပို့စ်ဖျက်မည်လား?' : 'Delete this post?'),
        content: Text(
          isMm
              ? 'ဖျက်ပြီးပါက ပြန်လည်ရယူနိုင်မည် မဟုတ်ပါ။'
              : 'This post will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx, false),
            child: Text(isMm ? 'မဖျက်ပါ' : 'Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dlgCtx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(dlgCtx, true),
            child: Text(isMm ? 'ဖျက်မည်' : 'Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await PaliChatService.deleteMoment(m.id);
    if (!isMine) {
      await PaliChatService.logAdminAction(
        action: 'admin_delete_moment',
        targetUid: m.authorId,
        targetName: m.authorName,
        details: m.text,
      );
    }
  }

  Future<void> _showReportMomentDialog(PaliMoment m, bool isMm) async {
    var selectedReason = isMm ? 'မသင့်လျော်သော စာသား' : 'Inappropriate content';
    final reasons = isMm
        ? const [
            'မသင့်လျော်သော စာသား',
            'Spam / ကြော်ငြာ',
            'ပါဠိဘာသာနှင့် မသက်ဆိုင်ပါ',
            'ရိုင်းစိုင်း/စော်ကားသော အသုံးအနှုန်း',
          ]
        : const [
            'Inappropriate content',
            'Spam / Advertising',
            'Off-topic / Not Pāḷi related',
            'Harassment or disrespectful',
          ];
    final submitted = await showDialog<String>(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text(isMm ? 'ပို့စ် တိုင်ကြားရန်' : 'Report Post'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final r in reasons)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    selectedReason == r
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    color: selectedReason == r
                        ? Theme.of(ctx).colorScheme.primary
                        : null,
                  ),
                  title: Text(r, style: const TextStyle(fontSize: 13.5)),
                  onTap: () => setDlgState(() => selectedReason = r),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dlgCtx),
              child: Text(isMm ? 'မလုပ်တော့ပါ' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dlgCtx, selectedReason),
              child: Text(isMm ? 'တိုင်ကြားမည်' : 'Report'),
            ),
          ],
        ),
      ),
    );
    if (submitted == null || !mounted) return;
    await PaliChatService.reportMoment(moment: m, reason: submitted);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isMm
              ? 'တိုင်ကြားချက်ကို Admin ထံ ပေးပို့ပြီးပါပြီ။'
              : 'Report submitted to Admins.',
        ),
      ),
    );
  }

  Future<void> _handleFriendAction({
    required String targetUid,
    required String targetName,
    required FriendRelation? relation,
    required String myUid,
    required bool isMm,
  }) async {
    if (!PaliChatService.hasVerifiedEmailSession) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMm
                ? 'သူငယ်ချင်းထည့်ရန် အီးမေးလ်အကောင့်ဖြင့် ဦးစွာ ဝင်ရောက်ပါ။'
                : 'Please sign in with your email account to add friends.',
          ),
        ),
      );
      return;
    }
    try {
      final shownName = widget.formatName(targetName);
      if (relation == null) {
        await PaliChatService.sendFriendRequest(targetUid);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isMm
                  ? '$shownName ထံ သူငယ်ချင်းတောင်းဆိုမှု ပို့ပြီးပါပြီ (သူငယ်ချင်းစာရင်း → တောင်းဆို တွင် ကြည့်နိုင်သည်)။'
                  : 'Friend request sent to $shownName.',
            ),
          ),
        );
        return;
      }
      if (relation.isIncomingFor(myUid)) {
        await PaliChatService.acceptFriendRequest(relation.pairId);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isMm
                  ? '$shownName ကို သူငယ်ချင်းအဖြစ် လက်ခံပြီးပါပြီ။'
                  : 'You are now friends with $shownName!',
            ),
          ),
        );
        return;
      }
      if (relation.isOutgoingFor(myUid)) {
        await PaliChatService.removeFriendOrRequest(relation.pairId);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isMm
                  ? '$shownName ထံ ပို့ထားသော တောင်းဆိုမှုကို ပယ်ဖျက်ပြီးပါပြီ။'
                  : 'Cancelled friend request to $shownName.',
            ),
          ),
        );
        return;
      }
      // Accepted friend → confirm before unfriending
      final confirm = await showDialog<bool>(
        context: context,
        builder: (dlgCtx) => AlertDialog(
          title: Text(isMm ? 'သူငယ်ချင်းဖြုတ်မည်လား?' : 'Unfriend?'),
          content: Text(
            isMm
                ? '$shownName ကို သူငယ်ချင်းစာရင်းမှ ဖြုတ်မည်လား?'
                : 'Remove $shownName from your friends list?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dlgCtx, false),
              child: Text(isMm ? 'မဖြုတ်ပါ' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dlgCtx, true),
              child: Text(isMm ? 'မိတ်ဆွေဖြုတ်မည်' : 'Unfriend'),
            ),
          ],
        ),
      );
      if (confirm != true) return;
      await PaliChatService.removeFriendOrRequest(relation.pairId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMm
                ? '$shownName ကို သူငယ်ချင်းစာရင်းမှ ဖြုတ်ပြီးပါပြီ။'
                : 'Unfriended $shownName.',
          ),
        ),
      );
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMm
                ? 'လုပ်ဆောင်၍ မရပါ။ ပြန်ကြိုးစားပါ။'
                : 'Action failed. Please try again.',
          ),
        ),
      );
    }
  }

  Future<void> _shareMoment(PaliMoment m, bool isMm) async {
    final buf = StringBuffer();
    if (m.title.isNotEmpty) {
      buf.writeln(widget.formatPali(m.title));
    }
    buf.writeln(widget.formatPali(m.text));
    if (m.translation.isNotEmpty) {
      buf.writeln();
      buf.writeln(m.translation);
    }
    buf.writeln();
    buf.write(
      '— ${widget.formatName(m.authorName)} (Pali Bank • ${isMm ? 'ပါဠိပို့စ်' : 'Pāḷi Posts'})',
    );
    await SharePlus.instance.share(ShareParams(text: buf.toString()));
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

  Future<bool> _confirmAndDeleteComment({
    required BuildContext ctx,
    required String momentId,
    required PaliMomentComment comment,
    required bool isMm,
  }) async {
    final ok = await showDialog<bool>(
      context: ctx,
      builder: (dlgCtx) => AlertDialog(
        title: Text(isMm ? 'မှတ်ချက်ဖျက်မည်လား?' : 'Delete this comment?'),
        content: Text(
          isMm
              ? 'ဖျက်ပြီးပါက ပြန်လည်ရယူနိုင်မည် မဟုတ်ပါ။'
              : 'This comment will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx, false),
            child: Text(isMm ? 'မဖျက်ပါ' : 'Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dlgCtx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(dlgCtx, true),
            child: Text(isMm ? 'ဖျက်မည်' : 'Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return false;
    try {
      await PaliChatService.deleteMomentComment(
        momentId: momentId,
        commentId: comment.id,
      );
      if (ctx.mounted) {
        ScaffoldMessenger.of(ctx).showSnackBar(
          SnackBar(
            content: Text(isMm ? 'မှတ်ချက်ဖျက်ပြီးပါပြီ။' : 'Comment deleted.'),
          ),
        );
      }
      return true;
    } catch (_) {
      if (ctx.mounted) {
        ScaffoldMessenger.of(ctx).showSnackBar(
          SnackBar(
            content: Text(
              isMm
                  ? 'ဖျက်၍ မရပါ။ ပြန်ကြိုးစားပါ။'
                  : 'Could not delete comment. Please retry.',
            ),
          ),
        );
      }
      return false;
    }
  }

  Future<void> _reportComment({
    required BuildContext ctx,
    required String momentId,
    required PaliMomentComment comment,
    required bool isMm,
  }) async {
    var selectedReason = isMm ? 'မသင့်လျော်သော စာသား' : 'Inappropriate content';
    final reasons = isMm
        ? const [
            'မသင့်လျော်သော စာသား',
            'Spam / ကြော်ငြာ',
            'ပါဠိဘာသာနှင့် မသက်ဆိုင်ပါ',
            'ရိုင်းစိုင်း/စော်ကားသော အသုံးအနှုန်း',
          ]
        : const [
            'Inappropriate content',
            'Spam / Advertising',
            'Off-topic / Not Pāḷi related',
            'Harassment or disrespectful',
          ];
    final submitted = await showDialog<String>(
      context: ctx,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (dCtx, setDlgState) => AlertDialog(
          title: Text(isMm ? 'မှတ်ချက် တိုင်ကြားရန်' : 'Report Comment'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final r in reasons)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    selectedReason == r
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    color: selectedReason == r
                        ? Theme.of(dCtx).colorScheme.primary
                        : null,
                  ),
                  title: Text(r, style: const TextStyle(fontSize: 13.5)),
                  onTap: () => setDlgState(() => selectedReason = r),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dlgCtx),
              child: Text(isMm ? 'မလုပ်တော့ပါ' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dlgCtx, selectedReason),
              child: Text(isMm ? 'တိုင်ကြားမည်' : 'Report'),
            ),
          ],
        ),
      ),
    );
    if (submitted == null) return;
    try {
      await PaliChatService.reportMomentComment(
        momentId: momentId,
        comment: comment,
        reason: submitted,
      );
      if (ctx.mounted) {
        ScaffoldMessenger.of(ctx).showSnackBar(
          SnackBar(
            content: Text(
              isMm
                  ? 'တိုင်ကြားချက်ကို Admin ထံ ပေးပို့ပြီးပါပြီ။'
                  : 'Report submitted to Admins.',
            ),
          ),
        );
      }
    } catch (_) {
      if (ctx.mounted) {
        ScaffoldMessenger.of(ctx).showSnackBar(
          SnackBar(
            content: Text(
              isMm
                  ? 'တိုင်ကြား၍ မရပါ။ ပြန်ကြိုးစားပါ။'
                  : 'Could not submit report. Please retry.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _showCommentsSheet(PaliMoment moment, bool isMm) async {
    final commentCtrl = TextEditingController();
    var isCorrection = false;
    var sending = false;
    var acceptedId = moment.acceptedCommentId;
    PaliMomentComment? replyingTo;
    PaliMomentComment? editingComment;
    final sessionBlockedUids = Set<String>.from(widget.blockedUids);
    final myUid = PaliChatService.currentUid;
    final isModAdmin = widget.isAdmin || PaliChatService.isSuperAdmin;
    final canAcceptCorrection =
        (myUid != null && moment.authorId == myUid) || isModAdmin;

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
                height: MediaQuery.sizeOf(ctx).height * 0.74,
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
                          final rawComments =
                              snap.data ?? const <PaliMomentComment>[];
                          final comments = rawComments
                              .where(
                                (c) =>
                                    !sessionBlockedUids.contains(c.authorId) &&
                                    !widget.blockedUids.contains(c.authorId),
                              )
                              .toList()
                            ..sort((a, b) {
                            final aAcc = acceptedId != null && a.id == acceptedId;
                            final bAcc = acceptedId != null && b.id == acceptedId;
                            if (aAcc != bAcc) return aAcc ? -1 : 1;
                            return a.createdAt.compareTo(b.createdAt);
                          });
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
                              final isAccepted =
                                  acceptedId != null && c.id == acceptedId;
                              final isMine = myUid != null && c.authorId == myUid;
                              // Delete strictly limited to comment author or Admin (NOT post owner).
                              final canDelete = isMine || isModAdmin;
                              final isLikedByMe =
                                  myUid != null && c.likes.contains(myUid);

                              return Container(
                                padding: const EdgeInsets.all(11),
                                decoration: BoxDecoration(
                                  color: isAccepted
                                      ? Colors.green.withValues(alpha: 0.16)
                                      : c.isCorrection
                                      ? Colors.green.withValues(alpha: 0.09)
                                      : colors.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isAccepted
                                        ? Colors.green.shade700
                                        : c.isCorrection
                                        ? Colors.green.withValues(alpha: 0.4)
                                        : colors.outlineVariant.withValues(
                                            alpha: 0.4,
                                          ),
                                    width: isAccepted ? 1.5 : 1.0,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (isAccepted) ...[
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.verified_rounded,
                                            size: 14,
                                            color: Colors.green.shade800,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            isMm
                                                ? 'အတည်ပြုပြင်ဆင်ချက် (Accepted Correction)'
                                                : 'Accepted Correction',
                                            style: TextStyle(
                                              color: Colors.green.shade800,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                    ],
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        GestureDetector(
                                          onTap: c.authorId.isEmpty
                                              ? null
                                              : () => widget.onAuthorTap(
                                                  c.authorId,
                                                  c.authorName,
                                                ),
                                          child: PaliLiveAvatar(
                                            uid: c.authorId,
                                            name: c.authorName,
                                            radius: 16,
                                            showOnlineRing: true,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 2,
                                                crossAxisAlignment:
                                                    WrapCrossAlignment.center,
                                                children: [
                                                  // Safe MM↔Roman auto-convert for pure Pāḷi names only.
                                                  Text(
                                                    widget.formatName(
                                                      c.authorName,
                                                    ),
                                                    style: theme
                                                        .textTheme
                                                        .labelMedium
                                                        ?.copyWith(
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color: colors.primary,
                                                        ),
                                                  ),
                                                  if (c.authorRole != null)
                                                    _buildAuthorBadge(
                                                      authorRole: c.authorRole,
                                                      authorLevel: '',
                                                      isMm: isMm,
                                                    ),
                                                  if (c.isCorrection &&
                                                      !isAccepted)
                                                    Container(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 6,
                                                            vertical: 1,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: Colors
                                                            .green
                                                            .shade700,
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              6,
                                                            ),
                                                      ),
                                                      child: Text(
                                                        isMm
                                                            ? 'ပြင်ဆင်ချက်'
                                                            : 'Correction',
                                                        style: const TextStyle(
                                                          color: Colors.white,
                                                          fontSize: 10,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                              Text(
                                                c.editedAt != null
                                                    ? '${_formatRelativeTime(c.createdAt, isMm)} · ${isMm ? 'ပြင်ဆင်ပြီး' : 'Edited'}'
                                                    : _formatRelativeTime(
                                                        c.createdAt,
                                                        isMm,
                                                      ),
                                                style: theme
                                                    .textTheme
                                                    .labelSmall
                                                    ?.copyWith(
                                                      color: colors
                                                          .onSurfaceVariant,
                                                      fontSize: 10.5,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        PopupMenuButton<String>(
                                          icon: Icon(
                                            Icons.more_vert_rounded,
                                            size: 18,
                                            color: colors.onSurfaceVariant,
                                          ),
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(
                                            minWidth: 132,
                                          ),
                                          onSelected: (action) async {
                                            if (action == 'copy') {
                                              await Clipboard.setData(
                                                ClipboardData(text: c.text),
                                              );
                                              if (ctx.mounted) {
                                                ScaffoldMessenger.of(
                                                  ctx,
                                                ).showSnackBar(
                                                  SnackBar(
                                                    content: Text(
                                                      isMm
                                                          ? 'ကူးယူပြီးပါပြီ။'
                                                          : 'Copied to clipboard.',
                                                    ),
                                                  ),
                                                );
                                              }
                                            } else if (action == 'edit') {
                                              setSheetState(() {
                                                replyingTo = null;
                                                editingComment = c;
                                                isCorrection = c.isCorrection;
                                                commentCtrl.text = c.text;
                                                commentCtrl.selection =
                                                    TextSelection.fromPosition(
                                                      TextPosition(
                                                        offset: c.text.length,
                                                      ),
                                                    );
                                              });
                                            } else if (action == 'delete') {
                                              final deleted =
                                                  await _confirmAndDeleteComment(
                                                    ctx: ctx,
                                                    momentId: moment.id,
                                                    comment: c,
                                                    isMm: isMm,
                                                  );
                                              if (deleted &&
                                                  isAccepted &&
                                                  ctx.mounted) {
                                                setSheetState(
                                                  () => acceptedId = null,
                                                );
                                              }
                                            } else if (action == 'report') {
                                              await _reportComment(
                                                ctx: ctx,
                                                momentId: moment.id,
                                                comment: c,
                                                isMm: isMm,
                                              );
                                            } else if (action == 'block') {
                                              final messenger =
                                                  ScaffoldMessenger.of(ctx);
                                              await PaliChatService.blockUser(
                                                c.authorId,
                                                displayName: c.authorName,
                                              );
                                              widget.onUserBlocked?.call(
                                                c.authorId,
                                              );
                                              if (!ctx.mounted) return;
                                              setSheetState(() {
                                                sessionBlockedUids.add(
                                                  c.authorId,
                                                );
                                              });
                                              messenger.showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    isMm
                                                        ? '${c.authorName} ကို ပိတ်ပင်ပြီးပါပြီ။'
                                                        : 'Blocked ${c.authorName}.',
                                                  ),
                                                ),
                                              );
                                            }
                                          },
                                          itemBuilder: (_) => [
                                            PopupMenuItem<String>(
                                              value: 'copy',
                                              child: Row(
                                                children: [
                                                  const Icon(
                                                    Icons.copy_rounded,
                                                    size: 18,
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Text(isMm ? 'ကူးယူရန်' : 'Copy'),
                                                ],
                                              ),
                                            ),
                                            if (isMine)
                                              PopupMenuItem<String>(
                                                value: 'edit',
                                                child: Row(
                                                  children: [
                                                    const Icon(
                                                      Icons.edit_outlined,
                                                      size: 18,
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(isMm ? 'ပြင်ဆင်ရန်' : 'Edit'),
                                                  ],
                                                ),
                                              ),
                                            if (canDelete)
                                              PopupMenuItem<String>(
                                                value: 'delete',
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons
                                                          .delete_outline_rounded,
                                                      size: 18,
                                                      color: colors.error,
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      isMm ? 'ဖျက်ရန်' : 'Delete',
                                                      style: TextStyle(
                                                        color: colors.error,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            if (!isMine)
                                              PopupMenuItem<String>(
                                                value: 'report',
                                                child: Row(
                                                  children: [
                                                    const Icon(
                                                      Icons.flag_outlined,
                                                      size: 18,
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      isMm
                                                          ? 'တိုင်ကြားရန်'
                                                          : 'Report',
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            if (!isMine &&
                                                c.authorId.isNotEmpty)
                                              PopupMenuItem<String>(
                                                value: 'block',
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons.block_rounded,
                                                      size: 18,
                                                      color: colors.error,
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      isMm
                                                          ? 'ပိတ်ဆို့ရန်'
                                                          : 'Block',
                                                      style: TextStyle(
                                                        color: colors.error,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    if (c.replyToName != null &&
                                        c.replyToName!.isNotEmpty) ...[
                                      const SizedBox(height: 5),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: colors.primary.withValues(
                                            alpha: 0.1,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Text(
                                          '@${c.replyToName}',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: colors.primary,
                                          ),
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 6),
                                    InkWell(
                                      borderRadius: BorderRadius.circular(8),
                                      onTap: widget.onLookupText == null
                                          ? null
                                          : () => widget.onLookupText!(
                                              widget.formatPali(c.text),
                                            ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 2,
                                        ),
                                        child: Text(widget.formatPali(c.text)),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 4,
                                      runSpacing: 2,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        InkWell(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          onTap: () async {
                                            try {
                                              await PaliChatService
                                                  .toggleMomentCommentLike(
                                                    momentId: moment.id,
                                                    commentId: c.id,
                                                  );
                                            } catch (_) {}
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 3,
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  isLikedByMe
                                                      ? Icons.favorite_rounded
                                                      : Icons
                                                            .favorite_border_rounded,
                                                  size: 15,
                                                  color: isLikedByMe
                                                      ? Colors.red.shade600
                                                      : colors.onSurfaceVariant,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  c.likes.isEmpty
                                                      ? (isMm ? 'သာဓု' : 'Sādhu')
                                                      : '${c.likes.length}',
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: isLikedByMe
                                                        ? FontWeight.w700
                                                        : FontWeight.w500,
                                                    color: isLikedByMe
                                                        ? Colors.red.shade700
                                                        : colors
                                                              .onSurfaceVariant,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        InkWell(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          onTap: () {
                                            setSheetState(() {
                                              editingComment = null;
                                              replyingTo = c;
                                            });
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 3,
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.reply_rounded,
                                                  size: 15,
                                                  color:
                                                      colors.onSurfaceVariant,
                                                ),
                                                const SizedBox(width: 3),
                                                Text(
                                                  isMm ? 'ပြန်ဖြေရန်' : 'Reply',
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    color:
                                                        colors.onSurfaceVariant,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        if (widget.onLookupText != null)
                                          InkWell(
                                            borderRadius: BorderRadius.circular(
                                              16,
                                            ),
                                            onTap: () => widget.onLookupText!(
                                              widget.formatPali(c.text),
                                            ),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 3,
                                                  ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    Icons.menu_book_outlined,
                                                    size: 14,
                                                    color:
                                                        colors.onSurfaceVariant,
                                                  ),
                                                  const SizedBox(width: 3),
                                                  Text(
                                                    isMm ? 'အဓိပ္ပာယ်' : 'Lookup',
                                                    style: TextStyle(
                                                      fontSize: 11.5,
                                                      color: colors
                                                          .onSurfaceVariant,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        if (canAcceptCorrection &&
                                            c.isCorrection)
                                          TextButton.icon(
                                            style: TextButton.styleFrom(
                                              visualDensity:
                                                  VisualDensity.compact,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                  ),
                                            ),
                                            onPressed: () async {
                                              final nextId = isAccepted
                                                  ? null
                                                  : c.id;
                                              try {
                                                await PaliChatService
                                                    .setAcceptedCorrection(
                                                      momentId: moment.id,
                                                      commentId: nextId,
                                                      commentAuthorId:
                                                          c.authorId,
                                                      commentText: c.text,
                                                    );
                                                if (!ctx.mounted) return;
                                                setSheetState(
                                                  () => acceptedId = nextId,
                                                );
                                              } on Object {
                                                if (!ctx.mounted) return;
                                                ScaffoldMessenger.of(
                                                  ctx,
                                                ).showSnackBar(
                                                  SnackBar(
                                                    content: Text(
                                                      isMm
                                                          ? 'ပြင်ဆင်ချက် အတည်ပြု၍ မရပါ။ ပြန်ကြိုးစားပါ။'
                                                          : 'Could not update accepted correction.',
                                                    ),
                                                  ),
                                                );
                                              }
                                            },
                                            icon: Icon(
                                              isAccepted
                                                  ? Icons.check_circle_rounded
                                                  : Icons
                                                        .check_circle_outline_rounded,
                                              size: 15,
                                              color: Colors.green.shade700,
                                            ),
                                            label: Text(
                                              isAccepted
                                                  ? (isMm
                                                        ? 'အတည်ပြုချက် ဖြုတ်မည်'
                                                        : 'Unmark')
                                                  : (isMm
                                                        ? 'အတည်ပြုမည်'
                                                        : 'Accept'),
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: Colors.green.shade800,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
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
                          if (editingComment != null || replyingTo != null)
                            Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(bottom: 6),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: colors.primary.withValues(alpha: 0.09),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    editingComment != null
                                        ? Icons.edit_outlined
                                        : Icons.reply_rounded,
                                    size: 15,
                                    color: colors.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      editingComment != null
                                          ? (isMm
                                                ? 'မှတ်ချက်ကို ပြင်ဆင်နေပါသည်'
                                                : 'Editing comment')
                                          : (isMm
                                                ? '@${replyingTo!.authorName} ထံ ပြန်ဖြေနေပါသည်'
                                                : 'Replying to @${replyingTo!.authorName}'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: colors.primary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 16,
                                    ),
                                    onPressed: () {
                                      setSheetState(() {
                                        if (editingComment != null) {
                                          commentCtrl.clear();
                                          isCorrection = false;
                                        }
                                        editingComment = null;
                                        replyingTo = null;
                                      });
                                    },
                                  ),
                                ],
                              ),
                            ),
                          Row(
                            children: [
                              FilterChip(
                                visualDensity: VisualDensity.compact,
                                avatar: const Icon(
                                  Icons.edit_note_rounded,
                                  size: 16,
                                ),
                                label: Text(
                                  editingComment != null
                                      ? (isMm
                                            ? 'ပြင်ဆင်အကြံပြုချက်'
                                            : 'Mark as correction')
                                      : (isMm
                                            ? 'ပြင်ဆင်အကြံပြုချက် (+20 XP)'
                                            : 'Mark as correction (+20 XP)'),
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
                                  maxLength: 500,
                                  minLines: 1,
                                  maxLines: 3,
                                  decoration: InputDecoration(
                                    counterText: '',
                                    hintText: editingComment != null
                                        ? (isMm
                                              ? 'ပါဠိဘာသာဖြင့် ပြင်ဆင်ပါ...'
                                              : 'Edit comment in Pāḷi only...')
                                        : replyingTo != null
                                        ? (isMm
                                              ? '@${replyingTo!.authorName} ထံ ပါဠိဖြင့် ပြန်ဖြေပါ...'
                                              : 'Reply in Pāḷi to @${replyingTo!.authorName}...')
                                        : (isMm
                                              ? 'ပါဠိဘာသာဖြင့် မှတ်ချက်ရေးပါ...'
                                              : 'Write a comment in Pāḷi only...'),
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
                                        final text = commentCtrl.text.trim();
                                        if (text.isEmpty) return;
                                        final check =
                                            PaliLanguageValidator.validate(
                                              text,
                                            );
                                        if (!check.isValid) {
                                          ScaffoldMessenger.of(ctx)
                                              .showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    isMm
                                                        ? check.reasonMm
                                                        : check.reasonEn,
                                                  ),
                                                ),
                                              );
                                          return;
                                        }
                                        setSheetState(() => sending = true);
                                        try {
                                          final editing = editingComment;
                                          if (editing != null) {
                                            await PaliChatService
                                                .updateMomentComment(
                                                  momentId: moment.id,
                                                  commentId: editing.id,
                                                  text: text,
                                                  isCorrection: isCorrection,
                                                );
                                          } else {
                                            await PaliChatService
                                                .addMomentComment(
                                                  momentId: moment.id,
                                                  text: text,
                                                  isCorrection: isCorrection,
                                                  postAuthorId: moment.authorId,
                                                  replyTo: replyingTo,
                                                );
                                          }
                                          commentCtrl.clear();
                                          if (!ctx.mounted) return;
                                          setSheetState(() {
                                            sending = false;
                                            isCorrection = false;
                                            editingComment = null;
                                            replyingTo = null;
                                          });
                                        } catch (e) {
                                          if (!ctx.mounted) return;
                                          setSheetState(() => sending = false);
                                          final isCooldown = e
                                              .toString()
                                              .contains('COMMENT_COOLDOWN');
                                          ScaffoldMessenger.of(ctx).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                isCooldown
                                                    ? (isMm
                                                          ? '၃ စက္ကန့် စောင့်ပြီးမှ ထပ်ပို့ပါ။'
                                                          : 'Please wait 3 seconds before commenting again.')
                                                    : (isMm
                                                          ? 'မှတ်ချက်ပို့၍ မရပါ။ ပြန်ကြိုးစားပါ။'
                                                          : 'Could not save comment. Please retry.'),
                                              ),
                                            ),
                                          );
                                        }
                                      },
                                icon: Icon(
                                  editingComment != null
                                      ? Icons.check_circle_outline_rounded
                                      : Icons.send_rounded,
                                  size: 18,
                                ),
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
    _ensureStreams();
    final isMm = widget.isMyanmar;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final myUid = PaliChatService.currentUid;
    final isRankLocked =
        _eligibility?.reason == 'rank_locked' ||
        _eligibility?.reason == 'beginner_locked';

    return Column(
      children: [
        if (isRankLocked)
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
                          ? 'မဟာပဏ္ဍိတ (အဆင့် ၅) သို့ တက်လှမ်းပြီးသည်နှင့် ကိုယ်ပိုင် ပါဠိပို့စ်များ တင်နိုင်ပါပြီ။'
                          : 'Reach Mahāpaṇḍita (Rank 5) to unlock publishing your own Pāḷi posts.',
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
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: TextField(
            controller: _searchController,
            onChanged: (v) => setState(() => _searchQuery = v.trim()),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: isMm
                  ? 'ပါဠိပို့စ် သို့မဟုတ် ရေးသားသူ ရှာရန်...'
                  : 'Search Pāḷi posts or authors...',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
              isDense: true,
              filled: true,
              fillColor: colors.surfaceContainerLow,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 9,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                  color: colors.outlineVariant.withValues(alpha: 0.45),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                  color: colors.outlineVariant.withValues(alpha: 0.45),
                ),
              ),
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
                ('friends', '👥 မိတ်ဆွေများ', '👥 Friends'),
                ('needs_correction', '✏️ သဒ္ဒါစစ်ပေးရန်', '✏️ Needs Check'),
                ('mine', '👤 ကျွန်ုပ်၏ပို့စ်များ', '👤 My Posts'),
                ('saved', '🔖 သိမ်းထားသည်', '🔖 Saved'),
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
          child: StreamBuilder<List<FriendRelation>>(
            stream: _friendRelStream,
            builder: (context, relSnap) {
              final relations = relSnap.data ?? const <FriendRelation>[];
              final myUidVal = myUid ?? '';
              final relByOther = <String, FriendRelation>{
                for (final r in relations) r.otherUid(myUidVal): r,
              };
              final acceptedFriendUids = <String>{
                for (final r in relations)
                  if (r.isAccepted) r.otherUid(myUidVal),
              };
              return StreamBuilder<Set<String>>(
                stream: _friendStream,
                builder: (context, friendSnap) {
                  final dmFriendUids = friendSnap.data ?? const <String>{};
                  final friendUids = <String>{
                    ...dmFriendUids,
                    ...acceptedFriendUids,
                  };
                      final canModerate =
                          widget.isAdmin || PaliChatService.isSuperAdmin;
                      return StreamBuilder<List<PaliMoment>>(
                        stream: _momentsStream,
                        builder: (context, snap) {
                          if (snap.hasError) {
                            return Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.wifi_off_rounded,
                                      size: 40,
                                      color: colors.onSurfaceVariant,
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      isMm
                                          ? 'အင်တာနက် ချိတ်ဆက်မှု မရှိပါ — သင်ခန်းစာများကို Offline ဖြင့် ဆက်လက်လေ့လာနိုင်ပါသည်။'
                                          : 'No internet connection — you can still study lessons offline.',
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                    ),
                                    const SizedBox(height: 14),
                                    OutlinedButton.icon(
                                      onPressed: () {
                                        setState(() {
                                          _streamEpoch++;
                                          _ensureStreams();
                                        });
                                      },
                                      icon: const Icon(Icons.refresh_rounded),
                                      label: Text(
                                        isMm ? 'ပြန်ကြိုးစားရန်' : 'Retry',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }
                      if (snap.connectionState == ConnectionState.waiting &&
                          !snap.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final raw = snap.data ?? const <PaliMoment>[];
                      // Hide blocked users & enforce Friends-only audience visibility
                      final visible = raw.where((m) {
                        if (widget.blockedUids.contains(m.authorId)) {
                          return false;
                        }
                        if (m.visibility != 'friends') return true;
                        if (myUid != null && m.authorId == myUid) return true;
                        if (canModerate) return true;
                        return friendUids.contains(m.authorId);
                      }).toList();

                      // Priority feed: 1) Featured, 2) Mutual Friends, 3) Others
                      visible.sort((a, b) {
                        if (a.isFeatured != b.isFeatured) {
                          return a.isFeatured ? -1 : 1;
                        }
                        final aPrior = acceptedFriendUids.contains(a.authorId);
                        final bPrior = acceptedFriendUids.contains(b.authorId);
                        if (aPrior != bPrior) {
                          return aPrior ? -1 : 1;
                        }
                        return b.createdAt.compareTo(a.createdAt);
                      });

                  final tagFiltered = switch (_selectedTag) {
                    'all' => visible,
                    'friends' => visible
                        .where(
                          (m) =>
                              friendUids.contains(m.authorId) ||
                              (myUid != null &&
                                  m.authorId == myUid &&
                                  m.visibility == 'friends'),
                        )
                        .toList(),
                    'needs_correction' =>
                      visible.where((m) => m.needsCorrection).toList(),
                    'dhamma' => visible
                        .where((m) => m.tag == 'dhamma' || m.tag == 'gatha')
                        .toList(),
                    'grammar' => visible
                        .where(
                          (m) => m.tag == 'grammar' || m.tag == 'question',
                        )
                        .toList(),
                    'mine' => visible
                        .where((m) => myUid != null && m.authorId == myUid)
                        .toList(),
                    'saved' => visible
                        .where((m) => _savedIds.contains(m.id))
                        .toList(),
                    _ => visible.where((m) => m.tag == _selectedTag).toList(),
                  };
                  final q = _searchQuery.toLowerCase();
                  final moments = q.isEmpty
                      ? tagFiltered
                      : tagFiltered.where((m) {
                          return m.text.toLowerCase().contains(q) ||
                              m.translation.toLowerCase().contains(q) ||
                              m.authorName.toLowerCase().contains(q);
                        }).toList();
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
                                  : _selectedTag == 'friends'
                                  ? Icons.group_outlined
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
                                  : _selectedTag == 'friends'
                                  ? (isMm
                                        ? 'မိတ်ဆွေများ (DM Partners) တင်ထားသော ပို့စ် မရှိသေးပါ။'
                                        : 'No posts from friends (DM partners) yet.')
                                  : _selectedTag == 'mine'
                                  ? (isMm
                                        ? 'သင်တင်ထားသော ပါဠိပို့စ် မရှိသေးပါ။'
                                        : 'You have not published any Pāḷi posts yet.')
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
                  final hasMoreMoments = raw.length >= _momentsLimit;
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 92),
                    itemCount: moments.length + (hasMoreMoments ? 1 : 0),
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, idx) {
                      if (hasMoreMoments && idx == moments.length) {
                        return Center(
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                setState(() => _momentsLimit += 25),
                            icon: const Icon(Icons.expand_more_rounded),
                            label: Text(
                              isMm
                                  ? 'ပို့စ်ဟောင်းများ ထပ်ကြည့်မည်'
                                  : 'Load more posts',
                            ),
                          ),
                        );
                      }
                      final m = moments[idx];
                      final liked = myUid != null && m.likes.contains(myUid);
                      final isMine = myUid != null && m.authorId == myUid;
                      final isSaved = _savedIds.contains(m.id);
                      final showTranslation = _expandedTranslations.contains(
                        m.id,
                      );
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
                                      isMm
                                          ? '📌 ထူးချွန်ပို့စ် (Featured)'
                                          : '📌 Featured Post',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: Colors.amber.shade800,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                              ],
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  InkWell(
                                    borderRadius: BorderRadius.circular(20),
                                    onTap: isMine
                                        ? null
                                        : () => widget.onAuthorTap(
                                            m.authorId,
                                            m.authorName,
                                          ),
                                    child: PaliLiveAvatar(
                                      uid: m.authorId,
                                      name: widget.formatName(m.authorName),
                                      avatarIcon: m.authorAvatarIcon,
                                      avatarColor: m.authorAvatarColor,
                                      radius: 19,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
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
                                        const SizedBox(height: 2),
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                '${_formatRelativeTime(m.createdAt, isMm)}'
                                                '${m.editedAt != null ? (isMm ? ' • ပြင်ဆင်ပြီး' : ' • edited') : ''}'
                                                ' • ${m.visibility == 'friends' ? '👥' : '🌍'}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: theme
                                                    .textTheme
                                                    .labelSmall
                                                    ?.copyWith(
                                                      color: colors
                                                          .onSurfaceVariant,
                                                    ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (!isMine && m.authorId.isNotEmpty)
                                    Builder(
                                      builder: (_) {
                                        final rel = relByOther[m.authorId];
                                        if (rel != null && rel.isAccepted) {
                                          return const SizedBox.shrink();
                                        }
                                        final isIncoming =
                                            rel != null &&
                                            rel.isIncomingFor(myUidVal);
                                        final isOutgoing =
                                            rel != null &&
                                            rel.isOutgoingFor(myUidVal);
                                        final label = isIncoming
                                            ? (isMm ? 'လက်ခံရန်' : 'Accept')
                                            : isOutgoing
                                            ? (isMm
                                                  ? 'တောင်းဆိုပြီး'
                                                  : 'Requested')
                                            : (isMm ? '+ မိတ်ဆွေ' : '+ Add');
                                        return TextButton(
                                          style: TextButton.styleFrom(
                                            visualDensity:
                                                VisualDensity.compact,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2,
                                            ),
                                            minimumSize: Size.zero,
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                          ),
                                          onPressed: () => _handleFriendAction(
                                            targetUid: m.authorId,
                                            targetName: m.authorName,
                                            relation: rel,
                                            myUid: myUidVal,
                                            isMm: isMm,
                                          ),
                                          child: Text(
                                            label,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: isOutgoing
                                                  ? colors.onSurfaceVariant
                                                  : colors.primary,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  PopupMenuButton<String>(
                                    padding: EdgeInsets.zero,
                                    iconSize: 19,
                                    onSelected: (action) async {
                                      switch (action) {
                                        case 'edit':
                                          await PaliMomentsView
                                              .showCreateMomentSheet(
                                            context,
                                            isMyanmar: isMm,
                                            editingMoment: m,
                                          );
                                          break;
                                        case 'pin':
                                          await PaliChatService
                                              .toggleMomentFeatured(
                                            m.id,
                                            featured: !m.isFeatured,
                                          );
                                          break;
                                        case 'unfriend':
                                          await _handleFriendAction(
                                            targetUid: m.authorId,
                                            targetName: m.authorName,
                                            relation: relByOther[m.authorId],
                                            myUid: myUidVal,
                                            isMm: isMm,
                                          );
                                          break;
                                        case 'delete':
                                          await _confirmAndDeleteMoment(
                                            m,
                                            isMine,
                                            isMm,
                                          );
                                          break;
                                        case 'report':
                                          await _showReportMomentDialog(
                                            m,
                                            isMm,
                                          );
                                          break;
                                        case 'block':
                                          final messenger =
                                              ScaffoldMessenger.of(this.context);
                                          await PaliChatService.blockUser(
                                            m.authorId,
                                            displayName: m.authorName,
                                          );
                                          widget.onUserBlocked?.call(m.authorId);
                                          if (!mounted) return;
                                          messenger.showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                isMm
                                                    ? '${widget.formatName(m.authorName)} ကို ပိတ်ပင်ပြီးပါပြီ။'
                                                    : 'Blocked ${widget.formatName(m.authorName)}.',
                                              ),
                                            ),
                                          );
                                          break;
                                      }
                                    },
                                    itemBuilder: (menuCtx) => [
                                      if (!isMine &&
                                          acceptedFriendUids.contains(
                                            m.authorId,
                                          ))
                                        PopupMenuItem(
                                          value: 'unfriend',
                                          child: Row(
                                            children: [
                                              const Icon(
                                                Icons.person_remove_outlined,
                                                size: 18,
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                isMm
                                                    ? 'မိတ်ဆွေဖြုတ်မည်'
                                                    : 'Unfriend',
                                              ),
                                            ],
                                          ),
                                        ),
                                      if (isMine)
                                        PopupMenuItem(
                                          value: 'edit',
                                          child: Row(
                                            children: [
                                              const Icon(
                                                Icons.edit_outlined,
                                                size: 18,
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                isMm ? 'ပြင်ဆင်မည်' : 'Edit Post',
                                              ),
                                            ],
                                          ),
                                        ),
                                      if (canModerate)
                                        PopupMenuItem(
                                          value: 'pin',
                                          child: Row(
                                            children: [
                                              Icon(
                                                m.isFeatured
                                                    ? Icons.push_pin_rounded
                                                    : Icons.push_pin_outlined,
                                                size: 18,
                                                color: Colors.amber.shade800,
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                m.isFeatured
                                                    ? (isMm
                                                          ? 'ထူးချွန်ပို့စ် Pin ဖြုတ်မည်'
                                                          : 'Unpin Featured')
                                                    : (isMm
                                                          ? 'ထူးချွန်ပို့စ် Pin တင်မည်'
                                                          : 'Pin as Featured'),
                                              ),
                                            ],
                                          ),
                                        ),
                                      if (isMine || canModerate)
                                        PopupMenuItem(
                                          value: 'delete',
                                          child: Row(
                                            children: [
                                              Icon(
                                                Icons.delete_outline_rounded,
                                                size: 18,
                                                color: colors.error,
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                isMm ? 'ဖျက်မည်' : 'Delete',
                                                style: TextStyle(
                                                  color: colors.error,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      if (!isMine)
                                        PopupMenuItem(
                                          value: 'report',
                                          child: Row(
                                            children: [
                                              const Icon(
                                                Icons.flag_outlined,
                                                size: 18,
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                isMm ? 'တိုင်ကြားမည်' : 'Report',
                                              ),
                                            ],
                                          ),
                                        ),
                                      if (!isMine)
                                        PopupMenuItem(
                                          value: 'block',
                                          child: Row(
                                            children: [
                                              Icon(
                                                Icons.block_rounded,
                                                size: 18,
                                                color: colors.error,
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                isMm
                                                    ? 'အသုံးပြုသူကို ပိတ်ပင်မည်'
                                                    : 'Block user',
                                                style: TextStyle(
                                                  color: colors.error,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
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
                              if (m.imageUrl != null &&
                                  m.imageUrl!.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                PaliImageAttachment(
                                  imageUrl: m.imageUrl!,
                                  maxHeight: 260,
                                ),
                              ],
                              if (m.translation.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: () => setState(() {
                                    if (showTranslation) {
                                      _expandedTranslations.remove(m.id);
                                    } else {
                                      _expandedTranslations.add(m.id);
                                    }
                                  }),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 2,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          showTranslation
                                              ? Icons.visibility_off_outlined
                                              : Icons.translate_rounded,
                                          size: 15,
                                          color: colors.primary,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          showTranslation
                                              ? (isMm
                                                    ? 'အနက်ပိတ်မည်'
                                                    : 'Hide translation')
                                              : (isMm
                                                    ? 'အနက်ကြည့်မည်'
                                                    : 'Show translation'),
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                                color: colors.primary,
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (showTranslation) ...[
                                  const SizedBox(height: 6),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: colors.surfaceContainerHighest
                                          .withValues(alpha: 0.45),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      m.translation,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color: colors.onSurfaceVariant,
                                            height: 1.4,
                                          ),
                                    ),
                                  ),
                                ],
                              ],
                              if (m.acceptedCommentId != null) ...[
                                const SizedBox(height: 8),
                                InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: () => _showCommentsSheet(m, isMm),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.green.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: Colors.green.withValues(
                                          alpha: 0.4,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.verified_rounded,
                                          size: 14,
                                          color: Colors.green.shade800,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          isMm
                                              ? '✅ အတည်ပြုပြင်ဆင်ချက် ကြည့်မည်'
                                              : '✅ View Accepted Correction',
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                color: Colors.green.shade800,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                              if (m.needsCorrection) ...[
                                const SizedBox(height: 8),
                                InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: () => _showCommentsSheet(m, isMm),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.teal.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: Colors.teal.withValues(
                                          alpha: 0.35,
                                        ),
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
                                              ? '✏️ သဒ္ဒါစစ်ပေးပါ (+20 XP)'
                                              : '✏️ Please Correct Me (+20 XP)',
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                color: Colors.teal.shade700,
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                      ],
                                    ),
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
                                        horizontal: 6,
                                        vertical: 4,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            '🙏',
                                            style: TextStyle(
                                              fontSize: 16,
                                              color: liked
                                                  ? colors.primary
                                                  : null,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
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
                                  const SizedBox(width: 6),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap: () => _showCommentsSheet(m, isMm),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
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
                                          const SizedBox(width: 4),
                                          Text(
                                            '${m.commentCount}',
                                            style: theme.textTheme.labelMedium
                                                ?.copyWith(
                                                  color:
                                                      colors.onSurfaceVariant,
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
                                        size: 18,
                                      ),
                                      onPressed: () =>
                                          widget.onLookupText!(m.text),
                                    ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: isMm ? 'နားထောင်ရန်' : 'Listen',
                                    icon: const Icon(
                                      Icons.volume_up_rounded,
                                      size: 18,
                                    ),
                                    onPressed: () =>
                                        TtsService.speakPali(m.text),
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
                                      size: 18,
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
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: isMm ? 'မျှဝေမည်' : 'Share',
                                    icon: const Icon(
                                      Icons.share_outlined,
                                      size: 18,
                                    ),
                                    onPressed: () => _shareMoment(m, isMm),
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

/// Shows the 🏆 Monthly Pāḷi Scholars Leaderboard (Top 15 by XP) with 6-rank
/// emblems, streaks, and Verified Teacher badges.
Future<void> showPaliLeaderboardSheet(
  BuildContext context, {
  required bool isMyanmar,
  required String Function(String) formatName,
  required void Function(String uid, String name, PublicUserProfile profile)
  onUserTap,
}) async {
  final isMm = isMyanmar;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetCtx) {
      final theme = Theme.of(sheetCtx);
      final colors = theme.colorScheme;
      final myUid = PaliChatService.currentUid;
      return SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetCtx).height * 0.72,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.emoji_events_rounded,
                        color: Colors.amber.shade800,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isMm
                                ? '🏆 ပါဠိပညာရှင် ဂုဏ်ပြုဇယား'
                                : '🏆 Pāḷi Scholars Leaderboard',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            isMm
                                ? 'XP အများဆုံး ထိပ်တန်း ၁၅ ဦး'
                                : 'Top 15 active learners & contributors by XP',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: StreamBuilder<List<PublicUserProfile>>(
                  stream: PaliChatService.watchTopScholars(limit: 15),
                  builder: (context, snap) {
                    if (snap.connectionState == ConnectionState.waiting &&
                        !snap.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final scholars =
                        snap.data ?? const <PublicUserProfile>[];
                    if (scholars.isEmpty) {
                      return Center(
                        child: Text(
                          isMm
                              ? 'မှတ်တမ်း မရှိသေးပါ။'
                              : 'No scholar rankings yet.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      );
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.all(14),
                      itemCount: scholars.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, idx) {
                        final u = scholars[idx];
                        final rank = paliRankMeta(u.paliLevel);
                        final rankColor = Color(rank.colorValue);
                        final isMe = myUid != null && u.uid == myUid;
                        final medal = switch (idx) {
                          0 => '🥇',
                          1 => '🥈',
                          2 => '🥉',
                          _ => '#${idx + 1}',
                        };
                        return Card(
                          elevation: 0,
                          margin: EdgeInsets.zero,
                          color: isMe
                              ? colors.primaryContainer.withValues(alpha: 0.35)
                              : colors.surfaceContainerLow,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: idx == 0
                                  ? Colors.amber.shade700.withValues(alpha: 0.6)
                                  : isMe
                                  ? colors.primary.withValues(alpha: 0.5)
                                  : colors.outlineVariant.withValues(
                                      alpha: 0.4,
                                    ),
                            ),
                          ),
                          child: ListTile(
                            onTap: isMe
                                ? null
                                : () {
                                    Navigator.pop(sheetCtx);
                                    onUserTap(u.uid, u.displayName, u);
                                  },
                            leading: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 28,
                                  child: Text(
                                    medal,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: idx < 3 ? 20 : 13,
                                      fontWeight: FontWeight.w800,
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                buildPaliAvatar(
                                  context: context,
                                  name: formatName(u.displayName),
                                  avatarIcon: u.avatarIcon,
                                  avatarColor: u.avatarColor,
                                  avatarPhotoUrl: u.avatarPhotoUrl,
                                  radius: 19,
                                  isOnline: u.isOnline,
                                ),
                              ],
                            ),
                            title: Wrap(
                              spacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  formatName(u.displayName),
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                if (u.isTeacher)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0F766E),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      isMm ? '✓ ဆရာ' : '✓ Teacher',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            subtitle: Row(
                              children: [
                                Icon(rank.icon, size: 13, color: rankColor),
                                const SizedBox(width: 4),
                                Text(
                                  rank.label(isMm),
                                  style: TextStyle(
                                    color: rankColor,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                                if (u.streakDays > 0) ...[
                                  const SizedBox(width: 8),
                                  Text(
                                    '🔥 ${u.streakDays}',
                                    style: theme.textTheme.labelSmall,
                                  ),
                                ],
                              ],
                            ),
                            trailing: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: colors.primaryContainer,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${u.xp} XP',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: colors.onPrimaryContainer,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
