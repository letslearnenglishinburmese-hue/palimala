import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../firebase_options.dart';

enum ChatScope { publicRoom, directMessage, privateRoom }

enum PaliChatScript { myanmar, roman }

const List<String> kPaliReactionKeys = ['sadhu', 'like', 'helpful'];

class ChatRoomInfo {
  final String id;
  final String titleMm;
  final String titleEn;
  final String descriptionMm;
  final String descriptionEn;
  final IconData icon;

  const ChatRoomInfo({
    required this.id,
    required this.titleMm,
    required this.titleEn,
    required this.descriptionMm,
    required this.descriptionEn,
    required this.icon,
  });
}

class PaliQuickPhrase {
  final String pali;
  final String meaningMm;
  final String meaningEn;

  const PaliQuickPhrase({
    required this.pali,
    required this.meaningMm,
    required this.meaningEn,
  });
}

const List<ChatRoomInfo> kPaliChatRooms = [
  ChatRoomInfo(
    id: 'general',
    titleMm: 'ပါဠိစကားပြောခန်း',
    titleEn: 'Pāḷi Lounge',
    descriptionMm: 'နေ့စဉ်သုံး ပါဠိဝါကျတိုများဖြင့် အပြန်အလှန် နှုတ်ဆက်စကားပြောရန်',
    descriptionEn: 'Practice everyday Pāḷi greetings and short conversations',
    icon: Icons.forum_rounded,
  ),
  ChatRoomInfo(
    id: 'grammar',
    titleMm: 'သဒ္ဒါနှင့် ဝါကျအမေးအဖြေ',
    titleEn: 'Grammar Q&A',
    descriptionMm: 'ဝိဘတ်၊ အာချာတ်နှင့် ပါဠိဝါကျတည်ဆောက်ပုံများ မေးမြန်းဆွေးနွေးရန်',
    descriptionEn: 'Ask questions about declensions, verbs, and sentence structure',
    icon: Icons.school_rounded,
  ),
  ChatRoomInfo(
    id: 'dhamma',
    titleMm: 'ဓမ္မစာပေ ဆွေးနွေးခန်း',
    titleEn: 'Dhamma Study',
    descriptionMm: 'ပိဋကတ်စာပေနှင့် ဂါထာတော်များမှ ပါဠိအနက်အဓိပ္ပာယ် ဆွေးနွေးရန်',
    descriptionEn: 'Discuss Tipiṭaka verses and Dhamma vocabulary together',
    icon: Icons.menu_book_rounded,
  ),
];

const List<String> kPaliDiacritics = [
  'ā',
  'ī',
  'ū',
  'ṃ',
  'ṅ',
  'ñ',
  'ṭ',
  'ḍ',
  'ṇ',
  'ḷ',
];

const List<PaliQuickPhrase> kPaliQuickPhrases = [
  PaliQuickPhrase(
    pali: 'Namo Buddhāya',
    meaningMm: 'မြတ်စွာဘုရားအား ရှိခိုးပါ၏',
    meaningEn: 'Homage to the Buddha',
  ),
  PaliQuickPhrase(
    pali: 'Suvatthi hotu!',
    meaningMm: 'ချမ်းသာခြင်း ဖြစ်ပါစေ',
    meaningEn: 'May there be well-being!',
  ),
  PaliQuickPhrase(
    pali: 'Kacci nu kho te khamanīyaṃ?',
    meaningMm: 'နေကောင်းပါရဲ့လား',
    meaningEn: 'How are you / Is it bearable?',
  ),
  PaliQuickPhrase(
    pali: 'Āma, sukhaṃ.',
    meaningMm: 'ဟုတ်ကဲ့၊ ချမ်းသာပါ၏',
    meaningEn: 'Yes, I am well.',
  ),
  PaliQuickPhrase(
    pali: 'Sādhu! Sādhu!',
    meaningMm: 'သာဓု! သာဓု!',
    meaningEn: 'Well said! Excellent!',
  ),
  PaliQuickPhrase(
    pali: 'Anumodāmi.',
    meaningMm: 'ဝမ်းမြောက်ဝမ်းသာ သာဓုခေါ်ပါ၏',
    meaningEn: 'I rejoice in your merit.',
  ),
];

class PaliSentenceStarter {
  final String template;
  final String meaningMm;
  final String meaningEn;

