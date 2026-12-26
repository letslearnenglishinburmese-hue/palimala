import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_version.dart';
import 'push_notification_client.dart';

class UserFeedbackItem {
  final String id;
  final String category; // 'bug' | 'pali_correction' | 'feature' | 'other'
  final String message;
  final String? screenshotUrl;
  final String? contactEmail;
  final String? senderUid;
  final String? senderName;
  final String appVersion;
  final String language;
  final String platform;
  final String? contextLabel;
  final String status; // 'new' | 'reviewed' | 'resolved'
  final String? adminNote;
  final DateTime createdAt;

  const UserFeedbackItem({
    required this.id,
    required this.category,
    required this.message,
    this.screenshotUrl,
    this.contactEmail,
    this.senderUid,
    this.senderName,
    this.appVersion = '',
    this.language = 'my',
    this.platform = 'android',
    this.contextLabel,
    this.status = 'new',
    this.adminNote,
    required this.createdAt,
  });

  factory UserFeedbackItem.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final ts = data['createdAt'];
    final rawShot = (data['screenshotUrl'] as String?)?.trim();
    return UserFeedbackItem(
      id: doc.id,
      category: (data['category'] as String?) ?? 'other',
      message: (data['message'] as String?) ?? '',
      screenshotUrl:
          (rawShot != null && rawShot.startsWith('https://')) ? rawShot : null,
      contactEmail: (data['contactEmail'] as String?)?.trim(),
      senderUid: (data['senderUid'] as String?)?.trim(),
      senderName: (data['senderName'] as String?)?.trim(),
      appVersion: (data['appVersion'] as String?) ?? '',
      language: (data['language'] as String?) ?? 'my',
      platform: (data['platform'] as String?) ?? '',
      contextLabel: (data['contextLabel'] as String?)?.trim(),
      status: (data['status'] as String?) ?? 'new',
      adminNote: (data['adminNote'] as String?)?.trim(),
      createdAt: ts is Timestamp ? ts.toDate() : DateTime.now(),
    );
  }
}

class FeedbackRateLimitException implements Exception {
  final int remainingSeconds;
  const FeedbackRateLimitException(this.remainingSeconds);
}

class FeedbackService {
  static const _cooldownKey = 'pali_feedback_last_sent_ms';
  static const int _cooldownSeconds = 30;

  static const List<String> categories = [
    'bug',
    'pali_correction',
    'feature',
    'other',
  ];

  static String categoryLabel(String category, bool isMm) => switch (category) {
    'bug' => isMm ? 'အမှား / Bug' : 'Bug Report',
    'pali_correction' => isMm ? 'ပါဠိ / သဒ္ဒါ ပြင်ဆင်ချက်' : 'Pāḷi Correction',
    'feature' => isMm ? 'အကြံပြုချက်' : 'Suggestion',
    _ => isMm ? 'အခြား' : 'Other',
  };

  static String statusLabel(String status, bool isMm) => switch (status) {
    'reviewed' => isMm ? 'စစ်ဆေးပြီး' : 'Reviewed',
    'resolved' => isMm ? 'ပြင်ဆင်ပြီး' : 'Resolved',
    _ => isMm ? 'အသစ်' : 'New',
  };

