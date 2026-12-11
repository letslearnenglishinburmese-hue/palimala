import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/pali_chat_service.dart';

/// Dedicated Telegram-style profile & chat settings screen for Pāḷi Chat.
class ChatProfileScreen extends StatefulWidget {
  final bool isMyanmar;

  const ChatProfileScreen({super.key, required this.isMyanmar});

  @override
  State<ChatProfileScreen> createState() => _ChatProfileScreenState();
}

class _ChatProfileScreenState extends State<ChatProfileScreen> {
  static const _avatarPalette = <int>[
    0xFF1565C0,
    0xFF2E7D32,
    0xFF6A1B9A,
    0xFFC62828,
    0xFFEF6C00,
    0xFF00838F,
  ];

  final _nameController = TextEditingController();
  final _bioController = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  bool _allowDm = true;
  PaliChatScript _preferredScript = PaliChatScript.myanmar;
  String _paliLevel = 'beginner';
  int? _avatarColor;
  Set<String> _blockedUids = {};

  @override
  void initState() {
    super.initState();
    _preferredScript = widget.isMyanmar
        ? PaliChatScript.myanmar
        : PaliChatScript.roman;
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final name = await PaliChatService.getSavedDisplayName();
    final bio = await PaliChatService.getSavedBio();
    final allowDm = await PaliChatService.getAllowDm();
    final script = await PaliChatService.getPreferredScript(
      defaultMyanmar: widget.isMyanmar,
    );
    final level = await PaliChatService.getSavedPaliLevel();
    final avatarColor = await PaliChatService.getSavedAvatarColor();
    final blocked = await PaliChatService.getBlockedUserIds();
    if (!mounted) return;
    _nameController.text = name ?? '';
    _bioController.text = bio ?? '';
    setState(() {
      _allowDm = allowDm;
      _preferredScript = script;
      _paliLevel = level;
      _avatarColor = avatarColor;
      _blockedUids = blocked;
      _loading = false;
    });
  }

