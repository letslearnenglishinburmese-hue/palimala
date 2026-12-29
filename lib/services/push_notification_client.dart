import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Sends best-effort FCM push notification triggers via the free Cloudflare
/// Worker relay (`pali-bank-push-notifier`). Costs $0 on Firebase Spark Plan.
class PushNotificationClient {
  static const String defaultEndpoint =
      'https://pali-bank-push-notifier.palibank.workers.dev';

  /// Dispatches a push notification request for a DM or reply message.
  /// Never throws — failures are logged silently so chat sending stays instant.
  static Future<void> notifyChatMessage({
    required String type, // 'dm' | 'reply' | 'private_reply'
    required String roomId,
    required String targetUid,
    required String senderName,
    required String preview,
    String messageId = '',
    String endpoint = defaultEndpoint,
    http.Client? client,
  }) async {
    if (Firebase.apps.isEmpty) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous || !user.emailVerified) return;
    if (targetUid.isEmpty || targetUid == user.uid || roomId.isEmpty) return;

    final httpClient = client ?? http.Client();
    final ownsClient = client == null;
    try {
      final idToken = await user.getIdToken();
      if (idToken == null || idToken.isEmpty) return;
      final cleanPreview = preview.trim();
      final res = await httpClient
          .post(
            Uri.parse(endpoint),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $idToken',
            },
            body: jsonEncode({
              'type': type,
              'roomId': roomId,
              if (messageId.trim().isNotEmpty) 'messageId': messageId.trim(),
              'targetUid': targetUid,
              'senderName': senderName.trim(),
              'preview': cleanPreview.length > 140
                  ? cleanPreview.substring(0, 140)
                  : cleanPreview,
            }),
          )
          .timeout(const Duration(seconds: 6));
      if (res.statusCode >= 400 && kDebugMode) {
        debugPrint('Push relay HTTP ${res.statusCode}: ${res.body}');
      }
    } on Object catch (e) {
      if (kDebugMode) debugPrint('Push relay skipped: $e');
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  /// Sends a best-effort push alert to the Super Admin when any user (signed in
  /// or not) submits feedback. The Cloudflare Worker verifies the Firestore
  /// `user_feedback/{feedbackId}` document exists before delivering the push.
  static Future<void> notifyFeedbackSubmitted({
    required String feedbackId,
    required String category,
    required String preview,
    String senderName = 'Pali Bank User',
    String endpoint = defaultEndpoint,
    http.Client? client,
  }) async {
    if (feedbackId.trim().isEmpty) return;
    final httpClient = client ?? http.Client();
    final ownsClient = client == null;
    try {
      final cleanPreview = preview.trim();
      final res = await httpClient
          .post(
            Uri.parse(endpoint),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'type': 'feedback',
              'feedbackId': feedbackId.trim(),
              'category': category,
              'senderName': senderName.trim(),
              'preview': cleanPreview.length > 140
                  ? cleanPreview.substring(0, 140)
                  : cleanPreview,
            }),
          )
          .timeout(const Duration(seconds: 6));
      if (res.statusCode >= 400 && kDebugMode) {
        debugPrint('Feedback push HTTP ${res.statusCode}: ${res.body}');
      }
    } on Object catch (e) {
      if (kDebugMode) debugPrint('Feedback push skipped: $e');
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  /// Sends a best-effort push notification for Pāḷi Post comment activity:
  /// `'moment_comment'`, `'moment_reply'`, or `'moment_accepted'`.
  static Future<void> notifyMomentEvent({
    required String type,
    required String momentId,
    String commentId = '',
    required String senderName,
    String preview = '',
    String endpoint = defaultEndpoint,
    http.Client? client,
  }) async {
    if (Firebase.apps.isEmpty) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous || !user.emailVerified) return;
    if (momentId.trim().isEmpty) return;

    final httpClient = client ?? http.Client();
    final ownsClient = client == null;
    try {
      final idToken = await user.getIdToken();
      if (idToken == null || idToken.isEmpty) return;
      final cleanPreview = preview.trim();
      final res = await httpClient
          .post(
            Uri.parse(endpoint),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $idToken',
            },
            body: jsonEncode({
              'type': type,
              'momentId': momentId.trim(),
              if (commentId.trim().isNotEmpty) 'commentId': commentId.trim(),
              'senderName': senderName.trim(),
              'preview': cleanPreview.length > 140
                  ? cleanPreview.substring(0, 140)
                  : cleanPreview,
            }),
          )
          .timeout(const Duration(seconds: 6));
      if (res.statusCode >= 400 && kDebugMode) {
        debugPrint('Moment push HTTP ${res.statusCode}: ${res.body}');
      }
    } on Object catch (e) {
      if (kDebugMode) debugPrint('Moment push skipped: $e');
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  /// Sends a best-effort push notification for a two-way friend event:
  /// `'friend_request'` or `'friend_accepted'`.
  static Future<void> notifyFriendEvent({
    required String type,
    required String pairId,
    required String senderName,
    String endpoint = defaultEndpoint,
    http.Client? client,
  }) async {
    if (Firebase.apps.isEmpty || pairId.trim().isEmpty) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous || !user.emailVerified) return;

    final httpClient = client ?? http.Client();
    final ownsClient = client == null;
    try {
      final idToken = await user.getIdToken();
      if (idToken == null || idToken.isEmpty) return;
      final res = await httpClient
          .post(
            Uri.parse(endpoint),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $idToken',
            },
            body: jsonEncode({
              'type': type,
              'pairId': pairId.trim(),
              'senderName': senderName.trim(),
            }),
          )
          .timeout(const Duration(seconds: 6));
      if (res.statusCode >= 400 && kDebugMode) {
        debugPrint('Friend push HTTP ${res.statusCode}: ${res.body}');
      }
    } on Object catch (e) {
      if (kDebugMode) debugPrint('Friend push skipped: $e');
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  /// Broadcasts a verified Super Admin announcement to the FCM topic
  /// `palimala_announcements` via the free Cloudflare Worker relay.
  static Future<bool> notifyAnnouncementPublished({
    required String noticeId,
    String endpoint = defaultEndpoint,
    http.Client? client,
  }) async {
    if (Firebase.apps.isEmpty || noticeId.trim().isEmpty) return false;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous || !user.emailVerified) return false;

    final httpClient = client ?? http.Client();
    final ownsClient = client == null;
    try {
      final idToken = await user.getIdToken();
      if (idToken == null || idToken.isEmpty) return false;
      final res = await httpClient
          .post(
            Uri.parse(endpoint),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $idToken',
            },
            body: jsonEncode({
              'type': 'announcement',
              'noticeId': noticeId.trim(),
            }),
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode >= 400) {
        if (kDebugMode) {
          debugPrint('Announcement push HTTP ${res.statusCode}: ${res.body}');
        }
        return false;
      }
      return true;
    } on Object catch (e) {
      if (kDebugMode) debugPrint('Announcement push skipped: $e');
      return false;
    } finally {
      if (ownsClient) httpClient.close();
    }
  }
}
