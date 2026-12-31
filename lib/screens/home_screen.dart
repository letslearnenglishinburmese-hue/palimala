import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_data.dart';
import '../app_version.dart';
import '../main.dart' show AppLanguage, appData, appDataLoadFailed;
import '../pali_transliteration.dart';
import '../remote_app_config.dart';
import '../services/haptic_service.dart';
import '../services/learning_stats_service.dart';
import '../services/notification_service.dart';
import '../services/pali_chat_service.dart';
import '../services/tts_service.dart';
import '../utils/pali_search_helper.dart';
import '../widgets/announcement_body_text.dart';
import '../widgets/language_mode_switcher.dart';
import '../widgets/pali_moments_view.dart';
import '../widgets/privacy_policy_dialog.dart';
import '../widgets/study_folders_sheet.dart';
import '../widgets/word_share_dialog.dart';
import 'chat_profile_screen.dart';
import 'data_download_sheet.dart';
import 'detail_content_screen.dart';
import 'feedback_sheet.dart';
import 'flashcard_screen.dart';
import 'grammar_reference_screen.dart';
import 'pali_admin_console_screen.dart';
import 'pali_ai_checker_screen.dart';
import 'pali_chat_onboarding_screen.dart';
import 'pali_chat_screen.dart';
import 'pali_game_arena_screen.dart';
import 'pali_podcasts_hub_screen.dart';
import 'pali_practice_lab_screen.dart';
import 'pali_songs_hub_screen.dart';
import 'sub_category_screen.dart';
import 'vocabulary_quiz_screen.dart';

class _SearchWordResult {
  final VocabItem item;
  final MainCategory category;
  final SubCategory subCategory;

  const _SearchWordResult({
    required this.item,
    required this.category,
    required this.subCategory,
  });
}

// 1. Home Screen (Grid View with Modern Square Cards)
class HomeScreen extends StatefulWidget {
  final AppLanguage currentLang;
  final VoidCallback onLanguageToggle;
  final ValueNotifier<int> selectedTab;
  final Set<String> savedWords;
  final ValueChanged<VocabItem> onSavedWordToggle;
  final double textScale;
  final ValueChanged<double> onTextScaleChanged;
  final bool isDarkMode;
  final ValueChanged<bool> onThemeChanged;
  final VoidCallback onCheckCodeUpdate;
  final ValueChanged<bool>? onDrawerChanged;

  const HomeScreen({
    super.key,
    required this.currentLang,
    required this.onLanguageToggle,
    required this.selectedTab,
    required this.savedWords,
    required this.onSavedWordToggle,
    required this.textScale,
    required this.onTextScaleChanged,
    required this.isDarkMode,
    required this.onThemeChanged,
    required this.onCheckCodeUpdate,
    this.onDrawerChanged,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  static const _dailyLearningExcludedIds = {
    'dialogues',
    'conversation_patterns',
    'pali_stories',
    'pali_proverbs',
    'pali_gatha_composition',
  };
  Set<String>? _selectedDailyCategoryIds;
  bool _isRetryingLessonData = false;
  String? _lessonRetryError;
  VocabNotificationPrefs _notiPrefs = const VocabNotificationPrefs();
  Set<String> _seenAdminIds = {};
  int _dailyGoalMinutes = 15;
  int _streakDays = 0;
  int _scholarXp = 0;
  String _scholarLevel = 'vidu';
  String? _profileName;
  String? _avatarIcon;
  int? _avatarColor;
  String? _avatarPhotoUrl;
  bool _chatTabVisited = false;
  final ValueNotifier<({List<AdminAnnouncement> items, bool loading, Object? error})>
  _announcementsState = ValueNotifier(
    (items: const <AdminAnnouncement>[], loading: false, error: null),
  );
  StreamSubscription<List<AdminAnnouncement>>? _announcementsSub;
  bool _announcementsSubscribed = false;
  Timer? _searchDebounce;
  Timer? _presenceHeartbeatTimer;
  int _cachedSearchRevision = -1;
  List<({_SearchWordResult result, String haystack})>? _cachedSearchIndex;

  void _onChatNotificationTarget() {
    if (NotificationService.pendingChatTarget.value == null) return;
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    widget.selectedTab.value = 2;
  }

  void _onVocabNotificationTarget() {
    final target = NotificationService.pendingVocabTarget.value;
    if (target == null || !mounted) return;
    NotificationService.pendingVocabTarget.value = null;

    SubCategory? matchedSub;
    final cats = AppDataRepository.categories;
    // 1. Exact category + subcategory match.
    for (final cat in cats) {
      if (target.catId.isNotEmpty && cat.id != target.catId) continue;
      for (final sub in cat.subCategories) {
        if (target.subTitleEn.isNotEmpty && sub.titleEn == target.subTitleEn) {
          matchedSub = sub;
          break;
        }
      }
      if (matchedSub != null) break;
    }
    // 2. Fallback: find whichever subcategory contains the notified word.
    if (matchedSub == null) {
      final lowerWord = target.wordRoman.toLowerCase();
      for (final cat in cats) {
        for (final sub in cat.subCategories) {
          final list = sub.vocabList;
          if (list != null &&
              list.any((v) => v.paliRoman.toLowerCase() == lowerWord)) {
            matchedSub = sub;
            break;
          }
        }
        if (matchedSub != null) break;
      }
    }

    Navigator.of(context).popUntil((route) => route.isFirst);
    if (matchedSub == null) {
      widget.selectedTab.value = 0;
      return;
    }
    widget.selectedTab.value = 0;
    final subToOpen = matchedSub;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => DetailContentScreen(
          subCategory: subToOpen,
          currentLang: widget.currentLang,
          onLanguageToggle: widget.onLanguageToggle,
          savedWords: widget.savedWords,
          onSavedWordToggle: widget.onSavedWordToggle,
        ),
      ),
    );
  }

  int _lastHandledAnnouncementSignal = 0;
  void _onAnnouncementNotification() {
    final current = NotificationService.pendingAnnouncementSignal.value;
    if (current == _lastHandledAnnouncementSignal || !mounted) return;
    _lastHandledAnnouncementSignal = current;
    Navigator.of(context).popUntil((route) => route.isFirst);
    widget.selectedTab.value = 0;
    final isMm = widget.currentLang == AppLanguage.myanmar;
    unawaited(_showAdminAnnouncementsSheet(isMm));
  }

