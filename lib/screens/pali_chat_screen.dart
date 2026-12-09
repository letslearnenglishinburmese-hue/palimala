import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../app_data.dart';
import '../pali_transliteration.dart';
import '../remote_app_config.dart';
import '../services/pali_chat_service.dart';
import '../services/tts_service.dart';

class PaliChatScreen extends StatefulWidget {
  final bool isMyanmar;
  final String initialRoomId;
  final bool embedded;

  const PaliChatScreen({
    super.key,
    required this.isMyanmar,
    this.initialRoomId = 'general',
    this.embedded = false,
  });

  @override
  State<PaliChatScreen> createState() => _PaliChatScreenState();
}

class _PaliChatScreenState extends State<PaliChatScreen> {
  late String _selectedRoomId;
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  String? _displayName;
  Set<String> _blockedUids = {};
  ChatMessage? _replyTo;
  bool _isCorrectionMode = false;
  bool _isSending = false;
  bool _showQuickPhrases = true;
  String? _authError;

  // Smart Learning & Voice Note extensions
  AudioRecorder? _audioRecorder;
  AudioPlayer? _audioPlayer;
  bool _isRecording = false;
  int _recordingSeconds = 0;
  Timer? _recordingTimer;
  String? _currentlyPlayingMessageId;
  PlayerState _playerState = PlayerState.stopped;
  StreamSubscription? _playerStateSubscription;
  final Set<String> _toggledScriptMessageIds = {};
  bool _isPromptExpanded = false;
  int _composerTabIndex = 0; // 0 = Quick Phrases, 1 = Sentence Starters

  AudioRecorder get _recorder => _audioRecorder ??= AudioRecorder();
  AudioPlayer get _player => _audioPlayer ??= AudioPlayer();

  @override
  void initState() {
    super.initState();
    _selectedRoomId = widget.initialRoomId;
    unawaited(_initChatState());
    try {
      _playerStateSubscription = _player.onPlayerStateChanged.listen((state) {
        if (mounted) {
          setState(() {
            _playerState = state;
            if (state == PlayerState.completed || state == PlayerState.stopped) {
              _currentlyPlayingMessageId = null;
            }
          });
        }
      });
    } catch (_) {}
  }

