import 'package:flutter/material.dart';

import '../services/pali_chat_service.dart';
import 'pali_moments_view.dart';

/// Displays a user's live `displayName` from `user_profiles/{uid}` (cached 10m),
/// falling back to [fallback] so DM lists never get stuck on `"Pāḷi Learner"`.
class PaliLiveNameText extends StatelessWidget {
  final String uid;
  final String fallback;
  final String Function(String raw) formatName;
  final TextStyle? style;
  final int maxLines;
  final TextOverflow overflow;

  const PaliLiveNameText({
    super.key,
    required this.uid,
    required this.fallback,
    required this.formatName,
    this.style,
    this.maxLines = 1,
    this.overflow = TextOverflow.ellipsis,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: PaliChatService.getUserDisplayName(uid, fallback: fallback),
      initialData: fallback,
      builder: (context, snap) {
        final raw = snap.data ?? fallback;
        return Text(
          formatName(raw),
          maxLines: maxLines,
          overflow: overflow,
          style: style,
        );
      },
    );
  }
}

/// 3-Tab Two-Way Mutual Friends bottom sheet:
/// `Friends (N)` · `Requests (N)` · `Find Learners`.
class PaliFriendsSheet extends StatefulWidget {
  final bool isMyanmar;
  final String Function(String raw) formatName;
  final void Function(String uid, String name, PublicUserProfile? profile)
  onOpenProfile;
  final void Function(String targetUid, String targetName) onStartDm;
  final int initialTabIndex;

  const PaliFriendsSheet({
    super.key,
    required this.isMyanmar,
    required this.formatName,
    required this.onOpenProfile,
    required this.onStartDm,
    this.initialTabIndex = 0,
  });

  static Future<void> show(
    BuildContext context, {
    required bool isMyanmar,
    required String Function(String raw) formatName,
    required void Function(String uid, String name, PublicUserProfile? profile)
    onOpenProfile,
    required void Function(String targetUid, String targetName) onStartDm,
    int initialTabIndex = 0,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => PaliFriendsSheet(
        isMyanmar: isMyanmar,
        formatName: formatName,
        onOpenProfile: onOpenProfile,
        onStartDm: onStartDm,
        initialTabIndex: initialTabIndex,
      ),
    );
  }

  @override
  State<PaliFriendsSheet> createState() => _PaliFriendsSheetState();
}

