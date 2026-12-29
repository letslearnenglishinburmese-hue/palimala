import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' hide Category;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../app_data.dart';
import 'chat_local_store.dart';
import 'push_notification_client.dart';

enum VocabNotiContentMode {
  wordOnly,
  wordWithTranslation,
  wordWithExample,
}

class VocabNotificationPrefs {
  final bool enabled;
  final List<String> categoryIds;
  final VocabNotiContentMode contentMode;
  final int startMinutes;
  final int endMinutes;
  final int dailyCount;

  const VocabNotificationPrefs({
    this.enabled = false,
    this.categoryIds = const [],
    this.contentMode = VocabNotiContentMode.wordWithExample,
    this.startMinutes = 8 * 60,
    this.endMinutes = 20 * 60,
    this.dailyCount = 3,
  });

  VocabNotificationPrefs copyWith({
    bool? enabled,
    List<String>? categoryIds,
    VocabNotiContentMode? contentMode,
    int? startMinutes,
    int? endMinutes,
    int? dailyCount,
  }) {
    return VocabNotificationPrefs(
      enabled: enabled ?? this.enabled,
      categoryIds: categoryIds ?? this.categoryIds,
      contentMode: contentMode ?? this.contentMode,
      startMinutes: startMinutes ?? this.startMinutes,
      endMinutes: endMinutes ?? this.endMinutes,
      dailyCount: dailyCount ?? this.dailyCount,
    );
  }
}

class AdminAnnouncement {
  final String id;
  final String titleMm;
  final String titleEn;
  final String bodyMm;
  final String bodyEn;
  final bool active;
  final DateTime createdAt;

  const AdminAnnouncement({
    required this.id,
    required this.titleMm,
    required this.titleEn,
    required this.bodyMm,
    required this.bodyEn,
    this.active = true,
    required this.createdAt,
  });

  factory AdminAnnouncement.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final ts = data['createdAt'];
    return AdminAnnouncement(
      id: doc.id,
      titleMm: (data['titleMm'] as String?) ?? (data['title'] as String?) ?? '',
      titleEn: (data['titleEn'] as String?) ?? (data['title'] as String?) ?? '',
      bodyMm: (data['bodyMm'] as String?) ?? (data['body'] as String?) ?? '',
      bodyEn: (data['bodyEn'] as String?) ?? (data['body'] as String?) ?? '',
      active: (data['active'] as bool?) ?? true,
      createdAt: ts is Timestamp ? ts.toDate() : DateTime.now(),
    );
  }
}

class ChatNotificationTarget {
  final String type; // 'dm' | 'reply' | 'private_reply'
  final String roomId;
  final String senderUid;
  final String senderName;

  const ChatNotificationTarget({
    required this.type,
    required this.roomId,
    required this.senderUid,
    required this.senderName,
  });

  static ChatNotificationTarget? fromData(Map<String, dynamic> data) {
    final type = (data['type'] as String?)?.trim() ?? '';
    final roomId = (data['roomId'] as String?)?.trim() ?? '';
    if (roomId.isEmpty ||
        (type != 'dm' && type != 'reply' && type != 'private_reply')) {
      return null;
    }
    return ChatNotificationTarget(
      type: type,
      roomId: roomId,
      senderUid: (data['senderUid'] as String?)?.trim() ?? '',
      senderName: (data['senderName'] as String?)?.trim() ?? '',
    );
  }

  String toPayloadJson() => jsonEncode({
    'type': type,
    'roomId': roomId,
    'senderUid': senderUid,
    'senderName': senderName,
  });
}

class VocabNotificationTarget {
  final String catId;
  final String subTitleEn;
  final String wordRoman;

  const VocabNotificationTarget({
    required this.catId,
    required this.subTitleEn,
    required this.wordRoman,
  });

  static VocabNotificationTarget? fromData(Map<String, dynamic> data) {
    if (data['type'] != 'vocab') return null;
    final word = (data['word'] as String?)?.trim() ?? '';
    if (word.isEmpty) return null;
    return VocabNotificationTarget(
      catId: (data['catId'] as String?)?.trim() ?? '',
      subTitleEn: (data['subTitleEn'] as String?)?.trim() ?? '',
      wordRoman: word,
    );
  }