  Future<void> _initChatState() async {
    String? name;
    Set<String> blocked = {};
    String? authErr;
    try {
      name = await PaliChatService.getSavedDisplayName();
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
    _scrollController.dispose();
    _recordingTimer?.cancel();
    _playerStateSubscription?.cancel();
    try {
      _audioRecorder?.dispose();
    } catch (_) {}
    try {
      _audioPlayer?.dispose();
    } catch (_) {}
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

  Future<void> _togglePlayAudio(ChatMessage message) async {
    if (message.audioBase64 == null) return;
    if (_currentlyPlayingMessageId == message.id &&
        _playerState == PlayerState.playing) {
      try {
        await _player.pause();
      } catch (_) {}
      setState(() => _playerState = PlayerState.paused);
      return;
    }
    try {
      final bytes = base64Decode(message.audioBase64!);
      setState(() {
        _currentlyPlayingMessageId = message.id;
        _playerState = PlayerState.playing;
      });
      await _player.play(BytesSource(bytes));
    } catch (e) {
      debugPrint('Error playing voice note: $e');
      if (mounted) {
        setState(() {
          _currentlyPlayingMessageId = null;
          _playerState = PlayerState.stopped;
        });
      }
    }
  }

  Future<void> _startRecording() async {
    try {
      final hasPermission = await _recorder.hasPermission();
      if (!hasPermission) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.isMyanmar
                  ? 'အသံသွင်းရန် မိုက်ခရိုဖုန်း ခွင့်ပြုချက် လိုအပ်ပါသည်။'
                  : 'Microphone permission is required to record audio.',
            ),
          ),
        );
        return;
      }
      final tempDir = await getTemporaryDirectory();
      final filePath =
          '${tempDir.path}/pali_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 32000,
          sampleRate: 22050,
        ),
        path: filePath,
      );
      setState(() {
        _isRecording = true;
        _recordingSeconds = 0;
      });
      _recordingTimer?.cancel();
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        setState(() => _recordingSeconds++);
        if (_recordingSeconds >= 15) {
          _stopAndSendRecording();
        }
      });
    } catch (e) {
      debugPrint('Failed to start recording: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.isMyanmar
                  ? 'အသံသွင်းခြင်း စတင်၍ မရပါ။'
                  : 'Could not start recording audio.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _cancelRecording() async {
    _recordingTimer?.cancel();
    try {
      await _recorder.stop();
    } catch (_) {}
    if (mounted) {
      setState(() {
        _isRecording = false;
        _recordingSeconds = 0;
      });
    }
  }

  Future<void> _stopAndSendRecording() async {
    _recordingTimer?.cancel();
    final duration = _recordingSeconds;
    String? path;
    try {
      path = await _recorder.stop();
    } catch (e) {
      debugPrint('Error stopping recording: $e');
    }
    if (mounted) {
      setState(() {
        _isRecording = false;
        _recordingSeconds = 0;
      });
    }
    if (path == null) return;
    final file = File(path);
    if (!await file.exists()) return;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return;
    final base64Audio = base64Encode(bytes);

    final name = await _promptDisplayName();
    if (name == null || name.isEmpty || !mounted) return;

    setState(() => _isSending = true);
    try {
      await PaliChatService.sendMessage(
        roomId: _selectedRoomId,
        text: _messageController.text.trim(),
        senderNameOverride: name,
        replyTo: _replyTo,
        isCorrection: _isCorrectionMode,
        audioBase64: base64Audio,
        audioDurationSec: duration > 0 ? duration : 1,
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
      final isMm = widget.isMyanmar;
      final errStr = _friendlyChatError(error, isMm);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMm ? 'အသံဖိုင် ပို့၍ မရပါ။ $errStr' : 'Audio not sent. $errStr',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<String?> _promptDisplayName({bool force = false}) async {
    if (!force && _displayName != null && _displayName!.isNotEmpty) {
      return _displayName;
    }
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _DisplayNameDialog(
        initialName: _displayName,
        isMyanmar: widget.isMyanmar,
      ),
    );
    if (result != null && result.isNotEmpty) {
      await PaliChatService.setSavedDisplayName(result);
      if (mounted) {
        setState(() => _displayName = result);
      }
    }
    return result;
  }

  Future<void> _handleSend() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isSending) return;
    final isMm = widget.isMyanmar;

    final name = await _promptDisplayName();
    if (name == null || name.isEmpty || !mounted) return;

    setState(() => _isSending = true);
    try {
      await PaliChatService.sendMessage(
        roomId: _selectedRoomId,
        text: text,
        senderNameOverride: name,
        replyTo: _replyTo,
        isCorrection: _isCorrectionMode,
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

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final room = _currentRoom;

    final body = Column(
      children: [
        if (widget.embedded)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _displayName != null
                      ? (isMm ? 'အမည်: $_displayName' : 'Name: $_displayName')
                      : (isMm ? 'အမည် မသတ်မှတ်ရသေးပါ' : 'No display name set'),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _promptDisplayName(force: true),
                  icon: const Icon(Icons.badge_outlined, size: 16),
                  label: Text(isMm ? 'အမည်ပြောင်းရန်' : 'Set name'),
                ),
              ],
            ),
          ),
        // Room selector bar
          Container(
            color: colors.surfaceContainerLow,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final r in kPaliChatRooms)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            avatar: Icon(r.icon, size: 16),
                            label: Text(isMm ? r.titleMm : r.titleEn),
                            selected: _selectedRoomId == r.id,
                            onSelected: (_) {
                              setState(() {
                                _selectedRoomId = r.id;
                                _replyTo = null;
                                _isCorrectionMode = false;
                              });
                            },
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isMm ? room.descriptionMm : room.descriptionEn,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          // Daily Discussion Prompt Banner
          _buildDailyPromptBanner(context, isMm),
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
            child: StreamBuilder<List<ChatMessage>>(
              stream: PaliChatService.watchMessages(_selectedRoomId),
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
                            label: Text(isMm ? 'ပြန်ကြိုးစားရန်' : 'Retry'),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final messages = (snapshot.data ?? const <ChatMessage>[])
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
                            room.icon,
                            size: 36,
                            color: colors.primary.withValues(alpha: 0.6),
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
                                ? 'အောက်ပါ အသင့်သုံး ပါဠိဝါကျများကို နှိပ်၍ စတင်နိုင်ပါသည်။'
                                : 'Tap any quick phrase below to say hello.',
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

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                  itemCount: messages.length,
                  itemBuilder: (context, index) =>
                      _buildMessageCard(context, messages[index], isMm),
                );
              },
            ),
          ),
          // Composer area
          _buildComposer(context, isMm),
        ],
      );
    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          isMm ? 'ပါဠိစကားပြောခန်း' : 'Pāḷi Community Chat',
        ),
        actions: [
          IconButton(
            tooltip: isMm ? 'အမည်ပြောင်းရန်' : 'Set display name',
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
                      timeStr,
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
                if (message.audioBase64 != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isMine
                          ? colors.surface.withValues(alpha: 0.6)
                          : colors.surfaceContainerHighest.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: colors.primary.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton.filledTonal(
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            _currentlyPlayingMessageId == message.id &&
                                    _playerState == PlayerState.playing
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: 20,
                          ),
                          onPressed: () => _togglePlayAudio(message),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              isMm ? 'ပါဠိ အသံဖိုင်တို' : 'Pāḷi Voice Note',
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              message.audioDurationSec != null
                                  ? '${message.audioDurationSec}s'
                                  : (isMm ? 'အသံဖိုင်' : 'Audio'),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 10),
                        Icon(
                          Icons.graphic_eq_rounded,
                          color: colors.primary,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                _buildInteractiveMessageText(context, message, isMm),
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
                          _replyTo = message;
                          _isCorrectionMode = false;
                        });
                      },
                    ),
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_horiz_rounded, size: 18),
                      onSelected: (action) {
                        if (action == 'correct') {
                          setState(() {
                            _replyTo = message;
                            _isCorrectionMode = true;
                            _messageController.text = message.text;
                          });
                        } else if (action == 'report') {
                          _reportMessageDialog(message);
                        } else if (action == 'block') {
                          _confirmBlockUser(message);
                        } else if (action == 'delete') {
                          PaliChatService.deleteMessage(
                            roomId: _selectedRoomId,
                            messageId: message.id,
                          );
                        }
                      },
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          value: 'correct',
                          child: Text(
                            isMm
                                ? '✏️ ပြင်ဆင်အကြံပြုရန်'
                                : '✏️ Suggest correction',
                          ),
                        ),
                        if (!isMine) ...[
                          PopupMenuItem(
                            value: 'report',
                            child: Text(isMm ? '🚩 တိုင်ကြားရန်' : '🚩 Report'),
                          ),
                          PopupMenuItem(
                            value: 'block',
                            child: Text(
                              isMm ? '🚫 အသုံးပြုသူကို ပိတ်ပင်ရန်' : '🚫 Block user',
                            ),
                          ),
                        ] else
                          PopupMenuItem(
                            value: 'delete',
                            child: Text(isMm ? '🗑️ ဖျက်ရန်' : '🗑️ Delete'),
                          ),
                      ],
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
            // Quick Phrases & Sentence Starters Tab Bar
            if (_showQuickPhrases) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 4, 10, 2),
                child: Row(
                  children: [
                    ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        isMm ? 'အသင့်သုံး ဝါကျတို' : 'Quick Phrases',
                        style: const TextStyle(fontSize: 11),
                      ),
                      selected: _composerTabIndex == 0,
                      onSelected: (_) => setState(() => _composerTabIndex = 0),
                    ),
                    const SizedBox(width: 6),
                    ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        isMm ? 'ဝါကျ စတင်ပုံစံများ' : 'Sentence Starters',
                        style: const TextStyle(fontSize: 11),
                      ),
                      selected: _composerTabIndex == 1,
                      onSelected: (_) => setState(() => _composerTabIndex = 1),
                    ),
                  ],
                ),
              ),
              if (_composerTabIndex == 0)
                SizedBox(
                  height: 44,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    itemCount: kPaliQuickPhrases.length,
                    itemBuilder: (context, index) {
                      final phrase = kPaliQuickPhrases[index];
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ActionChip(
                          visualDensity: VisualDensity.compact,
                          tooltip: isMm ? phrase.meaningMm : phrase.meaningEn,
                          label: Text(
                            phrase.pali,
                            style: const TextStyle(fontSize: 12),
                          ),
                          onPressed: () => _insertTextAtCursor(
                            _messageController.text.isEmpty
                                ? phrase.pali
                                : ' ${phrase.pali}',
                          ),
                        ),
                      );
                    },
                  ),
                )
              else
                SizedBox(
                  height: 44,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    itemCount: kPaliSentenceStarters.length,
                    itemBuilder: (context, index) {
                      final starter = kPaliSentenceStarters[index];
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ActionChip(
                          visualDensity: VisualDensity.compact,
                          tooltip: isMm ? starter.meaningMm : starter.meaningEn,
                          label: Text(
                            starter.template,
                            style: const TextStyle(fontSize: 12),
                          ),
                          onPressed: () => _insertStarter(starter.template),
                        ),
                      );
                    },
                  ),
                ),
            ],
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
              child: _isRecording
                  ? Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: colors.errorContainer.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: colors.error.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.fiber_manual_record,
                            color: colors.error,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${_recordingSeconds}s / 15s',
                            style: TextStyle(
                              color: colors.error,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              isMm
                                  ? 'အသံဖိုင် သွင်းနေပါသည်...'
                                  : 'Recording voice note...',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                          IconButton(
                            tooltip: isMm ? 'ပယ်ဖျက်မည်' : 'Cancel',
                            icon: const Icon(Icons.close_rounded),
                            onPressed: _cancelRecording,
                          ),
                          IconButton.filled(
                            tooltip: isMm ? 'အသံဖိုင် ပို့မည်' : 'Send audio',
                            icon: const Icon(Icons.send_rounded),
                            onPressed: _stopAndSendRecording,
                          ),
                        ],
                      ),
                    )
                  : Row(
                      children: [
                        IconButton(
                          tooltip: isMm
                              ? 'အသင့်သုံး ဝါကျများ'
                              : 'Quick phrases',
                          icon: Icon(
                            _showQuickPhrases
                                ? Icons.lightbulb_rounded
                                : Icons.lightbulb_outline_rounded,
                            color: _showQuickPhrases ? colors.primary : null,
                          ),
                          onPressed: () => setState(
                            () => _showQuickPhrases = !_showQuickPhrases,
                          ),
                        ),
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
                                }) =>
                                    null,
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
                        IconButton(
                          tooltip: isMm
                              ? 'အသံဖိုင် ပို့ရန်'
                              : 'Record voice note',
                          icon: Icon(Icons.mic_rounded, color: colors.primary),
                          onPressed: _startRecording,
                        ),
                        const SizedBox(width: 4),
                        IconButton.filled(
                          tooltip: isMm ? 'ပို့ရန်' : 'Send',
                          onPressed: _isSending ? null : _handleSend,
                          icon: _isSending
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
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

class _DisplayNameDialog extends StatefulWidget {
  final String? initialName;
  final bool isMyanmar;

  const _DisplayNameDialog({
    required this.initialName,
    required this.isMyanmar,
  });

  @override
  State<_DisplayNameDialog> createState() => _DisplayNameDialogState();
}

class _DisplayNameDialogState extends State<_DisplayNameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    return AlertDialog(
      title: Text(isMm ? 'သင့်အမည် ထည့်သွင်းပါ' : 'Set your display name'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 40,
        decoration: InputDecoration(
          hintText: isMm ? 'ဥပမာ - မောင်မောင် / ဓမ္မသိင်္ဂီ' : 'e.g. Dhammapāla',
          border: const OutlineInputBorder(),
        ),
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
              Navigator.pop(context, val);
            }
          },
          child: Text(isMm ? 'သိမ်းဆည်းမည်' : 'Save'),
        ),
      ],
    );
  }
}
