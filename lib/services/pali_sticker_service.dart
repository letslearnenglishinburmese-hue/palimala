import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PaliSticker {
  final String id;
  final String packId;
  final String paliMm;
  final String paliRoman;
  final String meaningMm;
  final String meaningEn;
  final String file; // e.g. "sadhu.webp"
  final String emojiFallback;

  const PaliSticker({
    required this.id,
    required this.packId,
    required this.paliMm,
    required this.paliRoman,
    required this.meaningMm,
    required this.meaningEn,
    required this.file,
    required this.emojiFallback,
  });

  String label(bool isMyanmar) => isMyanmar ? paliMm : paliRoman;
  String meaning(bool isMyanmar) => isMyanmar ? meaningMm : meaningEn;

  factory PaliSticker.fromJson(Map<String, dynamic> json, String packId) {
    final id = (json['id'] as String? ?? '').trim();
    return PaliSticker(
      id: id,
      packId: packId,
      paliMm: (json['paliMm'] as String? ?? '').trim(),
      paliRoman: (json['paliRoman'] as String? ?? '').trim(),
      meaningMm: (json['meaningMm'] as String? ?? '').trim(),
      meaningEn: (json['meaningEn'] as String? ?? '').trim(),
      file: (json['file'] as String? ?? '$id.webp').trim(),
      emojiFallback: (json['emoji'] as String? ?? '🙏').trim(),
    );
  }
}

/// Manages downloadable, offline-cached Pāḷi sticker packs hosted on GitHub
/// (`assets/stickers/stickers_manifest.json`) at $0 server cost with zero APK
/// bloat.
class PaliStickerService {
  PaliStickerService._();

  static const String defaultPackId = 'pali_core_v1';
  static const String baseUrl =
      'https://raw.githubusercontent.com/letslearnenglishinburmese-hue/palimala/main/assets/stickers';
  static const String manifestUrl = '$baseUrl/stickers_manifest.json';

