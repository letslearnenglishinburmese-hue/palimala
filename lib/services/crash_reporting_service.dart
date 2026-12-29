import 'dart:async';
import 'dart:io';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Centralized crash reporting & global error-handling service.
/// Uses Firebase Crashlytics (free Spark Plan) when Firebase is initialized,
/// and degrades cleanly to debug logging in tests, web, or offline bootstrap.
class CrashReportingService {
  CrashReportingService._();

  static bool _enabled = false;
  static bool _handlersAttached = false;

  static bool get _isSupportedPlatform =>
      !kIsWeb &&
      !Platform.environment.containsKey('FLUTTER_TEST') &&
      (Platform.isAndroid || Platform.isIOS || Platform.isMacOS);

  /// Installs FlutterError, PlatformDispatcher, and custom ErrorWidget handlers
  /// immediately at startup before `runApp`.
  static void attachGlobalErrorHandlers() {
    if (_handlersAttached) return;
    _handlersAttached = true;

    FlutterError.onError = (FlutterErrorDetails details) {
      if (kDebugMode) {
        FlutterError.presentError(details);
      }
      if (_enabled) {
        unawaited(
          FirebaseCrashlytics.instance
              .recordFlutterFatalError(details)
              .catchError((Object e) {
                if (kDebugMode) debugPrint('Crashlytics fatal log failed: $e');
              }),
        );
      }
    };

    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      if (kDebugMode) {
        debugPrint('Uncaught async error: $error\n$stack');
      }
      if (_enabled) {
        unawaited(
          FirebaseCrashlytics.instance
              .recordError(error, stack, fatal: true)
              .catchError((Object e) {
                if (kDebugMode) debugPrint('Crashlytics async log failed: $e');
              }),
        );
      }
      return true;
    };

    ErrorWidget.builder = (FlutterErrorDetails details) {
      if (kDebugMode) {
        return ErrorWidget(details.exception);
      }
      return const _FriendlyErrorCard();
    };
  }

  /// Activates Crashlytics collection once Firebase Core is ready.
  /// Disabled automatically in debug builds and widget tests to keep reports clean.
  static Future<void> markFirebaseReady() async {
    if (!_isSupportedPlatform || kDebugMode) return;
    try {
      await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(true);
      _enabled = true;
    } on Object catch (e) {
      if (kDebugMode) debugPrint('Crashlytics init skipped: $e');
    }
  }

  static void recordNonFatal(
    Object error,
    StackTrace? stack, {
    String? reason,
  }) {
    if (kDebugMode) {
      debugPrint('Non-fatal${reason != null ? ' ($reason)' : ''}: $error');
    }
    if (!_enabled) return;
    unawaited(
      FirebaseCrashlytics.instance
          .recordError(error, stack, reason: reason, fatal: false)
          .catchError((Object e) {
            if (kDebugMode) debugPrint('Crashlytics non-fatal failed: $e');
          }),
    );
  }

  static void log(String message) {
    if (!_enabled) return;
    unawaited(
      FirebaseCrashlytics.instance.log(message).catchError((Object _) {}),
    );
  }

  static void setUserId(String? uid) {
    if (!_enabled) return;
    unawaited(
      FirebaseCrashlytics.instance
          .setUserIdentifier(uid ?? '')
          .catchError((Object _) {}),
    );
  }
}

class _FriendlyErrorCard extends StatelessWidget {
  const _FriendlyErrorCard();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFFAF7F2),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(
                Icons.error_outline_rounded,
                size: 40,
                color: Color(0xFF8C1D11),
              ),
              SizedBox(height: 12),
              Text(
                'တစ်ခုခု အဆင်မပြေဖြစ်သွားပါသည်',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF221918),
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Something went wrong displaying this section.\nPlease go back or reopen the screen.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: Color(0xFF5C4B47)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
