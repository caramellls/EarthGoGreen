import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/api_client.dart';
import '../core/category_style.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../core/offline_content.dart';
import '../core/offline_queue.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'history_screen.dart';
import 'scan_result_screen.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen>
    with AutomaticKeepAliveClientMixin {
  final ImagePicker _picker = ImagePicker();
  Uint8List? _bytes;
  String? _fileName;
  bool _busy = false;
  bool _syncingQueue = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    OfflineScanQueue.instance.addListener(_onQueueChanged);
  }

  @override
  void dispose() {
    OfflineScanQueue.instance.removeListener(_onQueueChanged);
    super.dispose();
  }

  void _onQueueChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _syncQueue() async {
    if (_syncingQueue) return;
    setState(() => _syncingQueue = true);
    try {
      final result = await AppScope.read(context).syncOfflineScans();
      if (!mounted) return;
      final l = L10n.of(context);
      if (result.uploaded > 0) {
        showAppSnack(
          context,
          l.t('queueSynced').replaceFirst('{n}', '${result.uploaded}'),
        );
      } else if (result.remaining > 0) {
        showAppSnack(context, l.t('queueSyncFailed'), isError: true);
      }
    } finally {
      if (mounted) setState(() => _syncingQueue = false);
    }
  }

  Future<void> _pick(ImageSource source) async {
    if (_busy) return;
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 2400,
        imageQuality: 92,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _bytes = bytes;
        _fileName = picked.name.contains('.') ? picked.name : 'scan.jpg';
      });
    } catch (_) {
      if (mounted) {
        showAppSnack(
          context,
          L10n.of(context).t('imagePickFailed'),
          isError: true,
        );
      }
    }
  }

  Future<void> _analyze() async {
    final bytes = _bytes;
    if (bytes == null) {
      showAppSnack(
        context,
        L10n.of(context).t('selectImageFirst'),
        isError: true,
      );
      return;
    }
    if (_busy) return;
    final app = AppScope.read(context);
    setState(() => _busy = true);
    try {
      final payload = await app.api.uploadBytes(
        '/api/v1/scans/analyze',
        bytes,
        filename: _fileName ?? 'scan.jpg',
      );
      final result = ScanResultModel.fromJson(payload);
      app.recordActivity(pointsDelta: result.pointsAwarded);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ScanResultScreen(result: result),
        ),
      );
      if (mounted) {
        setState(() {
          _bytes = null;
          _fileName = null;
        });
      }
    } on ApiException catch (error) {
      if (!kIsWeb && (error.isNetwork || error.statusCode >= 500)) {
        await OfflineScanQueue.instance.add(
          bytes,
          fileName: _fileName ?? 'scan.jpg',
        );
        if (!mounted) return;
        setState(() {
          _bytes = null;
          _fileName = null;
        });
        showAppSnack(context, L10n.of(context).t('queueSaved'));
      } else if (mounted) {
        showAppSnack(context, friendlyError(context, error), isError: true);
      }
    } catch (error) {
      if (mounted) {
        showAppSnack(context, friendlyError(context, error), isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openOfflinePicker() async {
    await OfflineContent.instance.ensureLoaded();
    if (!mounted) return;
    final l = L10n.of(context);
    final categories = OfflineContent.instance.categories(l.languageCode);
    final selected = await showModalBottomSheet<WasteCategoryModel>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.t('chooseCategory'), style: theme.textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                  l.t('offlineDesc'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        for (final category in categories)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: SoftCard(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              radius: 18,
                              onTap: () =>
                                  Navigator.pop(sheetContext, category),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: CategoryVisual.of(category.slug)
                                          .color
                                          .withValues(alpha: 0.13),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      CategoryVisual.of(category.slug).icon,
                                      color: CategoryVisual.of(category.slug)
                                          .color,
                                      size: 21,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          category.name,
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          category.examples.take(2).join(' · '),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                color: theme
                                                    .colorScheme
                                                    .onSurfaceVariant,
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
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (selected == null || !mounted) return;
    await _showOfflineResult(selected);
  }

  Future<void> _showOfflineResult(WasteCategoryModel category) async {
    final l = L10n.of(context);
    final locale = l.languageCode;
    final tips = OfflineContent.instance.tipsFor(category.slug, locale);
    final reasonText = tips.isEmpty ? category.disposalTips : tips.first;
    final result = ScanResultModel.offline(
      category: category.slug,
      item: LText(id: category.name, en: category.name),
      reason: LText(id: reasonText, en: reasonText),
      ideas: OfflineContent.instance.offlineIdeas(category.slug, locale),
    );
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ScanResultScreen(
          result: result,
          localImage: _bytes,
          offlineCategory: category,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l = L10n.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 128),
          children: [
            Reveal(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.t('scanTitle'),
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l.t('scanPageSubtitle'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const HistoryScreen(),
                      ),
                    ),
                    tooltip: l.t('historyTitle'),
                    icon: const Icon(Icons.history_rounded),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Reveal(
              delay: const Duration(milliseconds: 60),
              child: _PreviewCard(
                bytes: _bytes,
                busy: _busy,
                onRemove: _busy
                    ? null
                    : () => setState(() {
                        _bytes = null;
                        _fileName = null;
                      }),
              ),
            ),
            const SizedBox(height: 14),
            Reveal(
              delay: const Duration(milliseconds: 110),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : () => _pick(ImageSource.camera),
                      icon: const Icon(Icons.photo_camera_rounded, size: 20),
                      label: Text(l.t('takePhoto')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _pick(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_rounded, size: 20),
                      label: Text(l.t('chooseGallery')),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Reveal(
              delay: const Duration(milliseconds: 150),
              child: ElevatedButton.icon(
                onPressed: _busy || _bytes == null ? null : _analyze,
                icon: AnimatedSwitcher(
                  duration: AppMotion.fast,
                  child: _busy
                      ? const SizedBox(
                          key: ValueKey('busy'),
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(
                          Icons.auto_awesome_rounded,
                          key: ValueKey('idle'),
                          size: 20,
                        ),
                ),
                label: Text(_busy ? l.t('analyzing') : l.t('analyze')),
              ),
            ),
            const SizedBox(height: 20),
            if (OfflineScanQueue.instance.count > 0) ...[
              Reveal(
                child: SoftCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.cloud_upload_rounded,
                            size: 19,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l.t('queueTitle'),
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            '${OfflineScanQueue.instance.count}',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l
                            .t('queuePending')
                            .replaceFirst(
                              '{n}',
                              '${OfflineScanQueue.instance.count}',
                            ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          height: 1.45,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: _syncingQueue || _busy ? null : _syncQueue,
                          icon: _syncingQueue
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.sync_rounded, size: 17),
                          label: Text(
                            _syncingQueue
                                ? l.t('queueSending')
                                : l.t('syncNow'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            SoftCard(
              padding: const EdgeInsets.all(16),
              color: theme.colorScheme.secondaryContainer.withValues(
                alpha: theme.brightness == Brightness.dark ? 0.25 : 0.45,
              ),
              border: Border.all(
                color: theme.colorScheme.secondary.withValues(alpha: 0.18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface.withValues(
                            alpha: 0.7,
                          ),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(
                          Icons.wifi_off_rounded,
                          color: theme.colorScheme.onSecondaryContainer,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          l.t('offlineTitle'),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.onSecondaryContainer,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _openOfflinePicker,
                        child: Text(l.t('chooseCategory')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l.t('offlineDesc'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSecondaryContainer.withValues(
                        alpha: 0.85,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            SectionHeader(title: l.t('photoTipsTitle')),
            SoftCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _PhotoTip(
                    icon: Icons.wb_sunny_rounded,
                    text: l.t('photoTip1'),
                  ),
                  const SizedBox(height: 12),
                  _PhotoTip(
                    icon: Icons.crop_free_rounded,
                    text: l.t('photoTip2'),
                  ),
                  const SizedBox(height: 12),
                  _PhotoTip(
                    icon: Icons.center_focus_strong_rounded,
                    text: l.t('photoTip3'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Icon(
                  Icons.dataset_rounded,
                  size: 15,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'KLHK / SIPSN · Waste4Change · Kaggle 12-class',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({
    required this.bytes,
    required this.busy,
    required this.onRemove,
  });

  final Uint8List? bytes;
  final bool busy;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    return AspectRatio(
      aspectRatio: 4 / 3,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedSwitcher(
              duration: AppMotion.reduced(context)
                  ? Duration.zero
                  : AppMotion.normal,
              switchInCurve: AppMotion.curve,
              switchOutCurve: Curves.easeInCubic,
              layoutBuilder: (current, previous) => Stack(
                fit: StackFit.expand,
                children: [...previous, ?current],
              ),
              child: bytes == null
                  ? Container(
                      key: const ValueKey('empty-preview'),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            theme.colorScheme.primary.withValues(alpha: 0.16),
                            theme.colorScheme.primary.withValues(alpha: 0.04),
                          ],
                        ),
                        border: Border.all(
                          color: theme.colorScheme.primary.withValues(
                            alpha: 0.16,
                          ),
                        ),
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 76,
                            height: 76,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surface.withValues(
                                alpha: 0.8,
                              ),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.add_a_photo_rounded,
                              size: 32,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            l.t('takePhoto'),
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l.t('photoTip2'),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  : Image.memory(
                      bytes!,
                      key: ValueKey(bytes),
                      fit: BoxFit.cover,
                    ),
            ),
            if (bytes != null && !busy)
              Positioned(
                right: 10,
                top: 10,
                child: IconButton.filledTonal(
                  onPressed: onRemove,
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
              ),
            if (busy)
              Container(
                color: Colors.black.withValues(alpha: 0.45),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CircularProgressIndicator(color: Colors.white),
                    const SizedBox(height: 16),
                    Text(
                      l.t('analyzing'),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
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

class _PhotoTip extends StatelessWidget {
  const _PhotoTip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: theme.colorScheme.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 17, color: theme.colorScheme.primary),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: theme.textTheme.bodySmall)),
      ],
    );
  }
}