  /// Built-in metadata fallback so captions, Push text, and picker labels work
  /// immediately even before downloading the remote manifest or images.
  static const List<PaliSticker> builtInStickers = [
    PaliSticker(
      id: 'sadhu',
      packId: defaultPackId,
      paliMm: 'သာဓု! သာဓု!',
      paliRoman: 'Sādhu! Sādhu!',
      meaningMm: 'ကောင်းလေစွ!',
      meaningEn: 'Well said!',
      file: 'sadhu.webp',
      emojiFallback: '🙏',
    ),
    PaliSticker(
      id: 'anumodami',
      packId: defaultPackId,
      paliMm: 'အနုမောဒါမိ!',
      paliRoman: 'Anumodāmi!',
      meaningMm: 'ဝမ်းမြောက်နုမော်ပါ၏',
      meaningEn: 'I rejoice!',
      file: 'anumodami.webp',
      emojiFallback: '🪷',
    ),
    PaliSticker(
      id: 'suvatthi',
      packId: defaultPackId,
      paliMm: 'သုဝတ္ထိ ဟောတု!',
      paliRoman: 'Suvatthi hotu!',
      meaningMm: 'မင်္ဂလာပါ',
      meaningEn: 'May you be well!',
      file: 'suvatthi.webp',
      emojiFallback: '👋',
    ),
    PaliSticker(
      id: 'sukhi',
      packId: defaultPackId,
      paliMm: 'သုခီ ဟောတု!',
      paliRoman: 'Sukhī hotu!',
      meaningMm: 'ကိုယ်စိတ်ချမ်းသာပါစေ',
      meaningEn: 'May you be happy!',
      file: 'sukhi.webp',
      emojiFallback: '💛',
    ),
    PaliSticker(
      id: 'suppabhatam',
      packId: defaultPackId,
      paliMm: 'သုပ္ပဘာတံ!',
      paliRoman: 'Suppabhātaṃ!',
      meaningMm: 'မင်္ဂလာနံနက်ခင်းပါ',
      meaningEn: 'Good morning!',
      file: 'suppabhatam.webp',
      emojiFallback: '🌅',
    ),
    PaliSticker(
      id: 'subhamajjhanham',
      packId: defaultPackId,
      paliMm: 'သုဘမဇ္ဈနှံ!',
      paliRoman: 'Subhamajjhanhaṃ!',
      meaningMm: 'မင်္ဂလာနေ့လယ်ခင်းပါ',
      meaningEn: 'Good afternoon!',
      file: 'subhamajjhanham.webp',
      emojiFallback: '☀️',
    ),
    PaliSticker(
      id: 'subhasayanham',
      packId: defaultPackId,
      paliMm: 'သုဘသာယနှံ!',
      paliRoman: 'Subhasāyanhaṃ!',
      meaningMm: 'မင်္ဂလာညနေခင်းပါ',
      meaningEn: 'Good evening!',
      file: 'subhasayanham.webp',
      emojiFallback: '🌆',
    ),
    PaliSticker(
      id: 'subharatti',
      packId: defaultPackId,
      paliMm: 'သုဘရတ္တိ!',
      paliRoman: 'Subharatti!',
      meaningMm: 'ကောင်းသောညပါ',
      meaningEn: 'Good night!',
      file: 'subharatti.webp',
      emojiFallback: '🌙',
    ),
    PaliSticker(
      id: 'namo',
      packId: defaultPackId,
      paliMm: 'နမော ဗုဒ္ဓါယ',
      paliRoman: 'Namo Buddhāya',
      meaningMm: 'မြတ်စွာဘုရားအား ရှိခိုးပါ၏',
      meaningEn: 'Homage to the Buddha',
      file: 'namo.webp',
      emojiFallback: '☸️',
    ),
    PaliSticker(
      id: 'sundaram',
      packId: defaultPackId,
      paliMm: 'သုန္ဒရံ!',
      paliRoman: 'Sundaraṃ!',
      meaningMm: 'ကောင်းပါတယ်',
      meaningEn: 'Good!',
      file: 'sundaram.webp',
      emojiFallback: '👍',
    ),
    PaliSticker(
      id: 'atisundaram',
      packId: defaultPackId,
      paliMm: 'အတိသုန္ဒရံ!',
      paliRoman: 'Atisundaraṃ!',
      meaningMm: 'အထူးကောင်းမွန်ပါတယ်',
      meaningEn: 'Excellent!',
      file: 'atisundaram.webp',
      emojiFallback: '🌟',
    ),
    PaliSticker(
      id: 'bahupakaro',
      packId: defaultPackId,
      paliMm: 'ဗဟုပကာရော!',
      paliRoman: 'Bahupakāro!',
      meaningMm: 'ကျေးဇူးအများကြီးတင်ပါ၏',
      meaningEn: 'Thank you very much!',
      file: 'bahupakaro.webp',
      emojiFallback: '🙇',
    ),
    PaliSticker(
      id: 'ama',
      packId: defaultPackId,
      paliMm: 'အာမ!',
      paliRoman: 'Āma!',
      meaningMm: 'ဟုတ်ကဲ့ / ကောင်းပါပြီ',
      meaningEn: 'Yes / Okay!',
      file: 'ama.webp',
      emojiFallback: '✅',
    ),
    PaliSticker(
      id: 'khamatha',
      packId: defaultPackId,
      paliMm: 'ခမထ!',
      paliRoman: 'Khamatha!',
      meaningMm: 'သည်းခံခွင့်လွှတ်ပါ',
      meaningEn: 'Please forgive me!',
      file: 'khamatha.webp',
      emojiFallback: '🙏',
    ),
    PaliSticker(
      id: 'puna_passama',
      packId: defaultPackId,
      paliMm: 'ပုန ပဿာမ!',
      paliRoman: 'Puna passāma!',
      meaningMm: 'ပြန်ဆုံကြမယ်',
      meaningEn: 'See you again!',
      file: 'puna_passama.webp',
      emojiFallback: '✨',
    ),
    PaliSticker(
      id: 'metta',
      packId: defaultPackId,
      paliMm: 'မေတ္တာယ!',
      paliRoman: 'Mettāya!',
      meaningMm: 'မေတ္တာဖြင့်',
      meaningEn: 'With loving-kindness!',
      file: 'metta.webp',
      emojiFallback: '💗',
    ),
  ];

  static final ValueNotifier<List<PaliSticker>> stickersNotifier =
      ValueNotifier<List<PaliSticker>>(builtInStickers);
  static final ValueNotifier<bool> isDownloadingPack = ValueNotifier<bool>(false);
  static final ValueNotifier<double> downloadProgress = ValueNotifier<double>(0);
  static final ValueNotifier<int> cacheRevision = ValueNotifier<int>(0);

