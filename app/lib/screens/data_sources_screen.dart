import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/l10n.dart';
import '../core/models.dart';
import '../core/offline_content.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

class DataSourcesScreen extends StatefulWidget {
  const DataSourcesScreen({super.key});

  @override
  State<DataSourcesScreen> createState() => _DataSourcesScreenState();
}

class _DataSourcesScreenState extends State<DataSourcesScreen> {
  bool _loading = true;
  NationalWasteModel? _national;
  List<ReferenceSourceModel> _sources = [];
  String? _scope;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await OfflineContent.instance.ensureLoaded();
    if (!mounted) return;
    setState(() {
      _national = OfflineContent.instance.nationalWaste();
      _sources = OfflineContent.instance.referenceSources();
      _loading = false;
    });
  }

  Future<void> _open(String url) async {
    if (url.isEmpty) return;
    final opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && mounted) {
      showAppSnack(
        context,
        L10n.of(context).t('openLinkFailed'),
        isError: true,
      );
    }
  }

  List<ReferenceSourceModel> get _filteredSources {
    if (_scope == null) return _sources;
    return _sources.where((source) => source.scope == _scope).toList();
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final national = _national;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.t('learnDataTitle')),
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: _loading
          ? const LoadingView()
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
              children: [
                Reveal(
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.09),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.query_stats_rounded,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            l.t('learnDataSubtitle'),
                            style: theme.textTheme.bodySmall?.copyWith(
                              height: 1.55,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (national != null) ...[
                  const SizedBox(height: 16),
                  _NationalCard(
                    data: national,
                    onOpen: () => _open(national.sourceUrl),
                  ),
                  const SizedBox(height: 12),
                  _QualityNote(data: national),
                  const SizedBox(height: 16),
                  _ProvinceCard(
                    data: national,
                    onOpen: () => _open(national.sourceUrl),
                  ),
                ],
                const SizedBox(height: 24),
                Reveal(
                  delay: const Duration(milliseconds: 60),
                  child: SectionHeader(title: l.t('referencesTitle')),
                ),
                Text(
                  l.t('referencesSubtitle'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 12),
                _ScopeFilters(
                  selected: _scope,
                  onSelected: (value) => setState(() => _scope = value),
                ),
                const SizedBox(height: 12),
                for (final source in _filteredSources) ...[
                  _SourceCard(source: source, onOpen: _open),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 8),
                Text(
                  l.t('dataFooterNote'),
                  textAlign: TextAlign.center,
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

String _thousands(String locale, num value) {
  return NumberFormat('#,##0', locale).format(value);
}

String _oneDecimal(String locale, num value) {
  return NumberFormat('#,##0.0', locale).format(value);
}

String _snapshotDate(String locale, DateTime? date) {
  if (date == null) return '';
  return DateFormat('d MMMM yyyy', locale).format(date.toLocal());
}

class _NationalCard extends StatelessWidget {
  const _NationalCard({required this.data, required this.onOpen});

  final NationalWasteModel data;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final locale = l.languageCode;
    final date = _snapshotDate(locale, data.scrapedAt);
    return SoftCard(
      radius: 26,
      padding: const EdgeInsets.all(18),
      onTap: onOpen,
      border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF1F6B44), Color(0xFF0B3B26)],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -22,
            bottom: -28,
            child: Icon(
              Icons.public_rounded,
              size: 132,
              color: Colors.white.withValues(alpha: 0.07),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.dataset_rounded,
                      size: 18,
                      color: AppColors.lime,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      l.t('dataSnapshotTitle').toUpperCase(),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.open_in_new_rounded,
                    size: 16,
                    color: AppColors.lime,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                _thousands(locale, data.wasteGeneratedTpd),
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                ),
              ),
              Text(
                '${l.t('tonPerDay')} · ${l.t('wasteGenerated')}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.72),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${_thousands(locale, data.regenciesWithData)} '
                '${l.t('regenciesWithData')}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 14),
              Container(height: 1, color: Colors.white.withValues(alpha: 0.14)),
              const SizedBox(height: 12),
              IntrinsicHeight(
                child: Row(
                  children: [
                    Expanded(
                      child: _DarkStat(
                        label: l.t('wasteManaged'),
                        value: _thousands(locale, data.wasteManagedTpd),
                        detail: '${_oneDecimal(locale, data.managedPercent)}%',
                        highlight: true,
                      ),
                    ),
                    VerticalDivider(
                      width: 18,
                      color: Colors.white.withValues(alpha: 0.16),
                    ),
                    Expanded(
                      child: _DarkStat(
                        label: l.t('wasteUnmanaged'),
                        value: _thousands(locale, data.wasteUnmanagedTpd),
                      ),
                    ),
                  ],
                ),
              ),
              if (date.isNotEmpty) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 12,
                      color: Colors.white.withValues(alpha: 0.55),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        '${l.t('snapshotLabel')} $date',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.55),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _DarkStat extends StatelessWidget {
  const _DarkStat({
    required this.label,
    required this.value,
    this.detail,
    this.highlight = false,
  });

  final String label;
  final String value;
  final String? detail;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: Colors.white.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 3),
        Wrap(
          spacing: 5,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            Text(
              value,
              style: theme.textTheme.titleMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (detail != null)
              Text(
                detail!,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: highlight ? AppColors.lime : Colors.white70,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
        Text(
          L10n.of(context).t('tonPerDay'),
          style: theme.textTheme.labelSmall?.copyWith(
            color: Colors.white.withValues(alpha: 0.45),
            fontSize: 9,
          ),
        ),
      ],
    );
  }
}

class _QualityNote extends StatelessWidget {
  const _QualityNote({required this.data});

  final NationalWasteModel data;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = isDark ? const Color(0xFFFFD27A) : const Color(0xFF8A5A00);
    final method = l
        .t('nationalMethodNote')
        .replaceFirst('{n}', '${data.regenciesWithData}');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF2B84B).withValues(alpha: isDark ? 0.14 : 0.12),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFF2B84B).withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 18, color: accent),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.t('dataQualityTitle'),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  l.t('dataQualityBody'),
                  style: theme.textTheme.bodySmall?.copyWith(height: 1.55),
                ),
                const SizedBox(height: 7),
                Text(
                  method,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProvinceCard extends StatelessWidget {
  const _ProvinceCard({required this.data, required this.onOpen});

  final NationalWasteModel data;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final provinces = [...data.provinces]
      ..sort((a, b) => b.wasteTpd.compareTo(a.wasteTpd));
    final top = provinces.take(8).toList();
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.map_rounded,
                size: 18,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l.t('provinceBreakdown'),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                onPressed: onOpen,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(l.t('openSourceLink')),
              ),
            ],
          ),
          Text(
            l.t('provinceBreakdownNote'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          for (var index = 0; index < top.length; index++) ...[
            _ProvinceRow(province: top[index]),
            if (index != top.length - 1) const SizedBox(height: 13),
          ],
        ],
      ),
    );
  }
}

