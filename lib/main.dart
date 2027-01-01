import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_data.dart';
import 'remote_app_config.dart';
import 'screens/app_welcome_screen.dart';
import 'screens/home_screen.dart';
import 'screens/pali_chat_screen.dart';
import 'screens/pali_game_arena_screen.dart';
import 'services/chat_local_store.dart';
import 'services/crash_reporting_service.dart';
import 'services/haptic_service.dart';
import 'services/notification_service.dart';
import 'services/pali_chat_service.dart';
import 'services/play_store_update_service.dart';
import 'services/tts_service.dart';
import 'shorebird_update_service.dart';

export 'screens/data_download_sheet.dart';
export 'screens/detail_content_screen.dart';
export 'screens/flashcard_screen.dart';
export 'screens/grammar_reference_screen.dart';
export 'screens/home_screen.dart';
export 'screens/pali_chat_screen.dart';
export 'screens/sentence_builder_screen.dart';
export 'screens/sub_category_screen.dart';
export 'screens/vocabulary_quiz_screen.dart';
export 'services/learning_stats_service.dart';
export 'services/pali_chat_service.dart';
export 'services/tts_service.dart';
export 'widgets/language_mode_switcher.dart';

late List<MainCategory> appData;
bool appDataLoadFailed = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  CrashReportingService.attachGlobalErrorHandlers();
  if (!kIsWeb) {
    try {
      await JustAudioBackground.init(
        androidNotificationChannelId: 'com.palimala.app.channel.audio',
        androidNotificationChannelName: 'Pali Bank Audio Playback',
        androidNotificationOngoing: true,
      );
    } on Object catch (error, stack) {
      CrashReportingService.recordNonFatal(
        error,
        stack,
        reason: 'just_audio_background_init',
      );
    }
  }
  unawaited(ChatLocalStore.loadReadingPreferences());
  unawaited(HapticService.ensureLoaded());
  try {
    appData = await AppDataRepository.load();
  } on Object catch (error, stack) {
    // Keep the shell usable even if local preferences or bundled lessons fail.
    appData = const [];
    appDataLoadFailed = true;
    CrashReportingService.recordNonFatal(
      error,
      stack,
      reason: 'local_lesson_bootstrap',
    );
  }
  try {
    await RemoteAppConfigRepository.load();
    appData = RemoteAppConfigRepository.current.apply(appData);
  } on Object catch (error, stack) {
    CrashReportingService.recordNonFatal(
      error,
      stack,
      reason: 'remote_app_config',
    );
  }
  runApp(const PaliLearningApp());
  unawaited(
    PaliChatService.ensureFirebaseInitialized()
        .then((ready) async {
          if (ready) {
            await CrashReportingService.markFirebaseReady();
            CrashReportingService.setUserId(PaliChatService.currentUid);
            await NotificationService.ensureFcmInitialized();
          }
        })
        .catchError((Object error, StackTrace stack) {
          CrashReportingService.recordNonFatal(
            error,
            stack,
            reason: 'firebase_init',
          );
        }),
  );
}

// Language Enum
enum AppLanguage { myanmar, english }

class PaliLearningApp extends StatefulWidget {
  const PaliLearningApp({super.key, this.shorebirdUpdateService});

  final ShorebirdUpdateService? shorebirdUpdateService;

  @override
  State<PaliLearningApp> createState() => _PaliLearningAppState();
}

class _PaliLearningAppState extends State<PaliLearningApp> {
  static const _prefKeyLanguage = 'pali_pref_language';
  static const _prefKeyThemeMode = 'pali_pref_dark_mode';
  static const _prefKeyTextScale = 'pali_pref_text_scale';
  static const _prefKeyWelcomeCompleted = 'app_welcome_completed';

  AppLanguage currentLang = AppLanguage.myanmar;
  double _textScale = 1;
  bool _isDarkMode = false;
  bool _showWelcome = false;
  final Set<String> _savedWords = {};
  final GlobalKey<NavigatorState> _rootNavigatorKey =
      GlobalKey<NavigatorState>();
  final GlobalKey<ScaffoldMessengerState> _scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final ValueNotifier<int> _selectedTab = ValueNotifier<int>(0);
  final ValueNotifier<bool> _isAtRootRoute = ValueNotifier<bool>(true);
  final ValueNotifier<bool> _isDrawerOpen = ValueNotifier<bool>(false);
  late final _NestedNavObserver _nestedNavObserver =
      _NestedNavObserver(_isAtRootRoute);
  late final ShorebirdUpdateService _shorebird =
      widget.shorebirdUpdateService ?? ShorebirdUpdateService();
  bool _isCheckingShorebird = false;
  bool _isUpdatingShorebird = false;
  Timer? _playStoreUpdateTimer;

