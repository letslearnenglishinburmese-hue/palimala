import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/chat_local_store.dart';
import '../services/haptic_service.dart';

/// Displays all locally starred/saved chat messages (persisted forever on
/// device, even after the server's 15-day retention policy expires).
class StarredMessagesSheet extends StatelessWidget {
  final bool isMyanmar;

  const StarredMessagesSheet({super.key, required this.isMyanmar});

  static Future<void> show(BuildContext context, {required bool isMyanmar}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => StarredMessagesSheet(isMyanmar: isMyanmar),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMm = isMyanmar;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.68,
        child: ValueListenableBuilder<int>(
          valueListenable: ChatLocalStore.starredRevision,
          builder: (context, _, _) {
            return FutureBuilder<List<StarredChatMessage>>(
              future: ChatLocalStore.getStarredMessages(),
              builder: (context, snap) {
                final items = snap.data ?? const <StarredChatMessage>[];
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 16, 10),
                      child: Row(
                        children: [
                          Icon(
                            Icons.star_rounded,
                            color: Colors.amber.shade700,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              isMm
                                  ? 'သိမ်းထားသော စာများ (${items.length})'
                                  : 'Starred Messages (${items.length})',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: items.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  isMm
                                      ? 'သိမ်းထားသော စာ မရှိသေးပါ။\nစကားပြောခန်းထဲမှ အရေးကြီးသော စာတစ်ခုကို ဖိနှိပ်ပြီး “⭐ သိမ်းထားမည်” နှိပ်နိုင်ပါသည် (၁၅ ရက်ပြည့်လည်း မပျက်ပါ)။'
                                      : 'No starred messages yet.\nLong-press any chat message and tap "Star" to keep it permanently on this device.',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                    height: 1.5,
                                  ),
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.all(14),
                              itemCount: items.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (ctx, i) {
                                final m = items[i];
                                final dt = DateTime.fromMillisecondsSinceEpoch(
                                  m.createdAtMs,
                                );
                                final dateLabel =
                                    '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
                                return Card(
                                  elevation: 0,
                                  margin: EdgeInsets.zero,
                                  color: colors.surfaceContainerLow,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    side: BorderSide(
                                      color: colors.outlineVariant.withValues(
                                        alpha: 0.45,
                                      ),
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      14,
                                      10,
                                      8,
                                      10,
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '${m.senderName} • $dateLabel',
                                                style: theme
                                                    .textTheme
                                                    .labelSmall
                                                    ?.copyWith(
                                                      color: colors.primary,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                m.text,
                                                style: theme
                                                    .textTheme
                                                    .bodyMedium
                                                    ?.copyWith(height: 1.4),
                                              ),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: isMm ? 'ကူးယူ' : 'Copy',
                                          icon: const Icon(
                                            Icons.copy_rounded,
                                            size: 18,
                                          ),
                                          onPressed: () {
                                            HapticService.light();
                                            Clipboard.setData(
                                              ClipboardData(text: m.text),
                                            );
                                            ScaffoldMessenger.of(
                                              ctx,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  isMm
                                                      ? 'စာသားကို ကူးယူပြီးပါပြီ။'
                                                      : 'Copied to clipboard.',
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                        IconButton(
                                          tooltip: isMm
                                              ? 'ဖယ်ရှားရန်'
                                              : 'Unstar',
                                          icon: Icon(
                                            Icons.star_rounded,
                                            size: 20,
                                            color: Colors.amber.shade700,
                                          ),
                                          onPressed: () {
                                            HapticService.selection();
                                            ChatLocalStore.removeStarredById(
                                              m.messageId,
                                            );
                                          },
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
          },
        ),
      ),
    );
  }
}
