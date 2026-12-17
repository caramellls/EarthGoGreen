import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/category_style.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../core/offline_content.dart';
import '../widgets/common.dart';

class CategoryGuideScreen extends StatefulWidget {
  const CategoryGuideScreen({super.key, required this.category});

  final WasteCategoryModel category;

  @override
  State<CategoryGuideScreen> createState() => _CategoryGuideScreenState();
}

class _CategoryGuideScreenState extends State<CategoryGuideScreen> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    OfflineContent.instance.ensureLoaded().then((_) {
      if (mounted) setState(() => _ready = true);
    });
  }

  Future<void> _openSource(String? url) async {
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
    final visual = CategoryVisual.of(widget.category.slug);
    final category = widget.category;
    final tips = _ready
        ? OfflineContent.instance.tipsFor(category.slug, l.languageCode)
        : const <String>[];
    final darkColor =
        Color.lerp(visual.color, const Color(0xFF07130C), 0.45) ?? visual.color;
    return Scaffold(
      appBar: AppBar(title: Text(l.t('guideTitle'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          Reveal(
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [visual.color, darkColor],
                ),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(17),
                        ),
                        child: Icon(visual.icon, color: Colors.white, size: 28),
                      ),
                      const Spacer(),
                      Icon(
                        visual.icon,
                        size: 92,
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    category.name,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    category.description,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.86),
                      height: 1.55,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          if (category.examples.isNotEmpty)
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _CardTitle(
                    icon: Icons.category_rounded,
                    title: l.t('examples'),
                    color: visual.color,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final example in category.examples)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: visual.color.withValues(alpha: 0.09),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            example,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: visual.strong,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _CardTitle(
                  icon: Icons.public_rounded,
                  title: l.t('environmentalImpact'),
                  color: visual.color,
                ),
                const SizedBox(height: 10),
                Text(
                  category.environmentalImpact,
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _CardTitle(
                  icon: Icons.tips_and_updates_rounded,
                  title: l.t('tips'),
                  color: visual.color,
                ),
                const SizedBox(height: 10),
                Text(category.disposalTips, style: theme.textTheme.bodyMedium),
                if (tips.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  for (final tip in tips)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            size: 17,
                            color: visual.color,
                          ),
                          const SizedBox(width: 9),
                          Expanded(child: Text(tip)),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
          if (category.sourceUrl != null) ...[
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: () => _openSource(category.sourceUrl),
              icon: const Icon(Icons.link_rounded, size: 18),
              label: Text(
                '${l.t('source')}: ${category.sourceName ?? category.sourceUrl}',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CardTitle extends StatelessWidget {
  const _CardTitle({
    required this.icon,
    required this.title,
    required this.color,
  });

  final IconData icon;
  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Text(
          title,
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
