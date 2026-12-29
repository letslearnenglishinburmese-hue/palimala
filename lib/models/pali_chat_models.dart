import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Computes age/vassa dynamically by adding elapsed calendar years.
int? computePaliEffectiveYears(int? baseValue, int? createdYear) {
  if (baseValue == null) return null;
  if (createdYear == null) return baseValue;
  final elapsed = (DateTime.now().year - createdYear).clamp(0, 80);
  return baseValue + elapsed;
}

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

  int? get effectiveAge => computePaliEffectiveYears(
    age,
    profileCreatedYear,
  );

  int? get effectiveVassa => computePaliEffectiveYears(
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
