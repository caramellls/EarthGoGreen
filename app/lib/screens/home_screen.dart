import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/app_state.dart';
import '../core/category_style.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../core/offline_content.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'bank_screen.dart';
import 'barcode_scan_screen.dart';
import 'category_guide_screen.dart';
import 'history_screen.dart';
import 'how_it_works_screen.dart';
import 'province_dashboard_screen.dart';
import 'quiz_screen.dart';
import 'scan_result_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.onScan,
    required this.onOpenSettings,
  });

  final VoidCallback onScan;
  final VoidCallback onOpenSettings;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with AutomaticKeepAliveClientMixin {
  AppState? _app;
  bool _loading = true;
  bool _offline = false;
  String? _error;
  List<WasteCategoryModel> _categories = [];
  List<ScanHistoryItemModel> _recent = [];
  ChallengeModel? _challenge;
  PointsInfoModel? _points;
  int _lastVersion = -1;
  String _lastLanguage = '';
  bool _claiming = false;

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
      _lastVersion = app.dataVersion;
      _lastLanguage = app.language;
      _load();
    }
  }

  @override
  void dispose() {
    _app?.removeListener(_onAppChanged);
    super.dispose();
  }

  void _onAppChanged() {
    final app = _app;
    if (app == null || !mounted) return;
    if (app.dataVersion != _lastVersion || app.language != _lastLanguage) {
      _lastVersion = app.dataVersion;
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
        app.api.getJson('/api/v1/waste-categories'),
        app.api.getJson('/api/v1/scans', query: {'limit': '3'}),
        app.api.getJson('/api/v1/challenges/today'),
        app.api.getJson('/api/v1/points'),
        app.api.getJson('/api/v1/auth/me'),
      ]);
      if (!mounted) return;
      final categoriesRaw = responses[0]['data'];
      final categories = categoriesRaw is List
          ? categoriesRaw.whereType<Map>().map((item) {
              return WasteCategoryModel.fromJson(
                Map<String, dynamic>.from(item),
              );
            }).toList()
          : <WasteCategoryModel>[];
      final scansRaw = responses[1]['items'];
      final recent = scansRaw is List
          ? scansRaw.whereType<Map>().map((item) {
              return ScanHistoryItemModel.fromJson(
                Map<String, dynamic>.from(item),
              );
            }).toList()
          : <ScanHistoryItemModel>[];
      final points = PointsInfoModel.fromJson(responses[3]);
      app.setUser(UserModel.fromJson(responses[4]));
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _recent = recent;
        _challenge = responses[2].isEmpty
            ? null
            : ChallengeModel.fromJson(responses[2]);
        _points = points;
        _offline = false;
        _error = null;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      if (error.isNetwork) {
        final offline = OfflineContent.instance.categories(app.language);
        setState(() {
          _categories = offline;
          _offline = true;
          _error = null;
          _loading = false;
        });
      } else {
        setState(() {
          _error = friendlyError(context, error);
          _loading = false;
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _categories = OfflineContent.instance.categories(app.language);
        _offline = true;
        _error = null;
        _loading = false;
      });
    }
  }

  Future<void> _claimChallenge() async {
    final app = _app;
    final challenge = _challenge;
    if (app == null || challenge == null || _claiming) return;
    setState(() => _claiming = true);
    try {
      final payload = await app.api.postJson(
        '/api/v1/challenges/${challenge.id}/claim',
      );
      final balance = payload['points_balance'];
      if (balance is num) app.setPoints(balance.toInt());
      if (mounted) {
        showAppSnack(
          context,
          payload['message']?.toString() ?? L10n.of(context).t('thanks'),
        );
      }
      await _load(silent: true);
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnack(context, friendlyError(context, error), isError: true);
      }
    } finally {
      if (mounted) setState(() => _claiming = false);
    }
  }

  void _openCategory(WasteCategoryModel category) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CategoryGuideScreen(category: category),
      ),
    );
  }

  void _openHistory() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const HistoryScreen()));
  }

  void _openScan(ScanHistoryItemModel item) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ScanResultScreen(scanId: item.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final app = _app;
    final user = app?.user;
    if (app == null || user == null) return const SizedBox.shrink();
    final l = L10n.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: _loading && _categories.isEmpty && _error == null
            ? const LoadingView()
            : _error != null && _categories.isEmpty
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
                      child: _Header(
                        name: user.name,
                        points: user.pointsBalance,
                        avatar: AppAvatar(user: user, size: 46),
                        onAvatarTap: widget.onOpenSettings,
                      ),
                    ),
                    if (_offline) ...[
                      const SizedBox(height: 14),
                      const OfflineNotice(),
                    ],
                    const SizedBox(height: 18),
                    Reveal(
                      delay: const Duration(milliseconds: 60),
                      child: _ScanHero(onScan: widget.onScan),
                    ),
                    const SizedBox(height: 14),
                    Reveal(
                      delay: const Duration(milliseconds: 110),
                      child: Row(
                        children: [
                          Expanded(
                            child: _StatCard(
                              icon: Icons.bolt_rounded,
                              value: '${user.pointsBalance}',
                              label: l.t('points'),
                              accent: const Color(0xFFD99A00),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _StatCard(
                              icon: Icons.local_fire_department_rounded,
                              value: '${user.streakDays}',
                              label: l.t('streakDays'),
                              accent: const Color(0xFFE0663A),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _StatCard(
                              icon: Icons.eco_rounded,
                              value: _points?.levelName ?? '—',
                              label: l.t('level'),
                              accent: theme.colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Reveal(
                      delay: const Duration(milliseconds: 140),
                      child: Row(
                        children: [
                          Expanded(
                            child: _QuickAction(
                              icon: Icons.storefront_rounded,
                              title: l.t('bankTitle'),
                              subtitle: l.t('bankSubtitle'),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const BankScreen(),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _QuickAction(
                              icon: Icons.quiz_rounded,
                              title: l.t('quizTitle'),
                              subtitle: l.t('quizCardDesc'),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const QuizScreen(),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Reveal(
                      delay: const Duration(milliseconds: 142),
                      child: Row(
                        children: [
                          Expanded(
                            child: _QuickAction(
                              icon: Icons.public_rounded,
                              title: l.t('provinceTitle'),
                              subtitle: l.t('provinceSubtitle'),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      const ProvinceDashboardScreen(),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _QuickAction(
                              icon: Icons.qr_code_scanner_rounded,
                              title: l.t('barcodeShort'),
                              subtitle: l.t('barcodeSubtitle'),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const BarcodeScanScreen(),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Reveal(
                      delay: const Duration(milliseconds: 145),
                      child: SoftCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        radius: 18,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const HowItWorksScreen(),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.route_rounded,
                              size: 18,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                l.t('howItWorks'),
                                style: theme.textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 19,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Reveal(
                      delay: const Duration(milliseconds: 150),
                      child: SectionHeader(title: l.t('guideTitle')),
                    ),
                    if (_categories.isEmpty)
                      SoftCard(
                        color: theme.colorScheme.surface,
                        child: Text(l.t('noResults')),
                      )
                    else
                      SizedBox(
                        height: 156,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.only(right: 4),
                          itemCount: _categories.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 10),
                          itemBuilder: (context, index) {
                            return _CategoryCard(
                              category: _categories[index],
                              onTap: () => _openCategory(_categories[index]),
                            );
                          },
                        ),
                      ),
                    if (_challenge != null) ...[
                      const SizedBox(height: 26),
                      Reveal(
                        delay: const Duration(milliseconds: 190),
                        child: SectionHeader(title: l.t('challenge')),
                      ),
                      _ChallengeCard(
                        challenge: _challenge!,
                        claiming: _claiming,
                        onClaim: _claimChallenge,
                      ),
                    ],
                    const SizedBox(height: 26),
                    Reveal(
                      delay: const Duration(milliseconds: 220),
                      child: SectionHeader(
                        title: l.t('recentScans'),
                        actionLabel: l.t('seeAll'),
                        onAction: _openHistory,
                      ),
                    ),
                    if (_recent.isEmpty)
                      SoftCard(
                        child: EmptyState(
                          icon: Icons.center_focus_strong_rounded,
                          title: l.t('noScans'),
                          actionLabel: l.t('scanNow'),
                          onAction: widget.onScan,
                        ),
                      )
                    else
                      for (final item in _recent) ...[
                        _RecentScanTile(
                          item: item,
                          onTap: () => _openScan(item),
                        ),
                        const SizedBox(height: 10),
                      ],
                  ],
                ),
              ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.name,
    required this.points,
    required this.avatar,
    required this.onAvatarTap,
  });

  final String name;
  final int points;
  final Widget avatar;
  final VoidCallback onAvatarTap;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    return Row(
      children: [
        GestureDetector(onTap: onAvatarTap, child: avatar),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${l.t('greeting')},',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        PointsPill(points: points),
      ],
    );
  }
}

class _ScanHero extends StatelessWidget {
  const _ScanHero({required this.onScan});

  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    return Container(
      height: 208,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1F6B44), Color(0xFF0B3B26)],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.forest.withValues(alpha: 0.3),
            blurRadius: 26,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: Stack(
          children: [
            Positioned(
              right: -30,
              top: -50,
              child: Container(
                width: 190,
                height: 190,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.07),
                ),
              ),
            ),
            Positioned(
              right: 8,
              bottom: -24,
              child: Icon(
                Icons.recycling_rounded,
                size: 150,
                color: Colors.white.withValues(alpha: 0.13),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.auto_awesome_rounded,
                          size: 13,
                          color: AppColors.lime,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'AI + Dataset',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    l.t('scanTitle'),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    l.t('scanSubtitle'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.72),
                    ),
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: onScan,
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.forest,
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(Icons.camera_alt_rounded, size: 20),
                    label: Text(l.t('scanNow')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SoftCard(
      padding: const EdgeInsets.all(14),
      radius: 20,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: theme.colorScheme.primary),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.accent,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 16, color: accent),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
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
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.category, required this.onTap});

  final WasteCategoryModel category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final visual = CategoryVisual.of(category.slug);
    final theme = Theme.of(context);
    return SizedBox(
      width: 150,
      child: SoftCard(
        padding: const EdgeInsets.all(14),
        onTap: onTap,
        color: theme.colorScheme.surface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: visual.color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(visual.icon, color: visual.color, size: 21),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Text(
                category.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                ),
              ),
            ),
            Text(
              '${category.examples.length} ${L10n.of(context).t('examples').toLowerCase()}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  const _ChallengeCard({
    required this.challenge,
    required this.claiming,
    required this.onClaim,
  });

  final ChallengeModel challenge;
  final bool claiming;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final progress = challenge.targetValue == 0
        ? 0.0
        : (challenge.progress / challenge.targetValue).clamp(0.0, 1.0);
    return SoftCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFC24B), Color(0xFFF08A24)],
                  ),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.local_fire_department_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      challenge.title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      challenge.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              PointsPill(points: challenge.pointsReward, compact: true),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.1),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                '${challenge.progress}/${challenge.targetValue}',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              if (challenge.claimed)
                Row(
                  children: [
                    Icon(
                      Icons.check_circle_rounded,
                      size: 16,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      l.t('claimed'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                )
              else if (challenge.completed)
                FilledButton(
                  onPressed: claiming ? null : onClaim,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  child: claiming
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(l.t('claim')),
                )
              else
                Text(
                  l.t('challengeProgress'),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RecentScanTile extends StatelessWidget {
  const _RecentScanTile({required this.item, required this.onTap});

  final ScanHistoryItemModel item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final visual = CategoryVisual.of(item.category);
    return SoftCard(
      padding: const EdgeInsets.all(10),
      onTap: onTap,
      radius: 20,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 58,
              height: 58,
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
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        formatDate(context, item.createdAt),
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
          ),
          Icon(
            Icons.chevron_right_rounded,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}
