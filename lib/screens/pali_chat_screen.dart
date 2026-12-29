import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../app_data.dart';
import '../pali_name_helper.dart';
import '../pali_transliteration.dart';
import '../pali_validator.dart';
import '../remote_app_config.dart';
import '../services/chat_local_store.dart';
import '../services/haptic_service.dart';
import '../services/media_upload_service.dart';
import '../services/pali_ai_checker_service.dart';
import '../services/pali_chat_service.dart';
import '../services/pali_sticker_service.dart';
import '../services/notification_service.dart';
import '../services/tts_service.dart';
import '../widgets/dhamma_chat_wallpaper.dart';
import '../widgets/offline_status_banner.dart';
import '../widgets/pali_diacritic_bar.dart';
import '../widgets/pali_friends_sheet.dart';
import '../widgets/pali_image_attachment.dart';
import '../widgets/pali_moments_view.dart';
import '../widgets/pali_name_picker_sheet.dart';
import '../widgets/pali_poll_sheet.dart';
import '../widgets/pali_private_room_sheet.dart';
import '../widgets/pali_sticker_bubble.dart';
import '../widgets/pali_sticker_picker.dart';
import '../widgets/starred_messages_sheet.dart';
import '../widgets/tap_to_lookup_text.dart';
import 'chat_profile_screen.dart';
import 'pali_admin_console_screen.dart';
import 'pali_chat_onboarding_screen.dart';
import 'pali_chat_settings_screen.dart';

