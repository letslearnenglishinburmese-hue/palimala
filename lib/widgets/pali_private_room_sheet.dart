import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../services/media_upload_service.dart';
import '../services/pali_chat_service.dart';
import 'pali_friends_sheet.dart';
import 'pali_moments_view.dart';

/// Displays a Private Room's custom photo, invite code (copy & share),
/// owner rename / photo controls, and live Member List with remove-member.
class PaliPrivateRoomSheet extends StatefulWidget {
  final String roomCode;
  final bool isMyanmar;
  final String Function(String raw) formatName;
  final void Function(String uid, String name, PublicUserProfile? profile)
  onOpenProfile;
  final void Function(String targetUid, String targetName) onStartDm;

  const PaliPrivateRoomSheet({
    super.key,
    required this.roomCode,
    required this.isMyanmar,
    required this.formatName,
    required this.onOpenProfile,
    required this.onStartDm,
  });

  static Future<void> show(
    BuildContext context, {
    required String roomCode,
    required bool isMyanmar,
    required String Function(String raw) formatName,
    required void Function(String uid, String name, PublicUserProfile? profile)
    onOpenProfile,
    required void Function(String targetUid, String targetName) onStartDm,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => PaliPrivateRoomSheet(
        roomCode: roomCode,
        isMyanmar: isMyanmar,
        formatName: formatName,
        onOpenProfile: onOpenProfile,
        onStartDm: onStartDm,
      ),
    );
  }

  @override
  State<PaliPrivateRoomSheet> createState() => _PaliPrivateRoomSheetState();
}

class _PaliPrivateRoomSheetState extends State<PaliPrivateRoomSheet> {
  bool _uploadingPhoto = false;
  final Map<String, PublicUserProfile> _memberProfiles = {};
  List<String> _loadedUids = const [];

  Future<void> _loadMembers(List<String> uids) async {
    final missing = uids
        .where((id) => id.isNotEmpty && !_memberProfiles.containsKey(id))
        .toList();
    if (missing.isEmpty && _loadedUids.length == uids.length) return;
    _loadedUids = List<String>.from(uids);
    if (missing.isEmpty) return;
    final fetched = await PaliChatService.getUsersByUids(missing);
    if (!mounted || fetched.isEmpty) return;
    setState(() {
      for (final p in fetched) {
        _memberProfiles[p.uid] = p;
      }
    });
  }