  const PaliSentenceStarter({
    required this.template,
    required this.meaningMm,
    required this.meaningEn,
  });
}

const List<PaliSentenceStarter> kPaliSentenceStarters = [
  PaliSentenceStarter(
    template: 'Ahaṃ ... icchāmi.',
    meaningMm: 'ကျွန်ုပ်... လိုချင်ပါသည်',
    meaningEn: 'I want ...',
  ),
  PaliSentenceStarter(
    template: 'Kuto āgacchasi?',
    meaningMm: 'အဘယ်အရပ်မှ လာသနည်း?',
    meaningEn: 'Where do you come from?',
  ),
  PaliSentenceStarter(
    template: 'Ajja kiṃ karosi?',
    meaningMm: 'ယနေ့ ဘာလုပ်နေသနည်း?',
    meaningEn: 'What are you doing today?',
  ),
  PaliSentenceStarter(
    template: 'Kiṃ nāma tvaṃ?',
    meaningMm: 'သင့်အမည် အဘယ်နည်း?',
    meaningEn: 'What is your name?',
  ),
  PaliSentenceStarter(
    template: 'Mama nāma ... hoti.',
    meaningMm: 'ကျွန်ုပ်၏အမည်မှာ... ဖြစ်ပါသည်',
    meaningEn: 'My name is ...',
  ),
  PaliSentenceStarter(
    template: 'Kahaṃ vasasi?',
    meaningMm: 'အဘယ်အရပ်တွင် နေသနည်း?',
    meaningEn: 'Where do you live?',
  ),
  PaliSentenceStarter(
    template: 'Ahaṃ ... vasāmi.',
    meaningMm: 'ကျွန်ုပ်... တွင် နေပါသည်',
    meaningEn: 'I live in ...',
  ),
  PaliSentenceStarter(
    template: 'Pāḷibhāsaṃ sikkhāmi.',
    meaningMm: 'ပါဠိဘာသာကို သင်ယူနေပါသည်',
    meaningEn: 'I am learning Pāḷi.',
  ),
  PaliSentenceStarter(
    template: 'Idha āgacchatha.',
    meaningMm: 'ဤအရပ်သို့ ကြွလာပါ',
    meaningEn: 'Please come here.',
  ),
  PaliSentenceStarter(
    template: 'Kathaṃ hoti?',
    meaningMm: 'အခြေအနေ ဘယ်လိုရှိပါသလဲ?',
    meaningEn: 'How is it?',
  ),
  PaliSentenceStarter(
    template: 'Tumhe kacci khamanīyaṃ?',
    meaningMm: 'သင် နေကောင်းပါရဲ့လား?',
    meaningEn: 'Are you well / bearable?',
  ),
  PaliSentenceStarter(
    template: 'Sādhu, mitta!',
    meaningMm: 'ကောင်းပါပြီ မိတ်ဆွေ!',
    meaningEn: 'Very well, my friend!',
  ),
  PaliSentenceStarter(
    template: 'Tvaṃ kattha gacchasi?',
    meaningMm: 'သင် အဘယ်အရပ်သို့ သွားမည်နည်း?',
    meaningEn: 'Where are you going?',
  ),
  PaliSentenceStarter(
    template: 'Namo Buddhāya!',
    meaningMm: 'မြတ်စွာဘုရားအား ရှိခိုးပါ၏!',
    meaningEn: 'Homage to the Buddha!',
  ),
];

class DailyPaliPrompt {
  final String paliRoman;
  final String paliMm;
  final String meaningMm;
  final String meaningEn;
  final String starterPali;

  const DailyPaliPrompt({
    required this.paliRoman,
    required this.paliMm,
    required this.meaningMm,
    required this.meaningEn,
    required this.starterPali,
  });
}