  BuildContext? get _dialogHostContext => _rootNavigatorKey.currentContext;

  void _showShorebirdSnackBar(String message) {
    final messenger = _scaffoldMessengerKey.currentState;
    if (messenger == null) return;
    messenger
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void initState() {
    super.initState();
    appData = RemoteAppConfigRepository.current.apply(
      AppDataRepository.categories,
    );
    appDataRevision.addListener(_handleDataChanged);
    TtsService.missingVoiceSignal.addListener(_showMissingTtsVoiceDialog);
    _loadSavedWords();
    _loadSettings().then((_) {
      if (!mounted) return;
      unawaited(
        NotificationService.rescheduleVocabNotifications(
          categories: AppDataRepository.categories,
          isMyanmar: currentLang == AppLanguage.myanmar,
        ),
      );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_checkForShorebirdUpdate());
      _playStoreUpdateTimer?.cancel();
      _playStoreUpdateTimer = Timer(const Duration(seconds: 2), () {
        final host = _dialogHostContext;
        if (!mounted || host == null || !host.mounted) return;
        unawaited(
          PlayStoreUpdateService.checkOnStartup(
            host,
            isMyanmar: currentLang == AppLanguage.myanmar,
          ),
        );
      });
    });
  }

  Future<void> _loadSettings() async {
    final preferences = await SharedPreferences.getInstance();
    final langStr = preferences.getString(_prefKeyLanguage);
    final isDark = preferences.getBool(_prefKeyThemeMode);
    final scale = preferences.getDouble(_prefKeyTextScale);
    final welcomeCompleted =
        preferences.getBool(_prefKeyWelcomeCompleted) ?? false;
    if (!mounted) return;
    setState(() {
      _showWelcome = !welcomeCompleted;
      if (langStr == 'english') {
        currentLang = AppLanguage.english;
      } else if (langStr == 'myanmar') {
        currentLang = AppLanguage.myanmar;
      }
      if (isDark != null) {
        _isDarkMode = isDark;
      }
      if (scale != null) {
        _textScale = scale;
      }
    });
  }

  Future<void> _checkForShorebirdUpdate({bool userInitiated = false}) async {
    final isMm = currentLang == AppLanguage.myanmar;
    if (_isCheckingShorebird || _isUpdatingShorebird) {
      if (userInitiated) {
        _showShorebirdSnackBar(
          isMm
              ? 'အပ်ဒိတ် စစ်ဆေး သို့မဟုတ် ဒေါင်းလုဒ် လုပ်နေပါသည်…'
              : 'Update check or download is already in progress…',
        );
      }
      return;
    }
    if (!_shorebird.isAvailable) {
      if (userInitiated) {
        _showShorebirdSnackBar(
          isMm
              ? 'ဤအက်ပ်ဗားရှင်းတွင် Shorebird အပ်ဒိတ် စစ်ဆေး၍ မရပါ။'
              : 'Shorebird updates are not available in this build.',
        );
      }
      return;
    }
    if (!mounted) return;
    _isCheckingShorebird = true;
    if (userInitiated) {
      _showShorebirdSnackBar(
        isMm ? 'အက်ပ်အပ်ဒိတ် စစ်ဆေးနေသည်…' : 'Checking for app updates…',
      );
    }
    try {
      final status = await _shorebird.check();
      if (!mounted) return;
      switch (status) {
        case ShorebirdUpdateStatus.outdated:
          _scaffoldMessengerKey.currentState?.clearSnackBars();
          await _showShorebirdUpdateAvailable();
        case ShorebirdUpdateStatus.restartRequired:
          _scaffoldMessengerKey.currentState?.clearSnackBars();
          await _showShorebirdRestartReady();
        case ShorebirdUpdateStatus.upToDate:
          if (userInitiated) {
            _showShorebirdSnackBar(
              isMm
                  ? 'အက်ပ်သည် နောက်ဆုံးဗားရှင်း ဖြစ်နေပါပြီ။'
                  : 'Your app is already up to date.',
            );
          }
        case ShorebirdUpdateStatus.unavailable:
          if (userInitiated) {
            _showShorebirdSnackBar(
              isMm
                  ? 'ဤအက်ပ်ဗားရှင်းတွင် Shorebird အပ်ဒိတ် စစ်ဆေး၍ မရပါ။'
                  : 'Shorebird updates are not available in this build.',
            );
          }
      }
    } on ShorebirdUpdateException catch (error) {
      if (mounted && userInitiated) _showCodeUpdateError(error.failure);
    } on Object catch (error) {
      // Code push is optional; network or updater failures must not affect
      // the app shell or the separate lesson data update flow.
      debugPrint('Shorebird update check failed: $error');
      if (mounted && userInitiated) _showCodeUpdateError();
    } finally {
      _isCheckingShorebird = false;
    }
  }