  int _lastHandledFeedbackSignal = 0;
  void _onFeedbackNotification() {
    final current = NotificationService.pendingFeedbackSignal.value;
    if (current == _lastHandledFeedbackSignal || !mounted) return;
    // Wait until Firebase auth is ready before deciding whether the current
    // account is Super Admin (avoids dropping cold-start alerts).
    if (!PaliChatService.isFirebaseReady || PaliChatService.currentUid == null) {
      return;
    }
    _lastHandledFeedbackSignal = current;
    if (!PaliChatService.isSuperAdmin) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    final isMm = widget.currentLang == AppLanguage.myanmar;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PaliAdminConsoleScreen(
          isMyanmar: isMm,
          isSuperAdmin: true,
          initialTabIndex: 4,
        ),
      ),
    );
  }

  void _onMomentNotification() {
    final momentId = NotificationService.pendingMomentId.value;
    if (momentId == null || momentId.isEmpty || !mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    PaliChatScreen.requestedHubTab.value = 1;
    widget.selectedTab.value = 2;
  }

  void _onFriendsNotification() {
    if (NotificationService.pendingFriendsSignal.value <= 0 || !mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    PaliChatScreen.requestedHubTab.value = 0;
    widget.selectedTab.value = 2;
  }

  void _startPresenceHeartbeat() {
    _presenceHeartbeatTimer?.cancel();
    unawaited(PaliChatService.setOnlineStatus(true));
    _presenceHeartbeatTimer = Timer.periodic(
      const Duration(minutes: 3),
      (_) => unawaited(PaliChatService.setOnlineStatus(true)),
    );
  }

  void _syncAnnouncementsStream() {
    if (_announcementsSubscribed) return;
    if (!NotificationService.firebaseReadyNotifier.value) return;
    _announcementsSubscribed = true;
    unawaited(PaliChatService.refreshUnreadPostsCount());
    _startPresenceHeartbeat();
    _announcementsState.value = (
      items: _announcementsState.value.items,
      loading: true,
      error: null,
    );
    _announcementsSub = NotificationService.watchAdminAnnouncements().listen(
      (items) {
        if (!mounted) return;
        _announcementsState.value = (items: items, loading: false, error: null);
      },
      onError: (Object error) {
        if (!mounted) return;
        _announcementsState.value = (
          items: _announcementsState.value.items,
          loading: false,
          error: error,
        );
      },
    );
  }

  List<MainCategory> get _dailyLearningCategories => appData
      .where((category) => !_dailyLearningExcludedIds.contains(category.id))
      .where(
        (category) => category.subCategories.any(
          (subCategory) => (subCategory.vocabList ?? []).isNotEmpty,
        ),
      )
      .toList(growable: false);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    NotificationService.firebaseReadyNotifier.addListener(
      _syncAnnouncementsStream,
    );
    NotificationService.pendingChatTarget.addListener(
      _onChatNotificationTarget,
    );
    NotificationService.pendingVocabTarget.addListener(
      _onVocabNotificationTarget,
    );
    NotificationService.pendingAnnouncementSignal.addListener(
      _onAnnouncementNotification,
    );
    NotificationService.pendingFeedbackSignal.addListener(
      _onFeedbackNotification,
    );
    NotificationService.pendingMomentId.addListener(
      _onMomentNotification,
    );
    NotificationService.pendingFriendsSignal.addListener(
      _onFriendsNotification,
    );
    _syncAnnouncementsStream();
    if (NotificationService.pendingChatTarget.value != null ||
        NotificationService.pendingVocabTarget.value != null ||
        NotificationService.pendingMomentId.value != null ||
        NotificationService.pendingAnnouncementSignal.value >
            _lastHandledAnnouncementSignal ||
        NotificationService.pendingFeedbackSignal.value >
            _lastHandledFeedbackSignal ||
        NotificationService.pendingFriendsSignal.value > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _onChatNotificationTarget();
        _onVocabNotificationTarget();
        _onMomentNotification();
        _onAnnouncementNotification();
        _onFeedbackNotification();
        _onFriendsNotification();
      });
    }
    unawaited(_loadDailyLearningCategories());
    unawaited(_loadNotificationState());
    unawaited(_loadDailyGoalSummary());
    unawaited(LearningStatsService.recordDailyActive());
  }

  void _openPaliChat() {
    // Always explicitly request hubTab 0 (Chatting) so we never stay stuck on Posts.
    if (PaliChatScreen.requestedHubTab.value == 0) {
      PaliChatScreen.requestedHubTab.value = null;
    }
    PaliChatScreen.requestedHubTab.value = 0;
    widget.selectedTab.value = 2;
  }

  void _openPaliPosts() {
    // Always explicitly request hubTab 1 (Pāḷi Posts) so we never land on Chatting.
    unawaited(PaliChatService.markPostsSeen());
    if (PaliChatScreen.requestedHubTab.value == 1) {
      PaliChatScreen.requestedHubTab.value = null;
    }
    PaliChatScreen.requestedHubTab.value = 1;
    widget.selectedTab.value = 2;
  }

  Future<void> _openProfileFromAppBar(bool isMm) async {
    if (!PaliChatService.hasVerifiedEmailSession) {
      await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (routeContext) => PaliChatOnboardingScreen(
            initialMyanmar: isMm,
            onCompleted: () => Navigator.of(routeContext).pop(true),
            onExit: () => Navigator.of(routeContext).pop(false),
          ),
        ),
      );
      if (!mounted) return;
      await _loadDailyGoalSummary();
      return;
    }
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ChatProfileScreen(
          isMyanmar: isMm,
          requireVerifiedEmail: true,
        ),
      ),
    );
    if (!mounted) return;
    await _loadDailyGoalSummary();
  }

  Future<void> _loadDailyGoalSummary() async {
    final goal = await PaliChatService.getSavedDailyGoalMinutes();
    final stats = await PaliChatService.getStreakAndXp();
    final level = await PaliChatService.getSavedPaliLevel();
    final name = await PaliChatService.getSavedDisplayName();
    final icon = await PaliChatService.getSavedAvatarIcon();
    final color = await PaliChatService.getSavedAvatarColor();
    final photo = await PaliChatService.getSavedAvatarPhotoUrl();
    if (!mounted) return;
    setState(() {
      _dailyGoalMinutes = goal;
      _streakDays = stats.streakDays;
      _scholarXp = stats.xp;
      _scholarLevel = level;
      _profileName = name;
      _avatarIcon = icon;
      _avatarColor = color;
      _avatarPhotoUrl = photo;
    });
  }

  Future<void> _loadNotificationState() async {
    final prefs = await NotificationService.loadPrefs();
    final seen = await NotificationService.getSeenAdminNoticeIds();
    if (!mounted) return;
    setState(() {
      _notiPrefs = prefs;
      _seenAdminIds = seen;
    });
  }

  Future<void> _updateNotiPrefs(VocabNotificationPrefs next, bool isMm) async {
    setState(() => _notiPrefs = next);
    await NotificationService.savePrefs(next);
    if (next.enabled) {
      await NotificationService.requestPermissions();
    }
    await NotificationService.rescheduleVocabNotifications(
      categories: AppDataRepository.categories,
      isMyanmar: isMm,
    );
  }

  String _formatMinutes(int totalMinutes) {
    final h = (totalMinutes ~/ 60).toString().padLeft(2, '0');
    final m = (totalMinutes % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }

  String _notiContentModeLabel(VocabNotiContentMode mode, bool isMm) =>
      switch (mode) {
        VocabNotiContentMode.wordOnly =>
          isMm ? 'စကားလုံးသက်သက်' : 'Word only',
        VocabNotiContentMode.wordWithTranslation =>
          isMm ? 'စကားလုံး + မြန်မာပြန်' : 'Word + Translation',
        VocabNotiContentMode.wordWithExample =>
          isMm ? 'စကားလုံး + မြန်မာပြန် + နမူနာဝါကျ' : 'Word + Example & Meaning',
      };

  Future<void> _showNotificationCategoriesSheet(bool isMm) async {
    final categories = _dailyLearningCategories;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        var selected = _notiPrefs.categoryIds.toSet();
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            final theme = Theme.of(sheetContext);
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
                                ? 'အသိပေးချက် အခန်းများ ရွေးချယ်ရန်'
                                : 'Notification Categories',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setSheetState(() => selected.clear());
                          },
                          child: Text(isMm ? 'အားလုံး' : 'All'),
                        ),
                      ],
                    ),
                    Text(
                      isMm
                          ? 'သတ်မှတ်မထားပါက အခန်းအားလုံးမှ စကားလုံးများကို ပို့ပေးပါမည်။'
                          : 'Leave unchecked to receive words from all categories.',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 320),
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          for (final cat in categories)
                            CheckboxListTile(
                              value: selected.contains(cat.id),
                              title: Text(isMm ? cat.titleMm : cat.titleEn),
                              onChanged: (checked) {
                                setSheetState(() {
                                  if (checked == true) {
                                    selected.add(cat.id);
                                  } else {
                                    selected.remove(cat.id);
                                  }
                                });
                              },
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          _updateNotiPrefs(
                            _notiPrefs.copyWith(
                              categoryIds: selected.toList(),
                            ),
                            isMm,
                          );
                        },
                        child: Text(isMm ? 'သိမ်းဆည်းမည်' : 'Save'),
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

  Future<void> _showAdminAnnouncementsSheet(bool isMm) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        final colors = theme.colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMm ? 'စီမံခန့်ခွဲသူ အသိပေးချက်များ' : 'Announcements',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 380),
                  child: ValueListenableBuilder<
                    ({List<AdminAnnouncement> items, bool loading, Object? error})
                  >(
                    valueListenable: _announcementsState,
                    builder: (context, state, _) {
                      if (state.error != null) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 28),
                          child: Center(
                            child: Text(
                              isMm
                                  ? 'အသိပေးချက်များ ရယူ၍ မရသေးပါ။ အင်တာနက်လိုင်း စစ်ဆေးပါ။'
                                  : 'Could not load announcements. Check your connection.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.error,
                              ),
                            ),
                          ),
                        );
                      }
                      if (state.loading && state.items.isEmpty) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 28),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      final items = state.items;
                      if (items.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 28),
                          child: Center(
                            child: Text(
                              isMm
                                  ? 'လက်ရှိ အသိပေးချက် အသစ် မရှိသေးပါ။'
                                  : 'No announcements yet.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        );
                      }
                      final unseenIds = [
                        for (final item in items)
                          if (!_seenAdminIds.contains(item.id)) item.id,
                      ];
                      if (unseenIds.isNotEmpty) {
                        _seenAdminIds.addAll(unseenIds);
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          unawaited(
                            NotificationService.markAdminNoticesSeen(unseenIds),
                          );
                          if (mounted) setState(() {});
                        });
                      }
                      return ListView.separated(
                        shrinkWrap: true,
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final item = items[index];
                          final title = isMm
                              ? (item.titleMm.isNotEmpty
                                    ? item.titleMm
                                    : item.titleEn)
                              : (item.titleEn.isNotEmpty
                                    ? item.titleEn
                                    : item.titleMm);
                          final body = isMm
                              ? (item.bodyMm.isNotEmpty
                                    ? item.bodyMm
                                    : item.bodyEn)
                              : (item.bodyEn.isNotEmpty
                                    ? item.bodyEn
                                    : item.bodyMm);
                          final dateStr =
                              '${item.createdAt.day}/${item.createdAt.month}/${item.createdAt.year}';
                          return Card(
                            elevation: 0,
                            color: colors.surfaceContainerLow,
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          title,
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                                color: colors.primary,
                                              ),
                                        ),
                                      ),
                                      Text(
                                        dateStr,
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: colors.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                                  if (body.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    AnnouncementBodyText(
                                      text: body,
                                      isMyanmar: isMm,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(height: 1.45),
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
      },
    );
  }

  Future<void> _loadDailyLearningCategories() async {
    final preferences = await SharedPreferences.getInstance();
    final available = _dailyLearningCategories
        .map((category) => category.id)
        .toSet();
    final saved = preferences.getStringList('daily_learning_category_ids');
    if (!mounted) return;
    setState(
      () => _selectedDailyCategoryIds = saved == null
          ? available
          : saved.toSet().intersection(available),
    );
  }

  Future<void> _setDailyLearningCategories(Set<String> ids) async {
    final available = _dailyLearningCategories
        .map((category) => category.id)
        .toSet();
    final selection = ids.intersection(available);
    setState(() => _selectedDailyCategoryIds = selection);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(
      'daily_learning_category_ids',
      selection.toList()..sort(),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startPresenceHeartbeat();
      unawaited(PaliChatService.refreshUnreadPostsCount());
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      _presenceHeartbeatTimer?.cancel();
      unawaited(PaliChatService.setOnlineStatus(false));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _presenceHeartbeatTimer?.cancel();
    unawaited(PaliChatService.setOnlineStatus(false));
    NotificationService.firebaseReadyNotifier.removeListener(
      _syncAnnouncementsStream,
    );
    NotificationService.pendingChatTarget.removeListener(
      _onChatNotificationTarget,
    );
    NotificationService.pendingVocabTarget.removeListener(
      _onVocabNotificationTarget,
    );
    NotificationService.pendingAnnouncementSignal.removeListener(
      _onAnnouncementNotification,
    );
    NotificationService.pendingFeedbackSignal.removeListener(
      _onFeedbackNotification,
    );
    NotificationService.pendingMomentId.removeListener(
      _onMomentNotification,
    );
    NotificationService.pendingFriendsSignal.removeListener(
      _onFriendsNotification,
    );
    unawaited(_announcementsSub?.cancel());
    _announcementsState.dispose();
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  List<({_SearchWordResult result, String haystack})> _getSearchIndex() {
    final rev = appDataRevision.value;
    if (_cachedSearchIndex != null && _cachedSearchRevision == rev) {
      return _cachedSearchIndex!;
    }
    _cachedSearchRevision = rev;
    _cachedSearchIndex = _allSearchableItems()
        .map((r) {
          final haystack = [
            normalizePaliSearch(r.item.paliMm),
            normalizePaliSearch(r.item.paliRoman),
            normalizePaliSearch(r.item.translateMm),
            normalizePaliSearch(r.item.translateEn),
          ].join('\u0000');
          return (result: r, haystack: haystack);
        })
        .toList(growable: false);
    return _cachedSearchIndex!;
  }

  List<_SearchWordResult> _findWords(String query) {
    final normalizedQuery = normalizePaliSearch(query);
    if (normalizedQuery.isEmpty) return [];

    final directMatches = [
      for (final entry in _getSearchIndex())
        if (entry.haystack.contains(normalizedQuery)) entry.result,
    ];
    if (directMatches.isNotEmpty) return directMatches;

    // Fallback: diacritic-insensitive / out-of-order fuzzy matching.
    return [
      for (final entry in _getSearchIndex())
        if (PaliSearchHelper.matchesAny([
          entry.result.item.paliMm,
          entry.result.item.paliRoman,
          entry.result.item.translateMm,
          entry.result.item.translateEn,
        ], query))
          entry.result,
    ];
  }

  List<_SearchWordResult> _allSearchableItems() {
    final results = <_SearchWordResult>[];
    for (final category in RemoteAppConfigRepository.current.apply(
      AppDataRepository.categories,
      includeHidden: true,
    )) {
      for (final subCategory in category.subCategories) {
        for (final item in subCategory.vocabList ?? const <VocabItem>[]) {
          results.add(
            _SearchWordResult(
              item: item,
              category: category,
              subCategory: subCategory,
            ),
          );
        }
        for (final dialogue in subCategory.dialogueList ?? const []) {
          results.add(
            _SearchWordResult(
              item: VocabItem(
                paliMm: dialogue.paliMm,
                paliRoman: dialogue.paliRoman,
                translateMm: dialogue.translateMm,
                translateEn: dialogue.translateEn,
              ),
              category: category,
              subCategory: subCategory,
            ),
          );
        }
        final story = subCategory.story;
        if (story != null) {
          for (final sentence in story.sentences) {
            results.add(
              _SearchWordResult(
                item: VocabItem(
                  paliMm: sentence.paliMm,
                  paliRoman: sentence.paliRoman,
                  translateMm: sentence.translateMm,
                  translateEn: sentence.translateEn,
                ),
                category: category,
                subCategory: subCategory,
              ),
            );
          }
        }
      }
    }
    return results;
  }

  List<_SearchWordResult> _allWords() {
    return [
      for (final category in RemoteAppConfigRepository.current.apply(
        AppDataRepository.categories,
        includeHidden: true,
      ))
        for (final subCategory in category.subCategories)
          for (final item in subCategory.vocabList ?? [])
            _SearchWordResult(
              item: item,
              category: category,
              subCategory: subCategory,
            ),
    ];
  }

  IconData _iconForCategory(MainCategory category) {
    switch (category.id) {
      case 'nouns':
        return Icons.menu_book_rounded;
      case 'verbs':
        return Icons.directions_run_rounded;
      case 'adjectives':
        return Icons.palette_rounded;
      case 'adverbs':
        return Icons.speed_rounded;
      case 'particles':
        return Icons.hub_rounded;
      case 'dialogues':
        return Icons.forum_rounded;
      case 'conversation_patterns':
        return Icons.record_voice_over_rounded;
      case 'pali_stories':
        return Icons.auto_stories_rounded;
      case 'pali_sentence_writing':
        return Icons.edit_note_rounded;
      case 'pali_gatha_composition':
        return Icons.history_edu_rounded;
      case 'pronouns':
        return Icons.groups_rounded;
      case 'prefixes':
        return Icons.extension_rounded;
      case 'pali_proverbs':
        return Icons.format_quote_rounded;
      case 'everyday_phrases':
        return Icons.waving_hand_rounded;
      default:
        return category.icon;
    }
  }

  Widget _buildHome(bool isMm) {
    if (appData.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Row(
            children: [
              Expanded(child: _buildGameArenaCard(isMm)),
              const SizedBox(width: 8),
              Expanded(child: _buildPaliPostsCard(isMm)),
              const SizedBox(width: 8),
              Expanded(child: _buildPaliChatCard(isMm)),
            ],
          ),
          const SizedBox(height: 8),
          _buildPaliSongsBannerCard(isMm),
          const SizedBox(height: 48),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    appDataLoadFailed
                        ? Icons.cloud_off_rounded
                        : Icons.menu_book_outlined,
                    size: 48,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _lessonRetryError ??
                        (isMm
                            ? 'သင်ခန်းစာဒေတာကို ဖွင့်၍မရပါ။ အင်တာနက်မလိုဘဲ ပြန်ဖွင့်ကြည့်နိုင်ပါသည်။'
                            : 'Lesson data could not be opened. You can retry with the bundled offline data.'),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _isRetryingLessonData ? null : _retryLessonData,
                    icon: _isRetryingLessonData
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh_rounded),
                    label: Text(
                      _isRetryingLessonData
                          ? (isMm ? 'ပြန်ဖွင့်နေသည်' : 'Retrying')
                          : (isMm ? 'ပြန်ကြိုးစားရန်' : 'Try again'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }
    final config = RemoteAppConfigRepository.current;
    final selectedIds =
        _selectedDailyCategoryIds ??
        _dailyLearningCategories.map((category) => category.id).toSet();
    final words = _allWords()
        .where((result) => selectedIds.contains(result.category.id))
        .toList(growable: false);
    final today = DateTime.now();
    final dailyWord = words.isEmpty
        ? null
        : words[today.difference(DateTime(today.year)).inDays % words.length]
              .item;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        if (config.home.showDailyWord)
          dailyWord == null
              ? Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFF762319),
                        Color(0xFF9A4329),
                        Color(0xFFB96A36),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.wb_sunny_outlined,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isMm ? 'ယနေ့လေ့လာရန်' : 'WORD OF THE DAY',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        isMm
                            ? 'ယနေ့လေ့လာရန် အမျိုးအစား မရွေးချယ်ရသေးပါ။'
                            : 'No learning categories selected for today.',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 10),
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.2),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => _showDailyCategoriesSheet(isMm),
                        icon: const Icon(Icons.tune_rounded, size: 18),
                        label: Text(
                          isMm
                              ? 'အမျိုးအစားများ ပြန်ရွေးရန်'
                              : 'Choose categories',
                        ),
                      ),
                    ],
                  ),
                )
              : Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(
                colors: [
                  Color(0xFF762319),
                  Color(0xFF9A4329),
                  Color(0xFFB96A36),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.wb_sunny_outlined, color: Colors.white),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isMm ? 'ယနေ့လေ့လာရန်' : 'WORD OF THE DAY',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: isMm ? 'အသံနားထောင်ရန်' : 'Listen',
                      onPressed: () =>
                          TtsService.speakPali(dailyWord.paliRoman),
                      color: Colors.white,
                      icon: const Icon(Icons.volume_up_rounded),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: isMm ? 'စကားလုံး မျှဝေရန်' : 'Share card',
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (dialogContext) =>
                            WordShareDialog(word: dailyWord, isMyanmar: isMm),
                      ),
                      color: Colors.white,
                      icon: const Icon(Icons.share_rounded),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: widget.savedWords.contains(dailyWord.paliRoman)
                          ? (isMm
                                ? 'သိမ်းထားမှုမှ ဖယ်ရန်'
                                : 'Remove saved word')
                          : (isMm ? 'သိမ်းရန်' : 'Save word'),
                      onPressed: () => widget.onSavedWordToggle(dailyWord),
                      color: Colors.white,
                      icon: Icon(
                        widget.savedWords.contains(dailyWord.paliRoman)
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  isMm ? dailyWord.paliMm : dailyWord.paliRoman,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isMm ? dailyWord.translateMm : dailyWord.translateEn,
                  style: const TextStyle(color: Colors.white, fontSize: 17),
                ),
              ],
            ),
          ),
        if (config.home.showStatistics) ...[
          const SizedBox(height: 16),
          _buildStatisticsBanner(isMm),
        ],
        const SizedBox(height: 18),
        if (config.home.showExploreHeading)
          Row(
            children: [
              Expanded(
                child: Text(
                  isMm ? 'အကြောင်းအရာများ' : 'Explore topics',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              TextButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => GrammarReferenceScreen(isMyanmar: isMm),
                  ),
                ),
                icon: const Icon(Icons.table_chart_rounded, size: 18),
                label: Text(isMm ? 'သဒ္ဒါဇယား' : 'Grammar'),
              ),
            ],
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _buildGameArenaCard(isMm)),
            const SizedBox(width: 8),
            Expanded(child: _buildPaliPostsCard(isMm)),
            const SizedBox(width: 8),
            Expanded(child: _buildPaliChatCard(isMm)),
          ],
        ),
        const SizedBox(height: 8),
        _buildPaliSongsBannerCard(isMm),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final colors = Theme.of(context).colorScheme;
            return GridView.builder(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: appData.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.06,
              ),
              itemBuilder: (context, index) {
                final category = appData[index];
                final lessonCount = category.subCategories.length;
                return Card(
                  margin: EdgeInsets.zero,
                  elevation: 1.5,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                      color: colors.outlineVariant.withValues(alpha: 0.45),
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (context) => SubCategoryScreen(
                          category: category,
                          currentLang: widget.currentLang,
                          onLanguageToggle: widget.onLanguageToggle,
                          savedWords: widget.savedWords,
                          onSavedWordToggle: widget.onSavedWordToggle,
                        ),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: colors.primaryContainer.withValues(
                                alpha: 0.72,
                              ),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Icon(
                              _iconForCategory(category),
                              size: 28,
                              color: colors.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            isMm ? category.titleMm : category.titleEn,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              height: 1.25,
                              color: colors.primary,
                            ),
                          ),
                          if (lessonCount > 0) ...[
                            const SizedBox(height: 4),
                            Text(
                              isMm
                                  ? '$lessonCount ခန်း'
                                  : '$lessonCount ${lessonCount == 1 ? 'lesson' : 'lessons'}',
                              style: TextStyle(
                                fontSize: 12,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
        const SizedBox(height: 12),
        _buildDailyStudyGoalCard(isMm),
        const SizedBox(height: 12),
        _buildQuoteOfTheDayCard(isMm, today),
        const SizedBox(height: 12),
        _buildGrammarReferenceCard(isMm),
      ],
    );
  }

  Widget _buildDailyStudyGoalCard(bool isMm) {
    final colors = Theme.of(context).colorScheme;
    final rank = paliRankMeta(_scholarLevel);
    final rankColor = Color(rank.colorValue);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: rankColor.withValues(alpha: 0.35),
          width: 1.1,
        ),
      ),
      child: InkWell(
        key: const Key('home_practice_lab_card'),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => PaliPracticeLabScreen(isMyanmar: isMm),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: rankColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(rank.icon, color: rankColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isMm
                          ? '⚡ ပါဠိ လေ့ကျင့်ခန်းစင်တာ ($_dailyGoalMinutes မိနစ်)'
                          : '⚡ Pāḷi Practice Lab ($_dailyGoalMinutes min/day)',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 10,
                      runSpacing: 2,
                      children: [
                        Text(
                          '${rank.label(isMm)} (${rank.tier}/6)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: rankColor,
                          ),
                        ),
                        Text(
                          isMm
                              ? '🔥 $_streakDays ရက်ဆက်'
                              : '🔥 $_streakDays d streak',
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          '⭐ $_scholarXp XP',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: colors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isMm
                          ? '၃ မိနစ်အမြန် • အမှားပြန်ကျက် • အသံနားထောင် • SRS'
                          : 'Daily Sprint • Mistake Drill • Listening • Smart SRS',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: colors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 16,
                color: rankColor,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickPillarCard({
    required Key cardKey,
    required IconData icon,
    required String title,
    required Color accent,
    required List<Color> gradient,
    required Color textColor,
    required Color iconBg,
    required Color iconFg,
    required VoidCallback onTap,
    ValueNotifier<int>? badgeNotifier,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: accent.withValues(alpha: 0.36), width: 1.15),
      ),
      child: InkWell(
        key: cardKey,
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: gradient,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: iconBg,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(icon, color: iconFg, size: 22),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: textColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (badgeNotifier != null)
                Positioned(
                  right: -2,
                  top: -4,
                  child: ValueListenableBuilder<int>(
                    valueListenable: badgeNotifier,
                    builder: (context, count, _) {
                      if (count <= 0) return const SizedBox.shrink();
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colors.error,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          count >= 20 ? '20+' : '$count',
                          style: TextStyle(
                            color: colors.onError,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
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
  }

  Widget _buildPaliPostsCard(bool isMm) {
    final colors = Theme.of(context).colorScheme;
    return _buildQuickPillarCard(
      cardKey: const Key('home_pali_posts_card'),
      icon: Icons.edit_note_rounded,
      title: isMm ? 'ပါဠိပို့စ်' : 'Pāḷi Posts',
      accent: colors.tertiary,
      gradient: [
        colors.tertiaryContainer.withValues(alpha: 0.78),
        colors.primaryContainer.withValues(alpha: 0.45),
      ],
      textColor: colors.onTertiaryContainer,
      iconBg: colors.tertiary,
      iconFg: colors.onTertiary,
      badgeNotifier: PaliChatService.unreadPostsCountNotifier,
      onTap: _openPaliPosts,
    );
  }

  Widget _buildPaliChatCard(bool isMm) {
    final colors = Theme.of(context).colorScheme;
    return _buildQuickPillarCard(
      cardKey: const Key('home_pali_chat_card'),
      icon: Icons.forum_rounded,
      title: isMm ? 'ပါဠိပြော' : 'Pāḷi Chat',
      accent: colors.secondary,
      gradient: [
        colors.secondaryContainer.withValues(alpha: 0.85),
        colors.primaryContainer.withValues(alpha: 0.45),
      ],
      textColor: colors.onSecondaryContainer,
      iconBg: colors.secondary,
      iconFg: colors.onSecondary,
      badgeNotifier: PaliChatService.unreadChatCountNotifier,
      onTap: _openPaliChat,
    );
  }

  Widget _buildGameArenaCard(bool isMm) {
    final colors = Theme.of(context).colorScheme;
    return _buildQuickPillarCard(
      cardKey: const Key('home_game_arena_card'),
      icon: Icons.sports_esports_rounded,
      title: isMm ? 'ပါဠိဂိမ်း' : 'Pāḷi Games',
      accent: colors.primary,
      gradient: [
        colors.primaryContainer.withValues(alpha: 0.85),
        colors.secondaryContainer.withValues(alpha: 0.65),
      ],
      textColor: colors.onPrimaryContainer,
      iconBg: colors.primary,
      iconFg: colors.onPrimary,
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => PaliGameArenaScreen(isMyanmar: isMm),
        ),
      ),
    );
  }

  void _openPaliSongs() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PaliSongsHubScreen(
          currentLang: widget.currentLang,
          onLanguageToggle: widget.onLanguageToggle,
          savedWords: widget.savedWords,
          onSavedWordToggle: widget.onSavedWordToggle,
        ),
      ),
    );
  }

  void _openPaliPodcasts() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PaliPodcastsHubScreen(
          currentLang: widget.currentLang,
          onLanguageToggle: widget.onLanguageToggle,
          savedWords: widget.savedWords,
          onSavedWordToggle: widget.onSavedWordToggle,
        ),
      ),
    );
  }

  Widget _buildPaliSongsBannerCard(bool isMm) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: _buildAudioFeatureCard(
            cardKey: const Key('home_pali_songs_card'),
            onTap: _openPaliSongs,
            accentColor: Colors.teal,
            icon: Icons.music_note_rounded,
            title: isMm ? 'ပါဠိသီချင်းများ' : 'Pāḷi Songs',
            subtitle: isMm
                ? 'သံစဉ်ဖြင့် လေ့ကျင့်ပါ'
                : 'Synced lyrics & songs',
            colors: colors,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildAudioFeatureCard(
            cardKey: const Key('home_pali_podcasts_card'),
            onTap: _openPaliPodcasts,
            accentColor: Colors.indigo,
            icon: Icons.podcasts_rounded,
            title: isMm ? 'ပါဠိ Podcast' : 'Pāḷi Podcast',
            subtitle: isMm
                ? '၂ ယောက်ပြော စကားဝိုင်း'
                : '2-speaker dialogues',
            colors: colors,
          ),
        ),
      ],
    );
  }

  Widget _buildAudioFeatureCard({
    required Key cardKey,
    required VoidCallback onTap,
    required Color accentColor,
    required IconData icon,
    required String title,
    required String subtitle,
    required ColorScheme colors,
  }) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: accentColor.withValues(alpha: 0.35),
          width: 1.1,
        ),
      ),
      child: InkWell(
        key: cardKey,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                accentColor.withValues(alpha: 0.14),
                colors.primaryContainer.withValues(alpha: 0.42),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: accentColor,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  icon,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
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
    );
  }

  Widget _buildQuoteOfTheDayCard(bool isMm, DateTime today) {
    final quotes = <VocabItem>[];
    for (final cat in appData) {
      if (cat.id == 'pali_proverbs') {
        for (final sub in cat.subCategories) {
          quotes.addAll(sub.vocabList ?? const <VocabItem>[]);
        }
      }
    }
    if (quotes.isEmpty) return const SizedBox.shrink();
    final dayIndex =
        today.difference(DateTime(today.year)).inDays % quotes.length;
    final quote = quotes[dayIndex];
    final colors = Theme.of(context).colorScheme;

    return Card(
      margin: EdgeInsets.zero,
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.45)),
      ),
      color: colors.secondaryContainer.withValues(alpha: 0.35),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.format_quote_rounded,
                  color: colors.primary,
                  size: 20,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    isMm ? 'ယနေ့ ဓမ္မပဒ / သုဘာသိတ' : 'QUOTE OF THE DAY',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: colors.primary,
                    ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: isMm ? 'အသံနားထောင်ရန်' : 'Listen',
                  icon: Icon(Icons.volume_up_rounded, color: colors.primary),
                  onPressed: () => TtsService.speakPali(quote.paliRoman),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: isMm ? 'မျှဝေရန်' : 'Share quote',
                  icon: Icon(Icons.share_rounded, color: colors.primary),
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => WordShareDialog(
                      word: quote,
                      isMyanmar: isMm,
                      categoryTitle: isMm
                          ? 'ပါဠိသုဘာသိတ'
                          : 'Pāḷi Proverbs',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              isMm ? quote.paliMm : quote.paliRoman,
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.bold,
                color: colors.onSurface,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              isMm ? quote.translateMm : quote.translateEn,
              style: TextStyle(
                fontSize: 13.5,
                color: colors.onSurfaceVariant,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGrammarReferenceCard(bool isMm) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 1,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.45)),
      ),
      child: ListTile(
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: colors.primaryContainer.withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            Icons.table_chart_rounded,
            color: colors.onPrimaryContainer,
          ),
        ),
        title: Text(
          isMm ? 'ပါဠိသဒ္ဒါ ဇယားများ' : 'Pāḷi Grammar Reference',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        subtitle: Text(
          isMm
              ? 'နာမ်ဝိဘတ် ၇ ပါးနှင့် အာချာတ်ကြိယာပြောင်းပုံ'
              : '7 Noun Cases & Verb Conjugation Tables',
          style: TextStyle(fontSize: 12.5, color: colors.onSurfaceVariant),
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => GrammarReferenceScreen(isMyanmar: isMm),
          ),
        ),
      ),
    );
  }

  Future<void> _retryLessonData() async {
    setState(() {
      _isRetryingLessonData = true;
      _lessonRetryError = null;
    });
    try {
      await AppDataRepository.reloadBundled();
      if (AppDataRepository.categories.isEmpty) {
        throw StateError('No lesson datasets were loaded.');
      }
    } on Object {
      if (mounted) {
        final isMm = widget.currentLang == AppLanguage.myanmar;
        setState(() {
          _lessonRetryError = isMm
              ? 'သင်ခန်းစာဒေတာကို ဖွင့်မရသေးပါ။ ထပ်မံကြိုးစားပါ။'
              : 'Lesson data is still unavailable. Please try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _isRetryingLessonData = false);
    }
  }

  Widget _buildStatisticsBanner(bool isMm) {
    return ValueListenableBuilder<int>(
      valueListenable: LearningStatsService.statsRevision,
      builder: (context, _, child) {
        return FutureBuilder<LearningStats>(
          future: LearningStatsService.getStats(),
          builder: (context, snapshot) {
            final stats =
                snapshot.data ??
                const LearningStats(
                  streakDays: 0,
                  masteredWordsCount: 0,
                  quizTotalAnswered: 0,
                  quizTotalCorrect: 0,
                );
            final totalWords = _allWords().length;
            final unlockedBadges = stats.badges.where((b) => b.unlocked).length;

            return Card(
              elevation: 1,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Expanded(
                          child: _buildStatItem(
                            icon: Icons.local_fire_department_rounded,
                            iconColor: Colors.deepOrange,
                            value: '${stats.streakDays} ${isMm ? 'ရက်' : 'd'}',
                            label: isMm ? 'ရက်ဆက်' : 'Streak',
                          ),
                        ),
                        Container(
                          height: 36,
                          width: 1,
                          color: Theme.of(context).dividerColor
                              .withValues(alpha: 0.5),
                        ),
                        Expanded(
                          child: _buildStatItem(
                            icon: Icons.menu_book_rounded,
                            iconColor: Theme.of(context).colorScheme.primary,
                            value: '${stats.masteredWordsCount}/$totalWords',
                            label: isMm ? 'လေ့လာပြီး' : 'Learned',
                          ),
                        ),
                        Container(
                          height: 36,
                          width: 1,
                          color: Theme.of(context).dividerColor
                              .withValues(alpha: 0.5),
                        ),
                        Expanded(
                          child: _buildStatItem(
                            icon: Icons.track_changes_rounded,
                            iconColor: Colors.green.shade700,
                            value: stats.quizTotalAnswered == 0
                                ? '—'
                                : '${stats.quizAccuracyPercent}%',
                            label: isMm ? 'တိကျမှု' : 'Accuracy',
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 20),
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () =>
                          _showBadgesAndGoalDialog(context, stats, isMm),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    isMm
                                        ? 'နေ့စဉ်လေ့ကျင့်မှု: ${stats.todayWordsCount} / ${stats.dailyGoal}'
                                        : 'Daily practice: ${stats.todayWordsCount} / ${stats.dailyGoal}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(fontWeight: FontWeight.w600),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '🏆 $unlockedBadges/${stats.badges.length}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelMedium
                                          ?.copyWith(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .primary,
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                    const SizedBox(width: 2),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 16,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: stats.dailyGoalProgress,
                                minHeight: 7,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (stats.dueWordsCount > 0) ...[
                      const SizedBox(height: 12),
                      FilledButton.tonalIcon(
                        onPressed: () => _openDueReviewFlashcards(isMm),
                        icon: const Icon(Icons.history_edu_rounded, size: 18),
                        label: Text(
                          isMm
                              ? 'ယနေ့ ပြန်နွှေးရန် (${stats.dueWordsCount} ခု)'
                              : 'Due Today (${stats.dueWordsCount} words)',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openDueReviewFlashcards(bool isMm) async {
    final dueKeys = await LearningStatsService.getDueWordKeys();
    final dueItems = _allWords()
        .where((result) => dueKeys.contains(result.item.paliRoman))
        .map((result) => result.item)
        .toList();
    if (!mounted) return;
    if (dueItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMm
                ? 'ယနေ့ ပြန်နွှေးရန် စကားလုံး မရှိတော့ပါ'
                : 'No words due for review today',
          ),
        ),
      );
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => FlashcardScreen(words: dueItems, isMyanmar: isMm),
      ),
    );
  }

  Future<void> _showBadgesAndGoalDialog(
    BuildContext context,
    LearningStats stats,
    bool isMm,
  ) async {
    var selectedGoal = stats.dailyGoal;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                isMm
                    ? 'နေ့စဉ်လေ့ကျင့်မှု ပန်းတိုင်နှင့် ဂုဏ်ပြုတံဆိပ်များ'
                    : 'Daily Goal & Badges',
              ),
              content: SizedBox(
                width: double.maxFinite,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isMm
                            ? 'နေ့စဉ်လေ့ကျင့်မှု ပန်းတိုင်'
                            : 'Daily Practice Goal',
                        style: Theme.of(context).textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final goal in [5, 10, 15, 20])
                            ChoiceChip(
                              label: Text(isMm ? '$goal ကြိမ်' : '$goal items'),
                              selected: selectedGoal == goal,
                              onSelected: (selected) async {
                                if (!selected) return;
                                setDialogState(() => selectedGoal = goal);
                                await LearningStatsService.setDailyGoal(goal);
                              },
                            ),
                        ],
                      ),
                      const Divider(height: 24),
                      Text(
                        isMm ? 'ဂုဏ်ပြုတံဆိပ်များ' : 'Achievement Badges',
                        style: Theme.of(context).textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      for (final badge in stats.badges)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Opacity(
                                opacity: badge.unlocked ? 1.0 : 0.38,
                                child: Text(
                                  badge.iconEmoji,
                                  style: const TextStyle(fontSize: 26),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            isMm ? badge.titleMm : badge.titleEn,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: badge.unlocked
                                                  ? null
                                                  : Theme.of(context)
                                                        .colorScheme
                                                        .onSurfaceVariant,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          '${(badge.progress * 100).round()}%',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: badge.unlocked
                                                ? Colors.green.shade700
                                                : Theme.of(
                                                    context,
                                                  ).colorScheme.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      isMm
                                          ? badge.descriptionMm
                                          : badge.descriptionEn,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                    const SizedBox(height: 5),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(99),
                                      child: LinearProgressIndicator(
                                        value: badge.progress,
                                        minHeight: 5,
                                        color: badge.unlocked
                                            ? Colors.green.shade600
                                            : Theme.of(
                                                context,
                                              ).colorScheme.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                badge.unlocked
                                    ? Icons.verified_rounded
                                    : Icons.lock_outline_rounded,
                                size: 20,
                                color: badge.unlocked
                                    ? Colors.green.shade700
                                    : Theme.of(context).disabledColor,
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(isMm ? 'ပိတ်ပါ' : 'Close'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required Color iconColor,
    required String value,
    required String label,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 19, color: iconColor),
              const SizedBox(width: 4),
              Text(
                value,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _buildSavedWords(bool isMm) {
    final seenRomans = <String>{};
    final savedWords = _allWords()
        .where(
          (result) =>
              widget.savedWords.contains(result.item.paliRoman) &&
              seenRomans.add(result.item.paliRoman),
        )
        .toList();
    if (savedWords.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isMm ? 'မှတ်ထားသော စကားလုံး မရှိသေးပါ' : 'No saved words yet',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),
              FilledButton.tonalIcon(
                onPressed: () {
                  HapticService.light();
                  StudyFoldersSheet.show(
                    context,
                    isMyanmar: isMm,
                    categories: appData,
                  );
                },
                icon: const Icon(Icons.folder_special_rounded, size: 19),
                label: Text(
                  isMm
                      ? 'ဖိုဒါ / မှားများ / ကြည့်ပြီး စာရင်း'
                      : 'Folders / Weak / Recent',
                ),
              ),
            ],
          ),
        ),
      );
    }

    final practiceWords = savedWords.map((r) => r.item).toList();
    final quizPool = <VocabItem>[...practiceWords];
    if (quizPool.length < 4) {
      for (final candidate in _allWords()) {
        if (quizPool.length >= 4) break;
        if (seenRomans.add(candidate.item.paliRoman)) {
          quizPool.add(candidate.item);
        }
      }
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                HapticService.light();
                StudyFoldersSheet.show(
                  context,
                  isMyanmar: isMm,
                  categories: appData,
                );
              },
              icon: const Icon(Icons.folder_special_rounded, size: 18),
              label: Text(
                isMm
                    ? 'ဖိုဒါများ / မှားများသော / ကြည့်ခဲ့ပြီး'
                    : 'Folders / Weak / Recent',
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (context) => FlashcardScreen(
                        words: practiceWords,
                        isMyanmar: isMm,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.flip_to_back_rounded, size: 18),
                  label: Text(isMm ? 'Flashcard ကျက်မည်' : 'Study Flashcards'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (context) => VocabularyQuizScreen(
                        words: quizPool,
                        isMyanmar: isMm,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.quiz_rounded, size: 18),
                  label: Text(isMm ? 'Quiz ဖြေမည်' : 'Practice Quiz'),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: EdgeInsets.fromLTRB(
              12,
              8,
              12,
              20 + MediaQuery.paddingOf(context).bottom,
            ),
            itemCount: savedWords.length,
            itemBuilder: (context, index) {
              final result = savedWords[index];
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.bookmark_rounded),
                  title: Text(
                    isMm ? result.item.paliMm : result.item.paliRoman,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    '${isMm ? result.item.translateMm : result.item.translateEn}\n'
                    '${isMm ? result.subCategory.titleMm : result.subCategory.titleEn}',
                  ),
                  isThreeLine: true,
                  trailing: IconButton(
                    tooltip: isMm ? 'မှတ်ထားမှုမှ ဖယ်ရန်' : 'Remove saved word',
                    icon: const Icon(Icons.bookmark_remove_outlined),
                    onPressed: () => widget.onSavedWordToggle(result.item),
                  ),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => DetailContentScreen(
                        subCategory: result.subCategory,
                        currentLang: widget.currentLang,
                        onLanguageToggle: widget.onLanguageToggle,
                        savedWords: widget.savedWords,
                        onSavedWordToggle: widget.onSavedWordToggle,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSearch(bool isMm) {
    final results = _findWords(_searchQuery);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            controller: _searchController,
            onChanged: (value) {
              _searchDebounce?.cancel();
              if (value.trim().isEmpty) {
                setState(() => _searchQuery = '');
                return;
              }
              _searchDebounce = Timer(const Duration(milliseconds: 120), () {
                if (mounted) setState(() => _searchQuery = value);
              });
            },
            decoration: InputDecoration(
              hintText: isMm ? 'ပါဠိစကားလုံး ရှာရန်' : 'Search Pāḷi words',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchQuery.isEmpty
                  ? null
                  : IconButton(
                      tooltip: isMm ? 'ဖျက်ရန်' : 'Clear',
                      onPressed: () {
                        _searchDebounce?.cancel();
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                      icon: const Icon(Icons.clear_rounded),
                    ),
              border: const OutlineInputBorder(),
            ),
          ),
        ),
        Expanded(
          child: _searchQuery.trim().isEmpty
              ? Center(
                  child: Text(
                    isMm
                        ? 'ပါဠိစာလုံး သို့မဟုတ် အဓိပ္ပာယ်ကို ရိုက်ရှာပါ'
                        : 'Type a Pāḷi word or meaning to search',
                    textAlign: TextAlign.center,
                  ),
                )
              : results.isEmpty
              ? Center(child: Text(isMm ? 'မတွေ့ပါ' : 'No words found'))
              : ListView.builder(
                  padding: EdgeInsets.fromLTRB(
                    12,
                    0,
                    12,
                    20 + MediaQuery.paddingOf(context).bottom,
                  ),
                  itemCount: results.length,
                  itemBuilder: (context, index) {
                    final result = results[index];
                    return Card(
                      child: ListTile(
                        title: Text(
                          isMm ? result.item.paliMm : result.item.paliRoman,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Text(
                          '${isMm ? result.item.translateMm : result.item.translateEn}\n'
                          '${isMm ? result.subCategory.titleMm : result.subCategory.titleEn}',
                        ),
                        isThreeLine: true,
                        trailing: const Icon(Icons.arrow_forward_ios_rounded),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => DetailContentScreen(
                              subCategory: result.subCategory,
                              currentLang: widget.currentLang,
                              onLanguageToggle: widget.onLanguageToggle,
                              savedWords: widget.savedWords,
                              onSavedWordToggle: widget.onSavedWordToggle,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildSettingsSectionHeader(String title) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.bold,
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }

  Widget _buildSettingsCard(List<Widget> children) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.45)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 16,
                endIndent: 16,
                color: colors.outlineVariant.withValues(alpha: 0.35),
              ),
            children[i],
          ],
        ],
      ),
    );
  }

  void _showDailyCategoriesSheet(bool isMm) {
    final categories = _dailyLearningCategories;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final selected =
              _selectedDailyCategoryIds ??
              categories.map((item) => item.id).toSet();
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(sheetContext).size.height * 0.72,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isMm
                              ? 'ယနေ့လေ့လာရန် အမျိုးအစားများ'
                              : 'Today’s learning categories',
                          style: Theme.of(sheetContext).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isMm
                              ? 'ရွေးချယ်ထားသော အမျိုးအစားများမှ နေ့စဉ်စကားလုံးကို ပြသပါမည်။'
                              : 'The daily word comes from your selected categories.',
                          style: Theme.of(sheetContext).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            TextButton(
                              onPressed: () {
                                _setDailyLearningCategories(
                                  categories.map((c) => c.id).toSet(),
                                );
                                setSheetState(() {});
                              },
                              child: Text(isMm ? 'အားလုံးရွေးရန်' : 'Select all'),
                            ),
                            TextButton(
                              onPressed: () {
                                _setDailyLearningCategories({});
                                setSheetState(() {});
                              },
                              child: Text(
                                isMm ? 'အားလုံးဖြုတ်ရန်' : 'Deselect all',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final category in categories)
                          CheckboxListTile(
                            controlAffinity: ListTileControlAffinity.leading,
                            title: Text(
                              isMm ? category.titleMm : category.titleEn,
                            ),
                            value: selected.contains(category.id),
                            onChanged: (value) {
                              final updated = Set<String>.from(selected);
                              if (value ?? false) {
                                updated.add(category.id);
                              } else {
                                updated.remove(category.id);
                              }
                              _setDailyLearningCategories(updated);
                              setSheetState(() {});
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSettings(bool isMm) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final categories = _dailyLearningCategories;
    final selected =
        _selectedDailyCategoryIds ?? categories.map((item) => item.id).toSet();
    final selectedCount =
        selected.intersection(categories.map((c) => c.id).toSet()).length;
    final hasUpdates =
        AppDataRepository.initialized && AppDataRepository.updatesAvailable > 0;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        4,
        16,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        _buildSettingsSectionHeader(
          isMm ? 'ပုံပန်းသွင်ပြင်' : 'Appearance',
        ),
        _buildSettingsCard([
          ListTile(
            leading: const Icon(Icons.language_rounded),
            title: Text(isMm ? 'ဘာသာစကား' : 'Language'),
            subtitle: Text(
              isMm ? 'မြန်မာ (Myanmar)' : 'English',
            ),
            trailing: LanguageModeSwitcher(
              currentLang: widget.currentLang,
              onLanguageToggle: widget.onLanguageToggle,
            ),
            onTap: widget.onLanguageToggle,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.text_fields_rounded),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        isMm ? 'စာလုံးအရွယ်အစား' : 'Text size',
                        style: theme.textTheme.bodyLarge,
                      ),
                    ),
                    Text(
                      '${(widget.textScale * 100).round()}%',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: widget.textScale,
                  min: 0.8,
                  max: 1.4,
                  divisions: 6,
                  label: '${(widget.textScale * 100).round()}%',
                  onChanged: widget.onTextScaleChanged,
                ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    isMm ? 'နမူနာ — နမော ဗုဒ္ဓါယ' : 'Preview — Namo Buddhāya',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.dark_mode_outlined),
            title: Text(isMm ? 'အရောင်မုဒ်' : 'Dark mode'),
            subtitle: Text(
              widget.isDarkMode
                  ? (isMm ? 'အမှောင်' : 'Dark')
                  : (isMm ? 'အလင်း' : 'Light'),
            ),
            value: widget.isDarkMode,
            onChanged: widget.onThemeChanged,
          ),
        ]),
        _buildSettingsSectionHeader(
          isMm ? 'လေ့လာမှုနှင့် အသံ' : 'Learning & Audio',
        ),
        _buildSettingsCard([
          ListTile(
            leading: const Icon(Icons.speed_rounded),
            title: Text(isMm ? 'အသံထွက်နှုန်း' : 'Speech rate'),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(
                spacing: 8,
                children: [
                  for (final rate in [0.3, 0.45, 0.6])
                    ChoiceChip(
                      label: Text('${rate}x'),
                      selected: (TtsService.speechRate - rate).abs() < 0.05,
                      onSelected: (selected) {
                        if (selected) {
                          setState(() {
                            TtsService.setSpeechRate(rate);
                          });
                        }
                      },
                    ),
                ],
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.tune_rounded),
            title: Text(
              isMm
                  ? 'ယနေ့လေ့လာရန် အမျိုးအစားများ'
                  : 'Today’s learning categories',
            ),
            subtitle: Text(
              '$selectedCount/${categories.length} ${isMm ? 'ရွေးထားသည်' : 'selected'}',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _showDailyCategoriesSheet(isMm),
          ),
        ]),
        _buildSettingsSectionHeader(
          isMm ? 'အသိပေးချက်များ' : 'Notifications',
        ),
        _buildSettingsCard([
          SwitchListTile(
            secondary: const Icon(Icons.notifications_active_outlined),
            title: Text(
              isMm
                  ? 'နေ့စဉ် ပါဠိဝေါဟာရ အသိပေးချက်'
                  : 'Daily Pāḷi Word Reminders',
            ),
            subtitle: Text(
              isMm
                  ? 'သတ်မှတ်ထားသော အချိန်အတွင်း စကားလုံးနှင့် ဝါကျများ ပို့ပေးပါမည်'
                  : 'Receive scheduled Pāḷi words & examples',
            ),
            value: _notiPrefs.enabled,
            onChanged: (val) =>
                _updateNotiPrefs(_notiPrefs.copyWith(enabled: val), isMm),
          ),
          ListTile(
            leading: const Icon(Icons.category_outlined),
            title: Text(
              isMm ? 'အသိပေးချက် အခန်းများ' : 'Selected categories',
            ),
            subtitle: Text(
              _notiPrefs.categoryIds.isEmpty
                  ? (isMm ? 'အခန်းအားလုံး' : 'All categories')
                  : '${_notiPrefs.categoryIds.length} ${isMm ? 'ခန်း ရွေးထားသည်' : 'selected'}',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _showNotificationCategoriesSheet(isMm),
          ),
          ListTile(
            leading: const Icon(Icons.article_outlined),
            title: Text(isMm ? 'အသိပေးချက် ပုံစံ' : 'Content format'),
            subtitle: Text(
              _notiContentModeLabel(_notiPrefs.contentMode, isMm),
            ),
            trailing: DropdownButton<VocabNotiContentMode>(
              value: _notiPrefs.contentMode,
              underline: const SizedBox.shrink(),
              items: [
                for (final mode in VocabNotiContentMode.values)
                  DropdownMenuItem(
                    value: mode,
                    child: Text(
                      mode == VocabNotiContentMode.wordOnly
                          ? (isMm ? 'စကားလုံးသက်သက်' : 'Word only')
                          : mode == VocabNotiContentMode.wordWithTranslation
                          ? (isMm ? 'စကားလုံး + အနက်' : 'Word + Meaning')
                          : (isMm
                                ? 'နမူနာဝါကျပါ'
                                : 'With Example'),
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
              ],
              onChanged: (mode) {
                if (mode != null) {
                  _updateNotiPrefs(
                    _notiPrefs.copyWith(contentMode: mode),
                    isMm,
                  );
                }
              },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.schedule_rounded),
            title: Text(isMm ? 'အချိန်အပိုင်းအခြား' : 'Active time window'),
            subtitle: Text(
              '${_formatMinutes(_notiPrefs.startMinutes)} – ${_formatMinutes(_notiPrefs.endMinutes)}',
            ),
            trailing: Wrap(
              spacing: 6,
              children: [
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(_formatMinutes(_notiPrefs.startMinutes)),
                  onPressed: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay(
                        hour: _notiPrefs.startMinutes ~/ 60,
                        minute: _notiPrefs.startMinutes % 60,
                      ),
                    );
                    if (picked != null && mounted) {
                      final mins = picked.hour * 60 + picked.minute;
                      final endMins = mins > _notiPrefs.endMinutes
                          ? mins
                          : _notiPrefs.endMinutes;
                      await _updateNotiPrefs(
                        _notiPrefs.copyWith(
                          startMinutes: mins,
                          endMinutes: endMins,
                        ),
                        isMm,
                      );
                    }
                  },
                ),
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(_formatMinutes(_notiPrefs.endMinutes)),
                  onPressed: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay(
                        hour: _notiPrefs.endMinutes ~/ 60,
                        minute: _notiPrefs.endMinutes % 60,
                      ),
                    );
                    if (picked != null && mounted) {
                      final mins = picked.hour * 60 + picked.minute;
                      final startMins = mins < _notiPrefs.startMinutes
                          ? mins
                          : _notiPrefs.startMinutes;
                      await _updateNotiPrefs(
                        _notiPrefs.copyWith(
                          startMinutes: startMins,
                          endMinutes: mins,
                        ),
                        isMm,
                      );
                    }
                  },
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMm
                      ? 'တစ်နေ့လျှင် အကြိမ်အရေအတွက်'
                      : 'Reminders per day',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final count in [1, 2, 3, 4, 6])
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(isMm ? '$count ကြိမ်' : '${count}x'),
                        selected: _notiPrefs.dailyCount == count,
                        onSelected: (_) => _updateNotiPrefs(
                          _notiPrefs.copyWith(dailyCount: count),
                          isMm,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    await NotificationService.sendTestVocabNotification(
                      categories: AppDataRepository.categories,
                      isMyanmar: isMm,
                    );
                    if (!mounted) return;
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          isMm
                              ? 'စမ်းသပ် အသိပေးချက် ပို့လိုက်ပါပြီ။'
                              : 'Test notification sent.',
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.notifications_none_rounded, size: 18),
                  label: Text(
                    isMm
                        ? 'စမ်းသပ် အသိပေးချက် ပို့ကြည့်မည်'
                        : 'Send test notification',
                  ),
                ),
              ],
            ),
          ),
        ]),
        _buildSettingsSectionHeader(
          isMm ? 'ဒေတာနှင့် အပ်ဒိတ်' : 'Data & Updates',
        ),
        _buildSettingsCard([
          ListTile(
            leading: const Icon(Icons.cloud_download_outlined),
            title: Text(isMm ? 'ဒေတာ ဒေါင်းလုဒ်' : 'Data downloads'),
            subtitle: Text(_dataStatusLabel(isMm)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (AppDataRepository.initialized &&
                    AppDataRepository.datasets.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: hasUpdates
                          ? colors.tertiaryContainer
                          : colors.primaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      hasUpdates
                          ? (isMm ? 'အသစ်ရှိ' : 'New')
                          : (isMm ? 'ပြည့်စုံ' : 'Up to date'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: hasUpdates
                            ? colors.onTertiaryContainer
                            : colors.onPrimaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
            onTap: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              showDragHandle: true,
              builder: (context) => DataDownloadSheet(isMyanmar: isMm),
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.cloud_sync_outlined),
            title: Text(isMm ? 'အလိုအလျောက် မွမ်းမံရန်' : 'Auto update'),
            subtitle: Text(
              isMm
                  ? 'အက်ပ်ဖွင့်ချိန်တွင် ဒေတာအသစ်များကို အလိုအလျောက် ရယူပါမည်'
                  : 'Download newer data automatically when the app opens',
            ),
            value: AppDataRepository.autoUpdateEnabled,
            onChanged: (value) async {
              await AppDataRepository.setAutoUpdate(value);
              if (!mounted) return;
              setState(() {});
            },
          ),
          ListTile(
            leading: const Icon(Icons.system_update_alt),
            title: Text(isMm ? 'အက်ပ်အပ်ဒိတ် စစ်ဆေးရန်' : 'Check app updates'),
            subtitle: Text(
              isMm
                  ? 'Shorebird code update များကို စစ်ဆေးပါ'
                  : 'Check for Shorebird code updates',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: widget.onCheckCodeUpdate,
          ),
        ]),
        _buildSettingsSectionHeader(
          isMm ? 'အက်ပ်အချက်အလက်' : 'App Info',
        ),
        _buildSettingsCard([
          ListTile(
            leading: const Icon(Icons.bug_report_rounded),
            title: Text(
              isMm
                  ? 'အကြံပြုရန် / အမှားသတင်းပို့ရန်'
                  : 'Send Feedback / Report Bug',
            ),
            subtitle: Text(
              isMm
                  ? 'အမှား၊ ပါဠိပြင်ဆင်ချက်နှင့် အကြံပြုချက်များကို Super Admin ထံ ပို့ပါ'
                  : 'Report bugs, Pāḷi corrections, or ideas to Super Admin',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => UserFeedbackSheet.show(context, isMyanmar: isMm),
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(
              isMm ? 'ကိုယ်ရေးလုံခြုံမှု မူဝါဒ' : 'Privacy Policy & Safety',
            ),
            subtitle: Text(
              isMm
                  ? 'ဒေတာထိန်းသိမ်းမှု၊ ၁၅ ရက် မူဝါဒနှင့် အကောင့်ဖျက်ပိုင်ခွင့်'
                  : 'Data handling, 15-day retention policy & account deletion',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => showPaliPrivacyPolicyDialog(context, isMyanmar: isMm),
          ),
          ListTile(
            leading: const Icon(Icons.verified_outlined),
            title: Text(isMm ? 'ဗားရှင်း' : 'Version'),
            subtitle: const Text(
              'Pali Bank $kAppVersionLabel',
              style: TextStyle(fontFamily: 'Inter'),
            ),
          ),
        ]),
      ],
    );
  }

  String _dataStatusLabel(bool isMm) {
    if (!AppDataRepository.initialized || AppDataRepository.datasets.isEmpty) {
      return isMm ? 'ဒေတာ အခြေအနေ မရနိုင်သေးပါ' : 'Data status unavailable';
    }
    final updates = AppDataRepository.updatesAvailable;
    if (updates == 0) {
      return isMm ? 'ဒေတာအားလုံး နောက်ဆုံးဖြစ်သည်' : 'All data is up to date';
    }
    return isMm
        ? 'မွမ်းမံရန် $updates ခု ရှိသည်'
        : '$updates update(s) available';
  }

  Widget _infoCardSection({
    required IconData icon,
    required Color accent,
    required String heading,
    required String description,
    Widget? footer,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.3), width: 1.1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 17, color: accent),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  heading,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: theme.textTheme.bodySmall?.copyWith(
              height: 1.48,
              color: colors.onSurface,
            ),
          ),
          if (footer != null) ...[
            const SizedBox(height: 8),
            footer,
          ],
        ],
      ),
    );
  }

  Future<void> _openContactLink(
    BuildContext context,
    Uri uri,
    bool isMm,
  ) async {
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              uri.scheme == 'viber'
                  ? (isMm
                        ? 'Viber ကို ဖွင့်၍မရပါ။ Viber အက်ပ်ကို ထည့်သွင်းထားကြောင်း စစ်ဆေးပြီး ထပ်မံကြိုးစားပါ။'
                        : 'Could not open Viber. Make sure it is installed, then try again.')
                  : uri.scheme == 'https' || uri.scheme == 'http'
                  ? (isMm
                        ? 'ဝဘ်ဆိုက်ကို ဖွင့်၍မရပါ။ ဘရောက်ဇာကို စစ်ဆေးပြီး ထပ်မံကြိုးစားပါ။'
                        : 'Could not open the website. Please check your browser and try again.')
                  : (isMm
                        ? 'Email အက်ပ်ကို ဖွင့်၍မရပါ။ Email အက်ပ်တစ်ခု ထည့်သွင်းထားကြောင်း စစ်ဆေးပါ။'
                        : 'Could not open an email app. Make sure one is installed, then try again.'),
            ),
          ),
        );
      }
    } on Exception catch (error) {
      debugPrint('Could not open contact link: $error');
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            uri.scheme == 'viber'
                ? (isMm
                      ? 'Viber လင့်ခ်ကို ဖွင့်၍မရပါ။ Viber အက်ပ်ကို ထည့်သွင်းထားကြောင်း စစ်ဆေးပြီး ထပ်မံကြိုးစားပါ။'
                      : 'Could not open the Viber link. Make sure Viber is installed, then try again.')
                : uri.scheme == 'https' || uri.scheme == 'http'
                ? (isMm
                      ? 'ဝဘ်ဆိုက်လင့်ခ်ကို ဖွင့်၍မရပါ။ ထပ်မံကြိုးစားပါ။'
                      : 'Could not open the website link. Please try again.')
                : (isMm
                      ? 'Email လင့်ခ်ကို ဖွင့်၍မရပါ။ Email အက်ပ်တစ်ခု ထည့်သွင်းထားကြောင်း စစ်ဆေးပါ။'
                      : 'Could not open the email link. Make sure an email app is installed, then try again.'),
          ),
        ),
      );
    }
  }

  void _showHowToUseDialog(bool isMm) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Row(
          children: [
            Icon(
              Icons.menu_book_rounded,
              color: Theme.of(dialogContext).colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isMm ? 'အက်ပ်အသုံးပြုပုံ' : 'How to use Pali Bank',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _infoCardSection(
                  icon: Icons.auto_stories_rounded,
                  accent: const Color(0xFF0F766E),
                  heading: isMm
                      ? '၁။ သင်ခန်းစာနှင့် အသံထွက် လေ့လာခြင်း'
                      : '1. Lessons & Pronunciation',
                  description: isMm
                      ? '• ပင်မစာမျက်နှာမှ ကြိုက်နှစ်သက်ရာ အခန်းကို ရွေးချယ်၍ စကားလုံးများနှင့် နမူနာဝါကျများကို ဖတ်ရှုနိုင်ပါသည်။\n'
                        '• ညာဘက်ထိပ်ရှိ ဘာသာစကားခလုတ်ဖြင့် မြန်မာပါဠိနှင့် ရိုမာန်ပါဠိကို အလွယ်တကူ ပြောင်းလဲနိုင်ပါသည်။\n'
                        '• စကားလုံးဘေးရှိ အသံခလုတ်ကို နှိပ်၍ နားထောင်နိုင်ပြီး "တစ်ခန်းလုံး နားထောင်မည်" ဖြင့်လည်း ဆက်တိုက်နားထောင်နိုင်ပါသည်။\n'
                        '• အရေးကြီးစကားလုံးများကို Bookmark နှိပ်၍ "မှတ်ထားသည်များ" တွင် ပြန်လည်ကြည့်ရှုနိုင်ပါသည်။'
                      : '• Pick any category on Home (Nouns, Verbs, Dialogues, Stories, etc.) to start studying.\n'
                        '• Use the top-right language switcher to toggle between Myanmar and Roman Pāḷi.\n'
                        '• Tap any speaker icon to hear pronunciation or use Auto-Play to listen hands-free.\n'
                        '• Bookmark useful words to review anytime in the Saved Words tab.',
                ),
                _infoCardSection(
                  icon: Icons.bolt_rounded,
                  accent: const Color(0xFFD97706),
                  heading: isMm
                      ? '၂။ လေ့ကျင့်ခန်းစင်တာနှင့် ပါဠိဂိမ်းကွင်း'
                      : '2. Practice Lab & Pāḷi Game Arena',
                  description: isMm
                      ? '• ပါဠိ လေ့ကျင့်ခန်းစင်တာတွင် နေ့စဉ် ၃ မိနစ် အမြန်လေ့ကျင့်ခန်း၊ မှားခဲ့သောစကားလုံး ပြန်ကျက်ခန်း၊ အသံနားထောင် Quiz နှင့် Smart SRS ကတ်ပြားစနစ်တို့ ပါဝင်ပါသည်။\n'
                        '• ပါဠိဂိမ်းကွင်းတွင် အဆင့် ၃ ဆင့်အလိုက် ဝေါဟာရ၊ ဝါကျစီနှင့် သဒ္ဒါဂိမ်း ၉ မျိုးကို ကစားပြီး XP စုဆောင်းနိုင်ပါသည်။'
                      : '• Open Pāḷi Practice Lab for Daily 3-Min Sprint, Mistake Review Drill, Audio Listening Quiz, and Smart SRS Flashcards.\n'
                        '• Play 9 interactive vocabulary, sentence, and grammar games across 3 levels in Pāḷi Game Arena to earn XP.',
                ),
                _infoCardSection(
                  icon: Icons.workspace_premium_rounded,
                  accent: const Color(0xFF7E22CE),
                  heading: isMm
                      ? '၃။ ပါဠိပညာရှင် အဆင့် (၆) ဆင့်နှင့် လစဉ်စာမေးပွဲ'
                      : '3. 6 Scholar Ranks & Monthly Exam',
                  description: isMm
                      ? '• ဝိဒူ → မဟာဝိဒူ → အဂ္ဂမဟာဝိဒူ → ပဏ္ဍိတ → မဟာပဏ္ဍိတ → အဂ္ဂမဟာပဏ္ဍိတ ဟူ၍ အဆင့် ၆ ဆင့် သတ်မှတ်ထားပါသည်။\n'
                        '• ၁ လလျှင် ၁ ကြိမ် လစဉ်အဆင့်တက်စာမေးပွဲ (၁၀ ပုဒ်တွင် ၈ ပုဒ်မှန်) ဖြေဆိုပြီး နောက်တစ်ဆင့်သို့ တက်လှမ်းနိုင်ပါသည်။\n'
                        '• လေ့လာမှု ဂုဏ်ပြုတံဆိပ် (၆) ဆင့်၏ တိုးတက်မှုကိုလည်း Progress Bar ဖြင့် စစ်ဆေးနိုင်ပါသည်။'
                      : '• Advance through 6 Pāḷi Scholar Ranks: Vidū → Mahāvidū → Aggamahāvidū → Paṇḍita → Mahāpaṇḍita → Aggamahāpaṇḍita.\n'
                        '• Take the Monthly Level-Up Exam once every 30 days (pass mark 8/10) to earn the next rank.\n'
                        '• Track your 6 Scholar Achievement Badges with live progress bars.',
                ),
                _infoCardSection(
                  icon: Icons.forum_rounded,
                  accent: const Color(0xFF0284C7),
                  heading: isMm
                      ? '၄။ ပါဠိစကားပြောခန်း (၁၀၀% ပါဠိသီးသန့်)'
                      : '4. Pāḷi Chat (100% Pāḷi-Only)',
                  description: isMm
                      ? '• အီးမေးလ်အစစ် အတည်ပြုပြီး အကောင့်ဖြင့် အများသုံး၊ တစ်ဦးချင်း (DM) နှင့် ကိုယ်ပိုင်အခန်းများတွင် ပါဠိစကားပြော လေ့ကျင့်နိုင်ပါသည်။\n'
                        '• အများသုံးနှင့် တစ်ဦးချင်းတွင် ပါဠိဘာသာဖြင့်သာ ပို့နိုင်ပြီး၊ ကိုယ်ပိုင်အခန်းကိုမူ အခန်းပိုင်ရှင်က ပါဠိသီးသန့် ဖွင့်/ပိတ် ရွေးနိုင်ပါသည်။\n'
                        '• စာရိုက် Box ညာဘက်အပေါ်ဒေါင့်ရှိ "ā" ခလုတ်ဖြင့် ရိုမာန်ပါဠိ အက္ခရာများ (ā ī ū ṃ ṅ ñ ṭ ḍ ṇ ḷ) ကို အလွယ်တကူ ထည့်သွင်းနိုင်ပါသည်။\n'
                        '• စကားပြောစာများအတွက် ၁၅ ရက် သိမ်းဆည်းမှု မူဝါဒ (retention policy) သတ်မှတ်ထား၍ အရေးကြီးမှတ်စုများကို သီးသန့်သိမ်းဆည်းထားပါ။'
                      : '• Sign in with a verified email to practice Pāḷi in Public, 1-on-1 Direct, and code-based Private rooms.\n'
                        '• Public and Direct rooms are 100% Pāḷi-only; Private room owners can toggle Pāḷi-only mode anytime.\n'
                        '• Tap the "ā" pill at the top-right of the input box to expand Roman Pāḷi diacritics (ā ī ū ṃ ṅ ñ ṭ ḍ ṇ ḷ).\n'
                        '• Chat messages follow a 15-day retention policy — please save important notes separately.',
                ),
                _infoCardSection(
                  icon: Icons.article_rounded,
                  accent: const Color(0xFF15803D),
                  heading: isMm
                      ? '၅။ ပါဠိပို့စ်များနှင့် မိတ်ဆွေစနစ်'
                      : '5. Pāḷi Posts & Friends',
                  description: isMm
                      ? '• မဟာပဏ္ဍိတ၊ အဂ္ဂမဟာပဏ္ဍိတ၊ ဆရာ (✓) နှင့် Admin များသည် ပါဠိပို့စ်များ (တစ်ရက် ၂ ပုဒ်) တင်နိုင်ပါသည်။\n'
                        '• အားလုံးက ပို့စ်များကို ဖတ်ရှု၊ သာဓုပေး၊ မှတ်ချက်/သဒ္ဒါပြင်ဆင်ချက် ရေးသား၊ အနက်ဖွင့်ကြည့်၊ အသံနားထောင်၊ အဘိဓာန်ရှာနှင့် သိမ်းဆည်းနိုင်ပါသည်။\n'
                        '• ပို့စ်မှ "+ မိတ်ဆွေ" နှိပ်၍ မိတ်ဆွေဖွဲ့ထားပါက ထိုသူ၏ပို့စ်များကို ဦးစားပေးပြသပေးပါမည်။'
                      : '• Mahāpaṇḍita, Aggamahāpaṇḍita, Verified Teachers, and Admins can publish Pāḷi posts (up to 2/day).\n'
                        '• Everyone can read, react with Sādhu, comment/correct grammar, toggle translations, listen via TTS, look up words, and bookmark.\n'
                        '• Tap "+ Add" on any post to add friends and prioritize their posts in your feed.',
                ),
                _infoCardSection(
                  icon: Icons.record_voice_over_rounded,
                  accent: const Color(0xFFC2410C),
                  heading: isMm
                      ? '၆။ အသံထွက်စနစ် (TTS) အဆင်မပြေပါက လုပ်ဆောင်ရန်'
                      : '6. If Voice Pronunciation (TTS) Does Not Work',
                  description: isMm
                      ? '• ဖုန်း၏ Settings > Accessibility > Text-to-speech output သို့ ဝင်ရောက်ပါ။\n'
                        '• Preferred engine တွင် "Speech Services by Google" ကို ရွေးချယ်ပါ။\n'
                        '• ပါဠိအသံထွက်များ ပီသစွာ ထွက်ပေါ်စေရန် Google TTS အသံဒေတာ (Kannada) ကို ဒေါင်းလုဒ်ဆွဲထားပါ။\n'
                        '• အသံမြန်/နှေး နေပါက App ၏ ဆက်တင် > အသံထွက်နှုန်း (0.3x, 0.45x, 0.6x) တွင် ချိန်ညှိနိုင်ပါသည်။'
                      : '• Open Phone Settings > Accessibility > Text-to-speech output.\n'
                        '• Select "Speech Services by Google" as the preferred engine.\n'
                        '• Download the Kannada voice data in Google TTS for accurate Pāḷi phonetics.\n'
                        '• Adjust speaking speed (0.3x, 0.45x, 0.6x) inside App Settings > Speech rate.',
                ),
                _infoCardSection(
                  icon: Icons.notifications_active_rounded,
                  accent: const Color(0xFF4338CA),
                  heading: isMm
                      ? '၇။ နေ့စဉ် အသိပေးချက်နှင့် အော့ဖ်လိုင်းသုံးစွဲမှု'
                      : '7. Daily Reminders & Offline Use',
                  description: isMm
                      ? '• ဆက်တင် > အသိပေးချက်များ တွင် နေ့စဉ် ပါဠိဝေါဟာရနှင့် နမူနာဝါကျများ ပို့ပေးမည့် အချိန်နှင့် အခန်းများကို ချိန်ညှိနိုင်ပါသည်။\n'
                        '• သင်ခန်းစာအားလုံးကို အင်တာနက်မရှိဘဲ အော့ဖ်လိုင်းဖြင့် အချိန်မရွေး ဖတ်ရှုနိုင်ပြီး ဆက်တင်မှတစ်ဆင့် ဒေတာအသစ်များ ရယူနိုင်ပါသည်။'
                      : '• Configure daily Pāḷi word & example reminders in Settings > Notifications.\n'
                        '• All bundled and downloaded lessons work completely offline, with easy data updates in Settings.',
                ),
              ],
            ),
          ),
        ),
        actions: [
          FilledButton.tonal(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(isMm ? 'ပိတ်ပါ' : 'Close'),
          ),
        ],
      ),
    );
  }

  void _showAboutAppDialog(bool isMm) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Row(
          children: [
            Icon(
              Icons.info_outline_rounded,
              color: Theme.of(dialogContext).colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isMm ? 'Pali Bank အကြောင်း' : 'About Pali Bank',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _infoCardSection(
                  icon: Icons.school_rounded,
                  accent: const Color(0xFF0F766E),
                  heading: isMm ? 'မိတ်ဆက်' : 'Overview',
                  description: isMm
                      ? 'Pali Bank သည် ပါဠိဘာသာစကားကို အခြေခံမှစ၍ လက်တွေ့စကားပြော၊ စာရေးသားမှုနှင့် စာပေနားလည်မှုအထိ စနစ်တကျ လေ့လာနိုင်ရန် ဖန်တီးထားသော ပညာရေးအက်ပ် ဖြစ်ပါသည်။ မြန်မာနှင့် အင်္ဂလိပ် နှစ်ဘာသာဖြင့် လွယ်ကူရှင်းလင်းစွာ သင်ယူနိုင်ပါသည်။'
                      : 'Pali Bank is an educational app designed to help you master Pāḷi systematically—from core vocabulary and grammar to real Pāḷi conversation, writing, and classical texts—in both Myanmar and English.',
                ),
                _infoCardSection(
                  icon: Icons.library_books_rounded,
                  accent: const Color(0xFF0284C7),
                  heading: isMm ? 'ပါဝင်သော သင်ခန်းစာများ' : 'Curriculum & Content',
                  description: isMm
                      ? 'နာမ်၊ ကြိယာ၊ နာမဝိသေသန၊ ကြိယာဝိသေသန၊ နိပါတ်၊ ဥပသာရ၊ နာမ်စားများအပြင် နေ့စဉ်သုံးစကားစုတိုများ၊ ပါဠိစကားပြောပုံစံများ (အခြေခံ/အလယ်အလတ်/အဆင့်မြင့်)၊ စကားပြောခန်းများ၊ ပါဠိပုံပြင်များနှင့် ဂါထာတိုများ စုံလင်စွာ ပါဝင်ပါသည်။'
                      : 'Includes Nouns, Verbs, Adjectives, Adverbs, Particles, Prefixes, Pronouns, Everyday Phrases, Conversation Patterns (Basic/Intermediate/Advanced), Dialogues, Pāḷi Stories, and Short Verses.',
                ),
                _infoCardSection(
                  icon: Icons.auto_awesome_rounded,
                  accent: const Color(0xFF4338CA),
                  heading: isMm ? 'အဓိက လုပ်ဆောင်ချက်များ' : 'Key Features',
                  description: isMm
                      ? '• ပါဠိအသံထွက်စနစ် (TTS) နှင့် တစ်ခန်းလုံး ဆက်တိုက်နားထောင်စနစ်\n'
                        '• လေ့ကျင့်ခန်းစင်တာ (၃ မိနစ်အမြန်၊ အမှားပြန်ကျက်၊ အသံနားထောင်၊ Smart SRS) နှင့် အဆင့်ဆင့်တက် ပါဠိဂိမ်းကွင်း\n'
                        '• ကာရန္တ ၆ မျိုး နာမ်ဝိဘတ်ဂိုဏ်းစဉ်နှင့် ဓာတ်ဂိုဏ်း ၈ ဂိုဏ်း သဒ္ဒါဇယားများ\n'
                        '• ပါဠိပညာရှင် အဆင့် (၆) ဆင့်စနစ်၊ လစဉ်စာမေးပွဲနှင့် ဂုဏ်ပြုတံဆိပ်များ\n'
                        '• ၁၀၀% ပါဠိသီးသန့် စကားပြောခန်းနှင့် ပါဠိပို့စ် Community\n'
                        '• အော့ဖ်လိုင်း သင်ခန်းစာများနှင့် နေ့စဉ် ဝေါဟာရ အသိပေးချက်စနစ်'
                      : '• Pāḷi pronunciation (TTS) & hands-free Auto-Play\n'
                        '• Practice Lab (Daily Sprint, Mistake Review, Listening Quiz, Smart SRS) & Progressive Game Arena\n'
                        '• Complete 6-Kāranta Noun Declensions & 8-Group Verb Conjugation Reference\n'
                        '• 6 Pāḷi Scholar Ranks, Monthly Level-Up Exam & Achievement Badges\n'
                        '• 100% Pāḷi-only Community Chat & Pāḷi Posts Feed\n'
                        '• Full offline study support & customizable daily reminders',
                ),
              ],
            ),
          ),
        ),
        actions: [
          FilledButton.tonal(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(isMm ? 'ပိတ်ပါ' : 'Close'),
          ),
        ],
      ),
    );
  }

  void _showCreatorDialog(bool isMm) {
    final phoneUri = Uri(scheme: 'tel', path: '09426882932');
    final emailUri = Uri(scheme: 'mailto', path: 'ashinidk1993@gmail.com');
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        contentPadding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
        title: Row(
          children: [
            const Icon(Icons.person_rounded, color: Color(0xFFB45309)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isMm ? 'အက်ပ်ဖန်တီးသူ' : 'App Creator',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _infoCardSection(
              icon: Icons.school_rounded,
              accent: const Color(0xFFB45309),
              heading: isMm ? 'အရှင်ဣန္ဒကာလင်္ကာရ' : 'Ven. Indakālaṅkāra',
              description: isMm
                  ? 'ရှမ်းပြည်နယ်ဗုဒ္ဓတက္ကသိုလ်\nတောင်ကြီးမြို့၊ ရှမ်းပြည်နယ်'
                  : 'Shan State Buddhist University\nTaunggyi, Shan State',
              footer: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Divider(height: 16),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () =>
                        _openContactLink(dialogContext, phoneUri, isMm),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.phone_in_talk_rounded,
                            size: 16,
                            color: Color(0xFFB45309),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              isMm
                                  ? 'ဖုန်းနံပါတ် — ၀၉၄၂၆၈၈၂၉၃၂'
                                  : 'Phone — 09426882932',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () =>
                        _openContactLink(dialogContext, emailUri, isMm),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.email_rounded,
                            size: 16,
                            color: Color(0xFFB45309),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                text: isMm ? 'အီးမေးလ် — ' : 'Email — ',
                                children: const [
                                  TextSpan(
                                    text: 'ashinidk1993@gmail.com',
                                    style: TextStyle(fontFamily: 'Inter'),
                                  ),
                                ],
                              ),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          FilledButton.tonal(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(isMm ? 'ပိတ်ပါ' : 'Close'),
          ),
        ],
      ),
    );
  }

  void _showDonorDialog(bool isMm) {
    final foundationUri = Uri.parse('https://dhammapariyaya.org/');
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        contentPadding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
        title: Row(
          children: [
            const Icon(
              Icons.volunteer_activism_rounded,
              color: Color(0xFF9F1239),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isMm ? 'အက်ပ်အလှူရှင်' : 'App Donor',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _infoCardSection(
              icon: Icons.volunteer_activism_rounded,
              accent: const Color(0xFF9F1239),
              heading: isMm
                  ? 'ဓမ္မပရိယာယဖောင်ဒေးရှင်း'
                  : 'Dhammapariyāya Foundation',
              description: isMm
                  ? 'သုတေသန တီထွင်ဆန်းသစ်မှု ဖွံ့ဖြိုးရေးအလှူ'
                  : 'Research and Innovation Development Donation',
              footer: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: const Color(0xFF9F1239),
                  side: BorderSide(
                    color: const Color(0xFF9F1239).withValues(alpha: 0.45),
                  ),
                ),
                onPressed: () =>
                    _openContactLink(dialogContext, foundationUri, isMm),
                icon: const Icon(Icons.language_rounded, size: 16),
                label: const Text(
                  'https://dhammapariyaya.org/',
                  style: TextStyle(fontSize: 12.5),
                ),
              ),
            ),
          ],
        ),
        actions: [
          FilledButton.tonal(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(isMm ? 'ပိတ်ပါ' : 'Close'),
          ),
        ],
      ),
    );
  }

  Widget _contactActionCard({
    required BuildContext dialogContext,
    required IconData icon,
    required Color accent,
    required String title,
    required Widget subtitle,
    required String badgeText,
    required VoidCallback onTap,
  }) {
    final cs = Theme.of(dialogContext).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: accent.withValues(alpha: 0.30)),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: cs.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      subtitle,
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    badgeText,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showContactDialog(bool isMm) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Row(
          children: [
            Icon(
              Icons.support_agent_rounded,
              color: Theme.of(dialogContext).colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isMm ? 'ဆက်သွယ်ရန်' : 'Contact Us',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMm
                      ? 'မေးမြန်းရန် သို့မဟုတ် အကြံပြုရန် အောက်ပါနည်းလမ်းတစ်ခုခုကို နှိပ်၍ တိုက်ရိုက်ဆက်သွယ်နိုင်ပါသည်။'
                      : 'Tap any option below to reach us directly or share your feedback.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: Theme.of(dialogContext).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                _contactActionCard(
                  dialogContext: dialogContext,
                  icon: Icons.email_rounded,
                  accent: const Color(0xFF0284C7),
                  title: 'Email',
                  subtitle: const Text(
                    'palimalafamily@gmail.com',
                    style: TextStyle(fontSize: 12.5),
                  ),
                  badgeText: isMm ? 'ပို့မည်' : 'Mail',
                  onTap: () => _openContactLink(
                    dialogContext,
                    Uri(scheme: 'mailto', path: 'palimalafamily@gmail.com'),
                    isMm,
                  ),
                ),
                _contactActionCard(
                  dialogContext: dialogContext,
                  icon: Icons.phone_in_talk_rounded,
                  accent: const Color(0xFF7C3AED),
                  title: 'Viber',
                  subtitle: const Text(
                    '+959426882932',
                    locale: Locale('en', 'US'),
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  badgeText: isMm ? 'ဖွင့်မည်' : 'Open',
                  onTap: () => _openContactLink(
                    dialogContext,
                    Uri(
                      scheme: 'viber',
                      host: 'chat',
                      queryParameters: const {'number': '+959426882932'},
                    ),
                    isMm,
                  ),
                ),
                _contactActionCard(
                  dialogContext: dialogContext,
                  icon: Icons.chat_rounded,
                  accent: const Color(0xFF16A34A),
                  title: 'WhatsApp',
                  subtitle: const Text(
                    '+94712104234',
                    locale: Locale('en', 'US'),
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  badgeText: isMm ? 'ဖွင့်မည်' : 'Open',
                  onTap: () => _openContactLink(
                    dialogContext,
                    Uri.parse('https://wa.me/94712104234'),
                    isMm,
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          FilledButton.tonal(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(isMm ? 'ပိတ်ပါ' : 'Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildDrawer(BuildContext context, bool isMm) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Drawer(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                DrawerHeader(
                  margin: EdgeInsets.zero,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        colors.primary,
                        colors.primary.withValues(alpha: 0.82),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Align(
                    alignment: Alignment.bottomLeft,
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.asset(
                              'assets/pali_bank_logo.png',
                              width: 48,
                              height: 48,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isMm ? 'ပါဠိဝေါဟာရများ' : 'Pāḷi Vocabularies',
                                style: TextStyle(
                                  color: colors.onPrimary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 19,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isMm
                                    ? 'Pali Bank • ပါဠိဘာသာ လေ့လာရေး'
                                    : 'Pali Bank • Learn Pāḷi',
                                style: TextStyle(
                                  color: colors.onPrimary.withValues(
                                    alpha: 0.85,
                                  ),
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
                  child: Row(
                    children: [
                      const Icon(Icons.language_rounded, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          isMm ? 'ဘာသာစကား' : 'Language',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      LanguageModeSwitcher(
                        currentLang: widget.currentLang,
                        onLanguageToggle: widget.onLanguageToggle,
                      ),
                    ],
                  ),
                ),
                const Divider(indent: 16, endIndent: 16),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Text(
                    isMm ? 'လေ့လာရေး' : 'Learning',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.forum_outlined),
                  title: Text(
                    isMm ? 'ပါဠိစကားပြောခန်း' : 'Pāḷi Community Chat',
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    _openPaliChat();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.edit_note_rounded),
                  title: Text(isMm ? 'ပါဠိပို့စ်များ' : 'Pāḷi Posts'),
                  onTap: () {
                    Navigator.pop(context);
                    _openPaliPosts();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.school_rounded),
                  title: Text(isMm ? 'လေ့ကျင့်ခန်းများ' : 'Practice Lab'),
                  onTap: () {
                    Navigator.pop(context);
                    widget.selectedTab.value = 5;
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.sports_esports_rounded),
                  title: Text(isMm ? 'ပါဠိဂိမ်းကွင်း' : 'Pāḷi Game Arena'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => PaliGameArenaScreen(isMyanmar: isMm),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.music_note_rounded),
                  title: Text(isMm ? 'ပါဠိသီချင်းများ' : 'Pāḷi Songs'),
                  onTap: () {
                    Navigator.pop(context);
                    _openPaliSongs();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.menu_book_outlined),
                  title: Text(isMm ? 'သဒ္ဒါအညွှန်း' : 'Grammar Reference'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (context) =>
                            GrammarReferenceScreen(isMyanmar: isMm),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.auto_awesome_rounded),
                  title: Text(
                    isMm ? 'AI ပါဠိသဒ္ဒါ စစ်ဆေးခန်း' : 'AI Pāḷi Grammar Checker',
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (context) =>
                            PaliAiCheckerScreen(isMyanmar: isMm),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.bookmark_border_rounded),
                  title: Text(isMm ? 'မှတ်ထားသည်များ' : 'Saved Words'),
                  onTap: () {
                    Navigator.pop(context);
                    widget.selectedTab.value = 3;
                  },
                ),
                const Divider(indent: 16, endIndent: 16),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Text(
                    isMm ? 'အကူအညီနှင့် အထွေထွေ' : 'Guide & General',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.help_outline_rounded),
                  title: Text(isMm ? 'အက်ပ်အသုံးပြုပုံ' : 'How to use app'),
                  onTap: () {
                    Navigator.pop(context);
                    _showHowToUseDialog(isMm);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.info_outline_rounded),
                  title: Text(isMm ? 'အက်ပ်အကြောင်း' : 'About app'),
                  onTap: () {
                    Navigator.pop(context);
                    _showAboutAppDialog(isMm);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.person_outline_rounded),
                  title: Text(isMm ? 'အက်ပ်ဖန်တီးသူ' : 'App Creator'),
                  onTap: () {
                    Navigator.pop(context);
                    _showCreatorDialog(isMm);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.volunteer_activism_outlined),
                  title: Text(isMm ? 'အက်ပ်အလှူရှင်' : 'App Donor'),
                  onTap: () {
                    Navigator.pop(context);
                    _showDonorDialog(isMm);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.bug_report_rounded),
                  title: Text(
                    isMm
                        ? 'အကြံပြုရန် / အမှားသတင်းပို့ရန်'
                        : 'Send Feedback / Report Bug',
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    UserFeedbackSheet.show(context, isMyanmar: isMm);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.contact_mail_outlined),
                  title: Text(isMm ? 'ဆက်သွယ်ရန်' : 'Contact'),
                  onTap: () {
                    Navigator.pop(context);
                    _showContactDialog(isMm);
                  },
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Pali Bank',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Inter',
                  ),
                ),
                Text(
                  kAppVersionLabel,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontFamily: 'Inter',
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: MediaQuery.paddingOf(context).bottom),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: appDataRevision,
      builder: (revisionContext, revision, child) =>
          ValueListenableBuilder<int>(
            valueListenable: widget.selectedTab,
            builder: (context, selectedIndex, _) {
              final isMm = widget.currentLang == AppLanguage.myanmar;
              final titles = [
                isMm ? 'ပါဠိဝေါဟာရများ' : 'Pāḷi Vocabularies',
                isMm ? 'စကားလုံးရှာရန်' : 'Search Word',
                isMm ? 'ပါဠိစကားပြောခန်း' : 'Pāḷi Chat',
                isMm ? 'မှတ်ထားသည်များ' : 'Saved Words',
                isMm ? 'ဆက်တင်များ' : 'Settings',
                isMm ? 'လေ့ကျင့်ခန်း' : 'Practice Lab',
              ];

              return Scaffold(
                onDrawerChanged: widget.onDrawerChanged,
                drawer: selectedIndex == 2 ? null : _buildDrawer(context, isMm),
                appBar: selectedIndex == 2
                    ? null
                    : AppBar(
                        leading: Builder(
                          builder: (context) => IconButton(
                            icon: const Icon(Icons.menu_rounded),
                            tooltip: isMm ? 'မီနူး' : 'Menu',
                            onPressed: () => Scaffold.of(context).openDrawer(),
                          ),
                        ),
                        title: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Image.asset(
                              'assets/pali_bank_logo.png',
                              width: 32,
                              height: 32,
                              fit: BoxFit.contain,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                titles[selectedIndex],
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        centerTitle: true,
                        actions: [
                          ValueListenableBuilder<
                            ({List<AdminAnnouncement> items, bool loading, Object? error})
                          >(
                            valueListenable: _announcementsState,
                            builder: (context, state, _) {
                              final items = state.items;
                              final hasUnread = items.any(
                                (a) => !_seenAdminIds.contains(a.id),
                              );
                              return IconButton(
                                tooltip: isMm
                                    ? 'အသိပေးချက်များ'
                                    : 'Announcements',
                                onPressed: () =>
                                    _showAdminAnnouncementsSheet(isMm),
                                icon: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    const Icon(Icons.notifications_outlined),
                                    if (hasUnread)
                                      Positioned(
                                        right: -1,
                                        top: -1,
                                        child: Container(
                                          width: 8,
                                          height: 8,
                                          decoration: BoxDecoration(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .error,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
                          Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: Tooltip(
                              message: PaliChatService.hasVerifiedEmailSession
                                  ? (isMm ? 'ပရိုဖိုင်' : 'Profile')
                                  : (isMm ? 'အကောင့်ဝင်ရန်' : 'Sign in'),
                              child: InkWell(
                                key: const Key('home_appbar_profile_button'),
                                customBorder: const CircleBorder(),
                                onTap: () => _openProfileFromAppBar(isMm),
                                child: Padding(
                                  padding: const EdgeInsets.all(2),
                                  child: PaliChatService
                                              .hasVerifiedEmailSession &&
                                          ((_profileName != null &&
                                                  _profileName!
                                                      .trim()
                                                      .isNotEmpty) ||
                                              (_avatarPhotoUrl != null &&
                                                  _avatarPhotoUrl!.isNotEmpty))
                                      ? buildPaliAvatar(
                                          context: context,
                                          name: _profileName ?? 'P',
                                          avatarIcon: _avatarIcon,
                                          avatarColor: _avatarColor,
                                          avatarPhotoUrl: _avatarPhotoUrl,
                                          radius: 16,
                                        )
                                      : CircleAvatar(
                                          radius: 16,
                                          backgroundColor: Theme.of(context)
                                              .colorScheme
                                              .primaryContainer,
                                          child: Icon(
                                            Icons.person_outline_rounded,
                                            size: 19,
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onPrimaryContainer,
                                          ),
                                        ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                body: Builder(
                  builder: (context) {
                    if (selectedIndex == 2 && !_chatTabVisited) {
                      _chatTabVisited = true;
                    }
                    return Stack(
                      children: [
                        if (_chatTabVisited)
                          Offstage(
                            offstage: selectedIndex != 2,
                            child: TickerMode(
                              enabled: selectedIndex == 2,
                              child: PaliChatScreen(
                                isMyanmar: isMm,
                                embedded: true,
                                onBack: () => widget.selectedTab.value = 0,
                              ),
                            ),
                          ),
                        if (selectedIndex != 2)
                          selectedIndex == 0
                              ? _buildHome(isMm)
                              : selectedIndex == 1
                              ? _buildSearch(isMm)
                              : selectedIndex == 3
                              ? _buildSavedWords(isMm)
                              : selectedIndex == 5
                              ? PaliPracticeLabScreen(
                                  isMyanmar: isMm,
                                  embedded: true,
                                )
                              : _buildSettings(isMm),
                      ],
                    );
                  },
                ),
              );
            },
          ),
    );
  }
}
