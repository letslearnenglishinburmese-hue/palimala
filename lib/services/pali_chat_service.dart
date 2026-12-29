import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../firebase_options.dart';
import 'learning_stats_service.dart';
import 'notification_service.dart';
import 'push_notification_client.dart';

enum ChatScope { publicRoom, directMessage, privateRoom }

enum PaliChatScript { myanmar, roman }

class ChatUserSettings {
  final bool showOnlineStatus;
  final bool sendReadReceipts;
  final double chatFontScale;
  final String chatWallpaper;
  final bool liveScriptPreview;
  final bool mutePublicRoom;

  const ChatUserSettings({
    this.showOnlineStatus = true,
    this.sendReadReceipts = true,
    this.chatFontScale = 1.0,
    this.chatWallpaper = 'default',
    this.liveScriptPreview = false,
    this.mutePublicRoom = false,
  });

  ChatUserSettings copyWith({
    bool? showOnlineStatus,
    bool? sendReadReceipts,
    double? chatFontScale,
    String? chatWallpaper,
    bool? liveScriptPreview,
    bool? mutePublicRoom,
  }) {
    return ChatUserSettings(
      showOnlineStatus: showOnlineStatus ?? this.showOnlineStatus,
      sendReadReceipts: sendReadReceipts ?? this.sendReadReceipts,
      chatFontScale: chatFontScale ?? this.chatFontScale,
      chatWallpaper: chatWallpaper ?? this.chatWallpaper,
      liveScriptPreview: liveScriptPreview ?? this.liveScriptPreview,
      mutePublicRoom: mutePublicRoom ?? this.mutePublicRoom,
    );
  }
}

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

const Map<String, IconData> kPaliAvatarIcons = {
  'lotus': Icons.spa_rounded,
  'dhamma': Icons.brightness_7_rounded,
  'book': Icons.auto_stories_rounded,
  'leaf': Icons.eco_rounded,
  'pagoda': Icons.temple_buddhist_rounded,
  'star': Icons.auto_awesome_rounded,
};

const Map<String, List<Color>> kPaliCoverThemes = {
  'saffron': [Color(0xFF7A2818), Color(0xFFC26D2E)],
  'emerald': [Color(0xFF0E4D41), Color(0xFF2B8A72)],
  'indigo': [Color(0xFF1F2D63), Color(0xFF4763B8)],
  'rose': [Color(0xFF6B2246), Color(0xFFB84D7B)],
};

const List<String> kPaliInterestTags = [
  'conversation',
  'grammar',
  'dhamma',
  'tipitaka',
  'pronunciation',
  'translation',
];

const List<String> kChatWallpaperThemes = [
  'cream',
  'emerald',
  'saffron',
  'midnight',
];

const List<String> kPaliUserRoles = [
  'bhikkhu',
  'samanera',
  'silashin',
  'upasaka',
  'upasika',
  'unspecified',
];

const List<String> kPaliLearningGoals = [
  'conversation',
  'tipitaka',
  'grammar',
  'exam',
  'friends',
];

const List<int> kPaliDailyGoalOptions = [5, 15, 30];

bool isMonasticRole(String role) =>
    role == 'bhikkhu' || role == 'samanera' || role == 'silashin';

const int kLevelExamCooldownDays = 30;

class PaliRankMeta {
  final String id;
  final int tier; // 1..6
  final String titleMm;
  final String titleEn;
  final int colorValue;
  final IconData icon;
  final bool canPublishPosts;

  const PaliRankMeta({
    required this.id,
    required this.tier,
    required this.titleMm,
    required this.titleEn,
    required this.colorValue,
    required this.icon,
    this.canPublishPosts = false,
  });

  String label(bool isMyanmar) => isMyanmar ? titleMm : titleEn;
}

const List<PaliRankMeta> kPaliRanks = [
  PaliRankMeta(
    id: 'vidu',
    tier: 1,
    titleMm: 'ဝိဒူ',
    titleEn: 'Vidū',
    colorValue: 0xFF0D9488,
    icon: Icons.spa_rounded,
  ),
  PaliRankMeta(
    id: 'mahavidu',
    tier: 2,
    titleMm: 'မဟာဝိဒူ',
    titleEn: 'Mahāvidū',
    colorValue: 0xFF0284C7,
    icon: Icons.auto_stories_rounded,
  ),
  PaliRankMeta(
    id: 'aggamahavidu',
    tier: 3,
    titleMm: 'အဂ္ဂမဟာဝိဒူ',
    titleEn: 'Aggamahāvidū',
    colorValue: 0xFF4338CA,
    icon: Icons.school_rounded,
  ),
  PaliRankMeta(
    id: 'pandita',
    tier: 4,
    titleMm: 'ပဏ္ဍိတ',
    titleEn: 'Paṇḍita',
    colorValue: 0xFF7E22CE,
    icon: Icons.psychology_rounded,
  ),
  PaliRankMeta(
    id: 'mahapandita',
    tier: 5,
    titleMm: 'မဟာပဏ္ဍိတ',
    titleEn: 'Mahāpaṇḍita',
    colorValue: 0xFFB45309,
    icon: Icons.workspace_premium_rounded,
    canPublishPosts: true,
  ),
  PaliRankMeta(
    id: 'aggamahapandita',
    tier: 6,
    titleMm: 'အဂ္ဂမဟာပဏ္ဍိတ',
    titleEn: 'Aggamahāpaṇḍita',
    colorValue: 0xFF9F1239,
    icon: Icons.military_tech_rounded,
    canPublishPosts: true,
  ),
];

/// Normalizes legacy 3-tier levels (`beginner`, `intermediate`, `advanced`)
/// into the canonical 6-rank scholar system seamlessly.
String normalizePaliLevel(String? raw) {
  return switch (raw?.trim().toLowerCase()) {
    'vidu' || 'beginner' => 'vidu',
    'mahavidu' => 'mahavidu',
    'aggamahavidu' || 'intermediate' => 'aggamahavidu',
    'pandita' => 'pandita',
    'mahapandita' || 'advanced' => 'mahapandita',
    'aggamahapandita' => 'aggamahapandita',
    _ => 'vidu',
  };
}

PaliRankMeta paliRankMeta(String? raw) {
  final normalized = normalizePaliLevel(raw);
  return kPaliRanks.firstWhere(
    (r) => r.id == normalized,
    orElse: () => kPaliRanks.first,
  );
}

int paliRankIndex(String? raw) => paliRankMeta(raw).tier - 1;

PaliRankMeta? nextPaliRank(String? raw) {
  final idx = paliRankIndex(raw);
  if (idx + 1 >= kPaliRanks.length) return null;
  return kPaliRanks[idx + 1];
}

bool canLevelPublishPaliPost(String? raw) => paliRankMeta(raw).canPublishPosts;

class PaliPostEligibility {
  final bool canPost;
  final String reason; // 'qualified' | 'beginner_locked' | 'daily_limit' | 'signed_out'
  final String paliLevel;
  final bool isTeacher;
  final bool isAdmin;
  final bool isSuperAdmin;
  final int usedToday;
  final int dailyLimit;

  const PaliPostEligibility({
    required this.canPost,
    required this.reason,
    required this.paliLevel,
    required this.isTeacher,
    required this.isAdmin,
    required this.isSuperAdmin,
    required this.usedToday,
    required this.dailyLimit,
  });

  bool get isUnlimited => isAdmin || isSuperAdmin;
  int get remainingToday =>
      isUnlimited ? 999 : (dailyLimit - usedToday).clamp(0, dailyLimit);
}

class PaliMoment {
  final String id;
  final String authorId;
  final String authorName;
  final String? authorAvatarIcon;
  final int? authorAvatarColor;
  final String authorLevel;
  final String? authorRole; // 'super_admin' | 'admin' | 'teacher' | null
  final String title;
  final String text;
  final String? imageUrl;
  final String translation;
  final String tag;
  final String visibility; // 'public' | 'friends'
  final List<String> likes;
  final int commentCount;
  final bool isFeatured;
  final bool needsCorrection;
  final String? acceptedCommentId;
  final DateTime createdAt;
  final DateTime? editedAt;

  const PaliMoment({
    required this.id,
    required this.authorId,
    required this.authorName,
    this.authorAvatarIcon,
    this.authorAvatarColor,
    this.authorLevel = 'vidu',
    this.authorRole,
    this.title = '',
    required this.text,
    this.imageUrl,
    this.translation = '',
    this.tag = 'daily',
    this.visibility = 'public',
    this.likes = const [],
    this.commentCount = 0,
    this.isFeatured = false,
    this.needsCorrection = false,
    this.acceptedCommentId,
    required this.createdAt,
    this.editedAt,
  });

  factory PaliMoment.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final ts = data['createdAt'];
    final editedTs = data['editedAt'];
    final rawLikes = data['likes'] as List<dynamic>? ?? const [];
    return PaliMoment(
      id: doc.id,
      authorId: (data['authorId'] as String?) ?? '',
      authorName: (data['authorName'] as String?) ?? 'Pāḷi Learner',
      authorAvatarIcon: data['authorAvatarIcon'] as String?,
      authorAvatarColor: data['authorAvatarColor'] as int?,
      authorLevel: normalizePaliLevel(data['authorLevel'] as String?),
      authorRole: data['authorRole'] as String?,
      title: (data['title'] as String?) ?? '',
      text: (data['text'] as String?) ?? '',
      imageUrl: data['imageUrl'] as String?,
      translation: (data['translation'] as String?) ?? '',
      tag: (data['tag'] as String?) ?? 'daily',
      visibility: (data['visibility'] as String?) ?? 'public',
      likes: [for (final l in rawLikes) l.toString()],
      commentCount: (data['commentCount'] as int?) ?? 0,
      isFeatured: (data['isFeatured'] as bool?) ?? false,
      needsCorrection: (data['needsCorrection'] as bool?) ?? false,
      acceptedCommentId: data['acceptedCommentId'] as String?,
      createdAt: ts is Timestamp ? ts.toDate() : DateTime.now(),
      editedAt: editedTs is Timestamp ? editedTs.toDate() : null,
    );
  }
}

class PaliMomentComment {
  final String id;
  final String authorId;
  final String authorName;
  final String? authorRole;
  final String text;
  final bool isCorrection;
  final String? replyToCommentId;
  final String? replyToAuthorId;
  final String? replyToName;
  final List<String> likes;
  final DateTime createdAt;
  final DateTime? editedAt;

  const PaliMomentComment({
    required this.id,
    required this.authorId,
    required this.authorName,
    this.authorRole,
    required this.text,
    this.isCorrection = false,
    this.replyToCommentId,
    this.replyToAuthorId,
    this.replyToName,
    this.likes = const <String>[],
    required this.createdAt,
    this.editedAt,
  });

  factory PaliMomentComment.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final ts = data['createdAt'];
    final editTs = data['editedAt'];
    final rawLikes = data['likes'];
    return PaliMomentComment(
      id: doc.id,
      authorId: (data['authorId'] as String?) ?? '',
      authorName: (data['authorName'] as String?) ?? 'Pāḷi Learner',
      authorRole: data['authorRole'] as String?,
      text: (data['text'] as String?) ?? '',
      isCorrection: (data['isCorrection'] as bool?) ?? false,
      replyToCommentId: data['replyToCommentId'] as String?,
      replyToAuthorId: data['replyToAuthorId'] as String?,
      replyToName: data['replyToName'] as String?,
      likes: rawLikes is List
          ? [for (final item in rawLikes) item.toString()]
          : const <String>[],
      createdAt: ts is Timestamp ? ts.toDate() : DateTime.now(),
      editedAt: editTs is Timestamp ? editTs.toDate() : null,
    );
  }
}

/// Lightweight snapshot of a user's avatar photo, online status, and last seen.
class UserPresenceInfo {
  final String? avatarPhotoUrl;
  final String? avatarIcon;
  final int? avatarColor;
  final bool isOnline;
  final DateTime? lastSeen;

  const UserPresenceInfo({
    this.avatarPhotoUrl,
    this.avatarIcon,
    this.avatarColor,
    this.isOnline = false,
    this.lastSeen,
  });

  bool get isActivelyOnline =>
      isOnline &&
      lastSeen != null &&
      DateTime.now().difference(lastSeen!) < const Duration(minutes: 5);
}

class PublicUserProfile {
  final String uid;
  final String displayName;
  final String paliLevel;
  final String bio;
  final int? avatarColor;
  final String? avatarIcon;
  final String? avatarPhotoUrl;
  final String coverTheme;
  final List<String> interests;
  final String userRole;
  final int? age;
  final int? vassa;
  final int? profileCreatedYear;
  final bool showPersonalInfo;
  final bool profilePublic;
  final List<String> learningGoals;
  final int dailyGoalMinutes;
  final bool onboardingCompleted;
  final int streakDays;
  final int xp;
  final bool allowDm;
  final bool isOnline;
  final bool isTeacher;
  final DateTime? lastSeen;
  final DateTime? lastExamAt;
  final DateTime? rankAwardedAt;
  final List<String> followingUids;

  bool get isActivelyOnline =>
      isOnline &&
      lastSeen != null &&
      DateTime.now().difference(lastSeen!) < const Duration(minutes: 5);

  const PublicUserProfile({
    required this.uid,
    required this.displayName,
    this.paliLevel = 'vidu',
    this.bio = '',
    this.avatarColor,
    this.avatarIcon,
    this.avatarPhotoUrl,
    this.coverTheme = 'saffron',
    this.interests = const [],
    this.userRole = 'unspecified',
    this.age,
    this.vassa,
    this.profileCreatedYear,
    this.showPersonalInfo = true,
    this.profilePublic = true,
    this.learningGoals = const [],
    this.dailyGoalMinutes = 15,
    this.onboardingCompleted = false,
    this.streakDays = 0,
    this.xp = 0,
    this.allowDm = true,
    this.isOnline = false,
    this.isTeacher = false,
    this.lastSeen,
    this.lastExamAt,
    this.rankAwardedAt,
    this.followingUids = const [],
  });

  factory PublicUserProfile.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final lastSeenRaw = data['lastSeen'];
    final lastExamRaw = data['lastExamAt'];
    final rankAwardedRaw = data['rankAwardedAt'];
    final rawInterests = data['interests'] as List<dynamic>? ?? const [];
    final rawGoals = data['learningGoals'] as List<dynamic>? ?? const [];
    final rawFollowing = data['followingUids'] as List<dynamic>? ?? const [];
    return PublicUserProfile(
      uid: doc.id,
      displayName: (data['displayName'] as String?) ?? 'Pāḷi Learner',
      paliLevel: normalizePaliLevel(data['paliLevel'] as String?),
      bio: (data['bio'] as String?) ?? '',
      avatarColor: data['avatarColor'] as int?,
      avatarIcon: data['avatarIcon'] as String?,
      avatarPhotoUrl: (data['avatarPhotoUrl'] as String?)?.trim().isNotEmpty == true
          ? (data['avatarPhotoUrl'] as String).trim()
          : null,
      coverTheme: (data['coverTheme'] as String?) ?? 'saffron',
      interests: [for (final i in rawInterests) i.toString()],
      userRole: (data['userRole'] as String?) ?? 'unspecified',
      age: data['age'] as int?,
      vassa: data['vassa'] as int?,
      profileCreatedYear: data['profileCreatedYear'] as int?,
      showPersonalInfo: (data['showPersonalInfo'] as bool?) ?? true,
      profilePublic: (data['profilePublic'] as bool?) ?? true,
      learningGoals: [for (final g in rawGoals) g.toString()],
      dailyGoalMinutes: (data['dailyGoalMinutes'] as int?) ?? 15,
      onboardingCompleted: (data['onboardingCompleted'] as bool?) ?? false,
      streakDays: (data['streakDays'] as int?) ?? 0,
      xp: (data['xp'] as int?) ?? 0,
      allowDm: (data['allowDm'] as bool?) ?? true,
      isOnline: (data['isOnline'] as bool?) ?? false,
      isTeacher: (data['isTeacher'] as bool?) ?? false,
      lastSeen: lastSeenRaw is Timestamp ? lastSeenRaw.toDate() : null,
      lastExamAt: lastExamRaw is Timestamp ? lastExamRaw.toDate() : null,
      rankAwardedAt:
          rankAwardedRaw is Timestamp ? rankAwardedRaw.toDate() : null,
      followingUids: [for (final f in rawFollowing) f.toString()],
    );
  }

  int? get effectiveAge => PaliChatService.computeEffectiveYears(
    age,
    profileCreatedYear,
  );

  int? get effectiveVassa => PaliChatService.computeEffectiveYears(
    vassa,
    profileCreatedYear,
  );
}

class DmRoomSummary {
  final String id;
  final List<String> participants;
  final Map<String, String> participantNames;
  final String initiatorUid;
  final String status;
  final String lastMessage;
  final DateTime lastMessageAt;
  final String lastSenderId;
  final Map<String, DateTime> lastReadAtBy;

  const DmRoomSummary({
    required this.id,
    required this.participants,
    required this.participantNames,
    required this.initiatorUid,
    required this.status,
    required this.lastMessage,
    required this.lastMessageAt,
    this.lastSenderId = '',
    this.lastReadAtBy = const {},
  });