  String toPayloadJson() => jsonEncode({
    'type': 'vocab',
    'catId': catId,
    'subTitleEn': subTitleEn,
    'word': wordRoman,
  });
}

class _VocabCandidate {
  final String catId;
  final String subTitleEn;
  final VocabItem item;

  const _VocabCandidate({
    required this.catId,
    required this.subTitleEn,
    required this.item,
  });
}

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Background FCM messages are displayed automatically by Android when
  // the notification payload is present.
}

class NotificationService {
  static const _enabledKey = 'noti_vocab_enabled';
  static const _categoriesKey = 'noti_vocab_categories';
  static const _contentModeKey = 'noti_vocab_content_mode';
  static const _startMinutesKey = 'noti_vocab_start_minutes';
  static const _endMinutesKey = 'noti_vocab_end_minutes';
  static const _dailyCountKey = 'noti_vocab_daily_count';
  static const _seenAdminIdsKey = 'noti_seen_admin_ids';

  static const _vocabChannelId = 'palimala_vocab';
  static const _adminChannelId = 'palimala_admin';
  static const _chatChannelId = 'palimala_chat';
  static const _adminTopic = 'palimala_announcements';
  static const int _vocabIdBase = 1000;
  static const int _maxScheduledVocabIds = 60;

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _localInitialized = false;
  static bool _fcmInitialized = false;
  static bool _fcmListenersAttached = false;
  static bool _initialMessageHandled = false;
  static String? _cleanedLegacyProfileTokenUid;
  static bool _tzInitialized = false;
  static String? _activeChatRoomId;
  static final ValueNotifier<bool> firebaseReadyNotifier =
      ValueNotifier<bool>(false);
  static final ValueNotifier<ChatNotificationTarget?> pendingChatTarget =
      ValueNotifier<ChatNotificationTarget?>(null);
  static final ValueNotifier<VocabNotificationTarget?> pendingVocabTarget =
      ValueNotifier<VocabNotificationTarget?>(null);
  static final ValueNotifier<int> pendingAnnouncementSignal =
      ValueNotifier<int>(0);
  static final ValueNotifier<int> pendingFeedbackSignal =
      ValueNotifier<int>(0);
  static final ValueNotifier<int> pendingFriendsSignal =
      ValueNotifier<int>(0);
  static final ValueNotifier<String?> pendingMomentId =
      ValueNotifier<String?>(null);

  static void setActiveChatRoom(String? roomId) {
    _activeChatRoomId = roomId;
  }

  static void _handleNotificationData(Map<String, dynamic> data) {
    final chatTarget = ChatNotificationTarget.fromData(data);
    if (chatTarget != null) {
      pendingChatTarget.value = chatTarget;
      return;
    }
    final vocabTarget = VocabNotificationTarget.fromData(data);
    if (vocabTarget != null) {
      pendingVocabTarget.value = vocabTarget;
      return;
    }
    final type = data['type'];
    if (type == 'moment_comment' ||
        type == 'moment_reply' ||
        type == 'moment_accepted') {
      final momentId = (data['momentId'] as String?)?.trim() ?? '';
      if (momentId.isNotEmpty) {
        pendingMomentId.value = momentId;
        return;
      }
    }
    if (type == 'friend_request' || type == 'friend_accepted') {
      pendingFriendsSignal.value++;
      return;
    }
    if (data['type'] == 'feedback') {
      pendingFeedbackSignal.value++;
      return;
    }
    if (data['type'] == 'announcement') {
      pendingAnnouncementSignal.value++;
    }
  }

  static void _handleNotificationPayload(String? rawPayload) {
    if (rawPayload == null || rawPayload.trim().isEmpty) return;
    try {
      final decoded = jsonDecode(rawPayload);
      if (decoded is Map<String, dynamic>) {
        _handleNotificationData(decoded);
      }
    } catch (_) {}
  }

