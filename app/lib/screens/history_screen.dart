import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/app_state.dart';
import '../core/category_style.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../widgets/common.dart';
import 'scan_result_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  AppState? _app;
  List<ScanHistoryItemModel> _items = [];
  String? _category;
  bool _loading = true;
  String? _error;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _app = AppScope.read(context);
    if (!_started) {
      _started = true;
      _load();
    }
  }

  Future<void> _load() async {
    final app = _app;
    if (app == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final payload = await app.api.getJson(
        '/api/v1/scans',
        query: {'limit': '50'},
      );
      final raw = payload['items'];
      final items = raw is List
          ? raw
                .whereType<Map>()
                .map(
                  (item) => ScanHistoryItemModel.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                )
                .toList()
          : <ScanHistoryItemModel>[];
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = friendlyError(context, error);
        _loading = false;
      });
    }
  }

  Future<void> _delete(ScanHistoryItemModel item) async {
    final l = L10n.of(context);
    final confirmed = await confirmAction(
      context,
      title: l.t('deleteScanConfirm'),
      confirmLabel: l.t('delete'),
      destructive: true,
    );
    if (!confirmed) return;
    final app = _app;
    if (app == null) return;
    try {
      await app.api.deleteJson('/api/v1/scans/${item.id}');
      if (!mounted) return;
      setState(() => _items.removeWhere((scan) => scan.id == item.id));
      showAppSnack(context, l.t('scanDeleted'));
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnack(context, friendlyError(context, error), isError: true);
      }
    }
  }

  void _open(ScanHistoryItemModel item) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ScanResultScreen(scanId: item.id),
      ),
    );
  }

  List<ScanHistoryItemModel> get _filtered {
    if (_category == null) return _items;
    return _items.where((item) => item.category == _category).toList();
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final filtered = _filtered;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.t('historyTitle')),
            if (_items.isNotEmpty)
              Text(
                '${_items.length} ${l.t('scanCount')}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 2, 12, 10),
            child: CategoryFilterChips(
              selected: _category,
              onSelected: (value) => setState(() => _category = value),
            ),
          ),
          Expanded(
            child: _loading
                ? const LoadingView()
                : _error != null
                ? ErrorView(message: _error, onRetry: _load)
                : RefreshIndicator(
                    onRefresh: _load,
                    child: filtered.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              const SizedBox(height: 80),
                              EmptyState(
                                icon: Icons.history_rounded,
                                title: l.t('noHistory'),
                              ),
                            ],
                          )
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final item = filtered[index];
                              return _HistoryTile(
                                item: item,
                                onTap: () => _open(item),
                                onDelete: () => _delete(item),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({
    required this.item,
    required this.onTap,
    required this.onDelete,
  });

  final ScanHistoryItemModel item;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final visual = CategoryVisual.of(item.category);
    final percent = item.confidence == null
        ? null
        : '${(item.confidence! * 100).round()}%';
    return SoftCard(
      padding: const EdgeInsets.all(10),
      radius: 20,
      onTap: onTap,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 62,
              height: 62,
              child: AuthedImage(
                path: item.imageUrl,
                fallbackIcon: visual.icon,
                fallbackColor: visual.color,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.item?.get(l.languageCode) ?? '—',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    CategoryBadge(category: item.category, compact: true),
                    if (percent != null) ...[
                      const SizedBox(width: 6),
                      Text(
                        percent,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  formatDate(context, item.createdAt, withTime: true),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: l.t('delete'),
            icon: Icon(
              Icons.more_vert_rounded,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            onSelected: (value) {
              if (value == 'delete') onDelete();
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(
                      Icons.delete_outline_rounded,
                      size: 19,
                      color: theme.colorScheme.error,
                    ),
                    const SizedBox(width: 8),
                    Text(l.t('delete')),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
