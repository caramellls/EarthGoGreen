import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

class ProvinceDashboardScreen extends StatefulWidget {
  const ProvinceDashboardScreen({super.key});

  @override
  State<ProvinceDashboardScreen> createState() =>
      _ProvinceDashboardScreenState();
}

class _ProvinceDashboardScreenState extends State<ProvinceDashboardScreen> {
  final TextEditingController _search = TextEditingController();
  ProvinceOverviewModel? _data;
  String? _error;
  bool _loading = true;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final payload = await AppScope.read(context).api
          .getJson('/api/v1/provinces');
      final raw = payload['data'];
      if (raw is! Map) throw const FormatException('Invalid province payload');
      final data = ProvinceOverviewModel.fromJson(
        Map<String, dynamic>.from(raw),
      );
      if (!mounted) return;
      setState(() {
        _data = data;
        _error = null;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = friendlyError(context, error);
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = L10n.of(context).t('errorGeneric');
        _loading = false;
      });
    }
  }

  List<ProvinceStatModel> get _filtered {
    final data = _data;
    if (data == null) return const [];
    final query = _search.text.trim().toLowerCase();
    if (query.isEmpty) return data.provinces;
    return data.provinces
        .where((province) => province.province.toLowerCase().contains(query))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.t('provinceTitle')),
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: _loading
          ? const LoadingView()
          : _error != null
          ? ErrorView(message: _error, onRetry: _load)
          : _buildBody(context, l),
    );
  }

  Widget _buildBody(BuildContext context, L10n l) {
    final data = _data!;
    final theme = Theme.of(context);
    final provinces = _filtered;
    final national = data.nationalTpd;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          Reveal(
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.forest, AppColors.forestDeep],
                ),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        l.t('provinceNational'),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: AppColors.lime,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          data.period.isEmpty ? 'SIPSN' : data.period,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatCompact(data.nationalTpd, l.languageCode),
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Text(
                          l.t('provinceTpd'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.75),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: (data.managedPercent / 100).clamp(0.0, 1.0),
                      minHeight: 8,
                      backgroundColor: Colors.white.withValues(alpha: 0.12),
                      color: AppColors.lime,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${l.t('provinceManaged')}: ${data.managedPercent.toStringAsFixed(1)}%',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _HeroStat(
                        value: formatCompact(
                          data.bsuActive.toDouble(),
                          l.languageCode,
                        ),
                        label: l.t('provinceBsu'),
                      ),
                      const SizedBox(width: 18),
                      _HeroStat(
                        value: formatCompact(
                          data.bsiActive.toDouble(),
                          l.languageCode,
                        ),
                        label: l.t('provinceBsi'),
                      ),
                      const Spacer(),
                      _HeroStat(
                        value: '${data.provinces.length}',
                        label: l.t('provinceProvinceCount'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: l.t('provinceSearch'),
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        _search.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
            ),
          ),
          const SizedBox(height: 14),
          for (var index = 0; index < provinces.length; index++)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: _ProvinceTile(
                province: provinces[index],
                rank: data.provinces.indexOf(provinces[index]) + 1,
                total: data.provinces.length,
                share: national > 0 ? provinces[index].tpd / national : 0,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ProvinceDetailScreen(
                      province: provinces[index],
                      rank: data.provinces.indexOf(provinces[index]) + 1,
                      total: data.provinces.length,
                      nationalTpd: national,
                    ),
                  ),
                ),
              ),
            ),
          if (provinces.isEmpty) SoftCard(child: Text(l.t('provinceSearch'))),
          const SizedBox(height: 8),
          Text(
            l.t('provinceSourceNote'),
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l.t('provinceLowData'),
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}

class ProvinceDetailScreen extends StatelessWidget {
  const ProvinceDetailScreen({
    super.key,
    required this.province,
    required this.rank,
    required this.total,
    required this.nationalTpd,
  });

  final ProvinceStatModel province;
  final int rank;
  final int total;
  final double nationalTpd;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final share = nationalTpd > 0 ? province.tpd / nationalTpd * 100 : 0.0;
    final managed = province.managedPercent ?? 0;
    return Scaffold(
      appBar: AppBar(
        title: Text(province.province),
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          Reveal(
            child: SoftCard(
              padding: const EdgeInsets.all(18),
              radius: 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l
                        .t('provinceCompare')
                        .replaceFirst('{rank}', '$rank')
                        .replaceFirst('{total}', '$total'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatCompact(province.tpd, l.languageCode),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          l.t('provinceTpd'),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '~ ${formatCompact(province.annualTon, l.languageCode)} ${l.t('provinceAnnual')}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l
                        .t('provinceShare')
                        .replaceFirst('{pct}', share.toStringAsFixed(1)),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: (managed / 100).clamp(0.0, 1.0),
                      minHeight: 8,
                      backgroundColor: theme.colorScheme.primary.withValues(
                        alpha: 0.1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${l.t('provinceManaged')}: ${managed.toStringAsFixed(1)}%',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _StatBlock(
                        value: formatCompact(
                          province.bsuActive.toDouble(),
                          l.languageCode,
                        ),
                        label: l.t('provinceBsu'),
                      ),
                      const SizedBox(width: 16),
                      _StatBlock(
                        value: formatCompact(
                          province.bsiActive.toDouble(),
                          l.languageCode,
                        ),
                        label: l.t('provinceBsi'),
                      ),
                      const SizedBox(width: 16),
                      _StatBlock(
                        value: '${province.cityCount}',
                        label: l
                            .t('provinceCities')
                            .replaceFirst('{n}', '')
                            .trim(),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            l.t('provinceDetail'),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          for (final city in province.cities)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: SoftCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 11,
                ),
                radius: 16,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            city.city,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (city.tpaType != null && city.tpaType!.isNotEmpty)
                            Text(
                              city.tpaType!,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${formatCompact(city.tpd, l.languageCode)} tpd',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${city.managedPercent.toStringAsFixed(1)}%',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          Text(
            l.t('provinceSourceNote'),
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProvinceTile extends StatelessWidget {
  const _ProvinceTile({
    required this.province,
    required this.rank,
    required this.total,
    required this.share,
    required this.onTap,
  });

  final ProvinceStatModel province;
  final int rank;
  final int total;
  final double share;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final managed = province.managedPercent ?? 0;
    return SoftCard(
      padding: const EdgeInsets.all(14),
      radius: 18,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$rank',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  province.province,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: (managed / 100).clamp(0.0, 1.0),
                    minHeight: 4,
                    backgroundColor: theme.colorScheme.primary.withValues(
                      alpha: 0.09,
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${l.t('provinceManaged')} ${managed.toStringAsFixed(1)}% - ${(share * 100).toStringAsFixed(1)}%',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatCompact(province.tpd, l.languageCode),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                l.t('provinceTpd'),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontSize: 9,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: theme.textTheme.titleSmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: Colors.white.withValues(alpha: 0.65),
            fontSize: 9,
          ),
        ),
      ],
    );
  }
}

class _StatBlock extends StatelessWidget {
  const _StatBlock({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontSize: 9,
            ),
          ),
        ],
      ),
    );
  }
}

String formatCompact(double value, String locale) {
  final million = locale == 'en' ? 'M' : 'jt';
  final thousand = locale == 'en' ? 'K' : 'rb';
  if (value >= 1000000) {
    return '${(value / 1000000).toStringAsFixed(2)} $million';
  }
  if (value >= 1000) {
    return '${(value / 1000).toStringAsFixed(1)} $thousand';
  }
  return value.toStringAsFixed(value >= 100 ? 0 : 1);
}
