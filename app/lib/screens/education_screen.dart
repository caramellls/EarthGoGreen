import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/api_client.dart';
import '../core/app_state.dart';
import '../core/category_style.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../core/offline_content.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'article_screen.dart';
import 'data_sources_screen.dart';
import 'quiz_screen.dart';
import 'tutorial_screen.dart';

class EducationScreen extends StatefulWidget {
  const EducationScreen({super.key});

  @override
  State<EducationScreen> createState() => _EducationScreenState();
}

class _EducationScreenState extends State<EducationScreen>
    with AutomaticKeepAliveClientMixin {
  final TextEditingController _searchController = TextEditingController();
  AppState? _app;
  List<ArticleModel> _articles = [];
  List<TutorialModel> _tutorials = [];
  String? _category;
  bool _tutorialTab = false;
  bool _loading = true;
  bool _offline = false;
  String? _error;
  String _lastLanguage = '';

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = AppScope.read(context);
    if (!identical(_app, app)) {
      _app?.removeListener(_onAppChanged);
      _app = app;
      app.addListener(_onAppChanged);
      _lastLanguage = app.language;
      _load();
    }
  }

  @override
  void dispose() {
    _app?.removeListener(_onAppChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onAppChanged() {
    final app = _app;
    if (app == null || !mounted) return;
    if (app.language != _lastLanguage) {
      _lastLanguage = app.language;
      _load(silent: true);
    }
  }

  Future<void> _load({bool silent = false}) async {
    final app = _app;
    if (app == null) return;
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      await OfflineContent.instance.ensureLoaded();
      final responses = await Future.wait<Map<String, dynamic>>([
        app.api.getJson('/api/v1/education', query: {'limit': '50'}),
        app.api.getJson('/api/v1/tutorials', query: {'limit': '50'}),
      ]);
      if (!mounted) return;
      setState(() {
        _articles = _parseArticles(responses[0]['data']);
        _tutorials = _parseTutorials(responses[1]['data']);
        _offline = false;
        _error = null;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      if (error.isNetwork) {
        _useOffline(app.language);
      } else {
        setState(() {
          _error = friendlyError(context, error);
          _loading = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      _useOffline(app.language);
    }
  }

  void _useOffline(String language) {
    final offline = OfflineContent.instance;
    setState(() {
      _articles = offline.articles(language);
      _tutorials = offline.tutorials(language);
      _offline = true;
      _error = null;
      _loading = false;
    });
  }

  List<ArticleModel> _parseArticles(dynamic raw) {
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map((item) => ArticleModel.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  List<TutorialModel> _parseTutorials(dynamic raw) {
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map((item) => TutorialModel.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  List<ArticleModel> get _filteredArticles {
    final query = _searchController.text.trim().toLowerCase();
    return _articles.where((article) {
      if (_category != null && article.category != _category) return false;
      if (query.isEmpty) return true;
      return article.title.toLowerCase().contains(query) ||
          article.summary.toLowerCase().contains(query);
    }).toList();
  }

  List<TutorialModel> get _filteredTutorials {
    final query = _searchController.text.trim().toLowerCase();
    return _tutorials.where((tutorial) {
      if (_category != null && tutorial.category != _category) return false;
      if (query.isEmpty) return true;
      return tutorial.title.toLowerCase().contains(query) ||
          tutorial.summary.toLowerCase().contains(query);
    }).toList();
  }

  void _openArticle(ArticleModel article) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ArticleScreen(article: article, online: !_offline),
      ),
    );
  }

  void _openTutorial(TutorialModel tutorial) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TutorialScreen(
          tutorial: tutorial,
          tutorialId: _offline ? null : tutorial.id,
          online: !_offline,
        ),
      ),
    );
  }

  void _openDataSources() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const DataSourcesScreen()));
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final articles = _filteredArticles;
    final tutorials = _filteredTutorials;
    final national = OfflineContent.instance.nationalWaste();
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: _loading && _articles.isEmpty && _tutorials.isEmpty
            ? const LoadingView()
            : _error != null && _articles.isEmpty && _tutorials.isEmpty
            ? ErrorView(message: _error, onRetry: _load)
            : RefreshIndicator(
                onRefresh: () => _load(silent: true),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 128),
                  children: [
                    Reveal(
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l.t('educationTitle'),
                                  style: theme.textTheme.headlineSmall,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  l.t('educationSubtitle'),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary.withValues(
                                alpha: 0.1,
                              ),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.dataset_rounded,
                                  size: 13,
                                  color: theme.colorScheme.primary,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  '${_articles.length + _tutorials.length}',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.primary,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (national != null) ...[
                      const SizedBox(height: 16),
                      _LearnDataCard(data: national, onTap: _openDataSources),
                    ],
                    const SizedBox(height: 14),
                    Reveal(
                      delay: const Duration(milliseconds: 40),
                      child: _QuizBanner(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const QuizScreen(),
                          ),
                        ),
                      ),
                    ),
                    if (_offline) ...[
                      const SizedBox(height: 14),
                      OfflineNotice(message: l.t('offlineContentNote')),
                    ],
                    const SizedBox(height: 18),
                    Reveal(
                      delay: const Duration(milliseconds: 60),
                      child: TextField(
                        controller: _searchController,
                        onChanged: (_) => setState(() {}),
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: l.t('searchHint'),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 21,
                          ),
                          suffixIcon: _searchController.text.isEmpty
                              ? null
                              : IconButton(
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {});
                                  },
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 19,
                                  ),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Reveal(
                      delay: const Duration(milliseconds: 90),
                      child: _SegmentedTabs(
                        tutorialTab: _tutorialTab,
                        articleCount: _articles.length,
                        tutorialCount: _tutorials.length,
                        onChanged: (value) =>
                            setState(() => _tutorialTab = value),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Reveal(
                      delay: const Duration(milliseconds: 120),
                      child: CategoryFilterChips(
                        selected: _category,
                        onSelected: (value) =>
                            setState(() => _category = value),
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (_tutorialTab)
                      if (tutorials.isEmpty)
                        EmptyState(
                          icon: Icons.menu_book_rounded,
                          title: l.t('noResults'),
                        )
                      else
                        for (var i = 0; i < tutorials.length; i++) ...[
                          _TutorialCard(
                            tutorial: tutorials[i],
                            delay: Duration(milliseconds: 40 * (i > 8 ? 8 : i)),
                            onTap: () => _openTutorial(tutorials[i]),
                          ),
                          const SizedBox(height: 10),
                        ]
                    else if (articles.isEmpty)
                      EmptyState(
                        icon: Icons.article_rounded,
                        title: l.t('noResults'),
                      )
                    else
                      for (var i = 0; i < articles.length; i++) ...[
                        _ArticleCard(
                          article: articles[i],
                          delay: Duration(milliseconds: 40 * (i > 8 ? 8 : i)),
                          onTap: () => _openArticle(articles[i]),
                        ),
                        const SizedBox(height: 10),
                      ],
                    const SizedBox(height: 14),
                    Center(
                      child: Text(
                        'KLHK / SIPSN · Waste4Change',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _QuizBanner extends StatelessWidget {
  const _QuizBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    return SoftCard(
      padding: const EdgeInsets.all(16),
      radius: 22,
      color: theme.colorScheme.primary.withValues(
        alpha: theme.brightness == Brightness.dark ? 0.16 : 0.08,
      ),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.quiz_rounded,
              color: theme.colorScheme.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.t('quizTitle'),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l.t('quizCardDesc'),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.play_circle_fill_rounded,
            color: theme.colorScheme.primary,
            size: 28,
          ),
        ],
      ),
    );
  }
}

class _LearnDataCard extends StatelessWidget {
  const _LearnDataCard({required this.data, required this.onTap});

  final NationalWasteModel data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final locale = l.languageCode;
    return SoftCard(
      radius: 26,
      padding: const EdgeInsets.all(18),
      onTap: onTap,
      border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF1F6B44), Color(0xFF0B3B26)],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -24,
            bottom: -30,
            child: Icon(
              Icons.public_rounded,
              size: 124,
              color: Colors.white.withValues(alpha: 0.07),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.dataset_rounded,
                      size: 17,
                      color: AppColors.lime,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      l.t('learnDataTitle').toUpperCase(),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 16,
                    color: AppColors.lime,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [
                  Text(
                    NumberFormat(
                      '#,##0',
                      locale,
                    ).format(data.wasteGeneratedTpd),
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      l.t('tonPerDay'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.68),
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                '${l.t('wasteGenerated')} · '
                '${data.regenciesWithData} ${l.t('regenciesWithData')}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 13),
              Container(height: 1, color: Colors.white.withValues(alpha: 0.14)),
              const SizedBox(height: 11),
              Row(
                children: [
                  Expanded(
                    child: _LearnStat(
                      label: l.t('wasteManaged'),
                      value: NumberFormat(
                        '#,##0',
                        locale,
                      ).format(data.wasteManagedTpd),
                      detail:
                          '${NumberFormat('#,##0.0', locale).format(data.managedPercent)}%',
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 32,
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _LearnStat(
                      label: l.t('wasteUnmanaged'),
                      value: NumberFormat(
                        '#,##0',
                        locale,
                      ).format(data.wasteUnmanagedTpd),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 11),
              Row(
                children: [
                  Text(
                    l.t('viewDataSources'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: AppColors.lime,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 13,
                    color: AppColors.lime,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      data.siteLabel,
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.48),
                        fontSize: 9,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LearnStat extends StatelessWidget {
  const _LearnStat({required this.label, required this.value, this.detail});

  final String label;
  final String value;
  final String? detail;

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
            fontSize: 10,
          ),
        ),
        const SizedBox(height: 2),
        Wrap(
          spacing: 5,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            Text(
              value,
              style: theme.textTheme.titleSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (detail != null)
              Text(
                detail!,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: AppColors.lime,
                  fontWeight: FontWeight.w700,
                  fontSize: 10,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _SegmentedTabs extends StatelessWidget {
  const _SegmentedTabs({
    required this.tutorialTab,
    required this.articleCount,
    required this.tutorialCount,
    required this.onChanged,
  });

  final bool tutorialTab;
  final int articleCount;
  final int tutorialCount;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    Widget item({
      required String label,
      required int count,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: selected ? theme.colorScheme.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    '$label · $count',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: selected
                          ? theme.colorScheme.onPrimary
                          : theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: [
          item(
            label: l.t('articles'),
            count: articleCount,
            selected: !tutorialTab,
            onTap: () => onChanged(false),
          ),
          item(
            label: l.t('tutorials'),
            count: tutorialCount,
            selected: tutorialTab,
            onTap: () => onChanged(true),
          ),
        ],
      ),
    );
  }
}

class _ArticleCard extends StatelessWidget {
  const _ArticleCard({
    required this.article,
    required this.onTap,
    this.delay = Duration.zero,
  });

  final ArticleModel article;
  final VoidCallback onTap;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final visual = CategoryVisual.of(article.category);
    return SoftCard(
      padding: const EdgeInsets.all(15),
      onTap: onTap,
      delay: delay,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: visual.color.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(visual.icon, size: 21, color: visual.color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  article.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right_rounded,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            article.summary,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              CategoryBadge(category: article.category, compact: true),
              const Spacer(),
              if (article.sourceName != null)
                Flexible(
                  child: Text(
                    article.sourceName!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontSize: 10,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TutorialCard extends StatelessWidget {
  const _TutorialCard({
    required this.tutorial,
    required this.onTap,
    this.delay = Duration.zero,
  });

  final TutorialModel tutorial;
  final VoidCallback onTap;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final visual = CategoryVisual.of(tutorial.category);
    return SoftCard(
      padding: const EdgeInsets.all(15),
      onTap: onTap,
      delay: delay,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: visual.color.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.handyman_rounded,
                  size: 21,
                  color: visual.color,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tutorial.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            tutorial.summary,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              CategoryBadge(category: tutorial.category, compact: true),
              _MetaChip(
                icon: Icons.signal_cellular_alt_rounded,
                label: difficultyLabel(context, tutorial.difficulty),
                color: visual.strong,
              ),
              _MetaChip(
                icon: Icons.schedule_rounded,
                label: '${tutorial.durationMinutes} ${l.t('minutes')}',
                color: theme.colorScheme.onSurfaceVariant,
              ),
              _MetaChip(
                icon: Icons.bolt_rounded,
                label: '+${tutorial.pointsReward}',
                color: const Color(0xFFB07A00),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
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