  String otherUid(String myUid) =>
      participants.firstWhere((id) => id != myUid, orElse: () => myUid);

  String otherName(String myUid) {
    final other = otherUid(myUid);
    return participantNames[other] ?? 'Pāḷi Learner';
  }

  DateTime? otherLastReadAt(String myUid) => lastReadAtBy[otherUid(myUid)];

  factory DmRoomSummary.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawParticipants = data['participants'] as List<dynamic>? ?? const [];
    final rawNames = data['participantNames'] as Map<String, dynamic>? ?? const {};
    final rawRead = data['lastReadAtBy'] as Map<String, dynamic>? ?? const {};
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
      lastSenderId: (data['lastSenderId'] as String?) ?? '',
      lastReadAtBy: {
        for (final entry in rawRead.entries)
          if (entry.value is Timestamp)
            entry.key: (entry.value as Timestamp).toDate(),
      },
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
  final String lastSenderId;
  final bool paliOnly;
  final String? photoUrl;

  const PrivateRoomSummary({
    required this.code,
    required this.name,
    required this.ownerUid,
    required this.memberUids,
    required this.lastMessage,
    required this.lastMessageAt,
    this.lastSenderId = '',
    this.paliOnly = false,
    this.photoUrl,
  });

  factory PrivateRoomSummary.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawMembers = data['memberUids'] as List<dynamic>? ?? const [];
    final ts = data['lastMessageAt'];
    final rawPhoto = (data['photoUrl'] as String?)?.trim();
    return PrivateRoomSummary(
      code: doc.id,
      name: (data['name'] as String?) ?? 'Private Study Room',
      ownerUid: (data['ownerUid'] as String?) ?? '',
      memberUids: [for (final m in rawMembers) m.toString()],
      lastMessage: (data['lastMessage'] as String?) ?? '',
      lastMessageAt: ts is Timestamp ? ts.toDate() : DateTime.now(),
      lastSenderId: (data['lastSenderId'] as String?) ?? '',
      paliOnly: (data['paliOnly'] as bool?) ?? false,
      photoUrl:
          (rawPhoto != null && rawPhoto.startsWith('https://')) ? rawPhoto : null,
    );
  }
}

class FriendRelation {
  final String pairId;
  final List<String> participants;
  final String fromUid;
  final String toUid;
  final String status; // 'pending' | 'accepted'
  final DateTime createdAt;
  final DateTime updatedAt;

  const FriendRelation({
    required this.pairId,
    required this.participants,
    required this.fromUid,
    required this.toUid,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isAccepted => status == 'accepted';
  bool get isPending => status == 'pending';

  String otherUid(String myUid) => participants.firstWhere(
    (id) => id != myUid,
    orElse: () => '',
  );

  bool isIncomingFor(String myUid) => isPending && toUid == myUid;
  bool isOutgoingFor(String myUid) => isPending && fromUid == myUid;

  factory FriendRelation.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawParts = data['participants'] as List<dynamic>? ?? const [];
    final cTs = data['createdAt'];
    final uTs = data['updatedAt'];
    return FriendRelation(
      pairId: doc.id,
      participants: [for (final p in rawParts) p.toString()],
      fromUid: (data['fromUid'] as String?) ?? '',
      toUid: (data['toUid'] as String?) ?? '',
      status: (data['status'] as String?) ?? 'pending',
      createdAt: cTs is Timestamp ? cTs.toDate() : DateTime.now(),
      updatedAt: uTs is Timestamp ? uTs.toDate() : DateTime.now(),
    );
  }
}

class ChatMessage {
  final String id;
  final String roomId;
  final String senderId;
  final String senderName;
  final String? senderRole;
  final String text;
  final String? imageUrl;
  final String? stickerId;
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
    this.senderRole,
    required this.text,
    this.imageUrl,
    this.stickerId,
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
      senderRole: data['senderRole'] as String?,
      text: (data['text'] as String?) ?? '',
      imageUrl: data['imageUrl'] as String?,
      stickerId: data['stickerId'] as String?,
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
    return normalizePaliLevel(prefs.getString(_paliLevelKey));
  }

