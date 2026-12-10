import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_data.dart';
import '../pali_transliteration.dart';
import '../remote_app_config.dart';
import '../services/pali_chat_service.dart';
import '../services/tts_service.dart';

class PaliChatScreen extends StatefulWidget {
  final bool isMyanmar;
  final String initialRoomId;
  final bool embedded;
  final VoidCallback? onBack;

  const PaliChatScreen({
    super.key,
    required this.isMyanmar,
    this.initialRoomId = 'general',
    this.embedded = false,
    this.onBack,
  });

  @override
  State<PaliChatScreen> createState() => _PaliChatScreenState();
}

class _PaliChatScreenState extends State<PaliChatScreen> {
  static const int _pageSize = 60;

  ChatScope _scope = ChatScope.publicRoom;
  late String _selectedRoomId;
  String? _selectedDmId;
  String? _pendingDmTargetUid;
  String? _pendingDmTargetName;
  String? _selectedPrivateCode;

  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  String? _displayName;
  bool _allowDm = true;
  Set<String> _blockedUids = {};
  ChatMessage? _replyTo;
  ChatMessage? _editingMessage;
  bool _isCorrectionMode = false;
  bool _isSending = false;
  bool _showScrollToBottom = false;
  int _messageLimit = _pageSize;
  String? _authError;

  final Set<String> _toggledScriptMessageIds = {};
  bool _isPromptExpanded = false;

  @override
  void initState() {
    super.initState();
    _selectedRoomId = widget.initialRoomId;
    _scrollController.addListener(_handleScroll);
    unawaited(_initChatState());
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final maxExtent = _scrollController.position.maxScrollExtent;
    final current = _scrollController.position.pixels;
    final shouldShow = (maxExtent - current) > 220;
    if (shouldShow != _showScrollToBottom && mounted) {
      setState(() => _showScrollToBottom = shouldShow);
    }
  }

  Future<void> _initChatState() async {
    String? name;
    bool allowDm = true;
    Set<String> blocked = {};
    String? authErr;
    try {
      name = await PaliChatService.getSavedDisplayName();
      allowDm = await PaliChatService.getAllowDm();
      blocked = await PaliChatService.getBlockedUserIds();
    } on Object catch (error) {
      debugPrint('Could not load local chat settings: $error');
    }
    try {
      // Initialize and authenticate even when background Firebase setup has
      // not finished before the user opens chat.
      await PaliChatService.ensureSignedIn();
    } on Object catch (error) {
      authErr = _friendlyChatError(error, widget.isMyanmar);
    }
    if (!mounted) return;
    setState(() {
      _displayName = name;
      _allowDm = allowDm;
      _blockedUids = blocked;
      _authError = authErr;
    });
  }

  String _friendlyChatError(Object error, bool isMm) {
    if (error is ChatRateLimitException) {
      return isMm
          ? 'စာတစ်စောင်ပြီးနောက် ခဏစောင့်ပြီးမှ ထပ်ပို့ပါ။'
          : 'Please wait a moment before sending another message.';
    }
    final code = error is FirebaseException ? error.code : '';
    if (code == 'operation-not-allowed' ||
        code == 'admin-restricted-operation') {
      return isMm
          ? 'အမည်မဖော်ဘဲ ဝင်ရောက်ခြင်းကို ဖွင့်ရန် လိုအပ်ပါသည်။ နောက်မှ ပြန်ကြိုးစားပါ။'
          : 'Anonymous sign-in is not enabled for this chat. Please try again later.';
    }
    if (code == 'permission-denied') {
      return isMm
          ? 'စကားပြောခန်း ခွင့်ပြုချက် မရပါ။ ချိတ်ဆက်မှုကို ပြန်စစ်ဆေးပါ။'
          : 'Chat access was denied. Please retry or contact support.';
    }
    if (code == 'unavailable' ||
        code == 'network-request-failed' ||
        code == 'deadline-exceeded') {
      return isMm
          ? 'အင်တာနက်ချိတ်ဆက်မှုကို စစ်ဆေးပြီး ထပ်ကြိုးစားပါ။'
          : 'Check your internet connection and try again.';
    }
    if (code == 'unauthenticated') {
      return isMm
          ? 'စကားပြောခန်းသို့ ဝင်ရောက်၍ မရပါ။ ပြန်ကြိုးစားပါ။'
          : 'Chat sign-in failed. Please retry.';
    }
    return isMm
        ? 'စကားပြောခန်းကို ယခုချိတ်ဆက်၍ မရပါ။ ပြန်ကြိုးစားပါ။'
        : 'Chat is temporarily unavailable. Please retry.';
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController
      ..removeListener(_handleScroll)
      ..dispose();
    super.dispose();
  }

  ChatRoomInfo get _currentRoom => kPaliChatRooms.firstWhere(
    (r) => r.id == _selectedRoomId,
    orElse: () => kPaliChatRooms.first,
  );