class _ProvinceRow extends StatelessWidget {
  const _ProvinceRow({required this.province});

  final WasteProvinceModel province;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final locale = l.languageCode;
    final percent = province.managedPercent.clamp(0, 100).toDouble();
    return Semantics(
      label:
          '${province.name}: '
          '${_thousands(locale, province.wasteTpd)} ${l.t('tonPerDay')}, '
          '${_oneDecimal(locale, percent)}% ${l.t('wasteManaged')}',
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  province.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '${_thousands(locale, province.wasteTpd)} ${l.t('tonPerDay')}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 46,
                child: Text(
                  '${_oneDecimal(locale, percent)}%',
                  textAlign: TextAlign.right,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: percent / 100,
              minHeight: 6,
              backgroundColor: theme.colorScheme.outlineVariant.withValues(
                alpha: 0.35,
              ),
              color: theme.colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ScopeFilters extends StatelessWidget {
  const _ScopeFilters({required this.selected, required this.onSelected});

  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _ScopeChip(
          label: l.t('allScopes'),
          selected: selected == null,
          onTap: () => onSelected(null),
        ),
        _ScopeChip(
          label: l.t('nationalScope'),
          selected: selected == 'national',
          onTap: () => onSelected('national'),
        ),
        _ScopeChip(
          label: l.t('internationalScope'),
          selected: selected == 'international',
          onTap: () => onSelected('international'),
        ),
      ],
    );
  }
}

class _ScopeChip extends StatelessWidget {
  const _ScopeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primary : scheme.surface,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected
              ? Colors.transparent
              : scheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _SourceCard extends StatelessWidget {
  const _SourceCard({required this.source, required this.onOpen});

  final ReferenceSourceModel source;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final locale = l.languageCode;
    final national = source.isNational;
    final accent = national
        ? theme.colorScheme.primary
        : theme.colorScheme.secondary;
    final publisher = source.publisher.get(locale);
    final subtitle = [
      if (publisher.isNotEmpty) publisher,
      if (source.year.isNotEmpty) source.year,
    ].join(' · ');
    return SoftCard(
      padding: const EdgeInsets.all(15),
      onTap: source.primaryUrl.isEmpty ? null : () => onOpen(source.primaryUrl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.11),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  national ? Icons.flag_rounded : Icons.language_rounded,
                  size: 19,
                  color: accent,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      source.name.get(locale),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                      ),
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.open_in_new_rounded,
                size: 16,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            source.summary.get(locale),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.55,
            ),
          ),
          if (source.figures.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final figure in source.figures)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_oneDecimal(locale, figure.value)} '
                          '${figure.unit.get(locale)}',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: accent,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          figure.label.get(locale),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
          if (source.note != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: theme.brightness == Brightness.dark ? 0.35 : 0.55,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 14,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      source.note!.get(locale),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                Icons.balance_rounded,
                size: 13,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  source.license.get(locale),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              Text(
                national ? l.t('nationalScope') : l.t('internationalScope'),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          if (source.links.isNotEmpty) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 4,
              children: [
                for (final link in source.links)
                  TextButton.icon(
                    onPressed: () => onOpen(link.url),
                    icon: const Icon(Icons.open_in_new_rounded, size: 13),
                    label: Text(link.label.get(locale)),
                    style: TextButton.styleFrom(
                      foregroundColor: accent,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 36),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      textStyle: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