class _PaliFriendsSheetState extends State<PaliFriendsSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  bool _loadingPeople = false;
  List<PublicUserProfile> _allPeople = const [];
  final Map<String, PublicUserProfile> _profileCache = {};
  final Set<String> _busyPairs = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 2),
    );
    _loadDirectory();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadDirectory() async {
    setState(() => _loadingPeople = true);
    try {
      final people = await PaliChatService.searchPublicProfiles('');
      if (!mounted) return;
      setState(() {
        _allPeople = people;
        for (final p in people) {
          _profileCache[p.uid] = p;
        }
        _loadingPeople = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() => _loadingPeople = false);
    }
  }

  Future<void> _ensureProfiles(Iterable<String> uids) async {
    final missing = uids
        .where((id) => id.isNotEmpty && !_profileCache.containsKey(id))
        .toList();
    if (missing.isEmpty) return;
    final fetched = await PaliChatService.getUsersByUids(missing);
    if (!mounted || fetched.isEmpty) return;
    setState(() {
      for (final p in fetched) {
        _profileCache[p.uid] = p;
      }
    });
  }

  Future<void> _runPairAction(
    String key,
    Future<void> Function() action, {
    String? successMsg,
  }) async {
    if (_busyPairs.contains(key)) return;
    setState(() => _busyPairs.add(key));
    try {
      await action();
      if (mounted && successMsg != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(successMsg)),
        );
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.isMyanmar
                  ? 'လုပ်ဆောင်၍ မရပါ။ ပြန်ကြိုးစားပါ။'
                  : 'Action failed. Please try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busyPairs.remove(key));
      }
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
        height: MediaQuery.sizeOf(context).height * 0.78,
        child: StreamBuilder<List<FriendRelation>>(
          stream: PaliChatService.watchMyFriendRelations(),
          builder: (context, snap) {
            final relations = snap.data ?? const <FriendRelation>[];
            final friends = relations
                .where((r) => r.isAccepted)
                .toList(growable: false);
            final incoming = relations
                .where((r) => r.isIncomingFor(myUid))
                .toList(growable: false);
            final outgoing = relations
                .where((r) => r.isOutgoingFor(myUid))
                .toList(growable: false);

            final relByOther = <String, FriendRelation>{
              for (final r in relations) r.otherUid(myUid): r,
            };

            final neededUids = relations
                .map((r) => r.otherUid(myUid))
                .where((id) => !_profileCache.containsKey(id))
                .toList();
            if (neededUids.isNotEmpty) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _ensureProfiles(neededUids);
              });
            }

            final filteredPeople = _allPeople
                .where((u) => u.uid != myUid)
                .where((u) {
                  if (_searchQuery.isEmpty) return true;
                  return u.displayName.toLowerCase().contains(_searchQuery) ||
                      widget
                          .formatName(u.displayName)
                          .toLowerCase()
                          .contains(_searchQuery);
                })
                .toList(growable: false);

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 2, 16, 6),
                  child: Row(
                    children: [
                      Icon(Icons.group_rounded, color: colors.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isMm ? 'သူငယ်ချင်းများ' : 'Friends',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                TabBar(
                  controller: _tabController,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                  labelStyle: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                  tabs: [
                    Tab(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(isMm ? 'သူငယ်ချင်း' : 'Friends'),
                            const SizedBox(width: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: friends.isNotEmpty
                                    ? colors.primaryContainer
                                    : colors.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${friends.length}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: friends.isNotEmpty
                                      ? colors.onPrimaryContainer
                                      : colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Tab(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(isMm ? 'တောင်းဆို' : 'Requests'),
                            const SizedBox(width: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: incoming.isNotEmpty
                                    ? colors.error
                                    : colors.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${incoming.length}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: incoming.isNotEmpty
                                      ? colors.onError
                                      : colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Tab(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(isMm ? 'ရှာဖွေရန်' : 'Find'),
                      ),
                    ),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      // 1. Accepted Mutual Friends
                      friends.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  isMm
                                      ? 'သူငယ်ချင်း မရှိသေးပါ။ “ရှာဖွေရန်” မှ မိတ်ဆွေများကို Add လုပ်နိုင်ပါသည်။'
                                      : 'No friends yet. Open "Find" to send friend requests.',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              itemCount: friends.length,
                              separatorBuilder: (_, _) =>
                                  const Divider(height: 1, indent: 68),
                              itemBuilder: (_, i) {
                                final rel = friends[i];
                                final uid = rel.otherUid(myUid);
                                final p = _profileCache[uid];
                                final rawName =
                                    p?.displayName ?? 'Pāḷi Learner';
                                final shownName = widget.formatName(rawName);
                                final busy = _busyPairs.contains(rel.pairId);
                                return ListTile(
                                  leading: PaliLiveAvatar(
                                    uid: uid,
                                    name: shownName,
                                    initialPhotoUrl: p?.avatarPhotoUrl,
                                    avatarIcon: p?.avatarIcon,
                                    avatarColor: p?.avatarColor,
                                    isOnline: p?.isActivelyOnline ?? false,
                                    showOnlineRing: true,
                                    radius: 21,
                                  ),
                                  title: PaliLiveNameText(
                                    uid: uid,
                                    fallback: rawName,
                                    formatName: widget.formatName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    p != null
                                        ? PaliChatService.formatLastSeen(
                                            p.lastSeen,
                                            p.isOnline,
                                            isMm,
                                          )
                                        : (isMm ? 'သူငယ်ချင်း' : 'Friend'),
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: (p?.isActivelyOnline ?? false)
                                          ? Colors.green.shade700
                                          : colors.onSurfaceVariant,
                                    ),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: isMm
                                            ? 'သီးသန့်စာပို့ရန်'
                                            : 'Message',
                                        icon: const Icon(
                                          Icons.chat_bubble_outline_rounded,
                                          size: 20,
                                        ),
                                        onPressed: () {
                                          Navigator.pop(context);
                                          widget.onStartDm(uid, rawName);
                                        },
                                      ),
                                      TextButton(
                                        onPressed: busy
                                            ? null
                                            : () async {
                                                final ok =
                                                    await showDialog<bool>(
                                                      context: context,
                                                      builder: (dCtx) =>
                                                          AlertDialog(
                                                            title: Text(
                                                              isMm
                                                                  ? 'သူငယ်ချင်းစာရင်းမှ ဖြုတ်မလား?'
                                                                  : 'Unfriend?',
                                                            ),
                                                            content: Text(
                                                              isMm
                                                                  ? '$shownName ကို သူငယ်ချင်းစာရင်းမှ ဖြုတ်ချင်ပါသလား?'
                                                                  : 'Remove $shownName from your friends list?',
                                                            ),
                                                            actions: [
                                                              TextButton(
                                                                onPressed: () =>
                                                                    Navigator.pop(
                                                                      dCtx,
                                                                      false,
                                                                    ),
                                                                child: Text(
                                                                  isMm
                                                                      ? 'မလုပ်တော့ပါ'
                                                                      : 'Cancel',
                                                                ),
                                                              ),
                                                              FilledButton(
                                                                onPressed: () =>
                                                                    Navigator.pop(
                                                                      dCtx,
                                                                      true,
                                                                    ),
                                                                child: Text(
                                                                  isMm
                                                                      ? 'ဖြုတ်မည်'
                                                                      : 'Unfriend',
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                    );
                                                if (ok == true) {
                                                  await _runPairAction(
                                                    rel.pairId,
                                                    () => PaliChatService
                                                        .removeFriendOrRequest(
                                                          rel.pairId,
                                                        ),
                                                    successMsg: isMm
                                                        ? 'သူငယ်ချင်းစာရင်းမှ ဖြုတ်ပြီးပါပြီ။'
                                                        : 'Removed from friends.',
                                                  );
                                                }
                                              },
                                        child: Text(
                                          isMm ? 'ဖြုတ်ရန်' : 'Unfriend',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: colors.error,
                                          ),
                                        ),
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

                      // 2. Incoming & Outgoing Friend Requests
                      incoming.isEmpty && outgoing.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  isMm
                                      ? 'သူငယ်ချင်း တောင်းဆိုမှု မရှိပါ။'
                                      : 'No pending friend requests.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            )
                          : ListView(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              children: [
                                if (incoming.isNotEmpty) ...[
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      4,
                                      16,
                                      6,
                                    ),
                                    child: Text(
                                      isMm
                                          ? 'လက်ခံရန် တောင်းဆိုမှုများ (${incoming.length})'
                                          : 'Incoming (${incoming.length})',
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                            color: colors.primary,
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                  ),
                                  for (final rel in incoming) ...[
                                    Builder(
                                      builder: (_) {
                                        final uid = rel.otherUid(myUid);
                                        final p = _profileCache[uid];
                                        final rawName =
                                            p?.displayName ?? 'Pāḷi Learner';
                                        final busy = _busyPairs.contains(
                                          rel.pairId,
                                        );
                                        return ListTile(
                                          leading: PaliLiveAvatar(
                                            uid: uid,
                                            name: widget.formatName(rawName),
                                            initialPhotoUrl: p?.avatarPhotoUrl,
                                            radius: 21,
                                          ),
                                          title: PaliLiveNameText(
                                            uid: uid,
                                            fallback: rawName,
                                            formatName: widget.formatName,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          trailing: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              FilledButton(
                                                onPressed: busy
                                                    ? null
                                                    : () => _runPairAction(
                                                        rel.pairId,
                                                        () => PaliChatService
                                                            .acceptFriendRequest(
                                                              rel.pairId,
                                                            ),
                                                        successMsg: isMm
                                                            ? 'သူငယ်ချင်းအဖြစ် လက်ခံပြီးပါပြီ။'
                                                            : 'Friend request accepted!',
                                                      ),
                                                style: FilledButton.styleFrom(
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                      ),
                                                ),
                                                child: Text(
                                                  isMm ? 'လက်ခံ' : 'Accept',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              OutlinedButton(
                                                onPressed: busy
                                                    ? null
                                                    : () => _runPairAction(
                                                        rel.pairId,
                                                        () => PaliChatService
                                                            .removeFriendOrRequest(
                                                              rel.pairId,
                                                            ),
                                                      ),
                                                style: OutlinedButton.styleFrom(
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                      ),
                                                ),
                                                child: Text(
                                                  isMm ? 'ငြင်း' : 'Decline',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          onTap: () {
                                            Navigator.pop(context);
                                            widget.onOpenProfile(
                                              uid,
                                              rawName,
                                              p,
                                            );
                                          },
                                        );
                                      },
                                    ),
                                  ],
                                ],
                                if (outgoing.isNotEmpty) ...[
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      12,
                                      16,
                                      6,
                                    ),
                                    child: Text(
                                      isMm
                                          ? 'ပို့ထားသော တောင်းဆိုမှုများ (${outgoing.length})'
                                          : 'Sent (${outgoing.length})',
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                            color: colors.onSurfaceVariant,
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                  ),
                                  for (final rel in outgoing) ...[
                                    Builder(
                                      builder: (_) {
                                        final uid = rel.otherUid(myUid);
                                        final p = _profileCache[uid];
                                        final rawName =
                                            p?.displayName ?? 'Pāḷi Learner';
                                        final busy = _busyPairs.contains(
                                          rel.pairId,
                                        );
                                        return ListTile(
                                          leading: PaliLiveAvatar(
                                            uid: uid,
                                            name: widget.formatName(rawName),
                                            initialPhotoUrl: p?.avatarPhotoUrl,
                                            radius: 21,
                                          ),
                                          title: PaliLiveNameText(
                                            uid: uid,
                                            fallback: rawName,
                                            formatName: widget.formatName,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          trailing: TextButton(
                                            onPressed: busy
                                                ? null
                                                : () => _runPairAction(
                                                    rel.pairId,
                                                    () => PaliChatService
                                                        .removeFriendOrRequest(
                                                          rel.pairId,
                                                        ),
                                                  ),
                                            child: Text(
                                              isMm ? 'ပယ်ဖျက်' : 'Cancel',
                                              style: const TextStyle(
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                          onTap: () {
                                            Navigator.pop(context);
                                            widget.onOpenProfile(
                                              uid,
                                              rawName,
                                              p,
                                            );
                                          },
                                        );
                                      },
                                    ),
                                  ],
                                ],
                              ],
                            ),

                      // 3. Find Learners / Add Friend
                      Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                            child: TextField(
                              controller: _searchCtrl,
                              onChanged: (v) => setState(
                                () => _searchQuery = v.trim().toLowerCase(),
                              ),
                              decoration: InputDecoration(
                                isDense: true,
                                prefixIcon: const Icon(
                                  Icons.search_rounded,
                                  size: 20,
                                ),
                                hintText: isMm
                                    ? 'ပါဠိနာမည်ဖြင့် ရှာဖွေရန်...'
                                    : 'Search learners...',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: _loadingPeople
                                ? const Center(
                                    child: CircularProgressIndicator(),
                                  )
                                : ListView.separated(
                                    itemCount: filteredPeople.length,
                                    separatorBuilder: (_, _) =>
                                        const Divider(height: 1, indent: 68),
                                    itemBuilder: (_, i) {
                                      final u = filteredPeople[i];
                                      final rel = relByOther[u.uid];
                                      final busy = _busyPairs.contains(
                                        rel?.pairId ?? u.uid,
                                      );
                                      final shown = widget.formatName(
                                        u.displayName,
                                      );
                                      return ListTile(
                                        leading: PaliLiveAvatar(
                                          uid: u.uid,
                                          name: shown,
                                          initialPhotoUrl: u.avatarPhotoUrl,
                                          avatarIcon: u.avatarIcon,
                                          avatarColor: u.avatarColor,
                                          isOnline: u.isActivelyOnline,
                                          showOnlineRing: true,
                                          radius: 21,
                                        ),
                                        title: Text(
                                          shown,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        subtitle: Text(
                                          paliRankMeta(u.paliLevel).label(isMm),
                                          style: theme.textTheme.labelSmall,
                                        ),
                                        trailing: rel == null
                                            ? FilledButton.tonal(
                                                onPressed: busy
                                                    ? null
                                                    : () => _runPairAction(
                                                        u.uid,
                                                        () => PaliChatService
                                                            .sendFriendRequest(
                                                              u.uid,
                                                            ),
                                                        successMsg: isMm
                                                            ? 'သူငယ်ချင်း တောင်းဆိုမှု ပို့ပြီးပါပြီ။'
                                                            : 'Friend request sent!',
                                                      ),
                                                style: FilledButton.styleFrom(
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                      ),
                                                ),
                                                child: Text(
                                                  isMm ? '+ Add' : '+ Add',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              )
                                            : rel.isAccepted
                                            ? Chip(
                                                visualDensity:
                                                    VisualDensity.compact,
                                                label: Text(
                                                  isMm ? 'သူငယ်ချင်း' : 'Friends',
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                  ),
                                                ),
                                              )
                                            : rel.isIncomingFor(myUid)
                                            ? FilledButton(
                                                onPressed: busy
                                                    ? null
                                                    : () => _runPairAction(
                                                        rel.pairId,
                                                        () => PaliChatService
                                                            .acceptFriendRequest(
                                                              rel.pairId,
                                                            ),
                                                      ),
                                                style: FilledButton.styleFrom(
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                ),
                                                child: Text(
                                                  isMm ? 'လက်ခံ' : 'Accept',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              )
                                            : TextButton(
                                                onPressed: busy
                                                    ? null
                                                    : () => _runPairAction(
                                                        rel.pairId,
                                                        () => PaliChatService
                                                            .removeFriendOrRequest(
                                                              rel.pairId,
                                                            ),
                                                      ),
                                                child: Text(
                                                  isMm ? 'ပို့ပြီး' : 'Sent',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ),
                                        onTap: () {
                                          Navigator.pop(context);
                                          widget.onOpenProfile(
                                            u.uid,
                                            u.displayName,
                                            u,
                                          );
                                        },
                                      );
                                    },
                                  ),
                          ),
                        ],
                      ),
                    ],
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