const List<DailyPaliPrompt> kDailyPaliPrompts = [
  DailyPaliPrompt(
    paliRoman: 'Tumhe ajja kiṃ karotha?',
    paliMm: 'တုမှေ အဇ္ဇ ကိံ ကရောထ?',
    meaningMm: 'အသင်တို့ ယနေ့ ဘာလုပ်ကြသနည်း?',
    meaningEn: 'What are you doing today?',
    starterPali: 'Ahaṃ ajja ... karomi.',
  ),
  DailyPaliPrompt(
    paliRoman: 'Kacci nu kho te khamanīyaṃ, kacci yāpanīyaṃ?',
    paliMm: 'ကစ္စိ နု ခေါ တေ ခမနီယံ၊ ကစ္စိ ယာပနီယံ?',
    meaningMm: 'သင့်ကျန်းမာရေး ချမ်းသာစွာ မျှတပါရဲ့လား?',
    meaningEn: 'Is your health comfortable and well?',
    starterPali: 'Āma, me khamanīyaṃ, sukhaṃ hoti.',
  ),
  DailyPaliPrompt(
    paliRoman: 'Ajja kataraṃ Pāḷivākyaṃ uggaṇhasi?',
    paliMm: 'အဇ္ဇ ကတရံ ပါဠိဝါကျံ ဥဂ္ဂဏှသိ?',
    meaningMm: 'ယနေ့ အဘယ်ပါဠိဝါကျကို လေ့လာသင်ယူသနည်း?',
    meaningEn: 'Which Pāḷi sentence are you learning today?',
    starterPali: 'Ahaṃ ajja ... sikkhāmi.',
  ),
  DailyPaliPrompt(
    paliRoman: 'Tava gāmo vā nagaraṃ vā kīdisaṃ?',
    paliMm: 'တဝ ဂါမော ဝါ နဂရံ ဝါ ကီဒိသံ?',
    meaningMm: 'သင့်ရွာ သို့မဟုတ် မြို့သည် အဘယ်သို့ သဘောရှိသနည်း?',
    meaningEn: 'What is your village or city like?',
    starterPali: 'Mama nagaraṃ rammasundaraṃ hoti.',
  ),
  DailyPaliPrompt(
    paliRoman: 'Kuto tvaṃ āgacchasi, kattha ca gacchasi?',
    paliMm: 'ကုတော တွံ အာဂစ္ဆသိ၊ ကတ္ထ စ ဂစ္ဆသိ?',
    meaningMm: 'အဘယ်မှ လာ၍ အဘယ်သို့ သွားမည်နည်း?',
    meaningEn: 'Where do you come from and where are you going?',
    starterPali: 'Ahaṃ ... ito āgacchāmi, ... gacchāmi.',
  ),
  DailyPaliPrompt(
    paliRoman: 'Kasmā Pāḷibhāsaṃ sikkhituṃ icchasi?',
    paliMm: 'ကသ္မာ ပါဠိဘာသံ သိက္ခိတုံ ဣစ္ဆသိ?',
    meaningMm: 'အဘယ်ကြောင့် ပါဠိဘာသာကို သင်ယူလိုသနည်း?',
    meaningEn: 'Why do you wish to learn the Pāḷi language?',
    starterPali: 'Tipiṭakadhammaṃ jānituṃ Pāḷibhāsaṃ sikkhāmi.',
  ),
  DailyPaliPrompt(
    paliRoman: 'Ajja kiṃ kusalaṃ kammānaṃ akaresi?',
    paliMm: 'အဇ္ဇ ကိံ ကုသလံ ကမ္မာနံ အကရေသိ?',
    meaningMm: 'ယနေ့ အဘယ်ကုသိုလ်ကောင်းမှု ပြုခဲ့သနည်း?',
    meaningEn: 'What wholesome deed have you done today?',
    starterPali: 'Ahaṃ dānaṃ adāsiṃ / dhammaṃ asuṇiṃ.',
  ),
];

DailyPaliPrompt getTodayPaliPrompt() {
  final now = DateTime.now();
  final dayIndex = (now.year * 365 + now.month * 31 + now.day) % kDailyPaliPrompts.length;
  return kDailyPaliPrompts[dayIndex];
}

class DmRoomSummary {
  final String id;
  final List<String> participants;
  final Map<String, String> participantNames;
  final String initiatorUid;
  final String status;
  final String lastMessage;
  final DateTime lastMessageAt;

  const DmRoomSummary({
    required this.id,
    required this.participants,
    required this.participantNames,
    required this.initiatorUid,
    required this.status,
    required this.lastMessage,
    required this.lastMessageAt,
  });

  String otherUid(String myUid) =>
      participants.firstWhere((id) => id != myUid, orElse: () => myUid);

  String otherName(String myUid) {
    final other = otherUid(myUid);
    return participantNames[other] ?? 'Pāḷi Learner';
  }

