import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Lightweight offline status banner that checks real DNS reachability with
/// zero extra plugin dependencies and never blocks rendering in offline mode.
class OfflineStatusBanner extends StatefulWidget {
  final bool isMyanmar;
  final VoidCallback? onRetry;

  const OfflineStatusBanner({
    super.key,
    required this.isMyanmar,
    this.onRetry,
  });

  @override
  State<OfflineStatusBanner> createState() => _OfflineStatusBannerState();
}

class _OfflineStatusBannerState extends State<OfflineStatusBanner> {
  bool _isOffline = false;
  bool _checking = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb && !Platform.environment.containsKey('FLUTTER_TEST')) {
      unawaited(_checkConnection());
      _timer = Timer.periodic(
        const Duration(seconds: 25),
        (_) => unawaited(_checkConnection()),
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _checkConnection() async {
    if (_checking || !mounted) return;
    _checking = true;
    var offline = false;
    try {
      final result = await InternetAddress.lookup('firestore.googleapis.com')
          .timeout(const Duration(seconds: 4));
      offline = result.isEmpty || result.first.rawAddress.isEmpty;
    } on Object {
      offline = true;
    } finally {
      _checking = false;
    }
    if (!mounted) return;
    if (_isOffline != offline) {
      setState(() => _isOffline = offline);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isOffline) return const SizedBox.shrink();
    final isMm = widget.isMyanmar;
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.errorContainer.withValues(alpha: 0.9),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Row(
          children: [
            Icon(
              Icons.wifi_off_rounded,
              size: 16,
              color: colors.onErrorContainer,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isMm
                    ? 'အင်တာနက် ပြတ်တောက်နေပါသည် — သင်ခန်းစာများကို Offline ဖြင့် ဆက်လေ့လာနိုင်ပါသည်'
                    : 'Offline — you can keep studying lessons without internet',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: colors.onErrorContainer,
                ),
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () {
                unawaited(_checkConnection());
                widget.onRetry?.call();
              },
              child: Text(
                isMm ? 'ပြန်စမ်း' : 'Retry',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: colors.onErrorContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
