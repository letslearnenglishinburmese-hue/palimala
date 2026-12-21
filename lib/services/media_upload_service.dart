import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../remote_app_config.dart';

/// Exception thrown when image upload cannot proceed (e.g. disabled, missing
/// Cloudinary config, file too large, or network failure).
class MediaUploadException implements Exception {
  final String code;
  final String messageMm;
  final String messageEn;

  const MediaUploadException({
    required this.code,
    required this.messageMm,
    required this.messageEn,
  });

  @override
  String toString() => messageEn;
}

/// Dual-backend image upload service controlled by [RemoteAppConfig.media].
///
/// - When `provider == 'cloudinary'`: uploads compressed images via unsigned
///   Cloudinary REST API (100% free tier, no Blaze Plan / Visa Card required).
/// - When `provider == 'firebase'`: uploads compressed images to Firebase
///   Storage (Blaze Plan) with zero Play Store update required once enabled.
class MediaUploadService {
  static const int maxUploadBytes = 2 * 1024 * 1024; // 2 MB hard safety cap
  static final ImagePicker _picker = ImagePicker();

  static MediaOptions get _config => RemoteAppConfigRepository.current.media;

  static bool get isImageUploadEnabled => _config.enableImageUploads;

  /// Lets the user pick and automatically resize/compress a photo.
  static Future<XFile?> pickImage({
    ImageSource source = ImageSource.gallery,
  }) async {
    final cfg = _config;
    return _picker.pickImage(
      source: source,
      maxWidth: cfg.maxImageWidth.toDouble(),
      maxHeight: cfg.maxImageWidth.toDouble(),
      imageQuality: cfg.imageQuality,
    );
  }

  /// Uploads [file] to the currently configured backend (`cloudinary` or
  /// `firebase`) under [folder] (e.g. `'chat_images'` or `'moment_images'`).
  /// Returns the public HTTPS URL.
  static Future<String> uploadImage(
    XFile file, {
    required String folder,
    http.Client? client,
  }) async {
    final cfg = _config;
    if (!cfg.enableImageUploads) {
      throw const MediaUploadException(
        code: 'disabled',
        messageMm: 'ဓာတ်ပုံတင်ခွင့်ကို ယာယီပိတ်ထားပါသည်။',
        messageEn: 'Image uploads are currently disabled.',
      );
    }

    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) {
      throw const MediaUploadException(
        code: 'empty',
        messageMm: 'ရွေးချယ်ထားသော ဓာတ်ပုံဖိုင် ဗလာဖြစ်နေပါသည်။',
        messageEn: 'The selected image file is empty.',
      );
    }
    if (bytes.length > maxUploadBytes) {
      throw const MediaUploadException(
        code: 'too_large',
        messageMm: 'ဓာတ်ပုံဖိုင်အရွယ်အစား 2MB ထက် မကျော်ရပါ။',
        messageEn: 'Image file size must be 2 MB or smaller.',
      );
    }

    if (cfg.provider == 'firebase') {
      return _uploadToFirebaseStorage(bytes: bytes, folder: folder);
    }
    return _uploadToCloudinary(
      bytes: bytes,
      fileName: file.name.isEmpty ? 'pali_image.jpg' : file.name,
      folder: folder,
      cloudName: cfg.cloudinaryCloudName,
      uploadPreset: cfg.cloudinaryUploadPreset,
      client: client,
    );
  }

  static Future<String> _uploadToCloudinary({
    required Uint8List bytes,
    required String fileName,
    required String folder,
    required String cloudName,
    required String uploadPreset,
    http.Client? client,
  }) async {
    if (cloudName.trim().isEmpty || uploadPreset.trim().isEmpty) {
      throw const MediaUploadException(
        code: 'not_configured',
        messageMm:
            'Cloudinary အချက်အလက် (Cloud Name နှင့် Upload Preset) မထည့်သွင်းရသေးပါ။ app_config.json တွင် ထည့်သွင်းပေးပါ။',
        messageEn:
            'Cloudinary is not configured yet. Please set cloudinaryCloudName and cloudinaryUploadPreset in app_config.json.',
      );
    }

    final uri = Uri.https(
      'api.cloudinary.com',
      '/v1_1/${cloudName.trim()}/image/upload',
    );
    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = uploadPreset.trim()
      ..fields['folder'] = 'palimala/$folder'
      ..files.add(
        http.MultipartFile.fromBytes('file', bytes, filename: fileName),
      );

    final httpClient = client ?? http.Client();
    try {
      final streamed = await httpClient
          .send(request)
          .timeout(const Duration(seconds: 25));
      final response = await http.Response.fromStream(streamed);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint(
          'Cloudinary upload failed (${response.statusCode}): ${response.body}',
        );
        throw const MediaUploadException(
          code: 'upload_failed',
          messageMm: 'ဓာတ်ပုံတင်၍ မရပါ။ အင်တာနက်စစ်ဆေးပြီး ထပ်ကြိုးစားပါ။',
          messageEn: 'Could not upload photo. Please check your connection.',
        );
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Unexpected Cloudinary response.');
      }
      final secureUrl = decoded['secure_url'] as String?;
      if (secureUrl == null || !secureUrl.startsWith('https://')) {
        throw const FormatException('Missing secure_url in Cloudinary response.');
      }
      return secureUrl;
    } on MediaUploadException {
      rethrow;
    } on SocketException {
      throw const MediaUploadException(
        code: 'network',
        messageMm: 'အင်တာနက် ချိတ်ဆက်မှု မရှိပါ။',
        messageEn: 'No internet connection.',
      );
    } on Object catch (error) {
      debugPrint('Cloudinary upload error: $error');
      throw const MediaUploadException(
        code: 'upload_failed',
        messageMm: 'ဓာတ်ပုံတင်ရာတွင် အမှားဖြစ်ပွားပါသည်။ ထပ်ကြိုးစားပါ။',
        messageEn: 'Photo upload failed. Please try again.',
      );
    } finally {
      if (client == null) {
        httpClient.close();
      }
    }
  }

  static Future<String> _uploadToFirebaseStorage({
    required Uint8List bytes,
    required String folder,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      throw const MediaUploadException(
        code: 'unauthenticated',
        messageMm: 'ဓာတ်ပုံတင်ရန် အကောင့်အရင်ဝင်ပါ။',
        messageEn: 'Please sign in before uploading photos.',
      );
    }
    final ts = DateTime.now().millisecondsSinceEpoch;
    final ref = FirebaseStorage.instance.ref().child(
      '$folder/$uid/${ts}_img.jpg',
    );
    try {
      await ref
          .putData(bytes, SettableMetadata(contentType: 'image/jpeg'))
          .timeout(const Duration(seconds: 25));
      final url = await ref.getDownloadURL().timeout(
        const Duration(seconds: 10),
      );
      return url;
    } on Object catch (error) {
      debugPrint('Firebase Storage upload error: $error');
      throw const MediaUploadException(
        code: 'firebase_storage_failed',
        messageMm:
            'Firebase Storage သို့ ဓာတ်ပုံတင်၍ မရပါ။ အင်တာနက်စစ်ဆေးပြီး ထပ်ကြိုးစားပါ။',
        messageEn: 'Could not upload photo to Firebase Storage.',
      );
    }
  }
}
