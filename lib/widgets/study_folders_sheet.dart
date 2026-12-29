import 'package:flutter/material.dart';

import '../app_data.dart';
import '../services/haptic_service.dart';
import '../services/study_vault_service.dart';
import '../services/tts_service.dart';
import 'reading_theme_bar.dart';

/// Unified 3-tab local study vault sheet:
/// `Folders` (custom word lists) · `Weak Words` (missed items) · `Recent`
/// (plus inline access to each word's Personal Note).
class StudyFoldersSheet extends StatefulWidget {
  final bool isMyanmar;
  final List<MainCategory> categories;
  final int initialTabIndex;

  const StudyFoldersSheet({
    super.key,
    required this.isMyanmar,
    required this.categories,
    this.initialTabIndex = 0,
  });

  static Future<void> show(
    BuildContext context, {
    required bool isMyanmar,
    required List<MainCategory> categories,
    int initialTabIndex = 0,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => StudyFoldersSheet(
        isMyanmar: isMyanmar,
        categories: categories,
        initialTabIndex: initialTabIndex,
      ),
    );
  }

  /// Opens a lightweight dialog to create a new custom study folder.
  static Future<StudyFolder?> showCreateFolderDialog(
    BuildContext context, {
    required bool isMyanmar,
  }) async {
    final ctrl = TextEditingController();
    final suggestions = isMyanmar
        ? const ['စာမေးပွဲအတွက်', 'ဓမ္မပဒဂါထာထဲမှ', 'ခက်ခဲသောပုဒ်များ']
        : const ['Exam Prep', 'Dhammapada', 'Hard Words'];
    final name = await showDialog<String>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: Text(
          isMyanmar ? 'စာလုံးဖိုဒါ အသစ်ဖန်တီးရန်' : 'New Study Folder',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: ctrl,
              autofocus: true,
              decoration: InputDecoration(
                hintText: isMyanmar ? 'ဖိုဒါအမည် ရေးပါ...' : 'Folder name...',
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in suggestions)
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(s, style: const TextStyle(fontSize: 11.5)),
                    onPressed: () => ctrl.text = s,
                  ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx),
            child: Text(isMyanmar ? 'မလုပ်တော့ပါ' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final text = ctrl.text.trim();
              if (text.isNotEmpty) Navigator.pop(dlgCtx, text);
            },
            child: Text(isMyanmar ? 'ဖန်တီးမည်' : 'Create'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (name == null || name.isEmpty) return null;
    HapticService.success();
    return StudyVaultService.createFolder(name);
  }

  /// Opens a quick picker to save/remove [word] in any custom study folder.
  static Future<void> showAssignWordDialog(
    BuildContext context, {
    required VocabItem word,
    required bool isMyanmar,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return SafeArea(
            child: FutureBuilder<List<StudyFolder>>(
              future: StudyVaultService.getFolders(),
              builder: (context, fSnap) {
                final folders = fSnap.data ?? const <StudyFolder>[];
                final key = StudyVaultService.normalizeKey(word.paliRoman);
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.folder_outlined),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              isMyanmar
                                  ? 'ဖိုဒါထဲ ထည့်ရန်: ${word.paliMm}'
                                  : 'Save to Folder: ${word.paliRoman}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () async {
                              final created = await showCreateFolderDialog(
                                ctx,
                                isMyanmar: isMyanmar,
                              );
                              if (created != null) {
                                await StudyVaultService.toggleWordInFolder(
                                  created.id,
                                  word.paliRoman,
                                );
                                setSheetState(() {});
                              }
                            },
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: Text(isMyanmar ? 'အသစ်' : 'New'),
                          ),
                        ],
                      ),
                      if (folders.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          child: Text(
                            isMyanmar
                                ? 'ဖိုဒါ မရှိသေးပါ။ “အသစ်” နှိပ်ပြီး ဖန်တီးနိုင်ပါသည်။'
                                : 'No folders yet. Tap "New" to create one.',
                          ),
                        )
                      else
                        for (final f in folders)
                          CheckboxListTile(
                            value: f.wordKeys.contains(key),
                            title: Text(f.name),
                            subtitle: Text(
                              isMyanmar
                                  ? '${f.wordKeys.length} လုံး'
                                  : '${f.wordKeys.length} word(s)',
                            ),
                            onChanged: (_) async {
                              HapticService.selection();
                              await StudyVaultService.toggleWordInFolder(
                                f.id,
                                word.paliRoman,
                              );
                              setSheetState(() {});
                            },
                          ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  @override
  State<StudyFoldersSheet> createState() => _StudyFoldersSheetState();
}

class _StudyFoldersSheetState extends State<StudyFoldersSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 2),
    );
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.72,
        child: ValueListenableBuilder<int>(
          valueListenable: StudyVaultService.revision,
          builder: (context, _, _) {
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 12, 4),
                  child: Row(
                    children: [
                      Icon(Icons.bookmarks_rounded, color: colors.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isMm ? 'ကိုယ်ပိုင် လေ့လာရေးသေတ္တာ' : 'My Study Vault',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () =>
                            StudyFoldersSheet.showCreateFolderDialog(
                              context,
                              isMyanmar: isMm,
                            ),
                        icon: const Icon(Icons.create_new_folder_outlined, size: 18),
                        label: Text(isMm ? 'ဖိုဒါသစ်' : 'New'),
                      ),
                    ],
                  ),
                ),
                TabBar(
                  controller: _tabCtrl,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                  tabs: [
                    Tab(text: isMm ? 'ဖိုဒါများ' : 'Folders'),
                    Tab(text: isMm ? 'မှားများသော' : 'Weak'),
                    Tab(text: isMm ? 'ကြည့်ခဲ့ပြီး' : 'Recent'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    controller: _tabCtrl,
                    children: [
                      _buildFoldersTab(isMm, colors),
                      _buildKeyListTab(
                        isMm: isMm,
                        future: StudyVaultService.getWeakWords(),
                        emptyText: isMm
                            ? 'မှားများသော စကားလုံး မရှိသေးပါ။ Quiz ဖြေဆိုသည့်အခါ မှားမိသောပုဒ်များ ဤနေရာတွင် အလိုအလျောက် စုပေးပါမည်။'
                            : 'No weak words yet! Words missed in quizzes will collect here automatically.',
                        isWeakTab: true,
                      ),
                      _buildKeyListTab(
                        isMm: isMm,
                        future: StudyVaultService.getRecentlyViewed(),
                        emptyText: isMm
                            ? 'မကြာသေးမီက ကြည့်ရှုခဲ့သော စကားလုံး မရှိသေးပါ။'
                            : 'No recently viewed words yet.',
                        isWeakTab: false,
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

  Widget _buildFoldersTab(bool isMm, ColorScheme colors) {
    return FutureBuilder<List<StudyFolder>>(
      future: StudyVaultService.getFolders(),
      builder: (context, snap) {
        final folders = snap.data ?? const <StudyFolder>[];
        if (folders.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                isMm
                    ? 'ဖိုဒါ မရှိသေးပါ။ “ဖိုဒါသစ်” နှိပ်ပြီး “စာမေးပွဲအတွက်” စသဖြင့် ဖွဲ့စည်းနိုင်ပါသည်။'
                    : 'No study folders yet. Tap "New" to organize words by exam or sutta.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(14),
          itemCount: folders.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (ctx, i) {
            final f = folders[i];
            return Card(
              elevation: 0,
              margin: EdgeInsets.zero,
              color: colors.surfaceContainerLow,
              child: ExpansionTile(
                leading: Icon(Icons.folder_rounded, color: colors.primary),
                title: Text(
                  f.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  isMm
                      ? '${f.wordKeys.length} လုံး'
                      : '${f.wordKeys.length} word(s)',
                ),
                trailing: IconButton(
                  tooltip: isMm ? 'ဖိုဒါဖျက်ရန်' : 'Delete folder',
                  icon: Icon(Icons.delete_outline_rounded, color: colors.error),
                  onPressed: () {
                    HapticService.warning();
                    StudyVaultService.deleteFolder(f.id);
                  },
                ),
                children: [
                  if (f.wordKeys.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        isMm
                            ? 'စကားလုံး မထည့်ရသေးပါ။'
                            : 'No words in this folder yet.',
                      ),
                    )
                  else
                    for (final key in f.wordKeys)
                      Builder(
                        builder: (_) {
                          final w = findVocabByNormalizedKey(
                            key,
                            widget.categories,
                          );
                          return ListTile(
                            dense: true,
                            title: Text(
                              w != null
                                  ? (isMm ? w.paliMm : w.paliRoman)
                                  : key,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: w != null
                                ? Text(isMm ? w.translateMm : w.translateEn)
                                : null,
                            trailing: IconButton(
                              icon: const Icon(Icons.volume_up_rounded, size: 18),
                              onPressed: w != null
                                  ? () => TtsService.speakPali(w.paliRoman)
                                  : null,
                            ),
                          );
                        },
                      ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildKeyListTab({
    required bool isMm,
    required Future<List<String>> future,
    required String emptyText,
    required bool isWeakTab,
  }) {
    return FutureBuilder<List<String>>(
      future: future,
      builder: (context, snap) {
        final keys = snap.data ?? const <String>[];
        if (keys.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(emptyText, textAlign: TextAlign.center),
            ),
          );
        }
        return Column(
          children: [
            if (isWeakTab)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => StudyVaultService.clearAllWeakWords(),
                  child: Text(isMm ? 'အားလုံးရှင်းမည်' : 'Clear all'),
                ),
              ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                itemCount: keys.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final w = findVocabByNormalizedKey(
                    keys[i],
                    widget.categories,
                  );
                  return ListTile(
                    title: Text(
                      w != null ? (isMm ? w.paliMm : w.paliRoman) : keys[i],
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: w != null
                        ? Text(isMm ? w.translateMm : w.translateEn)
                        : null,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (w != null)
                          IconButton(
                            icon: const Icon(Icons.volume_up_rounded, size: 19),
                            onPressed: () => TtsService.speakPali(w.paliRoman),
                          ),
                        if (isWeakTab)
                          IconButton(
                            icon: const Icon(Icons.check_rounded, size: 19),
                            onPressed: () {
                              HapticService.light();
                              StudyVaultService.clearWeakWord(keys[i]);
                            },
                          ),
                      ],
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
}
