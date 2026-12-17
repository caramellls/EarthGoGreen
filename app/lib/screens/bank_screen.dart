import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api_client.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

class BankScreen extends StatefulWidget {
  const BankScreen({super.key});

  @override
  State<BankScreen> createState() => _BankScreenState();
}

class _BankScreenState extends State<BankScreen> {
  final TextEditingController _search = TextEditingController();
  final ScrollController _scroll = ScrollController();
  Timer? _debounce;
  List<BankModel> _banks = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _locating = false;
  bool _started = false;
  String? _error;
  Position? _position;
  int _total = 0;
  int _offset = 0;
  String _area = '';
  double _radius = 25;
  bool _hasMore = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _scroll.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_hasMore || _loading || _loadingMore) return;
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 280) {
      _load(more: true);
    }
  }

  Map<String, String> _query({required int offset}) {
    final query = <String, String>{
      'limit': '50',
      'offset': '$offset',
      if (_search.text.trim().isNotEmpty) 'q': _search.text.trim(),
      if (_area.isNotEmpty) 'city': _area,
      if (_position != null) ...{
        'lat': _position!.latitude.toString(),
        'lng': _position!.longitude.toString(),
        'radius_km': '${_radius.round()}',
      },
    };
    return query;
  }

  Future<void> _load({bool more = false}) async {
    final app = AppScope.read(context);
    if (more) {
      setState(() => _loadingMore = true);
    } else {
      setState(() {
        _loading = true;
        _offset = 0;
      });
    }
    final offset = more ? _offset : 0;
    try {
      final payload = await app.api.getJson(
        '/api/v1/bank-sampah',
        query: _query(offset: offset),
      );
      final raw = payload['data'];
      final meta = payload['meta'];
      final banks = raw is List
          ? raw
                .whereType<Map>()
                .map(
                  (item) => BankModel.fromJson(Map<String, dynamic>.from(item)),
                )
                .toList()
          : <BankModel>[];
      if (!mounted) return;
      setState(() {
        _banks = more ? [..._banks, ...banks] : banks;
        _offset = _banks.length;
        _hasMore =
            banks.isNotEmpty &&
            _banks.length < ((meta is Map ? meta['total'] : 0) as num? ?? 0);
        if (meta is Map) {
          _total = (meta['total'] as num?)?.toInt() ?? _banks.length;
        }
        _error = null;
        _loading = false;
        _loadingMore = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = friendlyError(context, error);
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  void _onSearchChanged(String _) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), _load);
  }

  Future<void> _locate() async {
    if (_locating) return;
    if (_position != null) {
      setState(() => _position = null);
      await _load();
      return;
    }
    setState(() => _locating = true);
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          showAppSnack(
            context,
            L10n.of(context).t('bankLocationDenied'),
            isError: true,
          );
        }
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 12),
        ),
      );
      if (!mounted) return;
      setState(() => _position = position);
      await _load();
    } catch (_) {
      if (mounted) {
        showAppSnack(
          context,
          L10n.of(context).t('bankLocationDenied'),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _openMaps(BankModel bank) async {
    if (!bank.hasCoordinates) return;
    final lat = bank.latitude!;
    final lng = bank.longitude!;
    final geo = Uri.parse(
      'geo:$lat,$lng?q=${Uri.encodeComponent(bank.name)}@$lat,$lng',
    );
    final web = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$lat,$lng',
    );
    if (!await launchUrl(geo, mode: LaunchMode.externalApplication)) {
      await launchUrl(web, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _call(BankModel bank) async {
    final phone = bank.phone?.replaceAll(RegExp(r'[^0-9+]'), '') ?? '';
    if (phone.isEmpty) return;
    await launchUrl(Uri.parse('tel:$phone'));
  }

  void _openDetail(BankModel bank) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        bank.name,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    _VerificationBadge(bank: bank),
                  ],
                ),
                if (bank.locationText.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    bank.locationText,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                ],
                if (bank.areaText.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    bank.areaText,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (bank.bankType != 'unknown')
                      _Chip(
                        icon: Icons.account_balance_rounded,
                        label: bank.bankType,
                      ),
                    if (bank.distanceKm != null)
                      _Chip(
                        icon: Icons.near_me_rounded,
                        label: _distanceLabel(bank.distanceKm!),
                      ),
                    if (bank.openingHours != null)
                      _Chip(
                        icon: Icons.schedule_rounded,
                        label: bank.openingHours!,
                      ),
                    _Chip(
                      icon: Icons.dataset_rounded,
                      label: _sourceLabel(l, bank.source),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: bank.hasCoordinates
                            ? () {
                                Navigator.pop(sheetContext);
                                _openMaps(bank);
                              }
                            : null,
                        icon: const Icon(Icons.map_rounded, size: 18),
                        label: Text(l.t('bankOpenMaps')),
                      ),
                    ),
                    if (bank.phone != null) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _call(bank),
                          icon: const Icon(Icons.call_rounded, size: 18),
                          label: Text(l.t('bankCall')),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                TextButton.icon(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _openReport(bank);
                  },
                  icon: const Icon(Icons.flag_outlined, size: 18),
                  label: Text(l.t('bankReport')),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _distanceLabel(double km) {
    final l = L10n.of(context);
    return l
        .t('bankDistance')
        .replaceFirst(
          '{km}',
          km < 1 ? km.toStringAsFixed(2) : km.toStringAsFixed(1),
        );
  }

  String _sourceLabel(L10n l, String source) {
    return switch (source) {
      'satudata_jakarta' => 'Satu Data Jakarta',
      'ebank_jakarta' => 'e-Bank DLH Jakarta',
      'green_tangerang' => 'Green DLH Tangerang',
      'osm' => 'OpenStreetMap',
      _ => source,
    };
  }

  Future<void> _openReport(BankModel bank) async {
    final l = L10n.of(context);
    final reasons = <String, String>{
      'closed': l.t('bankReportClosed'),
      'wrong_address': l.t('bankReportWrongAddress'),
      'wrong_location': l.t('bankReportWrongLocation'),
      'duplicate': l.t('bankReportDuplicate'),
      'other': l.t('bankReportOther'),
    };
    var selected = 'closed';
    final note = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(l.t('bankReportTitle')),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.t('bankReportSubtitle'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final entry in reasons.entries)
                          ChoiceChip(
                            selected: selected == entry.key,
                            label: Text(
                              entry.value,
                              style: const TextStyle(fontSize: 12),
                            ),
                            onSelected: (_) =>
                                setDialogState(() => selected = entry.key),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: note,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: l.t('bankReportNote'),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: Text(l.t('cancel')),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: Text(l.t('bankReportSend')),
                ),
              ],
            );
          },
        );
      },
    );
    final noteText = note.text.trim();
    note.dispose();
    if (submitted != true || !mounted) return;
    try {
      await AppScope.read(context).api.postJson(
        '/api/v1/bank-sampah/${bank.id}/report',
        body: {
          'reason': selected,
          'note': noteText.isEmpty ? null : noteText,
          if (_position != null) ...{
            'latitude': _position!.latitude,
            'longitude': _position!.longitude,
          },
        },
      );
      if (mounted) showAppSnack(context, l.t('bankReportThanks'));
    } catch (_) {
      if (mounted) {
        showAppSnack(context, l.t('bankReportFailed'), isError: true);
      }
    }
  }

  Future<void> _openSources() async {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final app = AppScope.read(context);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.t('bankSources'),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l.t('bankSourcesNote'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 14),
                FutureBuilder<Map<String, dynamic>>(
                  future: app.api.getJson('/api/v1/bank-sampah/sources'),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    final payload = snapshot.data;
                    final raw = payload?['data'];
                    final meta = payload?['meta'];
                    if (raw is! List) {
                      return Text(l.t('bankSourcesNote'));
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final item in raw.whereType<Map>())
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                Icon(
                                  item['official'] == true
                                      ? Icons.verified_rounded
                                      : Icons.groups_rounded,
                                  size: 17,
                                  color: item['official'] == true
                                      ? AppColors.leaf
                                      : theme.colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    (item['label'] ?? '').toString(),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ),
                                Text(
                                  '${item['count']}',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (meta is Map && meta['last_sync'] != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              '${l.t('bankSources')}: ${_formatDate(meta['last_sync'].toString())}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatDate(String raw) {
    final date = DateTime.tryParse(raw)?.toLocal();
    if (date == null) return raw;
    String two(int value) => value.toString().padLeft(2, '0');
    return '${date.day}/${date.month}/${date.year} ${two(date.hour)}:${two(date.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.t('bankTitle')),
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        actions: [
          IconButton(
            tooltip: l.t('bankSources'),
            onPressed: _openSources,
            icon: const Icon(Icons.dataset_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.t('bankSubtitle'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _search,
                  onChanged: _onSearchChanged,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _load(),
                  decoration: InputDecoration(
                    hintText: l.t('bankSearchHint'),
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () {
                              _search.clear();
                              _load();
                            },
                            icon: const Icon(Icons.close_rounded),
                          ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    FilterChip(
                      selected: _position != null,
                      onSelected: (_) => _locate(),
                      avatar: _locating
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              _position == null
                                  ? Icons.my_location_rounded
                                  : Icons.check_circle_rounded,
                              size: 16,
                            ),
                      label: Text(
                        _locating ? l.t('bankLocating') : l.t('bankNearMe'),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    if (_position != null) ...[
                      const SizedBox(width: 6),
                      DropdownButton<double>(
                        value: _radius,
                        underline: const SizedBox.shrink(),
                        style: theme.textTheme.labelSmall,
                        items: const [
                          DropdownMenuItem(value: 5, child: Text('5 km')),
                          DropdownMenuItem(value: 10, child: Text('10 km')),
                          DropdownMenuItem(value: 25, child: Text('25 km')),
                          DropdownMenuItem(value: 50, child: Text('50 km')),
                        ],
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() => _radius = value);
                          _load();
                        },
                      ),
                    ],
                    const Spacer(),
                    if (!_loading)
                      Text(
                        l.t('bankResultCount').replaceFirst('{n}', '$_total'),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final area in const ['', 'Jakarta', 'Tangerang'])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            selected: _area == area,
                            onSelected: (_) {
                              setState(() => _area = area);
                              _load();
                            },
                            label: Text(
                              area.isEmpty ? l.t('bankFilterAll') : area,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const LoadingView()
                : _error != null
                ? ErrorView(message: _error, onRetry: _load)
                : _banks.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      SoftCard(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.location_off_rounded),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _position != null
                                    ? l.t('bankNoResultsNearby')
                                    : l.t('bankEmpty'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : RefreshIndicator(
                    onRefresh: () => _load(),
                    child: ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                      itemCount: _banks.length + (_hasMore ? 1 : 0) + 1,
                      itemBuilder: (context, index) {
                        if (index < _banks.length) {
                          final bank = _banks[index];
                          return Reveal(
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _BankCard(
                                bank: bank,
                                distanceLabel: bank.distanceKm == null
                                    ? null
                                    : _distanceLabel(bank.distanceKm!),
                                sourceLabel: _sourceLabel(l, bank.source),
                                onTap: () => _openDetail(bank),
                                onMaps: bank.hasCoordinates
                                    ? () => _openMaps(bank)
                                    : null,
                                onCall: bank.phone == null
                                    ? null
                                    : () => _call(bank),
                              ),
                            ),
                          );
                        }
                        if (index == _banks.length && _hasMore) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Center(
                              child: _loadingMore
                                  ? const CircularProgressIndicator()
                                  : TextButton(
                                      onPressed: () => _load(more: true),
                                      child: Text(l.t('loadMore')),
                                    ),
                            ),
                          );
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            l.t('bankDataNote'),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              height: 1.45,
                            ),
                          ),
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

class _BankCard extends StatelessWidget {
  const _BankCard({
    required this.bank,
    required this.distanceLabel,
    required this.sourceLabel,
    required this.onTap,
    this.onMaps,
    this.onCall,
  });

  final BankModel bank;
  final String? distanceLabel;
  final String sourceLabel;
  final VoidCallback onTap;
  final VoidCallback? onMaps;
  final VoidCallback? onCall;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    return SoftCard(
      padding: const EdgeInsets.all(15),
      radius: 20,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.leaf.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.storefront_rounded,
                  size: 21,
                  color: AppColors.leaf,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bank.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (bank.locationText.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        bank.locationText,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              _VerificationBadge(bank: bank),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 5,
            children: [
              if (distanceLabel != null)
                _Meta(icon: Icons.near_me_rounded, text: distanceLabel!),
              if (bank.bankType != 'unknown')
                _Meta(icon: Icons.account_balance_rounded, text: bank.bankType),
              if (bank.openingHours != null)
                _Meta(icon: Icons.schedule_rounded, text: bank.openingHours!),
              _Meta(icon: Icons.dataset_rounded, text: sourceLabel),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onMaps,
                  icon: const Icon(Icons.map_rounded, size: 17),
                  label: Text(l.t('bankOpenMaps')),
                ),
              ),
              if (onCall != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onCall,
                    icon: const Icon(Icons.call_rounded, size: 17),
                    label: Text(l.t('bankCall')),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _VerificationBadge extends StatelessWidget {
  const _VerificationBadge({required this.bank});

  final BankModel bank;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final official = bank.isOfficial;
    final color = official
        ? theme.colorScheme.primary
        : const Color(0xFFB26A00);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            official ? Icons.verified_rounded : Icons.groups_rounded,
            size: 12,
            color: color,
          ),
          const SizedBox(width: 3),
          Text(
            official ? l.t('bankOfficial') : l.t('bankCommunity'),
            style: theme.textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 4),
        Text(
          text,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