  void _insertTextAtCursor(String addition) {
    final text = _messageController.text;
    final selection = _messageController.selection;
    final start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;
    final updated = text.replaceRange(start, end, addition);
    _messageController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + addition.length),
    );
  }

  void _insertStarter(String template) {
    if (template.contains('...')) {
      final parts = template.split('...');
      final prefix = parts[0];
      final current = _messageController.text;
      final start = _messageController.selection.isValid
          ? _messageController.selection.start
          : current.length;
      final end = _messageController.selection.isValid
          ? _messageController.selection.end
          : current.length;
      final updated = current.replaceRange(start, end, template);
      _messageController.value = TextEditingValue(
        text: updated,
        selection: TextSelection(
          baseOffset: start + prefix.length,
          extentOffset: start + prefix.length + 3,
        ),
      );
    } else {
      _insertTextAtCursor(
        _messageController.text.isEmpty ? template : ' $template',
      );
    }
  }

  String _getDisplayText(ChatMessage message) {
    final isToggled = _toggledScriptMessageIds.contains(message.id);
    final text = message.text;
    if (!isToggled) return text;
    final isRoman = PaliTransliteration.isRomanPali(text);
    if (isRoman) {
      return PaliTransliteration.romanToMyanmar(text);
    } else {
      return PaliTransliteration.myanmarToRoman(text);
    }
  }

  String? get _activeRoomId => switch (_scope) {
    ChatScope.publicRoom => _selectedRoomId,
    ChatScope.directMessage => _selectedDmId,
    ChatScope.privateRoom => _selectedPrivateCode,
  };

  void _openDirectMessage(String targetUid, String targetName) {
    final myUid = PaliChatService.currentUid;
    if (myUid == null || targetUid.isEmpty || targetUid == myUid) return;
    final dmId = PaliChatService.buildDmRoomId(myUid, targetUid);
    setState(() {
      _scope = ChatScope.directMessage;
      _selectedDmId = dmId;
      _pendingDmTargetUid = targetUid;
      _pendingDmTargetName = targetName;
      _replyTo = null;
      _editingMessage = null;
      _isCorrectionMode = false;
      _messageLimit = _pageSize;
    });
  }

  Future<void> _showCreatePrivateRoomDialog() async {
    final isMm = widget.isMyanmar;
    final controller = TextEditingController();
    final roomName = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isMm ? 'ကိုယ်ပိုင်အခန်း ဖန်တီးရန်' : 'Create private room'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 60,
          decoration: InputDecoration(
            hintText: isMm
                ? 'ဥပမာ - ပါဠိသဒ္ဒါ လေ့ကျင့်ခန်း'
                : 'e.g. Pāḷi Grammar Practice',
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(isMm ? 'ပယ်ဖျက်မည်' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final val = controller.text.trim();
              if (val.isNotEmpty) Navigator.pop(dialogContext, val);
            },
            child: Text(isMm ? 'ဖန်တီးမည်' : 'Create'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (roomName == null || roomName.isEmpty || !mounted) return;
    try {
      final created = await PaliChatService.createPrivateRoom(roomName);
      if (!mounted) return;
      setState(() {
        _scope = ChatScope.privateRoom;
        _selectedPrivateCode = created.code;
        _replyTo = null;
        _editingMessage = null;
        _isCorrectionMode = false;
        _messageLimit = _pageSize;
      });
      await Clipboard.setData(ClipboardData(text: created.code));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMm
                ? 'အခန်းကုဒ် ${created.code} ကို Copy ကူးပြီးပါပြီ။ မိတ်ဆွေများကို မျှဝေပါ။'
                : 'Room code ${created.code} copied. Share it to invite others.',
          ),
        ),
      );
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyChatError(error, isMm))),
      );
    }
  }

  Future<void> _showJoinPrivateRoomDialog() async {
    final isMm = widget.isMyanmar;
    final controller = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          isMm ? 'ကုဒ်ဖြင့် ကိုယ်ပိုင်အခန်းဝင်ရန်' : 'Join private room',
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 6,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            hintText: isMm ? '၆ လုံးပါ ကုဒ် (ဥပမာ A3K9P2)' : '6-char code',
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(isMm ? 'ပယ်ဖျက်မည်' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final val = controller.text.trim().toUpperCase();
              if (PaliChatService.isValidPrivateCode(val)) {
                Navigator.pop(dialogContext, val);
              }
            },
            child: Text(isMm ? 'ဝင်မည်' : 'Join'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (code == null || !mounted) return;
    try {
      final joined = await PaliChatService.joinPrivateRoom(code);
      if (!mounted) return;
      setState(() {
        _scope = ChatScope.privateRoom;
        _selectedPrivateCode = joined.code;
        _replyTo = null;
        _editingMessage = null;
        _isCorrectionMode = false;
        _messageLimit = _pageSize;
      });
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is StateError
                ? (isMm
                    ? 'အခန်းမတွေ့ပါ သို့မဟုတ် လူပြည့်နေပါသည်။'
                    : 'Room not found or full.')
                : _friendlyChatError(error, isMm),
          ),
        ),
      );
    }
  }

  Future<String?> _promptDisplayName({bool force = false}) async {
    if (!force && _displayName != null && _displayName!.isNotEmpty) {
      return _displayName;
    }
    final result = await showDialog<_ProfileSettingsResult>(
      context: context,
      builder: (dialogContext) => _DisplayNameDialog(
        initialName: _displayName,
        initialAllowDm: _allowDm,
        uid: PaliChatService.currentUid,
        isMyanmar: widget.isMyanmar,
      ),
    );
    if (result != null && result.name.isNotEmpty) {
      await PaliChatService.setSavedDisplayName(result.name);
      await PaliChatService.setAllowDm(result.allowDm);
      if (mounted) {
        setState(() {
          _displayName = result.name;
          _allowDm = result.allowDm;
        });
      }
      return result.name;
    }
    return null;
  }

  Future<void> _handleSend() async {
    final text = _messageController.text.trim();
    final roomId = _activeRoomId;
    if (text.isEmpty || _isSending || roomId == null) return;
    final isMm = widget.isMyanmar;

    if (_editingMessage != null) {
      setState(() => _isSending = true);
      try {
        await PaliChatService.editMessage(
          roomId: roomId,
          messageId: _editingMessage!.id,
          newText: text,
          scope: _scope,
        );
        if (!mounted) return;
        _messageController.clear();
        setState(() => _editingMessage = null);
      } on Object catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_friendlyChatError(error, isMm))),
        );
      } finally {
        if (mounted) setState(() => _isSending = false);
      }
      return;
    }

    final name = await _promptDisplayName();
    if (name == null || name.isEmpty || !mounted) return;

    setState(() => _isSending = true);
    try {
      await PaliChatService.sendMessage(
        roomId: roomId,
        text: text,
        scope: _scope,
        senderNameOverride: name,
        replyTo: _replyTo,
        isCorrection: _isCorrectionMode,
        dmTargetUid: _pendingDmTargetUid,
        dmTargetName: _pendingDmTargetName,
      );
      if (!mounted) return;
      _messageController.clear();
      setState(() {
        _replyTo = null;
        _isCorrectionMode = false;
        _authError = null;
      });
    } catch (error) {
      if (!mounted) return;
      final errStr = _friendlyChatError(error, isMm);
      setState(() => _authError = errStr);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isMm ? 'စာပို့၍ မရပါ။ $errStr' : 'Message not sent. $errStr'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  List<VocabItem> _lookupDictionaryMatches(String rawWord) {
    final clean = normalizePaliSearch(
      rawWord.replaceAll(RegExp(r'[.,;!?“”"()။၊]'), ''),
    );
    if (clean.length < 2) return const [];

    final matches = <VocabItem>[];
    final seen = <String>{};
    final categories = RemoteAppConfigRepository.current.apply(
      AppDataRepository.categories,
      includeHidden: true,
    );
    for (final cat in categories) {
      for (final sub in cat.subCategories) {
        for (final item in sub.vocabList ?? const <VocabItem>[]) {
          final normRoman = normalizePaliSearch(
            item.paliRoman.replaceAll(RegExp(r'\s*\([^)]*\)'), ''),
          );
          final normMm = normalizePaliSearch(
            item.paliMm.replaceAll(RegExp(r'\s*\([^)]*\)'), ''),
          );
          final stem = clean.length >= 4
              ? clean.substring(0, clean.length - 1)
              : clean;
          if (normRoman == clean ||
              normMm == clean ||
              normRoman.startsWith(stem) ||
              clean.startsWith(normRoman)) {
            if (seen.add(item.paliRoman)) {
              matches.add(item);
            }
          }
          if (matches.length >= 12) return matches;
        }
      }
    }
    return matches;
  }

  void _showWordLookupSheet(String messageText) {
    final isMm = widget.isMyanmar;
    final tokens = messageText
        .split(RegExp(r'\s+'))
        .where((t) => t.trim().isNotEmpty)
        .toList();
    String selectedToken = tokens.isNotEmpty ? tokens.first : '';
    List<VocabItem> matches = _lookupDictionaryMatches(selectedToken);

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isMm
                          ? 'ပါဠိစကားလုံး အဘိဓာန် ရှာဖွေရန်'
                          : 'Pāḷi Word Lookup',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isMm
                          ? 'အဓိပ္ပာယ်ကြည့်လိုသော စကားလုံးကို နှိပ်ပါ'
                          : 'Tap a word below to look up its meaning',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final token in tokens)
                          ChoiceChip(
                            label: Text(token),
                            selected: selectedToken == token,
                            onSelected: (_) {
                              setSheetState(() {
                                selectedToken = token;
                                matches = _lookupDictionaryMatches(token);
                              });
                            },
                          ),
                      ],
                    ),
                    const Divider(height: 24),
                    if (matches.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          isMm
                              ? '“$selectedToken” အတွက် သင်ခန်းစာဝေါဟာရထဲတွင် မတွေ့ပါ။'
                              : 'No lesson vocabulary match found for “$selectedToken”.',
                        ),
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 260),
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: matches.length,
                          itemBuilder: (context, index) {
                            final item = matches[index];
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                '${item.paliMm} · ${item.paliRoman}',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
                              subtitle: Text(
                                '${item.translateMm}\n${item.translateEn}',
                              ),
                              isThreeLine: true,
                              trailing: IconButton(
                                icon: const Icon(Icons.volume_up_rounded),
                                onPressed: () =>
                                    TtsService.speakPali(item.paliRoman),
                              ),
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
      },
    );
  }

  void _showInstantWordCard(String rawWord) {
    final clean = rawWord.replaceAll(RegExp(r'[.,;!?“”"()။၊\s]'), '');
    if (clean.trim().isEmpty) return;
    final isMm = widget.isMyanmar;
    final matches = _lookupDictionaryMatches(clean);

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (bottomSheetContext) {
        final theme = Theme.of(bottomSheetContext);
        final colors = theme.colorScheme;
        final romanAlt = PaliTransliteration.isRomanPali(clean)
            ? clean
            : PaliTransliteration.myanmarToRoman(clean);
        final mmAlt = PaliTransliteration.isRomanPali(clean)
            ? PaliTransliteration.romanToMyanmar(clean)
            : clean;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: colors.primaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.menu_book_rounded,
                        color: colors.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$mmAlt · $romanAlt',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colors.primary,
                            ),
                          ),
                          Text(
                            isMm
                                ? 'ပါဠိစကားလုံး အနက်ဖွင့်'
                                : 'Pāḷi Word Definition',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: isMm ? 'အသံထွက် နားထောင်ရန်' : 'Listen',
                      icon: const Icon(Icons.volume_up_rounded),
                      onPressed: () => TtsService.speakPali(romanAlt),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (matches.isEmpty) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHighest.withValues(
                        alpha: 0.5,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isMm
                              ? '“$clean” စကားလုံးအတွက် တိကျသော သင်ခန်းစာဝေါဟာရ ရှင်းလင်းချက် မတွေ့သေးပါ။'
                              : 'No exact lesson dictionary match found for “$clean”.',
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isMm
                              ? 'အသံထွက်ခလုတ်ကို နှိပ်၍ ပါဠိအသံထွက်ကို လေ့ကျင့်နားထောင်နိုင်ပါသည်။'
                              : 'You can tap the audio button above to practice its pronunciation.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 340),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: matches.length,
                      separatorBuilder: (_, _) => const Divider(height: 16),
                      itemBuilder: (context, idx) {
                        final item = matches[idx];
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  item.paliMm,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  item.paliRoman,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontStyle: FontStyle.italic,
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isMm
                                  ? 'အနက်: ${item.translateMm}'
                                  : 'Meaning: ${item.translateEn}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (isMm && item.translateEn.isNotEmpty)
                              Text(
                                'ENG: ${item.translateEn}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              )
                            else if (!isMm && item.translateMm.isNotEmpty)
                              Text(
                                'MM: ${item.translateMm}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            if (item.example != null) ...[
                              const SizedBox(height: 8),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: colors.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: colors.outlineVariant.withValues(
                                      alpha: 0.5,
                                    ),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          isMm
                                              ? 'နမူနာဝါကျ'
                                              : 'Example Sentence',
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                color: colors.primary,
                                                fontWeight: FontWeight.bold,
                                              ),
                                        ),
                                        const Spacer(),
                                        InkWell(
                                          onTap: () => TtsService.speakPali(
                                            item.example!.paliRoman,
                                          ),
                                          child: Icon(
                                            Icons.volume_up_rounded,
                                            size: 16,
                                            color: colors.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${item.example!.paliMm} (${item.example!.paliRoman})',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      isMm
                                          ? item.example!.translateMm
                                          : item.example!.translateEn,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDailyPromptBanner(BuildContext context, bool isMm) {
    final prompt = getTodayPaliPrompt();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      margin: const EdgeInsets.fromLTRB(10, 4, 10, 2),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            colors.primaryContainer.withValues(alpha: 0.8),
            colors.secondaryContainer.withValues(alpha: 0.6),
          ],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.primary.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _isPromptExpanded = !_isPromptExpanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    color: colors.primary,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      isMm
                          ? 'နေ့စဉ် ပါဠိစကားဝိုင်း: ${prompt.paliMm}'
                          : 'Daily Pāḷi Prompt: ${prompt.paliRoman}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                  ),
                  Icon(
                    _isPromptExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: colors.onPrimaryContainer,
                  ),
                ],
              ),
            ),
          ),
          if (_isPromptExpanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${prompt.paliMm} · ${prompt.paliRoman}',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: colors.primary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isMm ? prompt.meaningMm : prompt.meaningEn,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: isMm ? 'အသံထွက် နားထောင်ရန်' : 'Listen',
                        icon: const Icon(Icons.volume_up_rounded, size: 20),
                        onPressed: () => TtsService.speakPali(prompt.paliRoman),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(
                        isMm ? 'နမူနာအဖြေ: ' : 'Suggested starter: ',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          prompt.starterPali,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontStyle: FontStyle.italic,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        onPressed: () {
                          _insertStarter(prompt.starterPali);
                        },
                        icon: const Icon(Icons.reply_rounded, size: 16),
                        label: Text(
                          isMm ? 'ဖြေကြားမည်' : 'Answer',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInteractiveMessageText(
    BuildContext context,
    ChatMessage message,
    bool isMm,
  ) {
    final displayText = _getDisplayText(message);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = displayText.split(RegExp(r'(\s+)'));

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final token in tokens)
          if (token.trim().isEmpty)
            const Text(' ')
          else
            InkWell(
              borderRadius: BorderRadius.circular(4),
              onTap: () => _showInstantWordCard(token),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 1.5,
                  vertical: 1,
                ),
                child: Text(
                  token,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    height: 1.45,
                    decoration: TextDecoration.underline,
                    decorationStyle: TextDecorationStyle.dotted,
                    decorationColor: colors.primary.withValues(alpha: 0.45),
                  ),
                ),
              ),
            ),
      ],
    );
  }

  Future<void> _confirmBlockUser(ChatMessage message) async {
    final isMm = widget.isMyanmar;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isMm ? 'အသုံးပြုသူကို ပိတ်ပင်မလား?' : 'Block user?'),
        content: Text(
          isMm
              ? '${message.senderName} ထံမှ စာများကို သင့်စာရင်းတွင် မမြင်ရတော့ပါ။'
              : 'You will no longer see messages from ${message.senderName}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(isMm ? 'မလုပ်ပါ' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(isMm ? 'ပိတ်ပင်မည်' : 'Block'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await PaliChatService.blockUser(message.senderId);
      if (!mounted) return;
      setState(() {
        _blockedUids.add(message.senderId);
      });
    }
  }

  Future<void> _reportMessageDialog(ChatMessage message) async {
    final isMm = widget.isMyanmar;
    final reasons = isMm
        ? ['မသင့်လျော်သော စကားလုံး', 'Spam / ကြော်ငြာ', 'အနှောင့်အယှက်ပေးခြင်း']
        : ['Inappropriate content', 'Spam / Advertising', 'Harassment'];
    String selected = reasons.first;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(isMm ? 'စာကို တိုင်ကြားရန်' : 'Report message'),
          content: RadioGroup<String>(
            groupValue: selected,
            onChanged: (value) {
              if (value != null) {
                setDialogState(() => selected = value);
              }
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final r in reasons)
                  RadioListTile<String>(
                    contentPadding: EdgeInsets.zero,
                    title: Text(r),
                    value: r,
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(isMm ? 'ပယ်ဖျက်မည်' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(isMm ? 'တိုင်ကြားမည်' : 'Report'),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true) {
      await PaliChatService.reportMessage(
        roomId: _selectedRoomId,
        message: message,
        reason: selected,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMm
                ? 'တိုင်ကြားချက်ကို လက်ခံရရှိပါပြီ။'
                : 'Thank you. Your report has been submitted.',
          ),
        ),
      );
    }
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _formatDateLabel(DateTime date, bool isMm) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = today.difference(target).inDays;
    if (diff == 0) return isMm ? 'ယနေ့' : 'Today';
    if (diff == 1) return isMm ? 'မနေ့က' : 'Yesterday';
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  String _currentScopeSubtitle(bool isMm) {
    switch (_scope) {
      case ChatScope.publicRoom:
        return isMm ? 'အများသုံး စကားပြောခန်း' : 'Public Chat Room';
      case ChatScope.directMessage:
        final partner = _pendingDmTargetName;
        if (partner != null && partner.isNotEmpty) {
          return isMm ? 'တစ်ဦးချင်း • $partner' : 'Direct • $partner';
        }
        return isMm ? 'တစ်ဦးချင်း စကားပြောခန်း' : 'Direct Messages';
      case ChatScope.privateRoom:
        if (_selectedPrivateCode != null) {
          return isMm
              ? 'ကိုယ်ပိုင်အခန်း • $_selectedPrivateCode'
              : 'Private • $_selectedPrivateCode';
        }
        return isMm ? 'ကိုယ်ပိုင်အခန်း' : 'Private Room';
    }
  }

  Future<void> _showRoomSwitcherSheet(BuildContext context, bool isMm) async {
    final myUid = PaliChatService.currentUid ?? '';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        var sheetScope = _scope;
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            final theme = Theme.of(sheetContext);
            final colors = theme.colorScheme;
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            isMm
                                ? 'စကားပြောခန်း ရွေးချယ်ရန်'
                                : 'Chat Rooms',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.pop(sheetContext),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ChoiceChip(
                            avatar: const Icon(Icons.public_rounded, size: 16),
                            label: Text(isMm ? 'အများသုံး' : 'Public'),
                            selected: sheetScope == ChatScope.publicRoom,
                            onSelected: (_) => setSheetState(
                              () => sheetScope = ChatScope.publicRoom,
                            ),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            avatar: const Icon(
                              Icons.person_outline_rounded,
                              size: 16,
                            ),
                            label: Text(isMm ? 'တစ်ဦးချင်း' : 'Direct'),
                            selected: sheetScope == ChatScope.directMessage,
                            onSelected: (_) => setSheetState(
                              () => sheetScope = ChatScope.directMessage,
                            ),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            avatar: const Icon(
                              Icons.lock_outline_rounded,
                              size: 16,
                            ),
                            label: Text(isMm ? 'ကိုယ်ပိုင်အခန်း' : 'Private'),
                            selected: sheetScope == ChatScope.privateRoom,
                            onSelected: (_) => setSheetState(
                              () => sheetScope = ChatScope.privateRoom,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (sheetScope == ChatScope.publicRoom)
                      ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        tileColor: _scope == ChatScope.publicRoom
                            ? colors.primaryContainer.withValues(alpha: 0.45)
                            : colors.surfaceContainerLow,
                        leading: const Icon(Icons.public_rounded),
                        title: Text(
                          isMm
                              ? 'အများသုံး ပါဠိစကားပြောခန်း'
                              : 'Public Pāḷi Chat Room',
                        ),
                        subtitle: Text(
                          isMm
                              ? 'အားလုံးနှင့်အတူ ပါဠိစကားပြောဆိုရန်'
                              : 'Practice Pāḷi openly with everyone',
                        ),
                        trailing: _scope == ChatScope.publicRoom
                            ? Icon(
                                Icons.check_circle_rounded,
                                color: colors.primary,
                              )
                            : null,
                        onTap: () {
                          setState(() {
                            _scope = ChatScope.publicRoom;
                            _replyTo = null;
                            _editingMessage = null;
                            _isCorrectionMode = false;
                            _messageLimit = _pageSize;
                          });
                          Navigator.pop(sheetContext);
                        },
                      )
                    else if (sheetScope == ChatScope.directMessage)
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 280),
                        child: StreamBuilder<List<DmRoomSummary>>(
                          stream: PaliChatService.watchMyDmRooms(),
                          builder: (context, snapshot) {
                            final dmRooms =
                                (snapshot.data ?? const <DmRoomSummary>[])
                                    .where(
                                      (d) =>
                                          !_blockedUids.contains(d.otherUid(myUid)),
                                    )
                                    .toList();
                            if (dmRooms.isEmpty && _selectedDmId == null) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                child: Text(
                                  isMm
                                      ? 'အများသုံးအခန်းထဲမှ မိတ်ဆွေတစ်ဦး၏ Menu (⋯) မှ "သီးသန့်စကားပြောရန်" ကို နှိပ်၍ စတင်နိုင်ပါသည်။'
                                      : 'Tap "Message privately" from any user menu (⋯) in Public rooms to start a 1-on-1 chat.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              );
                            }
                            return ListView(
                              shrinkWrap: true,
                              children: [
                                for (final dm in dmRooms)
                                  ListTile(
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    selected:
                                        _scope == ChatScope.directMessage &&
                                        _selectedDmId == dm.id,
                                    leading: Icon(
                                      dm.status == 'pending'
                                          ? Icons.mark_chat_unread_outlined
                                          : Icons.person_rounded,
                                    ),
                                    title: Text(dm.otherName(myUid)),
                                    subtitle: dm.status == 'pending'
                                        ? Text(
                                            isMm ? 'တောင်းဆိုမှု' : 'Pending',
                                            style: theme.textTheme.labelSmall,
                                          )
                                        : null,
                                    onTap: () {
                                      setState(() {
                                        _scope = ChatScope.directMessage;
                                        _selectedDmId = dm.id;
                                        _pendingDmTargetUid = dm.otherUid(myUid);
                                        _pendingDmTargetName = dm.otherName(myUid);
                                        _replyTo = null;
                                        _editingMessage = null;
                                        _isCorrectionMode = false;
                                        _messageLimit = _pageSize;
                                      });
                                      Navigator.pop(sheetContext);
                                    },
                                  ),
                              ],
                            );
                          },
                        ),
                      )
                    else
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton.tonalIcon(
                                  onPressed: () {
                                    Navigator.pop(sheetContext);
                                    _showCreatePrivateRoomDialog();
                                  },
                                  icon: const Icon(Icons.add_rounded, size: 18),
                                  label: Text(isMm ? 'အခန်းသစ်' : 'Create'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    Navigator.pop(sheetContext);
                                    _showJoinPrivateRoomDialog();
                                  },
                                  icon: const Icon(Icons.key_rounded, size: 18),
                                  label: Text(
                                    isMm ? 'ကုဒ်ဖြင့်ဝင်' : 'Join code',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 240),
                            child: StreamBuilder<List<PrivateRoomSummary>>(
                              stream: PaliChatService.watchMyPrivateRooms(),
                              builder: (context, snapshot) {
                                final privateRooms =
                                    snapshot.data ?? const <PrivateRoomSummary>[];
                                if (privateRooms.isEmpty) {
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    child: Text(
                                      isMm
                                          ? 'ကိုယ်ပိုင်အခန်းအသစ် ဖန်တီးပါ သို့မဟုတ် ၆ လုံးပါ ကုဒ်ဖြင့် ဝင်ရောက်ပါ။'
                                          : 'Create a new private room or join one with a 6-character code.',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                  );
                                }
                                return ListView(
                                  shrinkWrap: true,
                                  children: [
                                    for (final pr in privateRooms)
                                      ListTile(
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        selected:
                                            _scope == ChatScope.privateRoom &&
                                            _selectedPrivateCode == pr.code,
                                        leading: const Icon(Icons.lock_rounded),
                                        title: Text(pr.name),
                                        subtitle: Text(
                                          isMm
                                              ? 'အဖွဲ့ဝင် ${pr.memberUids.length} ဦး • ကုဒ်: ${pr.code}'
                                              : '${pr.memberUids.length} member(s) • Code: ${pr.code}',
                                        ),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              visualDensity:
                                                  VisualDensity.compact,
                                              tooltip: isMm
                                                  ? 'ကုဒ် Copy ကူးရန်'
                                                  : 'Copy code',
                                              icon: const Icon(
                                                Icons.copy_rounded,
                                                size: 18,
                                              ),
                                              onPressed: () async {
                                                await Clipboard.setData(
                                                  ClipboardData(text: pr.code),
                                                );
                                                if (!mounted) return;
                                                ScaffoldMessenger.of(
                                                  this.context,
                                                ).showSnackBar(
                                                  SnackBar(
                                                    content: Text(
                                                      isMm
                                                          ? 'ကုဒ် ${pr.code} ကို Copy ကူးပြီးပါပြီ။'
                                                          : 'Copied code ${pr.code}.',
                                                    ),
                                                  ),
                                                );
                                              },
                                            ),
                                            IconButton(
                                              visualDensity:
                                                  VisualDensity.compact,
                                              tooltip: pr.ownerUid == myUid
                                                  ? (isMm
                                                        ? 'အခန်းဖျက်မည်'
                                                        : 'Delete room')
                                                  : (isMm
                                                        ? 'အခန်းမှ ထွက်မည်'
                                                        : 'Leave room'),
                                              icon: const Icon(
                                                Icons.logout_rounded,
                                                size: 18,
                                              ),
                                              onPressed: () async {
                                                await PaliChatService
                                                    .leavePrivateRoom(pr.code);
                                                if (!mounted) return;
                                                setState(() {
                                                  if (_selectedPrivateCode ==
                                                      pr.code) {
                                                    _selectedPrivateCode = null;
                                                  }
                                                });
                                              },
                                            ),
                                          ],
                                        ),
                                        onTap: () {
                                          setState(() {
                                            _scope = ChatScope.privateRoom;
                                            _selectedPrivateCode = pr.code;
                                            _replyTo = null;
                                            _editingMessage = null;
                                            _isCorrectionMode = false;
                                            _messageLimit = _pageSize;
                                          });
                                          Navigator.pop(sheetContext);
                                        },
                                      ),
                                  ],
                                );
                              },
                            ),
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

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final room = _currentRoom;
    final activeRoomId = _activeRoomId;

    final body = Column(
      children: [
        // Daily Discussion Prompt Banner (public rooms)
        if (_scope == ChatScope.publicRoom)
          _buildDailyPromptBanner(context, isMm),
        if (_scope == ChatScope.directMessage && activeRoomId != null)
          StreamBuilder<List<DmRoomSummary>>(
            stream: PaliChatService.watchMyDmRooms(),
            builder: (context, snapshot) {
              DmRoomSummary? currentDm;
              for (final d in snapshot.data ?? const <DmRoomSummary>[]) {
                if (d.id == activeRoomId) {
                  currentDm = d;
                  break;
                }
              }
              final myUid = PaliChatService.currentUid;
              if (currentDm == null) return const SizedBox.shrink();
              if (currentDm.status == 'pending' &&
                  myUid != null &&
                  currentDm.initiatorUid != myUid) {
                return MaterialBanner(
                  backgroundColor: colors.secondaryContainer,
                  content: Text(
                    isMm
                        ? '${currentDm.otherName(myUid)} က သီးသန့်စကားပြောခွင့် တောင်းဆိုထားပါသည်။'
                        : '${currentDm.otherName(myUid)} wants to message you privately.',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => PaliChatService.respondToDmRequest(
                        dmId: currentDm!.id,
                        accept: false,
                      ),
                      child: Text(isMm ? 'ငြင်းပယ်မည်' : 'Decline'),
                    ),
                    FilledButton(
                      onPressed: () => PaliChatService.respondToDmRequest(
                        dmId: currentDm!.id,
                        accept: true,
                      ),
                      child: Text(isMm ? 'လက်ခံမည်' : 'Accept'),
                    ),
                  ],
                );
              }
              if (currentDm.status == 'declined') {
                return MaterialBanner(
                  backgroundColor: colors.errorContainer,
                  content: Text(
                    isMm
                        ? 'ဤသီးသန့်စကားပြောခန်း တောင်းဆိုမှုကို ပယ်ချထားပါသည်။'
                        : 'This direct message request was declined.',
                    style: TextStyle(
                      color: colors.onErrorContainer,
                      fontSize: 12.5,
                    ),
                  ),
                  actions: const [SizedBox.shrink()],
                );
              }
              return const SizedBox.shrink();
            },
          ),
        if (_authError != null)
          MaterialBanner(
            backgroundColor: colors.errorContainer,
            content: Text(
              _authError!,
              style: TextStyle(color: colors.onErrorContainer, fontSize: 12.5),
            ),
            actions: [
              TextButton(
                onPressed: _initChatState,
                child: Text(isMm ? 'ပြန်ကြိုးစားမည်' : 'Retry'),
              ),
            ],
          ),
        // Messages stream
        Expanded(
          child: activeRoomId == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _scope == ChatScope.directMessage
                              ? (isMm
                                    ? 'တစ်ဦးချင်း စကားပြောခန်းကို အပေါ်ညာဘက် "အခန်းများ" မှ ရွေးချယ်ပါ သို့မဟုတ် အများသုံးအခန်းမှ စတင်ပါ။'
                                    : 'Select a direct chat from "Rooms" above or start one from a Public room.')
                              : (isMm
                                    ? 'ကိုယ်ပိုင်အခန်းအသစ် ဖန်တီးပါ သို့မဟုတ် ၆ လုံးပါ ကုဒ်ဖြင့် ဝင်ရောက်ပါ။'
                                    : 'Create a new private room or join one with a 6-character code.'),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.tonalIcon(
                          onPressed: () =>
                              _showRoomSwitcherSheet(context, isMm),
                          icon: const Icon(Icons.forum_outlined, size: 18),
                          label: Text(
                            isMm
                                ? 'အခန်းများ ရွေးချယ်ရန်'
                                : 'Choose room',
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : Stack(
                  children: [
                    StreamBuilder<List<ChatMessage>>(
                      stream: PaliChatService.watchMessages(
                        activeRoomId,
                        scope: _scope,
                        limit: _messageLimit,
                      ),
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _friendlyChatError(snapshot.error!, isMm),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 12),
                                  OutlinedButton.icon(
                                    onPressed: _initChatState,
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
                        if (snapshot.connectionState ==
                                ConnectionState.waiting &&
                            !snapshot.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        final rawMessages =
                            snapshot.data ?? const <ChatMessage>[];
                        final messages = rawMessages
                            .where((m) => !_blockedUids.contains(m.senderId))
                            .toList();

                        if (messages.isEmpty) {
                          return Center(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _scope == ChatScope.publicRoom
                                        ? room.icon
                                        : (_scope == ChatScope.directMessage
                                              ? Icons.person_rounded
                                              : Icons.lock_rounded),
                                    size: 36,
                                    color: colors.primary.withValues(
                                      alpha: 0.6,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    isMm
                                        ? 'ပါဠိဘာသာဖြင့် ပထမဆုံး စတင်နှုတ်ဆက်လိုက်ပါ!'
                                        : 'Start the conversation in Pāḷi!',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    isMm
                                        ? 'အောက်ပါ စာရိုက်ကွက်မှ ပါဠိဘာသာဖြင့် စတင်နှုတ်ဆက်နိုင်ပါသည်။'
                                        : 'Write a greeting in Pāḷi below to start chatting.',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        final hasMore = rawMessages.length >= _messageLimit;
                        final offset = hasMore ? 1 : 0;
                        return ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                          itemCount: messages.length + offset,
                          itemBuilder: (context, index) {
                            if (hasMore && index == 0) {
                              return Center(
                                child: TextButton.icon(
                                  onPressed: () => setState(
                                    () => _messageLimit += _pageSize,
                                  ),
                                  icon: const Icon(
                                    Icons.history_rounded,
                                    size: 16,
                                  ),
                                  label: Text(
                                    isMm
                                        ? 'စာဟောင်းများ ထပ်ကြည့်ရန်'
                                        : 'Load older messages',
                                  ),
                                ),
                              );
                            }
                            final msgIndex = index - offset;
                            final msg = messages[msgIndex];
                            final showDateHeader =
                                msgIndex == 0 ||
                                !_isSameDay(
                                  messages[msgIndex - 1].createdAt,
                                  msg.createdAt,
                                );
                            return Column(
                              children: [
                                if (showDateHeader)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    child: Chip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(
                                        _formatDateLabel(msg.createdAt, isMm),
                                        style: theme.textTheme.labelSmall,
                                      ),
                                    ),
                                  ),
                                _buildMessageCard(context, msg, isMm),
                              ],
                            );
                          },
                        );
                      },
                    ),
                    if (_showScrollToBottom)
                      Positioned(
                        right: 12,
                        bottom: 12,
                        child: FloatingActionButton.small(
                          heroTag: 'chat_scroll_bottom',
                          tooltip: isMm ? 'အောက်ဆုံးသို့' : 'Scroll to bottom',
                          onPressed: () {
                            if (_scrollController.hasClients) {
                              _scrollController.animateTo(
                                _scrollController.position.maxScrollExtent,
                                duration: const Duration(milliseconds: 250),
                                curve: Curves.easeOut,
                              );
                            }
                          },
                          child: const Icon(Icons.keyboard_arrow_down_rounded),
                        ),
                      ),
                  ],
                ),
        ),
        // Composer area
        if (activeRoomId != null) _buildComposer(context, isMm),
      ],
    );
    final profileName = _displayName?.trim();
    final hasProfile = profileName != null && profileName.isNotEmpty;
    final initialChar = hasProfile
        ? profileName.characters.first.toUpperCase()
        : 'P';

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: isMm ? 'နောက်သို့' : 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (widget.onBack != null) {
              widget.onBack!();
            } else {
              Navigator.maybePop(context);
            }
          },
        ),
        titleSpacing: 0,
        title: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _promptDisplayName(force: true),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor: colors.primaryContainer,
                  child: hasProfile
                      ? Text(
                          initialChar,
                          style: TextStyle(
                            color: colors.onPrimaryContainer,
                            fontWeight: FontWeight.bold,
                          ),
                        )
                      : Icon(
                          Icons.person_rounded,
                          size: 18,
                          color: colors.onPrimaryContainer,
                        ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        hasProfile
                            ? profileName
                            : (isMm ? 'ပါဠိစကားပြောခန်း' : 'Pāḷi Chat'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        _currentScopeSubtitle(isMm),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () => _showRoomSwitcherSheet(context, isMm),
            icon: Icon(
              _scope == ChatScope.publicRoom
                  ? Icons.public_rounded
                  : (_scope == ChatScope.directMessage
                        ? Icons.person_outline_rounded
                        : Icons.lock_outline_rounded),
              size: 18,
            ),
            label: Text(isMm ? 'အခန်းများ' : 'Rooms'),
          ),
          IconButton(
            tooltip: isMm ? 'Profile နှင့် အမည်ပြောင်းရန်' : 'Profile & name',
            icon: const Icon(Icons.badge_outlined),
            onPressed: () => _promptDisplayName(force: true),
          ),
        ],
      ),
      body: body,
    );
  }

  Widget _buildMessageCard(
    BuildContext context,
    ChatMessage message,
    bool isMm,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final myUid = PaliChatService.currentUid;
    final isMine = myUid != null && message.senderId == myUid;
    final timeStr =
        '${message.createdAt.hour.toString().padLeft(2, '0')}:'
        '${message.createdAt.minute.toString().padLeft(2, '0')}';

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Card(
          elevation: 1,
          margin: const EdgeInsets.symmetric(vertical: 5),
          color: isMine
              ? colors.primaryContainer.withValues(alpha: 0.75)
              : colors.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Expanded(
                      child: Text(
                        message.senderName,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colors.primary,
                        ),
                      ),
                    ),
                    Text(
                      message.editedAt != null
                          ? '$timeStr • ${isMm ? 'ပြင်ထား' : 'edited'}'
                          : timeStr,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                if (message.replyToText != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: colors.surface.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(8),
                      border: Border(
                        left: BorderSide(
                          color: message.isCorrection
                              ? Colors.green.shade700
                              : colors.secondary,
                          width: 3,
                        ),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          message.isCorrection
                              ? (isMm
                                    ? '✏️ ပြင်ဆင်အကြံပြုချက် (${message.replyToSender ?? ''})'
                                    : '✏️ Correction for ${message.replyToSender ?? ''}')
                              : (message.replyToSender ?? ''),
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: message.isCorrection
                                ? Colors.green.shade800
                                : colors.secondary,
                          ),
                        ),
                        Text(
                          message.replyToText!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                _buildInteractiveMessageText(context, message, isMm),
                if (message.reactions.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final key in kPaliReactionKeys)
                        if ((message.reactions[key]?.length ?? 0) > 0)
                          InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              final roomId = _activeRoomId;
                              if (roomId == null) return;
                              PaliChatService.toggleReaction(
                                roomId: roomId,
                                messageId: message.id,
                                reactionKey: key,
                                scope: _scope,
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    (myUid != null &&
                                        (message.reactions[key]?.contains(
                                              myUid,
                                            ) ??
                                            false))
                                    ? colors.primaryContainer
                                    : colors.surface.withValues(alpha: 0.75),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: colors.outlineVariant,
                                ),
                              ),
                              child: Text(
                                '${_reactionEmoji(key)} ${message.reactions[key]!.length}',
                                style: theme.textTheme.labelSmall,
                              ),
                            ),
                          ),
                    ],
                  ),
                ],
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: isMm ? 'အသံနားထောင်ရန်' : 'Listen',
                      icon: const Icon(Icons.volume_up_rounded, size: 18),
                      onPressed: () =>
                          TtsService.speakPali(_getDisplayText(message)),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: isMm
                          ? 'စာလုံးဖလှယ်ရန် (မြန်မာ ⇄ Roman)'
                          : 'Toggle script (Myanmar ⇄ Roman)',
                      icon: Icon(
                        Icons.translate_rounded,
                        size: 18,
                        color: _toggledScriptMessageIds.contains(message.id)
                            ? colors.primary
                            : null,
                      ),
                      onPressed: () {
                        setState(() {
                          if (_toggledScriptMessageIds.contains(message.id)) {
                            _toggledScriptMessageIds.remove(message.id);
                          } else {
                            _toggledScriptMessageIds.add(message.id);
                          }
                        });
                      },
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: isMm
                          ? 'စကားလုံး အဓိပ္ပာယ်ကြည့်ရန်'
                          : 'Lookup words',
                      icon: const Icon(Icons.menu_book_outlined, size: 18),
                      onPressed: () => _showWordLookupSheet(message.text),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: isMm ? 'ပြန်ဖြေရန်' : 'Reply',
                      icon: const Icon(Icons.reply_rounded, size: 18),
                      onPressed: () {
                        setState(() {
                          _editingMessage = null;
                          _replyTo = message;
                          _isCorrectionMode = false;
                        });
                      },
                    ),
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_horiz_rounded, size: 18),
                      onSelected: (action) {
                        final roomId = _activeRoomId;
                        if (action.startsWith('react:')) {
                          if (roomId == null) return;
                          PaliChatService.toggleReaction(
                            roomId: roomId,
                            messageId: message.id,
                            reactionKey: action.substring(6),
                            scope: _scope,
                          );
                        } else if (action == 'correct') {
                          setState(() {
                            _editingMessage = null;
                            _replyTo = message;
                            _isCorrectionMode = true;
                            _messageController.text = message.text;
                          });
                        } else if (action == 'edit') {
                          setState(() {
                            _replyTo = null;
                            _isCorrectionMode = false;
                            _editingMessage = message;
                            _messageController.text = message.text;
                          });
                        } else if (action == 'dm') {
                          _openDirectMessage(
                            message.senderId,
                            message.senderName,
                          );
                        } else if (action == 'report') {
                          _reportMessageDialog(message);
                        } else if (action == 'block') {
                          _confirmBlockUser(message);
                        } else if (action == 'delete' && roomId != null) {
                          PaliChatService.deleteMessage(
                            roomId: roomId,
                            messageId: message.id,
                            scope: _scope,
                          );
                        }
                      },
                      itemBuilder: (context) {
                        final canEdit =
                            isMine &&
                            DateTime.now().difference(message.createdAt) <=
                                const Duration(minutes: 5);
                        return [
                          for (final key in kPaliReactionKeys)
                            PopupMenuItem(
                              value: 'react:$key',
                              child: Text(
                                '${_reactionEmoji(key)} ${_reactionLabel(key, isMm)}',
                              ),
                            ),
                          const PopupMenuDivider(),
                          PopupMenuItem(
                            value: 'correct',
                            child: Text(
                              isMm
                                  ? '✏️ ပြင်ဆင်အကြံပြုရန်'
                                  : '✏️ Suggest correction',
                            ),
                          ),
                          if (!isMine && _scope != ChatScope.directMessage)
                            PopupMenuItem(
                              value: 'dm',
                              child: Text(
                                isMm
                                    ? '💬 သီးသန့်စကားပြောရန်'
                                    : '💬 Message privately',
                              ),
                            ),
                          if (!isMine && _scope == ChatScope.publicRoom)
                            PopupMenuItem(
                              value: 'report',
                              child: Text(
                                isMm ? '🚩 တိုင်ကြားရန်' : '🚩 Report',
                              ),
                            ),
                          if (!isMine)
                            PopupMenuItem(
                              value: 'block',
                              child: Text(
                                isMm
                                    ? '🚫 အသုံးပြုသူကို ပိတ်ပင်ရန်'
                                    : '🚫 Block user',
                              ),
                            ),
                          if (canEdit)
                            PopupMenuItem(
                              value: 'edit',
                              child: Text(
                                isMm ? '📝 စာပြင်ဆင်ရန်' : '📝 Edit message',
                              ),
                            ),
                          if (isMine)
                            PopupMenuItem(
                              value: 'delete',
                              child: Text(isMm ? '🗑️ ဖျက်ရန်' : '🗑️ Delete'),
                            ),
                        ];
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _reactionEmoji(String key) => switch (key) {
    'sadhu' => '🙏',
    'helpful' => '✨',
    _ => '👍',
  };

  String _reactionLabel(String key, bool isMm) => switch (key) {
    'sadhu' => isMm ? 'သာဓု' : 'Sādhu',
    'helpful' => isMm ? 'အသုံးဝင်သည်' : 'Helpful',
    _ => isMm ? 'နှစ်သက်သည်' : 'Like',
  };

  Widget _buildComposer(BuildContext context, bool isMm) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          top: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.5)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_editingMessage != null)
              Container(
                color: colors.primaryContainer.withValues(alpha: 0.45),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    Icon(Icons.edit_rounded, size: 18, color: colors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isMm
                            ? 'စာပြင်ဆင်နေသည်: ${_editingMessage!.text}'
                            : 'Editing: ${_editingMessage!.text}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _messageController.clear();
                        setState(() => _editingMessage = null);
                      },
                    ),
                  ],
                ),
              ),
            if (_replyTo != null)
              Container(
                color: colors.secondaryContainer.withValues(alpha: 0.5),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    Icon(
                      _isCorrectionMode
                          ? Icons.edit_note_rounded
                          : Icons.reply_rounded,
                      size: 18,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _isCorrectionMode
                            ? (isMm
                                  ? 'ပြင်ဆင်အကြံပြုနေသည်: ${_replyTo!.text}'
                                  : 'Correcting: ${_replyTo!.text}')
                            : '${_replyTo!.senderName}: ${_replyTo!.text}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        setState(() {
                          _replyTo = null;
                          _isCorrectionMode = false;
                        });
                      },
                    ),
                  ],
                ),
              ),
            // Roman Pāḷi Quick Diacritic Toolbar
            SizedBox(
              height: 40,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                itemCount: kPaliDiacritics.length,
                itemBuilder: (context, index) {
                  final ch = kPaliDiacritics[index];
                  return Padding(
                    padding: const EdgeInsets.only(right: 6, top: 4, bottom: 4),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _insertTextAtCursor(ch),
                      child: Container(
                        width: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          ch,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: colors.primary,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 1000,
                      buildCounter:
                          (_, {
                            required currentLength,
                            required isFocused,
                            maxLength,
                          }) => null,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _handleSend(),
                      decoration: InputDecoration(
                        hintText: isMm
                            ? 'ပါဠိဘာသာဖြင့် ရေးသားပါ...'
                            : 'Write a message in Pāḷi...',
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    tooltip: isMm ? 'ပို့ရန်' : 'Send',
                    onPressed: _isSending ? null : _handleSend,
                    icon: _isSending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileSettingsResult {
  final String name;
  final bool allowDm;

  const _ProfileSettingsResult({required this.name, required this.allowDm});
}

class _DisplayNameDialog extends StatefulWidget {
  final String? initialName;
  final bool initialAllowDm;
  final String? uid;
  final bool isMyanmar;

  const _DisplayNameDialog({
    required this.initialName,
    required this.initialAllowDm,
    required this.uid,
    required this.isMyanmar,
  });

  @override
  State<_DisplayNameDialog> createState() => _DisplayNameDialogState();
}

class _DisplayNameDialogState extends State<_DisplayNameDialog> {
  late final TextEditingController _controller;
  late bool _allowDm;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName ?? '');
    _allowDm = widget.initialAllowDm;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final uid = widget.uid;
    return AlertDialog(
      title: Text(isMm ? 'သင့်အမည် ထည့်သွင်းပါ' : 'Set your display name'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            maxLength: 40,
            decoration: InputDecoration(
              hintText: isMm
                  ? 'ဥပမာ - မောင်မောင် / ဓမ္မသိင်္ဂီ'
                  : 'e.g. Dhammapāla',
              border: const OutlineInputBorder(),
            ),
          ),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text(
              isMm ? 'သီးသန့်စာ (DM) လက်ခံမည်' : 'Allow private messages',
              style: const TextStyle(fontSize: 13.5),
            ),
            value: _allowDm,
            onChanged: (v) => setState(() => _allowDm = v),
          ),
          if (uid != null && uid.length >= 8)
            Text(
              'ID: ${uid.substring(0, 8)}',
              style: Theme.of(context).textTheme.labelSmall,
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(isMm ? 'ပယ်ဖျက်မည်' : 'Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final val = _controller.text.trim();
            if (val.isNotEmpty) {
              Navigator.pop(
                context,
                _ProfileSettingsResult(name: val, allowDm: _allowDm),
              );
            }
          },
          child: Text(isMm ? 'သိမ်းဆည်းမည်' : 'Save'),
        ),
      ],
    );
  }
}