  static void _configureLocalTimezone() {
    if (_tzInitialized) return;
    tz_data.initializeTimeZones();
    _tzInitialized = true;
    try {
      final targetOffsetMs = DateTime.now().timeZoneOffset.inMilliseconds;
      const preferredZones = <String>[
        'Asia/Yangon',
        'Asia/Kolkata',
        'Asia/Colombo',
        'Asia/Bangkok',
        'Asia/Singapore',
        'Asia/Tokyo',
        'Europe/London',
        'America/New_York',
        'America/Los_Angeles',
        'UTC',
      ];
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      for (final name in preferredZones) {
        final loc = tz.timeZoneDatabase.locations[name];
        if (loc != null && loc.timeZone(nowMs).offset == targetOffsetMs) {
          tz.setLocalLocation(loc);
          return;
        }
      }
      for (final loc in tz.timeZoneDatabase.locations.values) {
        if (loc.timeZone(nowMs).offset == targetOffsetMs) {
          tz.setLocalLocation(loc);
          return;
        }
      }
    } on Object catch (e) {
      debugPrint('Local timezone lookup fallback to UTC: $e');
    }
  }

  static Future<void> initialize() async {
    if (!_localInitialized) {
      try {
        _configureLocalTimezone();
        const androidInit = AndroidInitializationSettings(
          '@mipmap/ic_launcher',
        );
        const darwinInit = DarwinInitializationSettings();
        await _plugin.initialize(
          const InitializationSettings(
            android: androidInit,
            iOS: darwinInit,
            macOS: darwinInit,
          ),
          onDidReceiveNotificationResponse: (response) {
            _handleNotificationPayload(response.payload);
          },
        );
        final androidImpl = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        await androidImpl?.createNotificationChannel(
          const AndroidNotificationChannel(
            _vocabChannelId,
            'Pāḷi Vocabulary Reminders',
            description: 'Scheduled Pāḷi words and example sentences',
            importance: Importance.defaultImportance,
          ),
        );
        await androidImpl?.createNotificationChannel(
          const AndroidNotificationChannel(
            _adminChannelId,
            'Pali Bank Announcements',
            description: 'Official announcements and updates from Pali Bank',
            importance: Importance.high,
          ),
        );
        await androidImpl?.createNotificationChannel(
          const AndroidNotificationChannel(
            _chatChannelId,
            'Pāḷi Chat Messages',
            description: 'Direct messages and replies in Pāḷi Chat',
            importance: Importance.high,
          ),
        );
        // Handle cold-start tap on a scheduled/local notification.
        try {
          final launchDetails = await _plugin.getNotificationAppLaunchDetails();
          if (launchDetails?.didNotificationLaunchApp == true) {
            _handleNotificationPayload(
              launchDetails?.notificationResponse?.payload,
            );
          }
        } catch (_) {}
        _localInitialized = true;
      } on Object catch (e) {
        debugPrint('Local notifications init skipped: $e');
      }
    }

    // Do not block local notification init on FCM network calls.
    if (Firebase.apps.isNotEmpty) {
      firebaseReadyNotifier.value = true;
      await ensureFcmInitialized();
    }
  }