  Future<void> _saveProfile() async {
    final isMm = widget.isMyanmar;
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMm ? 'ကျေးဇူးပြု၍ အမည်ထည့်သွင်းပါ။' : 'Please enter a display name.',
          ),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    await PaliChatService.setSavedDisplayName(name);
    await PaliChatService.setSavedBio(_bioController.text);
    await PaliChatService.setAllowDm(_allowDm);
    await PaliChatService.setPreferredScript(_preferredScript);
    await PaliChatService.setSavedPaliLevel(_paliLevel);
    await PaliChatService.setSavedAvatarColor(_avatarColor);
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isMm ? 'ပရိုဖိုင်ကို သိမ်းဆည်းပြီးပါပြီ။' : 'Profile saved.',
        ),
      ),
    );
    Navigator.pop(context, true);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final uid = PaliChatService.currentUid;
    final previewName = _nameController.text.trim();
    final initialChar = previewName.isNotEmpty
        ? previewName.characters.first.toUpperCase()
        : 'P';

    return Scaffold(
      appBar: AppBar(
        title: Text(isMm ? 'စကားပြောခန်း ပရိုဖိုင်' : 'Chat Profile'),
        actions: [
          FilledButton(
            onPressed: _saving || _loading ? null : _saveProfile,
            child: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(isMm ? 'သိမ်းမည်' : 'Save'),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Center(
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 40,
                        backgroundColor: _avatarColor != null
                            ? Color(_avatarColor!)
                            : colors.primaryContainer,
                        child: Text(
                          initialChar,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: _avatarColor != null
                                ? Colors.white
                                : colors.onPrimaryContainer,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        children: [
                          for (final c in _avatarPalette)
                            InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () => setState(() => _avatarColor = c),
                              child: Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: Color(c),
                                  shape: BoxShape.circle,
                                  border: _avatarColor == c
                                      ? Border.all(
                                          color: colors.onSurface,
                                          width: 2.5,
                                        )
                                      : null,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _nameController,
                  maxLength: 40,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: isMm ? 'ပြသမည့် အမည်' : 'Display Name',
                    hintText: isMm
                        ? 'ဥပမာ - မောင်မောင် / ဓမ္မပါလ'
                        : 'e.g. Dhammapāla',
                    prefixIcon: const Icon(Icons.person_outline_rounded),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _bioController,
                  maxLength: 100,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: isMm ? 'ကိုယ်ရေးအကျဉ်း' : 'Bio / Status',
                    hintText: isMm
                        ? 'ဥပမာ - ပါဠိစကားပြော လေ့ကျင့်နေသူ'
                        : 'e.g. Practicing daily Pāḷi conversation',
                    prefixIcon: const Icon(Icons.notes_rounded),
                    border: const OutlineInputBorder(),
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
                          isMm
                              ? 'ဖတ်ရှုမည့် ပါဠိစာလုံးပုံစံ'
                              : 'Preferred Pāḷi Script',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isMm
                              ? 'အခြားသူများ ပို့လာသော စာနှင့် အမည်များကို ဤပုံစံဖြင့် ပြပေးပါမည်။'
                              : 'Incoming messages and sender names will be shown in this script.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          children: [
                            ChoiceChip(
                              label: Text(isMm ? 'မြန်မာပါဠိ' : 'Myanmar Pāḷi'),
                              selected:
                                  _preferredScript == PaliChatScript.myanmar,
                              onSelected: (_) => setState(
                                () => _preferredScript = PaliChatScript.myanmar,
                              ),
                            ),
                            ChoiceChip(
                              label: Text(isMm ? 'ရိုမာန်ပါဠိ' : 'Roman Pāḷi'),
                              selected:
                                  _preferredScript == PaliChatScript.roman,
                              onSelected: (_) => setState(
                                () => _preferredScript = PaliChatScript.roman,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 24),
                        Text(
                          isMm ? 'ပါဠိလေ့လာမှု အဆင့်' : 'Pāḷi Level',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            ChoiceChip(
                              label: Text(isMm ? 'အခြေခံ' : 'Beginner'),
                              selected: _paliLevel == 'beginner',
                              onSelected: (_) =>
                                  setState(() => _paliLevel = 'beginner'),
                            ),
                            ChoiceChip(
                              label: Text(isMm ? 'အလယ်အလတ်' : 'Intermediate'),
                              selected: _paliLevel == 'intermediate',
                              onSelected: (_) =>
                                  setState(() => _paliLevel = 'intermediate'),
                            ),
                            ChoiceChip(
                              label: Text(isMm ? 'ကျွမ်းကျင်' : 'Advanced'),
                              selected: _paliLevel == 'advanced',
                              onSelected: (_) =>
                                  setState(() => _paliLevel = 'advanced'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: [
                      SwitchListTile.adaptive(
                        title: Text(
                          isMm
                              ? 'သီးသန့်စာ လက်ခံမည်'
                              : 'Allow Direct Messages',
                        ),
                        subtitle: Text(
                          isMm
                              ? 'အခြားသူများက သီးသန့်စကားပြောခွင့် တောင်းဆိုနိုင်ပါမည်။'
                              : 'Allow others to send you 1-on-1 message requests.',
                        ),
                        value: _allowDm,
                        onChanged: (v) => setState(() => _allowDm = v),
                      ),
                      if (uid != null && uid.isNotEmpty) ...[
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.fingerprint_rounded),
                          title: Text(
                            isMm ? 'အသုံးပြုသူ အမှတ်' : 'User ID',
                          ),
                          subtitle: Text(
                            uid.length >= 12
                                ? '${uid.substring(0, 12)}...'
                                : uid,
                          ),
                          trailing: IconButton(
                            tooltip: isMm ? 'ကူးယူရန်' : 'Copy ID',
                            icon: const Icon(Icons.copy_rounded, size: 18),
                            onPressed: () async {
                              await Clipboard.setData(ClipboardData(text: uid));
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isMm
                                        ? 'အမှတ်ကို ကူးယူပြီးပါပြီ။'
                                        : 'Copied ID.',
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (_blockedUids.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isMm
                                ? 'ပိတ်ပင်ထားသူများ (${_blockedUids.length})'
                                : 'Blocked Users (${_blockedUids.length})',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          for (final blockedUid in _blockedUids)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.block_rounded),
                              title: Text(
                                blockedUid.length >= 10
                                    ? '${blockedUid.substring(0, 10)}...'
                                    : blockedUid,
                              ),
                              trailing: TextButton(
                                onPressed: () async {
                                  await PaliChatService.unblockUser(blockedUid);
                                  if (!mounted) return;
                                  setState(() {
                                    _blockedUids.remove(blockedUid);
                                  });
                                },
                                child: Text(isMm ? 'ပြန်ဖွင့်မည်' : 'Unblock'),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}