class PaliChatScreen extends StatefulWidget {
  static bool Function()? activeBackHandler;
  static final ValueNotifier<int?> requestedHubTab = ValueNotifier<int?>(null);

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

class _PaliChatScreenState extends State<PaliChatScreen>
    with WidgetsBindingObserver {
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
  Set<String> _mutedChatRoomIds = {};
  ChatMessage? _replyTo;
  ChatMessage? _editingMessage;
  bool _isCorrectionMode = false;
  bool _isSending = false;
  XFile? _pendingImage;
  Uint8List? _pendingImageBytes;
  bool _showScrollToBottom = false;
  final Map<String, List<ChatMessage>> _olderMessagesByRoom = {};
  final Map<String, bool> _hasMoreOlderByRoom = {};
  final Set<String> _loadingOlderRooms = {};
  String? _authError;

  final Set<String> _toggledScriptMessageIds = {};
  final Set<String> _expandedActionMessageIds = {};
  late PaliChatScript _preferredScript;
  String _paliLevel = 'beginner';
  int? _avatarColor;
  String? _avatarIcon;
  String? _avatarPhotoUrl;
  String _chatWallpaperTheme = 'cream';
  int _hubTab = 0; // 0 = Chats, 1 = Pāḷi Posts
  int _postsRefreshTick = 0;
  bool _autoDeleteNoticeDismissed = false;
  bool _showDiacriticBar = false;
  int _lastHandledFriendsSignal = 0;
  final ValueNotifier<String> _composerPreview = ValueNotifier<String>('');
  int _activeRoomSlowModeSeconds = 0;
  String? _cachedMessagesKey;
  Stream<List<ChatMessage>>? _cachedMessagesStream;
  String? _cachedTypingKey;
  Stream<List<String>>? _cachedTypingStream;
  String? _cachedSettingsRoomId;
  Stream<ChatRoomSettings>? _cachedSettingsStream;
  Stream<ChatSanction?>? _cachedSanctionStream;
  String? _cachedDmRoomId;
  Stream<DmRoomSummary?>? _cachedDmRoomStream;
  bool _forcedSignOutQueued = false;
  bool _promptedLegacyPaliName = false;

  void _clearCachedRoomStreams() {
    _cachedMessagesKey = null;
    _cachedMessagesStream = null;
    _cachedTypingKey = null;
    _cachedTypingStream = null;
    _cachedSettingsRoomId = null;
    _cachedSettingsStream = null;
    _cachedSanctionStream = null;
    _cachedDmRoomId = null;
    _cachedDmRoomStream = null;
    _messageKeys.clear();
  }

  Stream<DmRoomSummary?> _dmRoomStreamFor(String dmId) {
    if (_cachedDmRoomId != dmId || _cachedDmRoomStream == null) {
      _cachedDmRoomId = dmId;
      _cachedDmRoomStream = PaliChatService.watchDmRoom(dmId);
    }
    return _cachedDmRoomStream!;
  }

  Stream<List<ChatMessage>> _messagesStreamFor(
    ChatScope scope,
    String roomId,
    int limit,
  ) {
    final key = '${scope.name}:$roomId:$limit';
    if (_cachedMessagesKey != key || _cachedMessagesStream == null) {
      _cachedMessagesKey = key;
      _cachedMessagesStream = PaliChatService.watchMessages(
        roomId,
        scope: scope,
        limit: limit,
      );
    }
    return _cachedMessagesStream!;
  }

  Stream<List<String>> _typingStreamFor(ChatScope scope, String roomId) {
    final key = '${scope.name}:$roomId';
    if (_cachedTypingKey != key || _cachedTypingStream == null) {
      _cachedTypingKey = key;
      _cachedTypingStream = PaliChatService.watchTypingUsers(
        scope,
        roomId,
      );
    }
    return _cachedTypingStream!;
  }

  Stream<ChatRoomSettings> _roomSettingsStreamFor(String roomId) {
    if (_cachedSettingsRoomId != roomId || _cachedSettingsStream == null) {
      _cachedSettingsRoomId = roomId;
      _cachedSettingsStream = PaliChatService.watchRoomSettings(
        roomId,
      );
    }
    return _cachedSettingsStream!;
  }

  Stream<ChatSanction?> _mySanctionStream() {
    return _cachedSanctionStream ??= PaliChatService.watchMySanction();
  }
  int _unseenNewCount = 0;
  int _lastKnownMessageCount = 0;
  String? _lastKnownLatestId;
  String? _highlightedMessageId;
  final Map<String, GlobalKey> _messageKeys = {};
  bool _inChatRoom = false;
  bool _onboardingChecked = false;
  bool _needsOnboarding = false;
  String? _myAdminRole;
  StreamSubscription<String?>? _adminRoleSub;
  int _inboxFilter = 0; // 0 = All, 1 = Direct, 2 = Private
  Map<String, DateTime> _roomLastRead = {};
  bool _isSearchingMessages = false;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  Timer? _typingTimer;
  DateTime? _lastTypingSentAt;
  DateTime? _activeDmOtherReadAt;
  final Map<String, String> _lastMarkedReadMessageByRoom = {};
  String? _visibleLatestMessageId;
  String? _lastKnownStreamRoomKey;
  final Map<String, List<DmRoomSummary>> _olderDmRoomsByUser = {};
  final Map<String, List<PrivateRoomSummary>> _olderPrivateRoomsByUser = {};
  final Map<String, bool> _hasMoreDmRoomsByUser = {};
  final Map<String, bool> _hasMorePrivateRoomsByUser = {};
  final Set<String> _loadingInboxPages = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _selectedRoomId = widget.initialRoomId;
    _preferredScript = widget.isMyanmar
        ? PaliChatScript.myanmar
        : PaliChatScript.roman;
    _scrollController.addListener(_handleScroll);
    PaliChatScreen.activeBackHandler = _handleSystemBack;
    PaliChatScreen.requestedHubTab.addListener(_consumeRequestedHubTab);
    NotificationService.pendingChatTarget.addListener(
      _consumePendingChatNotification,
    );
    NotificationService.pendingFriendsSignal.addListener(
      _consumePendingFriendsSignal,
    );
    _consumeRequestedHubTab();
    unawaited(PaliChatService.loadHiddenDmRooms());
    unawaited(PaliChatService.loadChatUserSettings());
    unawaited(_initChatState());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _consumePendingChatNotification();
      _consumePendingFriendsSignal();
    });
  }

  void _consumePendingFriendsSignal() {
    final current = NotificationService.pendingFriendsSignal.value;
    if (current == _lastHandledFriendsSignal || !mounted) return;
    if (!_onboardingChecked || _needsOnboarding) return;
    _lastHandledFriendsSignal = current;
    PaliFriendsSheet.show(
      context,
      isMyanmar: widget.isMyanmar,
      formatName: _formatUserName,
      initialTabIndex: 1,
      onOpenProfile: (uid, name, profile) => _showUserProfileSheet(
        context,
        uid: uid,
        fallbackName: name,
        prefetched: profile,
        isMm: widget.isMyanmar,
      ),
      onStartDm: (uid, name) {
        _openDirectMessage(uid, name);
        setState(() => _inChatRoom = true);
      },
    );
  }

  void _consumePendingChatNotification() {
    final target = NotificationService.pendingChatTarget.value;
    if (target == null) return;
    if (!_onboardingChecked || _needsOnboarding) return;
    NotificationService.pendingChatTarget.value = null;
    if (!mounted) return;
    setState(() {
      _hubTab = 0;
      _clearCachedRoomStreams();
      _replyTo = null;
      _editingMessage = null;
      _isCorrectionMode = false;
      if (target.type == 'dm') {
        _scope = ChatScope.directMessage;
        _selectedDmId = target.roomId;
        _pendingDmTargetUid = target.senderUid.isNotEmpty
            ? target.senderUid
            : null;
        _pendingDmTargetName = target.senderName.isNotEmpty
            ? target.senderName
            : null;
      } else if (target.type == 'private_reply') {
        _scope = ChatScope.privateRoom;
        _selectedPrivateCode = target.roomId;
      } else {
        _scope = ChatScope.publicRoom;
        _selectedRoomId = target.roomId;
      }
      _inChatRoom = true;
    });
    NotificationService.setActiveChatRoom(_activeRoomId);
  }

  @override
  void didUpdateWidget(covariant PaliChatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isMyanmar != widget.isMyanmar) {
      _preferredScript = widget.isMyanmar
          ? PaliChatScript.myanmar
          : PaliChatScript.roman;
    }
  }

  void _consumeRequestedHubTab() {
    final target = PaliChatScreen.requestedHubTab.value;
    if (target == null) return;
    PaliChatScreen.requestedHubTab.value = null;
    if (!mounted) {
      _hubTab = target;
      _inChatRoom = false;
      _clearCachedRoomStreams();
      NotificationService.setActiveChatRoom(null);
      return;
    }
    setState(() {
      _hubTab = target;
      _inChatRoom = false;
      _clearCachedRoomStreams();
    });
    if (target == 1) {
      unawaited(PaliChatService.markPostsSeen());
    }
    NotificationService.setActiveChatRoom(null);
  }

  bool _handleSystemBack() {
    if (_inChatRoom) {
      setState(() {
        _inChatRoom = false;
        _clearCachedRoomStreams();
        _isSearchingMessages = false;
        _searchController.clear();
        _searchQuery = '';
      });
      NotificationService.setActiveChatRoom(null);
      return true;
    }
    return false;
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    // With `reverse: true`, pixels == 0.0 is the newest message at the bottom.
    final current = _scrollController.position.pixels;
    final shouldShow = current > 220;
    if ((shouldShow != _showScrollToBottom || (!shouldShow && _unseenNewCount > 0)) &&
        mounted) {
      setState(() {
        _showScrollToBottom = shouldShow;
        if (!shouldShow) _unseenNewCount = 0;
      });
    }
  }

  void _scrollToBottom({bool animated = true}) {
    if (!_scrollController.hasClients) return;
    // With `reverse: true`, offset 0.0 is always the latest message.
    const target = 0.0;
    if (animated) {
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    } else {
      _scrollController.jumpTo(target);
    }
    if (_unseenNewCount > 0 && mounted) {
      setState(() => _unseenNewCount = 0);
    }
  }

  void _jumpToMessage(String? targetId) {
    if (targetId == null || targetId.isEmpty) return;
    final key = _messageKeys[targetId];
    final ctx = key?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
        alignment: 0.3,
      );
      setState(() => _highlightedMessageId = targetId);
      Future.delayed(const Duration(milliseconds: 1500), () {
        if (mounted && _highlightedMessageId == targetId) {
          setState(() => _highlightedMessageId = null);
        }
      });
    } else {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.isMyanmar
                ? 'မူလစာကို စာဟောင်းများထဲတွင် ရှာဖွေရန် အပေါ်သို့ ရွှေ့ကြည့်ပါ။'
                : 'Scroll up and load older messages to view the original message.',
          ),
        ),
      );
    }
  }

  Future<void> _initChatState() async {
    final onboardingDone = await PaliChatService.isOnboardingCompleted();
    final needsEmailAuth =
        PaliChatService.isFirebaseReady &&
        !PaliChatService.hasVerifiedEmailSession;
    if (!mounted) return;
    if (!onboardingDone || needsEmailAuth) {
      setState(() {
        _onboardingChecked = true;
        _needsOnboarding = true;
        _inChatRoom = false;
        _clearCachedRoomStreams();
        _displayName = null;
      });
      return;
    }
    if (!_onboardingChecked) {
      setState(() {
        _onboardingChecked = true;
        _needsOnboarding = false;
      });
    }
    String? name;
    bool allowDm = true;
    Set<String> blocked = {};
    PaliChatScript script = widget.isMyanmar
        ? PaliChatScript.myanmar
        : PaliChatScript.roman;
    String level = 'beginner';
    int? avatarColor;
    String? avatarIcon;
    String? avatarPhotoUrl;
    String wallpaperTheme = 'cream';
    String? authErr;
    Map<String, DateTime> roomLastRead = {};
    Set<String> mutedChatRoomIds = {};
    try {
      name = await PaliChatService.getSavedDisplayName();
      allowDm = await PaliChatService.getAllowDm();
      blocked = await PaliChatService.getBlockedUserIds();
      script = await PaliChatService.getPreferredScript(
        defaultMyanmar: widget.isMyanmar,
      );
      level = await PaliChatService.getSavedPaliLevel();
      avatarColor = await PaliChatService.getSavedAvatarColor();
      avatarIcon = await PaliChatService.getSavedAvatarIcon();
      avatarPhotoUrl = await PaliChatService.getSavedAvatarPhotoUrl();
      wallpaperTheme = await PaliChatService.getChatWallpaperTheme();
      roomLastRead = await PaliChatService.getAllRoomLastRead();
    } on Object catch (error) {
      debugPrint('Could not load local chat settings: $error');
    }
    try {
      // Initialize and authenticate even when background Firebase setup has
      // not finished before the user opens chat.
      await PaliChatService.ensureSignedIn();
      unawaited(NotificationService.syncFcmToken());
      mutedChatRoomIds = await PaliChatService.getMutedChatRoomIds();
      unawaited(PaliChatService.syncPublicProfile(isOnline: true));
      await _adminRoleSub?.cancel();
      _adminRoleSub = PaliChatService.watchMyAdminRole().listen((role) {
        if (mounted && role != _myAdminRole) {
          setState(() => _myAdminRole = role);
        }
      });
    } on Object catch (error) {
      authErr = _friendlyChatError(error, widget.isMyanmar);
    }
    if (!mounted) return;
    setState(() {
      _onboardingChecked = true;
      _needsOnboarding = false;
      _displayName = name;
      _allowDm = allowDm;
      _blockedUids = blocked;
      _mutedChatRoomIds = mutedChatRoomIds;
      _preferredScript = script;
      _paliLevel = level;
      _avatarColor = avatarColor;
      _avatarIcon = avatarIcon;
      _avatarPhotoUrl = avatarPhotoUrl;
      _chatWallpaperTheme = wallpaperTheme;
      _roomLastRead = roomLastRead;
      _authError = authErr;
    });
    if (!_needsOnboarding) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _consumePendingChatNotification();
        _consumePendingFriendsSignal();
        _maybePromptLegacyPaliName();
      });
    }
  }

  Future<void> _maybePromptLegacyPaliName() async {
    if (_promptedLegacyPaliName || !mounted) return;
    if (!PaliChatService.hasVerifiedEmailSession) return;
    final current = (_displayName ?? '').trim();
    if (current.isEmpty) return;
    if (PaliNameHelper.validatePaliName(current).isValid) return;
    _promptedLegacyPaliName = true;
    final isMm = widget.isMyanmar;
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dlgCtx) => AlertDialog(
        title: Text(
          isMm
              ? 'ပါဠိနာမည် ပြောင်းလဲပေးပါ'
              : 'Update to a Pāḷi display name',
        ),
        content: Text(
          isMm
              ? 'နိုင်ငံတကာအသုံးပြုသူများအားလုံး ဖတ်ရှုနိုင်စေရန် အကောင့်နာမည်ကို ပါဠိနာမည်စစ်စစ်ဖြင့်သာ ထားရှိရန် သတ်မှတ်လိုက်ပါသည်။ (“$current” ကို ပါဠိနာမည်သစ်သို့ ပြောင်းလဲပေးပါ။)'
              : 'Pali Bank now requires pure Pāḷi display names so learners worldwide can read them in both scripts. Please update “$current” to a pure Pāḷi name.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx),
            child: Text(isMm ? 'နောက်မှ' : 'Later'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(dlgCtx);
              await _openChatProfile();
            },
            child: Text(isMm ? 'အခု ပြောင်းမည်' : 'Update now'),
          ),
        ],
      ),
    );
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
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      NotificationService.setActiveChatRoom(_inChatRoom ? _activeRoomId : null);
      unawaited(NotificationService.syncFcmToken());
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      NotificationService.setActiveChatRoom(null);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    PaliChatScreen.requestedHubTab.removeListener(_consumeRequestedHubTab);
    NotificationService.pendingChatTarget.removeListener(
      _consumePendingChatNotification,
    );
    NotificationService.pendingFriendsSignal.removeListener(
      _consumePendingFriendsSignal,
    );
    NotificationService.setActiveChatRoom(null);
    if (identical(PaliChatScreen.activeBackHandler, _handleSystemBack)) {
      PaliChatScreen.activeBackHandler = null;
    }
    _typingTimer?.cancel();
    final activeRoomId = _activeRoomId;
    if (_lastTypingSentAt != null && activeRoomId != null) {
      unawaited(
        PaliChatService.setTyping(
          scope: _scope,
          roomId: activeRoomId,
          isTyping: false,
        ),
      );
    }
    unawaited(_adminRoleSub?.cancel());
    unawaited(PaliChatService.setOnlineStatus(false));
    _composerPreview.dispose();
    _messageController.dispose();
    _searchController.dispose();
    _scrollController
      ..removeListener(_handleScroll)
      ..dispose();
    super.dispose();
  }

  final Map<String, DateTime> _unreadTrackedKeys = {};
  final Set<String> _knownUnreadKeys = {};
  int _lastSyncedUnreadCount = -1;

  void _syncUnreadChatBadge() {
    final nextCount = _knownUnreadKeys.length;
    if (nextCount == _lastSyncedUnreadCount) return;
    _lastSyncedUnreadCount = nextCount;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        PaliChatService.unreadChatCountNotifier.value = nextCount;
      }
    });
  }

  void _trackUnreadRoom(
    ChatScope scope,
    String roomId,
    DateTime lastMessageAt, {
    String? lastSenderId,
    bool emptyOwnInitiated = false,
  }) {
    final key = PaliChatService.roomReadKey(scope, roomId);
    _unreadTrackedKeys[key] = lastMessageAt;
    if (_isRoomUnread(
      scope,
      roomId,
      lastMessageAt,
      lastSenderId: lastSenderId,
      emptyOwnInitiated: emptyOwnInitiated,
    )) {
      _knownUnreadKeys.add(key);
    } else {
      _knownUnreadKeys.remove(key);
    }
  }

  Future<void> _markAllChatsRead(bool isMm) async {
    final keys = _unreadTrackedKeys.keys.toList();
    final now = DateTime.now();
    await PaliChatService.markAllRoomsReadLocal(keys);
    if (!mounted) return;
    setState(() {
      for (final k in keys) {
        _roomLastRead[k] = now;
      }
      _knownUnreadKeys.clear();
      _lastSyncedUnreadCount = 0;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isMm
              ? 'စကားပြောခန်းအားလုံးကို ဖတ်ပြီးသား မှတ်သားပြီးပါပြီ။'
              : 'All chats marked as read.',
        ),
      ),
    );
  }

  bool _isRoomUnread(
    ChatScope scope,
    String roomId,
    DateTime lastMessageAt, {
    String? lastSenderId,
    bool emptyOwnInitiated = false,
  }) {
    final myUid = PaliChatService.currentUid ?? '';
    if (lastSenderId != null &&
        lastSenderId.isNotEmpty &&
        myUid.isNotEmpty &&
        lastSenderId == myUid) {
      return false;
    }
    if (emptyOwnInitiated) {
      return false;
    }
    final lastRead = _roomLastRead[PaliChatService.roomReadKey(scope, roomId)];
    if (lastRead == null) {
      return scope == ChatScope.directMessage;
    }
    return lastMessageAt.isAfter(lastRead);
  }

  void _markActiveRoomRead(
    ChatScope scope,
    String roomId, {
    DateTime? messageTime,
  }) {
    NotificationService.setActiveChatRoom(roomId);
    final key = PaliChatService.roomReadKey(scope, roomId);
    final latestId = _visibleLatestMessageId;
    if (latestId == null || _lastMarkedReadMessageByRoom[key] == latestId) {
      return;
    }
    _lastMarkedReadMessageByRoom[key] = latestId;
    final now = DateTime.now();
    _roomLastRead[key] =
        (messageTime != null && messageTime.isAfter(now)) ? messageTime : now;
    _knownUnreadKeys.remove(key);
    _syncUnreadChatBadge();
    unawaited(
      PaliChatService.markRoomRead(scope, roomId, messageTime: messageTime),
    );
  }

  String _historyKey(ChatScope scope, String roomId) => '${scope.name}:$roomId';

  Future<void> _loadOlderMessages(
    ChatScope scope,
    String roomId,
    List<ChatMessage> visibleMessages,
  ) async {
    if (visibleMessages.isEmpty) return;
    final key = _historyKey(scope, roomId);
    if (_loadingOlderRooms.contains(key) || _hasMoreOlderByRoom[key] == false) {
      return;
    }
    final oldPixels = _scrollController.hasClients
        ? _scrollController.position.pixels
        : 0.0;
    final oldMaxExtent = _scrollController.hasClients
        ? _scrollController.position.maxScrollExtent
        : 0.0;
    setState(() => _loadingOlderRooms.add(key));
    try {
      final older = await PaliChatService.fetchOlderMessages(
        roomId: roomId,
        scope: scope,
        before: visibleMessages.first,
        limit: _pageSize,
      );
      if (!mounted) return;
      final existingIds = {
        ...?_olderMessagesByRoom[key]?.map((message) => message.id),
        ...visibleMessages.map((message) => message.id),
      };
      setState(() {
        _olderMessagesByRoom[key] = [
          ...older.where((message) => !existingIds.contains(message.id)),
          ...?_olderMessagesByRoom[key],
        ];
        _hasMoreOlderByRoom[key] = older.length >= _pageSize;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scrollController.hasClients || !mounted) return;
        final addedExtent =
            _scrollController.position.maxScrollExtent - oldMaxExtent;
        _scrollController.jumpTo(
          (oldPixels + addedExtent).clamp(
            0.0,
            _scrollController.position.maxScrollExtent,
          ),
        );
      });
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyChatError(error, widget.isMyanmar))),
      );
    } finally {
      if (mounted) setState(() => _loadingOlderRooms.remove(key));
    }
  }

  Future<void> _loadOlderDmRooms(String uid, DmRoomSummary before) async {
    final key = 'dm:$uid';
    if (_loadingInboxPages.contains(key) || _hasMoreDmRoomsByUser[key] == false) {
      return;
    }
    setState(() => _loadingInboxPages.add(key));
    try {
      final page = await PaliChatService.fetchOlderDmRooms(before: before);
      if (!mounted) return;
      final known = {
        for (final room in _olderDmRoomsByUser[uid] ?? const <DmRoomSummary>[])
          room.id,
      };
      setState(() {
        _olderDmRoomsByUser[uid] = [
          ...?_olderDmRoomsByUser[uid],
          ...page.where((room) => !known.contains(room.id)),
        ];
        _hasMoreDmRoomsByUser[key] = page.length >= 50;
      });
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyChatError(error, widget.isMyanmar))),
      );
    } finally {
      if (mounted) setState(() => _loadingInboxPages.remove(key));
    }
  }

  Future<void> _loadOlderPrivateRooms(
    String uid,
    PrivateRoomSummary before,
  ) async {
    final key = 'private:$uid';
    if (_loadingInboxPages.contains(key) ||
        _hasMorePrivateRoomsByUser[key] == false) {
      return;
    }
    setState(() => _loadingInboxPages.add(key));
    try {
      final page = await PaliChatService.fetchOlderPrivateRooms(before: before);
      if (!mounted) return;
      final known = {
        for (final room
            in _olderPrivateRoomsByUser[uid] ?? const <PrivateRoomSummary>[])
          room.code,
      };
      setState(() {
        _olderPrivateRoomsByUser[uid] = [
          ...?_olderPrivateRoomsByUser[uid],
          ...page.where((room) => !known.contains(room.code)),
        ];
        _hasMorePrivateRoomsByUser[key] = page.length >= 50;
      });
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyChatError(error, widget.isMyanmar))),
      );
    } finally {
      if (mounted) setState(() => _loadingInboxPages.remove(key));
    }
  }

  Future<void> _toggleChatRoomMute(String roomId) async {
    final muted = !_mutedChatRoomIds.contains(roomId);
    try {
      await PaliChatService.setChatRoomMuted(roomId, muted);
      if (!mounted) return;
      setState(() {
        if (muted) {
          _mutedChatRoomIds.add(roomId);
        } else {
          _mutedChatRoomIds.remove(roomId);
        }
      });
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyChatError(error, widget.isMyanmar))),
      );
    }
  }

  Future<void> _showFindPeopleSheet(BuildContext context, bool isMm) async {
    final searchCtrl = TextEditingController();
    List<PublicUserProfile> results = const [];
    var loading = true;
    var initialized = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          if (!initialized) {
            initialized = true;
            PaliChatService.searchPublicProfiles('').then((list) {
              if (!ctx.mounted) return;
              setSheetState(() {
                results = list;
                loading = false;
              });
            }).catchError((_) {
              if (!ctx.mounted) return;
              setSheetState(() => loading = false);
            });
          }
          final theme = Theme.of(ctx);
          final colors = theme.colorScheme;
          return SafeArea(
            child: SizedBox(
              height: MediaQuery.sizeOf(ctx).height * 0.72,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isMm ? 'မိတ်ဆွေရှာဖွေရန်' : 'Find People',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: searchCtrl,
                      decoration: InputDecoration(
                        hintText: isMm
                            ? 'အမည်ဖြင့် ရှာဖွေပါ...'
                            : 'Search by name...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onChanged: (q) async {
                        setSheetState(() => loading = true);
                        try {
                          final list =
                              await PaliChatService.searchPublicProfiles(q);
                          if (!ctx.mounted) return;
                          setSheetState(() {
                            results = list;
                            loading = false;
                          });
                        } catch (_) {
                          if (!ctx.mounted) return;
                          setSheetState(() => loading = false);
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: loading
                          ? const Center(child: CircularProgressIndicator())
                          : results.isEmpty
                          ? Center(
                              child: Text(
                                isMm
                                    ? 'အသုံးပြုသူ မတွေ့ပါ။'
                                    : 'No users found.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            )
                          : ListView.separated(
                              itemCount: results.length,
                              separatorBuilder: (_, _) =>
                                  const Divider(height: 1),
                              itemBuilder: (_, i) {
                                final u = results[i];
                                if (_blockedUids.contains(u.uid)) {
                                  return const SizedBox.shrink();
                                }
                                final name = _formatUserName(u.displayName);
                                return ListTile(
                                  leading: buildPaliAvatar(
                                    context: ctx,
                                    name: name,
                                    avatarIcon: u.avatarIcon,
                                    avatarColor: u.avatarColor,
                                    avatarPhotoUrl: u.avatarPhotoUrl,
                                    radius: 20,
                                    isOnline: u.isActivelyOnline,
                                  ),
                                  title: Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      if (u.isTeacher) ...[
                                        const SizedBox(width: 4),
                                        Icon(
                                          Icons.verified_rounded,
                                          size: 16,
                                          color: colors.primary,
                                        ),
                                      ],
                                    ],
                                  ),
                                  subtitle: Text(
                                    u.bio.isNotEmpty
                                        ? _formatTextForScript(u.bio)
                                        : _levelLabel(u.paliLevel, isMm),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  trailing: u.allowDm
                                      ? FilledButton.tonal(
                                          onPressed: () {
                                            Navigator.pop(sheetCtx);
                                            _openDirectMessage(
                                              u.uid,
                                              u.displayName,
                                            );
                                            setState(() => _inChatRoom = true);
                                          },
                                          child: Text(
                                            isMm ? 'စာပို့မည်' : 'Message',
                                          ),
                                        )
                                      : Text(
                                          isMm ? 'DM ပိတ်ထား' : 'DMs off',
                                          style: theme.textTheme.labelSmall,
                                        ),
                                );
                              },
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
    searchCtrl.dispose();
  }

  String _levelLabel(String level, bool isMm) =>
      paliRankMeta(level).label(isMm);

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

  String _formatTextForScript(String text) {
    if (text.trim().isEmpty) return text;
    return PaliTransliteration.convertScript(
      text,
      toMyanmar: _preferredScript == PaliChatScript.myanmar,
      capitalizeSentences: true,
    );
  }

  String _formatUserName(String rawName) =>
      PaliNameHelper.formatForScript(rawName, toMyanmar: widget.isMyanmar);

  String _getDisplayText(ChatMessage message) {
    final text = message.text;
    // Private rooms preserve the exact language/script typed by the sender
    // (Myanmar, English, Sinhala, Pāḷi, etc.) with zero auto-transliteration.
    if (_scope == ChatScope.privateRoom) {
      return text;
    }
    final isToggled = _toggledScriptMessageIds.contains(message.id);
    final targetScript = isToggled
        ? (_preferredScript == PaliChatScript.myanmar
              ? PaliChatScript.roman
              : PaliChatScript.myanmar)
        : _preferredScript;
    return PaliTransliteration.convertScript(
      text,
      toMyanmar: targetScript == PaliChatScript.myanmar,
      capitalizeSentences: true,
    );
  }

  Future<void> _openChatProfile() async {
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => ChatProfileScreen(isMyanmar: widget.isMyanmar),
      ),
    );
    if (updated == true && mounted) {
      await _initChatState();
    }
  }

  Future<void> _openChatSettings(bool isMm) async {
    final signedOut = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => PaliChatSettingsScreen(
          isMyanmar: isMm,
          onOpenProfile: _openChatProfile,
          onSignedOut: () async {
            if (!mounted) return;
            setState(() {
              _needsOnboarding = true;
              _inChatRoom = false;
              _clearCachedRoomStreams();
            });
          },
          onSettingsChanged: () async {
            final script = await PaliChatService.getPreferredScript();
            final blocked = await PaliChatService.getBlockedUserIds();
            if (!mounted) return;
            setState(() {
              _preferredScript = script;
              _blockedUids = blocked;
            });
          },
        ),
      ),
    );
    if (signedOut == true && mounted) {
      await _initChatState();
    }
  }

  Widget _buildUnifiedRecentChatsCard(
    BuildContext context,
    String myUid,
    bool isMm,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: colors.outlineVariant.withValues(alpha: 0.72),
          width: 1,
        ),
      ),
      child: ValueListenableBuilder<Map<String, int>>(
        valueListenable: PaliChatService.hiddenDmTimestamps,
        builder: (context, hiddenMap, _) => StreamBuilder<List<DmRoomSummary>>(
          stream: PaliChatService.watchMyDmRooms(),
          builder: (context, dmSnap) => StreamBuilder<List<PrivateRoomSummary>>(
            stream: PaliChatService.watchMyPrivateRooms(),
            builder: (context, prSnap) {
              final dms = (dmSnap.data ?? const <DmRoomSummary>[]).where((d) {
                if (_blockedUids.contains(d.otherUid(myUid))) return false;
                final hiddenAt = hiddenMap[d.id];
                if (hiddenAt != null &&
                    d.lastMessageAt.millisecondsSinceEpoch <= hiddenAt) {
                  return false;
                }
                return true;
              }).toList();
              final privates = prSnap.data ?? const <PrivateRoomSummary>[];

              final entries = <({DateTime at, DmRoomSummary? dm, PrivateRoomSummary? pr})>[
                for (final d in dms) (at: d.lastMessageAt, dm: d, pr: null),
                for (final p in privates) (at: p.lastMessageAt, dm: null, pr: p),
              ]..sort((a, b) => b.at.compareTo(a.at));
              for (final d in dms) {
                _trackUnreadRoom(
                  ChatScope.directMessage,
                  d.id,
                  d.lastMessageAt,
                  lastSenderId: d.lastSenderId,
                  emptyOwnInitiated:
                      d.lastMessage.isEmpty && d.initiatorUid == myUid,
                );
              }
              for (final p in privates) {
                _trackUnreadRoom(
                  ChatScope.privateRoom,
                  p.code,
                  p.lastMessageAt,
                  lastSenderId: p.lastSenderId,
                  emptyOwnInitiated:
                      p.lastMessage.isEmpty && p.ownerUid == myUid,
                );
              }
              _syncUnreadChatBadge();

              if (entries.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    isMm
                        ? 'မိတ်ဆွေတစ်ဦးနှင့် သီးသန့်စကားပြောရန် သို့မဟုတ် ညာဘက်အောက် (+) ခလုတ်မှ ကိုယ်ပိုင်အခန်း ဖန်တီးနိုင်ပါသည်။'
                        : 'Start a 1-on-1 chat with a friend or tap (+) to create a private study room.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                );
              }

              return Column(
                children: [
                  for (var i = 0; i < entries.length; i++) ...[
                    if (i > 0) const Divider(height: 1, indent: 68),
                    if (entries[i].dm != null) ...[
                      Builder(
                        builder: (context) {
                          final dm = entries[i].dm!;
                          final unread = _isRoomUnread(
                            ChatScope.directMessage,
                            dm.id,
                            dm.lastMessageAt,
                            lastSenderId: dm.lastSenderId,
                            emptyOwnInitiated:
                                dm.lastMessage.isEmpty &&
                                dm.initiatorUid == myUid,
                          );
                          return ListTile(
                            leading: PaliLiveAvatar(
                              uid: dm.otherUid(myUid),
                              name: _formatUserName(dm.otherName(myUid)),
                              radius: 21,
                            ),
                            title: PaliLiveNameText(
                              uid: dm.otherUid(myUid),
                              fallback: dm.otherName(myUid),
                              formatName: _formatUserName,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              dm.lastMessage.isNotEmpty
                                  ? _formatTextForScript(dm.lastMessage)
                                  : (dm.status == 'pending'
                                        ? (isMm ? 'တောင်းဆိုမှု' : 'Pending request')
                                        : ''),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${dm.lastMessageAt.hour.toString().padLeft(2, '0')}:'
                                  '${dm.lastMessageAt.minute.toString().padLeft(2, '0')}',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: unread
                                        ? colors.primary
                                        : colors.onSurfaceVariant,
                                    fontWeight: unread ? FontWeight.bold : null,
                                  ),
                                ),
                                if (unread)
                                  Container(
                                    margin: const EdgeInsets.only(top: 4),
                                    width: 9,
                                    height: 9,
                                    decoration: BoxDecoration(
                                      color: colors.primary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                              ],
                            ),
                            onTap: () {
                              _markActiveRoomRead(ChatScope.directMessage, dm.id);
                              setState(() {
                                _scope = ChatScope.directMessage;
                                _selectedDmId = dm.id;
                                _pendingDmTargetUid = dm.otherUid(myUid);
                                _pendingDmTargetName = dm.otherName(myUid);
                                _activeDmOtherReadAt = dm.otherLastReadAt(myUid);
                                _inChatRoom = true;
                                _replyTo = null;
                                _editingMessage = null;
                                _isCorrectionMode = false;
                                _lastKnownLatestId = null;
                                _unseenNewCount = 0;
                              });
                            },
                            onLongPress: () => _showDmOptionsSheet(
                              dm,
                              myUid,
                              isMm,
                            ),
                          );
                        },
                      ),
                    ] else if (entries[i].pr != null) ...[
                      Builder(
                        builder: (context) {
                          final pr = entries[i].pr!;
                          final unread = _isRoomUnread(
                            ChatScope.privateRoom,
                            pr.code,
                            pr.lastMessageAt,
                            lastSenderId: pr.lastSenderId,
                            emptyOwnInitiated:
                                pr.lastMessage.isEmpty && pr.ownerUid == myUid,
                          );
                          return ListTile(
                            leading: CircleAvatar(
                              radius: 21,
                              backgroundColor: colors.tertiaryContainer,
                              backgroundImage:
                                  pr.photoUrl != null &&
                                      pr.photoUrl!.startsWith('https://')
                                  ? NetworkImage(pr.photoUrl!)
                                  : null,
                              child:
                                  pr.photoUrl != null &&
                                      pr.photoUrl!.startsWith('https://')
                                  ? null
                                  : Icon(
                                      Icons.lock_outline_rounded,
                                      color: colors.onTertiaryContainer,
                                    ),
                            ),
                            title: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    pr.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.tertiaryContainer.withValues(
                                      alpha: 0.7,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    isMm ? 'ကိုယ်ပိုင်' : 'Private',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: colors.onTertiaryContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            subtitle: Text(
                              pr.lastMessage.isNotEmpty
                                  ? pr.lastMessage
                                  : (isMm
                                        ? 'အဖွဲ့ဝင် ${pr.memberUids.length} ဦး'
                                        : '${pr.memberUids.length} member(s)'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${pr.lastMessageAt.hour.toString().padLeft(2, '0')}:'
                                  '${pr.lastMessageAt.minute.toString().padLeft(2, '0')}',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: unread
                                        ? colors.primary
                                        : colors.onSurfaceVariant,
                                    fontWeight: unread ? FontWeight.bold : null,
                                  ),
                                ),
                                if (unread)
                                  Container(
                                    margin: const EdgeInsets.only(top: 4),
                                    width: 9,
                                    height: 9,
                                    decoration: BoxDecoration(
                                      color: colors.primary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                              ],
                            ),
                            onTap: () {
                              _markActiveRoomRead(ChatScope.privateRoom, pr.code);
                              setState(() {
                                _scope = ChatScope.privateRoom;
                                _selectedPrivateCode = pr.code;
                                _inChatRoom = true;
                                _replyTo = null;
                                _editingMessage = null;
                                _isCorrectionMode = false;
                                _lastKnownLatestId = null;
                                _unseenNewCount = 0;
                              });
                            },
                          );
                        },
                      ),
                    ],
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _togglePreferredScript() async {
    final next = _preferredScript == PaliChatScript.myanmar
        ? PaliChatScript.roman
        : PaliChatScript.myanmar;
    await PaliChatService.setPreferredScript(next);
    if (!mounted) return;
    setState(() {
      _preferredScript = next;
      _toggledScriptMessageIds.clear();
    });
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
    });
  }

  Future<void> _showCreatePrivateRoomDialog() async {
    final isMm = widget.isMyanmar;
    final controller = TextEditingController();
    final roomName = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isMm ? 'ကိုယ်ပိုင်အခန်း ဖန်တီးရန်' : 'Create private room'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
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
            const SizedBox(height: 4),
            Text(
              isMm
                  ? 'ကိုယ်ပိုင်အခန်းများတွင် မိမိနှစ်သက်ရာ ဘာသာစကားဖြင့် လွတ်လပ်စွာ ရေးသားနိုင်ပါသည်။'
                  : 'Private rooms allow free discussion in any language.',
              style: Theme.of(dialogContext).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(isMm ? 'ပယ်ဖျက်မည်' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final val = controller.text.trim();
              if (val.isNotEmpty) {
                Navigator.pop(dialogContext, val);
              }
            },
            child: Text(isMm ? 'ဖန်တီးမည်' : 'Create'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (roomName == null || roomName.isEmpty || !mounted) return;
    try {
      final created = await PaliChatService.createPrivateRoom(
        roomName,
        paliOnly: false,
      );
      if (!mounted) return;
      setState(() {
        _scope = ChatScope.privateRoom;
        _selectedPrivateCode = created.code;
        _inChatRoom = true;
        _replyTo = null;
        _editingMessage = null;
        _isCorrectionMode = false;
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
        _inChatRoom = true;
        _replyTo = null;
        _editingMessage = null;
        _isCorrectionMode = false;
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
    if (force) {
      await _openChatProfile();
      return _displayName;
    }
    final result = await showDialog<_ProfileSettingsResult>(
      context: context,
      builder: (dialogContext) => _DisplayNameDialog(
        initialName: _displayName,
        initialAllowDm: _allowDm,
        initialScript: _preferredScript,
        initialLevel: _paliLevel,
        initialAvatarColor: _avatarColor,
        uid: PaliChatService.currentUid,
        isMyanmar: widget.isMyanmar,
      ),
    );
    if (result != null && result.name.isNotEmpty) {
      await PaliChatService.setSavedDisplayName(result.name);
      await PaliChatService.setAllowDm(result.allowDm);
      await PaliChatService.setPreferredScript(result.preferredScript);
      await PaliChatService.setSavedPaliLevel(result.paliLevel);
      await PaliChatService.setSavedAvatarColor(result.avatarColor);
      if (mounted) {
        setState(() {
          _displayName = result.name;
          _allowDm = result.allowDm;
          _preferredScript = result.preferredScript;
          _paliLevel = result.paliLevel;
          _avatarColor = result.avatarColor;
          _toggledScriptMessageIds.clear();
        });
      }
      return result.name;
    }
    return null;
  }

  Future<void> _pickChatImage({
    ImageSource source = ImageSource.gallery,
  }) async {
    final picked = await MediaUploadService.pickImage(source: source);
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    setState(() {
      _pendingImage = picked;
      _pendingImageBytes = bytes;
    });
  }

  Future<void> _sendSticker(PaliSticker sticker) async {
    final roomId = _activeRoomId;
    if (roomId == null || _isSending) return;
    final isMm = widget.isMyanmar;
    HapticService.light();
    unawaited(PaliStickerService.recordRecentSticker(sticker.id));
    setState(() => _isSending = true);
    try {
      await PaliChatService.sendMessage(
        roomId: roomId,
        text: isMm ? sticker.paliMm : sticker.paliRoman,
        stickerId: sticker.id,
        scope: _scope,
        senderNameOverride: _displayName,
        senderRole: _myAdminRole,
        replyTo: _replyTo,
        dmTargetUid: _pendingDmTargetUid,
        dmTargetName: _pendingDmTargetName,
        slowModeSeconds: _activeRoomSlowModeSeconds,
      );
      if (mounted) {
        setState(() {
          _replyTo = null;
          _isCorrectionMode = false;
        });
        _scrollToBottom();
      }
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyChatError(error, isMm))),
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _showComposerAttachSheet(bool isMm) async {
    final isPrivate = _scope == ChatScope.privateRoom;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_editingMessage == null)
                ListTile(
                  leading: const Icon(Icons.mood_rounded),
                  title: Text(
                    isMm ? 'ပါဠိစတစ်ကာများ' : 'Pāḷi Stickers',
                  ),
                  subtitle: Text(
                    isMm
                        ? 'ဒေါင်းလုဒ်ဆွဲ၍ Offline သုံးနိုင်သည်'
                        : 'Download once & use offline',
                    style: const TextStyle(fontSize: 12),
                  ),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    PaliStickerPickerSheet.show(
                      context,
                      isMyanmar: isMm,
                      onSelectSticker: (s) => unawaited(_sendSticker(s)),
                    );
                  },
                ),
              if (MediaUploadService.isImageUploadEnabled &&
                  _editingMessage == null) ...[
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: Text(
                    isMm ? 'ဓာတ်ပုံ ရွေးချယ်ရန်' : 'Photo from gallery',
                  ),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    unawaited(_pickChatImage(source: ImageSource.gallery));
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.photo_camera_outlined),
                  title: Text(isMm ? 'ကင်မရာဖြင့် ရိုက်ရန်' : 'Take a photo'),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    unawaited(_pickChatImage(source: ImageSource.camera));
                  },
                ),
              ],
              if (!isPrivate) ...[
                ListTile(
                  leading: const Icon(Icons.lightbulb_outline_rounded),
                  title: Text(
                    isMm
                        ? 'အသင့်သုံး ပါဠိဝါကျတိုများ'
                        : 'Quick Pāḷi phrases',
                  ),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _showQuickPhrasesSheet(isMm);
                  },
                ),
                SwitchListTile.adaptive(
                  secondary: const Icon(Icons.keyboard_outlined),
                  title: Text(
                    isMm
                        ? 'ပါဠိသင်္ကေတဘား (ā ī ū ṃ)'
                        : 'Pāḷi diacritic bar (ā ī ū ṃ)',
                  ),
                  value: _showDiacriticBar,
                  onChanged: (v) {
                    Navigator.pop(sheetCtx);
                    setState(() => _showDiacriticBar = v);
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleSend() async {
    final text = _messageController.text.trim();
    final pendingImage = _pendingImage;
    final pendingImageBytes = _pendingImageBytes;
    final roomId = _activeRoomId;
    if ((text.isEmpty && pendingImage == null) ||
        _isSending ||
        roomId == null) {
      return;
    }
    final isMm = widget.isMyanmar;

    // Enforce 100% Pāḷi-only in Public Rooms & Direct Messages.
    // Private Rooms allow any language (Myanmar, English, Sinhala, Pāḷi, etc.)
    // without auto-transliteration.
    final enforcePaliOnly =
        _scope == ChatScope.publicRoom || _scope == ChatScope.directMessage;
    if (enforcePaliOnly && text.isNotEmpty) {
      final check = PaliLanguageValidator.validate(text);
      if (!check.isValid) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 4),
            content: Text(isMm ? check.reasonMm : check.reasonEn),
          ),
        );
        return;
      }
    }

    _typingTimer?.cancel();
    unawaited(
      PaliChatService.setTyping(
        scope: _scope,
        roomId: roomId,
        isTyping: false,
      ),
    );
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

    setState(() => _isSending = true);
    final name = await _promptDisplayName();
    if (!mounted) return;
    if (name == null || name.isEmpty) {
      setState(() => _isSending = false);
      return;
    }

    // Optimistic 0ms send: clear composer immediately so UI feels instant
    final pendingReply = _replyTo;
    final pendingCorrection = _isCorrectionMode;
    final capturedScope = _scope;
    final capturedDmTargetUid = _pendingDmTargetUid;
    final capturedDmTargetName = _pendingDmTargetName;
    final capturedSlowMode = _scope == ChatScope.publicRoom
        ? _activeRoomSlowModeSeconds
        : 0;
    _messageController.clear();
    _composerPreview.value = '';
    unawaited(ChatLocalStore.clearDraft(roomId));
    setState(() {
      _isSending = true;
      _pendingImage = null;
      _pendingImageBytes = null;
      _replyTo = null;
      _isCorrectionMode = false;
      _authError = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToBottom();
    });

    try {
      String? uploadedImageUrl;
      if (pendingImage != null) {
        uploadedImageUrl = await MediaUploadService.uploadImage(
          pendingImage,
          folder: 'chat_images',
        );
      }
      await PaliChatService.sendMessage(
        roomId: roomId,
        text: text,
        imageUrl: uploadedImageUrl,
        scope: capturedScope,
        senderNameOverride: name,
        senderRole: _myAdminRole,
        replyTo: pendingReply,
        isCorrection: pendingCorrection,
        dmTargetUid: capturedDmTargetUid,
        dmTargetName: capturedDmTargetName,
        slowModeSeconds: capturedSlowMode,
      );
    } catch (error) {
      if (!mounted) return;
      if (_messageController.text.isEmpty) {
        _messageController.text = text;
      }
      _composerPreview.value = _scope == ChatScope.privateRoom
          ? ''
          : _formatTextForScript(text);
      final errStr = error is MediaUploadException
          ? (isMm ? error.messageMm : error.messageEn)
          : _friendlyChatError(error, isMm);
      setState(() {
        _authError = errStr;
        _pendingImage = pendingImage;
        _pendingImageBytes = pendingImageBytes;
        _replyTo = pendingReply;
        _isCorrectionMode = pendingCorrection;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMm ? 'စာပို့၍ မရပါ။ $errStr' : 'Message not sent. $errStr',
          ),
          action: SnackBarAction(
            label: isMm ? 'ပြန်ပို့ရန်' : 'Retry',
            onPressed: () {
              unawaited(
                PaliChatService.sendMessage(
                  roomId: roomId,
                  text: text,
                  scope: capturedScope,
                  senderNameOverride: name,
                  senderRole: _myAdminRole,
                  replyTo: pendingReply,
                  isCorrection: pendingCorrection,
                  dmTargetUid: capturedDmTargetUid,
                  dmTargetName: capturedDmTargetName,
                  slowModeSeconds: capturedSlowMode,
                ).then((_) {
                  if (!mounted) return;
                  if (_messageController.text.trim() == text) {
                    _messageController.clear();
                    _composerPreview.value = '';
                  }
                }).catchError((Object retryErr) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        isMm
                            ? 'စာပို့၍ မရပါ။ ${_friendlyChatError(retryErr, isMm)}'
                            : 'Message not sent. ${_friendlyChatError(retryErr, isMm)}',
                      ),
                    ),
                  );
                }),
              );
            },
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  List<VocabItem> _lookupDictionaryMatches(String rawWord) {
    final stripped = rawWord
        .replaceAll(RegExp(r'[.,;!?“”"()။၊—–\-\[\]]'), '')
        .trim();
    final clean = normalizePaliSearch(stripped);
    if (clean.length < 2) return const [];

    final isRoman = PaliTransliteration.isRomanPali(stripped);
    final romanClean = isRoman
        ? clean
        : normalizePaliSearch(PaliTransliteration.myanmarToRoman(stripped));

    final queryStems = <String>{clean};
    if (romanClean.isNotEmpty) queryStems.add(romanClean);

    if (!isRoman) {
      for (final suffix in const [
        'သ္မိံ',
        'မှာ',
        'ဿ',
        'ေန',
        'ေဟိ',
        'ေသု',
        'န္တိ',
        'တိ',
        'တွာ',
        'ော',
        'ံ',
        'ေ',
        'ာ',
      ]) {
        if (clean.endsWith(suffix) && clean.length > suffix.length + 1) {
          queryStems.add(clean.substring(0, clean.length - suffix.length));
        }
      }
      if (clean.length >= 4) {
        queryStems.add(clean.substring(0, clean.length - 1));
      }
    }

    if (romanClean.length >= 2) {
      for (final suffix in const [
        'smim',
        'mha',
        'assa',
        'ena',
        'ehi',
        'esu',
        'nti',
        'tva',
        'ti',
        'o',
        'm',
        'e',
        'a',
      ]) {
        if (romanClean.endsWith(suffix) &&
            romanClean.length > suffix.length + 2) {
          queryStems.add(
            romanClean.substring(0, romanClean.length - suffix.length),
          );
        }
      }
      if (romanClean.length >= 4) {
        queryStems.add(romanClean.substring(0, romanClean.length - 1));
      }
    }

    final exact = <VocabItem>[];
    final partial = <VocabItem>[];
    final seen = <String>{};
    final categories = RemoteAppConfigRepository.current.apply(
      AppDataRepository.categories,
      includeHidden: true,
    );
    for (final cat in categories) {
      if (cat.id == 'pali_stories' ||
          cat.id == 'dialogues' ||
          cat.id == 'pali_proverbs') {
        continue;
      }
      for (final sub in cat.subCategories) {
        for (final item in sub.vocabList ?? const <VocabItem>[]) {
          final romanParts = normalizePaliSearch(
            item.paliRoman.replaceAll(RegExp(r'\s*\([^)]*\)'), ''),
          ).split('/').map((s) => s.trim()).where((s) => s.isNotEmpty);
          final mmParts = normalizePaliSearch(
            item.paliMm.replaceAll(RegExp(r'\s*\([^)]*\)'), ''),
          ).split('/').map((s) => s.trim()).where((s) => s.isNotEmpty);
          final allParts = [...romanParts, ...mmParts];

          final isExact = allParts.any((p) => queryStems.contains(p));
          if (isExact) {
            if (seen.add(item.paliRoman)) {
              exact.add(item);
            }
          } else {
            final isPartial = queryStems.any(
              (stem) =>
                  stem.length >= 3 &&
                  allParts.any((p) => p.startsWith(stem) || stem.startsWith(p)),
            );
            if (isPartial && seen.add(item.paliRoman)) {
              partial.add(item);
            }
          }
          if (exact.length + partial.length >= 24) break;
        }
        if (exact.length + partial.length >= 24) break;
      }
      if (exact.length + partial.length >= 24) break;
    }
    return [...exact, ...partial].take(12).toList();
  }

  Future<void> _openLevelExamFromPosts(bool isMm) async {
    final lastExam = await PaliChatService.getLastLevelExamAt();
    if (!mounted) return;
    if (lastExam != null) {
      final elapsed = DateTime.now().difference(lastExam);
      if (elapsed.inDays < kLevelExamCooldownDays) {
        final remaining = kLevelExamCooldownDays - elapsed.inDays;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isMm
                  ? 'လစဉ် အဆင့်တက်စာမေးပွဲကို နောက် $remaining ရက်အကြာမှ ထပ်ဖြေနိုင်ပါမည်။'
                  : 'You can retake the Monthly Level-Up Exam in $remaining day(s).',
            ),
          ),
        );
        return;
      }
    }
    final currentLevel = await PaliChatService.getSavedPaliLevel();
    if (!mounted) return;
    final result = await Navigator.of(context)
        .push<({String level, int score})>(
          MaterialPageRoute(
            builder: (_) => PaliLevelExamScreen(
              isMyanmar: isMm,
              currentLevel: currentLevel,
            ),
          ),
        );
    if (result == null || !mounted) return;
    final oldRank = paliRankIndex(currentLevel);
    final newRank = paliRankIndex(result.level);
    final upgraded = newRank > oldRank;
    if (upgraded) {
      await PaliChatService.setSavedPaliLevel(result.level);
      await PaliChatService.recordActivity(xpGain: 50);
    }
    await PaliChatService.setLastLevelExamNow(rankUpgraded: upgraded);
    if (!mounted) return;
    if (upgraded) {
      final meta = paliRankMeta(result.level);
      setState(() => _postsRefreshTick++);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMm
                ? 'သာဓု! (${result.score}/10 မှန်) ${meta.titleMm} အဆင့်သို့ တက်လှမ်းပြီး +50 XP ရရှိပါပြီ!'
                : 'Sādhu! (${result.score}/10) Promoted to ${meta.titleEn} (+50 XP)!',
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMm
                ? '${result.score}/10 မှန်ပါသည် (အောင်မှတ် ၈/၁၀)။ နောက် ၁ လအကြာတွင် ထပ်မံကြိုးစားနိုင်ပါသည်။'
                : 'Scored ${result.score}/10 (need 8/10). You can try again next month.',
          ),
        ),
      );
    }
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

  Widget _buildInteractiveMessageText(
    BuildContext context,
    ChatMessage message,
    bool isMm,
  ) {
    final displayText = _getDisplayText(message);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final fontScale = PaliChatService.chatSettingsNotifier.value.chatFontScale;
    final baseSize = theme.textTheme.bodyLarge?.fontSize ?? 16.0;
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
                    fontSize: baseSize * fontScale,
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
      await PaliChatService.blockUser(
        message.senderId,
        displayName: message.senderName,
      );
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
        roomId: _activeRoomId ?? _selectedRoomId,
        message: message,
        reason: selected,
        scope: _scope,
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
                                    title: PaliLiveNameText(
                                      uid: dm.otherUid(myUid),
                                      fallback: dm.otherName(myUid),
                                      formatName: _formatUserName,
                                    ),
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
                                              ? 'အဖွဲ့ဝင် ${pr.memberUids.length} ဦး'
                                              : '${pr.memberUids.length} member(s)',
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
                                                final isOwner =
                                                    pr.ownerUid == myUid;
                                                final confirmed = await showDialog<bool>(
                                                  context: context,
                                                  builder: (dlgCtx) => AlertDialog(
                                                    title: Text(
                                                      isOwner
                                                          ? (isMm
                                                                ? 'အခန်းကို ဖျက်မလား?'
                                                                : 'Delete private room?')
                                                          : (isMm
                                                                ? 'အခန်းမှ ထွက်မလား?'
                                                                : 'Leave private room?'),
                                                    ),
                                                    content: Text(
                                                      isOwner
                                                          ? (isMm
                                                                ? '"${pr.name}" အခန်းနှင့် စာအားလုံး ပျက်သွားပါမည်။'
                                                                : 'Room "${pr.name}" and its messages will be removed.')
                                                          : (isMm
                                                                ? '"${pr.name}" အခန်းမှ ထွက်ခွာမည်လား?'
                                                                : 'Leave room "${pr.name}"?'),
                                                    ),
                                                    actions: [
                                                      TextButton(
                                                        onPressed: () =>
                                                            Navigator.pop(
                                                              dlgCtx,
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
                                                              dlgCtx,
                                                              true,
                                                            ),
                                                        child: Text(
                                                          isOwner
                                                              ? (isMm
                                                                    ? 'ဖျက်မည်'
                                                                    : 'Delete')
                                                              : (isMm
                                                                    ? 'ထွက်မည်'
                                                                    : 'Leave'),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                );
                                                if (confirmed != true) return;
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

  String _roomDisplayTitle(bool isMm) {
    switch (_scope) {
      case ChatScope.publicRoom:
        return isMm ? 'အများသုံး ပါဠိစကားပြောခန်း' : 'Public Pāḷi Chat';
      case ChatScope.directMessage:
        final partner = _pendingDmTargetName;
        if (partner != null && partner.isNotEmpty) {
          return _formatUserName(partner);
        }
        return isMm ? 'တစ်ဦးချင်း စကားပြောခန်း' : 'Direct Chat';
      case ChatScope.privateRoom:
        if (_selectedPrivateCode != null) {
          return isMm
              ? 'ကိုယ်ပိုင်အခန်း ($_selectedPrivateCode)'
              : 'Private Room ($_selectedPrivateCode)';
        }
        return isMm ? 'ကိုယ်ပိုင်အခန်း' : 'Private Room';
    }
  }

  String _roomDisplaySubtitle(bool isMm) {
    final scriptLabel = _preferredScript == PaliChatScript.myanmar
        ? (isMm ? 'မြန်မာပါဠိ' : 'Myanmar')
        : (isMm ? 'ရိုမာန်ပါဠိ' : 'Roman');
    return switch (_scope) {
      ChatScope.publicRoom =>
        isMm ? 'အများသုံး • $scriptLabel' : 'Public • $scriptLabel',
      ChatScope.directMessage =>
        isMm ? 'တစ်ဦးချင်း • $scriptLabel' : 'Direct • $scriptLabel',
      ChatScope.privateRoom =>
        isMm ? 'ကိုယ်ပိုင်အခန်း • လွတ်လပ်သောဘာသာ' : 'Private • Any language',
    };
  }

  Widget _buildTelegramInbox(BuildContext context, bool isMm) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final myUid = PaliChatService.currentUid ?? '';
    final profileName = _displayName?.trim();
    final hasProfile = profileName != null && profileName.isNotEmpty;
    final formattedProfileName = hasProfile
        ? _formatUserName(profileName)
        : null;
    final initialBase = hasProfile
        ? PaliNameHelper.cleanNameForInitial(profileName)
        : '';
    final initialChar = initialBase.isNotEmpty
        ? initialBase.characters.first.toUpperCase()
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
        title: Text(
          isMm ? 'ပါဠိစကားပြောခန်း' : 'Pāḷi Chat',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            tooltip: isMm ? 'မိတ်ဆွေရှာဖွေရန်' : 'Find study partner',
            icon: const Icon(Icons.person_search_rounded),
            onPressed: () => _showFindPeopleSheet(context, isMm),
          ),
          StreamBuilder<List<FriendRelation>>(
            stream: PaliChatService.watchMyFriendRelations(),
            builder: (context, fSnap) {
              final rels = fSnap.data ?? const <FriendRelation>[];
              final pendingIn = rels
                  .where((r) => r.isIncomingFor(myUid))
                  .length;
              final friendsCount = rels.where((r) => r.isAccepted).length;
              return PopupMenuButton<String>(
                key: const Key('chat_hub_more_menu_btn'),
                tooltip: isMm ? 'မီနူး' : 'Menu',
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(Icons.more_vert_rounded),
                    if (pendingIn > 0)
                      Positioned(
                        right: -3,
                        top: -3,
                        child: Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: colors.error,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: colors.surface,
                              width: 1.2,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                onSelected: (value) {
                  switch (value) {
                    case 'profile':
                      _openChatProfile();
                      break;
                    case 'friends':
                      PaliFriendsSheet.show(
                        context,
                        isMyanmar: isMm,
                        formatName: _formatUserName,
                        initialTabIndex: pendingIn > 0 ? 1 : 0,
                        onOpenProfile: (uid, name, profile) =>
                            _showUserProfileSheet(
                              context,
                              uid: uid,
                              fallbackName: name,
                              prefetched: profile,
                              isMm: isMm,
                            ),
                        onStartDm: (uid, name) {
                          _openDirectMessage(uid, name);
                          setState(() => _inChatRoom = true);
                        },
                      );
                      break;
                    case 'starred':
                      StarredMessagesSheet.show(context, isMyanmar: isMm);
                      break;
                    case 'polls':
                      PaliPollSheet.show(
                        context,
                        isMyanmar: isMm,
                        isAdmin:
                            _myAdminRole != null ||
                            PaliChatService.isSuperAdmin,
                        senderName: _displayName ?? 'Admin',
                      );
                      break;
                    case 'mark_all_read':
                      unawaited(_markAllChatsRead(isMm));
                      break;
                    case 'settings':
                      _openChatSettings(isMm);
                      break;
                    case 'leaderboard':
                      showPaliLeaderboardSheet(
                        context,
                        isMyanmar: isMm,
                        formatName: _formatUserName,
                        onUserTap: (uid, name, profile) =>
                            _showUserProfileSheet(
                              context,
                              uid: uid,
                              fallbackName: name,
                              prefetched: profile,
                              isMm: isMm,
                            ),
                      );
                      break;
                    case 'admin':
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => PaliAdminConsoleScreen(
                            isMyanmar: isMm,
                            isSuperAdmin:
                                _myAdminRole == 'super_admin' ||
                                PaliChatService.isSuperAdmin,
                          ),
                        ),
                      );
                      break;
                  }
                },
                itemBuilder: (menuCtx) => [
                  PopupMenuItem<String>(
                    key: const Key('chat_inbox_profile_button'),
                    value: 'profile',
                    child: Row(
                      children: [
                        buildPaliAvatar(
                          context: menuCtx,
                          name: hasProfile ? profileName : initialChar,
                          avatarIcon: _avatarIcon,
                          avatarColor: _avatarColor,
                          avatarPhotoUrl: _avatarPhotoUrl,
                          radius: 12,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            formattedProfileName ??
                                (isMm
                                    ? 'စကားပြောခန်း ပရိုဖိုင်'
                                    : 'Chat Profile'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    key: const Key('chat_hub_friends_menu_item'),
                    value: 'friends',
                    child: Row(
                      children: [
                        Icon(
                          Icons.group_rounded,
                          size: 20,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            isMm
                                ? 'သူငယ်ချင်းများ ($friendsCount)'
                                : 'Friends ($friendsCount)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (pendingIn > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: colors.error,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              pendingIn > 99 ? '99+' : '$pendingIn',
                              style: TextStyle(
                                color: colors.onError,
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'polls',
                    child: Row(
                      children: [
                        Icon(
                          Icons.poll_rounded,
                          size: 20,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            isMm
                                ? 'နေ့စဉ် ပါဠိမေးခွန်း (Polls)'
                                : 'Community Polls',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'starred',
                    child: Row(
                      children: [
                        Icon(
                          Icons.star_rounded,
                          size: 20,
                          color: Colors.amber.shade700,
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            isMm
                                ? 'သိမ်းထားသော စာများ'
                                : 'Starred Messages',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'mark_all_read',
                    child: Row(
                      children: [
                        Icon(
                          Icons.done_all_rounded,
                          size: 20,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            isMm
                                ? 'အားလုံး ဖတ်ပြီးသားလုပ်ရန်'
                                : 'Mark all as read',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    key: const Key('chat_settings_btn'),
                    value: 'settings',
                    child: Row(
                      children: [
                        const Icon(Icons.settings_outlined, size: 20),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            isMm ? 'စကားပြောခန်း ဆက်တင်' : 'Chat Settings',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'leaderboard',
                    child: Row(
                      children: [
                        Icon(
                          Icons.emoji_events_rounded,
                          size: 20,
                          color: Colors.amber.shade700,
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            isMm
                                ? 'ပါဠိပညာရှင် ဂုဏ်ပြုဇယား'
                                : 'Scholars Leaderboard',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_myAdminRole != null || PaliChatService.isSuperAdmin) ...[
                    const PopupMenuDivider(),
                    PopupMenuItem<String>(
                      key: const Key('chat_admin_console_btn'),
                      value: 'admin',
                      child: Row(
                        children: [
                          Icon(
                            Icons.admin_panel_settings_rounded,
                            size: 20,
                            color: colors.primary,
                          ),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Text(
                              isMm ? 'Admin ထိန်းချုပ်ခန်း' : 'Admin Console',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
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
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'chat_hub_fab',
        onPressed: () async {
          if (_hubTab == 1) {
            await PaliMomentsView.showCreateMomentSheet(
              context,
              isMyanmar: isMm,
              onTakeLevelExam: () => _openLevelExamFromPosts(isMm),
            );
            if (mounted) setState(() => _postsRefreshTick++);
          } else {
            _showHubActionSheet(isMm);
          }
        },
        child: Icon(_hubTab == 1 ? Icons.edit_rounded : Icons.add_rounded),
      ),
      body: Column(
        children: [
          OfflineStatusBanner(
            isMyanmar: isMm,
            onRetry: () {
              if (mounted) setState(() => _postsRefreshTick++);
            },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
            child: SegmentedButton<int>(
              segments: [
                ButtonSegment(
                  value: 0,
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 17),
                  label: Text(isMm ? 'စကားပြောခန်း' : 'Chats'),
                ),
                ButtonSegment(
                  value: 1,
                  icon: const Icon(Icons.article_rounded, size: 17),
                  label: Text(isMm ? 'ပါဠိပို့စ်' : 'Posts'),
                ),
              ],
              selected: {_hubTab},
              onSelectionChanged: (v) {
                setState(() => _hubTab = v.first);
                if (v.first == 1) {
                  unawaited(PaliChatService.markPostsSeen());
                }
              },
            ),
          ),
          Expanded(
            child: _hubTab == 1
                ? PaliMomentsView(
                    isMyanmar: isMm,
                    formatPali: _formatTextForScript,
                    formatName: _formatUserName,
                    isAdmin:
                        _myAdminRole != null || PaliChatService.isSuperAdmin,
                    refreshTick: _postsRefreshTick,
                    blockedUids: _blockedUids,
                    onUserBlocked: (uid) =>
                        setState(() => _blockedUids.add(uid)),
                    onLookupText: _showWordLookupSheet,
                    onTakeLevelExam: () => _openLevelExamFromPosts(isMm),
                    onAuthorTap: (uid, name) => _showUserProfileSheet(
                      context,
                      uid: uid,
                      fallbackName: name,
                      isMm: isMm,
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 92),
                    children: [
          // Active Learners Strip
          StreamBuilder<List<PublicUserProfile>>(
            stream: PaliChatService.watchActiveUsers(),
            builder: (context, activeSnap) {
              final users = (activeSnap.data ?? const <PublicUserProfile>[])
                  .where((u) => !_blockedUids.contains(u.uid))
                  .toList();
              if (users.isEmpty) return const SizedBox.shrink();
              return SizedBox(
                height: 86,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
                  itemCount: users.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, idx) {
                    final u = users[idx];
                    final name = _formatUserName(u.displayName);
                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _showUserProfileSheet(
                        context,
                        uid: u.uid,
                        fallbackName: u.displayName,
                        prefetched: u,
                        isMm: isMm,
                      ),
                      child: SizedBox(
                        width: 62,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            buildPaliAvatar(
                              context: context,
                              name: name,
                              avatarIcon: u.avatarIcon,
                              avatarColor: u.avatarColor,
                              avatarPhotoUrl: u.avatarPhotoUrl,
                              radius: 23,
                              isOnline: u.isActivelyOnline,
                              showOnlineRing: true,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: Text(isMm ? 'အားလုံး' : 'All'),
                  selected: _inboxFilter == 0,
                  onSelected: (_) => setState(() => _inboxFilter = 0),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  avatar: const Icon(Icons.person_outline_rounded, size: 16),
                  label: Text(isMm ? 'တစ်ဦးချင်း' : 'Direct'),
                  selected: _inboxFilter == 1,
                  onSelected: (_) => setState(() => _inboxFilter = 1),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  avatar: const Icon(Icons.lock_outline_rounded, size: 16),
                  label: Text(isMm ? 'ကိုယ်ပိုင်အခန်း' : 'Private'),
                  selected: _inboxFilter == 2,
                  onSelected: (_) => setState(() => _inboxFilter = 2),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (_inboxFilter == 0) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Text(
                isMm ? 'အများသုံး ပါဠိစကားပြောခန်း' : 'Public Pāḷi Chat Room',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            for (final ch in [kPaliChatRooms.first])
              ValueListenableBuilder<ChatUserSettings>(
                valueListenable: PaliChatService.chatSettingsNotifier,
                builder: (context, chatSettings, _) => Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 8),
                  color: colors.primaryContainer.withValues(alpha: 0.32),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                      color: colors.primary.withValues(alpha: 0.28),
                      width: 1,
                    ),
                  ),
                  child: StreamBuilder<ChatMessage?>(
                    stream: PaliChatService.watchLatestPublicMessage(ch.id),
                    builder: (context, msgSnap) {
                      final latest = msgSnap.data;
                      if (latest != null && !chatSettings.mutePublicRoom) {
                        _trackUnreadRoom(
                          ChatScope.publicRoom,
                          ch.id,
                          latest.createdAt,
                          lastSenderId: latest.senderId,
                        );
                        _syncUnreadChatBadge();
                      }
                      final unread =
                          !chatSettings.mutePublicRoom &&
                          latest != null &&
                          _isRoomUnread(
                            ChatScope.publicRoom,
                            ch.id,
                            latest.createdAt,
                            lastSenderId: latest.senderId,
                          );
                      final title = isMm
                          ? 'ပါဠိစကားပြောခန်း (Public)'
                          : 'General Pāḷi Room';
                      final subtitle = latest != null
                          ? '${_formatUserName(latest.senderName)}: ${_formatTextForScript(latest.text)}'
                          : (isMm ? ch.descriptionMm : ch.descriptionEn);
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 4,
                        ),
                        leading: CircleAvatar(
                          radius: 22,
                          backgroundColor: colors.primaryContainer,
                          child: Icon(
                            ch.icon,
                            color: colors.onPrimaryContainer,
                          ),
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.push_pin_rounded,
                              size: 14,
                              color: colors.primary,
                            ),
                          ],
                        ),
                        subtitle: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (latest != null)
                              Text(
                                '${latest.createdAt.hour.toString().padLeft(2, '0')}:'
                                '${latest.createdAt.minute.toString().padLeft(2, '0')}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: unread
                                      ? colors.primary
                                      : colors.onSurfaceVariant,
                                  fontWeight: unread ? FontWeight.bold : null,
                                ),
                              )
                            else
                              Icon(
                                Icons.chevron_right_rounded,
                                color: colors.primary,
                              ),
                            if (unread)
                              Container(
                                margin: const EdgeInsets.only(top: 4),
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  color: colors.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                        onTap: () {
                          setState(() {
                            _scope = ChatScope.publicRoom;
                            _selectedRoomId = ch.id;
                            _inChatRoom = true;
                            _replyTo = null;
                            _editingMessage = null;
                            _isCorrectionMode = false;
                            _lastKnownLatestId = null;
                            _unseenNewCount = 0;
                          });
                        },
                      );
                    },
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Text(
                isMm
                    ? 'တစ်ဦးချင်းနှင့် ကိုယ်ပိုင်အခန်းများ'
                    : 'Direct & Private Chats',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            _buildUnifiedRecentChatsCard(context, myUid, isMm),
          ],
          if (_inboxFilter == 1) ...[
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Text(
                isMm ? 'တစ်ဦးချင်း စကားပြောခန်းများ' : 'Direct Messages',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Card(
              elevation: 0,
              color: colors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(
                  color: colors.outlineVariant.withValues(alpha: 0.75),
                  width: 1,
                ),
              ),
              child: ValueListenableBuilder<Map<String, int>>(
                valueListenable: PaliChatService.hiddenDmTimestamps,
                builder: (context, hiddenMap, _) =>
                    StreamBuilder<List<DmRoomSummary>>(
                  stream: PaliChatService.watchMyDmRooms(),
                  builder: (context, snapshot) {
                    final liveDmRooms = snapshot.data ?? const <DmRoomSummary>[];
                    final dmById = <String, DmRoomSummary>{
                      for (final room
                          in _olderDmRoomsByUser[myUid] ?? const <DmRoomSummary>[])
                        room.id: room,
                      for (final room in liveDmRooms) room.id: room,
                    };
                    final allDmRooms = dmById.values.toList()
                      ..sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
                    final dmRooms = allDmRooms
                        .where((d) {
                          if (_blockedUids.contains(d.otherUid(myUid))) {
                            return false;
                          }
                          final hiddenAt = hiddenMap[d.id];
                          if (hiddenAt != null &&
                              d.lastMessageAt.millisecondsSinceEpoch <=
                                  hiddenAt) {
                            return false;
                          }
                          return true;
                        })
                        .toList();
                    for (final dm in dmRooms) {
                      _trackUnreadRoom(
                        ChatScope.directMessage,
                        dm.id,
                        dm.lastMessageAt,
                      );
                    }
                    _syncUnreadChatBadge();
                    final pageKey = 'dm:$myUid';
                    final canLoadOlder = _hasMoreDmRoomsByUser[pageKey] ??
                        liveDmRooms.length >= 50;
                    final oldestRoom = allDmRooms.isEmpty ? null : allDmRooms.last;
                  if (dmRooms.isEmpty) {
                    if (canLoadOlder && oldestRoom != null) {
                      return Center(
                        child: TextButton.icon(
                          onPressed: _loadingInboxPages.contains(pageKey)
                              ? null
                              : () => _loadOlderDmRooms(myUid, oldestRoom),
                          icon: const Icon(Icons.history_rounded),
                          label: Text(isMm ? 'စာဟောင်း DM များကြည့်ရန်' : 'Load older chats'),
                        ),
                      );
                    }
                    return Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        isMm
                            ? 'အများသုံးအခန်းထဲမှ မိတ်ဆွေတစ်ဦး၏ မီနူး (⋯) မှ "သီးသန့်စကားပြောရန်" ကို နှိပ်၍ စတင်နိုင်ပါသည်။'
                            : 'Tap "Message privately" from any user menu (⋯) in Public chat to start a 1-on-1 chat.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (var i = 0; i < dmRooms.length; i++) ...[
                        if (i > 0) const Divider(height: 1, indent: 68),
                        ListTile(
                          leading: PaliLiveAvatar(
                            uid: dmRooms[i].otherUid(myUid),
                            name: _formatUserName(dmRooms[i].otherName(myUid)),
                            radius: 21,
                          ),
                          title: PaliLiveNameText(
                            uid: dmRooms[i].otherUid(myUid),
                            fallback: dmRooms[i].otherName(myUid),
                            formatName: _formatUserName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            dmRooms[i].lastMessage.isNotEmpty
                                ? _formatTextForScript(dmRooms[i].lastMessage)
                                : (dmRooms[i].status == 'pending'
                                      ? (isMm ? 'တောင်းဆိုမှု' : 'Pending request')
                                      : ''),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${dmRooms[i].lastMessageAt.hour.toString().padLeft(2, '0')}:'
                                '${dmRooms[i].lastMessageAt.minute.toString().padLeft(2, '0')}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: _isRoomUnread(
                                          ChatScope.directMessage,
                                          dmRooms[i].id,
                                          dmRooms[i].lastMessageAt,
                                        )
                                      ? colors.primary
                                      : colors.onSurfaceVariant,
                                  fontWeight: _isRoomUnread(
                                          ChatScope.directMessage,
                                          dmRooms[i].id,
                                          dmRooms[i].lastMessageAt,
                                        )
                                      ? FontWeight.bold
                                      : null,
                                ),
                              ),
                              if (_isRoomUnread(
                                ChatScope.directMessage,
                                dmRooms[i].id,
                                dmRooms[i].lastMessageAt,
                              ))
                                Container(
                                  margin: const EdgeInsets.only(top: 4),
                                  width: 9,
                                  height: 9,
                                  decoration: BoxDecoration(
                                    color: colors.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                            ],
                          ),
                          onTap: () {
                            final dm = dmRooms[i];
                            setState(() {
                              _scope = ChatScope.directMessage;
                              _selectedDmId = dm.id;
                              _pendingDmTargetUid = dm.otherUid(myUid);
                              _pendingDmTargetName = dm.otherName(myUid);
                              _activeDmOtherReadAt = dm.otherLastReadAt(myUid);
                              _inChatRoom = true;
                              _replyTo = null;
                              _editingMessage = null;
                              _isCorrectionMode = false;
                              _lastKnownLatestId = null;
                              _unseenNewCount = 0;
                            });
                          },
                          onLongPress: () => _showDmOptionsSheet(
                            dmRooms[i],
                            myUid,
                            isMm,
                          ),
                        ),
                      ],
                      if (canLoadOlder && oldestRoom != null)
                        Center(
                          child: TextButton.icon(
                            onPressed: _loadingInboxPages.contains(pageKey)
                                ? null
                                : () => _loadOlderDmRooms(myUid, oldestRoom),
                            icon: _loadingInboxPages.contains(pageKey)
                                ? const SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.history_rounded),
                            label: Text(isMm ? 'ပိုဟောင်းသော DM များ' : 'Load older chats'),
                          ),
                        ),
                    ],
                  );
                },
                ),
              ),
            ),
          ],
          if (_inboxFilter == 2) ...[
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Text(
                isMm ? 'ကိုယ်ပိုင်အခန်းများ' : 'Private Rooms',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: _showCreatePrivateRoomDialog,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(isMm ? 'အခန်းသစ်' : 'Create Room'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _showJoinPrivateRoomDialog,
                    icon: const Icon(Icons.key_rounded, size: 18),
                    label: Text(isMm ? 'ကုဒ်ဖြင့်ဝင်' : 'Join by Code'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Card(
              elevation: 0,
              clipBehavior: Clip.antiAlias,
              color: colors.surfaceContainerLow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(
                  color: colors.outlineVariant.withValues(alpha: 0.6),
                  width: 1.1,
                ),
              ),
              child: StreamBuilder<List<PrivateRoomSummary>>(
                stream: PaliChatService.watchMyPrivateRooms(),
                builder: (context, snapshot) {
                  final livePrivateRooms = snapshot.data ?? const <PrivateRoomSummary>[];
                  final privateByCode = <String, PrivateRoomSummary>{
                    for (final room in _olderPrivateRoomsByUser[myUid] ??
                        const <PrivateRoomSummary>[])
                      room.code: room,
                    for (final room in livePrivateRooms) room.code: room,
                  };
                  final privateRooms = privateByCode.values.toList()
                    ..sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
                  final pageKey = 'private:$myUid';
                  final canLoadOlder = _hasMorePrivateRoomsByUser[pageKey] ??
                      livePrivateRooms.length >= 50;
                  final oldestRoom = privateRooms.isEmpty ? null : privateRooms.last;
                  if (privateRooms.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        isMm
                            ? 'ကိုယ်ပိုင်အခန်းအသစ် ဖန်တီးပါ သို့မဟုတ် ၆ လုံးပါ ကုဒ်ဖြင့် ဝင်ရောက်ပါ။'
                            : 'Create a private room or join one with a 6-character code.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (var i = 0; i < privateRooms.length; i++) ...[
                        if (i > 0) const Divider(height: 1, indent: 68),
                        ListTile(
                          leading: CircleAvatar(
                            radius: 21,
                            backgroundColor: colors.tertiaryContainer,
                            backgroundImage:
                                privateRooms[i].photoUrl != null &&
                                    privateRooms[i].photoUrl!.startsWith(
                                      'https://',
                                    )
                                ? NetworkImage(privateRooms[i].photoUrl!)
                                : null,
                            child:
                                privateRooms[i].photoUrl != null &&
                                    privateRooms[i].photoUrl!.startsWith(
                                      'https://',
                                    )
                                ? null
                                : Icon(
                                    Icons.lock_rounded,
                                    color: colors.onTertiaryContainer,
                                  ),
                          ),
                          title: Text(
                            privateRooms[i].name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            privateRooms[i].lastMessage.isNotEmpty
                                ? privateRooms[i].lastMessage
                                : (isMm
                                      ? 'အဖွဲ့ဝင် ${privateRooms[i].memberUids.length} ဦး'
                                      : '${privateRooms[i].memberUids.length} member(s)'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: PopupMenuButton<String>(
                            onSelected: (v) async {
                              final pr = privateRooms[i];
                              if (v == 'copy') {
                                await Clipboard.setData(
                                  ClipboardData(text: pr.code),
                                );
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      isMm
                                          ? 'ကုဒ် ${pr.code} ကို ကူးယူပြီးပါပြီ။'
                                          : 'Copied code ${pr.code}.',
                                    ),
                                  ),
                                );
                              } else if (v == 'leave') {
                                final isOwner = pr.ownerUid == myUid;
                                final confirmed = await showDialog<bool>(
                                  context: context,
                                  builder: (dlgCtx) => AlertDialog(
                                    title: Text(
                                      isOwner
                                          ? (isMm
                                                ? 'အခန်းကို ဖျက်မလား?'
                                                : 'Delete private room?')
                                          : (isMm
                                                ? 'အခန်းမှ ထွက်မလား?'
                                                : 'Leave private room?'),
                                    ),
                                    content: Text(
                                      isOwner
                                          ? (isMm
                                                ? '"${pr.name}" အခန်းနှင့် စာအားလုံး ပျက်သွားပါမည်။'
                                                : 'Room "${pr.name}" and its messages will be removed.')
                                          : (isMm
                                                ? '"${pr.name}" အခန်းမှ ထွက်ခွာမည်လား?'
                                                : 'Leave room "${pr.name}"?'),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(dlgCtx, false),
                                        child: Text(
                                          isMm ? 'မလုပ်တော့ပါ' : 'Cancel',
                                        ),
                                      ),
                                      FilledButton(
                                        onPressed: () =>
                                            Navigator.pop(dlgCtx, true),
                                        child: Text(
                                          isOwner
                                              ? (isMm ? 'ဖျက်မည်' : 'Delete')
                                              : (isMm ? 'ထွက်မည်' : 'Leave'),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirmed != true) return;
                                await PaliChatService.leavePrivateRoom(pr.code);
                                if (!mounted) return;
                                setState(() {
                                  if (_selectedPrivateCode == pr.code) {
                                    _selectedPrivateCode = null;
                                  }
                                });
                              } else if (v == 'mute') {
                                await _toggleChatRoomMute(pr.code);
                              }
                            },
                            itemBuilder: (context) {
                              final pr = privateRooms[i];
                              return [
                                PopupMenuItem(
                                  value: 'copy',
                                  child: Text(
                                    isMm
                                        ? 'ကုဒ် ကူးယူရန် (${pr.code})'
                                        : 'Copy code (${pr.code})',
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'leave',
                                  child: Text(
                                    pr.ownerUid == myUid
                                        ? (isMm ? 'အခန်းဖျက်မည်' : 'Delete room')
                                        : (isMm
                                              ? 'အခန်းမှ ထွက်မည်'
                                              : 'Leave room'),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'mute',
                                  child: Text(
                                    _mutedChatRoomIds.contains(pr.code)
                                        ? (isMm ? 'အသိပေးချက် ပြန်ဖွင့်ရန်' : 'Unmute notifications')
                                        : (isMm ? 'အသိပေးချက် အသံပိတ်ရန်' : 'Mute notifications'),
                                  ),
                                ),
                              ];
                            },
                          ),
                          onTap: () {
                            final pr = privateRooms[i];
                            setState(() {
                              _scope = ChatScope.privateRoom;
                              _selectedPrivateCode = pr.code;
                              _inChatRoom = true;
                              _replyTo = null;
                              _editingMessage = null;
                              _isCorrectionMode = false;
                              _lastKnownLatestId = null;
                              _unseenNewCount = 0;
                            });
                          },
                        ),
                      ],
                      if (canLoadOlder && oldestRoom != null)
                        Center(
                          child: TextButton.icon(
                            onPressed: _loadingInboxPages.contains(pageKey)
                                ? null
                                : () => _loadOlderPrivateRooms(myUid, oldestRoom),
                            icon: _loadingInboxPages.contains(pageKey)
                                ? const SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.history_rounded),
                            label: Text(isMm ? 'ပိုဟောင်းသော အခန်းများ' : 'Load older rooms'),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ],
      ),
          ),
        ],
      ),
    );
  }

  Future<void> _showHubActionSheet(bool isMm) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const CircleAvatar(
                  child: Text('👋', style: TextStyle(fontSize: 18)),
                ),
                title: Text(
                  isMm
                      ? 'ပါဠိစကားပြောဖော် ရှာရန်'
                      : 'Find a Study Partner',
                ),
                subtitle: Text(
                  isMm
                      ? 'မိတ်ဆွေများကို ရှာဖွေပြီး တစ်ချက်နှိပ်ရုံဖြင့် နှုတ်ဆက်ပါ'
                      : 'Search learners and send a 1-tap Wave',
                ),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  _showFindPeopleSheet(context, isMm);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  child: Icon(Icons.group_add_rounded),
                ),
                title: Text(
                  isMm
                      ? 'ကိုယ်ပိုင်အခန်းသစ် ဖန်တီးရန်'
                      : 'Create Private Study Group',
                ),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  _showCreatePrivateRoomDialog();
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  child: Icon(Icons.key_rounded),
                ),
                title: Text(
                  isMm ? 'ကုဒ်ဖြင့် အခန်းဝင်ရန်' : 'Join Room with Code',
                ),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  _showJoinPrivateRoomDialog();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    if (!_onboardingChecked) {
      return const Scaffold(body: SizedBox.shrink());
    }
    if (_needsOnboarding) {
      return PaliChatOnboardingScreen(
        initialMyanmar: isMm,
        onExit: widget.onBack,
        onCompleted: () {
          if (!mounted) return;
          setState(() => _needsOnboarding = false);
          unawaited(_initChatState());
        },
      );
    }
    if (!_inChatRoom) {
      return _buildTelegramInbox(context, isMm);
    }
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final room = _currentRoom;
    final activeRoomId = _activeRoomId;

    final body = Column(
      children: [
        if (_isSearchingMessages)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
            child: TextField(
              controller: _searchController,
              autofocus: true,
              decoration: InputDecoration(
                hintText: isMm ? 'စာများကို ရှာဖွေပါ...' : 'Search messages...',
                prefixIcon: const Icon(Icons.search_rounded, size: 19),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () {
                    _searchController.clear();
                    setState(() {
                      _isSearchingMessages = false;
                      _searchQuery = '';
                    });
                  },
                ),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
            ),
          ),
        if (_scope == ChatScope.publicRoom)
          StreamBuilder<ChatRoomSettings>(
            stream: _roomSettingsStreamFor(_selectedRoomId),
            builder: (context, settingsSnap) {
              final settings = settingsSnap.data;
              _activeRoomSlowModeSeconds = settings?.slowModeSeconds ?? 0;
              if (settings == null) return const SizedBox.shrink();
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (settings.pinnedNotice.isNotEmpty)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.fromLTRB(10, 6, 10, 2),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: colors.primaryContainer.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: colors.primary.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.push_pin_rounded,
                            size: 16,
                            color: colors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              settings.pinnedNotice,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: colors.onPrimaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (settings.isLocked)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.fromLTRB(10, 4, 10, 2),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: colors.errorContainer.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.lock_rounded,
                            size: 16,
                            color: colors.onErrorContainer,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              isMm
                                  ? 'အခန်းကို Admin မှ ယာယီပိတ်ထားပါသည်။'
                                  : 'This room is temporarily locked by an Admin.',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: colors.onErrorContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        StreamBuilder<ChatSanction?>(
          stream: _mySanctionStream(),
          builder: (context, sanctionSnap) {
            final sanction = sanctionSnap.data;
            if (sanction == null || !sanction.isActive) {
              return const SizedBox.shrink();
            }
            if (sanction.status == 'deleted_permanent' &&
                !_forcedSignOutQueued) {
              _forcedSignOutQueued = true;
              WidgetsBinding.instance.addPostFrameCallback((_) async {
                await PaliChatService.signOutAccount();
                if (!mounted) return;
                setState(() {
                  _needsOnboarding = true;
                  _inChatRoom = false;
                  _clearCachedRoomStreams();
                });
              });
            }
            return Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(10, 4, 10, 2),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: colors.errorContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                sanction.status == 'deleted_permanent'
                    ? (isMm
                          ? '🗑️ သင့်အကောင့်ကို Super Admin မှ အပြီးဖျက်သိမ်းထားပါသည်။'
                          : '🗑️ Your account was permanently deleted by Super Admin.')
                    : sanction.status == 'banned'
                    ? (isMm
                          ? '🚫 သင့်အကောင့်ကို စကားပြောခန်းမှ ပိတ်ပင်ထားပါသည် (${sanction.reason})'
                          : '🚫 Your account is banned from chat (${sanction.reason})')
                    : (isMm
                          ? '🔇 သင့်အား စာပို့ခွင့် ယာယီပိတ်ထားပါသည် (${sanction.reason})'
                          : '🔇 You are temporarily muted (${sanction.reason})'),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: colors.onErrorContainer,
                ),
              ),
            );
          },
        ),
        if (_scope == ChatScope.directMessage && activeRoomId != null)
          StreamBuilder<DmRoomSummary?>(
            stream: _dmRoomStreamFor(activeRoomId),
            builder: (context, snapshot) {
              final currentDm = snapshot.data;
              final myUid = PaliChatService.currentUid;
              if (currentDm == null) return const SizedBox.shrink();
              final otherRead = myUid != null ? currentDm.otherLastReadAt(myUid) : null;
              if (_activeDmOtherReadAt != otherRead) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) setState(() => _activeDmOtherReadAt = otherRead);
                });
              }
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
                        dmId: currentDm.id,
                        accept: false,
                      ),
                      child: Text(isMm ? 'ငြင်းပယ်မည်' : 'Decline'),
                    ),
                    FilledButton(
                      onPressed: () => PaliChatService.respondToDmRequest(
                        dmId: currentDm.id,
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
        if (!_autoDeleteNoticeDismissed)
          Container(
            margin: const EdgeInsets.fromLTRB(10, 6, 10, 2),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: colors.secondaryContainer.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: colors.secondary.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.auto_delete_outlined,
                  size: 16,
                  color: colors.onSecondaryContainer,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _scope == ChatScope.privateRoom
                        ? (isMm
                              ? 'ကိုယ်ပိုင်အခန်းတွင် မည်သည့်ဘာသာဖြင့်မဆို စာပို့နိုင်ပြီး ၁၅ ရက် သိမ်းဆည်းမှု မူဝါဒ (retention policy) သတ်မှတ်ထားပါသည်။'
                              : 'Any language is welcome here. Messages follow a 15-day retention policy — save important notes separately.')
                        : (isMm
                              ? 'ပါဠိလေ့ကျင့်ရန်သာဖြစ်ပြီး ၁၅ ရက် သိမ်းဆည်းမှု မူဝါဒ (retention policy) သတ်မှတ်ထားပါသည်။ အရေးကြီးစာများကို သိမ်းဆည်းထားပါ။'
                              : 'For Pāḷi practice only — messages follow a 15-day retention policy. Please save important notes separately.'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSecondaryContainer,
                      height: 1.3,
                    ),
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () =>
                      setState(() => _autoDeleteNoticeDismissed = true),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.close_rounded,
                      size: 15,
                      color: colors.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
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
              : Builder(
                  builder: (context) {
                    Widget buildMessageStack() => Stack(
                      children: [
                        StreamBuilder<List<ChatMessage>>(
                      stream: _messagesStreamFor(
                        _scope,
                        activeRoomId,
                        _pageSize,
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
                        final rawMessages = snapshot.data ?? const <ChatMessage>[];
                        final historyKey = _historyKey(_scope, activeRoomId);
                        final olderMessages =
                            _olderMessagesByRoom[historyKey] ?? const <ChatMessage>[];
                        final mergedById = <String, ChatMessage>{
                          for (final message in olderMessages) message.id: message,
                          for (final message in rawMessages) message.id: message,
                        };
                        final allLoadedMessages = mergedById.values.toList()
                          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
                        final messages = allLoadedMessages
                            .where((m) => !_blockedUids.contains(m.senderId))
                            .where((m) {
                              if (_searchQuery.isEmpty) return true;
                              final matchesFormatted =
                                  _scope != ChatScope.privateRoom &&
                                  _formatTextForScript(m.text)
                                      .toLowerCase()
                                      .contains(_searchQuery);
                              return m.text.toLowerCase().contains(_searchQuery) ||
                                  matchesFormatted ||
                                  m.senderName.toLowerCase().contains(_searchQuery);
                            })
                            .toList();
                        final latestId = allLoadedMessages.isNotEmpty
                            ? allLoadedMessages.last.id
                            : null;
                        _visibleLatestMessageId = latestId;
                        if (latestId != null) {
                          _markActiveRoomRead(
                            _scope,
                            activeRoomId,
                            messageTime: allLoadedMessages.last.createdAt,
                          );
                        }
                        final streamRoomKey = _historyKey(_scope, activeRoomId);
                        final changedRoom = _lastKnownStreamRoomKey != streamRoomKey;
                        if (changedRoom) {
                          _lastKnownStreamRoomKey = streamRoomKey;
                          _lastKnownLatestId = latestId;
                          _lastKnownMessageCount = messages.length;
                          _unseenNewCount = 0;
                          unawaited(
                            ChatLocalStore.loadDraft(activeRoomId).then((draft) {
                              if (!mounted ||
                                  _lastKnownStreamRoomKey != streamRoomKey ||
                                  draft.isEmpty ||
                                  _messageController.text.isNotEmpty) {
                                return;
                              }
                              _messageController.text = draft;
                              _messageController.selection =
                                  TextSelection.collapsed(offset: draft.length);
                            }),
                          );
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (!mounted ||
                                _lastKnownStreamRoomKey != streamRoomKey) {
                              return;
                            }
                            _scrollToBottom(animated: false);
                          });
                        } else if (latestId != null && latestId != _lastKnownLatestId) {
                          final addedCount =
                              messages.length > _lastKnownMessageCount &&
                                  _lastKnownMessageCount > 0
                              ? messages.length - _lastKnownMessageCount
                              : 1;
                          final wasInitialized = _lastKnownLatestId != null;
                          _lastKnownLatestId = latestId;
                          _lastKnownMessageCount = messages.length;
                          if (wasInitialized) {
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (!mounted) return;
                              if (_showScrollToBottom) {
                                setState(() {
                                  _unseenNewCount += addedCount;
                                });
                              } else {
                                _scrollToBottom();
                              }
                            });
                          }
                        } else {
                          _lastKnownMessageCount = messages.length;
                          if (messages.isEmpty) _lastKnownLatestId = null;
                        }

                        if (messages.isEmpty) {
                          if (_searchQuery.isNotEmpty) {
                            final canLoadOlder = _hasMoreOlderByRoom[historyKey] ??
                                rawMessages.length >= _pageSize;
                            return Center(
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.search_off_rounded, size: 34),
                                    const SizedBox(height: 8),
                                    Text(
                                      isMm
                                          ? 'လက်ရှိတင်ထားသော စာများထဲတွင် မတွေ့ပါ။'
                                          : 'No match in the messages loaded so far.',
                                      textAlign: TextAlign.center,
                                    ),
                                    if (canLoadOlder) ...[
                                      const SizedBox(height: 8),
                                      TextButton.icon(
                                        onPressed: _loadingOlderRooms.contains(historyKey)
                                            ? null
                                            : () => _loadOlderMessages(
                                                _scope,
                                                activeRoomId,
                                                allLoadedMessages,
                                              ),
                                        icon: const Icon(Icons.history_rounded),
                                        label: Text(
                                          isMm ? 'စာဟောင်းများလည်း ရှာရန်' : 'Search older messages',
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          }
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
                                    _scope == ChatScope.privateRoom
                                        ? (isMm
                                              ? 'ပထမဆုံး စတင်နှုတ်ဆက်လိုက်ပါ!'
                                              : 'Start the conversation!')
                                        : (isMm
                                              ? 'ပါဠိဘာသာဖြင့် ပထမဆုံး စတင်နှုတ်ဆက်လိုက်ပါ!'
                                              : 'Start the conversation in Pāḷi!'),
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _scope == ChatScope.privateRoom
                                        ? (isMm
                                              ? 'မိမိနှစ်သက်ရာ ဘာသာစကားဖြင့် အောက်ပါ စာရိုက်ကွက်မှ စတင်ရေးသားနိုင်ပါသည်။'
                                              : 'Write a message in any language below to start chatting.')
                                        : (isMm
                                              ? 'အောက်ပါ စာရိုက်ကွက်မှ ပါဠိဘာသာဖြင့် စတင်နှုတ်ဆက်နိုင်ပါသည်။'
                                              : 'Write a greeting in Pāḷi below to start chatting.'),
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

                        final hasMore = _hasMoreOlderByRoom[historyKey] ??
                            rawMessages.length >= _pageSize;
                        final offset = hasMore ? 1 : 0;
                        // `reverse: true` anchors offset 0.0 to the latest message
                        // so every room opens straight at the newest message.
                        return ListView.builder(
                          controller: _scrollController,
                          reverse: true,
                          padding: const EdgeInsets.fromLTRB(6, 12, 6, 12),
                          itemCount: messages.length + offset,
                          itemBuilder: (context, index) {
                            if (hasMore && index == messages.length) {
                              return Center(
                                child: TextButton.icon(
                                  onPressed: _loadingOlderRooms.contains(historyKey)
                                      ? null
                                      : () => _loadOlderMessages(
                                          _scope,
                                          activeRoomId,
                                          allLoadedMessages,
                                        ),
                                  icon: _loadingOlderRooms.contains(historyKey)
                                      ? const SizedBox(
                                          width: 15,
                                          height: 15,
                                          child: CircularProgressIndicator(strokeWidth: 2),
                                        )
                                      : const Icon(Icons.history_rounded, size: 16),
                                  label: Text(
                                    isMm
                                        ? 'စာဟောင်းများ ထပ်ကြည့်ရန်'
                                        : 'Load older messages',
                                  ),
                                ),
                              );
                            }
                            final msgIndex = messages.length - 1 - index;
                            final msg = messages[msgIndex];
                            final prevMsg = msgIndex > 0
                                ? messages[msgIndex - 1]
                                : null;
                            final showDateHeader =
                                msgIndex == 0 ||
                                !_isSameDay(
                                  messages[msgIndex - 1].createdAt,
                                  msg.createdAt,
                                );
                            final isFirstInGroup =
                                prevMsg == null ||
                                showDateHeader ||
                                prevMsg.senderId != msg.senderId ||
                                msg.createdAt
                                        .difference(prevMsg.createdAt)
                                        .inMinutes >=
                                    5;
                            final msgKey = _messageKeys.putIfAbsent(
                              msg.id,
                              GlobalKey.new,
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
                                KeyedSubtree(
                                  key: msgKey,
                                  child: _buildMessageCard(
                                    context,
                                    msg,
                                    isMm,
                                    showSenderHeader: isFirstInGroup,
                                    isGroupedWithPrev: !isFirstInGroup,
                                  ),
                                ),
                              ],
                            );
                          },
                        );
                      },
                    ),
                    if (_showScrollToBottom || _unseenNewCount > 0)
                      Positioned(
                        right: 12,
                        bottom: 12,
                        child: _unseenNewCount > 0
                            ? FloatingActionButton.extended(
                                heroTag: 'chat_scroll_bottom',
                                onPressed: () => _scrollToBottom(),
                                icon: const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                ),
                                label: Text(
                                  isMm
                                      ? 'စာအသစ် $_unseenNewCount'
                                      : '$_unseenNewCount new',
                                ),
                              )
                            : FloatingActionButton.small(
                                heroTag: 'chat_scroll_bottom',
                                tooltip: isMm
                                    ? 'အောက်ဆုံးသို့'
                                    : 'Scroll to bottom',
                                onPressed: () => _scrollToBottom(),
                                child: const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                ),
                              ),
                      ),
                  ],
                );
                    if (_scope != ChatScope.directMessage) {
                      return buildMessageStack();
                    }
                    return StreamBuilder<DmRoomSummary?>(
                      stream: _dmRoomStreamFor(activeRoomId),
                      builder: (context, dmSnapshot) {
                        if (dmSnapshot.connectionState ==
                                ConnectionState.waiting &&
                            !dmSnapshot.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        final dmExists = dmSnapshot.data != null;
                        if (!dmExists) {
                          final partner = _pendingDmTargetName?.trim();
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.mark_chat_unread_outlined,
                                    size: 40,
                                    color: colors.primary.withValues(
                                      alpha: 0.7,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    isMm
                                        ? (partner != null && partner.isNotEmpty
                                              ? '$partner ထံ ပထမဆုံး စာတိုပေးပို့ပြီး သီးသန့်စကားပြောခန်း စတင်ပါ။'
                                              : 'ပထမဆုံး စာတိုပေးပို့ပြီး သီးသန့်စကားပြောခန်း စတင်ပါ။')
                                        : (partner != null && partner.isNotEmpty
                                              ? 'Send your first message to start a private chat with $partner.'
                                              : 'Send your first message to start a private chat.'),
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
                        return buildMessageStack();
                      },
                    );
                  },
                ),
        ),
        // Typing indicator
        if (activeRoomId != null)
          StreamBuilder<List<String>>(
            stream: _typingStreamFor(_scope, activeRoomId),
            builder: (context, typingSnap) {
              final typers = typingSnap.data ?? const <String>[];
              if (typers.isEmpty) return const SizedBox.shrink();
              final label = typers.length == 1
                  ? (isMm
                        ? '${_formatUserName(typers.first)} စာရိုက်နေသည်...'
                        : '${_formatUserName(typers.first)} is typing...')
                  : (isMm
                        ? '${typers.length} ဦး စာရိုက်နေသည်...'
                        : '${typers.length} people are typing...');
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                color: colors.surfaceContainerLowest,
                child: Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.primary,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              );
            },
          ),
        // Composer area
        if (activeRoomId != null) _buildComposer(context, isMm),
      ],
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _inChatRoom) {
          setState(() {
            _inChatRoom = false;
            _clearCachedRoomStreams();
          });
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: isMm ? 'နောက်သို့' : 'Back',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => setState(() {
              _inChatRoom = false;
              _clearCachedRoomStreams();
            }),
          ),
          titleSpacing: 0,
          title: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              if (_scope == ChatScope.privateRoom &&
                  _selectedPrivateCode != null) {
                PaliPrivateRoomSheet.show(
                  context,
                  roomCode: _selectedPrivateCode!,
                  isMyanmar: isMm,
                  formatName: _formatUserName,
                  onOpenProfile: (uid, name, profile) => _showUserProfileSheet(
                    context,
                    uid: uid,
                    fallbackName: name,
                    prefetched: profile,
                    isMm: isMm,
                  ),
                  onStartDm: (uid, name) {
                    _openDirectMessage(uid, name);
                    setState(() => _inChatRoom = true);
                  },
                );
              } else {
                _showRoomSwitcherSheet(context, isMm);
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Row(
                children: [
                  if (_scope == ChatScope.directMessage &&
                      (_pendingDmTargetUid?.isNotEmpty ?? false))
                    PaliLiveAvatar(
                      uid: _pendingDmTargetUid!,
                      name: _roomDisplayTitle(isMm),
                      radius: 17,
                    )
                  else if (_scope == ChatScope.privateRoom &&
                      _selectedPrivateCode != null)
                    StreamBuilder<PrivateRoomSummary?>(
                      stream: PaliChatService.watchPrivateRoom(
                        _selectedPrivateCode!,
                      ),
                      builder: (ctx, prSnap) {
                        final photo = prSnap.data?.photoUrl;
                        final hasPhoto =
                            photo != null && photo.startsWith('https://');
                        return CircleAvatar(
                          radius: 17,
                          backgroundColor: colors.tertiaryContainer,
                          backgroundImage:
                              hasPhoto ? NetworkImage(photo) : null,
                          child: hasPhoto
                              ? null
                              : Icon(
                                  Icons.lock_rounded,
                                  size: 17,
                                  color: colors.onTertiaryContainer,
                                ),
                        );
                      },
                    )
                  else
                    CircleAvatar(
                      radius: 17,
                      backgroundColor: colors.primaryContainer,
                      child: Icon(
                        _scope == ChatScope.publicRoom
                            ? Icons.public_rounded
                            : (_scope == ChatScope.directMessage
                                  ? Icons.person_rounded
                                  : Icons.lock_rounded),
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
                        if (_scope == ChatScope.directMessage &&
                            (_pendingDmTargetUid?.isNotEmpty ?? false))
                          PaliLiveNameText(
                            uid: _pendingDmTargetUid!,
                            fallback: _pendingDmTargetName ?? 'Pāḷi Learner',
                            formatName: _formatUserName,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          )
                        else
                          Text(
                            _roomDisplayTitle(isMm),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        if (_scope == ChatScope.directMessage &&
                            (_pendingDmTargetUid?.isNotEmpty ?? false))
                          FutureBuilder<UserPresenceInfo>(
                            future: PaliChatService.getUserPresence(
                              _pendingDmTargetUid!,
                            ),
                            builder: (ctx, snap) {
                              final info = snap.data;
                              if (info == null) {
                                return Text(
                                  _roomDisplaySubtitle(isMm),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                );
                              }
                              final statusText = PaliChatService.formatLastSeen(
                                info.lastSeen,
                                info.isOnline,
                                isMm,
                              );
                              return Text(
                                info.isActivelyOnline
                                    ? '● $statusText'
                                    : statusText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: info.isActivelyOnline
                                      ? Colors.green.shade700
                                      : colors.onSurfaceVariant,
                                  fontWeight: info.isActivelyOnline
                                      ? FontWeight.w600
                                      : null,
                                ),
                              );
                            },
                          )
                        else
                          Text(
                            _roomDisplaySubtitle(isMm),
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
            IconButton(
              tooltip: isMm ? 'နောက်ခံအရောင် ပြောင်းရန်' : 'Chat theme',
              icon: const Icon(Icons.palette_outlined, size: 20),
              onPressed: () => _showChatThemePicker(isMm),
            ),
            if (activeRoomId != null)
              IconButton(
                tooltip: isMm ? 'စာများ ရှာဖွေရန်' : 'Search messages',
                icon: Icon(
                  _isSearchingMessages
                      ? Icons.search_off_rounded
                      : Icons.search_rounded,
                  size: 20,
                ),
                onPressed: () {
                  setState(() {
                    _isSearchingMessages = !_isSearchingMessages;
                    if (!_isSearchingMessages) {
                      _searchController.clear();
                      _searchQuery = '';
                    }
                  });
                },
              ),
            if (_scope == ChatScope.privateRoom && _selectedPrivateCode != null)
              IconButton(
                tooltip: isMm ? 'အဖွဲ့ဝင်များနှင့် အခန်းအချက်အလက်' : 'Members & room info',
                icon: const Icon(Icons.group_outlined, size: 20),
                onPressed: () => PaliPrivateRoomSheet.show(
                  context,
                  roomCode: _selectedPrivateCode!,
                  isMyanmar: isMm,
                  formatName: _formatUserName,
                  onOpenProfile: (uid, name, profile) => _showUserProfileSheet(
                    context,
                    uid: uid,
                    fallbackName: name,
                    prefetched: profile,
                    isMm: isMm,
                  ),
                  onStartDm: (uid, name) {
                    _openDirectMessage(uid, name);
                    setState(() => _inChatRoom = true);
                  },
                ),
              ),
            if (_scope != ChatScope.privateRoom)
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: ActionChip(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  label: Text(
                    _preferredScript == PaliChatScript.myanmar
                        ? (isMm ? 'မြန်မာ' : 'Myanmar')
                        : (isMm ? 'ရိုမာန်' : 'Roman'),
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  tooltip: isMm
                      ? 'ဖတ်ရှုမည့် ပါဠိစာလုံးပုံစံ ပြောင်းရန်'
                      : 'Switch reading script',
                  onPressed: _togglePreferredScript,
                ),
              ),
          ],
        ),
        body: ValueListenableBuilder<ChatUserSettings>(
          valueListenable: PaliChatService.chatSettingsNotifier,
          builder: (context, chatSettings, _) {
            final customBg = resolveDhammaWallpaperBg(
              chatSettings.chatWallpaper,
              theme.brightness == Brightness.dark,
            );
            if (customBg != null) {
              return DhammaChatWallpaper(
                themeId: chatSettings.chatWallpaper,
                child: body,
              );
            }
            return PaliChatWallpaper(
              themeId: _chatWallpaperTheme,
              child: body,
            );
          },
        ),
      ),
    );
  }

  Future<void> _showChatThemePicker(bool isMm) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isMm ? 'စကားပြောခန်း နောက်ခံဒီဇိုင်း' : 'Chat Wallpaper Theme',
                style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final item in [
                    ('saffron', isMm ? 'ရွှေဝါသင်္ကန်း' : 'Saffron Gold', const Color(0xFFD97706)),
                    ('emerald', isMm ? 'မြစိမ်းကြာ' : 'Emerald Lotus', const Color(0xFF0D9488)),
                    ('sapphire', isMm ? 'သမုဒ္ဒရာပြာ' : 'Ocean Sapphire', const Color(0xFF0284C7)),
                    ('amethyst', isMm ? 'ခရမ်းနုရောင်' : 'Royal Amethyst', const Color(0xFF7E22CE)),
                    ('rose', isMm ? 'ကြာပန်းရောင်' : 'Rose Lotus', const Color(0xFFDB2777)),
                    ('midnight', isMm ? 'ညကောင်းကင်' : 'Midnight Indigo', const Color(0xFF1E3A8A)),
                  ])
                    ChoiceChip(
                      avatar: CircleAvatar(backgroundColor: item.$3, radius: 9),
                      label: Text(item.$2),
                      selected: _chatWallpaperTheme == item.$1,
                      onSelected: (_) async {
                        await PaliChatService.setChatWallpaperTheme(item.$1);
                        if (!mounted) return;
                        setState(() => _chatWallpaperTheme = item.$1);
                        if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCorrectionDiff(
    BuildContext context,
    String originalText,
    String correctedText,
    bool isMm,
  ) {
    final theme = Theme.of(context);
    final origWords = originalText.trim().split(RegExp(r'\s+'));
    final corrWords = correctedText.trim().split(RegExp(r'\s+'));
    final origSet = origWords.toSet();
    final corrSet = corrWords.toSet();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.green.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.green.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isMm ? 'ပြင်ဆင်မှု နှိုင်းယှဉ်ချက်' : 'Correction comparison',
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: Colors.green.shade800,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 4,
            runSpacing: 2,
            children: [
              for (final w in origWords)
                Text(
                  w,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: corrSet.contains(w)
                        ? theme.colorScheme.onSurfaceVariant
                        : Colors.red.shade700,
                    decoration: corrSet.contains(w)
                        ? null
                        : TextDecoration.lineThrough,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 3),
          Wrap(
            spacing: 4,
            runSpacing: 2,
            children: [
              for (final w in corrWords)
                Text(
                  w,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: origSet.contains(w)
                        ? theme.colorScheme.onSurface
                        : Colors.green.shade800,
                    fontWeight: origSet.contains(w)
                        ? FontWeight.normal
                        : FontWeight.bold,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Color _senderNameColor(String uid, Brightness brightness) {
    final palette = brightness == Brightness.dark
        ? const [
            Color(0xFF38BDF8), // Sky
            Color(0xFF34D399), // Emerald
            Color(0xFFFBBF24), // Amber
            Color(0xFFC084FC), // Purple
            Color(0xFFF472B6), // Pink
            Color(0xFFFB923C), // Orange
            Color(0xFF2DD4BF), // Teal
            Color(0xFF818CF8), // Indigo
          ]
        : const [
            Color(0xFF0369A1), // Deep Sky
            Color(0xFF0F766E), // Deep Teal
            Color(0xFFB45309), // Deep Amber
            Color(0xFF7E22CE), // Royal Purple
            Color(0xFFBE185D), // Deep Rose
            Color(0xFFC2410C), // Burnt Orange
            Color(0xFF15803D), // Forest Green
            Color(0xFF4338CA), // Deep Indigo
          ];
    var hash = 0;
    for (final code in uid.codeUnits) {
      hash = (hash * 31 + code) & 0x7FFFFFFF;
    }
    return palette[hash % palette.length];
  }

  Widget _buildMessageCard(
    BuildContext context,
    ChatMessage message,
    bool isMm, {
    bool showSenderHeader = true,
    bool isGroupedWithPrev = false,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final myUid = PaliChatService.currentUid;
    final isMine = myUid != null && message.senderId == myUid;
    final isHighlighted = _highlightedMessageId == message.id;
    final timeStr =
        '${message.createdAt.hour.toString().padLeft(2, '0')}:'
        '${message.createdAt.minute.toString().padLeft(2, '0')}';

    final isDark = theme.brightness == Brightness.dark;
    final myGradient = switch (_chatWallpaperTheme) {
      'saffron' => isDark
          ? const [Color(0xFF6E2F16), Color(0xFF964A21)]
          : const [Color(0xFFFBE7D3), Color(0xFFF6D5B6)],
      'sapphire' => isDark
          ? const [Color(0xFF0C4A6E), Color(0xFF0369A1)]
          : const [Color(0xFFD6EEFF), Color(0xFFBAE2FF)],
      'amethyst' => isDark
          ? const [Color(0xFF4C1D95), Color(0xFF6D28D9)]
          : const [Color(0xFFEDE4FF), Color(0xFFDFD0FF)],
      'rose' => isDark
          ? const [Color(0xFF831843), Color(0xFF9D174D)]
          : const [Color(0xFFFFE0EC), Color(0xFFFFCCE0)],
      'midnight' => const [Color(0xFF23396B), Color(0xFF345294)],
      _ => isDark
          ? const [Color(0xFF154237), Color(0xFF1E5D4E)]
          : const [Color(0xFFD4F2E4), Color(0xFFC2EBDA)],
    };
    final otherBubbleColor = switch (_chatWallpaperTheme) {
      'midnight' => const Color(0xFF1C2438),
      'sapphire' => isDark ? const Color(0xFF142235) : const Color(0xFFFFFFFF),
      'amethyst' => isDark ? const Color(0xFF231936) : const Color(0xFFFFFFFF),
      'rose' => isDark ? const Color(0xFF2D1721) : const Color(0xFFFFFFFF),
      _ => isDark ? colors.surfaceContainerHigh : colors.surfaceContainerLowest,
    };
    final bubbleRadius = BorderRadius.only(
      topLeft: Radius.circular(!isMine && isGroupedWithPrev ? 6 : 18),
      topRight: Radius.circular(isMine && isGroupedWithPrev ? 6 : 18),
      bottomLeft: Radius.circular(isMine ? 18 : 4),
      bottomRight: Radius.circular(isMine ? 4 : 18),
    );
    final isActionsExpanded = _expandedActionMessageIds.contains(message.id);

    final showPeerAvatar = !isMine && _scope != ChatScope.directMessage;
    final isFloatingSticker =
        message.stickerId != null &&
        message.stickerId!.isNotEmpty &&
        message.replyToText == null;
    return Dismissible(
      key: ValueKey('swipe_${message.id}'),
      direction: isMine
          ? DismissDirection.endToStart
          : DismissDirection.startToEnd,
      confirmDismiss: (_) async {
        setState(() {
          _editingMessage = null;
          _replyTo = message;
          _isCorrectionMode = false;
        });
        return false;
      },
      background: Container(
        alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Icon(
          Icons.reply_rounded,
          color: colors.primary.withValues(alpha: 0.75),
        ),
      ),
      child: GestureDetector(
        onLongPress: () => _showMessageQuickActions(message, isMm),
        child: Row(
          mainAxisAlignment:
              isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (showPeerAvatar)
              Padding(
                padding: const EdgeInsets.only(right: 6, bottom: 4),
                child: showSenderHeader
                    ? InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _showUserProfileSheet(
                          context,
                          uid: message.senderId,
                          fallbackName: message.senderName,
                          isMm: isMm,
                        ),
                        child: PaliLiveAvatar(
                          uid: message.senderId,
                          name: message.senderName,
                          radius: 14,
                        ),
                      )
                    : const SizedBox(width: 28),
              ),
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: EdgeInsets.only(
                    top: isGroupedWithPrev ? 2 : 8,
                    bottom: 3,
                    left: isMine ? 44 : 0,
                    right: isMine ? 2 : 36,
                  ),
                  decoration: isFloatingSticker
                      ? BoxDecoration(
                          color: isHighlighted
                              ? colors.tertiaryContainer.withValues(alpha: 0.45)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(20),
                        )
                      : BoxDecoration(
                          color: isHighlighted
                              ? colors.tertiaryContainer
                              : (isMine ? null : otherBubbleColor),
                          gradient: (!isHighlighted && isMine)
                              ? LinearGradient(
                                  colors: myGradient,
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                )
                              : null,
                          borderRadius: bubbleRadius,
                          border: Border.all(
                            color: isHighlighted
                                ? colors.tertiary
                                : (isMine
                                      ? colors.primary.withValues(
                                          alpha: isDark ? 0.45 : 0.30,
                                        )
                                      : colors.outlineVariant.withValues(
                                          alpha: 0.55,
                                        )),
                            width: isHighlighted ? 1.5 : 0.85,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
          child: Padding(
            padding: isFloatingSticker
                ? const EdgeInsets.fromLTRB(4, 2, 4, 2)
                : const EdgeInsets.fromLTRB(13, 9, 10, 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: isFloatingSticker
                  ? (isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start)
                  : CrossAxisAlignment.start,
              children: [
                if (showSenderHeader)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: isMine
                              ? null
                              : () => _showUserProfileSheet(
                                    context,
                                    uid: message.senderId,
                                    fallbackName: message.senderName,
                                    isMm: isMm,
                                  ),
                          child: Text(
                            _formatUserName(message.senderName),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: isMine
                                  ? colors.primary
                                  : _senderNameColor(
                                      message.senderId,
                                      theme.brightness,
                                    ),
                            ),
                          ),
                        ),
                      ),
                      if (message.senderRole == 'super_admin' ||
                          message.senderRole == 'admin') ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            gradient: message.senderRole == 'super_admin'
                                ? const LinearGradient(
                                    colors: [
                                      Color(0xFFB45309),
                                      Color(0xFFD97706),
                                    ],
                                  )
                                : const LinearGradient(
                                    colors: [
                                      Color(0xFF0F766E),
                                      Color(0xFF0D9488),
                                    ],
                                  ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                message.senderRole == 'super_admin'
                                    ? Icons.workspace_premium_rounded
                                    : Icons.shield_rounded,
                                size: 11,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                message.senderRole == 'super_admin'
                                    ? 'Super Admin'
                                    : 'Admin',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  height: 1.1,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(width: 8),
                      Text(
                        message.editedAt != null
                            ? '$timeStr • ${isMm ? 'ပြင်ထား' : 'edited'}'
                            : timeStr,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      if (isMine && _scope == ChatScope.directMessage) ...[
                        const SizedBox(width: 4),
                        Icon(
                          _activeDmOtherReadAt != null &&
                                  !_activeDmOtherReadAt!.isBefore(
                                    message.createdAt,
                                  )
                              ? Icons.done_all_rounded
                              : Icons.done_rounded,
                          size: 14,
                          color: _activeDmOtherReadAt != null &&
                                  !_activeDmOtherReadAt!.isBefore(
                                    message.createdAt,
                                  )
                              ? colors.primary
                              : colors.onSurfaceVariant,
                        ),
                      ],
                    ],
                  )
                else
                  Container(
                    padding: isFloatingSticker
                        ? const EdgeInsets.symmetric(horizontal: 7, vertical: 2)
                        : EdgeInsets.zero,
                    decoration: isFloatingSticker
                        ? BoxDecoration(
                            color: colors.surfaceContainerHighest.withValues(
                              alpha: 0.72,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          )
                        : null,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          message.editedAt != null
                              ? '$timeStr • ${isMm ? 'ပြင်ထား' : 'edited'}'
                              : timeStr,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 10.5,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        if (isMine && _scope == ChatScope.directMessage) ...[
                          const SizedBox(width: 4),
                          Icon(
                            _activeDmOtherReadAt != null &&
                                    !_activeDmOtherReadAt!.isBefore(
                                      message.createdAt,
                                    )
                                ? Icons.done_all_rounded
                                : Icons.done_rounded,
                            size: 13,
                            color: _activeDmOtherReadAt != null &&
                                    !_activeDmOtherReadAt!.isBefore(
                                      message.createdAt,
                                    )
                                ? colors.primary
                                : colors.onSurfaceVariant,
                          ),
                        ],
                      ],
                    ),
                  ),
                if (message.replyToText != null) ...[
                  const SizedBox(height: 6),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => _jumpToMessage(message.replyToId),
                    child: Container(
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
                                      ? '✏️ ပြင်ဆင်အကြံပြုချက် (${_formatUserName(message.replyToSender ?? '')})'
                                      : '✏️ Correction for ${_formatUserName(message.replyToSender ?? '')}')
                                : _formatUserName(message.replyToSender ?? ''),
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: message.isCorrection
                                  ? Colors.green.shade800
                                  : colors.secondary,
                            ),
                          ),
                          Text(
                            _scope == ChatScope.privateRoom
                                ? message.replyToText!
                                : _formatTextForScript(message.replyToText!),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (message.isCorrection && message.replyToText != null) ...[
                  const SizedBox(height: 6),
                  _buildCorrectionDiff(
                    context,
                    _scope == ChatScope.privateRoom
                        ? message.replyToText!
                        : _formatTextForScript(message.replyToText!),
                    _scope == ChatScope.privateRoom
                        ? message.text
                        : _getDisplayText(message),
                    isMm,
                  ),
                ],
                if (message.stickerId != null &&
                    message.stickerId!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  PaliStickerBubble(
                    stickerId: message.stickerId!,
                    fallbackText: _getDisplayText(message),
                    isMyanmar:
                        _preferredScript == PaliChatScript.myanmar,
                  ),
                ] else ...[
                  if (message.imageUrl != null &&
                      message.imageUrl!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    PaliImageAttachment(
                      imageUrl: message.imageUrl!,
                      maxHeight: 220,
                    ),
                  ],
                  const SizedBox(height: 6),
                  _buildInteractiveMessageText(context, message, isMm),
                ],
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
                const SizedBox(height: 2),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isActionsExpanded)
                      Flexible(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: isMm ? 'အသံနားထောင်ရန်' : 'Listen',
                                icon: const Icon(
                                  Icons.volume_up_rounded,
                                  size: 18,
                                ),
                                onPressed: () => TtsService.speakPali(
                                  message.text,
                                ),
                              ),
                              if (_scope != ChatScope.privateRoom)
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: isMm
                                      ? 'AI ဖြင့် သဒ္ဒါစစ်ဆေးရန်'
                                      : 'Check grammar with AI',
                                  icon: Icon(
                                    Icons.auto_awesome_rounded,
                                    size: 18,
                                    color: colors.primary,
                                  ),
                                  onPressed: () => _showAiCheckBottomSheet(
                                    initialText: message.text,
                                    isMm: isMm,
                                    allowApplyToComposer: false,
                                  ),
                                ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: isMm
                                    ? 'စကားလုံး အဓိပ္ပာယ်ကြည့်ရန်'
                                    : 'Lookup words',
                                icon: const Icon(
                                  Icons.menu_book_outlined,
                                  size: 18,
                                ),
                                onPressed: () =>
                                    _showWordLookupSheet(message.text),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: isMm
                                    ? 'မှတ်ထားသည်များထဲ သိမ်းရန်'
                                    : 'Save sentence',
                                icon: const Icon(
                                  Icons.bookmark_add_outlined,
                                  size: 18,
                                ),
                                onPressed: () =>
                                    _saveMessageSentence(message.text, isMm),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: isMm ? 'ပြန်ဖြေရန်' : 'Reply',
                                icon: const Icon(
                                  Icons.reply_rounded,
                                  size: 18,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _editingMessage = null;
                                    _replyTo = message;
                                    _isCorrectionMode = false;
                                  });
                                },
                              ),
                              PopupMenuButton<String>(
                                icon: const Icon(
                                  Icons.more_horiz_rounded,
                                  size: 18,
                                ),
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
                          if (!isMine)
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
                        ),
                      ),
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        setState(() {
                          if (isActionsExpanded) {
                            _expandedActionMessageIds.remove(message.id);
                          } else {
                            _expandedActionMessageIds.add(message.id);
                          }
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        child: Icon(
                          isActionsExpanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          size: 18,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
        ],
      ),
    ),
  );
  }

  Future<void> _saveMessageSentence(String rawText, bool isMm) async {
    final trimmed = rawText.trim();
    final savedText = _scope == ChatScope.privateRoom
        ? trimmed
        : (PaliTransliteration.isRomanPali(trimmed)
              ? trimmed
              : PaliTransliteration.myanmarToRoman(trimmed).trim());
    final added = await PaliChatService.saveSentenceToSavedWords(savedText);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          added
              ? (isMm
                    ? '“မှတ်ထားသည်များ” ထဲသို့ သိမ်းဆည်းပြီးပါပြီ။'
                    : 'Saved to your Saved list.')
              : (isMm
                    ? 'သိမ်းဆည်းပြီးသား ဖြစ်ပါသည်။'
                    : 'Already in your Saved list.'),
        ),
      ),
    );
  }

  Future<void> _showMessageQuickActions(ChatMessage message, bool isMm) async {
    final roomId = _activeRoomId;
    final myUid = PaliChatService.currentUid;
    final isMine = myUid != null && message.senderId == myUid;
    final canEdit =
        isMine &&
        DateTime.now().difference(message.createdAt) <=
            const Duration(minutes: 5);

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        final theme = Theme.of(sheetCtx);
        final colors = theme.colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (roomId != null)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (final key in kPaliReactionKeys)
                        FilledButton.tonal(
                          onPressed: () {
                            Navigator.pop(sheetCtx);
                            PaliChatService.toggleReaction(
                              roomId: roomId,
                              messageId: message.id,
                              reactionKey: key,
                              scope: _scope,
                            );
                          },
                          child: Text(
                            '${_reactionEmoji(key)} ${_reactionLabel(key, isMm)}',
                          ),
                        ),
                    ],
                  ),
                const SizedBox(height: 8),
                ListTile(
                  leading: const Icon(Icons.reply_rounded),
                  title: Text(isMm ? 'ပြန်ဖြေရန်' : 'Reply'),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    setState(() {
                      _editingMessage = null;
                      _replyTo = message;
                      _isCorrectionMode = false;
                    });
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.edit_note_rounded),
                  title: Text(
                    isMm ? 'ပြင်ဆင်အကြံပြုရန်' : 'Suggest correction',
                  ),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    setState(() {
                      _editingMessage = null;
                      _replyTo = message;
                      _isCorrectionMode = true;
                      _messageController.text = message.text;
                    });
                  },
                ),
                ListTile(
                  leading: Icon(
                    Icons.star_outline_rounded,
                    color: Colors.amber.shade700,
                  ),
                  title: Text(
                    isMm
                        ? 'သိမ်းထားမည် (၁၅ ရက်ပြည့်လည်း မပျက်)'
                        : 'Star / Keep permanently',
                  ),
                  onTap: () async {
                    Navigator.pop(sheetCtx);
                    final nowStarred = await ChatLocalStore.toggleStarMessage(
                      StarredChatMessage(
                        messageId: message.id,
                        roomId: roomId ?? '',
                        senderName: _formatUserName(message.senderName),
                        text: _getDisplayText(message),
                        createdAtMs: message.createdAt.millisecondsSinceEpoch,
                        starredAtMs: DateTime.now().millisecondsSinceEpoch,
                      ),
                    );
                    HapticService.success();
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          nowStarred
                              ? (isMm
                                    ? 'သိမ်းထားသော စာများထဲ ထည့်ပြီးပါပြီ။'
                                    : 'Saved to Starred Messages.')
                              : (isMm
                                    ? 'သိမ်းထားမှုမှ ဖယ်ရှားပြီးပါပြီ။'
                                    : 'Removed from Starred Messages.'),
                        ),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.menu_book_rounded),
                  title: Text(
                    isMm
                        ? 'အဓိပ္ပာယ် / သဒ္ဒါ ခွဲကြည့်ရန်'
                        : 'Look up words in message',
                  ),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    TapToLookupPaliText.showSentenceLookupSheet(
                      context,
                      sentence: _getDisplayText(message),
                      isMyanmar: isMm,
                      savedWords: const <String>{},
                      onSavedWordToggle: (word) => _saveMessageSentence(
                        isMm ? word.paliMm : word.paliRoman,
                        isMm,
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.bookmark_add_outlined),
                  title: Text(
                    isMm ? 'မှတ်ထားသည်များထဲ သိမ်းရန်' : 'Save to Saved',
                  ),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _saveMessageSentence(message.text, isMm);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.copy_rounded),
                  title: Text(isMm ? 'စာသား ကူးယူရန်' : 'Copy text'),
                  onTap: () async {
                    Navigator.pop(sheetCtx);
                    await Clipboard.setData(
                      ClipboardData(text: _getDisplayText(message)),
                    );
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(isMm ? 'ကူးယူပြီးပါပြီ။' : 'Copied.'),
                      ),
                    );
                  },
                ),
                if (canEdit)
                  ListTile(
                    leading: const Icon(Icons.edit_rounded),
                    title: Text(isMm ? 'စာပြင်ဆင်ရန်' : 'Edit message'),
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      setState(() {
                        _replyTo = null;
                        _isCorrectionMode = false;
                        _editingMessage = message;
                        _messageController.text = message.text;
                      });
                    },
                  ),
                if ((isMine ||
                        _myAdminRole != null ||
                        PaliChatService.isSuperAdmin) &&
                    roomId != null)
                  ListTile(
                    leading: Icon(Icons.delete_outline, color: colors.error),
                    title: Text(
                      isMine
                          ? (isMm ? 'ဖျက်ရန်' : 'Delete')
                          : (isMm ? '🛡️ Admin ဖျက်ရန်' : '🛡️ Admin Delete'),
                      style: TextStyle(color: colors.error),
                    ),
                    onTap: () async {
                      Navigator.pop(sheetCtx);
                      await PaliChatService.deleteMessage(
                        roomId: roomId,
                        messageId: message.id,
                        scope: _scope,
                      );
                      if (!isMine) {
                        await PaliChatService.logAdminAction(
                          action: 'admin_delete_message',
                          targetUid: message.senderId,
                          targetName: message.senderName,
                          details: message.text,
                        );
                      }
                    },
                  ),
                if (!isMine &&
                    (_myAdminRole != null || PaliChatService.isSuperAdmin)) ...[
                  ListTile(
                    leading: const Icon(Icons.volume_off_rounded),
                    title: Text(
                      isMm
                          ? '🔇 ၂၄ နာရီ Mute မည်'
                          : '🔇 Mute Sender (24h)',
                    ),
                    onTap: () async {
                      Navigator.pop(sheetCtx);
                      await PaliChatService.sanctionUser(
                        targetUid: message.senderId,
                        targetName: message.senderName,
                        status: 'muted',
                        reason: 'Muted from chat room',
                        duration: const Duration(hours: 24),
                      );
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            isMm
                                ? '${message.senderName} ကို ၂၄ နာရီ Mute ပြီးပါပြီ။'
                                : 'Muted ${message.senderName} for 24h.',
                          ),
                        ),
                      );
                    },
                  ),
                  ListTile(
                    leading: Icon(Icons.block_rounded, color: colors.error),
                    title: Text(
                      isMm ? '🚫 Ban မည်' : '🚫 Ban Sender',
                      style: TextStyle(color: colors.error),
                    ),
                    onTap: () async {
                      Navigator.pop(sheetCtx);
                      await PaliChatService.sanctionUser(
                        targetUid: message.senderId,
                        targetName: message.senderName,
                        status: 'banned',
                        reason: 'Banned from chat room',
                      );
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            isMm
                                ? '${message.senderName} ကို Ban ပြီးပါပြီ။'
                                : 'Banned ${message.senderName}.',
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

  Future<void> _showUserProfileSheet(
    BuildContext context, {
    required String uid,
    required String fallbackName,
    PublicUserProfile? prefetched,
    required bool isMm,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => StreamBuilder<PublicUserProfile?>(
        initialData: prefetched,
        stream: PaliChatService.watchPublicProfile(uid),
        builder: (ctx, snap) => StreamBuilder<String?>(
          stream: PaliChatService.watchUserAdminRole(uid),
          builder: (ctx, roleSnap) {
            final profile = snap.data;
            final adminRole = roleSnap.data;
            final theme = Theme.of(ctx);
            final colors = theme.colorScheme;
            final displayName = PaliNameHelper.formatDisplayNameWithRole(
              rawName: profile?.displayName ?? fallbackName,
              userRole: profile?.userRole,
              isMyanmar: isMm,
            );
            final initialBase = PaliNameHelper.cleanNameForInitial(displayName);
            final initial = initialBase.isNotEmpty
                ? initialBase.characters.first.toUpperCase()
                : 'P';
            final rankMeta = paliRankMeta(profile?.paliLevel ?? 'vidu');
            final rankColor = Color(rankMeta.colorValue);
            final level = rankMeta.label(isMm);
            final bio = _formatTextForScript(profile?.bio ?? '');
            final allowDm = profile?.allowDm ?? true;
            final isOnline = profile?.isActivelyOnline ?? false;
            final isTeacher = profile?.isTeacher ?? false;
            final isSelf = uid == PaliChatService.currentUid;
            final isProfilePublic = (profile?.profilePublic ?? true) || isSelf;

            Widget buildRankAndAuthorityBadges() {
              return Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  if (adminRole == 'super_admin')
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFB45309), Color(0xFFD97706)],
                        ),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.workspace_premium_rounded,
                            size: 14,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isMm ? 'Super Admin' : 'Super Admin',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (adminRole == 'admin')
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colors.primary,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.admin_panel_settings_rounded,
                            size: 14,
                            color: colors.onPrimary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Admin',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: colors.onPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (isTeacher)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F766E).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: const Color(0xFF0F766E).withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.verified_rounded,
                            size: 14,
                            color: Color(0xFF0F766E),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isMm ? 'ဆရာ (Teacher)' : 'Teacher',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F766E),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: rankColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: rankColor.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.workspace_premium_rounded,
                          size: 14,
                          color: rankColor,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          level,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: rankColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }

            if (!isProfilePublic) {
              return SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      buildPaliAvatar(
                        context: ctx,
                        name: displayName,
                        avatarIcon: profile?.avatarIcon,
                        avatarColor: profile?.avatarColor,
                        avatarPhotoUrl: profile?.avatarPhotoUrl,
                        radius: 34,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        displayName,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      buildRankAndAuthorityBadges(),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHighest.withValues(
                            alpha: 0.55,
                          ),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: colors.outlineVariant),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.lock_outline_rounded,
                              size: 18,
                              color: colors.onSurfaceVariant,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                isMm
                                    ? 'ဤအသုံးပြုသူသည် ကိုယ်ရေးအချက်အလက်ကို သီးသန့်ပိတ်ထားပါသည်။'
                                    : 'This user keeps their profile private.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            final showPersonal = profile?.showPersonalInfo ?? true;
            final roleText = switch (profile?.userRole) {
              'bhikkhu' => isMm ? 'ရဟန်းတော်' : 'Bhikkhu',
              'samanera' => isMm ? 'သာမဏေ' : 'Sāmaṇera',
              'silashin' => isMm ? 'သီလရှင်' : 'Sīlashin',
              'upasaka' => isMm ? 'အမျိုးသား' : 'Male',
              'upasika' => isMm ? 'အမျိုးသမီး' : 'Female',
              _ => null,
            };

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(
                      children: [
                        buildPaliAvatar(
                          context: ctx,
                          name: initial,
                          avatarIcon: profile?.avatarIcon,
                          avatarColor: profile?.avatarColor,
                          avatarPhotoUrl: profile?.avatarPhotoUrl,
                          radius: 36,
                        ),
                        if (isOnline)
                          Positioned(
                            right: 2,
                            bottom: 2,
                            child: Container(
                              width: 14,
                              height: 14,
                              decoration: BoxDecoration(
                                color: Colors.green,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: colors.surface,
                                  width: 2,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            displayName,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (isTeacher) ...[
                          const SizedBox(width: 6),
                          Icon(
                            Icons.verified_rounded,
                            size: 20,
                            color: colors.primary,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    buildRankAndAuthorityBadges(),
                    if (profile != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        isOnline
                            ? '● ${PaliChatService.formatLastSeen(profile.lastSeen, profile.isOnline, isMm)}'
                            : PaliChatService.formatLastSeen(
                                profile.lastSeen,
                                profile.isOnline,
                                isMm,
                              ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: isOnline
                              ? Colors.green.shade700
                              : colors.onSurfaceVariant,
                          fontWeight: isOnline
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                    ],
                  if (roleText != null ||
                      (showPersonal &&
                          (profile?.effectiveVassa != null ||
                              profile?.effectiveAge != null))) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      alignment: WrapAlignment.center,
                      children: [
                        if (roleText != null)
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text(roleText, style: const TextStyle(fontSize: 12)),
                          ),
                        if (showPersonal && profile?.effectiveVassa != null)
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text(
                              isMm
                                  ? '${profile!.effectiveVassa} ဝါ'
                                  : '${profile!.effectiveVassa} Vassa',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        if (showPersonal && profile?.effectiveAge != null)
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text(
                              isMm
                                  ? 'အသက် ${profile!.effectiveAge}'
                                  : 'Age ${profile!.effectiveAge}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                      ],
                    ),
                  ],
                  if (bio.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      bio,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                  const SizedBox(height: 12),
                  if (uid != PaliChatService.currentUid &&
                      PaliChatService.hasVerifiedEmailSession)
                    StreamBuilder<FriendRelation?>(
                      stream: PaliChatService.watchFriendRelationWith(uid),
                      builder: (ctx, frSnap) {
                        final rel = frSnap.data;
                        final myUid = PaliChatService.currentUid ?? '';
                        if (rel == null) {
                          return SizedBox(
                            width: double.infinity,
                            child: FilledButton.tonalIcon(
                              onPressed: () =>
                                  PaliChatService.sendFriendRequest(uid),
                              icon: const Icon(
                                Icons.person_add_outlined,
                                size: 18,
                              ),
                              label: Text(
                                isMm
                                    ? 'သူငယ်ချင်း အပ်မည်'
                                    : 'Add Friend',
                              ),
                            ),
                          );
                        }
                        if (rel.isAccepted) {
                          return SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () =>
                                  PaliChatService.removeFriendOrRequest(
                                    rel.pairId,
                                  ),
                              icon: const Icon(
                                Icons.group_rounded,
                                size: 18,
                              ),
                              label: Text(
                                isMm
                                    ? 'သူငယ်ချင်း (ဖြုတ်ရန်)'
                                    : 'Friends · Unfriend',
                              ),
                            ),
                          );
                        }
                        if (rel.isIncomingFor(myUid)) {
                          return Row(
                            children: [
                              Expanded(
                                child: FilledButton.icon(
                                  onPressed: () =>
                                      PaliChatService.acceptFriendRequest(
                                        rel.pairId,
                                      ),
                                  icon: const Icon(
                                    Icons.check_rounded,
                                    size: 18,
                                  ),
                                  label: Text(
                                    isMm ? 'လက်ခံမည်' : 'Accept Request',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                onPressed: () =>
                                    PaliChatService.removeFriendOrRequest(
                                      rel.pairId,
                                    ),
                                child: Text(isMm ? 'ငြင်း' : 'Decline'),
                              ),
                            ],
                          );
                        }
                        return SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                PaliChatService.removeFriendOrRequest(
                                  rel.pairId,
                                ),
                            icon: const Icon(Icons.close_rounded, size: 18),
                            label: Text(
                              isMm
                                  ? 'တောင်းဆိုမှု ပို့ထားပြီး (ပယ်ဖျက်)'
                                  : 'Request Sent · Cancel',
                            ),
                          ),
                        );
                      },
                    ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      if (allowDm && _scope != ChatScope.directMessage)
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () async {
                              Navigator.pop(sheetCtx);
                              final dmId = await PaliChatService.sendWaveDm(
                                targetUid: uid,
                                targetName:
                                    profile?.displayName ?? fallbackName,
                              );
                              if (!mounted) return;
                              if (dmId != null) {
                                _openDirectMessage(
                                  uid,
                                  profile?.displayName ?? fallbackName,
                                );
                                setState(() => _inChatRoom = true);
                              }
                            },
                            icon: const Text('👋', style: TextStyle(fontSize: 15)),
                            label: Text(isMm ? 'နှုတ်ဆက်မည်' : 'Wave'),
                          ),
                        ),
                      if (allowDm && _scope != ChatScope.directMessage)
                        const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            Navigator.pop(sheetCtx);
                            await PaliChatService.blockUser(
                              uid,
                              displayName:
                                  profile?.displayName ?? fallbackName,
                            );
                            if (!mounted) return;
                            setState(() => _blockedUids.add(uid));
                          },
                          icon: const Icon(Icons.block_rounded, size: 18),
                          label: Text(isMm ? 'ပိတ်ပင်ရန်' : 'Block'),
                        ),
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
    );
  }

  Future<void> _showDmOptionsSheet(
    DmRoomSummary dm,
    String myUid,
    bool isMm,
  ) async {
    final otherUid = dm.otherUid(myUid);
    final otherName = _formatUserName(dm.otherName(myUid));
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        final theme = Theme.of(sheetCtx);
        final colors = theme.colorScheme;
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Row(
                  children: [
                    PaliLiveAvatar(
                      uid: otherUid,
                      name: otherName,
                      radius: 18,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        otherName,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(
                  _mutedChatRoomIds.contains(dm.id)
                      ? Icons.notifications_active_outlined
                      : Icons.volume_off_rounded,
                ),
                title: Text(
                  _mutedChatRoomIds.contains(dm.id)
                      ? (isMm ? 'အသိပေးချက် ပြန်ဖွင့်ရန်' : 'Unmute notifications')
                      : (isMm ? 'အသိပေးချက် အသံပိတ်ရန်' : 'Mute notifications'),
                ),
                onTap: () async {
                  Navigator.pop(sheetCtx);
                  await _toggleChatRoomMute(dm.id);
                },
              ),
              ListTile(
                leading: const Icon(Icons.person_outline_rounded),
                title: Text(isMm ? 'ပရိုဖိုင်ကြည့်ရန်' : 'View profile'),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  _showUserProfileSheet(
                    context,
                    uid: otherUid,
                    fallbackName: otherName,
                    isMm: isMm,
                  );
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: colors.error,
                ),
                title: Text(
                  isMm ? 'စာရင်းမှ ဖယ်ရှားရန်' : 'Remove from DM list',
                  style: TextStyle(color: colors.error),
                ),
                subtitle: Text(
                  isMm
                      ? 'စာအသစ်ပြန်ဝင်လာမှ စာရင်းထဲ ပြန်ပေါ်လာမည်'
                      : 'Reappears if a new message arrives',
                ),
                onTap: () async {
                  Navigator.pop(sheetCtx);
                  await PaliChatService.hideDmRoom(dm.id);
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        isMm
                            ? '$otherName ကို စာရင်းမှ ဖယ်ရှားပြီးပါပြီ။'
                            : 'Removed $otherName from DM list.',
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                leading: Icon(Icons.block_rounded, color: colors.error),
                title: Text(
                  isMm ? 'အသုံးပြုသူကို ပိတ်ပင်ရန်' : 'Block user',
                  style: TextStyle(color: colors.error),
                ),
                onTap: () async {
                  Navigator.pop(sheetCtx);
                  await PaliChatService.blockUser(
                    otherUid,
                    displayName: otherName,
                  );
                  if (!mounted) return;
                  setState(() => _blockedUids.add(otherUid));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        isMm
                            ? '$otherName ကို ပိတ်ပင်ပြီးပါပြီ။'
                            : 'Blocked $otherName.',
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showAiCheckBottomSheet({
    required String initialText,
    required bool isMm,
    required bool allowApplyToComposer,
  }) async {
    final trimmed = initialText.trim();
    if (trimmed.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMm
                ? 'AI ဖြင့် စစ်ဆေးရန် ပါဠိဝါကျ အရင်ရိုက်ထည့်ပါဗျ။'
                : 'Type a Pāḷi sentence first to check with AI.',
          ),
        ),
      );
      return;
    }

    final future = PaliAiCheckerService.checkSentence(
      text: trimmed,
      isMyanmar: isMm,
    );

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetCtx) {
        final theme = Theme.of(sheetCtx);
        final colors = theme.colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
            child: FutureBuilder<PaliAiCheckResult>(
              future: future,
              builder: (ctx, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 14),
                        Text(
                          isMm
                              ? 'AI မှ ပါဠိသဒ္ဒါ စစ်ဆေးနေပါသည်...'
                              : 'Checking Pāḷi grammar with AI...',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  );
                }
                if (snap.hasError) {
                  final err = snap.error;
                  final errMsg = err is PaliAiCheckerException
                      ? err.localized(isMm)
                      : err.toString().replaceFirst('Exception: ', '');
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 36,
                          color: colors.error,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          errMsg,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.error,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                final res = snap.data!;
                final corrected = isMm
                    ? (res.correctedPaliMm.isNotEmpty
                          ? res.correctedPaliMm
                          : res.correctedPaliRoman)
                    : (res.correctedPaliRoman.isNotEmpty
                          ? res.correctedPaliRoman
                          : res.correctedPaliMm);

                return ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(ctx).height * 0.72,
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.auto_awesome_rounded,
                              color: colors.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                res.isCorrect
                                    ? (isMm
                                          ? 'သဒ္ဒါမှန်ကန်ပါသည်'
                                          : 'Grammatically correct')
                                    : (isMm
                                          ? 'AI သဒ္ဒါပြင်ဆင်ချက်'
                                          : 'AI Grammar Suggestion'),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: res.isCorrect
                                      ? Colors.green.shade700
                                      : colors.primary,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: isMm ? 'အသံနားထောင်ရန်' : 'Listen',
                              icon: const Icon(
                                Icons.volume_up_rounded,
                                size: 20,
                              ),
                              onPressed: () => TtsService.speakPali(
                                corrected.isNotEmpty ? corrected : trimmed,
                              ),
                            ),
                          ],
                        ),
                        if (corrected.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: (res.isCorrect
                                      ? Colors.green
                                      : colors.primary)
                                  .withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: (res.isCorrect
                                        ? Colors.green
                                        : colors.primary)
                                    .withValues(alpha: 0.35),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SelectableText(
                                  corrected,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (isMm &&
                                    res.correctedPaliRoman.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    res.correctedPaliRoman,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                        if (res.explanation.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(
                            res.explanation,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              height: 1.45,
                            ),
                          ),
                        ],
                        if (res.breakdown.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            isMm ? 'ပုဒ်ခွဲသဒ္ဒါ' : 'Word Breakdown',
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colors.primary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          for (final b in res.breakdown)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '• ${b.word}: ',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Expanded(child: Text(b.grammar)),
                                ],
                              ),
                            ),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                isMm
                                    ? 'AI အဖြေသည် အမှားပါနိုင်ပါသည်။ ဆရာများနှင့် တိုက်ဆိုင်စစ်ဆေးပါ။'
                                    : 'AI output may contain errors. Verify with a Pāḷi teacher.',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                final ok = await PaliChatService.reportAiOutput(
                                  inputText: trimmed,
                                  aiOutput: corrected,
                                  reason: 'User flagged AI grammar result',
                                );
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      ok
                                          ? (isMm
                                                ? 'AI ရလဒ်ကို တိုင်ကြားပြီးပါပြီ။'
                                                : 'AI output flagged for review.')
                                          : (isMm
                                                ? 'ကျေးဇူးပြု၍ အကောင့်ဝင်ပြီးမှ တိုင်ကြားပါ။'
                                                : 'Please sign in to report AI output.'),
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.flag_outlined, size: 15),
                              label: Text(
                                isMm ? 'တိုင်ကြား' : 'Flag',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                          ],
                        ),
                        if (allowApplyToComposer && corrected.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: () {
                                _messageController.text = corrected;
                                _messageController.selection =
                                    TextSelection.collapsed(
                                      offset: corrected.length,
                                    );
                                Navigator.pop(sheetCtx);
                              },
                              icon: const Icon(Icons.check_rounded, size: 18),
                              label: Text(
                                isMm
                                    ? 'အမှန်ပြင်ချက်ကို စာရိုက်အကွက်ထဲ ထည့်မည်'
                                    : 'Use corrected sentence',
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Future<void> _showQuickPhrasesSheet(bool isMm) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetCtx) {
        final theme = Theme.of(sheetCtx);
        final colors = theme.colorScheme;
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(sheetCtx).height * 0.6,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                Text(
                  isMm ? 'အသင့်သုံး ပါဠိဝါကျတိုများ' : 'Quick Pāḷi Phrases',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(height: 8),
                for (final phrase in kPaliQuickPhrases)
                  ListTile(
                    dense: true,
                    title: Text(
                      _formatTextForScript(phrase.pali),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      isMm ? phrase.meaningMm : phrase.meaningEn,
                    ),
                    trailing: const Icon(Icons.add_circle_outline_rounded),
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      _insertTextAtCursor(
                        _formatTextForScript(phrase.pali),
                      );
                    },
                  ),
                const Divider(height: 20),
                Text(
                  isMm ? 'ဝါကျ စတင်ပုံစံများ' : 'Sentence Starters',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(height: 8),
                for (final starter in kPaliSentenceStarters)
                  ListTile(
                    dense: true,
                    title: Text(
                      _formatTextForScript(starter.template),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      isMm ? starter.meaningMm : starter.meaningEn,
                    ),
                    trailing: const Icon(Icons.add_circle_outline_rounded),
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      _insertStarter(_formatTextForScript(starter.template));
                    },
                  ),
              ],
            ),
          ),
        );
      },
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
                            : '${_formatUserName(_replyTo!.senderName)}: ${_scope == ChatScope.privateRoom ? _replyTo!.text : _formatTextForScript(_replyTo!.text)}',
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
            ValueListenableBuilder<ChatUserSettings>(
              valueListenable: PaliChatService.chatSettingsNotifier,
              builder: (context, chatSettings, _) {
                if (_scope == ChatScope.privateRoom ||
                    !chatSettings.liveScriptPreview) {
                  return const SizedBox.shrink();
                }
                return ValueListenableBuilder<String>(
                  valueListenable: _composerPreview,
                  builder: (context, preview, _) {
                    if (preview.isEmpty) return const SizedBox.shrink();
                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      color: colors.primaryContainer.withValues(alpha: 0.25),
                      child: Text(
                        preview,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.primary,
                        ),
                      ),
                    );
                  },
                );
              },
            ),
            // Compact Viber-style action strip above composer (Public/DM only).
            if (_scope != ChatScope.privateRoom)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
                child: Row(
                  children: [
                    ActionChip(
                      visualDensity: VisualDensity.compact,
                      avatar: Icon(
                        Icons.auto_awesome_rounded,
                        size: 15,
                        color: colors.primary,
                      ),
                      label: Text(
                        isMm ? 'AI စစ်ဆေးရန်' : 'AI Check',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      onPressed: () => _showAiCheckBottomSheet(
                        initialText: _messageController.text,
                        isMm: isMm,
                        allowApplyToComposer: true,
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      key: const Key('pali_diacritic_toggle_btn'),
                      visualDensity: VisualDensity.compact,
                      selected: _showDiacriticBar,
                      label: const Text(
                        'ā ī ū ṃ',
                        style: TextStyle(fontSize: 11.5),
                      ),
                      onSelected: (v) => setState(() => _showDiacriticBar = v),
                    ),
                    const SizedBox(width: 8),
                    ActionChip(
                      visualDensity: VisualDensity.compact,
                      avatar: const Icon(Icons.mood_rounded, size: 15),
                      label: Text(
                        isMm ? 'စတစ်ကာ' : 'Stickers',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      onPressed: () => PaliStickerPickerSheet.show(
                        context,
                        isMyanmar: isMm,
                        onSelectSticker: (s) => unawaited(_sendSticker(s)),
                      ),
                    ),
                  ],
                ),
              ),
            if (_editingMessage == null)
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _messageController,
                builder: (context, val, _) {
                  final suggestions = PaliStickerService.suggestForText(val.text);
                  if (suggestions.isEmpty) return const SizedBox.shrink();
                  return SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: suggestions.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 6),
                      itemBuilder: (_, idx) {
                        final s = suggestions[idx];
                        return ActionChip(
                          visualDensity: VisualDensity.compact,
                          avatar: Text(s.emojiFallback),
                          label: Text(
                            s.label(isMm),
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          onPressed: () {
                            _messageController.clear();
                            final rid = _activeRoomId;
                            if (rid != null) {
                              unawaited(ChatLocalStore.clearDraft(rid));
                            }
                            unawaited(_sendSticker(s));
                          },
                        );
                      },
                    ),
                  );
                },
              ),
            if (_scope != ChatScope.privateRoom && _showDiacriticBar)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
                child: PaliDiacriticBar(
                  controller: _messageController,
                  isMyanmar: isMm,
                  initiallyExpanded: true,
                  showToggleButton: false,
                  onTextChanged: (value) {
                    final trimmed = value.trim();
                    final nextPreview = trimmed.isEmpty
                        ? ''
                        : (PaliTransliteration.isRomanPali(trimmed)
                              ? PaliTransliteration.romanToMyanmar(trimmed)
                              : PaliTransliteration.myanmarToRoman(trimmed));
                    if (nextPreview != _composerPreview.value) {
                      _composerPreview.value = nextPreview;
                    }
                  },
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
              child: Row(
                children: [
                  if (_editingMessage == null &&
                      (MediaUploadService.isImageUploadEnabled ||
                          _scope != ChatScope.privateRoom))
                    IconButton(
                      tooltip: isMm ? 'ထပ်မံထည့်သွင်းရန်' : 'More',
                      icon: Icon(
                        Icons.add_circle_outline_rounded,
                        color: colors.primary,
                      ),
                      onPressed: _isSending
                          ? null
                          : () => _showComposerAttachSheet(isMm),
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
                          }) => null,
                      textInputAction: TextInputAction.send,
                      onChanged: (value) {
                        if (_scope != ChatScope.privateRoom) {
                          final trimmed = value.trim();
                          final nextPreview = trimmed.isEmpty
                              ? ''
                              : (PaliTransliteration.isRomanPali(trimmed)
                                    ? PaliTransliteration.romanToMyanmar(trimmed)
                                    : PaliTransliteration.myanmarToRoman(trimmed));
                          if (nextPreview != _composerPreview.value) {
                            _composerPreview.value = nextPreview;
                          }
                        } else if (_composerPreview.value.isNotEmpty) {
                          _composerPreview.value = '';
                        }
                        final roomId = _activeRoomId;
                        if (roomId == null) return;
                        unawaited(ChatLocalStore.saveDraft(roomId, value));
                        _typingTimer?.cancel();
                        if (value.trim().isEmpty) {
                          unawaited(
                            PaliChatService.setTyping(
                              scope: _scope,
                              roomId: roomId,
                              isTyping: false,
                            ),
                          );
                          return;
                        }
                        final now = DateTime.now();
                        if (_lastTypingSentAt == null ||
                            now.difference(_lastTypingSentAt!) >
                                const Duration(seconds: 3)) {
                          _lastTypingSentAt = now;
                          unawaited(
                            PaliChatService.setTyping(
                              scope: _scope,
                              roomId: roomId,
                              isTyping: true,
                            ),
                          );
                        }
                        _typingTimer = Timer(const Duration(seconds: 4), () {
                          unawaited(
                            PaliChatService.setTyping(
                              scope: _scope,
                              roomId: roomId,
                              isTyping: false,
                            ),
                          );
                        });
                      },
                      onSubmitted: (_) => _handleSend(),
                      decoration: InputDecoration(
                        hintText: _scope == ChatScope.privateRoom
                            ? (isMm
                                  ? 'မည်သည့်ဘာသာဖြင့်မဆို ရေးသားပါ...'
                                  : 'Write a message in any language...')
                            : (isMm
                                  ? 'ပါဠိဘာသာဖြင့် ရေးသားပါ...'
                                  : 'Write a message in Pāḷi...'),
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
            if (_pendingImageBytes != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.memory(
                        _pendingImageBytes!,
                        width: 56,
                        height: 56,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isMm ? 'ဓာတ်ပုံ ပို့ရန် အသင့်ဖြစ်ပါပြီ' : 'Photo attached',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    IconButton(
                      tooltip: isMm ? 'ဖယ်ရှားရန်' : 'Remove photo',
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () => setState(() {
                        _pendingImage = null;
                        _pendingImageBytes = null;
                      }),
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
  final PaliChatScript preferredScript;
  final String paliLevel;
  final int? avatarColor;

  const _ProfileSettingsResult({
    required this.name,
    required this.allowDm,
    required this.preferredScript,
    required this.paliLevel,
    required this.avatarColor,
  });
}

class _DisplayNameDialog extends StatefulWidget {
  final String? initialName;
  final bool initialAllowDm;
  final PaliChatScript initialScript;
  final String initialLevel;
  final int? initialAvatarColor;
  final String? uid;
  final bool isMyanmar;

  const _DisplayNameDialog({
    required this.initialName,
    required this.initialAllowDm,
    required this.initialScript,
    required this.initialLevel,
    required this.initialAvatarColor,
    required this.uid,
    required this.isMyanmar,
  });

  @override
  State<_DisplayNameDialog> createState() => _DisplayNameDialogState();
}

class _DisplayNameDialogState extends State<_DisplayNameDialog> {
  static const _avatarPalette = <int>[
    0xFF1565C0,
    0xFF2E7D32,
    0xFF6A1B9A,
    0xFFC62828,
    0xFFEF6C00,
    0xFF00838F,
  ];

  late final TextEditingController _controller;
  late bool _allowDm;
  late PaliChatScript _preferredScript;
  late String _paliLevel;
  int? _avatarColor;
  String? _nameError;
  String? _suggestedCleanName;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName ?? '');
    _allowDm = widget.initialAllowDm;
    _preferredScript = widget.initialScript;
    _paliLevel = widget.initialLevel;
    _avatarColor = widget.initialAvatarColor;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _validateLive(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _nameError = null;
        _suggestedCleanName = null;
      });
      return;
    }
    final check = PaliNameHelper.validatePaliName(trimmed);
    setState(() {
      _nameError = check.isValid
          ? null
          : (widget.isMyanmar ? check.reasonMm : check.reasonEn);
      _suggestedCleanName = check.suggestedClean;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final uid = widget.uid;
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(isMm ? 'ပါဠိနာမည် ထည့်သွင်းပါ' : 'Set your Pāḷi display name'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _controller,
              autofocus: true,
              maxLength: 50,
              onChanged: _validateLive,
              decoration: InputDecoration(
                hintText: isMm
                    ? 'ဥပမာ - ဣန္ဒက / မေတ္တာ'
                    : 'e.g. Indaka / Mettā',
                errorText: _nameError,
                errorMaxLines: 3,
                border: const OutlineInputBorder(),
              ),
            ),
            if (_suggestedCleanName != null && _suggestedCleanName!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: ActionChip(
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(Icons.check_rounded, size: 16),
                  label: Text(
                    isMm
                        ? '“$_suggestedCleanName” ကိုသာ သုံးမည်'
                        : 'Use “$_suggestedCleanName”',
                  ),
                  onPressed: () {
                    final clean = _suggestedCleanName!;
                    _controller.text = clean;
                    _controller.selection = TextSelection.fromPosition(
                      TextPosition(offset: clean.length),
                    );
                    _validateLive(clean);
                  },
                ),
              ),
            TextButton.icon(
              onPressed: () async {
                final picked = await PaliNamePickerSheet.show(
                  context,
                  isMyanmar: isMm,
                );
                if (picked != null && mounted) {
                  _controller.text = picked;
                  _controller.selection = TextSelection.fromPosition(
                    TextPosition(offset: picked.length),
                  );
                  _validateLive(picked);
                }
              },
              icon: const Icon(Icons.auto_awesome_rounded, size: 16),
              label: Text(
                isMm
                    ? 'ပါဠိနာမည် ရွေးချယ်ရန်'
                    : 'Pick a Pāḷi name',
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isMm ? 'ဖတ်ရှုမည့် ပါဠိစာလုံးပုံစံ' : 'Preferred Pāḷi script',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text(isMm ? 'မြန်မာပါဠိ' : 'Myanmar Pāḷi'),
                  selected: _preferredScript == PaliChatScript.myanmar,
                  onSelected: (_) => setState(
                    () => _preferredScript = PaliChatScript.myanmar,
                  ),
                ),
                ChoiceChip(
                  label: Text(isMm ? 'ရိုမာန်ပါဠိ' : 'Roman Pāḷi'),
                  selected: _preferredScript == PaliChatScript.roman,
                  onSelected: (_) =>
                      setState(() => _preferredScript = PaliChatScript.roman),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              isMm ? 'ပါဠိလေ့လာမှု အဆင့်' : 'Pāḷi level',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: [
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(isMm ? 'အခြေခံ' : 'Beginner'),
                  selected: _paliLevel == 'beginner',
                  onSelected: (_) => setState(() => _paliLevel = 'beginner'),
                ),
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(isMm ? 'အလယ်အလတ်' : 'Intermediate'),
                  selected: _paliLevel == 'intermediate',
                  onSelected: (_) =>
                      setState(() => _paliLevel = 'intermediate'),
                ),
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(isMm ? 'ကျွမ်းကျင်' : 'Advanced'),
                  selected: _paliLevel == 'advanced',
                  onSelected: (_) => setState(() => _paliLevel = 'advanced'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              isMm ? 'Avatar အရောင်' : 'Avatar color',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                for (final c in _avatarPalette)
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => setState(() => _avatarColor = c),
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: Color(c),
                        shape: BoxShape.circle,
                        border: _avatarColor == c
                            ? Border.all(
                                color: theme.colorScheme.onSurface,
                                width: 2.5,
                              )
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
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
                style: theme.textTheme.labelSmall,
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(isMm ? 'ပယ်ဖျက်မည်' : 'Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final val = _controller.text.trim().replaceAll(RegExp(r'\s+'), ' ');
            final check = PaliNameHelper.validatePaliName(val);
            if (!check.isValid) {
              setState(() {
                _nameError = isMm ? check.reasonMm : check.reasonEn;
                _suggestedCleanName = check.suggestedClean;
              });
              return;
            }
            Navigator.pop(
              context,
              _ProfileSettingsResult(
                name: val,
                allowDm: _allowDm,
                preferredScript: _preferredScript,
                paliLevel: _paliLevel,
                avatarColor: _avatarColor,
              ),
            );
          },
          child: Text(isMm ? 'သိမ်းဆည်းမည်' : 'Save'),
        ),
      ],
    );
  }
}
