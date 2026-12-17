import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api_client.dart';
import '../core/category_style.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../core/offline_content.dart';
import '../widgets/common.dart';

class TutorialScreen extends StatefulWidget {
  const TutorialScreen({
    super.key,
    this.tutorial,
    this.tutorialId,
    this.online = true,
  }) : assert(tutorial != null || tutorialId != null);

  final TutorialModel? tutorial;
  final String? tutorialId;
  final bool online;

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends State<TutorialScreen> {
  TutorialModel? _tutorial;
  bool _loading = false;
  bool _completing = false;
  bool _completed = false;
  String? _error;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _tutorial = widget.tutorial;
    if (_tutorial != null && _tutorial!.steps.isNotEmpty) {
      _started = true;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (_tutorial != null) {
      _loadDetails();
    } else {
      _loadById();
    }
  }

  Future<void> _loadById() async {
    final id = widget.tutorialId;
    if (id == null) return;
    setState(() => _loading = true);
    try {
      final payload = await AppScope.read(context).api
          .getJson('/api/v1/tutorials/$id');
      final data = payload['data'];
      if (!mounted) return;
      if (data is Map) {
        setState(() {
          _tutorial = TutorialModel.fromJson(Map<String, dynamic>.from(data));
          _loading = false;
        });
        return;
      }
      setState(() => _loading = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = friendlyError(context, error);
        _loading = false;
      });
    }
  }

  Future<void> _loadDetails() async {
    final current = _tutorial;
    setState(() => _loading = true);
    try {
      final payload = await AppScope.read(context).api
          .getJson('/api/v1/tutorials/${current!.id}');
      final data = payload['data'];
      if (!mounted) return;
      if (data is Map) {
        setState(() {
          _tutorial = TutorialModel.fromJson(Map<String, dynamic>.from(data));
          _loading = false;
        });
        return;
      }
      setState(() => _loading = false);
    } catch (_) {
      await OfflineContent.instance.ensureLoaded();
      if (!mounted) return;
      final locale = L10n.of(context).languageCode;
      final candidates = OfflineContent.instance.tutorials(locale);
      TutorialModel? fallback;
      for (final item in candidates) {
        if (item.id == current!.id ||
            (item.category == current.category &&
                item.title == current.title)) {
          fallback = item;
          break;
        }
      }
      if (!mounted) return;
      setState(() {
        if (fallback != null) _tutorial = fallback;
        _loading = false;
      });
    }
  }