  static final Map<String, Future<File?>> _inFlight = {};
  static Directory? _cacheRoot;
  static int _manifestVersion = 2;
  static const _recentPrefKey = 'pali_recent_sticker_ids_v1';

  /// Records a sent sticker ID so the picker shows it in the top Recent row.
  static Future<void> recordRecentSticker(String stickerId) async {
    final clean = stickerId.trim();
    if (clean.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = (prefs.getStringList(_recentPrefKey) ?? const []).toList();
      list.remove(clean);
      list.insert(0, clean);
      if (list.length > 8) list.removeRange(8, list.length);
      await prefs.setStringList(_recentPrefKey, list);
    } on Object {
      // Non-critical convenience cache.
    }
  }

  /// Returns recently used [PaliSticker]s in most-recent-first order.
  static Future<List<PaliSticker>> getRecentStickers() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ids = prefs.getStringList(_recentPrefKey) ?? const [];
      return [
        for (final id in ids)
          if (findById(id) != null) findById(id)!,
      ];
    } on Object {
      return const [];
    }
  }

  static const Map<String, List<String>> _keywordToStickerIds = {
    'sadhu': ['sadhu'],
    'သာဓု': ['sadhu'],
    'anumod': ['anumodami'],
    'အနုမော': ['anumodami'],
    'suvatthi': ['suvatthi'],
    'သုဝတ္ထိ': ['suvatthi'],
    'hello': ['suvatthi'],
    'hi': ['suvatthi'],
    'မင်္ဂလာ': ['suvatthi', 'suppabhatam'],
    'sukhi': ['sukhi'],
    'သုခီ': ['sukhi'],
    'happy': ['sukhi'],
    'morning': ['suppabhatam'],
    'suppabhat': ['suppabhatam'],
    'နံနက်': ['suppabhatam'],
    'afternoon': ['subhamajjhanham'],
    'နေ့လယ်': ['subhamajjhanham'],
    'evening': ['subhasayanham'],
    'ညနေ': ['subhasayanham'],
    'night': ['subharatti'],
    'ည': ['subharatti'],
    'good': ['sundaram', 'atisundaram'],
    'ကောင်း': ['sundaram', 'atisundaram'],
    'excellent': ['atisundaram'],
    'thank': ['bahupakaro'],
    'ကျေးဇူး': ['bahupakaro'],
    'bahupakaro': ['bahupakaro'],
    'yes': ['ama'],
    'ok': ['ama'],
    'အာမ': ['ama'],
    'ဟုတ်': ['ama'],
    'sorry': ['khamatha'],
    'forgive': ['khamatha'],
    'ခမထ': ['khamatha'],
    'bye': ['puna_passama'],
    'see you': ['puna_passama'],
    'ပြန်ဆုံ': ['puna_passama'],
    'metta': ['metta'],
    'မေတ္တာ': ['metta'],
    'namo': ['namo'],
    'နမော': ['namo'],
  };

  /// Suggests up to 3 relevant stickers as the user types in chat.
  static List<PaliSticker> suggestForText(String input) {
    final q = input.trim().toLowerCase();
    if (q.length < 2) return const [];
    final seen = <String>{};
    final out = <PaliSticker>[];
    for (final entry in _keywordToStickerIds.entries) {
      if (q.contains(entry.key)) {
        for (final id in entry.value) {
          if (seen.add(id)) {
            final s = findById(id);
            if (s != null) out.add(s);
            if (out.length >= 3) return out;
          }
        }
      }
    }
    return out;
  }

  static PaliSticker? findById(String? stickerId) {
    final clean = stickerId?.trim() ?? '';
    if (clean.isEmpty) return null;
    for (final s in stickersNotifier.value) {
      if (s.id == clean) return s;
    }
    for (final s in builtInStickers) {
      if (s.id == clean) return s;
    }
    return null;
  }

  static Future<Directory> _getPackDir(String packId) async {
    _cacheRoot ??= await getApplicationDocumentsDirectory();
    final dir = Directory(
      '${_cacheRoot!.path}/pali_stickers/${packId}_v$_manifestVersion',
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static String remoteUrlFor(PaliSticker sticker) =>
      '$baseUrl/${sticker.packId}/${sticker.file}?v=$_manifestVersion';

  /// Fetches the latest remote sticker manifest so future packs/stickers appear
  /// without any Play Store update or Shorebird patch.
  static Future<List<PaliSticker>> refreshManifest({http.Client? client}) async {
    final httpClient = client ?? http.Client();
    final ownsClient = client == null;
    try {
      final res = await httpClient
          .get(Uri.parse(manifestUrl))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return stickersNotifier.value;
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is! Map<String, dynamic>) return stickersNotifier.value;
      final remoteVersion = (decoded['version'] as num?)?.toInt();
      final versionChanged =
          remoteVersion != null && remoteVersion > _manifestVersion;
      if (remoteVersion != null && remoteVersion >= _manifestVersion) {
        _manifestVersion = remoteVersion;
      }
      final packs = decoded['packs'];
      if (packs is! List) return stickersNotifier.value;
      final loaded = <PaliSticker>[];
      for (final rawPack in packs) {
        if (rawPack is! Map<String, dynamic>) continue;
        final packId = (rawPack['id'] as String? ?? defaultPackId).trim();
        final packImgVer = (rawPack['imageVersion'] as num?)?.toInt();
        if (packImgVer != null && packImgVer > _manifestVersion) {
          _manifestVersion = packImgVer;
        }
        final rawStickers = rawPack['stickers'];
        if (rawStickers is! List) continue;
        for (final item in rawStickers) {
          if (item is Map<String, dynamic>) {
            final s = PaliSticker.fromJson(item, packId);
            if (s.id.isNotEmpty) loaded.add(s);
          }
        }
      }
      if (loaded.isNotEmpty) {
        stickersNotifier.value = loaded;
        // Persist manifest locally for offline metadata lookup.
        final dir = await _getPackDir(defaultPackId);
        await File('${dir.parent.path}/manifest.json').writeAsBytes(res.bodyBytes);
        if (versionChanged) {
          cacheRevision.value++;
        }
      }
    } on Object catch (e) {
      if (kDebugMode) debugPrint('Sticker manifest refresh skipped: $e');
    } finally {
      if (ownsClient) httpClient.close();
    }
    return stickersNotifier.value;
  }

  /// Returns cached sticker [File] if present locally (no network call).
  static Future<File?> getCachedFile(PaliSticker sticker) async {
    try {
      final dir = await _getPackDir(sticker.packId);
      final file = File('${dir.path}/${sticker.file}');
      if (await file.exists() && await file.length() > 100) {
        return file;
      }
    } on Object {
      return null;
    }
    return null;
  }

  /// Returns local cached file or downloads it once from GitHub and caches it.
  static Future<File?> ensureStickerFile(PaliSticker sticker) {
    final existing = _inFlight[sticker.id];
    if (existing != null) return existing;
    final future = _fetchAndCache(sticker).whenComplete(() {
      _inFlight.remove(sticker.id);
    });
    _inFlight[sticker.id] = future;
    return future;
  }

  static Future<File?> _fetchAndCache(PaliSticker sticker) async {
    final cached = await getCachedFile(sticker);
    if (cached != null) return cached;
    try {
      final res = await http
          .get(Uri.parse(remoteUrlFor(sticker)))
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200 || res.bodyBytes.length < 100) return null;
      final dir = await _getPackDir(sticker.packId);
      final file = File('${dir.path}/${sticker.file}');
      await file.writeAsBytes(res.bodyBytes, flush: true);
      cacheRevision.value++;
      return file;
    } on Object catch (e) {
      if (kDebugMode) debugPrint('Sticker download failed (${sticker.id}): $e');
      return null;
    }
  }

  /// Counts how many stickers in [stickersNotifier] are already cached offline.
  static Future<int> countCachedStickers() async {
    var count = 0;
    for (final s in stickersNotifier.value) {
      if (await getCachedFile(s) != null) count++;
    }
    return count;
  }

  /// Downloads the full sticker pack once so all stickers work offline instantly.
  static Future<int> downloadAllStickers() async {
    if (isDownloadingPack.value) return 0;
    isDownloadingPack.value = true;
    downloadProgress.value = 0;
    try {
      final list = await refreshManifest();
      if (list.isEmpty) return 0;
      var ok = 0;
      for (var i = 0; i < list.length; i++) {
        final file = await ensureStickerFile(list[i]);
        if (file != null) ok++;
        downloadProgress.value = (i + 1) / list.length;
      }
      cacheRevision.value++;
      return ok;
    } finally {
      isDownloadingPack.value = false;
    }
  }
}
