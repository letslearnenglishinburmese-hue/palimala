import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/haptic_service.dart';
import '../services/pali_chat_service.dart';

/// Community Pāḷi Poll data model stored in `chat_polls/{pollId}`.
class PaliPoll {
  final String id;
  final String question;
  final List<String> options;
  final Map<String, int> votes; // uid -> option index
  final String createdByUid;
  final String createdByName;
  final bool active;

  const PaliPoll({
    required this.id,
    required this.question,
    required this.options,
    required this.votes,
    required this.createdByUid,
    required this.createdByName,
    required this.active,
  });

  int countForOption(int idx) => votes.values.where((v) => v == idx).length;
  int get totalVotes => votes.length;

  factory PaliPoll.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawOpts = data['options'] as List<dynamic>? ?? const [];
    final rawVotes = data['votes'] as Map<String, dynamic>? ?? const {};
    return PaliPoll(
      id: doc.id,
      question: (data['question'] as String?) ?? '',
      options: [for (final o in rawOpts) o.toString()],
      votes: {
        for (final entry in rawVotes.entries)
          if (entry.value is num) entry.key: (entry.value as num).toInt(),
      },
      createdByUid: (data['createdByUid'] as String?) ?? '',
      createdByName: (data['createdByName'] as String?) ?? 'Admin',
      active: (data['active'] as bool?) ?? true,
    );
  }
}

/// Interactive Community Pāḷi Polls sheet (view & vote for everyone; create &
/// close polls for Admins / Super Admin).
class PaliPollSheet extends StatelessWidget {
  final bool isMyanmar;
  final bool isAdmin;
  final String senderName;

  const PaliPollSheet({
    super.key,
    required this.isMyanmar,
    required this.isAdmin,
    required this.senderName,
  });

  static Future<void> show(
    BuildContext context, {
    required bool isMyanmar,
    required bool isAdmin,
    required String senderName,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => PaliPollSheet(
        isMyanmar: isMyanmar,
        isAdmin: isAdmin,
        senderName: senderName,
      ),
    );
  }

  Stream<List<PaliPoll>> _watchPolls() {
    if (!PaliChatService.isFirebaseReady) return Stream.value(const []);
    return FirebaseFirestore.instance
        .collection('chat_polls')
        .orderBy('createdAt', descending: true)
        .limit(10)
        .snapshots()
        .map((snap) => [for (final d in snap.docs) PaliPoll.fromFirestore(d)]);
  }

