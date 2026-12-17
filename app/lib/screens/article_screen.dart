import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/category_style.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../core/offline_content.dart';
import '../widgets/common.dart';

class ArticleScreen extends StatefulWidget {
  const ArticleScreen({super.key, required this.article, this.online = true});

  final ArticleModel article;
  final bool online;

  @override
  State<ArticleScreen> createState() => _ArticleScreenState();
}

class _ArticleScreenState extends State<ArticleScreen> {
  late ArticleModel _article;
  bool _loading = false;
  bool _started = false;
  bool _fromOffline = false;

  @override
  void initState() {
    super.initState();
    _article = widget.article;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.online && _article.body.isEmpty) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final payload = await AppScope.read(context).api
          .getJson('/api/v1/education/${_article.slug}');
      final data = payload['data'];
      if (!mounted) return;
      if (data is Map) {
        setState(() {
          _article = ArticleModel.fromJson(Map<String, dynamic>.from(data));
          _loading = false;
        });
        return;
      }
      setState(() => _loading = false);
    } catch (_) {
      await OfflineContent.instance.ensureLoaded();
      if (!mounted) return;
      final locale = L10n.of(context).languageCode;
      final offline = OfflineContent.instance.articleBySlug(
        _article.slug,
        locale,
      );
      if (!mounted) return;
      setState(() {
        if (offline != null) {
          _article = offline;
          _fromOffline = true;
        }
        _loading = false;
      });
    }
  }

  Future<void> _openSource() async {
    final url = _article.sourceUrl;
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
    final visual = CategoryVisual.of(_article.category);
    final wordCount = _article.body
        .expand((section) => section.paragraphs)
        .fold<int>(
          0,
          (total, text) => total + text.trim().split(RegExp(r'\s+')).length,
        );
    final readMinutes = (wordCount / 180).ceil().clamp(1, 60);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.t('article')),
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
            child: Stack(
              children: [
                Positioned(
                  right: -16,
                  bottom: -18,
                  child: Icon(
                    visual.icon,
                    size: 120,
                    color: visual.color.withValues(alpha: 0.09),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CategoryBadge(category: _article.category),
                    const SizedBox(height: 14),
                    Text(
                      _article.title,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _article.summary,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.55,
                      ),
                    ),
                    if (_article.sourceName != null) ...[
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 12,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.schedule_rounded,
                                size: 14,
                                color: visual.strong,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                l
                                    .t('readTime')
                                    .replaceFirst('{n}', '$readMinutes'),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: visual.strong,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.verified_rounded,
                                size: 15,
                                color: visual.strong,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                _article.sourceName!,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: visual.strong,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (_fromOffline) ...[
            const SizedBox(height: 14),
            OfflineNotice(message: l.t('offlineContentNote')),
          ],
          if (_loading) ...[
            const SizedBox(height: 28),
            const Center(
              child: SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 2.6),
              ),
            ),
          ] else if (_article.body.isEmpty) ...[
            const SizedBox(height: 22),
            SoftCard(
              child: Text(
                l.t('errorGeneric'),
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ] else
            for (var index = 0; index < _article.body.length; index++)
              Reveal(
                delay: Duration(milliseconds: 50 * (index > 6 ? 6 : index)),
                child: Padding(
                  padding: const EdgeInsets.only(top: 22),
                  child: _ArticleSection(
                    section: _article.body[index],
                    color: visual.color,
                  ),
                ),
              ),
          if (_article.sourceUrl != null) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _openSource,
              icon: const Icon(Icons.link_rounded, size: 18),
              label: Text(
                '${l.t('source')}: ${_article.sourceName ?? _article.sourceUrl}',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ArticleSection extends StatelessWidget {
  const _ArticleSection({required this.section, required this.color});

  final ArticleSectionModel section;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (section.heading.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 4,
                  height: 22,
                  margin: const EdgeInsets.only(top: 2, right: 10),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Expanded(
                  child: Text(
                    section.heading,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        for (final paragraph in section.paragraphs)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              paragraph,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.65),
            ),
          ),
        if (section.tips.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 4),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                for (final tip in section.tips)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.eco_rounded, size: 16, color: color),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            tip,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