  static Future<void> ensureFcmInitialized() async {
    if (_fcmInitialized || Firebase.apps.isEmpty) return;
    firebaseReadyNotifier.value = true;
    _fcmInitialized = true;
    try {
      FirebaseMessaging.onBackgroundMessage(
        firebaseMessagingBackgroundHandler,
      );
      final messaging = FirebaseMessaging.instance;
      if (!_fcmListenersAttached) {
        _fcmListenersAttached = true;
        messaging.onTokenRefresh.listen((token) {
          _saveFcmToken(token);
        });
        FirebaseMessaging.onMessage.listen((message) {
          final target = ChatNotificationTarget.fromData(message.data);
          // Skip foreground popup if the user is already viewing this exact room.
          if (target != null && target.roomId == _activeChatRoomId) {
            return;
          }
          final n = message.notification;
          if (n != null) {
            final isChat = target != null;
            final msgType = message.data['type'];
            final isMoment = msgType == 'moment_comment' ||
                msgType == 'moment_reply' ||
                msgType == 'moment_accepted';
            final isFeedback = msgType == 'feedback';
            final isFriend =
                msgType == 'friend_request' || msgType == 'friend_accepted';
            final payload = isChat
                ? target.toPayloadJson()
                : isMoment
                ? jsonEncode({
                    'type': msgType,
                    'momentId': message.data['momentId'] ?? '',
                  })
                : isFriend
                ? jsonEncode({'type': msgType})
                : isFeedback
                ? jsonEncode({
                    'type': 'feedback',
                    'feedbackId': message.data['feedbackId'] ?? '',
                  })
                : jsonEncode({'type': msgType ?? 'announcement'});
            showImmediateNotification(
              id: isChat
                  ? target.roomId.hashCode & 0x7fffffff
                  : DateTime.now().millisecondsSinceEpoch ~/ 1000,
              title: n.title ?? 'Pali Bank',
              body: n.body ?? '',
              channelId: (isChat || isMoment || isFriend)
                  ? _chatChannelId
                  : _adminChannelId,
              channelName: (isChat || isMoment || isFriend)
                  ? 'Pāḷi Chat Messages'
                  : 'Pali Bank Announcements',
              payload: payload,
            );
          }
        });
        FirebaseMessaging.onMessageOpenedApp.listen((message) {
          if (message.data.isEmpty) {
            pendingAnnouncementSignal.value++;
            return;
          }
          _handleNotificationData(message.data);
        });
      }
      if (!_initialMessageHandled) {
        final initialMsg = await messaging.getInitialMessage();
        _initialMessageHandled = true;
        if (initialMsg != null) {
          if (initialMsg.data.isEmpty) {
            pendingAnnouncementSignal.value++;
          } else {
            _handleNotificationData(initialMsg.data);
          }
        }
      }
      await messaging.requestPermission().timeout(const Duration(seconds: 6));
      await messaging
          .subscribeToTopic(_adminTopic)
          .timeout(const Duration(seconds: 6));
      await syncFcmToken();
    } on Object catch (e) {
      _fcmInitialized = false;
      debugPrint('FCM setup skipped: $e');
    }
  }

  /// Stores the current device's FCM token on `user_push_tokens/{uid}` so
  /// Cloud Functions can deliver push notifications automatically once
  /// upgraded to Blaze Plan without requiring an app reinstall.
  static Future<void> syncFcmToken() async {
    if (Firebase.apps.isEmpty) return;
    try {
      final token = await FirebaseMessaging.instance
          .getToken()
          .timeout(const Duration(seconds: 6));
      if (token != null && token.isNotEmpty) {
        await _saveFcmToken(token);
      }
    } on Object catch (e) {
      debugPrint('FCM token sync skipped: $e');
    }
  }