  void _showCodeUpdateError([ShorebirdUpdateFailure? failure]) {
    final isMm = currentLang == AppLanguage.myanmar;
    final message = switch (failure) {
      ShorebirdUpdateFailure.network =>
        isMm
            ? 'အင်တာနက်ချိတ်ဆက်မှုကို စစ်ဆေးပြီး ထပ်ကြိုးစားပါ။'
            : 'Check your internet connection and try again.',
      ShorebirdUpdateFailure.server =>
        isMm
            ? 'အပ်ဒိတ်ဆာဗာတွင် ယာယီပြဿနာရှိနေပါသည်။ နောက်မှ ထပ်ကြိုးစားပါ။'
            : 'The update server is temporarily unavailable. Try again later.',
      ShorebirdUpdateFailure.download =>
        isMm
            ? 'အပ်ဒိတ်ကို ဒေါင်းလုဒ် သို့မဟုတ် တပ်ဆင်၍ မရပါ။ နောက်မှ ထပ်ကြိုးစားပါ။'
            : 'The update could not be downloaded or installed. Try again later.',
      ShorebirdUpdateFailure.noUpdate =>
        isMm
            ? 'ရယူရန် အပ်ဒိတ်မရှိတော့ပါ။ နောက်မှ ထပ်စစ်ဆေးပါ။'
            : 'No update is available now. Please check again later.',
      _ =>
        isMm
            ? 'အက်ပ်အပ်ဒိတ်ကို ယခုစစ်ဆေး၍ မရပါ။ နောက်မှ ထပ်ကြိုးစားပါ။'
            : 'App updates could not be checked. Please try again later.',
    };
    _showShorebirdSnackBar(message);
  }

  String _shorebirdDownloadError(Object error, bool isMm) {
    if (error is! ShorebirdUpdateException) {
      return isMm
          ? 'အပ်ဒိတ်ကို ဒေါင်းလုဒ်လုပ်၍ မရပါ။ နောက်မှ ထပ်ကြိုးစားပါ။'
          : 'The update could not be downloaded. Please try again later.';
    }
    return switch (error.failure) {
      ShorebirdUpdateFailure.network =>
        isMm
            ? 'အင်တာနက်ချိတ်ဆက်မှုကို စစ်ဆေးပြီး ထပ်ကြိုးစားပါ။'
            : 'Check your internet connection and try again.',
      ShorebirdUpdateFailure.server =>
        isMm
            ? 'အပ်ဒိတ်ဆာဗာတွင် ယာယီပြဿနာရှိနေပါသည်။ နောက်မှ ထပ်ကြိုးစားပါ။'
            : 'The update server is temporarily unavailable. Try again later.',
      ShorebirdUpdateFailure.download =>
        isMm
            ? 'အပ်ဒိတ်ကို ဒေါင်းလုဒ် သို့မဟုတ် တပ်ဆင်၍ မရပါ။ နောက်မှ ထပ်ကြိုးစားပါ။'
            : 'The update could not be downloaded or installed. Try again later.',
      ShorebirdUpdateFailure.noUpdate =>
        isMm
            ? 'ရယူရန် အပ်ဒိတ်မရှိတော့ပါ။ နောက်မှ ထပ်စစ်ဆေးပါ။'
            : 'No update is available now. Please check again later.',
      ShorebirdUpdateFailure.unknown =>
        isMm
            ? 'အပ်ဒိတ်အမှားကို အတည်မပြုနိုင်ပါ။ နောက်မှ ထပ်စစ်ဆေးပါ။'
            : 'The update error could not be identified. Please check again later.',
    };
  }