  factory DmRoomSummary.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawParticipants = data['participants'] as List<dynamic>? ?? const [];
    final rawNames = data['participantNames'] as Map<String, dynamic>? ?? const {};
    final ts = data['lastMessageAt'];
    return DmRoomSummary(
      id: doc.id,
      participants: [for (final p in rawParticipants) p.toString()],
      participantNames: {
        for (final entry in rawNames.entries)
          entry.key: entry.value.toString(),
      },
      initiatorUid: (data['initiatorUid'] as String?) ?? '',
      status: (data['status'] as String?) ?? 'pending',
      lastMessage: (data['lastMessage'] as String?) ?? '',
      lastMessageAt: ts is Timestamp ? ts.toDate() : DateTime.now(),
    );
  }
}

class PrivateRoomSummary {
  final String code;
  final String name;
  final String ownerUid;
  final List<String> memberUids;
  final String lastMessage;
  final DateTime lastMessageAt;

  const PrivateRoomSummary({
    required this.code,
    required this.name,
    required this.ownerUid,
    required this.memberUids,
    required this.lastMessage,
    required this.lastMessageAt,
  });

  factory PrivateRoomSummary.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawMembers = data['memberUids'] as List<dynamic>? ?? const [];
    final ts = data['lastMessageAt'];
    return PrivateRoomSummary(
      code: doc.id,
      name: (data['name'] as String?) ?? 'Private Study Room',
      ownerUid: (data['ownerUid'] as String?) ?? '',
      memberUids: [for (final m in rawMembers) m.toString()],
      lastMessage: (data['lastMessage'] as String?) ?? '',
      lastMessageAt: ts is Timestamp ? ts.toDate() : DateTime.now(),
    );
  }
}

class ChatMessage {
  final String id;
  final String roomId;
  final String senderId;
  final String senderName;
  final String text;
  final DateTime createdAt;
  final DateTime? editedAt;
  final String? replyToId;
  final String? replyToSender;
  final String? replyToText;
  final bool isCorrection;
  final Map<String, List<String>> reactions;

  const ChatMessage({
    required this.id,
    required this.roomId,
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.createdAt,
    this.editedAt,
    this.replyToId,
    this.replyToSender,
    this.replyToText,
    this.isCorrection = false,
    this.reactions = const {},
  });

  factory ChatMessage.fromFirestore(
    String roomId,
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final ts = data['createdAt'];
    final editedTs = data['editedAt'];
    final rawReactions = data['reactions'] as Map<String, dynamic>?;
    final parsedReactions = <String, List<String>>{};
    if (rawReactions != null) {
      for (final entry in rawReactions.entries) {
        if (!kPaliReactionKeys.contains(entry.key)) continue;
        final list = entry.value;
        if (list is List) {
          parsedReactions[entry.key] = [for (final u in list) u.toString()];
        }
      }
    }
    return ChatMessage(
      id: doc.id,
      roomId: roomId,
      senderId: (data['senderId'] as String?) ?? '',
      senderName: (data['senderName'] as String?) ?? 'Pāḷi Learner',
      text: (data['text'] as String?) ?? '',
      createdAt: ts is Timestamp ? ts.toDate() : DateTime.now(),
      editedAt: editedTs is Timestamp ? editedTs.toDate() : null,
      replyToId: data['replyToId'] as String?,
      replyToSender: data['replyToSender'] as String?,
      replyToText: data['replyToText'] as String?,
      isCorrection: (data['isCorrection'] as bool?) ?? false,
      reactions: parsedReactions,
    );
  }
}

class PaliChatService {
  static const _displayNameKey = 'pali_chat_display_name';
  static const _blockedUidsKey = 'pali_chat_blocked_uids';
  static const _allowDmKey = 'pali_chat_allow_dm';
  static const _preferredScriptKey = 'pali_chat_preferred_script';
  static const _paliLevelKey = 'pali_chat_level';
  static const _avatarColorKey = 'pali_chat_avatar_color';
  static const _bioKey = 'pali_chat_bio';
  static const _allowedRoomIds = {'general', 'grammar', 'dhamma'};
  static const _privateCodeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static Future<bool>? _firebaseInitialization;

  static String buildDmRoomId(String uidA, String uidB) {
    final sorted = [uidA, uidB]..sort();
    return 'dm_${sorted[0]}_${sorted[1]}';
  }

  static bool isValidPrivateCode(String code) =>
      RegExp(r'^[A-Z0-9]{6}$').hasMatch(code.trim().toUpperCase());