  static Future<void> _saveFcmToken(String token) async {
    if (Firebase.apps.isEmpty || token.isEmpty || token.length > 512) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous || !user.emailVerified) return;
    final uid = user.uid;
    try {
      final firestore = FirebaseFirestore.instance;
      await firestore.collection('user_push_tokens').doc(uid).set({
        'token': token,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      // Remove legacy tokens written by older app versions from the public
      // profile collection at most once per app session per UID.
      if (_cleanedLegacyProfileTokenUid != uid) {
        _cleanedLegacyProfileTokenUid = uid;
        try {
          await firestore.collection('user_profiles').doc(uid).update({
            'fcmToken': FieldValue.delete(),
          });
        } on Object {
          // Profile may not exist yet or fcmToken already removed.
        }
      }
    } on Object catch (e) {
      debugPrint('FCM token save skipped: $e');
    }
  }

  /// Clears this device's push token and topic subscription on sign-out so a
  /// signed-out device never receives the previous account's messages.
  static Future<void> clearPushTokenOnSignOut() async {
    if (Firebase.apps.isEmpty) return;
    final user = FirebaseAuth.instance.currentUser;
    final uid = user?.uid;
    if (uid != null && user != null && !user.isAnonymous) {
      try {
        await FirebaseFirestore.instance
            .collection('user_push_tokens')
            .doc(uid)
            .set({
              'token': '',
              'updatedAt': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
      } on Object catch (e) {
        debugPrint('Push token clear skipped: $e');
      }
    }
    try {
      await FirebaseMessaging.instance
          .unsubscribeFromTopic(_adminTopic)
          .timeout(const Duration(seconds: 4));
    } on Object catch (e) {
      debugPrint('Topic unsubscribe skipped: $e');
    }
    try {
      await FirebaseMessaging.instance
          .deleteToken()
          .timeout(const Duration(seconds: 4));
    } on Object catch (e) {
      debugPrint('FCM deleteToken skipped: $e');
    }
    _cleanedLegacyProfileTokenUid = null;
  }

  static Future<bool> requestPermissions() async {
    await initialize();
    try {
      final androidImpl = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final androidGranted = await androidImpl?.requestNotificationsPermission();
      final iosImpl = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      final iosGranted = await iosImpl?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return (androidGranted ?? true) && (iosGranted ?? true);
    } on Object {
      return false;
    }
  }

  static Future<VocabNotificationPrefs> loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final modeIndex = prefs.getInt(_contentModeKey) ?? 2;
    final mode = VocabNotiContentMode
        .values[modeIndex.clamp(0, VocabNotiContentMode.values.length - 1)];
    return VocabNotificationPrefs(
      enabled: prefs.getBool(_enabledKey) ?? false,
      categoryIds: prefs.getStringList(_categoriesKey) ?? const [],
      contentMode: mode,
      startMinutes: prefs.getInt(_startMinutesKey) ?? 8 * 60,
      endMinutes: prefs.getInt(_endMinutesKey) ?? 20 * 60,
      dailyCount: (prefs.getInt(_dailyCountKey) ?? 3).clamp(1, 8),
    );
  }

  static Future<void> savePrefs(VocabNotificationPrefs value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, value.enabled);
    await prefs.setStringList(_categoriesKey, value.categoryIds);
    await prefs.setInt(_contentModeKey, value.contentMode.index);
    await prefs.setInt(_startMinutesKey, value.startMinutes);
    await prefs.setInt(_endMinutesKey, value.endMinutes);
    await prefs.setInt(_dailyCountKey, value.dailyCount);
  }

  static List<VocabItem> collectCandidateVocab({
    required List<MainCategory> categories,
    required List<String> selectedCategoryIds,
  }) {
    final items = <VocabItem>[];
    for (final cat in categories) {
      if (selectedCategoryIds.isNotEmpty &&
          !selectedCategoryIds.contains(cat.id)) {
        continue;
      }
      for (final sub in cat.subCategories) {
        if (sub.vocabList != null) {
          items.addAll(sub.vocabList!);
        }
      }
    }
    return items;
  }

  static ({String title, String body}) formatVocabMessage({
    required VocabItem item,
    required VocabNotiContentMode mode,
    required bool isMyanmar,
  }) {
    final word = isMyanmar ? item.paliMm : item.paliRoman;
    final translation = isMyanmar ? item.translateMm : item.translateEn;
    switch (mode) {
      case VocabNotiContentMode.wordOnly:
        return (
          title: isMyanmar ? 'နေ့စဉ် ပါဠိဝေါဟာရ' : 'Daily Pāḷi Word',
          body: word,
        );
      case VocabNotiContentMode.wordWithTranslation:
        return (title: word, body: translation);
      case VocabNotiContentMode.wordWithExample:
        final ex = item.example;
        if (ex == null) {
          return (title: word, body: translation);
        }
        final exPali = isMyanmar ? ex.paliMm : ex.paliRoman;
        final exTr = isMyanmar ? ex.translateMm : ex.translateEn;
        return (
          title: '$word — $translation',
          body: '$exPali\n$exTr',
        );
    }
  }

  /// Computes evenly spaced minute-of-day slots inside [startMinutes, endMinutes].
  static List<int> computeDailySlots({
    required int startMinutes,
    required int endMinutes,
    required int count,
  }) {
    final safeStart = startMinutes.clamp(0, 23 * 60 + 59);
    final safeEnd = endMinutes.clamp(safeStart, 23 * 60 + 59);
    final safeCount = count.clamp(1, 8);
    if (safeCount == 1 || safeEnd == safeStart) {
      return [safeStart];
    }
    final span = safeEnd - safeStart;
    return List.generate(safeCount, (i) {
      return safeStart + ((span * i) / (safeCount - 1)).round();
    });
  }

  static List<_VocabCandidate> _collectCandidateVocabWithMeta({
    required List<MainCategory> categories,
    required List<String> selectedCategoryIds,
  }) {
    final items = <_VocabCandidate>[];
    for (final cat in categories) {
      if (selectedCategoryIds.isNotEmpty &&
          !selectedCategoryIds.contains(cat.id)) {
        continue;
      }
      for (final sub in cat.subCategories) {
        final list = sub.vocabList;
        if (list == null) continue;
        for (final v in list) {
          items.add(
            _VocabCandidate(catId: cat.id, subTitleEn: sub.titleEn, item: v),
          );
        }
      }
    }
    return items;
  }

  static Future<void> rescheduleVocabNotifications({
    required List<MainCategory> categories,
    required bool isMyanmar,
  }) async {
    await initialize();
    for (var id = _vocabIdBase; id < _vocabIdBase + _maxScheduledVocabIds; id++) {
      try {
        await _plugin.cancel(id);
      } on Object {
        // Ignore in test environments
      }
    }

    final prefs = await loadPrefs();
    if (!prefs.enabled) return;

    var pool = _collectCandidateVocabWithMeta(
      categories: categories,
      selectedCategoryIds: prefs.categoryIds,
    );
    if (pool.isEmpty) return;

    if (prefs.contentMode == VocabNotiContentMode.wordWithExample) {
      final withEx = pool.where((c) => c.item.example != null).toList();
      if (withEx.isNotEmpty) pool = withEx;
    }

    final slots = computeDailySlots(
      startMinutes: prefs.startMinutes,
      endMinutes: prefs.endMinutes,
      count: prefs.dailyCount,
    );

    final rng = Random();
    final now = DateTime.now();
    final quietHours = await ChatLocalStore.getQuietHours();
    var nextId = _vocabIdBase;

    for (var dayOffset = 0; dayOffset < 5; dayOffset++) {
      final day = DateTime(now.year, now.month, now.day + dayOffset);
      for (final slotMin in slots) {
        if (nextId >= _vocabIdBase + _maxScheduledVocabIds) break;
        final scheduled = day.add(Duration(minutes: slotMin));
        if (!scheduled.isAfter(now)) continue;
        if (quietHours.isQuietAt(scheduled)) continue;
        final candidate = pool[rng.nextInt(pool.length)];
        final msg = formatVocabMessage(
          item: candidate.item,
          mode: prefs.contentMode,
          isMyanmar: isMyanmar,
        );
        final payload = VocabNotificationTarget(
          catId: candidate.catId,
          subTitleEn: candidate.subTitleEn,
          wordRoman: candidate.item.paliRoman,
        ).toPayloadJson();
        try {
          await _plugin.zonedSchedule(
            nextId++,
            msg.title,
            msg.body,
            tz.TZDateTime.from(scheduled, tz.local),
            NotificationDetails(
              android: AndroidNotificationDetails(
                _vocabChannelId,
                'Pāḷi Vocabulary Reminders',
                importance: Importance.defaultImportance,
                priority: Priority.defaultPriority,
                styleInformation: BigTextStyleInformation(msg.body),
              ),
              iOS: const DarwinNotificationDetails(),
            ),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: payload,
          );
        } on Object catch (e) {
          debugPrint('Schedule vocab noti error: $e');
        }
      }
    }
  }

  static Future<void> sendTestVocabNotification({
    required List<MainCategory> categories,
    required bool isMyanmar,
  }) async {
    await requestPermissions();
    final prefs = await loadPrefs();
    var pool = _collectCandidateVocabWithMeta(
      categories: categories,
      selectedCategoryIds: prefs.categoryIds,
    );
    if (pool.isEmpty) {
      pool = _collectCandidateVocabWithMeta(
        categories: categories,
        selectedCategoryIds: const [],
      );
    }
    if (pool.isEmpty) return;
    if (prefs.contentMode == VocabNotiContentMode.wordWithExample) {
      final withEx = pool.where((c) => c.item.example != null).toList();
      if (withEx.isNotEmpty) pool = withEx;
    }
    final candidate = pool[Random().nextInt(pool.length)];
    final msg = formatVocabMessage(
      item: candidate.item,
      mode: prefs.contentMode,
      isMyanmar: isMyanmar,
    );
    final payload = VocabNotificationTarget(
      catId: candidate.catId,
      subTitleEn: candidate.subTitleEn,
      wordRoman: candidate.item.paliRoman,
    ).toPayloadJson();
    await showImmediateNotification(
      id: 999,
      title: msg.title,
      body: msg.body,
      channelId: _vocabChannelId,
      channelName: 'Pāḷi Vocabulary Reminders',
      payload: payload,
    );
  }

  static Future<void> showImmediateNotification({
    required int id,
    required String title,
    required String body,
    String channelId = _vocabChannelId,
    String channelName = 'Pāḷi Vocabulary Reminders',
    String? payload,
  }) async {
    await initialize();
    try {
      await _plugin.show(
        id,
        title,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            channelName,
            importance: Importance.high,
            priority: Priority.high,
            styleInformation: BigTextStyleInformation(body),
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        payload: payload,
      );
    } on Object catch (e) {
      debugPrint('Show notification skipped: $e');
    }
  }

  static Stream<List<AdminAnnouncement>> watchAdminAnnouncements() {
    if (Firebase.apps.isEmpty) {
      return Stream.value(const []);
    }
    return FirebaseFirestore.instance
        .collection('admin_notifications')
        .where('active', isEqualTo: true)
        .orderBy('createdAt', descending: true)
        .limit(20)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map(AdminAnnouncement.fromFirestore)
              .where((a) => a.titleMm.isNotEmpty || a.titleEn.isNotEmpty)
              .toList(),
        );
  }

