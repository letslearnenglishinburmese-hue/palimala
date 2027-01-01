import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_version.dart';
import '../remote_app_config.dart';

/// Describes an available Play Store app update evaluated from remote config.
@immutable
class PlayStoreUpdatePrompt {
  final int installedVersionCode;
  final int latestVersionCode;
  final String latestVersionName;
  final bool isForceUpdate;
  final String playStoreUrl;
  final String notesMm;
  final String notesEn;

  const PlayStoreUpdatePrompt({
    required this.installedVersionCode,
    required this.latestVersionCode,
    required this.latestVersionName,
    required this.isForceUpdate,
    required this.playStoreUrl,
    required this.notesMm,
    required this.notesEn,
  });

  String notes(bool isMyanmar) => isMyanmar ? notesMm : notesEn;
}

/// Dual Play Store update notification system:
/// 1. Official Google Play `in_app_update` (Flexible / Immediate on Play Store installs)
/// 2. Remote GitHub version check (`assets/app_config.json` -> `appUpdate`) with
///    bilingual release notes, 24h snooze for optional updates, and Force Update.
class PlayStoreUpdateService {
  PlayStoreUpdateService._();

  static const String _snoozeCodeKey = 'pali_play_update_snooze_code';
  static const String _snoozeAtKey = 'pali_play_update_snooze_at_ms';
  static const Duration snoozeDuration = Duration(hours: 24);
  static bool _checkedThisSession = false;

  /// Parses the numeric build code from `kAppVersion` (e.g. `1.0.12+13` -> `13`).
  static int parseBuildNumber(String versionString) {
    final plus = versionString.indexOf('+');
    if (plus == -1 || plus + 1 >= versionString.length) return 0;
    return int.tryParse(versionString.substring(plus + 1).trim()) ?? 0;
  }

  /// Resolves the live installed app build number (falls back to [kAppVersion]).
  static Future<int> getInstalledVersionCode() async {
    try {
      final info = await PackageInfo.fromPlatform();
      final parsed = int.tryParse(info.buildNumber.trim());
      if (parsed != null && parsed > 0) return parsed;
    } on Object {
      // Fallback for tests or unsupported platforms.
    }
    return parseBuildNumber(kAppVersion);
  }

  /// Evaluates whether the remote [AppUpdateOptions] requires showing an update
  /// prompt for [installedVersionCode], honoring the 24h snooze for optional
  /// updates while never snoozing mandatory force updates.
  static Future<PlayStoreUpdatePrompt?> evaluateRemoteUpdate({
    required AppUpdateOptions config,
    required int installedVersionCode,
    DateTime? now,
    bool ignoreSnooze = false,
  }) async {
    if (config.latestVersionCode <= 0 || installedVersionCode <= 0) {
      return null;
    }
    final isForce =
        config.minSupportedVersionCode > 0 &&
        installedVersionCode < config.minSupportedVersionCode;
    final hasNewer = config.latestVersionCode > installedVersionCode;
    if (!isForce && !hasNewer) return null;

    if (!isForce && !ignoreSnooze) {
      final prefs = await SharedPreferences.getInstance();
      final snoozedCode = prefs.getInt(_snoozeCodeKey) ?? 0;
      final snoozedAtMs = prefs.getInt(_snoozeAtKey) ?? 0;
      if (snoozedCode == config.latestVersionCode && snoozedAtMs > 0) {
        final elapsed = (now ?? DateTime.now()).difference(
          DateTime.fromMillisecondsSinceEpoch(snoozedAtMs),
        );
        if (elapsed < snoozeDuration) {
          return null;
        }
      }
    }

    return PlayStoreUpdatePrompt(
      installedVersionCode: installedVersionCode,
      latestVersionCode: config.latestVersionCode,
      latestVersionName: config.latestVersionName,
      isForceUpdate: isForce,
      playStoreUrl: config.playStoreUrl,
      notesMm: config.notesMm,
      notesEn: config.notesEn,
    );
  }

