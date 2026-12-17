import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/category_style.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../core/offline_content.dart';
import '../widgets/common.dart';
import 'idea_detail_screen.dart';
import 'tutorial_screen.dart';

class ScanResultScreen extends StatefulWidget {
  const ScanResultScreen({
    super.key,
    this.result,
    this.scanId,
    this.localImage,
    this.offlineCategory,
  }) : assert(result != null || scanId != null, 'Provide a result or scanId');

  final ScanResultModel? result;
  final String? scanId;
  final Uint8List? localImage;
  final WasteCategoryModel? offlineCategory;

  @override
  State<ScanResultScreen> createState() => _ScanResultScreenState();
}

class _ScanResultScreenState extends State<ScanResultScreen> {
  ScanResultModel? _result;
  bool _loading = false;
  String? _error;
  bool _started = false;
  bool _showBoxes = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _result = widget.result;
    if (_result == null) {
      _load();
    }
  }

  Future<void> _load() async {
    final id = widget.scanId;
    if (id == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final payload = await AppScope.read(context).api
          .getJson('/api/v1/scans/$id');
      if (!mounted) return;
      setState(() {
        _result = ScanResultModel.fromJson(payload);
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

  void _openTutorial(String? tutorialId) {
    if (tutorialId == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TutorialScreen(tutorialId: tutorialId),
      ),
    );
  }

  void _openIdea(ScanIdeaModel idea) {
    if (idea.hasGuide) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              IdeaDetailScreen(idea: idea, category: _result?.category),
        ),
      );
      return;
    }
    if (idea.tutorialId != null) {
      _openTutorial(idea.tutorialId);
    }
  }

  void _openOfflineTutorial(TutorialModel tutorial) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TutorialScreen(tutorial: tutorial, online: false),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final result = _result;
    final materialText = result?.material?.get(l.languageCode).trim() ?? '';
    final detectedText = result?.detectedText?.trim() ?? '';
    final canScanAgain = widget.result != null;
    final related = widget.offlineCategory == null
        ? const <TutorialModel>[]
        : OfflineContent.instance
              .tutorials(l.languageCode)
              .where(
                (tutorial) => tutorial.category == widget.offlineCategory!.slug,
              )
              .take(2)
              .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(l.t('scanTitle')),
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: _loading
          ? const LoadingView()
          : _error != null
          ? ErrorView(message: _error, onRetry: _load)
          : result == null
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 30),
              children: [
                Stack(
                  children: [
                    _DetectionPhoto(
                      localImage: widget.localImage,
                      imageUrl: result.imageUrl,
                      objects: result.objects,
                      showBoxes: _showBoxes,
                      fallbackIcon: CategoryVisual.of(result.category).icon,
                      fallbackColor: CategoryVisual.of(result.category).color,
                    ),
                    Positioned(
                      top: 12,
                      left: 12,
                      child: _SourceBadge(source: result.source),
                    ),
                    if (result.pointsAwarded > 0)
                      Positioned(
                        top: 12,
                        right: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFD25C),
                            borderRadius: BorderRadius.circular(99),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.15),
                                blurRadius: 12,
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.bolt_rounded,
                                size: 16,
                                color: Color(0xFF5C3B00),
                              ),
                              const SizedBox(width: 3),
                              Text(
                                '+${result.pointsAwarded} ${l.t('points')}',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: const Color(0xFF5C3B00),
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        result.item?.get(l.languageCode) ?? '—',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: CategoryBadge(category: result.category),
                    ),
                  ],
                ),
                if (materialText.isNotEmpty || detectedText.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  SoftCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (materialText.isNotEmpty)
                          _DetailRow(
                            icon: Icons.layers_rounded,
                            label: l.t('materialLabel'),
                            value: materialText,
                          ),
                        if (materialText.isNotEmpty && detectedText.isNotEmpty)
                          const SizedBox(height: 10),
                        if (detectedText.isNotEmpty)
                          _DetailRow(
                            icon: Icons.document_scanner_rounded,
                            label: l.t('detectedTextLabel'),
                            value: detectedText,
                          ),
                      ],
                    ),
                  ),
                ],
                if (result.confidence != null) ...[
                  const SizedBox(height: 14),
                  _ConfidenceCard(
                    confidence: result.confidence!,
                    category: result.category,
                  ),
                ],
                if (result.source == 'gemini' || result.source == 'mock') ...[
                  const SizedBox(height: 14),
                  const _AiDisclaimerCard(),
                ],
                if (result.source == 'offline') ...[
                  const SizedBox(height: 14),
                  OfflineNotice(message: l.t('offlineResultNote')),
                ],
                if (result.reason != null) ...[
                  const SizedBox(height: 14),
                  SoftCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.auto_awesome_rounded,
                              size: 18,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              l.t('whyCategory'),
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          result.reason!.get(l.languageCode),
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
                if (result.objects.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  SectionHeader(
                    title:
                        '${l.t('detectedObjectsTitle')} (${result.objects.length})',
                    actionLabel: result.objects.any(_hasBox)
                        ? l.t(_showBoxes ? 'hideBoxes' : 'showBoxes')
                        : null,
                    onAction: result.objects.any(_hasBox)
                        ? () => setState(() => _showBoxes = !_showBoxes)
                        : null,
                  ),
                  for (var index = 0; index < result.objects.length; index++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _DetectedObjectCard(
                        index: index,
                        object: result.objects[index],
                      ),
                    ),
                ],
                if (result.ideas.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  SectionHeader(title: l.t('ideas')),
                  for (var index = 0; index < result.ideas.length; index++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _IdeaCard(
                        index: index,
                        idea: result.ideas[index],
                        onTap:
                            !result.ideas[index].hasGuide &&
                                result.ideas[index].tutorialId == null
                            ? null
                            : () => _openIdea(result.ideas[index]),
                      ),
                    ),
                ],
                if (related.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  SectionHeader(title: l.t('relatedTutorials')),
                  for (final tutorial in related)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SoftCard(
                        padding: const EdgeInsets.all(14),
                        onTap: () => _openOfflineTutorial(tutorial),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: CategoryVisual.of(tutorial.category)
                                    .color
                                    .withValues(alpha: 0.13),
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Icon(
                                Icons.menu_book_rounded,
                                size: 20,
                                color: CategoryVisual.of(tutorial.category)
                                    .color,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    tutorial.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${tutorial.durationMinutes} ${l.t('minutes')} · ${tutorial.difficulty}',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded),
                          ],
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 18),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(
                    canScanAgain
                        ? Icons.refresh_rounded
                        : Icons.arrow_back_rounded,
                  ),
                  label: Text(canScanAgain ? l.t('scanAgain') : l.t('back')),
                ),
              ],
            ),
    );
  }
}