  Future<void> _complete() async {
    final tutorial = _tutorial;
    final app = AppScope.read(context);
    if (tutorial == null || _completing || _completed) return;
    if (!widget.online) {
      showAppSnack(context, L10n.of(context).t('needOnline'), isError: true);
      return;
    }
    setState(() => _completing = true);
    final l = L10n.of(context);
    try {
      final payload = await app.api.postJson(
        '/api/v1/tutorials/${tutorial.id}/complete',
      );
      final awarded = (payload['points_awarded'] as num?)?.toInt() ?? 0;
      final balance = (payload['points_balance'] as num?)?.toInt();
      if (balance != null) app.setPoints(balance);
      app.recordActivity();
      if (!mounted) return;
      setState(() => _completed = true);
      showAppSnack(
        context,
        awarded > 0 ? '+$awarded ${l.t('points')}' : l.t('completed'),
      );
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnack(context, friendlyError(context, error), isError: true);
      }
    } finally {
      if (mounted) setState(() => _completing = false);
    }
  }

  Future<void> _openSource() async {
    final url = _tutorial?.sourceUrl;
    if (url == null || url.isEmpty) return;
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

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final tutorial = _tutorial;
    if (_error != null && tutorial == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l.t('tutorial'))),
        body: ErrorView(message: _error, onRetry: _loadById),
      );
    }
    if (tutorial == null || (_loading && tutorial.steps.isEmpty)) {
      return Scaffold(
        appBar: AppBar(title: Text(l.t('tutorial'))),
        body: const LoadingView(),
      );
    }
    final visual = CategoryVisual.of(tutorial.category);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.t('tutorial')),
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  visual.color.withValues(alpha: 0.2),
                  visual.color.withValues(alpha: 0.06),
                ],
              ),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: visual.color.withValues(alpha: 0.16)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: visual.color.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Icon(
                        Icons.handyman_rounded,
                        color: visual.color,
                        size: 24,
                      ),
                    ),
                    const Spacer(),
                    CategoryBadge(category: tutorial.category),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  tutorial.title,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  tutorial.summary,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _MetaPill(
                      icon: Icons.signal_cellular_alt_rounded,
                      label: difficultyLabel(context, tutorial.difficulty),
                      color: visual.strong,
                    ),
                    _MetaPill(
                      icon: Icons.schedule_rounded,
                      label: '${tutorial.durationMinutes} ${l.t('minutes')}',
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    _MetaPill(
                      icon: Icons.format_list_numbered_rounded,
                      label: l
                          .t('stepsLabel')
                          .replaceFirst('{n}', '${tutorial.steps.length}'),
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    _MetaPill(
                      icon: Icons.bolt_rounded,
                      label: '+${tutorial.pointsReward} ${l.t('points')}',
                      color: const Color(0xFFB07A00),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (_loading) ...[
            const SizedBox(height: 20),
            const Center(
              child: SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              ),
            ),
          ],
          if (tutorial.tools.isNotEmpty || tutorial.materials.isNotEmpty) ...[
            const SizedBox(height: 20),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ListBlock(
                    icon: Icons.build_circle_rounded,
                    title: l.t('tools'),
                    items: tutorial.tools,
                    color: visual.color,
                  ),
                  if (tutorial.tools.isNotEmpty &&
                      tutorial.materials.isNotEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider(height: 1),
                    ),
                  _ListBlock(
                    icon: Icons.inventory_2_rounded,
                    title: l.t('materials'),
                    items: tutorial.materials,
                    color: visual.color,
                  ),
                ],
              ),
            ),
          ],
          if (tutorial.steps.isNotEmpty) ...[
            const SizedBox(height: 24),
            SectionHeader(title: l.t('steps')),
            SoftCard(
              child: Column(
                children: [
                  for (var index = 0; index < tutorial.steps.length; index++)
                    Reveal(
                      delay: Duration(
                        milliseconds: 35 * (index > 6 ? 6 : index),
                      ),
                      child: _StepRow(
                        index: index,
                        step: tutorial.steps[index],
                        color: visual.strong,
                        last: index == tutorial.steps.length - 1,
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (tutorial.sourceUrl != null) ...[
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: _openSource,
              icon: const Icon(Icons.link_rounded, size: 18),
              label: Text(
                '${l.t('source')}: ${tutorial.sourceName ?? tutorial.sourceUrl}',
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (!widget.online) ...[
            OfflineNotice(message: l.t('needOnline')),
            const SizedBox(height: 10),
          ],
          FilledButton.icon(
            onPressed: _completed || _completing || !widget.online
                ? null
                : _complete,
            icon: _completing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  )
                : Icon(
                    _completed
                        ? Icons.check_circle_rounded
                        : Icons.task_alt_rounded,
                    size: 20,
                  ),
            label: Text(
              _completed
                  ? l.t('completed')
                  : '${l.t('markComplete')} · +${tutorial.pointsReward}',
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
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

class _ListBlock extends StatelessWidget {
  const _ListBlock({
    required this.icon,
    required this.title,
    required this.items,
    required this.color,
  });

  final IconData icon;
  final String title;
  final List<String> items;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 17, color: color),
            const SizedBox(width: 7),
            Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        if (items.isEmpty)
          Text(
            '—',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in items)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    item,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.index,
    required this.step,
    required this.color,
    required this.last,
  });

  final int index;
  final TutorialStepModel step;
  final Color color;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final locale = L10n.of(context).languageCode;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '${index + 1}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (!last)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    color: color.withValues(alpha: 0.16),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 18, top: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    step.title.get(locale),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    step.description.get(locale),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.55,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