  static Stream<List<AdminAnnouncement>> watchAllAdminAnnouncements() {
    if (Firebase.apps.isEmpty) {
      return Stream.value(const []);
    }
    return FirebaseFirestore.instance
        .collection('admin_notifications')
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map(AdminAnnouncement.fromFirestore)
              .toList(),
        );
  }

  static Future<({String id, bool pushSent})> createAdminAnnouncement({
    required String titleMm,
    required String titleEn,
    required String bodyMm,
    required String bodyEn,
    bool sendPush = true,
  }) async {
    if (Firebase.apps.isEmpty) {
      throw StateError('Firebase is not initialized yet.');
    }
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final cleanTitleMm = titleMm.trim();
    final cleanTitleEn = titleEn.trim();
    final cleanBodyMm = bodyMm.trim();
    final cleanBodyEn = bodyEn.trim();
    if (cleanTitleMm.isEmpty && cleanTitleEn.isEmpty) {
      throw ArgumentError('At least one title (MM or EN) is required.');
    }
    String clip(String s, int max) => s.length > max ? s.substring(0, max) : s;
    final docRef = FirebaseFirestore.instance
        .collection('admin_notifications')
        .doc();
    await docRef.set({
      'titleMm': clip(cleanTitleMm, 120),
      'titleEn': clip(cleanTitleEn, 120),
      'bodyMm': clip(cleanBodyMm, 2000),
      'bodyEn': clip(cleanBodyEn, 2000),
      'active': true,
      'createdBy': ?uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    var pushSent = false;
    if (sendPush) {
      pushSent = await PushNotificationClient.notifyAnnouncementPublished(
        noticeId: docRef.id,
      );
    }
    return (id: docRef.id, pushSent: pushSent);
  }

  static Future<void> setAdminAnnouncementActive({
    required String id,
    required bool active,
  }) async {
    if (Firebase.apps.isEmpty || id.isEmpty) return;
    await FirebaseFirestore.instance
        .collection('admin_notifications')
        .doc(id)
        .update({
          'active': active,
          'updatedAt': FieldValue.serverTimestamp(),
        });
  }

  static Future<void> deleteAdminAnnouncement(String id) async {
    if (Firebase.apps.isEmpty || id.isEmpty) return;
    await FirebaseFirestore.instance
        .collection('admin_notifications')
        .doc(id)
        .delete();
  }

  static Future<Set<String>> getSeenAdminNoticeIds() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_seenAdminIdsKey) ?? const []).toSet();
  }

  static Future<void> markAdminNoticesSeen(Iterable<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    final current = (prefs.getStringList(_seenAdminIdsKey) ?? const []).toSet()
      ..addAll(ids);
    await prefs.setStringList(_seenAdminIdsKey, current.toList());
  }
}
