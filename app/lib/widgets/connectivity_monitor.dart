import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/l10n.dart';
import '../core/offline_queue.dart';
import '../core/theme.dart';
import 'common.dart';

/// Watches internet reachability and tells the user when the app is offline.
///
/// The check is deliberately light: a 204 probe every 12 seconds and whenever
/// the app returns to the foreground. It is not a bandwidth monitor.
class ConnectivityMonitor extends StatefulWidget {
  const ConnectivityMonitor({
    super.key,
    required this.app,
    required this.messengerKey,
    required this.child,
  });

  final AppState app;
  final GlobalKey<ScaffoldMessengerState> messengerKey;
  final Widget child;

  @override
  State<ConnectivityMonitor> createState() => _ConnectivityMonitorState();
}

class _ConnectivityMonitorState extends State<ConnectivityMonitor>
    with WidgetsBindingObserver {
  Timer? _timer;
  bool? _online;
  bool _checking = false;
  bool _bannerVisible = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
    _timer = Timer.periodic(const Duration(seconds: 12), (_) => _check());
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _check();
    }
  }

  Future<bool> _probe() async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 4)
      ..idleTimeout = const Duration(seconds: 4);
    try {
      final request = await client
          .getUrl(Uri.parse('https://clients3.google.com/generate_204'))
          .timeout(const Duration(seconds: 5));
      final response = await request.close().timeout(
        const Duration(seconds: 5),
      );
      await response.drain<void>();
      return response.statusCode >= 200 && response.statusCode < 400;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _check() async {
    if (_checking) return;
    _checking = true;
    final online = await _probe();
    _checking = false;

    widget.app.setOnline(online);

    if (!mounted) return;
    final firstCheck = _online == null;
    final changed = !firstCheck && _online != online;
    _online = online;

    if (online) {
      _hideBanner();
      if (firstCheck) {
        _showSnack(
          id: 'online-start',
          message: _text('onlineBanner'),
          icon: Icons.wifi_rounded,
          color: const Color(0xFF2E7D4F),
        );
      } else if (changed) {
        _showSnack(
          id: 'online',
          message: _text('backOnline'),
          icon: Icons.wifi_rounded,
          color: const Color(0xFF2E7D4F),
        );
      }
      if ((firstCheck || changed) && OfflineScanQueue.instance.count > 0) {
        _flushQueue();
      }
    } else {
      _showOfflineBanner();
    }
  }

  Future<void> _flushQueue() async {
    if (!widget.app.isLoggedIn) return;
    final result = await widget.app.syncOfflineScans();
    if (!mounted || result.uploaded == 0) return;
    _hideBanner();
    _showSnack(
      id: 'queue-synced',
      message: _text('queueSynced').replaceFirst('{n}', '${result.uploaded}'),
      icon: Icons.cloud_done_rounded,
      color: const Color(0xFF2E7D4F),
    );
  }

  String _text(String key) {
    return L10n(widget.app.language).t(key);
  }

  void _showOfflineBanner() {
    if (_bannerVisible) return;
    final messenger = widget.messengerKey.currentState;
    if (messenger == null) return;
    _bannerVisible = true;
    messenger.showMaterialBanner(
      MaterialBanner(
        backgroundColor: const Color(0xFF8C3B2E),
        leading: const Icon(
          Icons.wifi_off_rounded,
          color: Colors.white,
          size: 20,
        ),
        content: Text(
          _text('offlineBanner'),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12.5,
            height: 1.35,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              _hideBanner();
              _check();
            },
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            child: Text(_text('retry')),
          ),
          IconButton(
            onPressed: _hideBanner,
            icon: const Icon(Icons.close_rounded, color: Colors.white70),
            tooltip: _text('close'),
          ),
        ],
      ),
    );
  }

  void _hideBanner() {
    if (!_bannerVisible) return;
    _bannerVisible = false;
    widget.messengerKey.currentState?.hideCurrentMaterialBanner();
  }

  void _showSnack({
    required String id,
    required String message,
    required IconData icon,
    required Color color,
  }) {
    final messenger = widget.messengerKey.currentState;
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: ValueKey(id),
          duration: const Duration(seconds: 4),
          backgroundColor: color,
          content: Row(
            children: [
              Icon(icon, color: Colors.white, size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}

/// Small color-coded chip other screens can use to show current connectivity.
class ConnectivityChip extends StatelessWidget {
  const ConnectivityChip({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final online = app.online;
    if (online == null) return const SizedBox.shrink();
    final language = app.language;
    final label = L10n(language).t(online ? 'online' : 'offline');
    final color = online ? AppColors.seed : const Color(0xFFB0553F);
    return AnimatedContainer(
      duration: AppMotion.fast,
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: AppMotion.fast,
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: color, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