  static Future<void> setSavedPaliLevel(String level) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_paliLevelKey, normalizePaliLevel(level));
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
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous || !user.emailVerified) {
      return null;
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

  /// Loads an older page without increasing the size of the live listener.
  static Future<List<ChatMessage>> fetchOlderMessages({
    required String roomId,
    required ChatScope scope,
    required ChatMessage before,
    int limit = 60,
  }) async {
    _validateRoomAccess(scope, roomId);
    if (!isFirebaseReady || limit <= 0) return const <ChatMessage>[];
    final snapshot = await _messagesCollection(
      FirebaseFirestore.instance,
      scope,
      roomId,
    )
        .orderBy('createdAt', descending: true)
        .orderBy(FieldPath.documentId, descending: true)
        .startAfter([
          Timestamp.fromDate(before.createdAt),
          before.id,
        ])
        .limit(limit)
        .get();
    return [
      for (final doc in snapshot.docs.reversed)
        ChatMessage.fromFirestore(roomId, doc),
    ];
  }

  static Stream<List<DmRoomSummary>> watchMyDmRooms() {
    final uid = currentUid;
    if (!isFirebaseReady || uid == null) {
      return Stream.value(const <DmRoomSummary>[]);
    }
    return FirebaseFirestore.instance
        .collection('dm_rooms')
        .where('participants', arrayContains: uid)
        .orderBy('lastMessageAt', descending: true)
        .limit(50)
        .snapshots()
        .map((snap) {
          return [
            for (final doc in snap.docs) DmRoomSummary.fromFirestore(doc),
          ];
        });
  }

  /// Watches a single DM room document directly so older DMs outside the
  /// top-50 inbox query always display their messages properly.
  static Stream<DmRoomSummary?> watchDmRoom(String dmId) {
    if (!isFirebaseReady || dmId.isEmpty) return Stream.value(null);
    return FirebaseFirestore.instance
        .collection('dm_rooms')
        .doc(dmId)
        .snapshots()
        .map((doc) => doc.exists ? DmRoomSummary.fromFirestore(doc) : null);
  }

  static Future<List<DmRoomSummary>> fetchOlderDmRooms({
    required DmRoomSummary before,
    int limit = 50,
  }) async {
    final uid = currentUid;
    if (!isFirebaseReady || uid == null || limit <= 0) {
      return const <DmRoomSummary>[];
    }
    final snapshot = await FirebaseFirestore.instance
        .collection('dm_rooms')
        .where('participants', arrayContains: uid)
        .orderBy('lastMessageAt', descending: true)
        .orderBy(FieldPath.documentId, descending: true)
        .startAfter([
          Timestamp.fromDate(before.lastMessageAt),
          before.id,
        ])
        .limit(limit)
        .get();
    return [for (final doc in snapshot.docs) DmRoomSummary.fromFirestore(doc)];
  }

  static Stream<List<PrivateRoomSummary>> watchMyPrivateRooms() {
    final uid = currentUid;
    if (!isFirebaseReady || uid == null) {
      return Stream.value(const <PrivateRoomSummary>[]);
    }
    return FirebaseFirestore.instance
        .collection('private_rooms')
        .where('memberUids', arrayContains: uid)
        .orderBy('lastMessageAt', descending: true)
        .limit(50)
        .snapshots()
        .map((snap) {
          return [
            for (final doc in snap.docs) PrivateRoomSummary.fromFirestore(doc),
          ];
        });
  }

  static Future<List<PrivateRoomSummary>> fetchOlderPrivateRooms({
    required PrivateRoomSummary before,
    int limit = 50,
  }) async {
    final uid = currentUid;
    if (!isFirebaseReady || uid == null || limit <= 0) {
      return const <PrivateRoomSummary>[];
    }
    final snapshot = await FirebaseFirestore.instance
        .collection('private_rooms')
        .where('memberUids', arrayContains: uid)
        .orderBy('lastMessageAt', descending: true)
        .orderBy(FieldPath.documentId, descending: true)
        .startAfter([
          Timestamp.fromDate(before.lastMessageAt),
          before.code,
        ])
        .limit(limit)
        .get();
    return [
      for (final doc in snapshot.docs) PrivateRoomSummary.fromFirestore(doc),
    ];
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

  static Future<PrivateRoomSummary> createPrivateRoom(
    String name, {
    bool paliOnly = false,
  }) async {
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
        'paliOnly': paliOnly,
        'createdAt': FieldValue.serverTimestamp(),
        'lastMessage': '',
        'lastMessageAt': FieldValue.serverTimestamp(),
        'lastSenderId': user.uid,
      });
      return PrivateRoomSummary(
        code: code,
        name: trimmed,
        ownerUid: user.uid,
        memberUids: [user.uid],
        lastMessage: '',
        lastMessageAt: DateTime.now(),
        lastSenderId: user.uid,
        paliOnly: paliOnly,
      );
    }
    throw StateError('Could not allocate a unique room code.');
  }

  static Future<void> setPrivateRoomPaliOnly({
    required String roomCode,
    required bool paliOnly,
  }) async {
    if (!isFirebaseReady || roomCode.isEmpty) return;
    await FirebaseFirestore.instance
        .collection('private_rooms')
        .doc(roomCode)
        .update({'paliOnly': paliOnly});
  }

  static Future<void> updatePrivateRoomPhoto({
    required String roomCode,
    String? photoUrl,
  }) async {
    if (!isFirebaseReady || roomCode.isEmpty) return;
    final clean = (photoUrl ?? '').trim();
    await FirebaseFirestore.instance
        .collection('private_rooms')
        .doc(roomCode)
        .update({'photoUrl': clean});
  }

  static Future<void> renamePrivateRoom({
    required String roomCode,
    required String name,
  }) async {
    if (!isFirebaseReady || roomCode.isEmpty) return;
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.length > 60) {
      throw ArgumentError.value(name, 'name');
    }
    await FirebaseFirestore.instance
        .collection('private_rooms')
        .doc(roomCode)
        .update({'name': trimmed});
  }

  static Future<void> removePrivateRoomMember({
    required String roomCode,
    required String memberUid,
  }) async {
    if (!isFirebaseReady || roomCode.isEmpty || memberUid.isEmpty) return;
    await FirebaseFirestore.instance
        .collection('private_rooms')
        .doc(roomCode)
        .update({
          'memberUids': FieldValue.arrayRemove([memberUid]),
        });
  }

  static Stream<PrivateRoomSummary?> watchPrivateRoom(String roomCode) {
    if (!isFirebaseReady || roomCode.isEmpty) {
      return Stream.value(null);
    }
    return FirebaseFirestore.instance
        .collection('private_rooms')
        .doc(roomCode)
        .snapshots()
        .map((doc) => doc.exists ? PrivateRoomSummary.fromFirestore(doc) : null);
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

  static DateTime? _lastMessageSentAt;

  static Future<void> sendMessage({
    required String roomId,
    required String text,
    String? imageUrl,
    String? stickerId,
    ChatScope scope = ChatScope.publicRoom,
    String? senderNameOverride,
    String? senderRole,
    ChatMessage? replyTo,
    bool isCorrection = false,
    String? dmTargetUid,
    String? dmTargetName,
    int slowModeSeconds = 0,
  }) async {
    final trimmed = text.trim();
    final safeImageUrl = imageUrl?.trim();
    if (trimmed.isEmpty && (safeImageUrl == null || safeImageUrl.isEmpty)) {
      return;
    }
    final effectiveText = trimmed.isNotEmpty ? trimmed : 'ရူပံ';
    if (effectiveText.length > 1000) {
      throw ArgumentError.value(
        text,
        'text',
        'Maximum message length is 1,000 characters.',
      );
    }
    if (safeImageUrl != null &&
        safeImageUrl.isNotEmpty &&
        (!safeImageUrl.startsWith('https://') || safeImageUrl.length > 1000)) {
      throw ArgumentError.value(imageUrl, 'imageUrl', 'Invalid HTTPS image URL.');
    }
    _validateRoomAccess(scope, roomId);
    final now = DateTime.now();
    final minCooldownSeconds = slowModeSeconds > 2 ? slowModeSeconds : 2;
    if (_lastMessageSentAt != null &&
        now.difference(_lastMessageSentAt!) <
            Duration(seconds: minCooldownSeconds)) {
      throw const ChatRateLimitException();
    }
    final displayName = senderNameOverride?.trim();
    if (displayName != null && displayName.length > 80) {
      throw ArgumentError.value(senderNameOverride, 'senderNameOverride');
    }
    // The name is stored in the message payload; avoid another profile write
    // for every chat message.
    final user = await ensureSignedIn();
    if (user == null) {
      throw StateError('Unable to authenticate user.');
    }
    final savedName = await getSavedDisplayName();
    final senderName =
        senderNameOverride?.trim().isNotEmpty == true
            ? senderNameOverride!.trim()
            : (savedName ?? user.displayName ?? 'Pāḷi Learner');
    final resolvedRole = isSuperAdmin
        ? 'super_admin'
        : (senderRole == 'admin' ? 'admin' : null);

    final firestore = FirebaseFirestore.instance;
    final rateLimitRef = firestore.collection('chat_rate_limits').doc(user.uid);
    final messageRef = _messagesCollection(firestore, scope, roomId).doc();
    final dmRef = scope == ChatScope.directMessage
        ? firestore.collection('dm_rooms').doc(roomId)
        : null;
    final privateRef = scope == ChatScope.privateRoom
        ? firestore.collection('private_rooms').doc(roomId)
        : null;

    final safeStickerId = stickerId?.trim();
    final messagePayload = <String, dynamic>{
      'senderId': user.uid,
      'senderName': senderName,
      'senderRole': ?resolvedRole,
      'text': effectiveText,
      if (safeImageUrl != null && safeImageUrl.isNotEmpty)
        'imageUrl': safeImageUrl,
      if (safeStickerId != null && safeStickerId.isNotEmpty)
        'stickerId': safeStickerId,
      'createdAt': FieldValue.serverTimestamp(),
      'expireAt': Timestamp.fromDate(now.add(const Duration(days: 15))),
      if (replyTo != null) 'replyToId': replyTo.id,
      if (replyTo != null) 'replyToSender': replyTo.senderName,
      if (replyTo != null) 'replyToText': replyTo.text,
      'isCorrection': isCorrection,
    };

    final batch = firestore.batch();
    if (dmRef != null) {
      final preview = effectiveText.characters.length > 120
          ? '${effectiveText.characters.take(120)}…'
          : effectiveText;
      DocumentSnapshot<Map<String, dynamic>> dmSnap;
      try {
        dmSnap = await dmRef.get(const GetOptions(source: Source.cache));
      } catch (_) {
        dmSnap = await dmRef.get().timeout(const Duration(seconds: 8));
      }
      if (!dmSnap.exists) {
        final serverSnap = await dmRef.get().timeout(
          const Duration(seconds: 8),
        );
        dmSnap = serverSnap;
      }
      if (!dmSnap.exists) {
        if (dmTargetUid == null || dmTargetUid.isEmpty) {
          throw StateError('Target user is required to start a DM.');
        }
        final sorted = [user.uid, dmTargetUid]..sort();
        batch.set(dmRef, {
          'participants': sorted,
          'participantNames': {
            user.uid: senderName,
            dmTargetUid: (dmTargetName ?? 'Pāḷi Learner').trim(),
          },
          'initiatorUid': user.uid,
          'status': 'pending',
          'lastMessage': preview,
          'lastMessageAt': FieldValue.serverTimestamp(),
          'lastSenderId': user.uid,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        final dmData = dmSnap.data() ?? const <String, dynamic>{};
        if (dmData['status'] == 'declined') {
          throw StateError('This direct message request was declined.');
        }
        batch.update(dmRef, {
          'lastMessage': preview,
          'lastMessageAt': FieldValue.serverTimestamp(),
          'lastSenderId': user.uid,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    }

    if (privateRef != null) {
      final preview = effectiveText.characters.length > 120
          ? '${effectiveText.characters.take(120)}…'
          : effectiveText;
      batch.update(privateRef, {
        'lastMessage': preview,
        'lastMessageAt': FieldValue.serverTimestamp(),
        'lastSenderId': user.uid,
      });
    }

    _lastMessageSentAt = DateTime.now();
    batch.set(rateLimitRef, {'lastMessageAt': FieldValue.serverTimestamp()});
    batch.set(messageRef, messagePayload);
    unawaited(markRoomRead(scope, roomId, messageTime: now));
    // Firestore persists writes locally in ~5ms. Wait briefly for immediate
    // server validation errors, but never block the send button forever on
    // slow mobile networks — Firestore's offline queue will complete the sync.
    final commitFuture = batch.commit();
    try {
      await commitFuture.timeout(const Duration(seconds: 3));
    } on TimeoutException {
      unawaited(
        commitFuture.catchError((Object error) {
          debugPrint('Deferred message sync error: $error');
        }),
      );
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final sent = (prefs.getInt('pali_chat_sent_count') ?? 0) + 1;
      await prefs.setInt('pali_chat_sent_count', sent);
      if (isCorrection) {
        final corr = (prefs.getInt('pali_chat_correction_count') ?? 0) + 1;
        await prefs.setInt('pali_chat_correction_count', corr);
      }
      unawaited(
        recordActivity(xpGain: isCorrection ? 15 : 5).catchError((Object error) {
          debugPrint('Could not record chat activity: $error');
        }),
      );
    } catch (_) {}
    // Best-effort free FCM push via Cloudflare Worker (never blocks send).
    final pushPreview = effectiveText.characters.length > 120
        ? '${effectiveText.characters.take(120)}…'
        : effectiveText;
    if (scope == ChatScope.directMessage) {
      String? targetUid = dmTargetUid;
      if ((targetUid == null || targetUid.isEmpty) && roomId.contains('_')) {
        final parts = roomId.split('_');
        targetUid = parts.firstWhere(
          (p) => p != user.uid && p.isNotEmpty,
          orElse: () => '',
        );
      }
      if (targetUid != null && targetUid.isNotEmpty && targetUid != user.uid) {
        unawaited(
          PushNotificationClient.notifyChatMessage(
            type: 'dm',
            roomId: roomId,
            targetUid: targetUid,
            senderName: senderName,
            preview: pushPreview,
          ),
        );
      }
    } else if (replyTo != null &&
        replyTo.senderId.isNotEmpty &&
        replyTo.senderId != user.uid) {
      unawaited(
        PushNotificationClient.notifyChatMessage(
          type: scope == ChatScope.privateRoom ? 'private_reply' : 'reply',
          roomId: roomId,
          messageId: messageRef.id,
          targetUid: replyTo.senderId,
          senderName: senderName,
          preview: pushPreview,
        ),
      );
    }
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

  static const _blockedNamesKey = 'pali_chat_blocked_names';
  static const _roomLastReadPrefix = 'pali_chat_last_read_';

  static bool get isAnonymous {
    if (!isFirebaseReady) return true;
    return FirebaseAuth.instance.currentUser?.isAnonymous ?? true;
  }

  static String? get currentEmail {
    if (!isFirebaseReady) return null;
    return FirebaseAuth.instance.currentUser?.email;
  }

  static bool get isEmailVerified {
    if (!isFirebaseReady) return false;
    return FirebaseAuth.instance.currentUser?.emailVerified ?? false;
  }

  static bool get hasVerifiedEmailSession {
    if (!isFirebaseReady) return false;
    final user = FirebaseAuth.instance.currentUser;
    return user != null && !user.isAnonymous && user.emailVerified;
  }

  static int? computeEffectiveYears(int? baseValue, int? createdYear) {
    if (baseValue == null) return null;
    if (createdYear == null) return baseValue;
    final elapsed = (DateTime.now().year - createdYear).clamp(0, 80);
    return baseValue + elapsed;
  }

  static Future<void> clearLocalAccountSession() async {
    final prefs = await SharedPreferences.getInstance();
    const keys = [
      'pali_chat_onboarding_completed',
      _displayNameKey,
      _bioKey,
      _paliLevelKey,
      _avatarColorKey,
      _allowDmKey,
      'pali_chat_avatar_icon',
      'pali_chat_avatar_photo_url',
      'pali_chat_cover_theme',
      'pali_chat_interests',
      'pali_chat_user_role',
      'pali_chat_age',
      'pali_chat_vassa',
      'pali_chat_profile_created_year',
      'pali_chat_show_personal_info',
      'pali_chat_profile_public',
      'pali_chat_learning_goals',
      'pali_chat_daily_goal_minutes',
      'pali_chat_streak_days',
      'pali_chat_xp',
      'pali_chat_last_active_day',
      'pali_chat_last_level_exam_ms',
      'pali_chat_rank_awarded_ms',
      _followingUidsPrefKey,
      _savedMomentIdsPrefKey,
      _blockedUidsKey,
      _blockedNamesKey,
      'pali_chat_sent_count',
      'pali_chat_correction_count',
      _hiddenDmPrefKey,
      'pali_chat_show_online',
      'pali_chat_read_receipts',
      'pali_chat_font_scale',
      'pali_chat_wallpaper',
      'pali_chat_live_preview',
      'pali_chat_mute_public',
      'pali_chat_wallpaper_theme',
    ];
    for (final k in keys) {
      await prefs.remove(k);
    }
    _hiddenDmLoaded = false;
    hiddenDmTimestamps.value = const <String, int>{};
    _chatSettingsLoaded = false;
    chatSettingsNotifier.value = const ChatUserSettings();
    _lastMessageSentAt = null;
    _lastCommentSentAt = null;
    _lastReportSentAt = null;
    _presenceCache.clear();
    _avatarPhotoCache.clear();
    _displayNameCache.clear();
    _lastOnlineHeartbeatAt = null;
  }

  static Future<void> sendEmailVerification() async {
    if (!isFirebaseReady) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user != null && !user.emailVerified) {
      await user.sendEmailVerification();
    }
  }

  static Future<bool> reloadAndCheckEmailVerified() async {
    if (!isFirebaseReady) return false;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;
    await user.reload();
    final refreshed = FirebaseAuth.instance.currentUser;
    final verified = refreshed?.emailVerified ?? false;
    if (verified) {
      // Force-refresh the ID token so Firestore rules immediately see
      // `request.auth.token.email_verified == true` instead of a stale token.
      try {
        await refreshed?.getIdToken(true);
      } catch (_) {}
    }
    return verified;
  }

  static Future<User?> registerWithEmail({
    required String email,
    required String password,
  }) async {
    await ensureFirebaseInitialized();
    await clearLocalAccountSession();
    final auth = FirebaseAuth.instance;
    final result = await auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    return result.user;
  }

  static Future<User?> linkEmailAccount({
    required String email,
    required String password,
  }) async {
    final user = await ensureSignedIn();
    if (user == null) throw StateError('Not signed in');
    final cred = EmailAuthProvider.credential(
      email: email.trim(),
      password: password,
    );
    final result = await user.linkWithCredential(cred);
    await syncPublicProfile(isOnline: true);
    return result.user;
  }

  static Future<User?> signInWithEmail({
    required String email,
    required String password,
  }) async {
    await ensureFirebaseInitialized();
    await clearLocalAccountSession();
    final result = await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = result.user;
    if (user != null) {
      await _pullProfileToPrefs(user);
      if (user.emailVerified && await isOnboardingCompleted()) {
        await syncPublicProfile(isOnline: true);
      }
    }
    return user;
  }

  static Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await ensureFirebaseInitialized();
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email;
    if (user == null || email == null || email.isEmpty) {
      throw StateError('Not signed in with email');
    }
    final cred = EmailAuthProvider.credential(
      email: email,
      password: currentPassword,
    );
    await user.reauthenticateWithCredential(cred);
    await user.updatePassword(newPassword);
  }

  static Future<void> sendPasswordReset(String email) async {
    await ensureFirebaseInitialized();
    await FirebaseAuth.instance.sendPasswordResetEmail(email: email.trim());
  }

  static Future<void> signOutAccount() async {
    if (isFirebaseReady) {
      try {
        await setOnlineStatus(false);
      } on Object catch (e) {
        debugPrint('setOnlineStatus(false) on signOut skipped: $e');
      }
      await NotificationService.clearPushTokenOnSignOut();
      await FirebaseAuth.instance.signOut();
    }
    await clearLocalAccountSession();
  }

  static Future<int> _purgeAllDataForUid(String uid) async {
    if (!isFirebaseReady || uid.isEmpty) return 0;
    final firestore = FirebaseFirestore.instance;
    var deletedCount = 0;

    // 1. Delete all public room messages by this user (up to 5 pages of 300).
    for (final roomId in _allowedRoomIds) {
      for (var page = 0; page < 5; page++) {
        try {
          final snap = await firestore
              .collection('chat_rooms')
              .doc(roomId)
              .collection('messages')
              .where('senderId', isEqualTo: uid)
              .limit(300)
              .get();
          if (snap.docs.isEmpty) break;
          final batch = firestore.batch();
          for (final doc in snap.docs) {
            batch.delete(doc.reference);
            deletedCount++;
          }
          await batch.commit();
          if (snap.docs.length < 300) break;
        } catch (_) {
          break;
        }
      }
    }

    // 2. Delete all Moments (including nested comments) & daily post rate limit doc
    try {
      final momentSnap = await firestore
          .collection('pali_moments')
          .where('authorId', isEqualTo: uid)
          .limit(100)
          .get();
      for (final doc in momentSnap.docs) {
        for (var page = 0; page < 5; page++) {
          try {
            final comments = await doc.reference
                .collection('comments')
                .limit(200)
                .get();
            if (comments.docs.isEmpty) break;
            final cBatch = firestore.batch();
            for (final c in comments.docs) {
              cBatch.delete(c.reference);
              deletedCount++;
            }
            await cBatch.commit();
            if (comments.docs.length < 200) break;
          } catch (_) {
            break;
          }
        }
        try {
          await doc.reference.delete();
          deletedCount++;
        } catch (_) {}
      }
    } catch (_) {}
    try {
      await firestore.collection('post_rate_limits').doc(uid).delete();
    } catch (_) {}

    // 3. Delete all DM rooms & their messages involving this user so the deleted
    //    account disappears completely from every other user's Direct Messages list
    try {
      final dmSnap = await firestore
          .collection('dm_rooms')
          .where('participants', arrayContains: uid)
          .limit(100)
          .get();
      for (final dmDoc in dmSnap.docs) {
        for (var page = 0; page < 5; page++) {
          try {
            final msgs = await dmDoc.reference
                .collection('messages')
                .limit(300)
                .get();
            if (msgs.docs.isEmpty) break;
            final msgBatch = firestore.batch();
            for (final m in msgs.docs) {
              msgBatch.delete(m.reference);
              deletedCount++;
            }
            await msgBatch.commit();
            if (msgs.docs.length < 300) break;
          } catch (_) {
            break;
          }
        }
        try {
          await dmDoc.reference.delete();
          deletedCount++;
        } catch (_) {}
      }
    } catch (_) {}

    // 4. Delete user's messages inside joined/owned private rooms, then delete
    //    owned private rooms or remove user from joined private rooms.
    try {
      final privSnap = await firestore
          .collection('private_rooms')
          .where('memberUids', arrayContains: uid)
          .limit(50)
          .get();
      for (final pDoc in privSnap.docs) {
        // Always delete own messages before leaving or deleting the room so
        // `isPrivateMember(roomCode)` remains true during cleanup.
        for (var page = 0; page < 5; page++) {
          try {
            final ownMsgs = await pDoc.reference
                .collection('messages')
                .where('senderId', isEqualTo: uid)
                .limit(300)
                .get();
            if (ownMsgs.docs.isEmpty) break;
            final pBatch = firestore.batch();
            for (final m in ownMsgs.docs) {
              pBatch.delete(m.reference);
              deletedCount++;
            }
            await pBatch.commit();
            if (ownMsgs.docs.length < 300) break;
          } catch (_) {
            break;
          }
        }
        try {
          final ownerUid = pDoc.data()['ownerUid'] as String?;
          if (ownerUid == uid || isSuperAdmin) {
            await pDoc.reference.delete();
            deletedCount++;
          } else {
            await pDoc.reference.update({
              'memberUids': FieldValue.arrayRemove([uid]),
            });
          }
        } catch (_) {}
      }
    } catch (_) {}

    return deletedCount;
  }

  /// Permanently deletes the signed-in user's account and all associated
  /// Firestore content. If [currentPassword] is provided, re-authenticates
  /// first so `requires-recent-login` never leaves a half-deleted account.
  /// Even when [currentPassword] is omitted, checks auth freshness via
  /// `authTime` BEFORE purging any Firestore data so user data is never wiped
  /// if `user.delete()` would fail with `requires-recent-login`.
  static Future<void> deleteAccount({String? currentPassword}) async {
    if (isFirebaseReady) {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final email = user.email;
        if (currentPassword != null &&
            currentPassword.isNotEmpty &&
            email != null &&
            email.isNotEmpty) {
          final cred = EmailAuthProvider.credential(
            email: email,
            password: currentPassword,
          );
          await user.reauthenticateWithCredential(cred);
        } else {
          // Always confirm password before purging any Firestore data so
          // device clock skew can never leave a half-deleted active account.
          throw FirebaseAuthException(
            code: 'requires-recent-login',
            message: 'Please confirm your password before deleting your account.',
          );
        }
        final firestore = FirebaseFirestore.instance;
        await _purgeAllDataForUid(user.uid);
        await NotificationService.clearPushTokenOnSignOut();
        try {
          await firestore.collection('user_push_tokens').doc(user.uid).delete();
        } catch (_) {}
        try {
          await firestore.collection('user_profiles').doc(user.uid).delete();
        } catch (_) {}
        try {
          await firestore.collection('users').doc(user.uid).delete();
        } catch (_) {}
        await user.delete();
      }
    }
    await clearLocalAccountSession();
  }

  static Future<void> _pullProfileToPrefs(User user) async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('user_profiles')
          .doc(user.uid)
          .get();
      final data = snap.data();
      if (data == null) return;
      final prefs = await SharedPreferences.getInstance();
      final name = (data['displayName'] as String?)?.trim();
      if (name != null && name.isNotEmpty) {
        await prefs.setString(_displayNameKey, name);
      } else if (user.displayName != null && user.displayName!.isNotEmpty) {
        await prefs.setString(_displayNameKey, user.displayName!);
      }
      final level = data['paliLevel'] as String?;
      if (level != null) await prefs.setString(_paliLevelKey, level);
      final bio = data['bio'] as String?;
      if (bio != null && bio.isNotEmpty) {
        await prefs.setString(_bioKey, bio);
      }
      final color = data['avatarColor'] as int?;
      if (color != null) await prefs.setInt(_avatarColorKey, color);
      final icon = data['avatarIcon'] as String?;
      if (icon != null && icon.isNotEmpty) {
        await prefs.setString('pali_chat_avatar_icon', icon);
      }
      final photoUrl = (data['avatarPhotoUrl'] as String?)?.trim();
      if (photoUrl != null && photoUrl.startsWith('https://')) {
        await prefs.setString('pali_chat_avatar_photo_url', photoUrl);
      } else if (data.containsKey('avatarPhotoUrl') &&
          (photoUrl == null || photoUrl.isEmpty)) {
        await prefs.remove('pali_chat_avatar_photo_url');
      }
      final cover = data['coverTheme'] as String?;
      if (cover != null && cover.isNotEmpty) {
        await prefs.setString('pali_chat_cover_theme', cover);
      }
      final role = data['userRole'] as String?;
      if (role != null && role.isNotEmpty) {
        await prefs.setString('pali_chat_user_role', role);
      }
      final age = data['age'] as int?;
      if (age != null) await prefs.setInt('pali_chat_age', age);
      final vassa = data['vassa'] as int?;
      if (vassa != null) await prefs.setInt('pali_chat_vassa', vassa);
      final createdYear = data['profileCreatedYear'] as int?;
      if (createdYear != null) {
        await prefs.setInt('pali_chat_profile_created_year', createdYear);
      }
      final streakDays = data['streakDays'] as int?;
      if (streakDays != null) {
        await prefs.setInt('pali_chat_streak_days', streakDays);
      }
      final xp = data['xp'] as int?;
      if (xp != null) await prefs.setInt('pali_chat_xp', xp);
      final showInfo = data['showPersonalInfo'] as bool?;
      if (showInfo != null) {
        await prefs.setBool('pali_chat_show_personal_info', showInfo);
      }
      final profilePub = data['profilePublic'] as bool?;
      if (profilePub != null) {
        await prefs.setBool('pali_chat_profile_public', profilePub);
      }
      final goals = data['learningGoals'] as List<dynamic>?;
      if (goals != null) {
        await prefs.setStringList(
          'pali_chat_learning_goals',
          [for (final g in goals) g.toString()],
        );
      }
      final daily = data['dailyGoalMinutes'] as int?;
      if (daily != null) {
        await prefs.setInt('pali_chat_daily_goal_minutes', daily);
      }
      final onboarded = data['onboardingCompleted'] as bool?;
      if (onboarded == true || (name != null && name.isNotEmpty)) {
        await prefs.setBool('pali_chat_onboarding_completed', true);
      }
      final allowDm = data['allowDm'] as bool?;
      if (allowDm != null) await prefs.setBool(_allowDmKey, allowDm);
      final rawFollowing = data['followingUids'] as List<dynamic>?;
      if (rawFollowing != null) {
        await prefs.setStringList(
          _followingUidsPrefKey,
          [for (final f in rawFollowing) f.toString()],
        );
      }
    } catch (_) {}
  }

  static Future<bool> isOnboardingCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('pali_chat_onboarding_completed') ?? false;
  }

  static Future<void> setOnboardingCompleted(bool completed) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('pali_chat_onboarding_completed', completed);
  }

  static Future<String> getSavedUserRole() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('pali_chat_user_role') ?? 'unspecified';
  }

  static Future<void> setSavedUserRole(String role) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'pali_chat_user_role',
      kPaliUserRoles.contains(role) ? role : 'unspecified',
    );
  }

  static Future<int?> getSavedAge() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('pali_chat_age');
  }

  static Future<void> setSavedAge(int? age) async {
    final prefs = await SharedPreferences.getInstance();
    if (age == null || age <= 0 || age > 130) {
      await prefs.remove('pali_chat_age');
    } else {
      await prefs.setInt('pali_chat_age', age);
    }
  }

  static Future<int?> getSavedVassa() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('pali_chat_vassa');
  }

  static Future<void> setSavedVassa(int? vassa) async {
    final prefs = await SharedPreferences.getInstance();
    if (vassa == null || vassa < 0 || vassa > 100) {
      await prefs.remove('pali_chat_vassa');
    } else {
      await prefs.setInt('pali_chat_vassa', vassa);
    }
  }

  static Future<int?> getSavedProfileCreatedYear() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('pali_chat_profile_created_year');
  }

  static Future<void> setSavedProfileCreatedYear(int year) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('pali_chat_profile_created_year', year);
  }

  static Future<DateTime?> getLastLevelExamAt() async {
    final prefs = await SharedPreferences.getInstance();
    final localMs = prefs.getInt('pali_chat_last_level_exam_ms');
    DateTime? latest =
        localMs != null ? DateTime.fromMillisecondsSinceEpoch(localMs) : null;
    if (isFirebaseReady && currentUid != null) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('user_profiles')
            .doc(currentUid)
            .get();
        final serverTs = doc.data()?['lastExamAt'];
        if (serverTs is Timestamp) {
          final serverDate = serverTs.toDate();
          if (latest == null || serverDate.isAfter(latest)) {
            latest = serverDate;
            await prefs.setInt(
              'pali_chat_last_level_exam_ms',
              serverDate.millisecondsSinceEpoch,
            );
          }
        }
      } catch (_) {}
    }
    return latest;
  }

  static Future<DateTime?> getRankAwardedAt() async {
    final prefs = await SharedPreferences.getInstance();
    final localMs = prefs.getInt('pali_chat_rank_awarded_ms');
    DateTime? awarded =
        localMs != null ? DateTime.fromMillisecondsSinceEpoch(localMs) : null;
    if (isFirebaseReady && currentUid != null) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('user_profiles')
            .doc(currentUid)
            .get();
        final serverTs = doc.data()?['rankAwardedAt'];
        if (serverTs is Timestamp) {
          awarded = serverTs.toDate();
          await prefs.setInt(
            'pali_chat_rank_awarded_ms',
            awarded.millisecondsSinceEpoch,
          );
        }
      } catch (_) {}
    }
    return awarded;
  }

  static Future<void> setLastLevelExamNow({bool rankUpgraded = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await prefs.setInt('pali_chat_last_level_exam_ms', nowMs);
    if (rankUpgraded) {
      await prefs.setInt('pali_chat_rank_awarded_ms', nowMs);
    }
    await syncPublicProfile(
      recordExamAttempt: true,
      recordRankAwarded: rankUpgraded,
    );
  }

  static Future<bool> getShowPersonalInfo() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('pali_chat_show_personal_info') ?? true;
  }

  static Future<void> setShowPersonalInfo(bool show) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('pali_chat_show_personal_info', show);
  }

  static Future<bool> getProfilePublic() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('pali_chat_profile_public') ?? true;
  }

  static Future<void> setProfilePublic(bool isPublic) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('pali_chat_profile_public', isPublic);
  }

  static Future<int> getGameBestStars(String gameId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('pali_game_stars_$gameId') ?? 0;
  }

  static Future<int> getGameBestScore(String gameId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('pali_game_score_$gameId') ?? 0;
  }

  static Future<void> saveGameResult({
    required String gameId,
    required int stars,
    required int score,
    required int xpGain,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final prevStars = prefs.getInt('pali_game_stars_$gameId') ?? 0;
    if (stars > prevStars) {
      await prefs.setInt('pali_game_stars_$gameId', stars);
    }
    final prevScore = prefs.getInt('pali_game_score_$gameId') ?? 0;
    if (score > prevScore) {
      await prefs.setInt('pali_game_score_$gameId', score);
    }
    if (xpGain > 0) {
      await recordActivity(xpGain: xpGain);
      unawaited(syncPublicProfile());
    }
  }

  static Future<List<String>> getSavedLearningGoals() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList('pali_chat_learning_goals') ?? const [];
  }

  static Future<void> setSavedLearningGoals(List<String> goals) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'pali_chat_learning_goals',
      goals.take(6).toList(),
    );
  }

  static Future<int> getSavedDailyGoalMinutes() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('pali_chat_daily_goal_minutes') ?? 15;
  }

  static Future<void> setSavedDailyGoalMinutes(int minutes) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('pali_chat_daily_goal_minutes', minutes.clamp(5, 240));
  }

  static Future<String?> getSavedAvatarIcon() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('pali_chat_avatar_icon');
  }

  static Future<void> setSavedAvatarIcon(String? iconKey) async {
    final prefs = await SharedPreferences.getInstance();
    if (iconKey == null || iconKey.isEmpty) {
      await prefs.remove('pali_chat_avatar_icon');
    } else {
      await prefs.setString('pali_chat_avatar_icon', iconKey);
    }
  }

  static final Map<String, ({UserPresenceInfo info, DateTime fetchedAt})>
  _presenceCache = {};

  /// Returns a user's live avatar photo, online status, and last-seen timestamp
  /// from `user_profiles/{uid}` with a 2-minute in-memory cache to minimize
  /// Firestore reads.
  static Future<UserPresenceInfo> getUserPresence(String uid) async {
    if (!isFirebaseReady || uid.trim().isEmpty) {
      return const UserPresenceInfo();
    }
    final key = uid.trim();
    final cached = _presenceCache[key];
    if (cached != null &&
        DateTime.now().difference(cached.fetchedAt) <
            const Duration(minutes: 2)) {
      return cached.info;
    }
    try {
      final snap = await FirebaseFirestore.instance
          .collection('user_profiles')
          .doc(key)
          .get();
      final data = snap.data() ?? const <String, dynamic>{};
      final rawPhoto = (data['avatarPhotoUrl'] as String?)?.trim();
      final photoUrl =
          (rawPhoto != null && rawPhoto.startsWith('https://'))
          ? rawPhoto
          : null;
      final lastSeenRaw = data['lastSeen'];
      final info = UserPresenceInfo(
        avatarPhotoUrl: photoUrl,
        avatarIcon: (data['avatarIcon'] as String?)?.trim().isNotEmpty == true
            ? (data['avatarIcon'] as String).trim()
            : null,
        avatarColor: data['avatarColor'] as int?,
        isOnline: (data['isOnline'] as bool?) ?? false,
        lastSeen: lastSeenRaw is Timestamp ? lastSeenRaw.toDate() : null,
      );
      final rawName = (data['displayName'] as String?)?.trim();
      if (rawName != null && rawName.isNotEmpty) {
        _displayNameCache[key] = (name: rawName, fetchedAt: DateTime.now());
      }
      _presenceCache[key] = (info: info, fetchedAt: DateTime.now());
      _avatarPhotoCache[key] = (url: photoUrl, fetchedAt: DateTime.now());
      return info;
    } catch (_) {
      return cached?.info ?? const UserPresenceInfo();
    }
  }

  /// Formats Facebook-style active/last-seen text in Myanmar or English.
  static String formatLastSeen(
    DateTime? lastSeen,
    bool isOnline,
    bool isMm,
  ) {
    final now = DateTime.now();
    if (isOnline &&
        lastSeen != null &&
        now.difference(lastSeen) < const Duration(minutes: 5)) {
      return isMm ? 'အခု လိုင်းတက်နေသည်' : 'Active now';
    }
    if (lastSeen == null) {
      return isMm ? 'လိုင်းမတက်သေးပါ' : 'Offline';
    }
    final diff = now.difference(lastSeen);
    if (diff.inMinutes < 1) {
      return isMm ? 'မကြာသေးမီက လိုင်းတက်ခဲ့သည်' : 'Active just now';
    }
    if (diff.inMinutes < 60) {
      final m = diff.inMinutes;
      return isMm ? 'လွန်ခဲ့သော $m မိနစ်က' : 'Active ${m}m ago';
    }
    if (diff.inHours < 24) {
      final h = diff.inHours;
      return isMm ? 'လွန်ခဲ့သော $h နာရီက' : 'Active ${h}h ago';
    }
    if (diff.inDays == 1) {
      return isMm ? 'မနေ့က လိုင်းတက်ခဲ့သည်' : 'Active yesterday';
    }
    if (diff.inDays < 7) {
      final d = diff.inDays;
      return isMm ? 'လွန်ခဲ့သော $d ရက်က' : 'Active ${d}d ago';
    }
    final day = lastSeen.day.toString().padLeft(2, '0');
    final mon = lastSeen.month.toString().padLeft(2, '0');
    return isMm ? '$day/$mon က လိုင်းတက်ခဲ့သည်' : 'Last seen $day/$mon';
  }

  static final ValueNotifier<int> unreadPostsCountNotifier = ValueNotifier<int>(0);
  static final ValueNotifier<int> unreadChatCountNotifier = ValueNotifier<int>(0);
  static const _lastSeenPostsKey = 'pali_posts_last_seen_ms';

  static Future<void> markPostsSeen() async {
    unreadPostsCountNotifier.value = 0;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
      _lastSeenPostsKey,
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  /// Quota-light single query (limit 20, no live listener) to count posts
  /// created after the user's last visit to the Pāḷi Posts tab.
  static Future<void> refreshUnreadPostsCount() async {
    if (!isFirebaseReady) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous || !user.emailVerified) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastMs = prefs.getInt(_lastSeenPostsKey) ?? 0;
      if (lastMs == 0) {
        // First time checking: initialize baseline so old history isn't flooded.
        await prefs.setInt(
          _lastSeenPostsKey,
          DateTime.now().millisecondsSinceEpoch,
        );
        unreadPostsCountNotifier.value = 0;
        return;
      }
      final since = Timestamp.fromMillisecondsSinceEpoch(lastMs);
      final snap = await FirebaseFirestore.instance
          .collection('pali_moments')
          .where('createdAt', isGreaterThan: since)
          .orderBy('createdAt', descending: true)
          .limit(20)
          .get();
      final unread = snap.docs
          .where((d) => (d.data()['authorId'] as String?) != user.uid)
          .length;
      unreadPostsCountNotifier.value = unread;
    } catch (_) {}
  }

  static Future<void> markAllRoomsReadLocal(Iterable<String> keys) async {
    final prefs = await SharedPreferences.getInstance();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    for (final k in keys) {
      await prefs.setInt('pali_room_last_read_$k', nowMs);
    }
    unreadChatCountNotifier.value = 0;
  }

  static final Map<String, ({String? url, DateTime fetchedAt})>
  _avatarPhotoCache = {};
  static final Map<String, ({String? name, DateTime fetchedAt})>
  _displayNameCache = {};

  /// Returns a user's live `displayName` from `user_profiles/{uid}` with a
  /// 10-minute in-memory cache so DM lists never stay stuck on stale
  /// `participantNames` snapshots like `"Pāḷi Learner"`.
  static Future<String> getUserDisplayName(
    String uid, {
    String fallback = 'Pāḷi Learner',
  }) async {
    final key = uid.trim();
    if (!isFirebaseReady || key.isEmpty) return fallback;
    final cached = _displayNameCache[key];
    if (cached != null &&
        DateTime.now().difference(cached.fetchedAt) <
            const Duration(minutes: 10)) {
      final n = cached.name;
      return (n != null && n.isNotEmpty) ? n : fallback;
    }
    try {
      final snap = await FirebaseFirestore.instance
          .collection('user_profiles')
          .doc(key)
          .get();
      final data = snap.data();
      final rawName = (data?['displayName'] as String?)?.trim();
      final resolved =
          (rawName != null && rawName.isNotEmpty) ? rawName : null;
      _displayNameCache[key] = (name: resolved, fetchedAt: DateTime.now());
      final rawPhoto = (data?['avatarPhotoUrl'] as String?)?.trim();
      if (rawPhoto != null && rawPhoto.startsWith('https://')) {
        _avatarPhotoCache[key] = (url: rawPhoto, fetchedAt: DateTime.now());
      }
      return resolved ?? fallback;
    } catch (_) {
      final n = cached?.name;
      return (n != null && n.isNotEmpty) ? n : fallback;
    }
  }

  static void updateCachedDisplayName(String uid, String name) {
    final key = uid.trim();
    final trimmed = name.trim();
    if (key.isEmpty || trimmed.isEmpty) return;
    _displayNameCache[key] = (name: trimmed, fetchedAt: DateTime.now());
  }

  /// Returns a user's live `avatarPhotoUrl` from `user_profiles/{uid}` with a
  /// 10-minute in-memory cache so feeds and chat bubbles stay fresh without
  /// burning Firestore reads.
  static Future<String?> getUserAvatarPhotoUrl(String uid) async {
    if (!isFirebaseReady || uid.trim().isEmpty) return null;
    final key = uid.trim();
    final cached = _avatarPhotoCache[key];
    if (cached != null &&
        DateTime.now().difference(cached.fetchedAt) <
            const Duration(minutes: 10)) {
      return cached.url;
    }
    try {
      final snap = await FirebaseFirestore.instance
          .collection('user_profiles')
          .doc(key)
          .get();
      final raw = (snap.data()?['avatarPhotoUrl'] as String?)?.trim();
      final rawName = (snap.data()?['displayName'] as String?)?.trim();
      if (rawName != null && rawName.isNotEmpty) {
        _displayNameCache[key] = (name: rawName, fetchedAt: DateTime.now());
      }
      final url = (raw != null && raw.startsWith('https://')) ? raw : null;
      _avatarPhotoCache[key] = (url: url, fetchedAt: DateTime.now());
      return url;
    } catch (_) {
      return cached?.url;
    }
  }

  static void updateCachedAvatarPhotoUrl(String uid, String? url) {
    final key = uid.trim();
    if (key.isEmpty) return;
    final clean = url?.trim();
    _avatarPhotoCache[key] = (
      url: (clean != null && clean.startsWith('https://')) ? clean : null,
      fetchedAt: DateTime.now(),
    );
  }

  static Future<String?> getSavedAvatarPhotoUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final url = prefs.getString('pali_chat_avatar_photo_url')?.trim();
    return (url != null && url.startsWith('https://')) ? url : null;
  }

  static Future<void> setSavedAvatarPhotoUrl(String? url) async {
    final prefs = await SharedPreferences.getInstance();
    final clean = url?.trim();
    if (clean == null || clean.isEmpty || !clean.startsWith('https://')) {
      await prefs.remove('pali_chat_avatar_photo_url');
    } else {
      await prefs.setString('pali_chat_avatar_photo_url', clean);
    }
  }

  static Future<String> getSavedCoverTheme() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('pali_chat_cover_theme') ?? 'saffron';
  }

  static Future<void> setSavedCoverTheme(String themeKey) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pali_chat_cover_theme', themeKey);
  }

  static Future<List<String>> getSavedInterests() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList('pali_chat_interests') ?? const [];
  }

  static Future<void> setSavedInterests(List<String> tags) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('pali_chat_interests', tags.take(6).toList());
  }

  static Future<String> getChatWallpaperTheme() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('pali_chat_wallpaper_theme') ?? 'cream';
  }

  static Future<void> setChatWallpaperTheme(String themeId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pali_chat_wallpaper_theme', themeId);
  }

  static Future<({int streakDays, int xp})> getStreakAndXp() async {
    final prefs = await SharedPreferences.getInstance();
    return (
      streakDays: LearningStatsService.computeActiveUnifiedStreak(prefs),
      xp: prefs.getInt('pali_chat_xp') ?? 0,
    );
  }

  static Future<void> recordActivity({int xpGain = 10}) async {
    final prefs = await SharedPreferences.getInstance();
    await LearningStatsService.recordDailyActive();
    final xp = (prefs.getInt('pali_chat_xp') ?? 0) + xpGain;
    await prefs.setInt('pali_chat_xp', xp);
  }

  static Future<void> syncPublicProfile({
    String? displayName,
    String? paliLevel,
    String? bio,
    int? avatarColor,
    String? avatarIcon,
    String? avatarPhotoUrl,
    bool clearAvatarPhoto = false,
    String? coverTheme,
    List<String>? interests,
    String? userRole,
    int? age,
    int? vassa,
    int? profileCreatedYear,
    bool? showPersonalInfo,
    bool? profilePublic,
    List<String>? learningGoals,
    int? dailyGoalMinutes,
    bool? onboardingCompleted,
    bool? allowDm,
    bool? isOnline,
    bool recordExamAttempt = false,
    bool recordRankAwarded = false,
  }) async {
    if (!isFirebaseReady) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null ||
        user.isAnonymous ||
        (user.email ?? '').trim().isEmpty ||
        !user.emailVerified) {
      return;
    }
    final resolvedName =
        (displayName ?? await getSavedDisplayName() ?? user.displayName ?? 'Pāḷi Learner')
            .trim();
    if (resolvedName.isEmpty) return;
    final resolvedLevel = normalizePaliLevel(
      paliLevel ?? await getSavedPaliLevel(),
    );
    final resolvedBio = (bio ?? await getSavedBio() ?? '').trim();
    final resolvedColor = avatarColor ?? await getSavedAvatarColor();
    final resolvedIcon = avatarIcon ?? await getSavedAvatarIcon();
    final resolvedPhotoUrl = clearAvatarPhoto
        ? ''
        : (avatarPhotoUrl ?? await getSavedAvatarPhotoUrl());
    final resolvedCover = coverTheme ?? await getSavedCoverTheme();
    final resolvedInterests = interests ?? await getSavedInterests();
    final resolvedRole = userRole ?? await getSavedUserRole();
    final resolvedAge = age ?? await getSavedAge();
    final resolvedVassa = vassa ?? await getSavedVassa();
    final resolvedCreatedYear =
        profileCreatedYear ?? await getSavedProfileCreatedYear();
    final resolvedShowPersonal = showPersonalInfo ?? await getShowPersonalInfo();
    final resolvedProfilePublic = profilePublic ?? await getProfilePublic();
    final resolvedGoals = learningGoals ?? await getSavedLearningGoals();
    final resolvedDailyGoal =
        dailyGoalMinutes ?? await getSavedDailyGoalMinutes();
    final resolvedOnboarding =
        onboardingCompleted ?? await isOnboardingCompleted();
    final resolvedAllowDm = allowDm ?? await getAllowDm();
    final settings = await loadChatUserSettings();
    final effectiveOnline = isOnline == null
        ? null
        : (settings.showOnlineStatus ? isOnline : false);
    final progress = await getStreakAndXp();
    final docRef = FirebaseFirestore.instance
        .collection('user_profiles')
        .doc(user.uid);
    var safeXp = progress.xp;
    var safeStreak = progress.streakDays;
    try {
      // Clamp gamification deltas to firestore.rules limits so offline XP/streak
      // jumps can never permanently block profile updates.
      final existing = await docRef.get(const GetOptions(source: Source.cache));
      if (existing.exists) {
        final prevXp = (existing.data()?['xp'] as int?) ?? 0;
        final prevStreak = (existing.data()?['streakDays'] as int?) ?? 0;
        if (safeXp > prevXp + 450) safeXp = prevXp + 450;
        if (safeXp < prevXp) safeXp = prevXp;
        if (safeStreak > prevStreak + 1) safeStreak = prevStreak + 1;
        if (safeStreak < prevStreak) safeStreak = prevStreak;
      }
    } catch (_) {}
    try {
      await docRef.set({
        'displayName': resolvedName,
        'searchName': resolvedName.toLowerCase(),
        'paliLevel': resolvedLevel,
        'bio': resolvedBio.length > 160
            ? resolvedBio.substring(0, 160)
            : resolvedBio,
        'avatarColor': ?resolvedColor,
        'avatarIcon': ?resolvedIcon,
        if (resolvedPhotoUrl != null && resolvedPhotoUrl.length <= 512)
          'avatarPhotoUrl': resolvedPhotoUrl,
        'coverTheme': resolvedCover,
        'interests': resolvedInterests.take(6).toList(),
        'userRole': resolvedRole,
        'age': ?resolvedAge,
        'vassa': ?resolvedVassa,
        'profileCreatedYear': ?resolvedCreatedYear,
        'showPersonalInfo': resolvedShowPersonal,
        'profilePublic': resolvedProfilePublic,
        'learningGoals': resolvedGoals.take(6).toList(),
        'dailyGoalMinutes': resolvedDailyGoal,
        'onboardingCompleted': resolvedOnboarding,
        'streakDays': safeStreak,
        'xp': safeXp,
        'allowDm': resolvedAllowDm,
        'isOnline': ?effectiveOnline,
        if (recordExamAttempt) 'lastExamAt': FieldValue.serverTimestamp(),
        if (recordRankAwarded)
          'rankAwardedAt': FieldValue.serverTimestamp(),
        'lastSeen': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  static const int kMaxDailyPaliPosts = 2;
  static const String _savedMomentIdsPrefKey = 'pali_saved_moment_ids';

  static String _todayDateKey() {
    final now = DateTime.now().toUtc();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static Future<Set<String>> getSavedMomentIds() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_savedMomentIdsPrefKey) ?? const <String>[])
        .toSet();
  }

  static Future<Set<String>> toggleSavedMoment(String momentId) async {
    final prefs = await SharedPreferences.getInstance();
    final current =
        (prefs.getStringList(_savedMomentIdsPrefKey) ?? const <String>[])
            .toSet();
    if (current.contains(momentId)) {
      current.remove(momentId);
    } else {
      current.add(momentId);
    }
    await prefs.setStringList(_savedMomentIdsPrefKey, current.toList());
    return current;
  }

  static Future<String?> _resolveCurrentAuthorRole({
    required String uid,
    bool? knownIsTeacher,
  }) async {
    if (isSuperAdmin) return 'super_admin';
    if (!isFirebaseReady) return null;
    try {
      final adminDoc = await FirebaseFirestore.instance
          .collection('app_admins')
          .doc(uid)
          .get();
      if (adminDoc.exists) return 'admin';
    } catch (_) {}
    if (knownIsTeacher == true) return 'teacher';
    try {
      final profileDoc = await FirebaseFirestore.instance
          .collection('user_profiles')
          .doc(uid)
          .get();
      if (profileDoc.data()?['isTeacher'] == true) return 'teacher';
    } catch (_) {}
    return null;
  }

  static Future<PaliPostEligibility> checkPostEligibility() async {
    final savedLevel = await getSavedPaliLevel();
    if (!isFirebaseReady || currentUid == null) {
      return PaliPostEligibility(
        canPost: false,
        reason: 'signed_out',
        paliLevel: savedLevel,
        isTeacher: false,
        isAdmin: false,
        isSuperAdmin: false,
        usedToday: 0,
        dailyLimit: kMaxDailyPaliPosts,
      );
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.emailVerified != true) {
      return PaliPostEligibility(
        canPost: false,
        reason: 'email_unverified',
        paliLevel: savedLevel,
        isTeacher: false,
        isAdmin: false,
        isSuperAdmin: false,
        usedToday: 0,
        dailyLimit: kMaxDailyPaliPosts,
      );
    }
    final uid = user.uid;
    final superAdmin = isSuperAdmin;
    var admin = superAdmin;
    var teacher = false;
    var level = savedLevel;

    final firestore = FirebaseFirestore.instance;
    if (!admin) {
      try {
        final adminDoc = await firestore
            .collection('app_admins')
            .doc(uid)
            .get();
        if (adminDoc.exists) admin = true;
      } catch (_) {}
    }
    try {
      final profileDoc = await firestore
          .collection('user_profiles')
          .doc(uid)
          .get();
      final data = profileDoc.data();
      if (data != null) {
        teacher = data['isTeacher'] == true;
        final remoteLevel = data['paliLevel'] as String?;
        if (remoteLevel != null && remoteLevel.isNotEmpty) {
          level = remoteLevel;
        }
      }
    } catch (_) {}

    final qualified =
        superAdmin ||
        admin ||
        teacher ||
        canLevelPublishPaliPost(level);

    if (!qualified) {
      return PaliPostEligibility(
        canPost: false,
        reason: 'rank_locked',
        paliLevel: normalizePaliLevel(level),
        isTeacher: teacher,
        isAdmin: admin,
        isSuperAdmin: superAdmin,
        usedToday: 0,
        dailyLimit: kMaxDailyPaliPosts,
      );
    }

    if (superAdmin || admin) {
      return PaliPostEligibility(
        canPost: true,
        reason: 'qualified',
        paliLevel: level,
        isTeacher: teacher,
        isAdmin: admin,
        isSuperAdmin: superAdmin,
        usedToday: 0,
        dailyLimit: kMaxDailyPaliPosts,
      );
    }

    var usedToday = 0;
    final today = _todayDateKey();
    try {
      final rateDoc = await firestore
          .collection('post_rate_limits')
          .doc(uid)
          .get();
      final data = rateDoc.data();
      if (data != null && data['dateKey'] == today) {
        usedToday = (data['count'] as int?) ?? 0;
      }
    } catch (_) {}

    final underLimit = usedToday < kMaxDailyPaliPosts;
    return PaliPostEligibility(
      canPost: underLimit,
      reason: underLimit ? 'qualified' : 'daily_limit',
      paliLevel: level,
      isTeacher: teacher,
      isAdmin: admin,
      isSuperAdmin: superAdmin,
      usedToday: usedToday,
      dailyLimit: kMaxDailyPaliPosts,
    );
  }

  static const String _followingUidsPrefKey = 'pali_chat_following_uids';

  static Future<Set<String>> getSavedFollowingUids() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_followingUidsPrefKey) ?? const <String>[])
        .toSet();
  }

  static Stream<Set<String>> watchFollowingUids() {
    if (!isFirebaseReady || currentUid == null) {
      return Stream.value(const <String>{});
    }
    final myUid = currentUid!;
    return FirebaseFirestore.instance
        .collection('user_profiles')
        .doc(myUid)
        .snapshots()
        .map((doc) {
          final raw = doc.data()?['followingUids'] as List<dynamic>? ?? const [];
          return {for (final f in raw) f.toString()};
        });
  }

  /// Adds or removes [targetUid] from the current user's Friends/Following list.
  /// Returns `true` if now following/friend, `false` if unfriended.
  static Future<bool> toggleFollowUser(String targetUid) async {
    if (targetUid.isEmpty || targetUid == currentUid) return false;
    final prefs = await SharedPreferences.getInstance();
    final local =
        (prefs.getStringList(_followingUidsPrefKey) ?? const <String>[])
            .toSet();
    final nowFollowing = !local.contains(targetUid);
    if (nowFollowing) {
      if (local.length >= 500) return false;
      local.add(targetUid);
    } else {
      local.remove(targetUid);
    }
    await prefs.setStringList(_followingUidsPrefKey, local.toList());

    if (isFirebaseReady && currentUid != null) {
      try {
        final docRef = FirebaseFirestore.instance
            .collection('user_profiles')
            .doc(currentUid!);
        final existing = await docRef.get();
        if (!existing.exists) {
          await syncPublicProfile();
        }
        await docRef.update({
          'followingUids': nowFollowing
              ? FieldValue.arrayUnion([targetUid])
              : FieldValue.arrayRemove([targetUid]),
          'lastSeen': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } catch (_) {}
    }
    return nowFollowing;
  }

  // ── Two-Way Mutual Friend System (`friend_requests/{pairId}`) ───────────────

  static String buildFriendPairId(String uidA, String uidB) {
    final sorted = [uidA.trim(), uidB.trim()]..sort();
    return '${sorted[0]}_${sorted[1]}';
  }

  static Stream<List<FriendRelation>> watchMyFriendRelations() {
    final uid = currentUid;
    if (!isFirebaseReady || uid == null || !hasVerifiedEmailSession) {
      return Stream.value(const []);
    }
    return FirebaseFirestore.instance
        .collection('friend_requests')
        .where('participants', arrayContains: uid)
        .snapshots()
        .map((snap) {
          final items = snap.docs
              .map(FriendRelation.fromFirestore)
              .toList(growable: false);
          return items;
        });
  }

  static Stream<FriendRelation?> watchFriendRelationWith(String otherUid) {
    final myUid = currentUid;
    final cleanOther = otherUid.trim();
    if (!isFirebaseReady ||
        myUid == null ||
        cleanOther.isEmpty ||
        myUid == cleanOther ||
        !hasVerifiedEmailSession) {
      return Stream.value(null);
    }
    final pairId = buildFriendPairId(myUid, cleanOther);
    return FirebaseFirestore.instance
        .collection('friend_requests')
        .doc(pairId)
        .snapshots()
        .map((doc) => doc.exists ? FriendRelation.fromFirestore(doc) : null);
  }

  static Future<void> sendFriendRequest(String targetUid) async {
    final user = await ensureSignedIn();
    final cleanTarget = targetUid.trim();
    if (user == null ||
        !hasVerifiedEmailSession ||
        cleanTarget.isEmpty ||
        cleanTarget == user.uid) {
      return;
    }
    final sorted = [user.uid, cleanTarget]..sort();
    final pairId = '${sorted[0]}_${sorted[1]}';
    final ref = FirebaseFirestore.instance
        .collection('friend_requests')
        .doc(pairId);
    final existing = await ref.get();
    if (existing.exists) return;
    await ref.set({
      'participants': sorted,
      'fromUid': user.uid,
      'toUid': cleanTarget,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    final senderName =
        await getSavedDisplayName() ?? user.displayName ?? 'Pāḷi Learner';
    unawaited(
      PushNotificationClient.notifyFriendEvent(
        type: 'friend_request',
        pairId: pairId,
        senderName: senderName,
      ),
    );
  }

  static Future<void> acceptFriendRequest(String pairId) async {
    final user = await ensureSignedIn();
    final cleanId = pairId.trim();
    if (user == null || !hasVerifiedEmailSession || cleanId.isEmpty) return;
    await FirebaseFirestore.instance
        .collection('friend_requests')
        .doc(cleanId)
        .update({
          'status': 'accepted',
          'updatedAt': FieldValue.serverTimestamp(),
        });
    final senderName =
        await getSavedDisplayName() ?? user.displayName ?? 'Pāḷi Learner';
    unawaited(
      PushNotificationClient.notifyFriendEvent(
        type: 'friend_accepted',
        pairId: cleanId,
        senderName: senderName,
      ),
    );
  }

  /// Cancels an outgoing request, declines an incoming request, or unfriends.
  static Future<void> removeFriendOrRequest(String pairId) async {
    final cleanId = pairId.trim();
    if (!isFirebaseReady || cleanId.isEmpty || !hasVerifiedEmailSession) return;
    await FirebaseFirestore.instance
        .collection('friend_requests')
        .doc(cleanId)
        .delete();
  }

  static Future<List<PublicUserProfile>> getUsersByUids(
    List<String> uids,
  ) async {
    if (!isFirebaseReady || uids.isEmpty) return const [];
    final firestore = FirebaseFirestore.instance;
    final docs = await Future.wait(
      uids.take(50).map((uid) async {
        try {
          return await firestore.collection('user_profiles').doc(uid).get();
        } catch (_) {
          return null;
        }
      }),
    );
    return [
      for (final doc in docs)
        if (doc != null && doc.exists) PublicUserProfile.fromFirestore(doc),
    ];
  }

  static Stream<Set<String>> watchFriendUids() {
    if (!isFirebaseReady || currentUid == null) {
      return Stream.value(const <String>{});
    }
    final myUid = currentUid!;
    return FirebaseFirestore.instance
        .collection('dm_rooms')
        .where('participants', arrayContains: myUid)
        .snapshots()
        .map((snap) {
          final friends = <String>{};
          for (final doc in snap.docs) {
            final data = doc.data();
            final status = (data['status'] as String?) ?? 'accepted';
            if (status == 'declined') continue;
            final participants =
                (data['participants'] as List<dynamic>? ?? const []);
            for (final p in participants) {
              final uid = p.toString();
              if (uid.isNotEmpty && uid != myUid) {
                friends.add(uid);
              }
            }
          }
          return friends;
        });
  }

  static Stream<List<PaliMoment>> watchMoments({int limit = 30}) {
    if (!isFirebaseReady) return Stream.value(const <PaliMoment>[]);
    return FirebaseFirestore.instance
        .collection('pali_moments')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) {
          final items = [
            for (final d in snap.docs) PaliMoment.fromFirestore(d),
          ];
          items.sort((a, b) {
            if (a.isFeatured != b.isFeatured) {
              return a.isFeatured ? -1 : 1;
            }
            return b.createdAt.compareTo(a.createdAt);
          });
          return items;
        });
  }

  static Future<void> createMoment({
    String title = '',
    required String text,
    String? imageUrl,
    String translation = '',
    String tag = 'daily',
    String visibility = 'public',
    bool needsCorrection = false,
    bool isFeatured = false,
  }) async {
    final trimmed = text.trim();
    final safeImageUrl = imageUrl?.trim();
    if (trimmed.isEmpty || trimmed.length > 800) {
      throw ArgumentError.value(text, 'text');
    }
    if (safeImageUrl != null &&
        safeImageUrl.isNotEmpty &&
        (!safeImageUrl.startsWith('https://') || safeImageUrl.length > 1000)) {
      throw ArgumentError.value(imageUrl, 'imageUrl');
    }
    final trimmedTitle = title.trim();
    if (trimmedTitle.length > 100) {
      throw ArgumentError.value(title, 'title');
    }
    final user = await ensureSignedIn();
    if (user == null) throw StateError('Not signed in');

    final eligibility = await checkPostEligibility();
    if (!eligibility.canPost) {
      if (eligibility.reason == 'email_unverified') {
        throw StateError('POST_EMAIL_UNVERIFIED');
      }
      if (eligibility.reason == 'rank_locked' ||
          eligibility.reason == 'beginner_locked') {
        throw StateError('POST_QUALIFICATION_REQUIRED');
      }
      if (eligibility.reason == 'daily_limit') {
        throw StateError('POST_DAILY_LIMIT_REACHED');
      }
      throw StateError('Not authorized to post');
    }

    final name =
        await getSavedDisplayName() ?? user.displayName ?? 'Pāḷi Learner';
    final icon = await getSavedAvatarIcon();
    final color = await getSavedAvatarColor();
    final level = eligibility.paliLevel;
    final authorRole = await _resolveCurrentAuthorRole(
      uid: user.uid,
      knownIsTeacher: eligibility.isTeacher,
    );
    final allowFeatured =
        isFeatured && (eligibility.isAdmin || eligibility.isSuperAdmin);
    final safeVisibility = visibility == 'friends' ? 'friends' : 'public';

    final firestore = FirebaseFirestore.instance;
    final momentRef = firestore.collection('pali_moments').doc();
    final payload = <String, dynamic>{
      'authorId': user.uid,
      'authorName': name,
      'authorAvatarIcon': ?icon,
      'authorAvatarColor': ?color,
      'authorLevel': level,
      'authorRole': ?authorRole,
      if (trimmedTitle.isNotEmpty) 'title': trimmedTitle,
      'text': trimmed,
      if (safeImageUrl != null && safeImageUrl.isNotEmpty)
        'imageUrl': safeImageUrl,
      if (translation.trim().isNotEmpty) 'translation': translation.trim(),
      'tag': tag,
      'visibility': safeVisibility,
      'likes': <String>[],
      'commentCount': 0,
      if (allowFeatured) 'isFeatured': true,
      if (needsCorrection) 'needsCorrection': true,
      'createdAt': FieldValue.serverTimestamp(),
      if (!allowFeatured)
        'expireAt': Timestamp.fromDate(
          DateTime.now().add(const Duration(days: 60)),
        ),
    };

    Future<void> commitMomentBatch() async {
      final batch = firestore.batch();
      batch.set(momentRef, payload);
      if (!eligibility.isUnlimited) {
        final today = _todayDateKey();
        final rateRef = firestore.collection('post_rate_limits').doc(user.uid);
        final nextCount = eligibility.usedToday + 1;
        batch.set(rateRef, {
          'dateKey': today,
          'count': nextCount,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit().timeout(const Duration(seconds: 15));
    }

    try {
      await commitMomentBatch();
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        // Refresh stale Auth ID token (e.g. right after email verification or
        // admin promotion) and retry once automatically.
        await user.reload();
        await user.getIdToken(true);
        await commitMomentBatch();
      } else {
        rethrow;
      }
    }
    unawaited(
      recordActivity(xpGain: 15).catchError((Object error) {
        debugPrint('Could not record post activity: $error');
      }),
    );
    unawaited(syncPublicProfile());
  }

  static Future<void> updateMoment({
    required String momentId,
    String title = '',
    required String text,
    String translation = '',
    required String tag,
    required String visibility,
    required bool needsCorrection,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || trimmed.length > 800) {
      throw ArgumentError.value(text, 'text');
    }
    final trimmedTitle = title.trim();
    if (trimmedTitle.length > 100) {
      throw ArgumentError.value(title, 'title');
    }
    if (!isFirebaseReady || momentId.isEmpty) return;
    final safeVisibility = visibility == 'friends' ? 'friends' : 'public';
    final update = <String, dynamic>{
      'text': trimmed,
      'tag': tag,
      'visibility': safeVisibility,
      'needsCorrection': needsCorrection,
      'editedAt': FieldValue.serverTimestamp(),
    };
    if (trimmedTitle.isNotEmpty) {
      update['title'] = trimmedTitle;
    } else {
      update['title'] = FieldValue.delete();
    }
    if (translation.trim().isNotEmpty) {
      update['translation'] = translation.trim();
    } else {
      update['translation'] = FieldValue.delete();
    }
    await FirebaseFirestore.instance
        .collection('pali_moments')
        .doc(momentId)
        .update(update);
  }

  static Future<void> toggleMomentFeatured(
    String momentId, {
    required bool featured,
  }) async {
    if (!isFirebaseReady || momentId.isEmpty) return;
    final ref = FirebaseFirestore.instance
        .collection('pali_moments')
        .doc(momentId);
    final update = <String, dynamic>{'isFeatured': featured};
    if (featured) {
      update['expireAt'] = FieldValue.delete();
    } else {
      update['expireAt'] = Timestamp.fromDate(
        DateTime.now().add(const Duration(days: 60)),
      );
    }
    await ref.update(update);
  }

  static Future<void> setAcceptedCorrection({
    required String momentId,
    String? commentId,
    String? commentAuthorId,
    String? commentText,
  }) async {
    if (!isFirebaseReady || momentId.isEmpty) return;
    final ref = FirebaseFirestore.instance
        .collection('pali_moments')
        .doc(momentId);
    if (commentId == null || commentId.isEmpty) {
      await ref.update({'acceptedCommentId': FieldValue.delete()});
    } else {
      await ref.update({'acceptedCommentId': commentId});
      final user = FirebaseAuth.instance.currentUser;
      if (user != null &&
          commentAuthorId != null &&
          commentAuthorId.isNotEmpty &&
          commentAuthorId != user.uid) {
        final name =
            await getSavedDisplayName() ?? user.displayName ?? 'Pāḷi Learner';
        unawaited(
          PushNotificationClient.notifyMomentEvent(
            type: 'moment_accepted',
            momentId: momentId,
            commentId: commentId,
            senderName: name,
            preview: commentText ?? '',
          ),
        );
      }
    }
  }

  static Stream<List<PublicUserProfile>> watchTopScholars({int limit = 15}) {
    if (!isFirebaseReady) return Stream.value(const <PublicUserProfile>[]);
    return FirebaseFirestore.instance
        .collection('user_profiles')
        .orderBy('xp', descending: true)
        .limit(limit * 2)
        .snapshots()
        .map(
          (snap) => [
            for (final d in snap.docs)
              if ((d.data()['onboardingCompleted'] as bool?) ?? false)
                PublicUserProfile.fromFirestore(d),
          ].take(limit).toList(),
        );
  }

  static DateTime? _lastCommentSentAt;
  static DateTime? _lastReportSentAt;

  static Future<void> reportMoment({
    required PaliMoment moment,
    required String reason,
  }) async {
    if (!isFirebaseReady) return;
    final now = DateTime.now();
    if (_lastReportSentAt != null &&
        now.difference(_lastReportSentAt!).inSeconds < 3) {
      return;
    }
    final user = await ensureSignedIn();
    if (user == null) return;
    final safeReason = reason.trim().isEmpty
        ? 'Inappropriate post'
        : reason.trim();
    final preview = moment.text.length > 900
        ? moment.text.substring(0, 900)
        : moment.text;
    await FirebaseFirestore.instance.collection('chat_reports').add({
      'roomId': 'pali_posts',
      'messageId': moment.id,
      'reportedUid': moment.authorId,
      'messageText': preview,
      'reason': safeReason.length > 120
          ? safeReason.substring(0, 120)
          : safeReason,
      'reporterUid': user.uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    _lastReportSentAt = DateTime.now();
  }

  static Future<void> toggleMomentLike(String momentId) async {
    if (!isFirebaseReady) return;
    final user = await ensureSignedIn();
    if (user == null) return;
    final ref = FirebaseFirestore.instance
        .collection('pali_moments')
        .doc(momentId);
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) return;
      final likes = [
        for (final l in (snap.data()?['likes'] as List<dynamic>? ?? const []))
          l.toString(),
      ];
      if (likes.contains(user.uid)) {
        likes.remove(user.uid);
      } else {
        likes.add(user.uid);
      }
      tx.update(ref, {'likes': likes});
    });
  }

  static Future<void> deleteMoment(String momentId) async {
    if (!isFirebaseReady || momentId.isEmpty) return;
    final firestore = FirebaseFirestore.instance;
    final momentRef = firestore.collection('pali_moments').doc(momentId);
    try {
      final comments = await momentRef.collection('comments').limit(200).get();
      if (comments.docs.isNotEmpty) {
        final batch = firestore.batch();
        for (final c in comments.docs) {
          batch.delete(c.reference);
        }
        await batch.commit();
      }
    } catch (_) {}
    await momentRef.delete();
  }

  static Stream<List<PaliMomentComment>> watchMomentComments(String momentId) {
    if (!isFirebaseReady || momentId.isEmpty) {
      return Stream.value(const <PaliMomentComment>[]);
    }
    return FirebaseFirestore.instance
        .collection('pali_moments')
        .doc(momentId)
        .collection('comments')
        .orderBy('createdAt', descending: false)
        .limit(100)
        .snapshots()
        .map(
          (snap) => [
            for (final d in snap.docs) PaliMomentComment.fromFirestore(d),
          ],
        );
  }

  static Future<PaliMoment?> fetchMomentById(String momentId) async {
    if (!isFirebaseReady || momentId.isEmpty) return null;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('pali_moments')
          .doc(momentId)
          .get();
      if (!doc.exists) return null;
      return PaliMoment.fromFirestore(doc);
    } catch (_) {
      return null;
    }
  }

  static Future<void> addMomentComment({
    required String momentId,
    required String text,
    bool isCorrection = false,
    String? postAuthorId,
    PaliMomentComment? replyTo,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    if (trimmed.length > 500) {
      throw StateError('COMMENT_TOO_LONG');
    }
    final now = DateTime.now();
    if (_lastCommentSentAt != null &&
        now.difference(_lastCommentSentAt!).inSeconds < 3) {
      throw StateError('COMMENT_COOLDOWN');
    }
    final user = await ensureSignedIn();
    if (user == null) {
      throw StateError('AUTH_REQUIRED');
    }
    final name =
        await getSavedDisplayName() ?? user.displayName ?? 'Pāḷi Learner';
    final authorRole = await _resolveCurrentAuthorRole(uid: user.uid);
    final momentRef = FirebaseFirestore.instance
        .collection('pali_moments')
        .doc(momentId);
    final commentRef = momentRef.collection('comments').doc();
    final safeReplyName = replyTo?.authorName.trim();
    final trimmedReplyName =
        (safeReplyName != null && safeReplyName.isNotEmpty)
        ? (safeReplyName.length > 80
              ? safeReplyName.substring(0, 80)
              : safeReplyName)
        : null;
    String resolvedPostAuthor = postAuthorId ?? '';
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final snap = await tx.get(momentRef);
      if (!snap.exists) {
        throw StateError('MOMENT_NOT_FOUND');
      }
      final currentCount = (snap.data()?['commentCount'] as int?) ?? 0;
      if (resolvedPostAuthor.isEmpty) {
        resolvedPostAuthor = (snap.data()?['authorId'] as String?) ?? '';
      }
      tx.set(commentRef, {
        'authorId': user.uid,
        'authorName': name,
        'authorRole': ?authorRole,
        'text': trimmed,
        'isCorrection': isCorrection,
        if (replyTo != null) 'replyToCommentId': replyTo.id,
        if (replyTo != null && replyTo.authorId.isNotEmpty)
          'replyToAuthorId': replyTo.authorId,
        'replyToName': ?trimmedReplyName,
        'likes': const <String>[],
        'createdAt': FieldValue.serverTimestamp(),
      });
      tx.update(momentRef, {'commentCount': currentCount + 1});
    });
    _lastCommentSentAt = DateTime.now();
    try {
      await recordActivity(xpGain: isCorrection ? 20 : 10);
    } on Object catch (e) {
      debugPrint('Could not record comment XP activity: $e');
    }

    // Best-effort push notifications via free Cloudflare Worker relay.
    final repliedAuthorId = replyTo?.authorId ?? '';
    if (replyTo != null &&
        repliedAuthorId.isNotEmpty &&
        repliedAuthorId != user.uid) {
      unawaited(
        PushNotificationClient.notifyMomentEvent(
          type: 'moment_reply',
          momentId: momentId,
          commentId: replyTo.id,
          senderName: name,
          preview: trimmed,
        ),
      );
    }
    if (resolvedPostAuthor.isNotEmpty &&
        resolvedPostAuthor != user.uid &&
        resolvedPostAuthor != repliedAuthorId) {
      unawaited(
        PushNotificationClient.notifyMomentEvent(
          type: 'moment_comment',
          momentId: momentId,
          commentId: commentRef.id,
          senderName: name,
          preview: trimmed,
        ),
      );
    }
  }

  static Future<void> updateMomentComment({
    required String momentId,
    required String commentId,
    required String text,
    required bool isCorrection,
  }) async {
    final trimmed = text.trim();
    if (!isFirebaseReady ||
        momentId.isEmpty ||
        commentId.isEmpty ||
        trimmed.isEmpty ||
        trimmed.length > 500) {
      return;
    }
    final firestore = FirebaseFirestore.instance;
    final momentRef = firestore.collection('pali_moments').doc(momentId);
    final commentRef = momentRef.collection('comments').doc(commentId);
    await firestore.runTransaction((tx) async {
      final momentSnap = await tx.get(momentRef);
      final commentSnap = await tx.get(commentRef);
      if (!commentSnap.exists) return;
      final wasCorrection = (commentSnap.data()?['isCorrection'] as bool?) ?? false;
      tx.update(commentRef, {
        'text': trimmed,
        'isCorrection': isCorrection,
        'editedAt': FieldValue.serverTimestamp(),
      });
      if (wasCorrection && !isCorrection && momentSnap.exists) {
        final acceptedId = momentSnap.data()?['acceptedCommentId'] as String?;
        if (acceptedId == commentId) {
          tx.update(momentRef, {'acceptedCommentId': FieldValue.delete()});
        }
      }
    });
  }

  static Future<void> deleteMomentComment({
    required String momentId,
    required String commentId,
  }) async {
    if (!isFirebaseReady || momentId.isEmpty || commentId.isEmpty) return;
    final firestore = FirebaseFirestore.instance;
    final momentRef = firestore.collection('pali_moments').doc(momentId);
    final commentRef = momentRef.collection('comments').doc(commentId);
    await firestore.runTransaction((tx) async {
      final commentSnap = await tx.get(commentRef);
      if (!commentSnap.exists) return;
      final momentSnap = await tx.get(momentRef);
      tx.delete(commentRef);
      if (momentSnap.exists) {
        final data = momentSnap.data() ?? const <String, dynamic>{};
        final currentCount = (data['commentCount'] as int?) ?? 0;
        final acceptedId = data['acceptedCommentId'] as String?;
        final updates = <String, dynamic>{};
        if (currentCount > 0) {
          updates['commentCount'] = currentCount - 1;
        }
        if (acceptedId == commentId) {
          updates['acceptedCommentId'] = FieldValue.delete();
        }
        if (updates.isNotEmpty) {
          tx.update(momentRef, updates);
        }
      }
    });
  }

  static Future<void> toggleMomentCommentLike({
    required String momentId,
    required String commentId,
  }) async {
    if (!isFirebaseReady || momentId.isEmpty || commentId.isEmpty) return;
    final user = await ensureSignedIn();
    if (user == null) return;
    final ref = FirebaseFirestore.instance
        .collection('pali_moments')
        .doc(momentId)
        .collection('comments')
        .doc(commentId);
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) return;
      final likes = [
        for (final l in (snap.data()?['likes'] as List<dynamic>? ?? const []))
          l.toString(),
      ];
      if (likes.contains(user.uid)) {
        likes.remove(user.uid);
      } else {
        likes.add(user.uid);
      }
      tx.update(ref, {'likes': likes});
    });
  }

  static Future<void> reportMomentComment({
    required String momentId,
    required PaliMomentComment comment,
    required String reason,
  }) async {
    if (!isFirebaseReady) return;
    final now = DateTime.now();
    if (_lastReportSentAt != null &&
        now.difference(_lastReportSentAt!).inSeconds < 3) {
      return;
    }
    final user = await ensureSignedIn();
    if (user == null) return;
    final safeReason = reason.trim().isEmpty
        ? 'Inappropriate comment'
        : reason.trim();
    final preview = comment.text.length > 900
        ? comment.text.substring(0, 900)
        : comment.text;
    final combinedId = '$momentId/${comment.id}';
    await FirebaseFirestore.instance.collection('chat_reports').add({
      'roomId': 'pali_moment_comment',
      'messageId': combinedId.length > 150
          ? combinedId.substring(0, 150)
          : combinedId,
      'reportedUid': comment.authorId,
      'messageText': preview,
      'reason': safeReason.length > 120
          ? safeReason.substring(0, 120)
          : safeReason,
      'reporterUid': user.uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    _lastReportSentAt = DateTime.now();
  }

  static Future<String?> sendWaveDm({
    required String targetUid,
    required String targetName,
  }) async {
    final user = await ensureSignedIn();
    if (user == null || targetUid.isEmpty || targetUid == user.uid) return null;
    final dmId = buildDmRoomId(user.uid, targetUid);
    await sendMessage(
      roomId: dmId,
      scope: ChatScope.directMessage,
      text: 'Maṅgalaṃ hotu! Pāḷibhāsaṃ ekato sikkhāma.',
      dmTargetUid: targetUid,
      dmTargetName: targetName,
    );
    return dmId;
  }

  static DateTime? _lastOnlineHeartbeatAt;

  static Future<void> setOnlineStatus(bool isOnline) async {
    if (!isFirebaseReady) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null ||
        user.isAnonymous ||
        (user.email ?? '').trim().isEmpty ||
        !user.emailVerified) {
      return;
    }
    if (isOnline && _lastOnlineHeartbeatAt != null) {
      if (DateTime.now().difference(_lastOnlineHeartbeatAt!) <
          const Duration(minutes: 3)) {
        return;
      }
    }
    _lastOnlineHeartbeatAt = isOnline ? DateTime.now() : null;
    await syncPublicProfile(isOnline: isOnline);
  }

  static Future<List<PublicUserProfile>> searchPublicProfiles(
    String rawQuery,
  ) async {
    if (!isFirebaseReady) return const [];
    await ensureSignedIn();
    final myUid = currentUid;
    final q = rawQuery.trim().toLowerCase();
    final col = FirebaseFirestore.instance.collection('user_profiles');
    final QuerySnapshot<Map<String, dynamic>> snap;
    if (q.isEmpty) {
      snap = await col
          .orderBy('lastSeen', descending: true)
          .limit(25)
          .get();
    } else {
      snap = await col
          .where('searchName', isGreaterThanOrEqualTo: q)
          .where('searchName', isLessThanOrEqualTo: '$q\uf8ff')
          .limit(25)
          .get();
    }
    return [
      for (final doc in snap.docs)
        if (doc.id != myUid) PublicUserProfile.fromFirestore(doc),
    ];
  }

  static Stream<PublicUserProfile?> watchPublicProfile(String uid) {
    if (!isFirebaseReady || uid.isEmpty) return Stream.value(null);
    return FirebaseFirestore.instance
        .collection('user_profiles')
        .doc(uid)
        .snapshots()
        .map((doc) => doc.exists ? PublicUserProfile.fromFirestore(doc) : null);
  }

  static Stream<List<PublicUserProfile>> watchActiveUsers({int limit = 15}) {
    if (!isFirebaseReady) return Stream.value(const <PublicUserProfile>[]);
    final myUid = currentUid;
    return FirebaseFirestore.instance
        .collection('user_profiles')
        .orderBy('lastSeen', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => [
              for (final doc in snap.docs)
                if (doc.id != myUid &&
                    ((doc.data()['onboardingCompleted'] as bool?) ?? false))
                  PublicUserProfile.fromFirestore(doc),
            ]);
  }

  static Stream<ChatMessage?> watchLatestPublicMessage(String roomId) {
    if (!isFirebaseReady || !_allowedRoomIds.contains(roomId)) {
      return Stream.value(null);
    }
    return FirebaseFirestore.instance
        .collection('chat_rooms')
        .doc(roomId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(1)
        .snapshots()
        .map((snap) => snap.docs.isEmpty
            ? null
            : ChatMessage.fromFirestore(roomId, snap.docs.first));
  }

  static Future<({int sentCount, int correctionsCount, int savedCount})>
      getChatStats() async {
    final prefs = await SharedPreferences.getInstance();
    return (
      sentCount: prefs.getInt('pali_chat_sent_count') ?? 0,
      correctionsCount: prefs.getInt('pali_chat_correction_count') ?? 0,
      savedCount: (prefs.getStringList('saved_pali_words') ?? const []).length,
    );
  }

  static String _roomKey(ChatScope scope, String roomId) =>
      '${scope.name}_$roomId';

  static Future<void> markRoomRead(
    ChatScope scope,
    String roomId, {
    DateTime? messageTime,
  }) async {
    if (roomId.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final effective =
        (messageTime != null && messageTime.isAfter(now)) ? messageTime : now;
    await prefs.setInt(
      '$_roomLastReadPrefix${_roomKey(scope, roomId)}',
      effective.millisecondsSinceEpoch,
    );
    if (scope == ChatScope.directMessage && isFirebaseReady) {
      final settings = await loadChatUserSettings();
      if (!settings.sendReadReceipts) return;
      final uid = currentUid;
      if (uid != null) {
        try {
          await FirebaseFirestore.instance
              .collection('dm_rooms')
              .doc(roomId)
              .update({
                'lastReadAtBy.$uid': FieldValue.serverTimestamp(),
              });
        } catch (_) {}
      }
    }
  }

  static Future<Set<String>> getMutedChatRoomIds() async {
    final uid = currentUid;
    if (!isFirebaseReady || uid == null) return <String>{};
    try {
      final doc = await FirebaseFirestore.instance
          .collection('user_push_tokens')
          .doc(uid)
          .get();
      final values = doc.data()?['mutedRoomIds'] as List<dynamic>? ?? const [];
      return {for (final value in values) value.toString()};
    } catch (_) {
      return <String>{};
    }
  }

  static Future<void> setChatRoomMuted(String roomId, bool muted) async {
    final uid = currentUid;
    if (!isFirebaseReady || uid == null || roomId.isEmpty) return;
    final ref = FirebaseFirestore.instance
        .collection('user_push_tokens')
        .doc(uid);
    final snapshot = await ref.get();
    final current = <String>{
      for (final value
          in snapshot.data()?['mutedRoomIds'] as List<dynamic>? ?? const [])
        value.toString(),
    };
    if (muted) {
      current.add(roomId);
    } else {
      current.remove(roomId);
    }
    if (current.length > 100) {
      throw StateError('Maximum muted chat rooms reached.');
    }
    await ref.set({
      'mutedRoomIds': current.toList(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<Map<String, DateTime>> getAllRoomLastRead() async {
    final prefs = await SharedPreferences.getInstance();
    final result = <String, DateTime>{};
    for (final key in prefs.getKeys()) {
      if (key.startsWith(_roomLastReadPrefix)) {
        final ms = prefs.getInt(key);
        if (ms != null) {
          result[key.substring(_roomLastReadPrefix.length)] =
              DateTime.fromMillisecondsSinceEpoch(ms);
        }
      }
    }
    return result;
  }

  static String roomReadKey(ChatScope scope, String roomId) =>
      _roomKey(scope, roomId);

  static Future<void> setTyping({
    required ChatScope scope,
    required String roomId,
    required bool isTyping,
  }) async {
    if (!isFirebaseReady || roomId.isEmpty) return;
    final uid = currentUid;
    if (uid == null) return;
    final ref = FirebaseFirestore.instance
        .collection('room_typing')
        .doc(_roomKey(scope, roomId))
        .collection('users')
        .doc(uid);
    try {
      if (!isTyping) {
        await ref.delete();
      } else {
        final name = await getSavedDisplayName() ?? 'Pāḷi Learner';
        await ref.set({
          'name': name,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    } catch (_) {}
  }

  static Stream<List<String>> watchTypingUsers(
    ChatScope scope,
    String roomId,
  ) {
    if (!isFirebaseReady || roomId.isEmpty) {
      return Stream.value(const <String>[]);
    }
    final myUid = currentUid;
    final query = FirebaseFirestore.instance
        .collection('room_typing')
        .doc(_roomKey(scope, roomId))
        .collection('users')
        .snapshots();
    late StreamController<List<String>> controller;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? subscription;
    Timer? expiryTimer;
    controller = StreamController<List<String>>(
      onListen: () {
        subscription = query.listen((snap) {
          final cutoff = DateTime.now().subtract(const Duration(seconds: 7));
          final names = <String>[];
          for (final doc in snap.docs) {
            if (doc.id == myUid) continue;
            final data = doc.data();
            final ts = data['updatedAt'];
            if (ts is Timestamp && ts.toDate().isAfter(cutoff)) {
              final name = (data['name'] as String?)?.trim();
              if (name != null && name.isNotEmpty) names.add(name);
            }
          }
          controller.add(names);
          expiryTimer?.cancel();
          if (names.isNotEmpty) {
            expiryTimer = Timer(const Duration(seconds: 7), () {
              if (!controller.isClosed) controller.add(const <String>[]);
            });
          }
        }, onError: controller.addError);
      },
      onCancel: () async {
        expiryTimer?.cancel();
        await subscription?.cancel();
      },
    );
    return controller.stream;
  }

  static Future<bool> saveSentenceToSavedWords(String sentenceKey) async {
    final trimmed = sentenceKey.trim();
    if (trimmed.isEmpty) return false;
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList('saved_pali_words') ?? <String>[];
    if (list.contains(trimmed)) return false;
    list.add(trimmed);
    await prefs.setStringList('saved_pali_words', list);
    return true;
  }

  static Future<Set<String>> getBlockedUserIds() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_blockedUidsKey) ?? const []).toSet();
  }

  static Future<Map<String, String>> getBlockedUserNames() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_blockedNamesKey);
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final entry in decoded.entries) entry.key: entry.value.toString(),
      };
    } catch (_) {
      return const {};
    }
  }

  static Future<void> blockUser(String uid, {String? displayName}) async {
    if (uid.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final current = (prefs.getStringList(_blockedUidsKey) ?? const []).toSet();
    current.add(uid);
    await prefs.setStringList(_blockedUidsKey, current.toList());
    if (displayName != null && displayName.trim().isNotEmpty) {
      final names = Map<String, String>.from(await getBlockedUserNames());
      names[uid] = displayName.trim();
      await prefs.setString(_blockedNamesKey, jsonEncode(names));
    }
  }

  static Future<void> unblockUser(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final current = (prefs.getStringList(_blockedUidsKey) ?? const []).toSet();
    current.remove(uid);
    await prefs.setStringList(_blockedUidsKey, current.toList());
    final names = Map<String, String>.from(await getBlockedUserNames());
    if (names.remove(uid) != null) {
      await prefs.setString(_blockedNamesKey, jsonEncode(names));
    }
  }

  static Future<void> reportMessage({
    required String roomId,
    required ChatMessage message,
    required String reason,
    ChatScope scope = ChatScope.publicRoom,
  }) async {
    if (!isFirebaseReady) return;
    final reportRoomId = switch (scope) {
      ChatScope.publicRoom => roomId,
      ChatScope.directMessage => 'direct_message',
      ChatScope.privateRoom => 'private_room',
    };
    if (scope == ChatScope.publicRoom && !_allowedRoomIds.contains(roomId)) {
      throw ArgumentError.value(roomId, 'roomId');
    }
    final safeReason = reason.trim();
    if (safeReason.isEmpty || safeReason.length > 120) {
      throw ArgumentError.value(reason, 'reason');
    }
    final user = await ensureSignedIn();
    if (user == null) return;
    final messageId = scope == ChatScope.publicRoom
        ? message.id
        : '${roomId}_${message.id}';
    final safeMsgId = messageId.length > 150
        ? messageId.substring(0, 150)
        : messageId;
    final safeText = message.text.length > 900
        ? message.text.substring(0, 900)
        : message.text;
    await FirebaseFirestore.instance.collection('chat_reports').add({
      'roomId': reportRoomId,
      'messageId': safeMsgId,
      'reportedUid': message.senderId,
      'messageText': safeText,
      'reason': safeReason,
      'reporterUid': user.uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Submits a user flag for inaccurate or inappropriate AI-generated output
  /// (required for Google Play AI-Generated Content policy compliance).
  static Future<bool> reportAiOutput({
    required String inputText,
    required String aiOutput,
    required String reason,
  }) async {
    if (!isFirebaseReady) return false;
    final user = await ensureSignedIn();
    if (user == null) return false;
    final safeReason = reason.trim().isEmpty
        ? 'Inaccurate or inappropriate AI response'
        : reason.trim();
    final combined = 'Q: $inputText\nA: $aiOutput';
    final safeText = combined.length > 900
        ? combined.substring(0, 900)
        : combined;
    await FirebaseFirestore.instance.collection('chat_reports').add({
      'roomId': 'ai_checker',
      'messageId': 'ai_${DateTime.now().millisecondsSinceEpoch}',
      'reportedUid': 'ai_system',
      'messageText': safeText,
      'reason': safeReason.length > 120
          ? safeReason.substring(0, 120)
          : safeReason,
      'reporterUid': user.uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return true;
  }

  // ── Super Admin & Admin Moderation APIs ───────────────────────────────────

  static const String superAdminEmail = 'indakalankarathero@gmail.com';
  static const String superAdminUid = '9aYiWMySEwhb29fzyyXLYetzmMs2';

  static bool get isSuperAdmin {
    if (!isFirebaseReady) return false;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous || !user.emailVerified) return false;
    return (user.email ?? '').trim().toLowerCase() == superAdminEmail;
  }

  /// Emits `'super_admin'`, `'admin'`, or `null` for any [uid].
  static Stream<String?> watchUserAdminRole(String uid) {
    if (!isFirebaseReady || uid.isEmpty) return Stream.value(null);
    if (uid == superAdminUid || (uid == currentUid && isSuperAdmin)) {
      return Stream.value('super_admin');
    }
    return FirebaseFirestore.instance
        .collection('app_admins')
        .doc(uid)
        .snapshots()
        .map((doc) => doc.exists ? 'admin' : null);
  }

  /// Legacy one-time orphan sweep completed; kept as a safe no-op so a fresh
  /// Super Admin install can never accidentally delete real accounts.
  static Future<int> superAdminCleanupKnownOrphans() async => 0;

  // ── Local DM List Hide / Remove ──────────────────────────────────────────

  static const String _hiddenDmPrefKey = 'pali_hidden_dm_rooms_v1';
  static final ValueNotifier<Map<String, int>> hiddenDmTimestamps =
      ValueNotifier<Map<String, int>>(const <String, int>{});
  static bool _hiddenDmLoaded = false;

  static Future<void> loadHiddenDmRooms() async {
    if (_hiddenDmLoaded) return;
    _hiddenDmLoaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_hiddenDmPrefKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      hiddenDmTimestamps.value = {
        for (final entry in decoded.entries)
          if (entry.value is num) entry.key: (entry.value as num).toInt(),
      };
    } catch (_) {}
  }

  static Future<void> hideDmRoom(String dmId) async {
    if (dmId.isEmpty) return;
    await loadHiddenDmRooms();
    final updated = Map<String, int>.from(hiddenDmTimestamps.value);
    updated[dmId] = DateTime.now().millisecondsSinceEpoch;
    hiddenDmTimestamps.value = updated;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_hiddenDmPrefKey, jsonEncode(updated));
    } catch (_) {}
  }

  static Future<void> unhideDmRoom(String dmId) async {
    if (dmId.isEmpty) return;
    await loadHiddenDmRooms();
    if (!hiddenDmTimestamps.value.containsKey(dmId)) return;
    final updated = Map<String, int>.from(hiddenDmTimestamps.value);
    updated.remove(dmId);
    hiddenDmTimestamps.value = updated;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_hiddenDmPrefKey, jsonEncode(updated));
    } catch (_) {}
  }

  static Future<void> restoreAllHiddenDmRooms() async {
    await loadHiddenDmRooms();
    hiddenDmTimestamps.value = const <String, int>{};
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_hiddenDmPrefKey);
    } catch (_) {}
  }

  // ── Dedicated Chat Settings Preferences ──────────────────────────────────

  static final ValueNotifier<ChatUserSettings> chatSettingsNotifier =
      ValueNotifier<ChatUserSettings>(const ChatUserSettings());
  static bool _chatSettingsLoaded = false;

  static Future<ChatUserSettings> loadChatUserSettings() async {
    if (_chatSettingsLoaded) return chatSettingsNotifier.value;
    _chatSettingsLoaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final loaded = ChatUserSettings(
        showOnlineStatus: prefs.getBool('pali_chat_show_online') ?? true,
        sendReadReceipts: prefs.getBool('pali_chat_read_receipts') ?? true,
        chatFontScale: (prefs.getDouble('pali_chat_font_scale') ?? 1.0).clamp(
          0.85,
          1.25,
        ),
        chatWallpaper: prefs.getString('pali_chat_wallpaper') ?? 'default',
        liveScriptPreview: prefs.getBool('pali_chat_live_preview') ?? false,
        mutePublicRoom: prefs.getBool('pali_chat_mute_public') ?? false,
      );
      chatSettingsNotifier.value = loaded;
      return loaded;
    } catch (_) {
      return chatSettingsNotifier.value;
    }
  }

  static Future<void> updateChatUserSettings({
    bool? showOnlineStatus,
    bool? sendReadReceipts,
    double? chatFontScale,
    String? chatWallpaper,
    bool? liveScriptPreview,
    bool? mutePublicRoom,
  }) async {
    await loadChatUserSettings();
    final next = chatSettingsNotifier.value.copyWith(
      showOnlineStatus: showOnlineStatus,
      sendReadReceipts: sendReadReceipts,
      chatFontScale: chatFontScale?.clamp(0.85, 1.25),
      chatWallpaper: chatWallpaper,
      liveScriptPreview: liveScriptPreview,
      mutePublicRoom: mutePublicRoom,
    );
    chatSettingsNotifier.value = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('pali_chat_show_online', next.showOnlineStatus);
      await prefs.setBool('pali_chat_read_receipts', next.sendReadReceipts);
      await prefs.setDouble('pali_chat_font_scale', next.chatFontScale);
      await prefs.setString('pali_chat_wallpaper', next.chatWallpaper);
      await prefs.setBool('pali_chat_live_preview', next.liveScriptPreview);
      await prefs.setBool('pali_chat_mute_public', next.mutePublicRoom);
    } catch (_) {}
    if (showOnlineStatus != null) {
      unawaited(syncPublicProfile(isOnline: showOnlineStatus));
    }
  }

  /// Emits `'super_admin'`, `'admin'`, or `null` for the current user.
  static Stream<String?> watchMyAdminRole() {
    if (!isFirebaseReady) return Stream.value(null);
    if (isSuperAdmin) return Stream.value('super_admin');
    final uid = currentUid;
    if (uid == null) return Stream.value(null);
    return FirebaseFirestore.instance
        .collection('app_admins')
        .doc(uid)
        .snapshots()
        .map((doc) => doc.exists ? 'admin' : null);
  }

  static Stream<ChatSanction?> watchMySanction() {
    if (!isFirebaseReady) return Stream.value(null);
    final uid = currentUid;
    if (uid == null) return Stream.value(null);
    return FirebaseFirestore.instance
        .collection('chat_sanctions')
        .doc(uid)
        .snapshots()
        .map((doc) {
          if (!doc.exists) return null;
          final s = ChatSanction.fromFirestore(doc);
          return s.isActive ? s : null;
        });
  }

  static Stream<ChatRoomSettings> watchRoomSettings(String roomId) {
    if (!isFirebaseReady || !_allowedRoomIds.contains(roomId)) {
      return Stream.value(const ChatRoomSettings());
    }
    return FirebaseFirestore.instance
        .collection('chat_room_settings')
        .doc(roomId)
        .snapshots()
        .map(
          (doc) => doc.exists
              ? ChatRoomSettings.fromFirestore(doc)
              : const ChatRoomSettings(),
        );
  }

  static Future<void> updateRoomSettings({
    String roomId = 'general',
    required String pinnedNotice,
    required bool isLocked,
    required int slowModeSeconds,
  }) async {
    if (!isFirebaseReady) return;
    final user = await ensureSignedIn();
    if (user == null) return;
    final trimmed = pinnedNotice.trim();
    final safeNotice =
        trimmed.length > 400 ? trimmed.substring(0, 400) : trimmed;
    await FirebaseFirestore.instance
        .collection('chat_room_settings')
        .doc(roomId)
        .set({
          'pinnedNotice': safeNotice,
          'isLocked': isLocked,
          'slowModeSeconds': slowModeSeconds.clamp(0, 120),
          'updatedBy': user.uid,
          'updatedAt': FieldValue.serverTimestamp(),
        });
    await logAdminAction(
      action: 'update_room_settings',
      targetUid: roomId,
      targetName: roomId,
      details: 'locked=$isLocked, slow=${slowModeSeconds}s, notice=${safeNotice.isNotEmpty}',
    );
  }

  static Stream<List<ChatReportItem>> watchReports({int limit = 60}) {
    if (!isFirebaseReady) return Stream.value(const <ChatReportItem>[]);
    return FirebaseFirestore.instance
        .collection('chat_reports')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snap) => [for (final d in snap.docs) ChatReportItem.fromFirestore(d)],
        );
  }

  static Future<void> dismissReport(String reportId) async {
    if (!isFirebaseReady || reportId.isEmpty) return;
    await FirebaseFirestore.instance
        .collection('chat_reports')
        .doc(reportId)
        .delete();
  }

  static Stream<List<ChatSanction>> watchAllSanctions() {
    if (!isFirebaseReady) return Stream.value(const <ChatSanction>[]);
    return FirebaseFirestore.instance
        .collection('chat_sanctions')
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map(
          (snap) => [for (final d in snap.docs) ChatSanction.fromFirestore(d)],
        );
  }

  static Future<void> sanctionUser({
    required String targetUid,
    required String targetName,
    required String status, // 'muted' | 'banned'
    required String reason,
    Duration? duration,
  }) async {
    if (!isFirebaseReady || targetUid.isEmpty) return;
    final user = await ensureSignedIn();
    if (user == null) return;
    final adminName =
        await getSavedDisplayName() ?? user.displayName ?? 'Admin';
    final safeReason = reason.trim().isEmpty
        ? 'Community guideline violation'
        : (reason.trim().length > 200
            ? reason.trim().substring(0, 200)
            : reason.trim());
    final payload = <String, dynamic>{
      'status': status,
      'reason': safeReason,
      'targetName': targetName.trim().isEmpty ? 'User' : targetName.trim(),
      'byUid': user.uid,
      'byName': adminName,
      'createdAt': FieldValue.serverTimestamp(),
    };
    if (status == 'muted' && duration != null) {
      payload['until'] = Timestamp.fromDate(DateTime.now().add(duration));
    }
    await FirebaseFirestore.instance
        .collection('chat_sanctions')
        .doc(targetUid)
        .set(payload);
    await logAdminAction(
      action: status == 'banned' ? 'ban_user' : 'mute_user',
      targetUid: targetUid,
      targetName: targetName,
      details: safeReason,
    );
  }

  static Future<void> removeSanction(String targetUid, String targetName) async {
    if (!isFirebaseReady || targetUid.isEmpty) return;
    await FirebaseFirestore.instance
        .collection('chat_sanctions')
        .doc(targetUid)
        .delete();
    await logAdminAction(
      action: 'unban_user',
      targetUid: targetUid,
      targetName: targetName,
      details: 'Sanction removed',
    );
  }

  static Stream<List<AdminEntry>> watchAdmins() {
    if (!isFirebaseReady) return Stream.value(const <AdminEntry>[]);
    return FirebaseFirestore.instance
        .collection('app_admins')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => [for (final d in snap.docs) AdminEntry.fromFirestore(d)]);
  }

  static Future<void> grantAdmin({
    required String targetUid,
    required String displayName,
  }) async {
    if (!isFirebaseReady || !isSuperAdmin || targetUid.isEmpty) return;
    final user = await ensureSignedIn();
    if (user == null) return;
    await FirebaseFirestore.instance.collection('app_admins').doc(targetUid).set({
      'role': 'admin',
      'displayName': displayName.trim().isEmpty ? 'Admin' : displayName.trim(),
      'grantedBy': user.uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await logAdminAction(
      action: 'grant_admin',
      targetUid: targetUid,
      targetName: displayName,
      details: 'Granted Admin role',
    );
  }

  static Future<void> revokeAdmin({
    required String targetUid,
    required String displayName,
  }) async {
    if (!isFirebaseReady || !isSuperAdmin || targetUid.isEmpty) return;
    await FirebaseFirestore.instance
        .collection('app_admins')
        .doc(targetUid)
        .delete();
    await logAdminAction(
      action: 'revoke_admin',
      targetUid: targetUid,
      targetName: displayName,
      details: 'Revoked Admin role',
    );
  }

  static Future<void> setTeacherBadge({
    required String targetUid,
    required String displayName,
    required bool isTeacher,
  }) async {
    if (!isFirebaseReady || !isSuperAdmin || targetUid.isEmpty) return;
    await FirebaseFirestore.instance
        .collection('user_profiles')
        .doc(targetUid)
        .update({
          'isTeacher': isTeacher,
          'updatedAt': FieldValue.serverTimestamp(),
        });
    await logAdminAction(
      action: isTeacher ? 'grant_teacher' : 'revoke_teacher',
      targetUid: targetUid,
      targetName: displayName,
      details: isTeacher ? 'Granted Verified Teacher badge' : 'Removed Teacher badge',
    );
  }

  static Future<void> superAdminSetUserLevel({
    required String targetUid,
    required String displayName,
    required String newLevel,
  }) async {
    if (!isFirebaseReady || !isSuperAdmin || targetUid.isEmpty) return;
    final normalized = paliRankMeta(newLevel).id;
    await FirebaseFirestore.instance
        .collection('user_profiles')
        .doc(targetUid)
        .update({
          'paliLevel': normalized,
          'rankAwardedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
    await logAdminAction(
      action: 'override_level',
      targetUid: targetUid,
      targetName: displayName,
      details: 'Set level to $normalized',
    );
  }

  static Future<int> purgeUserMessagesAndMoments({
    required String targetUid,
    required String targetName,
  }) async {
    if (!isFirebaseReady || !isSuperAdmin || targetUid.isEmpty) return 0;
    final deletedCount = await _purgeAllDataForUid(targetUid);
    await logAdminAction(
      action: 'purge_user_content',
      targetUid: targetUid,
      targetName: targetName,
      details: 'Deleted $deletedCount messages/moments/rooms',
    );
    return deletedCount;
  }

  static Future<int> clearRoomMessages({String roomId = 'general'}) async {
    if (!isFirebaseReady || !isSuperAdmin || !_allowedRoomIds.contains(roomId)) {
      return 0;
    }
    final firestore = FirebaseFirestore.instance;
    final snap = await firestore
        .collection('chat_rooms')
        .doc(roomId)
        .collection('messages')
        .limit(400)
        .get();
    if (snap.docs.isEmpty) return 0;
    final batch = firestore.batch();
    for (final doc in snap.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
    await logAdminAction(
      action: 'clear_room_messages',
      targetUid: roomId,
      targetName: roomId,
      details: 'Cleared ${snap.docs.length} messages from $roomId',
    );
    return snap.docs.length;
  }

  static Future<void> superAdminDeleteUserAccount({
    required String targetUid,
    required String targetName,
    String reason = 'Account permanently deleted by Super Admin',
  }) async {
    if (!isFirebaseReady || !isSuperAdmin || targetUid.isEmpty) return;
    if (targetUid == currentUid) return;
    final firestore = FirebaseFirestore.instance;

    await purgeUserMessagesAndMoments(
      targetUid: targetUid,
      targetName: targetName,
    );

    try {
      await firestore.collection('user_profiles').doc(targetUid).delete();
    } catch (_) {}
    try {
      await firestore.collection('users').doc(targetUid).delete();
    } catch (_) {}
    try {
      await firestore.collection('app_admins').doc(targetUid).delete();
    } catch (_) {}

    await sanctionUser(
      targetUid: targetUid,
      targetName: targetName,
      status: 'deleted_permanent',
      reason: reason,
    );
  }

  static Future<void> logAdminAction({
    required String action,
    required String targetUid,
    required String targetName,
    required String details,
  }) async {
    if (!isFirebaseReady) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null ||
        user.isAnonymous ||
        (user.email ?? '').trim().isEmpty ||
        !user.emailVerified) {
      return;
    }
    final byName = await getSavedDisplayName() ?? user.displayName ?? 'Admin';
    try {
      await FirebaseFirestore.instance.collection('admin_logs').add({
        'action': action,
        'targetUid': targetUid,
        'targetName': targetName.length > 80
            ? targetName.substring(0, 80)
            : targetName,
        'details': details.length > 300 ? details.substring(0, 300) : details,
        'byUid': user.uid,
        'byName': byName.length > 80 ? byName.substring(0, 80) : byName,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  static Stream<List<AdminLogEntry>> watchAdminLogs({int limit = 80}) {
    if (!isFirebaseReady || !isSuperAdmin) {
      return Stream.value(const <AdminLogEntry>[]);
    }
    return FirebaseFirestore.instance
        .collection('admin_logs')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snap) => [for (final d in snap.docs) AdminLogEntry.fromFirestore(d)],
        );
  }

  /// Removes archived `deleted_permanent` sanction records (and expired mutes)
  /// without affecting active bans or active mutes.
  static Future<int> clearArchivedSanctions(List<ChatSanction> items) async {
    if (!isFirebaseReady || !isSuperAdmin || items.isEmpty) return 0;
    final firestore = FirebaseFirestore.instance;
    final batch = firestore.batch();
    var count = 0;
    for (final s in items.take(400)) {
      batch.delete(firestore.collection('chat_sanctions').doc(s.targetUid));
      count++;
    }
    await batch.commit();
    return count;
  }

  /// Deletes a single audit log entry (Super Admin only).
  static Future<void> deleteAdminLog(String logId) async {
    if (!isFirebaseReady || !isSuperAdmin || logId.isEmpty) return;
    await FirebaseFirestore.instance
        .collection('admin_logs')
        .doc(logId)
        .delete();
  }

  /// Deletes all currently loaded/recent audit log entries (Super Admin only).
  static Future<int> clearAllAdminLogs() async {
    if (!isFirebaseReady || !isSuperAdmin) return 0;
    final firestore = FirebaseFirestore.instance;
    var deleted = 0;
    while (true) {
      final snap = await firestore.collection('admin_logs').limit(200).get();
      if (snap.docs.isEmpty) break;
      final batch = firestore.batch();
      for (final doc in snap.docs) {
        batch.delete(doc.reference);
        deleted++;
      }
      await batch.commit();
      if (snap.docs.length < 200) break;
    }
    return deleted;
  }
}

class AdminEntry {
  final String uid;
  final String displayName;
  final String role;
  final DateTime createdAt;

  const AdminEntry({
    required this.uid,
    required this.displayName,
    required this.role,
    required this.createdAt,
  });

  factory AdminEntry.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final ts = data['createdAt'];
    return AdminEntry(
      uid: doc.id,
      displayName: (data['displayName'] as String?) ?? 'Admin',
      role: (data['role'] as String?) ?? 'admin',
      createdAt: ts is Timestamp ? ts.toDate() : DateTime.now(),
    );
  }
}

class ChatSanction {
  final String targetUid;
  final String targetName;
  final String status; // 'muted' | 'banned'
  final String reason;
  final DateTime? until;
  final String byName;
  final DateTime createdAt;

  const ChatSanction({
    required this.targetUid,
    required this.targetName,
    required this.status,
    required this.reason,
    this.until,
    required this.byName,
    required this.createdAt,
  });

  bool get isActive {
    if (status == 'banned' || status == 'deleted_permanent') return true;
    if (until == null) return true;
    return until!.isAfter(DateTime.now());
  }

  factory ChatSanction.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final untilRaw = data['until'];
    final createdRaw = data['createdAt'];
    return ChatSanction(
      targetUid: doc.id,
      targetName: (data['targetName'] as String?) ?? 'User',
      status: (data['status'] as String?) ?? 'muted',
      reason: (data['reason'] as String?) ?? '',
      until: untilRaw is Timestamp ? untilRaw.toDate() : null,
      byName: (data['byName'] as String?) ?? 'Admin',
      createdAt: createdRaw is Timestamp ? createdRaw.toDate() : DateTime.now(),
    );
  }
}

class ChatRoomSettings {
  final String pinnedNotice;
  final bool isLocked;
  final int slowModeSeconds;

  const ChatRoomSettings({
    this.pinnedNotice = '',
    this.isLocked = false,
    this.slowModeSeconds = 0,
  });

  factory ChatRoomSettings.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return ChatRoomSettings(
      pinnedNotice: (data['pinnedNotice'] as String?) ?? '',
      isLocked: (data['isLocked'] as bool?) ?? false,
      slowModeSeconds: (data['slowModeSeconds'] as int?) ?? 0,
    );
  }
}

class ChatReportItem {
  final String id;
  final String roomId;
  final String messageId;
  final String reportedUid;
  final String messageText;
  final String reason;
  final String reporterUid;
  final DateTime createdAt;

  const ChatReportItem({
    required this.id,
    required this.roomId,
    required this.messageId,
    required this.reportedUid,
    required this.messageText,
    required this.reason,
    required this.reporterUid,
    required this.createdAt,
  });

  factory ChatReportItem.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final ts = data['createdAt'];
    return ChatReportItem(
      id: doc.id,
      roomId: (data['roomId'] as String?) ?? 'general',
      messageId: (data['messageId'] as String?) ?? '',
      reportedUid: (data['reportedUid'] as String?) ?? '',
      messageText: (data['messageText'] as String?) ?? '',
      reason: (data['reason'] as String?) ?? '',
      reporterUid: (data['reporterUid'] as String?) ?? '',
      createdAt: ts is Timestamp ? ts.toDate() : DateTime.now(),
    );
  }
}

class AdminLogEntry {
  final String id;
  final String action;
  final String targetUid;
  final String targetName;
  final String details;
  final String byName;
  final DateTime createdAt;

  const AdminLogEntry({
    required this.id,
    required this.action,
    required this.targetUid,
    required this.targetName,
    required this.details,
    required this.byName,
    required this.createdAt,
  });

  factory AdminLogEntry.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final ts = data['createdAt'];
    return AdminLogEntry(
      id: doc.id,
      action: (data['action'] as String?) ?? '',
      targetUid: (data['targetUid'] as String?) ?? '',
      targetName: (data['targetName'] as String?) ?? '',
      details: (data['details'] as String?) ?? '',
      byName: (data['byName'] as String?) ?? 'Admin',
      createdAt: ts is Timestamp ? ts.toDate() : DateTime.now(),
    );
  }
}

class ChatRateLimitException implements Exception {
  const ChatRateLimitException();
}