class _SourceBadge extends StatelessWidget {
  const _SourceBadge({required this.source});

  final String source;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final label = switch (source) {
      'gemini' => l.t('sourceGemini'),
      'offline' => l.t('sourceOffline'),
      'mock' => l.t('sourceMock'),
      _ => source,
    };
    final icon = switch (source) {
      'offline' => Icons.wifi_off_rounded,
      'gemini' => Icons.auto_awesome_rounded,
      _ => Icons.science_rounded,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _ConfidenceCard extends StatelessWidget {
  const _ConfidenceCard({required this.confidence, required this.category});

  final double confidence;
  final String? category;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final color = CategoryVisual.of(category).strong;
    final percent = (confidence.clamp(0.0, 1.0) * 100).round();
    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                l.t('confidence'),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Text(
                '$percent%',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: confidence.clamp(0.0, 1.0),
              minHeight: 7,
              color: color,
              backgroundColor: color.withValues(alpha: 0.12),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: theme.colorScheme.primary),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AiDisclaimerCard extends StatelessWidget {
  const _AiDisclaimerCard();

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    const red = Color(0xFFC0392B);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: red.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: red.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, size: 19, color: red),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              l.t('aiDisclaimer'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.brightness == Brightness.dark
                    ? const Color(0xFFFF9A8F)
                    : const Color(0xFF8E2418),
                height: 1.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IdeaCard extends StatelessWidget {
  const _IdeaCard({
    required this.index,
    required this.idea,
    required this.onTap,
  });

  final int index;
  final ScanIdeaModel idea;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    return SoftCard(
      padding: const EdgeInsets.all(15),
      radius: 20,
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Text(
              '${index + 1}',
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  idea.title.get(l.languageCode),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  idea.description.get(l.languageCode),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (onTap != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    idea.hasGuide
                        ? '${l.t('howToMake')} · ${idea.steps.length} ${l.t('steps')}'
                        : '${l.t('tutorial')} · ${l.t('readMore')}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (onTap != null)
            Icon(
              Icons.chevron_right_rounded,
              color: theme.colorScheme.onSurfaceVariant,
            ),
        ],
      ),
    );
  }
}

bool _hasBox(ScanObjectModel object) => object.boundingBox?.isValid == true;

class _DetectionPhoto extends StatefulWidget {
  const _DetectionPhoto({
    required this.localImage,
    required this.imageUrl,
    required this.objects,
    required this.showBoxes,
    required this.fallbackIcon,
    required this.fallbackColor,
  });

  final Uint8List? localImage;
  final String imageUrl;
  final List<ScanObjectModel> objects;
  final bool showBoxes;
  final IconData fallbackIcon;
  final Color? fallbackColor;

  @override
  State<_DetectionPhoto> createState() => _DetectionPhotoState();
}

class _DetectionPhotoState extends State<_DetectionPhoto> {
  Uint8List? _bytes;
  double _ratio = 4 / 3;
  bool _failed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  Future<void> _load() async {
    Uint8List? bytes = widget.localImage;
    // Koordinat bounding box mengacu pada gambar yang disimpan server (EXIF sudah
    // diputar). Pakai gambar server bila ada kotak agar overlay selalu sejajar.
    if (widget.imageUrl.isNotEmpty &&
        (bytes == null || widget.objects.any(_hasBox))) {
      try {
        bytes = await AppScope.read(context).api.fetchBytes(widget.imageUrl);
      } catch (_) {
        // Jaringan gagal: tetap tampilkan foto lokal tanpa mengubah koordinat.
      }
    }
    if (!mounted) return;
    if (bytes == null) {
      setState(() => _failed = true);
      return;
    }
    double ratio = _ratio;
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final image = frame.image;
      if (image.width > 0 && image.height > 0) {
        ratio = image.width / image.height;
      }
      image.dispose();
    } catch (_) {
      // Pakai rasio default bila metadata gambar tidak terbaca.
    }
    if (!mounted) return;
    setState(() {
      _bytes = bytes;
      _ratio = ratio;
      _failed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fallback = ColoredBox(
      color: (widget.fallbackColor ?? scheme.primary).withValues(alpha: 0.12),
      child: AspectRatio(
        aspectRatio: 4 / 3,
        child: Center(
          child: _failed
              ? Icon(
                  widget.fallbackIcon,
                  size: 36,
                  color: (widget.fallbackColor ?? scheme.primary).withValues(
                    alpha: 0.6,
                  ),
                )
              : CircularProgressIndicator(strokeWidth: 2.4),
        ),
      ),
    );
    final bytes = _bytes;
    if (bytes == null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: fallback,
      );
    }
    final boxes = widget.showBoxes
        ? widget.objects.where(_hasBox).toList()
        : const <ScanObjectModel>[];
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: AspectRatio(
        aspectRatio: _ratio,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;
            return Stack(
              fit: StackFit.expand,
              children: [
                Image.memory(bytes, fit: BoxFit.fill, gaplessPlayback: true),
                for (var index = 0; index < boxes.length; index++)
                  Positioned(
                    key: ValueKey('scan-bbox-$index'),
                    left: boxes[index].boundingBox!.x * width,
                    top: boxes[index].boundingBox!.y * height,
                    width: boxes[index].boundingBox!.width * width,
                    height: boxes[index].boundingBox!.height * height,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: CategoryVisual.of(boxes[index].category)
                                .strong,
                            width: 2,
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _DetectedObjectCard extends StatelessWidget {
  const _DetectedObjectCard({required this.index, required this.object});

  final int index;
  final ScanObjectModel object;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final visual = CategoryVisual.of(object.category);
    final color = _recyclabilityColor(object.recyclability);
    final material = object.material?.get(l.languageCode).trim() ?? '';
    final note = object.recyclabilityNote?.get(l.languageCode).trim() ?? '';
    final text = object.detectedText?.trim() ?? '';
    return SoftCard(
      padding: const EdgeInsets.all(15),
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: visual.color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(visual.icon, size: 18, color: visual.strong),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      object.item.get(l.languageCode),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${l.t('objectNumber')} ${index + 1} · '
                      '${categoryLabel(context, object.category)} · '
                      '${(object.confidence * 100).round()}%',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _Pill(
                icon: Icons.autorenew_rounded,
                label: _recyclabilityLabel(l, object.recyclability),
                color: color,
              ),
              if (material.isNotEmpty)
                _Pill(
                  icon: Icons.category_outlined,
                  label: material,
                  color: theme.colorScheme.primary,
                ),
              if (object.boundingBox != null)
                _Pill(
                  icon: Icons.crop_free_rounded,
                  label: l.t('detectionBoxes'),
                  color: theme.colorScheme.tertiary,
                ),
            ],
          ),
          if (note.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              note,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            text.isEmpty
                ? '${l.t('detectedTextLabel')}: ${l.t('noTextDetected')}'
                : '${l.t('detectedTextLabel')}: $text',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: text.isEmpty ? FontWeight.w400 : FontWeight.w600,
              color: text.isEmpty
                  ? theme.colorScheme.onSurfaceVariant
                  : theme.colorScheme.onSurface,
            ),
          ),
          if (text.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              '${l.t('ocrConfidence')}: ${(object.textConfidence * 100).round()}%',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label, required this.color});

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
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

Color _recyclabilityColor(String value) {
  return switch (value) {
    'reusable' => const Color(0xFF0E9384),
    'recyclable' => const Color(0xFF2F80ED),
    'compostable' => const Color(0xFF3F9E5F),
    'hazardous' => const Color(0xFFE05252),
    _ => const Color(0xFF7C8B82),
  };
}

String _recyclabilityLabel(L10n l, String value) {
  return switch (value) {
    'reusable' => l.t('recyclabilityReusable'),
    'recyclable' => l.t('recyclabilityRecyclable'),
    'compostable' => l.t('recyclabilityCompostable'),
    'hazardous' => l.t('recyclabilityHazardous'),
    _ => l.t('recyclabilityResidual'),
  };
}