  Future<void> _showShorebirdUpdateAvailable() async {
    final dialogHostContext = _dialogHostContext;
    if (dialogHostContext == null || !mounted) return;
    final isMm = currentLang == AppLanguage.myanmar;
    final update = await showDialog<bool>(
      context: dialogHostContext,
      barrierDismissible: true,
      builder: (dialogContext) => AlertDialog(
        title: Text(isMm ? 'အက်ပ်အပ်ဒိတ် ရှိသည်' : 'App update available'),
        content: Text(
          isMm
              ? 'Shorebird patch အသစ်တစ်ခု ရှိပါသည်။ အပ်ဒိတ်ကို ဒေါင်းလုဒ်လုပ်ရန် ရွေးချယ်နိုင်ပါသည်။'
              : 'A new Shorebird patch is available. Download it now to use the latest app changes.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(isMm ? 'နောက်မှ' : 'Later'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(isMm ? 'ယခု အပ်ဒိတ်လုပ်ရန်' : 'Update Now'),
          ),
        ],
      ),
    );
    if (update == true && mounted) await _downloadShorebirdUpdate();
  }

  Future<void> _downloadShorebirdUpdate() async {
    final dialogHostContext = _dialogHostContext;
    if (dialogHostContext == null || !mounted || _isUpdatingShorebird) return;
    final isMm = currentLang == AppLanguage.myanmar;
    _isUpdatingShorebird = true;
    final download = _shorebird.downloadAndVerify().timeout(
      const Duration(minutes: 2),
    );
    try {
      await showDialog<void>(
        context: dialogHostContext,
        barrierDismissible: false,
        builder: (dialogContext) => FutureBuilder<ShorebirdPatchState>(
          future: download,
          builder: (context, snapshot) {
            final done = snapshot.connectionState == ConnectionState.done;
            final state = snapshot.data;
            final patchNumber = state?.patchNumber;
            final stateKind =
                state?.kind == ShorebirdPatchStateKind.newPatchReady &&
                    patchNumber == null
                ? ShorebirdPatchStateKind.unknown
                : state?.kind;
            final title = !done
                ? (isMm ? 'အပ်ဒိတ်လုပ်နေသည်' : 'Downloading update')
                : snapshot.hasError
                ? (isMm ? 'အပ်ဒိတ် မအောင်မြင်ပါ' : 'Update failed')
                : switch (stateKind) {
                    ShorebirdPatchStateKind.newPatchReady =>
                      isMm ? 'အပ်ဒိတ် အဆင်သင့်ဖြစ်ပါပြီ' : 'Update ready',
                    ShorebirdPatchStateKind.rollbackPending =>
                      isMm
                          ? 'ပြန်လည်ရုပ်သိမ်းမှု အဆင်သင့်ဖြစ်ပါပြီ'
                          : 'Rollback ready',
                    ShorebirdPatchStateKind.noNextPatch =>
                      isMm ? 'အပ်ဒိတ် မရှိတော့ပါ' : 'No update pending',
                    _ =>
                      isMm ? 'အခြေအနေ မသေချာပါ' : 'Update status unconfirmed',
                  };
            final detail = !done
                ? (isMm ? 'ကျေးဇူးပြု၍ ခဏစောင့်ပါ…' : 'Please wait…')
                : snapshot.hasError
                ? _shorebirdDownloadError(snapshot.error!, isMm)
                : switch (stateKind) {
                    ShorebirdPatchStateKind.newPatchReady =>
                      isMm
                          ? 'Patch $patchNumber ကို အသုံးပြုရန် အက်ပ်ကို ပိတ်ပြီး Home Screen မှ ပြန်ဖွင့်ပါ။'
                          : 'Patch $patchNumber is ready. Close the app and reopen it from your Home Screen.',
                    ShorebirdPatchStateKind.rollbackPending =>
                      isMm
                          ? 'အက်ပ်ပြောင်းလဲမှုကို ပြန်ရုပ်သိမ်းရန် အက်ပ်ကို ပိတ်ပြီး Home Screen မှ ပြန်ဖွင့်ပါ။'
                          : 'A rollback is pending. Close the app and reopen it from your Home Screen.',
                    ShorebirdPatchStateKind.noNextPatch =>
                      isMm
                          ? 'အသုံးပြုရန် Patch အသစ်ကို အတည်မပြုနိုင်ပါ။ နောက်မှ ထပ်စစ်ဆေးပါ။'
                          : 'No new patch could be confirmed. Please check again later.',
                    _ =>
                      isMm
                          ? 'အပ်ဒိတ်အခြေအနေကို အတည်မပြုနိုင်ပါ။ နောက်မှ ထပ်စစ်ဆေးပါ။'
                          : 'The update status could not be verified. Please check again later.',
                  };
            return PopScope(
              canPop: done,
              child: AlertDialog(
                title: Text(title),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!done) const LinearProgressIndicator(),
                    if (!done) const SizedBox(height: 16),
                    Text(detail),
                  ],
                ),
                actions: [
                  if (done)
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: Text(isMm ? 'နောက်မှ' : 'Later'),
                    ),
                ],
              ),
            );
          },
        ),
      );
    } finally {
      _isUpdatingShorebird = false;
    }
  }

  Future<void> _showShorebirdRestartReady() async {
    final dialogHostContext = _dialogHostContext;
    if (dialogHostContext == null || !mounted) return;
    final isMm = currentLang == AppLanguage.myanmar;
    final patchState = await _shorebird.readPatchState();
    final activeDialogContext = _dialogHostContext;
    if (activeDialogContext == null || !activeDialogContext.mounted) return;
    final stateKind =
        patchState.kind == ShorebirdPatchStateKind.newPatchReady &&
            patchState.patchNumber == null
        ? ShorebirdPatchStateKind.unknown
        : patchState.kind;
    final title = switch (stateKind) {
      ShorebirdPatchStateKind.newPatchReady =>
        isMm ? 'အပ်ဒိတ် အဆင်သင့်ဖြစ်ပါပြီ' : 'Update ready',
      ShorebirdPatchStateKind.rollbackPending =>
        isMm ? 'ပြန်လည်ရုပ်သိမ်းမှု အဆင်သင့်ဖြစ်ပါပြီ' : 'Rollback ready',
      ShorebirdPatchStateKind.noNextPatch =>
        isMm ? 'Patch အသစ် မရှိပါ' : 'No new patch pending',
      ShorebirdPatchStateKind.unknown =>
        isMm ? 'အခြေအနေ မသေချာပါ' : 'Update status unconfirmed',
    };
    final message = switch (stateKind) {
      ShorebirdPatchStateKind.newPatchReady =>
        isMm
            ? 'Patch ${patchState.patchNumber} ကို အသုံးပြုရန် အက်ပ်ကို ပိတ်ပြီး Home Screen မှ ပြန်ဖွင့်ပါ။'
            : 'Patch ${patchState.patchNumber} is ready. Close the app and reopen it from your Home Screen.',
      ShorebirdPatchStateKind.rollbackPending =>
        isMm
            ? 'အက်ပ်ပြောင်းလဲမှုကို ပြန်ရုပ်သိမ်းရန် အက်ပ်ကို ပိတ်ပြီး Home Screen မှ ပြန်ဖွင့်ပါ။'
            : 'A rollback is pending. Close the app and reopen it from your Home Screen.',
      ShorebirdPatchStateKind.noNextPatch =>
        isMm
            ? 'လက်ရှိတွင် အသုံးပြုရန် Patch အသစ် မရှိပါ။ နောက်မှ ထပ်စစ်ဆေးပါ။'
            : 'There is no new patch to apply now. Please check again later.',
      ShorebirdPatchStateKind.unknown =>
        isMm
            ? 'အပ်ဒိတ်အခြေအနေကို အတည်မပြုနိုင်ပါ။ နောက်မှ ထပ်စစ်ဆေးပါ။'
            : 'The update status could not be verified. Please check again later.',
    };
    await showDialog<void>(
      context: activeDialogContext,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(isMm ? 'နောက်မှ' : 'Later'),
          ),
        ],
      ),
    );
  }

  @override
  void reassemble() {
    super.reassemble();
    unawaited(AppDataRepository.reloadBundled());
  }

  /// Keeps the shared [appData] in sync when a data set is downloaded or
  /// updated from the settings screen.
  void _handleDataChanged() {
    if (!mounted) return;
    setState(() {
      appData = RemoteAppConfigRepository.current.apply(
        AppDataRepository.categories,
      );
      if (AppDataRepository.categories.isNotEmpty) appDataLoadFailed = false;
    });
  }

  Future<void> _loadSavedWords() async {
    final preferences = await SharedPreferences.getInstance();
    final savedWords = preferences.getStringList('saved_pali_words') ?? [];
    if (!mounted) return;
    setState(() {
      _savedWords
        ..clear()
        ..addAll(savedWords);
    });
  }

  Future<void> _toggleSavedWord(VocabItem item) async {
    setState(() {
      if (!_savedWords.add(item.paliRoman)) {
        _savedWords.remove(item.paliRoman);
      }
    });
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList('saved_pali_words', _savedWords.toList());
  }

  void toggleLanguage() {
    setState(() {
      currentLang = currentLang == AppLanguage.myanmar
          ? AppLanguage.english
          : AppLanguage.myanmar;
    });
    SharedPreferences.getInstance().then((preferences) {
      preferences.setString(
        _prefKeyLanguage,
        currentLang == AppLanguage.english ? 'english' : 'myanmar',
      );
    });
  }

  void _setLanguageMyanmar(bool myanmar) {
    final next = myanmar ? AppLanguage.myanmar : AppLanguage.english;
    if (currentLang == next) return;
    setState(() => currentLang = next);
    SharedPreferences.getInstance().then((preferences) {
      preferences.setString(
        _prefKeyLanguage,
        myanmar ? 'myanmar' : 'english',
      );
    });
  }

  Future<void> _completeWelcome(
    WelcomeStartDestination destination, {
    required bool enableDailyReminder,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_prefKeyWelcomeCompleted, true);
    if (enableDailyReminder) {
      unawaited(() async {
        final prefs = await NotificationService.loadPrefs();
        await NotificationService.savePrefs(prefs.copyWith(enabled: true));
        await NotificationService.requestPermissions();
        await NotificationService.rescheduleVocabNotifications(
          categories: AppDataRepository.categories,
          isMyanmar: currentLang == AppLanguage.myanmar,
        );
      }());
    }
    if (!mounted) return;
    setState(() => _showWelcome = false);
    if (destination == WelcomeStartDestination.chat) {
      _selectedTab.value = 2;
    } else if (destination == WelcomeStartDestination.gameArena) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _navigatorKey.currentState?.push(
          MaterialPageRoute<void>(
            builder: (_) => PaliGameArenaScreen(
              isMyanmar: currentLang == AppLanguage.myanmar,
            ),
          ),
        );
      });
    }
  }

  void _updateTextScale(double value) {
    setState(() => _textScale = value);
    SharedPreferences.getInstance().then((preferences) {
      preferences.setDouble(_prefKeyTextScale, value);
    });
  }

  void _toggleTheme(bool value) {
    setState(() => _isDarkMode = value);
    SharedPreferences.getInstance().then((preferences) {
      preferences.setBool(_prefKeyThemeMode, value);
    });
  }

  void _showMissingTtsVoiceDialog() {
    final hostContext = _dialogHostContext;
    if (hostContext == null || !mounted) return;
    final isMm = currentLang == AppLanguage.myanmar;
    unawaited(
      showDialog<void>(
        context: hostContext,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Icon(
                Icons.volume_up_rounded,
                color: Theme.of(ctx).colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isMm
                      ? 'ပါဠိအသံဖိုင် ဒေါင်းရန် လမ်းညွှန်'
                      : 'Install Pāḷi Voice Data',
                  style: const TextStyle(fontSize: 17),
                ),
              ),
            ],
          ),
          content: Text(
            !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
                ? (isMm
                      ? 'ဤစက်တွင် ပါဠိအသံထွက်အတွက် လိုအပ်သော အသံဖိုင် မရှိသေးပါ။\n\n'
                            '၁။ Settings → Accessibility → Spoken Content → Voices သို့ ဝင်ပါ။\n'
                            '၂။ Kannada သို့မဟုတ် Hindi အသံဖိုင်ကို ဒေါင်းလုဒ်ဆွဲပါ။\n'
                            '၃။ အသံတိုး/ကျယ်ခလုတ် (Volume) ဖွင့်ပြီး App ကို ပြန်ဖွင့်ပါ။'
                      : 'Your device does not have the voice pack used for clear Pāḷi pronunciation.\n\n'
                            '1. Open Settings → Accessibility → Spoken Content → Voices.\n'
                            '2. Download a Kannada or Hindi voice.\n'
                            '3. Turn up your device volume and reopen Pali Bank.')
                : (isMm
                      ? 'ဤဖုန်းတွင် ပါဠိအသံထွက်အတွက် လိုအပ်သော Kannada (kn-IN) အသံဖိုင် မရှိသေးပါ။\n\n'
                            '၁။ Play Store မှ "Speech Recognition and Synthesis" (Google LLC) ကို Install / Update လုပ်ပါ။\n'
                            '၂။ Settings → Text-to-speech output → Google ကို ရွေးပါ။\n'
                            '၃။ ⚙️ Settings → Install voice data → Kannada (India) ကို ဒေါင်းလုဒ်ဆွဲပါ။\n'
                            '၄။ Media Volume ဖွင့်ပြီး App ကို ပိတ်၍ ပြန်ဖွင့်ပါ။'
                      : 'Your device does not have the Kannada (kn-IN) voice pack used for clear Pāḷi pronunciation.\n\n'
                            '1. Install/update "Speech Recognition and Synthesis" (Google LLC) from Play Store.\n'
                            '2. Go to Settings → Text-to-speech output → select Google.\n'
                            '3. Tap ⚙️ → Install voice data → download Kannada (India).\n'
                            '4. Turn up Media Volume and reopen Pali Bank.'),
            style: const TextStyle(height: 1.45, fontSize: 13.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(isMm ? 'နားလည်ပါပြီ' : 'Got it'),
            ),
            if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS)
              FilledButton(
                onPressed: () async {
                  Navigator.pop(ctx);
                  try {
                    await launchUrl(
                      Uri.parse(
                        'https://play.google.com/store/apps/details?id=com.google.android.tts',
                      ),
                      mode: LaunchMode.externalApplication,
                    );
                  } catch (_) {}
                },
                child: Text(isMm ? 'Play Store ဖွင့်မည်' : 'Open Play Store'),
              ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _playStoreUpdateTimer?.cancel();
    appDataRevision.removeListener(_handleDataChanged);
    TtsService.missingVoiceSignal.removeListener(_showMissingTtsVoiceDialog);
    _selectedTab.dispose();
    _isAtRootRoute.dispose();
    _isDrawerOpen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config = RemoteAppConfigRepository.current;
    final light = config.lightColors;
    final dark = config.darkColors;
    final isMm = currentLang == AppLanguage.myanmar;
    return MaterialApp(
      navigatorKey: _rootNavigatorKey,
      scaffoldMessengerKey: _scaffoldMessengerKey,
      debugShowCheckedModeBanner: false,
      title: 'Pali Bank',
      theme: buildRemoteTheme(config, dark: false, isMyanmar: isMm),
      darkTheme: buildRemoteTheme(config, dark: true, isMyanmar: isMm),
      themeMode: _isDarkMode ? ThemeMode.dark : ThemeMode.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(_textScale)),
        child: child ?? const SizedBox.shrink(),
      ),
      home: _showWelcome
          ? AppWelcomeScreen(
              isMyanmar: isMm,
              isDarkMode: _isDarkMode,
              textScale: _textScale,
              onSelectMyanmar: _setLanguageMyanmar,
              onThemeChanged: _toggleTheme,
              onTextScaleChanged: _updateTextScale,
              onComplete: _completeWelcome,
            )
          : PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop) return;
          final navigator = _navigatorKey.currentState;
          if (navigator != null && navigator.canPop()) {
            navigator.pop();
          } else if (_selectedTab.value == 2 &&
              (PaliChatScreen.activeBackHandler?.call() ?? false)) {
            return;
          } else if (_selectedTab.value != 0) {
            _selectedTab.value = 0;
          } else {
            await SystemNavigator.pop();
          }
        },
        child: Scaffold(
          extendBody: true,
          body: Navigator(
            key: _navigatorKey,
            observers: [_nestedNavObserver],
            onGenerateRoute: (settings) => MaterialPageRoute<void>(
              builder: (context) => HomeScreen(
                currentLang: currentLang,
                onLanguageToggle: toggleLanguage,
                selectedTab: _selectedTab,
                savedWords: _savedWords,
                onSavedWordToggle: _toggleSavedWord,
                textScale: _textScale,
                onTextScaleChanged: _updateTextScale,
                isDarkMode: _isDarkMode,
                onThemeChanged: _toggleTheme,
                onCheckCodeUpdate: () =>
                    _checkForShorebirdUpdate(userInitiated: true),
                onDrawerChanged: (isOpen) => _isDrawerOpen.value = isOpen,
              ),
            ),
          ),
          bottomNavigationBar: ValueListenableBuilder<bool>(
            valueListenable: _isDrawerOpen,
            builder: (context, isDrawerOpen, _) => ValueListenableBuilder<bool>(
              valueListenable: _isAtRootRoute,
              builder: (context, isAtRoot, _) => ValueListenableBuilder<int>(
                valueListenable: _selectedTab,
                builder: (context, selectedIndex, _) =>
                    (selectedIndex == 2 || !isAtRoot || isDrawerOpen)
                    ? const SizedBox.shrink()
                  : SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
                      child: Container(
                        decoration: BoxDecoration(
                          color: _isDarkMode ? dark['surface'] : light['surface'],
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(
                            color: (_isDarkMode ? Colors.white : Colors.black)
                                .withValues(alpha: 0.08),
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: _isDarkMode ? 0.35 : 0.10,
                              ),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(26),
                          child: NavigationBar(
                            selectedIndex: switch (selectedIndex) {
                              1 => 1,
                              5 => 2,
                              3 => 3,
                              4 => 4,
                              _ => 0,
                            },
                            height: 68,
                            elevation: 0,
                            surfaceTintColor: Colors.transparent,
                            backgroundColor: Colors.transparent,
                            labelBehavior:
                                NavigationDestinationLabelBehavior.alwaysShow,
                            indicatorColor:
                                (_isDarkMode
                                        ? dark['primary']
                                        : light['primary'])!
                                    .withValues(alpha: 0.14),
                            onDestinationSelected: (index) {
                              const navToTab = <int>[0, 1, 5, 3, 4];
                              _navigatorKey.currentState?.popUntil(
                                (route) => route.isFirst,
                              );
                              _selectedTab.value = navToTab[index];
                            },
                            destinations: [
                              NavigationDestination(
                                icon: const Icon(Icons.home_outlined),
                                selectedIcon: const Icon(Icons.home_rounded),
                                label: currentLang == AppLanguage.myanmar
                                    ? 'ပင်မ'
                                    : 'Home',
                              ),
                              NavigationDestination(
                                icon: const Icon(Icons.search_rounded),
                                label: currentLang == AppLanguage.myanmar
                                    ? 'ရှာရန်'
                                    : 'Search',
                              ),
                              NavigationDestination(
                                icon: const Icon(Icons.school_rounded),
                                selectedIcon: const Icon(Icons.school_rounded),
                                label: currentLang == AppLanguage.myanmar
                                    ? 'လေ့ကျင့်'
                                    : 'Practice',
                              ),
                              NavigationDestination(
                                icon: const Icon(Icons.bookmark_border_rounded),
                                selectedIcon:
                                    const Icon(Icons.bookmark_rounded),
                                label: currentLang == AppLanguage.myanmar
                                    ? 'မှတ်ထား'
                                    : 'Saved',
                              ),
                              NavigationDestination(
                                icon: const Icon(Icons.settings_outlined),
                                selectedIcon:
                                    const Icon(Icons.settings_rounded),
                                label: currentLang == AppLanguage.myanmar
                                    ? 'ဆက်တင်'
                                    : 'Settings',
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NestedNavObserver extends NavigatorObserver {
  final ValueNotifier<bool> isAtRoot;

  _NestedNavObserver(this.isAtRoot);

  void _sync() {
    final atRoot = !(navigator?.canPop() ?? false);
    if (isAtRoot.value != atRoot) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        isAtRoot.value = atRoot;
      });
    }
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) {
      _sync();
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) {
      _sync();
    }
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) {
      _sync();
    }
  }
}