  static CollectionReference<Map<String, dynamic>> _messagesCollection(
    FirebaseFirestore firestore,
    ChatScope scope,
    String roomId,
  ) {
    return switch (scope) {
      ChatScope.publicRoom => firestore
          .collection('chat_rooms')
          .doc(roomId)
          .collection('messages'),
      ChatScope.directMessage => firestore
          .collection('dm_rooms')
          .doc(roomId)
          .collection('messages'),
      ChatScope.privateRoom => firestore
          .collection('private_rooms')
          .doc(roomId)
          .collection('messages'),
    };
  }

  static void _validateRoomAccess(ChatScope scope, String roomId) {
    switch (scope) {
      case ChatScope.publicRoom:
        if (!_allowedRoomIds.contains(roomId)) {
          throw ArgumentError.value(roomId, 'roomId');
        }
      case ChatScope.directMessage:
        if (!roomId.startsWith('dm_') || roomId.length < 7) {
          throw ArgumentError.value(roomId, 'roomId');
        }
      case ChatScope.privateRoom:
        if (!isValidPrivateCode(roomId)) {
          throw ArgumentError.value(roomId, 'roomId');
        }
    }
  }

  static bool get isFirebaseReady => Firebase.apps.isNotEmpty;

  static Future<bool> ensureFirebaseInitialized() async {
    if (Firebase.apps.isNotEmpty) return true;
    final pending = _firebaseInitialization;
    if (pending != null) return pending;
    final initialization = Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ).then((_) => Firebase.apps.isNotEmpty).catchError((Object error) {
      // Another entry point may have initialized Firebase at the same time.
      if (Firebase.apps.isNotEmpty) return true;
      throw error;
    });
    _firebaseInitialization = initialization;
    try {
      return await initialization;
    } finally {
      if (identical(_firebaseInitialization, initialization) &&
          Firebase.apps.isEmpty) {
        _firebaseInitialization = null;
      }
    }
  }

  static String? get currentUid {
    if (!isFirebaseReady) return null;
    return FirebaseAuth.instance.currentUser?.uid;
  }

  static Future<bool> getAllowDm() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_allowDmKey) ?? true;
  }

  static Future<PaliChatScript> getPreferredScript({
    bool defaultMyanmar = true,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_preferredScriptKey);
    if (raw == 'roman') return PaliChatScript.roman;
    if (raw == 'myanmar') return PaliChatScript.myanmar;
    return defaultMyanmar ? PaliChatScript.myanmar : PaliChatScript.roman;
  }

  static Future<void> setPreferredScript(PaliChatScript script) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _preferredScriptKey,
      script == PaliChatScript.roman ? 'roman' : 'myanmar',
    );
  }

  static Future<String> getSavedPaliLevel() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_paliLevelKey) ?? 'beginner';
  }

  static Future<void> setSavedPaliLevel(String level) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_paliLevelKey, level);
  }

  static Future<int?> getSavedAvatarColor() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_avatarColorKey);
  }

  static Future<void> setSavedAvatarColor(int? colorValue) async {
    final prefs = await SharedPreferences.getInstance();
    if (colorValue == null) {
      await prefs.remove(_avatarColorKey);
    } else {
      await prefs.setInt(_avatarColorKey, colorValue);
    }
  }

  static Future<String?> getSavedBio() async {
    final prefs = await SharedPreferences.getInstance();
    final bio = prefs.getString(_bioKey)?.trim();
    return (bio == null || bio.isEmpty) ? null : bio;
  }

  static Future<void> setSavedBio(String bio) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = bio.trim();
    if (trimmed.isEmpty) {
      await prefs.remove(_bioKey);
    } else {
      await prefs.setString(_bioKey, trimmed);
    }
  }

  static Future<void> setAllowDm(bool allow) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_allowDmKey, allow);
    if (isFirebaseReady) {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final name = await getSavedDisplayName() ?? user.displayName ?? 'Pāḷi Learner';
        try {
          await FirebaseFirestore.instance.collection('users').doc(user.uid).set(
            {
              'displayName': name,
              'allowDm': allow,
              'updatedAt': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true),
          );
        } catch (_) {}
      }
    }
  }

  static Future<String?> getSavedDisplayName() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString(_displayNameKey)?.trim();
    return (name == null || name.isEmpty) ? null : name;
  }

  static Future<void> setSavedDisplayName(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.length > 80) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_displayNameKey, trimmed);
    if (isFirebaseReady) {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        try {
          await user.updateDisplayName(trimmed);
          await FirebaseFirestore.instance.collection('users').doc(user.uid).set(
            {
              'displayName': trimmed,
              'updatedAt': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true),
          );
        } catch (_) {}
      }
    }
  }

  static Future<User?> ensureSignedIn({String? preferredName}) async {
    await ensureFirebaseInitialized();
    final auth = FirebaseAuth.instance;
    var user = auth.currentUser;
    if (user == null) {
      final cred = await auth.signInAnonymously();
      user = cred.user;
    }
    if (preferredName != null && preferredName.trim().isNotEmpty) {
      await setSavedDisplayName(preferredName);
    }
    return user;
  }

  static Stream<List<ChatMessage>> watchMessages(
    String roomId, {
    ChatScope scope = ChatScope.publicRoom,
    int limit = 60,
  }) {
    _validateRoomAccess(scope, roomId);
    if (!isFirebaseReady) {
      return Stream.value(const <ChatMessage>[]);
    }
    return _messagesCollection(FirebaseFirestore.instance, scope, roomId)
        .orderBy('createdAt', descending: false)
        .limitToLast(limit)
        .snapshots()
        .map(
          (snap) => [
            for (final doc in snap.docs) ChatMessage.fromFirestore(roomId, doc),
          ],
        );
  }

  static Stream<List<DmRoomSummary>> watchMyDmRooms() {
    final uid = currentUid;
    if (!isFirebaseReady || uid == null) {
      return Stream.value(const <DmRoomSummary>[]);
    }
    return FirebaseFirestore.instance
        .collection('dm_rooms')
        .where('participants', arrayContains: uid)
        .snapshots()
        .map((snap) {
          final rooms = [
            for (final doc in snap.docs) DmRoomSummary.fromFirestore(doc),
          ]..sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
          return rooms;
        });
  }

  static Stream<List<PrivateRoomSummary>> watchMyPrivateRooms() {
    final uid = currentUid;
    if (!isFirebaseReady || uid == null) {
      return Stream.value(const <PrivateRoomSummary>[]);
    }
    return FirebaseFirestore.instance
        .collection('private_rooms')
        .where('memberUids', arrayContains: uid)
        .snapshots()
        .map((snap) {
          final rooms = [
            for (final doc in snap.docs) PrivateRoomSummary.fromFirestore(doc),
          ]..sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
          return rooms;
        });
  }

  static Future<void> respondToDmRequest({
    required String dmId,
    required bool accept,
  }) async {
    if (!isFirebaseReady) return;
    await ensureSignedIn();
    await FirebaseFirestore.instance.collection('dm_rooms').doc(dmId).update({
      'status': accept ? 'accepted' : 'declined',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<PrivateRoomSummary> createPrivateRoom(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.length > 60) {
      throw ArgumentError.value(name, 'name', 'Room name must be 1-60 chars.');
    }
    final user = await ensureSignedIn();
    if (user == null) {
      throw StateError('Unable to authenticate user.');
    }
    final rng = Random.secure();
    final firestore = FirebaseFirestore.instance;
    for (var attempt = 0; attempt < 5; attempt++) {
      final code = List.generate(
        6,
        (_) => _privateCodeAlphabet[rng.nextInt(_privateCodeAlphabet.length)],
      ).join();
      final ref = firestore.collection('private_rooms').doc(code);
      final existing = await ref.get();
      if (existing.exists) continue;
      await ref.set({
        'name': trimmed,
        'ownerUid': user.uid,
        'memberUids': [user.uid],
        'createdAt': FieldValue.serverTimestamp(),
        'lastMessage': '',
        'lastMessageAt': FieldValue.serverTimestamp(),
      });
      return PrivateRoomSummary(
        code: code,
        name: trimmed,
        ownerUid: user.uid,
        memberUids: [user.uid],
        lastMessage: '',
        lastMessageAt: DateTime.now(),
      );
    }
    throw StateError('Could not allocate a unique room code.');
  }

  static Future<PrivateRoomSummary> joinPrivateRoom(String rawCode) async {
    final code = rawCode.trim().toUpperCase();
    if (!isValidPrivateCode(code)) {
      throw ArgumentError.value(rawCode, 'code', 'Invalid 6-character code.');
    }
    final user = await ensureSignedIn();
    if (user == null) {
      throw StateError('Unable to authenticate user.');
    }
    final firestore = FirebaseFirestore.instance;
    final ref = firestore.collection('private_rooms').doc(code);
    return firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) {
        throw StateError('Private room not found.');
      }
      final summary = PrivateRoomSummary.fromFirestore(snap);
      if (!summary.memberUids.contains(user.uid)) {
        if (summary.memberUids.length >= 20) {
          throw StateError('Private room is full.');
        }
        tx.update(ref, {
          'memberUids': FieldValue.arrayUnion([user.uid]),
        });
      }
      return summary;
    });
  }

  static Future<void> leavePrivateRoom(String code) async {
    if (!isFirebaseReady) return;
    final uid = currentUid;
    if (uid == null) return;
    final ref = FirebaseFirestore.instance
        .collection('private_rooms')
        .doc(code.trim().toUpperCase());
    final snap = await ref.get();
    if (!snap.exists) return;
    final summary = PrivateRoomSummary.fromFirestore(snap);
    if (summary.ownerUid == uid) {
      await ref.delete();
    } else {
      await ref.update({
        'memberUids': FieldValue.arrayRemove([uid]),
      });
    }
  }

  static Future<void> sendMessage({
    required String roomId,
    required String text,
    ChatScope scope = ChatScope.publicRoom,
    String? senderNameOverride,
    ChatMessage? replyTo,
    bool isCorrection = false,
    String? dmTargetUid,
    String? dmTargetName,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    if (trimmed.length > 1000) {
      throw ArgumentError.value(
        text,
        'text',
        'Maximum message length is 1,000 characters.',
      );
    }
    _validateRoomAccess(scope, roomId);
    final displayName = senderNameOverride?.trim();
    if (displayName != null && displayName.length > 80) {
      throw ArgumentError.value(senderNameOverride, 'senderNameOverride');
    }
    final user = await ensureSignedIn(preferredName: senderNameOverride);
    if (user == null) {
      throw StateError('Unable to authenticate user.');
    }
    final savedName = await getSavedDisplayName();
    final senderName =
        senderNameOverride?.trim().isNotEmpty == true
            ? senderNameOverride!.trim()
            : (savedName ?? user.displayName ?? 'Pāḷi Learner');

    final firestore = FirebaseFirestore.instance;
    final rateLimitRef = firestore.collection('chat_rate_limits').doc(user.uid);
    final messageRef = _messagesCollection(firestore, scope, roomId).doc();
    final dmRef = scope == ChatScope.directMessage
        ? firestore.collection('dm_rooms').doc(roomId)
        : null;
    final privateRef = scope == ChatScope.privateRoom
        ? firestore.collection('private_rooms').doc(roomId)
        : null;

    await firestore.runTransaction((transaction) async {
      final rateLimit = await transaction.get(rateLimitRef);
      final lastMessageAt = rateLimit.data()?['lastMessageAt'];
      if (lastMessageAt is Timestamp &&
          DateTime.now().difference(lastMessageAt.toDate()) <
              const Duration(seconds: 2)) {
        throw const ChatRateLimitException();
      }

      if (dmRef != null) {
        final dmSnap = await transaction.get(dmRef);
        final preview = trimmed.length > 120
            ? '${trimmed.substring(0, 120)}…'
            : trimmed;
        if (!dmSnap.exists) {
          if (dmTargetUid == null || dmTargetUid.isEmpty) {
            throw StateError('Target user is required to start a DM.');
          }
          final sorted = [user.uid, dmTargetUid]..sort();
          transaction.set(dmRef, {
            'participants': sorted,
            'participantNames': {
              user.uid: senderName,
              dmTargetUid: (dmTargetName ?? 'Pāḷi Learner').trim(),
            },
            'initiatorUid': user.uid,
            'status': 'pending',
            'lastMessage': preview,
            'lastMessageAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        } else {
          final dmData = dmSnap.data() ?? const <String, dynamic>{};
          if (dmData['status'] == 'declined') {
            throw StateError('This direct message request was declined.');
          }
          transaction.update(dmRef, {
            'lastMessage': preview,
            'lastMessageAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      }

      if (privateRef != null) {
        final preview = trimmed.length > 120
            ? '${trimmed.substring(0, 120)}…'
            : trimmed;
        transaction.update(privateRef, {
          'lastMessage': preview,
          'lastMessageAt': FieldValue.serverTimestamp(),
        });
      }

      transaction.set(rateLimitRef, {
        'lastMessageAt': FieldValue.serverTimestamp(),
      });
      transaction.set(messageRef, {
        'senderId': user.uid,
        'senderName': senderName,
        'text': trimmed,
        'createdAt': FieldValue.serverTimestamp(),
        'expireAt': Timestamp.fromDate(
          DateTime.now().add(const Duration(days: 30)),
        ),
        if (replyTo != null) 'replyToId': replyTo.id,
        if (replyTo != null) 'replyToSender': replyTo.senderName,
        if (replyTo != null) 'replyToText': replyTo.text,
        'isCorrection': isCorrection,
      });
    });
  }

  static Future<void> editMessage({
    required String roomId,
    required String messageId,
    required String newText,
    ChatScope scope = ChatScope.publicRoom,
  }) async {
    if (!isFirebaseReady) return;
    _validateRoomAccess(scope, roomId);
    final trimmed = newText.trim();
    if (trimmed.isEmpty || trimmed.length > 1000) {
      throw ArgumentError.value(newText, 'newText');
    }
    await _messagesCollection(FirebaseFirestore.instance, scope, roomId)
        .doc(messageId)
        .update({
          'text': trimmed,
          'editedAt': FieldValue.serverTimestamp(),
        });
  }

  static Future<void> toggleReaction({
    required String roomId,
    required String messageId,
    required String reactionKey,
    ChatScope scope = ChatScope.publicRoom,
  }) async {
    if (!isFirebaseReady) return;
    _validateRoomAccess(scope, roomId);
    if (!kPaliReactionKeys.contains(reactionKey)) {
      throw ArgumentError.value(reactionKey, 'reactionKey');
    }
    final user = await ensureSignedIn();
    if (user == null) return;
    final firestore = FirebaseFirestore.instance;
    final ref = _messagesCollection(firestore, scope, roomId).doc(messageId);
    await firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) return;
      final data = snap.data() ?? const <String, dynamic>{};
      final rawReactions =
          Map<String, dynamic>.from(data['reactions'] as Map? ?? const {});
      final currentList = List<String>.from(
        (rawReactions[reactionKey] as List?)?.map((e) => e.toString()) ??
            const [],
      );
      if (currentList.contains(user.uid)) {
        currentList.remove(user.uid);
      } else {
        currentList.add(user.uid);
      }
      if (currentList.isEmpty) {
        rawReactions.remove(reactionKey);
      } else {
        rawReactions[reactionKey] = currentList;
      }
      tx.update(ref, {'reactions': rawReactions});
    });
  }

  static Future<void> deleteMessage({
    required String roomId,
    required String messageId,
    ChatScope scope = ChatScope.publicRoom,
  }) async {
    if (!isFirebaseReady) return;
    _validateRoomAccess(scope, roomId);
    await _messagesCollection(FirebaseFirestore.instance, scope, roomId)
        .doc(messageId)
        .delete();
  }

  static Future<Set<String>> getBlockedUserIds() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_blockedUidsKey) ?? const []).toSet();
  }

  static Future<void> blockUser(String uid) async {
    if (uid.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final current = (prefs.getStringList(_blockedUidsKey) ?? const []).toSet();
    current.add(uid);
    await prefs.setStringList(_blockedUidsKey, current.toList());
  }

  static Future<void> unblockUser(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final current = (prefs.getStringList(_blockedUidsKey) ?? const []).toSet();
    current.remove(uid);
    await prefs.setStringList(_blockedUidsKey, current.toList());
  }

  static Future<void> reportMessage({
    required String roomId,
    required ChatMessage message,
    required String reason,
  }) async {
    if (!isFirebaseReady) return;
    if (!_allowedRoomIds.contains(roomId)) {
      throw ArgumentError.value(roomId, 'roomId');
    }
    if (reason.trim().isEmpty || reason.trim().length > 120) {
      throw ArgumentError.value(reason, 'reason');
    }
    final user = await ensureSignedIn();
    await FirebaseFirestore.instance.collection('chat_reports').add({
      'roomId': roomId,
      'messageId': message.id,
      'reportedUid': message.senderId,
      'messageText': message.text,
      'reason': reason,
      'reporterUid': user?.uid ?? '',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}

class ChatRateLimitException implements Exception {
  const ChatRateLimitException();
}