  Future<void> _vote(BuildContext context, PaliPoll poll, int optionIdx) async {
    final uid = PaliChatService.currentUid;
    if (uid == null || !PaliChatService.hasVerifiedEmailSession) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMyanmar
                ? 'မဲပေးရန် အီးမေးလ်အကောင့်ဖြင့် ဝင်ရောက်ပါ။'
                : 'Please sign in with your email account to vote.',
          ),
        ),
      );
      return;
    }
    HapticService.selection();
    try {
      await FirebaseFirestore.instance
          .collection('chat_polls')
          .doc(poll.id)
          .update({'votes.$uid': optionIdx});
    } on Object {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMyanmar ? 'မဲပေး၍ မရပါ။' : 'Could not submit vote.',
          ),
        ),
      );
    }
  }

  Future<void> _showCreatePollDialog(BuildContext context) async {
    final qCtrl = TextEditingController();
    final optCtrls = [
      TextEditingController(),
      TextEditingController(),
      TextEditingController(),
      TextEditingController(),
    ];
    final created = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: Text(isMyanmar ? 'ပါဠိ Poll အသစ်တင်ရန်' : 'Create Pāḷi Poll'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: qCtrl,
                maxLength: 300,
                decoration: InputDecoration(
                  labelText: isMyanmar ? 'မေးခွန်း' : 'Question',
                ),
              ),
              for (var i = 0; i < optCtrls.length; i++)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: TextField(
                    controller: optCtrls[i],
                    maxLength: 80,
                    decoration: InputDecoration(
                      labelText: isMyanmar
                          ? 'ရွေးချယ်စရာ ${i + 1}${i >= 2 ? ' (မထည့်လည်းရ)' : ''}'
                          : 'Option ${i + 1}${i >= 2 ? ' (optional)' : ''}',
                      counterText: '',
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx, false),
            child: Text(isMyanmar ? 'မလုပ်တော့ပါ' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dlgCtx, true),
            child: Text(isMyanmar ? 'တင်မည်' : 'Post Poll'),
          ),
        ],
      ),
    );
    final q = qCtrl.text.trim();
    final opts = [
      for (final c in optCtrls)
        if (c.text.trim().isNotEmpty) c.text.trim(),
    ];
    qCtrl.dispose();
    for (final c in optCtrls) {
      c.dispose();
    }
    if (created != true || q.length < 3 || opts.length < 2) return;
    final uid = PaliChatService.currentUid;
    if (uid == null) return;
    try {
      await FirebaseFirestore.instance.collection('chat_polls').add({
        'question': q,
        'options': opts,
        'votes': <String, int>{},
        'createdByUid': uid,
        'createdByName': senderName.trim().isEmpty ? 'Admin' : senderName.trim(),
        'createdAt': FieldValue.serverTimestamp(),
        'active': true,
      });
      HapticService.success();
    } on Object {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isMyanmar ? 'Poll တင်၍ မရပါ။' : 'Failed to post poll.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMm = isMyanmar;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final myUid = PaliChatService.currentUid ?? '';

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.68,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
              child: Row(
                children: [
                  Icon(Icons.poll_rounded, color: colors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isMm ? 'နေ့စဉ် ပါဠိမေးခွန်း (Polls)' : 'Community Polls',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (isAdmin)
                    FilledButton.tonalIcon(
                      onPressed: () => _showCreatePollDialog(context),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: Text(isMm ? 'အသစ်' : 'New'),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: StreamBuilder<List<PaliPoll>>(
                stream: _watchPolls(),
                builder: (context, snap) {
                  final polls = snap.data ?? const <PaliPoll>[];
                  if (polls.isEmpty) {
                    return Center(
                      child: Text(
                        isMm
                            ? 'လက်ရှိ မေးခွန်း (Poll) မရှိသေးပါ။'
                            : 'No community polls yet.',
                      ),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.all(14),
                    itemCount: polls.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final poll = polls[i];
                      final myChoice = poll.votes[myUid];
                      return Card(
                        elevation: 0,
                        margin: EdgeInsets.zero,
                        color: colors.surfaceContainerLow,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: colors.outlineVariant.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                poll.question,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${poll.createdByName} • ${poll.totalVotes} ${isMm ? 'မဲ' : 'vote(s)'}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 10),
                              for (var oi = 0; oi < poll.options.length; oi++) ...[
                                Builder(
                                  builder: (_) {
                                    final count = poll.countForOption(oi);
                                    final pct = poll.totalVotes == 0
                                        ? 0.0
                                        : count / poll.totalVotes;
                                    final selected = myChoice == oi;
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(10),
                                        onTap: poll.active
                                            ? () => _vote(context, poll, oi)
                                            : null,
                                        child: Stack(
                                          children: [
                                            Container(
                                              height: 36,
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                color: colors
                                                    .surfaceContainerHighest
                                                    .withValues(alpha: 0.5),
                                                border: Border.all(
                                                  color: selected
                                                      ? colors.primary
                                                      : Colors.transparent,
                                                  width: 1.5,
                                                ),
                                              ),
                                              child: FractionallySizedBox(
                                                alignment: Alignment.centerLeft,
                                                widthFactor: pct,
                                                child: Container(
                                                  decoration: BoxDecoration(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          10,
                                                        ),
                                                    color: colors
                                                        .primaryContainer
                                                        .withValues(alpha: 0.7),
                                                  ),
                                                ),
                                              ),
                                            ),
                                            Positioned.fill(
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                    ),
                                                child: Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        poll.options[oi],
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          fontSize: 12.5,
                                                          fontWeight: selected
                                                              ? FontWeight.bold
                                                              : FontWeight.w500,
                                                        ),
                                                      ),
                                                    ),
                                                    Text(
                                                      '${(pct * 100).round()}%',
                                                      style: const TextStyle(
                                                        fontSize: 11.5,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                  ],
                                                ),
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
  }
}
