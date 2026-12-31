import 'dart:async';

import 'package:flutter/material.dart';

import '../services/feedback_service.dart';
import '../services/notification_service.dart';
import '../services/pali_chat_service.dart';
import '../widgets/announcement_body_text.dart';
import '../widgets/pali_image_attachment.dart';
import '../widgets/pali_moments_view.dart';

class PaliAdminConsoleScreen extends StatefulWidget {
  final bool isMyanmar;
  final bool isSuperAdmin;
  final int initialTabIndex;

  const PaliAdminConsoleScreen({
    super.key,
    required this.isMyanmar,
    required this.isSuperAdmin,
    this.initialTabIndex = 0,
  });

  @override
  State<PaliAdminConsoleScreen> createState() => _PaliAdminConsoleScreenState();
}

class _PaliAdminConsoleScreenState extends State<PaliAdminConsoleScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  String _feedbackFilter = 'all'; // 'all' | 'new' | 'reviewed' | 'resolved'

  // Users search state
  final TextEditingController _userSearchCtrl = TextEditingController();
  List<PublicUserProfile> _userResults = const [];
  bool _searchingUsers = false;

  // Room settings state
  final TextEditingController _noticeCtrl = TextEditingController();
  bool _roomLocked = false;
  int _slowModeSeconds = 0;
  bool _roomSettingsLoaded = false;
  bool _savingRoomSettings = false;

  // Super Admin announcement composer state
  final TextEditingController _annTitleMmCtrl = TextEditingController();
  final TextEditingController _annTitleEnCtrl = TextEditingController();
  final TextEditingController _annBodyMmCtrl = TextEditingController();
  final TextEditingController _annBodyEnCtrl = TextEditingController();
  bool _annSendPush = true;
  bool _annPublishing = false;

  @override
  void initState() {
    super.initState();
    final tabCount = widget.isSuperAdmin ? 6 : 3;
    _tabController = TabController(
      length: tabCount,
      initialIndex: widget.initialTabIndex.clamp(0, tabCount - 1),
      vsync: this,
    );
    unawaited(_searchUsers(''));
  }

  @override
  void dispose() {
    _tabController.dispose();
    _userSearchCtrl.dispose();
    _noticeCtrl.dispose();
    _annTitleMmCtrl.dispose();
    _annTitleEnCtrl.dispose();
    _annBodyMmCtrl.dispose();
    _annBodyEnCtrl.dispose();
    super.dispose();
  }

  Future<void> _searchUsers(String query) async {
    setState(() => _searchingUsers = true);
    try {
      final list = await PaliChatService.searchPublicProfiles(query);
      if (!mounted) return;
      setState(() {
        _userResults = list;
        _searchingUsers = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _searchingUsers = false);
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.admin_panel_settings_rounded, size: 22),
            const SizedBox(width: 8),
            Text(
              widget.isSuperAdmin
                  ? (isMm ? 'Super Admin ထိန်းချုပ်ခန်း' : 'Super Admin Console')
                  : (isMm ? 'Admin ထိန်းချုပ်ခန်း' : 'Admin Console'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: [
            Tab(
              icon: const Icon(Icons.flag_outlined, size: 18),
              text: isMm ? 'တိုင်ကြားချက်' : 'Reports',
            ),
            Tab(
              icon: const Icon(Icons.people_outline_rounded, size: 18),
              text: isMm ? 'အသုံးပြုသူများ' : 'Users',
            ),
            Tab(
              icon: const Icon(Icons.campaign_outlined, size: 18),
              text: isMm ? 'အခန်းထိန်းချုပ်' : 'Room',
            ),
            if (widget.isSuperAdmin)
              Tab(
                icon: const Icon(Icons.shield_outlined, size: 18),
                text: isMm ? 'Admin & မှတ်တမ်း' : 'Admins & Logs',
              ),
            if (widget.isSuperAdmin)
              Tab(
                icon: const Icon(Icons.bug_report_rounded, size: 18),
                text: isMm ? 'အကြံပြုချက်များ' : 'Feedback',
              ),
            if (widget.isSuperAdmin)
              Tab(
                icon: const Icon(Icons.notifications_active_outlined, size: 18),
                text: isMm ? 'အသိပေးစာ' : 'Notices',
              ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildReportsTab(isMm),
          _buildUsersTab(isMm),
          _buildRoomControlTab(isMm),
          if (widget.isSuperAdmin) _buildSuperAdminTab(isMm),
          if (widget.isSuperAdmin) _buildFeedbackTab(isMm),
          if (widget.isSuperAdmin) _buildAnnouncementsTab(isMm),
        ],
      ),
    );
  }

  // ── TAB 1: Reports Inbox ──────────────────────────────────────────────────
  Widget _buildReportsTab(bool isMm) {
    final cs = Theme.of(context).colorScheme;
    return StreamBuilder<List<ChatReportItem>>(
      stream: PaliChatService.watchReports(),
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                isMm
                    ? 'တိုင်ကြားချက်များကို ရယူ၍ မရပါ။ ပြန်ကြိုးစားပါ။'
                    : 'Could not load reports. Please retry.',
                textAlign: TextAlign.center,
                style: TextStyle(color: cs.error),
              ),
            ),
          );
        }
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final reports = snap.data ?? const <ChatReportItem>[];
        if (reports.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.verified_rounded,
                  size: 48,
                  color: cs.primary.withValues(alpha: 0.6),
                ),
                const SizedBox(height: 10),
                Text(
                  isMm
                      ? 'တိုင်ကြားထားသော စာမရှိပါ။'
                      : 'No pending reports.',
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(14),
          itemCount: reports.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final r = reports[i];
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.report_rounded, color: cs.error, size: 18),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            r.reason,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        Text(
                          r.roomId,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(r.messageText),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (r.roomId != 'direct_message' &&
                            r.roomId != 'private_room' &&
                            r.roomId != 'ai_checker')
                          FilledButton.tonalIcon(
                            onPressed: () async {
                              try {
                                if (r.roomId == 'pali_posts') {
                                  await PaliChatService.deleteMoment(
                                    r.messageId,
                                  );
                                } else if (r.roomId == 'pali_moment_comment') {
                                  final parts = r.messageId.split('/');
                                  if (parts.length == 2) {
                                    await PaliChatService.deleteMomentComment(
                                      momentId: parts[0],
                                      commentId: parts[1],
                                    );
                                  }
                                } else {
                                  await PaliChatService.deleteMessage(
                                    roomId: r.roomId,
                                    messageId: r.messageId,
                                    scope: ChatScope.publicRoom,
                                  );
                                }
                                await PaliChatService.logAdminAction(
                                  action: r.roomId == 'pali_posts'
                                      ? 'delete_reported_post'
                                      : r.roomId == 'pali_moment_comment'
                                      ? 'delete_reported_comment'
                                      : 'delete_reported_message',
                                  targetUid: r.reportedUid,
                                  targetName: r.reportedUid,
                                  details: r.messageText,
                                );
                                await PaliChatService.dismissReport(r.id);
                                _snack(
                                  isMm
                                      ? 'စာကို ဖျက်ပြီးပါပြီ။'
                                      : 'Message deleted.',
                                );
                              } on Object catch (e) {
                                _snack(
                                  isMm
                                      ? 'လုပ်ဆောင်၍ မရပါ: $e'
                                      : 'Action failed: $e',
                                );
                              }
                            },
                            icon: const Icon(Icons.delete_outline, size: 16),
                            label: Text(
                              isMm
                                  ? (r.roomId == 'pali_posts'
                                        ? 'ပို့စ်ဖျက်မည်'
                                        : 'စာဖျက်မည်')
                                  : (r.roomId == 'pali_posts'
                                        ? 'Delete Post'
                                        : 'Delete Msg'),
                            ),
                          ),
                        if (r.reportedUid != 'ai_system') ...[
                          OutlinedButton.icon(
                            onPressed: () async {
                              try {
                                await PaliChatService.sanctionUser(
                                  targetUid: r.reportedUid,
                                  targetName: r.reportedUid,
                                  status: 'muted',
                                  reason: r.reason,
                                  duration: const Duration(hours: 24),
                                );
                                await PaliChatService.dismissReport(r.id);
                                _snack(
                                  isMm
                                      ? '၂၄ နာရီ Mute ပြီးပါပြီ။'
                                      : 'Muted for 24h.',
                                );
                              } on Object catch (e) {
                                _snack(
                                  isMm
                                      ? 'လုပ်ဆောင်၍ မရပါ: $e'
                                      : 'Action failed: $e',
                                );
                              }
                            },
                            icon: const Icon(Icons.volume_off_rounded, size: 16),
                            label: Text(isMm ? '24h Mute' : 'Mute 24h'),
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: cs.error,
                            ),
                            onPressed: () async {
                              try {
                                await PaliChatService.sanctionUser(
                                  targetUid: r.reportedUid,
                                  targetName: r.reportedUid,
                                  status: 'banned',
                                  reason: r.reason,
                                );
                                await PaliChatService.dismissReport(r.id);
                                _snack(
                                  isMm
                                      ? 'အသုံးပြုသူကို Ban ပြီးပါပြီ။'
                                      : 'User banned.',
                                );
                              } on Object catch (e) {
                                _snack(
                                  isMm
                                      ? 'လုပ်ဆောင်၍ မရပါ: $e'
                                      : 'Action failed: $e',
                                );
                              }
                            },
                            icon: const Icon(Icons.block_rounded, size: 16),
                            label: Text(isMm ? 'Ban မည်' : 'Ban'),
                          ),
                        ],
                        TextButton(
                          onPressed: () async {
                            try {
                              await PaliChatService.dismissReport(r.id);
                            } on Object catch (e) {
                              _snack(
                                isMm
                                    ? 'ပယ်ဖျက်၍ မရပါ: $e'
                                    : 'Dismiss failed: $e',
                              );
                            }
                          },
                          child: Text(isMm ? 'ပယ်ဖျက်' : 'Dismiss'),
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
  }

  // ── TAB 2: Users & Sanctions ──────────────────────────────────────────────
  Widget _buildUsersTab(bool isMm) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        // Active Sanctions & Archived Deleted Accounts sections
        StreamBuilder<List<ChatSanction>>(
          stream: PaliChatService.watchAllSanctions(),
          builder: (context, snap) {
            if (snap.hasError) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  isMm
                      ? 'ပိတ်ပင်/Mute စာရင်းကို ရယူ၍ မရပါ။'
                      : 'Could not load sanctions.',
                  style: TextStyle(color: cs.error),
                ),
              );
            }
            if (snap.connectionState == ConnectionState.waiting &&
                !snap.hasData) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final all = snap.data ?? const <ChatSanction>[];
            final activeSanctions = all
                .where(
                  (s) => s.isActive && s.status != 'deleted_permanent',
                )
                .toList();
            final archivedSanctions = all
                .where(
                  (s) => !s.isActive || s.status == 'deleted_permanent',
                )
                .toList();
            if (activeSanctions.isEmpty && archivedSanctions.isEmpty) {
              return const SizedBox.shrink();
            }
            return Column(
              children: [
                if (activeSanctions.isNotEmpty)
                  Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isMm
                                ? 'လက်ရှိ ပိတ်ပင် / Mute ထားသူများ (${activeSanctions.length})'
                                : 'Active Bans & Mutes (${activeSanctions.length})',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 8),
                          for (final s in activeSanctions)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                s.status == 'banned'
                                    ? Icons.block_rounded
                                    : Icons.volume_off_rounded,
                                color: cs.error,
                              ),
                              title: Text(
                                s.targetName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                '${s.status.toUpperCase()} • ${s.reason}',
                              ),
                              trailing: TextButton(
                                onPressed: () async {
                                  await PaliChatService.removeSanction(
                                    s.targetUid,
                                    s.targetName,
                                  );
                                  _snack(
                                    isMm
                                        ? 'ပြန်ဖွင့်ပေးပြီးပါပြီ။'
                                        : 'Sanction removed.',
                                  );
                                },
                                child: Text(isMm ? 'ပြန်ဖွင့်' : 'Unban'),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                if (archivedSanctions.isNotEmpty && widget.isSuperAdmin)
                  Card(
                    margin: const EdgeInsets.only(bottom: 14),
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
                                      ? 'ဖျက်ပြီးအကောင့် / သက်တမ်းကုန် မှတ်တမ်း (${archivedSanctions.length})'
                                      : 'Deleted / Expired Records (${archivedSanctions.length})',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: cs.error,
                                  visualDensity: VisualDensity.compact,
                                ),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 16,
                                ),
                                onPressed: () async {
                                  final ok = await showDialog<bool>(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      title: Text(
                                        isMm
                                            ? 'မှတ်တမ်းအားလုံး ရှင်းမလား?'
                                            : 'Clear archived records?',
                                      ),
                                      content: Text(
                                        isMm
                                            ? 'ဖျက်ပြီးသား အကောင့်ဟောင်းနှင့် သက်တမ်းကုန် Mute မှတ်တမ်း ${archivedSanctions.length} ခုကို ရှင်းလင်းပါမည်။ လက်ရှိ Active Ban/Mute များကို မထိခိုက်ပါ။'
                                            : 'This removes ${archivedSanctions.length} deleted/expired records. Active bans and mutes are untouched.',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(ctx, false),
                                          child: Text(
                                            isMm ? 'မလုပ်တော့ပါ' : 'Cancel',
                                          ),
                                        ),
                                        FilledButton(
                                          style: FilledButton.styleFrom(
                                            backgroundColor: cs.error,
                                          ),
                                          onPressed: () =>
                                              Navigator.pop(ctx, true),
                                          child: Text(
                                            isMm ? 'ရှင်းမည်' : 'Clear',
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (ok != true) return;
                                  final n =
                                      await PaliChatService.clearArchivedSanctions(
                                        archivedSanctions,
                                      );
                                  _snack(
                                    isMm
                                        ? 'မှတ်တမ်း $n ခု ရှင်းလင်းပြီးပါပြီ။'
                                        : 'Cleared $n archived records.',
                                  );
                                },
                                label: Text(
                                  isMm ? 'အားလုံးရှင်း' : 'Clear all',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          for (final s in archivedSanctions)
                            ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                Icons.delete_outline_rounded,
                                size: 20,
                                color: cs.onSurfaceVariant,
                              ),
                              title: Text(
                                s.targetName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                '${s.status.toUpperCase()} • ${s.reason}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: IconButton(
                                tooltip: isMm ? 'ဖျက်ရန်' : 'Delete record',
                                icon: Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: cs.error,
                                ),
                                onPressed: () async {
                                  await PaliChatService.clearArchivedSanctions(
                                    [s],
                                  );
                                  _snack(
                                    isMm
                                        ? 'မှတ်တမ်း ဖျက်ပြီးပါပြီ။'
                                        : 'Record deleted.',
                                  );
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),

        // User search field
        TextField(
          controller: _userSearchCtrl,
          decoration: InputDecoration(
            hintText: isMm ? 'အသုံးပြုသူ အမည်ဖြင့် ရှာရန်...' : 'Search users by name...',
            prefixIcon: const Icon(Icons.search_rounded),
            isDense: true,
          ),
          onChanged: (q) => unawaited(_searchUsers(q)),
        ),
        const SizedBox(height: 12),

        if (_searchingUsers)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else
          for (final u in _userResults)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: buildPaliAvatar(
                  context: context,
                  name: u.displayName.trim(),
                  avatarIcon: u.avatarIcon,
                  avatarColor: u.avatarColor,
                  avatarPhotoUrl: u.avatarPhotoUrl,
                  radius: 20,
                ),
                title: Row(
                  children: [
                    Flexible(
                      child: Text(
                        u.displayName.trim(),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (u.isTeacher) ...[
                      const SizedBox(width: 4),
                      Icon(Icons.verified_rounded, size: 16, color: cs.primary),
                    ],
                  ],
                ),
                subtitle: Text(
                  '${paliRankMeta(u.paliLevel).label(isMm)} • ${u.xp} XP',
                ),
                trailing: PopupMenuButton<String>(
                  onSelected: (action) async {
                    switch (action) {
                      case 'mute_24h':
                        await PaliChatService.sanctionUser(
                          targetUid: u.uid,
                          targetName: u.displayName,
                          status: 'muted',
                          reason: 'Admin muted (24h)',
                          duration: const Duration(hours: 24),
                        );
                        _snack(isMm ? '၂၄ နာရီ Mute ပြီးပါပြီ။' : 'Muted 24h.');
                      case 'mute_7d':
                        await PaliChatService.sanctionUser(
                          targetUid: u.uid,
                          targetName: u.displayName,
                          status: 'muted',
                          reason: 'Admin muted (7d)',
                          duration: const Duration(days: 7),
                        );
                        _snack(isMm ? '၇ ရက် Mute ပြီးပါပြီ။' : 'Muted 7 days.');
                      case 'ban':
                        await PaliChatService.sanctionUser(
                          targetUid: u.uid,
                          targetName: u.displayName,
                          status: 'banned',
                          reason: 'Admin banned',
                        );
                        _snack(isMm ? 'Ban ပြီးပါပြီ။' : 'User banned.');
                      case 'toggle_teacher':
                        await PaliChatService.setTeacherBadge(
                          targetUid: u.uid,
                          displayName: u.displayName,
                          isTeacher: !u.isTeacher,
                        );
                        await _searchUsers(_userSearchCtrl.text);
                        _snack(
                          !u.isTeacher
                              ? (isMm ? 'ဆရာတံဆိပ် ပေးပြီးပါပြီ။' : 'Teacher badge granted.')
                              : (isMm ? 'ဆရာတံဆိပ် ရုပ်သိမ်းပြီးပါပြီ။' : 'Teacher badge removed.'),
                        );
                      case 'grant_admin':
                        await PaliChatService.grantAdmin(
                          targetUid: u.uid,
                          displayName: u.displayName,
                        );
                        _snack(isMm ? 'Admin ခန့်အပ်ပြီးပါပြီ။' : 'Admin role granted.');
                      case 'override_level':
                        await _showLevelOverrideDialog(u, isMm);
                      case 'purge_messages':
                        await _confirmPurgeUserMessages(u, isMm);
                      case 'delete_account':
                        await _confirmPermanentDeleteAccount(u, isMm);
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'mute_24h',
                      child: Text(isMm ? '၂၄ နာရီ Mute မည်' : 'Mute 24 hours'),
                    ),
                    PopupMenuItem(
                      value: 'mute_7d',
                      child: Text(isMm ? '၇ ရက် Mute မည်' : 'Mute 7 days'),
                    ),
                    PopupMenuItem(
                      value: 'ban',
                      child: Text(
                        isMm ? 'Ban မည်' : 'Ban permanently',
                        style: TextStyle(color: cs.error),
                      ),
                    ),
                    if (widget.isSuperAdmin) ...[
                      const PopupMenuDivider(),
                      PopupMenuItem(
                        value: 'toggle_teacher',
                        child: Text(
                          u.isTeacher
                              ? (isMm ? 'ဆရာတံဆိပ် ရုပ်သိမ်းမည်' : 'Remove Teacher Badge')
                              : (isMm ? '✓ ဆရာတံဆိပ် ပေးမည်' : 'Grant ✓ Teacher Badge'),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'override_level',
                        child: Text(
                          isMm ? '🎓 ပါဠိအဆင့် ပြောင်းမည်' : '🎓 Override Pāḷi Level',
                        ),
                      ),
                      PopupMenuItem(
                        value: 'grant_admin',
                        child: Text(
                          isMm ? '🛡️ Admin ခန့်အပ်မည်' : 'Grant 🛡️ Admin',
                        ),
                      ),
                      const PopupMenuDivider(),
                      PopupMenuItem(
                        value: 'purge_messages',
                        child: Text(
                          isMm
                              ? '🧹 ဤသူ၏ စာအားလုံးဖျက်မည်'
                              : '🧹 Purge All User Messages',
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete_account',
                        child: Text(
                          isMm
                              ? '🗑️ အကောင့်အပြီးဖျက်မည်'
                              : '🗑️ Permanently Delete Account',
                          style: TextStyle(
                            color: cs.error,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
      ],
    );
  }

  // ── TAB 3: Room Settings & Pinned Notice ──────────────────────────────────
  Widget _buildRoomControlTab(bool isMm) {
    return StreamBuilder<ChatRoomSettings>(
      stream: PaliChatService.watchRoomSettings('general'),
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                isMm
                    ? 'အခန်းဆက်တင်ကို ရယူ၍ မရပါ။'
                    : 'Could not load room settings.',
              ),
            ),
          );
        }
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final settings = snap.data;
        if (settings != null && !_roomSettingsLoaded) {
          _roomSettingsLoaded = true;
          _noticeCtrl.text = settings.pinnedNotice;
          _roomLocked = settings.isLocked;
          _slowModeSeconds = settings.slowModeSeconds;
        }
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      isMm
                          ? '📌 အများသုံးအခန်း ကြေညာချက် (Pinned Notice)'
                          : '📌 Public Lounge Pinned Notice',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _noticeCtrl,
                      maxLength: 400,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: isMm
                            ? 'စကားပြောခန်း အပေါ်ဆုံးတွင် ပြသမည့် စည်းကမ်းချက် / ကြေညာချက် ရေးပါ (ဗလာထားလျှင် ဖျောက်ပေးမည်)'
                            : 'Announcement shown at the top of Public Chat (leave blank to hide)',
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _roomLocked,
                      onChanged: (v) => setState(() => _roomLocked = v),
                      title: Text(
                        isMm
                            ? '🔒 စကားပြောခန်း ယာယီပိတ်မည် (Room Lock)'
                            : '🔒 Lock Public Room (Maintenance)',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        isMm
                            ? 'ဖွင့်ထားပါက Admin များမှအပ အခြားသူများ စာပို့၍ မရပါ။'
                            : 'Only Admins can send messages while locked.',
                      ),
                    ),
                    const Divider(height: 20),
                    Text(
                      isMm
                          ? '⏱️ Slow Mode (စာတစ်စောင်နှင့် တစ်စောင်ကြား ခြားချိန်)'
                          : '⏱️ Slow Mode Cooldown',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final sec in const [0, 5, 10, 30])
                          ChoiceChip(
                            label: Text(
                              sec == 0
                                  ? (isMm ? 'ပိတ်' : 'Off')
                                  : (isMm ? '$sec စက္ကန့်' : '${sec}s'),
                            ),
                            selected: _slowModeSeconds == sec,
                            onSelected: (_) =>
                                setState(() => _slowModeSeconds = sec),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _savingRoomSettings
                          ? null
                          : () async {
                              setState(() => _savingRoomSettings = true);
                              try {
                                await PaliChatService.updateRoomSettings(
                                  roomId: 'general',
                                  pinnedNotice: _noticeCtrl.text,
                                  isLocked: _roomLocked,
                                  slowModeSeconds: _slowModeSeconds,
                                );
                                _snack(
                                  isMm
                                      ? 'အခန်းဆက်တင် သိမ်းဆည်းပြီးပါပြီ။'
                                      : 'Room settings saved.',
                                );
                              } finally {
                                if (mounted) {
                                  setState(() => _savingRoomSettings = false);
                                }
                              }
                            },
                      icon: const Icon(Icons.save_rounded),
                      label: Text(isMm ? 'သိမ်းဆည်းမည်' : 'Save Room Settings'),
                    ),
                  ],
                ),
              ),
            ),
            if (widget.isSuperAdmin) ...[
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        isMm
                            ? '🧹 Super Admin အခန်းစာ ရှင်းလင်းခြင်း'
                            : '🧹 Super Admin Room Maintenance',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isMm
                            ? 'အများသုံး ပါဠိစကားပြောခန်းထဲရှိ စာများအားလုံးကို တစ်ခါတည်း ရှင်းလင်းဖျက်သိမ်းနိုင်ပါသည်။'
                            : 'Bulk-delete all messages in the Public Pāḷi Lounge.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Theme.of(context).colorScheme.error,
                          side: BorderSide(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                        onPressed: () => _confirmClearPublicRoom(isMm),
                        icon: const Icon(Icons.delete_sweep_rounded),
                        label: Text(
                          isMm
                              ? 'အများသုံးအခန်း စာအားလုံး ရှင်းလင်းမည်'
                              : 'Clear All Public Room Messages',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Future<void> _showLevelOverrideDialog(
    PublicUserProfile u,
    bool isMm,
  ) async {
    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(
          isMm
              ? '${u.displayName} ၏ ပါဠိအဆင့် သတ်မှတ်ရန်'
              : 'Set Pāḷi Level for ${u.displayName}',
        ),
        children: [
          for (final rank in kPaliRanks)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, rank.id),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(rank.icon, size: 18, color: Color(rank.colorValue)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isMm
                            ? 'အဆင့် ${rank.tier} — ${rank.titleMm}'
                            : 'Rank ${rank.tier} · ${rank.titleEn}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (rank.canPublishPosts)
                      Icon(
                        Icons.edit_note_rounded,
                        size: 16,
                        color: Color(rank.colorValue),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
    if (chosen == null) return;
    await PaliChatService.superAdminSetUserLevel(
      targetUid: u.uid,
      displayName: u.displayName,
      newLevel: chosen,
    );
    await _searchUsers(_userSearchCtrl.text);
    _snack(isMm ? 'ပါဠိအဆင့် ပြောင်းလဲပြီးပါပြီ။' : 'Pāḷi level updated.');
  }

  Future<void> _confirmPurgeUserMessages(
    PublicUserProfile u,
    bool isMm,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isMm ? 'စာအားလုံး ဖျက်မည်လား?' : 'Purge All Messages?'),
        content: Text(
          isMm
              ? '${u.displayName} ပို့ထားသော Public စာများနှင့် Moments အားလုံးကို အပြီးဖျက်ပစ်ပါမည်။'
              : 'This will permanently delete all public messages and moments posted by ${u.displayName}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(isMm ? 'မဖျက်ပါ' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isMm ? 'ဖျက်မည်' : 'Purge'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final count = await PaliChatService.purgeUserMessagesAndMoments(
      targetUid: u.uid,
      targetName: u.displayName,
    );
    _snack(
      isMm
          ? 'စာ / Moments စုစုပေါင်း $count ခု ဖျက်ပြီးပါပြီ။'
          : 'Purged $count message(s)/moment(s).',
    );
  }

  Future<void> _confirmPermanentDeleteAccount(
    PublicUserProfile u,
    bool isMm,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isMm ? '🗑️ အကောင့်အပြီးဖျက်မည်လား?' : '🗑️ Permanently Delete Account?',
        ),
        content: Text(
          isMm
              ? '${u.displayName} ၏ Profile၊ ပို့ထားသောစာများနှင့် Moments အားလုံးကို အပြီးဖျက်ပြီး အကောင့်ကို အမြဲတမ်း ပိတ်ပင်ပါမည်။ ပြန်ယူ၍ မရတော့ပါ။'
              : 'This will permanently delete ${u.displayName}\'s profile, all their messages & moments, and permanently terminate their chat access. This cannot be undone.',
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
            child: Text(isMm ? 'အပြီးဖျက်မည်' : 'Delete Forever'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await PaliChatService.superAdminDeleteUserAccount(
      targetUid: u.uid,
      targetName: u.displayName,
    );
    await _searchUsers(_userSearchCtrl.text);
    _snack(
      isMm
          ? '${u.displayName} ၏ အကောင့်နှင့် စာအားလုံးကို အပြီးဖျက်ပြီးပါပြီ။'
          : 'Permanently deleted ${u.displayName}\'s account & content.',
    );
  }

  Future<void> _confirmClearPublicRoom(bool isMm) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isMm ? 'အများသုံးအခန်း စာအားလုံး ဖျက်မည်လား?' : 'Clear Public Room?',
        ),
        content: Text(
          isMm
              ? 'အများသုံး ပါဠိစကားပြောခန်းထဲရှိ စာများအားလုံးကို ဖျက်ပစ်ပါမည်။ ပြန်ယူ၍ မရပါ။'
              : 'This will delete all messages in the Public Pāḷi Lounge. This cannot be undone.',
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
            child: Text(isMm ? 'အားလုံးဖျက်မည်' : 'Clear All'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final count = await PaliChatService.clearRoomMessages(roomId: 'general');
    _snack(
      isMm
          ? 'အများသုံးအခန်းမှ စာ $count စောင် ရှင်းလင်းပြီးပါပြီ။'
          : 'Cleared $count message(s) from Public Lounge.',
    );
  }

  // ── TAB 4: Super Admin — Admins List & Audit Logs ─────────────────────────
  Widget _buildSuperAdminTab(bool isMm) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.workspace_premium_rounded, color: cs.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Super Admin: ${PaliChatService.superAdminEmail}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontFamily: 'Inter',
                        ),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 20),
                Text(
                  isMm ? 'ခန့်အပ်ထားသော Admin များ' : 'Appointed Admins',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                StreamBuilder<List<AdminEntry>>(
                  stream: PaliChatService.watchAdmins(),
                  builder: (context, snap) {
                    if (snap.hasError) {
                      return Text(
                        isMm
                            ? 'Admin စာရင်းကို ရယူ၍ မရပါ။'
                            : 'Could not load admins.',
                        style: TextStyle(color: cs.error),
                      );
                    }
                    if (snap.connectionState == ConnectionState.waiting &&
                        !snap.hasData) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    final admins = snap.data ?? const <AdminEntry>[];
                    if (admins.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          isMm
                              ? 'Admin မခန့်အပ်ရသေးပါ။ Users Tab မှ ရွေးချယ်ခန့်အပ်နိုင်ပါသည်။'
                              : 'No admins appointed yet. Grant Admin from the Users tab.',
                          style: TextStyle(
                            color: cs.onSurfaceVariant,
                            fontSize: 13,
                          ),
                        ),
                      );
                    }
                    return Column(
                      children: [
                        for (final a in admins)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.shield_rounded),
                            title: Text(a.displayName),
                            subtitle: Text(a.uid),
                            trailing: TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: cs.error,
                              ),
                              onPressed: () async {
                                try {
                                  await PaliChatService.revokeAdmin(
                                    targetUid: a.uid,
                                    displayName: a.displayName,
                                  );
                                  _snack(
                                    isMm
                                        ? 'Admin ရုပ်သိမ်းပြီးပါပြီ။'
                                        : 'Admin revoked.',
                                  );
                                } on Object catch (e) {
                                  _snack(
                                    isMm
                                        ? 'ရုပ်သိမ်း၍ မရပါ: $e'
                                        : 'Revoke failed: $e',
                                  );
                                }
                              },
                              child: Text(isMm ? 'ရုပ်သိမ်း' : 'Revoke'),
                            ),
                          ),
                      ],
                    );
                  },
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
                  isMm ? '📋 Admin မှတ်တမ်းများ (Audit Logs)' : '📋 Admin Audit Logs',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                StreamBuilder<List<AdminLogEntry>>(
                  stream: PaliChatService.watchAdminLogs(),
                  builder: (context, snap) {
                    if (snap.hasError) {
                      return Text(
                        isMm
                            ? 'Admin မှတ်တမ်းကို ရယူ၍ မရပါ။'
                            : 'Could not load audit logs.',
                        style: TextStyle(color: cs.error),
                      );
                    }
                    if (snap.connectionState == ConnectionState.waiting &&
                        !snap.hasData) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    final logs = snap.data ?? const <AdminLogEntry>[];
                    if (logs.isEmpty) {
                      return Text(
                        isMm ? 'မှတ်တမ်းမရှိသေးပါ။' : 'No audit logs yet.',
                        style: TextStyle(color: cs.onSurfaceVariant),
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: cs.error,
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 16,
                            ),
                            onPressed: () async {
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: Text(
                                    isMm
                                        ? 'Admin မှတ်တမ်းအားလုံး ရှင်းမလား?'
                                        : 'Clear all audit logs?',
                                  ),
                                  content: Text(
                                    isMm
                                        ? 'Admin မှတ်တမ်းဟောင်းများအားလုံးကို အပြီးတိုင် ဖျက်သိမ်းပါမည်။'
                                        : 'This will permanently delete all audit log entries.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(ctx, false),
                                      child: Text(
                                        isMm ? 'မလုပ်တော့ပါ' : 'Cancel',
                                      ),
                                    ),
                                    FilledButton(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: cs.error,
                                      ),
                                      onPressed: () =>
                                          Navigator.pop(ctx, true),
                                      child: Text(isMm ? 'ရှင်းမည်' : 'Clear'),
                                    ),
                                  ],
                                ),
                              );
                              if (ok != true) return;
                              final n =
                                  await PaliChatService.clearAllAdminLogs();
                              _snack(
                                isMm
                                    ? 'Admin မှတ်တမ်း $n ခု ရှင်းလင်းပြီးပါပြီ။'
                                    : 'Cleared $n audit log entries.',
                              );
                            },
                            label: Text(
                              isMm ? 'မှတ်တမ်းအားလုံး ရှင်း' : 'Clear logs',
                            ),
                          ),
                        ),
                        for (final log in logs)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              '${log.byName} • ${log.action}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            subtitle: Text(
                              '${log.targetName}: ${log.details}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: IconButton(
                              tooltip: isMm ? 'ဖျက်ရန်' : 'Delete log',
                              icon: Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: cs.error,
                              ),
                              onPressed: () async {
                                await PaliChatService.deleteAdminLog(log.id);
                                _snack(
                                  isMm
                                      ? 'မှတ်တမ်း ဖျက်ပြီးပါပြီ။'
                                      : 'Log deleted.',
                                );
                              },
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ── TAB 5: User Feedback Inbox (Super Admin only) ─────────────────────────
  IconData _feedbackCategoryIcon(String category) => switch (category) {
    'bug' => Icons.bug_report_rounded,
    'pali_correction' => Icons.edit_note_rounded,
    'feature' => Icons.lightbulb_outline_rounded,
    _ => Icons.help_outline_rounded,
  };

  Color _feedbackCategoryColor(ColorScheme cs, String category) =>
      switch (category) {
        'bug' => cs.error,
        'pali_correction' => cs.tertiary,
        'feature' => cs.primary,
        _ => cs.secondary,
      };

  Color _feedbackStatusColor(ColorScheme cs, String status) => switch (status) {
    'resolved' => Colors.green,
    'reviewed' => cs.primary,
    _ => cs.error,
  };

  String _formatFeedbackTime(DateTime dt) {
    final l = dt.toLocal();
    final mo = l.month.toString().padLeft(2, '0');
    final d = l.day.toString().padLeft(2, '0');
    final h = l.hour.toString().padLeft(2, '0');
    final m = l.minute.toString().padLeft(2, '0');
    return '${l.year}-$mo-$d $h:$m';
  }

  Widget _buildFeedbackTab(bool isMm) {
    final cs = Theme.of(context).colorScheme;
    return StreamBuilder<List<UserFeedbackItem>>(
      stream: FeedbackService.watchFeedback(),
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                isMm
                    ? 'အကြံပြုချက်များကို ရယူ၍ မရပါ။ ပြန်ကြိုးစားပါ။'
                    : 'Could not load feedback. Please retry.',
                textAlign: TextAlign.center,
                style: TextStyle(color: cs.error),
              ),
            ),
          );
        }
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final allItems = snap.data ?? const <UserFeedbackItem>[];
        final resolvedCount = allItems
            .where((f) => f.status == 'resolved')
            .length;
        final filtered = _feedbackFilter == 'all'
            ? allItems
            : allItems.where((f) => f.status == _feedbackFilter).toList();

        return Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
              child: Row(
                children: [
                  for (final status in const [
                    'all',
                    'new',
                    'reviewed',
                    'resolved',
                  ]) ...[
                    ChoiceChip(
                      label: Text(
                        status == 'all'
                            ? '${isMm ? 'အားလုံး' : 'All'} (${allItems.length})'
                            : '${FeedbackService.statusLabel(status, isMm)} (${allItems.where((f) => f.status == status).length})',
                      ),
                      selected: _feedbackFilter == status,
                      onSelected: (_) =>
                          setState(() => _feedbackFilter = status),
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (resolvedCount > 0)
                    TextButton.icon(
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: Text(
                        isMm ? 'ပြင်ဆင်ပြီး ရှင်းရန်' : 'Clear Resolved',
                      ),
                      style: TextButton.styleFrom(foregroundColor: cs.error),
                      onPressed: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (dlgCtx) => AlertDialog(
                            title: Text(
                              isMm
                                  ? 'ပြင်ဆင်ပြီးများကို ရှင်းမလား?'
                                  : 'Clear resolved feedback?',
                            ),
                            content: Text(
                              isMm
                                  ? 'ပြင်ဆင်ပြီး ($resolvedCount) ခုကို အပြီးဖျက်ပါမည်။'
                                  : 'Delete all $resolvedCount resolved items?',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(dlgCtx, false),
                                child: Text(isMm ? 'မလုပ်ပါ' : 'Cancel'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(dlgCtx, true),
                                style: FilledButton.styleFrom(
                                  backgroundColor: cs.error,
                                ),
                                child: Text(isMm ? 'ရှင်းမည်' : 'Clear'),
                              ),
                            ],
                          ),
                        );
                        if (ok != true) return;
                        try {
                          final n =
                              await FeedbackService.clearResolvedFeedback();
                          _snack(
                            isMm
                                ? 'ပြင်ဆင်ပြီး $n ခု ရှင်းလင်းပြီးပါပြီ။'
                                : 'Cleared $n resolved items.',
                          );
                        } catch (e) {
                          _snack(
                            isMm
                                ? 'ရှင်းလင်း၍ မရပါ။ ပြန်ကြိုးစားပါ။'
                                : 'Failed to clear resolved feedback.',
                          );
                        }
                      },
                    ),
                ],
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.verified_rounded,
                            size: 48,
                            color: cs.primary.withValues(alpha: 0.6),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            isMm
                                ? 'အကြံပြုချက် မရှိသေးပါ။'
                                : 'No feedback items yet.',
                            style: TextStyle(color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, i) {
                        final item = filtered[i];
                        final catColor = _feedbackCategoryColor(
                          cs,
                          item.category,
                        );
                        final statusColor = _feedbackStatusColor(
                          cs,
                          item.status,
                        );
                        final metaParts = <String>[
                          if (item.appVersion.isNotEmpty) 'v${item.appVersion}',
                          if (item.platform.isNotEmpty) item.platform,
                          if (item.language.isNotEmpty) item.language,
                          _formatFeedbackTime(item.createdAt),
                        ];

                        return Card(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: catColor.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            _feedbackCategoryIcon(
                                              item.category,
                                            ),
                                            size: 14,
                                            color: catColor,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            FeedbackService.categoryLabel(
                                              item.category,
                                              isMm,
                                            ),
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: catColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: statusColor.withValues(
                                          alpha: 0.12,
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        FeedbackService.statusLabel(
                                          item.status,
                                          isMm,
                                        ),
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: statusColor,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    IconButton(
                                      tooltip: isMm ? 'ဖျက်ရန်' : 'Delete',
                                      icon: Icon(
                                        Icons.delete_outline_rounded,
                                        size: 20,
                                        color: cs.error,
                                      ),
                                      onPressed: () async {
                                        try {
                                          await FeedbackService.deleteFeedback(
                                            item.id,
                                          );
                                          _snack(
                                            isMm
                                                ? 'ဖျက်ပြီးပါပြီ။'
                                                : 'Deleted.',
                                          );
                                        } catch (_) {
                                          _snack(
                                            isMm
                                                ? 'ဖျက်၍ မရပါ။ ပြန်ကြိုးစားပါ။'
                                                : 'Failed to delete feedback.',
                                          );
                                        }
                                      },
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                if (item.senderName != null &&
                                    item.senderName!.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Text(
                                      item.senderName!,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                if (item.contextLabel != null &&
                                    item.contextLabel!.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: cs.surfaceContainerHighest,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        item.contextLabel!,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: cs.onSurfaceVariant,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: cs.surfaceContainerHighest
                                        .withValues(alpha: 0.45),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: SelectableText(item.message),
                                ),
                                if (item.screenshotUrl != null &&
                                    item.screenshotUrl!.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  PaliImageAttachment(
                                    imageUrl: item.screenshotUrl!,
                                    maxHeight: 200,
                                    borderRadius: 14,
                                  ),
                                ],
                                if (item.contactEmail != null &&
                                    item.contactEmail!.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.person_outline_rounded,
                                        size: 15,
                                        color: cs.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 5),
                                      Expanded(
                                        child: SelectableText(
                                          item.contactEmail!,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: cs.onSurfaceVariant,
                                            fontFamily: 'Inter',
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                                const SizedBox(height: 6),
                                Text(
                                  metaParts.join(' · '),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: cs.onSurfaceVariant,
                                    fontFamily: 'Inter',
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    if (item.status != 'reviewed')
                                      OutlinedButton.icon(
                                        icon: const Icon(
                                          Icons.visibility_outlined,
                                          size: 16,
                                        ),
                                        label: Text(
                                          isMm
                                              ? 'စစ်ဆေးပြီး'
                                              : 'Mark Reviewed',
                                        ),
                                        onPressed: () async {
                                          try {
                                            await FeedbackService.updateStatus(
                                              id: item.id,
                                              status: 'reviewed',
                                            );
                                          } catch (_) {
                                            _snack(
                                              isMm
                                                  ? 'ပြင်၍ မရပါ။ ပြန်ကြိုးစားပါ။'
                                                  : 'Failed to update status.',
                                            );
                                          }
                                        },
                                      ),
                                    if (item.status != 'resolved')
                                      FilledButton.tonalIcon(
                                        icon: const Icon(
                                          Icons.check_circle_outline_rounded,
                                          size: 16,
                                        ),
                                        label: Text(
                                          isMm
                                              ? 'ပြင်ဆင်ပြီး'
                                              : 'Mark Resolved',
                                        ),
                                        onPressed: () async {
                                          try {
                                            await FeedbackService.updateStatus(
                                              id: item.id,
                                              status: 'resolved',
                                            );
                                          } catch (_) {
                                            _snack(
                                              isMm
                                                  ? 'ပြင်၍ မရပါ။ ပြန်ကြိုးစားပါ။'
                                                  : 'Failed to update status.',
                                            );
                                          }
                                        },
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  // ── TAB 6: Super Admin Announcements (Notices) ────────────────────────────
  Widget _buildAnnouncementsTab(bool isMm) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
      children: [
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.notifications_active_outlined, color: cs.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isMm
                            ? 'အသိပေးစာ အသစ်ပို့ရန်'
                            : 'Publish New Announcement',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _annTitleMmCtrl,
                  maxLength: 120,
                  decoration: InputDecoration(
                    counterText: '',
                    labelText: isMm ? 'မြန်မာ ခေါင်းစဉ်' : 'Myanmar Title',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _annBodyMmCtrl,
                  maxLength: 2000,
                  minLines: 2,
                  maxLines: 5,
                  decoration: InputDecoration(
                    counterText: '',
                    labelText: isMm ? 'မြန်မာ စာသား' : 'Myanmar Body',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _annTitleEnCtrl,
                  maxLength: 120,
                  decoration: InputDecoration(
                    counterText: '',
                    labelText: isMm ? 'အင်္ဂလိပ် ခေါင်းစဉ်' : 'English Title',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _annBodyEnCtrl,
                  maxLength: 2000,
                  minLines: 2,
                  maxLines: 5,
                  decoration: InputDecoration(
                    counterText: '',
                    labelText: isMm ? 'အင်္ဂလိပ် စာသား' : 'English Body',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: _annSendPush,
                  onChanged: _annPublishing
                      ? null
                      : (v) => setState(() => _annSendPush = v),
                  title: Text(
                    isMm
                        ? 'အသုံးပြုသူအားလုံးဆီ Push Notification ပို့မည်'
                        : 'Send Push Notification to all users',
                    style: const TextStyle(fontSize: 13.5),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _annPublishing
                        ? null
                        : () async {
                            final tMm = _annTitleMmCtrl.text.trim();
                            final tEn = _annTitleEnCtrl.text.trim();
                            if (tMm.isEmpty && tEn.isEmpty) {
                              _snack(
                                isMm
                                    ? 'အနည်းဆုံး ခေါင်းစဉ်တစ်ခု (မြန်မာ သို့ အင်္ဂလိပ်) ထည့်ပေးပါ။'
                                    : 'Please enter at least one title (MM or EN).',
                              );
                              return;
                            }
                            setState(() => _annPublishing = true);
                            try {
                              final res = await NotificationService
                                  .createAdminAnnouncement(
                                    titleMm: tMm,
                                    titleEn: tEn,
                                    bodyMm: _annBodyMmCtrl.text.trim(),
                                    bodyEn: _annBodyEnCtrl.text.trim(),
                                    sendPush: _annSendPush,
                                  );
                              _annTitleMmCtrl.clear();
                              _annTitleEnCtrl.clear();
                              _annBodyMmCtrl.clear();
                              _annBodyEnCtrl.clear();
                              if (!mounted) return;
                              setState(() => _annPublishing = false);
                              _snack(
                                !_annSendPush
                                    ? (isMm
                                          ? 'အသိပေးစာ တင်ပြီးပါပြီ။'
                                          : 'Announcement published.')
                                    : res.pushSent
                                    ? (isMm
                                          ? 'အသိပေးစာနှင့် Push Notification ပို့ပြီးပါပြီ။'
                                          : 'Announcement published & push sent.')
                                    : (isMm
                                          ? 'အသိပေးစာ တင်ပြီးပါပြီ (Push relay မအောင်မြင်ပါ)။'
                                          : 'Announcement saved (push alert failed).'),
                              );
                            } catch (e) {
                              if (!mounted) return;
                              setState(() => _annPublishing = false);
                              _snack(
                                isMm
                                    ? 'အသိပေးစာ တင်၍ မရပါ။ ပြန်ကြိုးစားပါ။'
                                    : 'Failed to publish announcement.',
                              );
                            }
                          },
                    icon: _annPublishing
                        ? const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded, size: 18),
                    label: Text(
                      _annPublishing
                          ? (isMm ? 'ပို့နေသည်...' : 'Publishing...')
                          : (isMm ? 'အသိပေးစာ တင်မည်' : 'Publish Announcement'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          isMm ? 'တင်ပြီးသား အသိပေးစာများ' : 'Published Announcements',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: cs.primary,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 8),
        StreamBuilder<List<AdminAnnouncement>>(
          stream: NotificationService.watchAllAdminAnnouncements(),
          builder: (context, snap) {
            if (snap.hasError) {
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  isMm
                      ? 'အသိပေးစာများ ရယူ၍ မရပါ။'
                      : 'Could not load announcements.',
                  style: TextStyle(color: cs.error),
                ),
              );
            }
            if (snap.connectionState == ConnectionState.waiting &&
                !snap.hasData) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              );
            }
            final items = snap.data ?? const <AdminAnnouncement>[];
            if (items.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  isMm
                      ? 'အသိပေးစာ မရှိသေးပါ။'
                      : 'No announcements yet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
              );
            }
            return Column(
              children: [
                for (final a in items)
                  Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: (a.active ? Colors.green : cs.outline)
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  a.active
                                      ? (isMm ? 'ပြသနေဆဲ' : 'Active')
                                      : (isMm ? 'ဖွက်ထား' : 'Hidden'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: a.active
                                        ? Colors.green.shade800
                                        : cs.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _formatFeedbackTime(a.createdAt),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: cs.onSurfaceVariant,
                                  fontFamily: 'Inter',
                                ),
                              ),
                              const Spacer(),
                              Switch.adaptive(
                                value: a.active,
                                onChanged: (v) async {
                                  try {
                                    await NotificationService
                                        .setAdminAnnouncementActive(
                                          id: a.id,
                                          active: v,
                                        );
                                  } catch (_) {
                                    _snack(
                                      isMm
                                          ? 'ပြင်၍ မရပါ။ ပြန်ကြိုးစားပါ။'
                                          : 'Failed to update visibility.',
                                    );
                                  }
                                },
                              ),
                              IconButton(
                                tooltip: isMm ? 'ဖျက်ရန်' : 'Delete',
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  color: cs.error,
                                  size: 20,
                                ),
                                onPressed: () async {
                                  final ok = await showDialog<bool>(
                                    context: context,
                                    builder: (dlgCtx) => AlertDialog(
                                      title: Text(
                                        isMm
                                            ? 'အသိပေးစာ ဖျက်မလား?'
                                            : 'Delete announcement?',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(dlgCtx, false),
                                          child: Text(isMm ? 'မလုပ်ပါ' : 'Cancel'),
                                        ),
                                        FilledButton(
                                          style: FilledButton.styleFrom(
                                            backgroundColor: cs.error,
                                          ),
                                          onPressed: () =>
                                              Navigator.pop(dlgCtx, true),
                                          child: Text(isMm ? 'ဖျက်မည်' : 'Delete'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (ok != true) return;
                                  try {
                                    await NotificationService
                                        .deleteAdminAnnouncement(a.id);
                                    _snack(
                                      isMm
                                          ? 'အသိပေးစာ ဖျက်ပြီးပါပြီ။'
                                          : 'Announcement deleted.',
                                    );
                                  } catch (_) {
                                    _snack(
                                      isMm
                                          ? 'ဖျက်၍ မရပါ။ ပြန်ကြိုးစားပါ။'
                                          : 'Failed to delete announcement.',
                                    );
                                  }
                                },
                              ),
                            ],
                          ),
                          if (a.titleMm.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              a.titleMm,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                          ],
                          if (a.bodyMm.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            AnnouncementBodyText(
                              text: a.bodyMm,
                              isMyanmar: true,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ],
                          if (a.titleEn.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              a.titleEn,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                          if (a.bodyEn.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            AnnouncementBodyText(
                              text: a.bodyEn,
                              isMyanmar: false,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