  Future<void> _pickAndUploadPhoto(PrivateRoomSummary room) async {
    final isMm = widget.isMyanmar;
    final picked = await MediaUploadService.pickImage();
    if (picked == null || !mounted) return;
    setState(() => _uploadingPhoto = true);
    try {
      final url = await MediaUploadService.uploadImage(
        picked,
        folder: 'room_avatars',
      );
      await PaliChatService.updatePrivateRoomPhoto(
        roomCode: room.code,
        photoUrl: url,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMm ? 'အခန်းပုံ ပြောင်းလဲပြီးပါပြီ။' : 'Room photo updated.',
          ),
        ),
      );
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMm
                ? 'အခန်းပုံ တင်၍ မရပါ။ ပြန်ကြိုးစားပါ။'
                : 'Could not upload room photo.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  Future<void> _renameRoom(PrivateRoomSummary room) async {
    final isMm = widget.isMyanmar;
    final ctrl = TextEditingController(text: room.name);
    final nextName = await showDialog<String>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: Text(isMm ? 'အခန်းနာမည် ပြောင်းရန်' : 'Rename room'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 60,
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            hintText: isMm ? 'အခန်းနာမည်အသစ်' : 'New room name',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx),
            child: Text(isMm ? 'ပယ်ဖျက်' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final v = ctrl.text.trim();
              if (v.isNotEmpty) Navigator.pop(dlgCtx, v);
            },
            child: Text(isMm ? 'သိမ်းမည်' : 'Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (nextName == null || nextName == room.name || !mounted) return;
    try {
      await PaliChatService.renamePrivateRoom(
        roomCode: room.code,
        name: nextName,
      );
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMm ? 'နာမည်ပြောင်း၍ မရပါ။' : 'Could not rename room.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final myUid = PaliChatService.currentUid ?? '';
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.72,
        child: StreamBuilder<PrivateRoomSummary?>(
          stream: PaliChatService.watchPrivateRoom(widget.roomCode),
          builder: (context, snap) {
            final room = snap.data;
            if (room == null) {
              return const Center(child: CircularProgressIndicator());
            }
            final isOwner = room.ownerUid == myUid;
            final hasPhoto =
                room.photoUrl != null && room.photoUrl!.startsWith('https://');

            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _loadMembers(room.memberUids);
            });

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                  child: Column(
                    children: [
                      GestureDetector(
                        onTap: isOwner &&
                                MediaUploadService.isImageUploadEnabled &&
                                !_uploadingPhoto
                            ? () => _pickAndUploadPhoto(room)
                            : null,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            CircleAvatar(
                              radius: 36,
                              backgroundColor: colors.tertiaryContainer,
                              backgroundImage: hasPhoto
                                  ? NetworkImage(room.photoUrl!)
                                  : null,
                              child: hasPhoto
                                  ? null
                                  : Icon(
                                      Icons.lock_outline_rounded,
                                      size: 32,
                                      color: colors.onTertiaryContainer,
                                    ),
                            ),
                            if (_uploadingPhoto)
                              const Positioned.fill(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: Colors.black45,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              )
                            else if (isOwner &&
                                MediaUploadService.isImageUploadEnabled)
                              Positioned(
                                right: -2,
                                bottom: -2,
                                child: Container(
                                  padding: const EdgeInsets.all(5),
                                  decoration: BoxDecoration(
                                    color: colors.primary,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: colors.surface,
                                      width: 2,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.photo_camera_outlined,
                                    size: 14,
                                    color: colors.onPrimary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              room.name,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          if (isOwner)
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: isMm
                                  ? 'အခန်းနာမည် ပြောင်းရန်'
                                  : 'Rename room',
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              onPressed: () => _renameRoom(room),
                            ),
                        ],
                      ),
                      if (isOwner && hasPhoto)
                        TextButton(
                          onPressed: _uploadingPhoto
                              ? null
                              : () => PaliChatService.updatePrivateRoomPhoto(
                                  roomCode: room.code,
                                  photoUrl: '',
                                ),
                          child: Text(
                            isMm ? 'အခန်းပုံ ဖယ်ရှားရန်' : 'Remove room photo',
                            style: TextStyle(fontSize: 12, color: colors.error),
                          ),
                        ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        alignment: WrapAlignment.center,
                        children: [
                          ActionChip(
                            avatar: const Icon(Icons.copy_rounded, size: 16),
                            label: Text(
                              isMm
                                  ? 'ကုဒ်: ${room.code}'
                                  : 'Code: ${room.code}',
                            ),
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: room.code),
                              );
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isMm
                                        ? 'ကုဒ် ${room.code} Copy ကူးပြီးပါပြီ။'
                                        : 'Copied code ${room.code}.',
                                  ),
                                ),
                              );
                            },
                          ),
                          ActionChip(
                            avatar: const Icon(Icons.share_rounded, size: 16),
                            label: Text(isMm ? 'မျှဝေရန်' : 'Share'),
                            onPressed: () => SharePlus.instance.share(
                              ShareParams(
                                text: isMm
                                    ? 'Pali Bank ကိုယ်ပိုင်အခန်း "${room.name}" သို့ Join လုပ်ရန် ကုဒ်: ${room.code}'
                                    : 'Join my Pali Bank private room "${room.name}" with code: ${room.code}',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      isMm
                          ? 'အဖွဲ့ဝင်များ (${room.memberUids.length})'
                          : 'Members (${room.memberUids.length})',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colors.primary,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    itemCount: room.memberUids.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, indent: 68),
                    itemBuilder: (_, i) {
                      final uid = room.memberUids[i];
                      final p = _memberProfiles[uid];
                      final rawName = p?.displayName ?? 'Pāḷi Learner';
                      final isRoomOwner = uid == room.ownerUid;
                      final isSelf = uid == myUid;
                      return ListTile(
                        leading: PaliLiveAvatar(
                          uid: uid,
                          name: widget.formatName(rawName),
                          initialPhotoUrl: p?.avatarPhotoUrl,
                          avatarIcon: p?.avatarIcon,
                          avatarColor: p?.avatarColor,
                          isOnline: p?.isActivelyOnline ?? false,
                          showOnlineRing: true,
                          radius: 20,
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: PaliLiveNameText(
                                uid: uid,
                                fallback: rawName,
                                formatName: widget.formatName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (isRoomOwner)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.primaryContainer,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  isMm ? 'အခန်းပိုင်ရှင်' : 'Owner',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: colors.onPrimaryContainer,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        subtitle: p != null
                            ? Text(
                                PaliChatService.formatLastSeen(
                                  p.lastSeen,
                                  p.isOnline,
                                  isMm,
                                ),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: p.isActivelyOnline
                                      ? Colors.green.shade700
                                      : colors.onSurfaceVariant,
                                ),
                              )
                            : null,
                        trailing: isSelf
                            ? null
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: isMm
                                        ? 'သီးသန့်စာပို့ရန်'
                                        : 'Message',
                                    icon: const Icon(
                                      Icons.chat_bubble_outline_rounded,
                                      size: 19,
                                    ),
                                    onPressed: () {
                                      Navigator.pop(context);
                                      widget.onStartDm(uid, rawName);
                                    },
                                  ),
                                  if (isOwner && !isRoomOwner)
                                    IconButton(
                                      tooltip: isMm ? 'ဖယ်ရှားရန်' : 'Remove',
                                      icon: Icon(
                                        Icons.person_remove_outlined,
                                        size: 19,
                                        color: colors.error,
                                      ),
                                      onPressed: () async {
                                        final ok = await showDialog<bool>(
                                          context: context,
                                          builder: (dCtx) => AlertDialog(
                                            title: Text(
                                              isMm
                                                  ? 'အဖွဲ့ဝင် ဖယ်ရှားမလား?'
                                                  : 'Remove member?',
                                            ),
                                            content: Text(
                                              isMm
                                                  ? '${widget.formatName(rawName)} ကို အခန်းမှ ဖယ်ရှားမည်လား?'
                                                  : 'Remove ${widget.formatName(rawName)} from this room?',
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(dCtx, false),
                                                child: Text(
                                                  isMm ? 'မလုပ်တော့ပါ' : 'Cancel',
                                                ),
                                              ),
                                              FilledButton(
                                                onPressed: () =>
                                                    Navigator.pop(dCtx, true),
                                                child: Text(
                                                  isMm ? 'ဖယ်မည်' : 'Remove',
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                        if (ok == true) {
                                          await PaliChatService
                                              .removePrivateRoomMember(
                                                roomCode: room.code,
                                                memberUid: uid,
                                              );
                                        }
                                      },
                                    ),
                                ],
                              ),
                        onTap: () {
                          Navigator.pop(context);
                          widget.onOpenProfile(uid, rawName, p);
                        },
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