  static Future<void> snoozeOptionalUpdate(int versionCode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_snoozeCodeKey, versionCode);
    await prefs.setInt(_snoozeAtKey, DateTime.now().millisecondsSinceEpoch);
  }

  /// Opens the app's Google Play Store listing (prefers native `market://`).
  static Future<bool> openPlayStore(String fallbackHttpsUrl) async {
    final marketUri = Uri.parse('market://details?id=com.palimala.app');
    try {
      if (await canLaunchUrl(marketUri)) {
        final ok = await launchUrl(
          marketUri,
          mode: LaunchMode.externalApplication,
        );
        if (ok) return true;
      }
    } on Object {
      // Fall through to HTTPS URL.
    }
    try {
      final webUri = Uri.parse(fallbackHttpsUrl);
      return await launchUrl(webUri, mode: LaunchMode.externalApplication);
    } on Object {
      return false;
    }
  }

  /// Method 1: Official Google Play In-App Update API (Android release only).
  /// Gracefully returns `false` on sideload APKs, iOS, desktop, debug, or tests.
  static Future<bool> tryGooglePlayInAppUpdate({
    bool forceImmediate = false,
  }) async {
    if (kIsWeb ||
        kDebugMode ||
        Platform.environment.containsKey('FLUTTER_TEST') ||
        !Platform.isAndroid) {
      return false;
    }
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.updateAvailability != UpdateAvailability.updateAvailable) {
        return false;
      }
      if (forceImmediate && info.immediateUpdateAllowed) {
        await InAppUpdate.performImmediateUpdate();
        return true;
      }
      if (info.flexibleUpdateAllowed) {
        final result = await InAppUpdate.startFlexibleUpdate();
        if (result == AppUpdateResult.success) {
          await InAppUpdate.completeFlexibleUpdate();
        }
        return true;
      }
      if (info.immediateUpdateAllowed) {
        await InAppUpdate.performImmediateUpdate();
        return true;
      }
    } on Object catch (e) {
      if (kDebugMode) {
        debugPrint('Google Play in-app update unavailable: $e');
      }
    }
    return false;
  }

  /// Combined startup check (runs once per app launch):
  /// - Tries official Google Play In-App Update (when installed from Play Store)
  /// - Checks remote `app_config.json` version and shows bilingual dialog with
  ///   Release Notes & Play Store button if Google Play didn't already handle it.
  static Future<void> checkOnStartup(
    BuildContext context, {
    required bool isMyanmar,
  }) async {
    if (_checkedThisSession ||
        kIsWeb ||
        !Platform.isAndroid ||
        Platform.environment.containsKey('FLUTTER_TEST')) {
      return;
    }
    _checkedThisSession = true;

    final installedCode = await getInstalledVersionCode();
    final remoteConfig = RemoteAppConfigRepository.current.appUpdate;
    final prompt = await evaluateRemoteUpdate(
      config: remoteConfig,
      installedVersionCode: installedCode,
    );

    // Trigger Method 1 first on Android Play Store installs.
    final handledByPlay = await tryGooglePlayInAppUpdate(
      forceImmediate: prompt?.isForceUpdate ?? false,
    );
    if (handledByPlay || prompt == null || !context.mounted) return;

    // Show Method 2 bilingual dialog (also covers sideloads & release notes).
    await showUpdateDialog(context, prompt: prompt, isMyanmar: isMyanmar);
  }

  /// Displays the bilingual Play Store update dialog.
  static Future<void> showUpdateDialog(
    BuildContext context, {
    required PlayStoreUpdatePrompt prompt,
    required bool isMyanmar,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: !prompt.isForceUpdate,
      builder: (dlgCtx) => PopScope(
        canPop: !prompt.isForceUpdate,
        child: PlayStoreUpdateDialog(prompt: prompt, isMyanmar: isMyanmar),
      ),
    );
  }
}

class PlayStoreUpdateDialog extends StatelessWidget {
  final PlayStoreUpdatePrompt prompt;
  final bool isMyanmar;

  const PlayStoreUpdateDialog({
    super.key,
    required this.prompt,
    required this.isMyanmar,
  });

  @override
  Widget build(BuildContext context) {
    final isMm = isMyanmar;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final versionLabel = prompt.latestVersionName.isNotEmpty
        ? 'v${prompt.latestVersionName}'
        : '#${prompt.latestVersionCode}';
    final notes = prompt.notes(isMm);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      icon: Icon(Icons.system_update_rounded, size: 36, color: colors.primary),
      title: Text(
        prompt.isForceUpdate
            ? (isMm ? 'အရေးကြီး အပ်ဒိတ် လိုအပ်ပါသည်' : 'Update Required')
            : (isMm ? 'ဗားရှင်းအသစ် ထွက်ပါပြီ' : 'New Update Available'),
        textAlign: TextAlign.center,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Chip(
              visualDensity: VisualDensity.compact,
              label: Text(
                'Pali Bank $versionLabel',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            prompt.isForceUpdate
                ? (isMm
                      ? 'ဆက်လက်အသုံးပြုနိုင်ရန် Google Play Store မှ နောက်ဆုံးဗားရှင်းသို့ အပ်ဒိတ်လုပ်ပေးပါ။'
                      : 'Please update to the latest version on Google Play to continue using Pali Bank.')
                : (isMm
                      ? 'Feature အသစ်များနှင့် တိုးတက်မှုများ ပါဝင်သော နောက်ဆုံးဗားရှင်းကို Google Play Store မှ ရယူနိုင်ပါပြီ။'
                      : 'A newer version with new features and improvements is ready on Google Play Store.'),
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
          ),
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                notes,
                style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
              ),
            ),
          ],
        ],
      ),
      actions: [
        if (!prompt.isForceUpdate)
          TextButton(
            onPressed: () async {
              await PlayStoreUpdateService.snoozeOptionalUpdate(
                prompt.latestVersionCode,
              );
              if (context.mounted) Navigator.pop(context);
            },
            child: Text(isMm ? 'နောက်မှ' : 'Later'),
          ),
        FilledButton.icon(
          onPressed: () async {
            await PlayStoreUpdateService.openPlayStore(prompt.playStoreUrl);
            if (!prompt.isForceUpdate && context.mounted) {
              Navigator.pop(context);
            }
          },
          icon: const Icon(Icons.shop_rounded, size: 18),
          label: Text(isMm ? 'အပ်ဒိတ် လုပ်ရန်' : 'Update Now'),
        ),
      ],
    );
  }
}