  static Future<String> submitFeedback({
    required String category,
    required String message,
    required bool isMyanmar,
    String? screenshotUrl,
    String? contactEmail,
    String? contextLabel,
  }) async {
    if (Firebase.apps.isEmpty) {
      throw StateError('Firebase is not initialized yet.');
    }
    final cleanMsg = message.trim();
    if (cleanMsg.length < 3 || cleanMsg.length > 1000) {
      throw ArgumentError.value(message, 'message', 'Length must be 3..1000.');
    }
    if (!categories.contains(category)) {
      throw ArgumentError.value(category, 'category');
    }

    final prefs = await SharedPreferences.getInstance();
    final lastMs = prefs.getInt(_cooldownKey) ?? 0;
    final elapsedSec =
        ((DateTime.now().millisecondsSinceEpoch - lastMs) / 1000).floor();
    if (lastMs > 0 && elapsedSec < _cooldownSeconds) {
      throw FeedbackRateLimitException(_cooldownSeconds - elapsedSec);
    }

    final user = FirebaseAuth.instance.currentUser;
    final isSignedInEmail =
        user != null && !user.isAnonymous && (user.email ?? '').isNotEmpty;
    final cleanEmail = contactEmail?.trim();
    final resolvedEmail = (cleanEmail != null && cleanEmail.isNotEmpty)
        ? (cleanEmail.length > 120 ? cleanEmail.substring(0, 120) : cleanEmail)
        : (isSignedInEmail ? user.email : null);
    final savedName = prefs.getString('pali_chat_display_name')?.trim();
    final resolvedName = isSignedInEmail
        ? ((savedName != null && savedName.isNotEmpty)
              ? savedName
              : (user.displayName?.trim().isNotEmpty == true
                    ? user.displayName!.trim()
                    : null))
        : null;
    final cleanShot = screenshotUrl?.trim();
    final safeShot = (cleanShot != null &&
            cleanShot.startsWith('https://') &&
            cleanShot.length <= 1000)
        ? cleanShot
        : null;
    final cleanCtx = contextLabel?.trim();
    final safeCtx = (cleanCtx != null && cleanCtx.isNotEmpty)
        ? (cleanCtx.length > 160 ? cleanCtx.substring(0, 160) : cleanCtx)
        : null;

    final platformName = kIsWeb
        ? 'web'
        : Platform.isAndroid
        ? 'android'
        : Platform.isIOS
        ? 'ios'
        : Platform.operatingSystem;

    final docRef = FirebaseFirestore.instance.collection('user_feedback').doc();
    await docRef.set({
      'category': category,
      'message': cleanMsg,
      'screenshotUrl': ?safeShot,
      if (resolvedEmail != null && resolvedEmail.isNotEmpty)
        'contactEmail': resolvedEmail,
      if (isSignedInEmail) 'senderUid': user.uid,
      if (resolvedName != null && resolvedName.isNotEmpty)
        'senderName': resolvedName.length > 80
            ? resolvedName.substring(0, 80)
            : resolvedName,
      'appVersion': kAppVersion.length > 32
          ? kAppVersion.substring(0, 32)
          : kAppVersion,
      'language': isMyanmar ? 'my' : 'en',
      'platform': platformName,
      'contextLabel': ?safeCtx,
      'status': 'new',
      'createdAt': FieldValue.serverTimestamp(),
    });

    await prefs.setInt(_cooldownKey, DateTime.now().millisecondsSinceEpoch);

    // Best-effort push notification to Super Admin (works even when signed out).
    unawaited(
      PushNotificationClient.notifyFeedbackSubmitted(
        feedbackId: docRef.id,
        category: category,
        preview: cleanMsg,
        senderName: resolvedName ?? (isMyanmar ? 'အသုံးပြုသူ' : 'Pali Bank User'),
      ),
    );
    return docRef.id;
  }

  static Stream<List<UserFeedbackItem>> watchFeedback() {
    if (Firebase.apps.isEmpty) {
      return Stream.value(const []);
    }
    return FirebaseFirestore.instance
        .collection('user_feedback')
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map(
          (snap) => snap.docs.map(UserFeedbackItem.fromFirestore).toList(),
        );
  }

  static Future<void> updateStatus({
    required String id,
    required String status,
  }) async {
    if (Firebase.apps.isEmpty) return;
    await FirebaseFirestore.instance
        .collection('user_feedback')
        .doc(id)
        .update({
          'status': status,
          'updatedAt': FieldValue.serverTimestamp(),
        });
  }

  static Future<void> deleteFeedback(String id) async {
    if (Firebase.apps.isEmpty) return;
    await FirebaseFirestore.instance
        .collection('user_feedback')
        .doc(id)
        .delete();
  }

  static Future<int> clearResolvedFeedback() async {
    if (Firebase.apps.isEmpty) return 0;
    final snap = await FirebaseFirestore.instance
        .collection('user_feedback')
        .where('status', isEqualTo: 'resolved')
        .limit(100)
        .get();
    if (snap.docs.isEmpty) return 0;
    final batch = FirebaseFirestore.instance.batch();
    for (final doc in snap.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
    return snap.docs.length;
  }
}
