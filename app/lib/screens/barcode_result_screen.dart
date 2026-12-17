import 'package:flutter/material.dart';

import '../core/category_style.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../widgets/common.dart';
import 'bank_screen.dart';

class BarcodeResultScreen extends StatelessWidget {
  const BarcodeResultScreen({super.key, required this.result});

  final BarcodeResultModel result;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final suggestion = result.suggestion;
    final visual = CategoryVisual.of(suggestion?.category);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.t('barcodeTitle')),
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
              padding: const EdgeInsets.all(16),
              radius: 24,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      width: 86,
                      height: 86,
                      color: theme.colorScheme.surfaceContainerHighest,
                      child: result.imageUrl == null
                          ? Icon(
                              Icons.qr_code_2_rounded,
                              size: 38,
                              color: theme.colorScheme.onSurfaceVariant,
                            )
                          : Image.network(
                              result.imageUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Icon(
                                Icons.qr_code_2_rounded,
                                size: 38,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          result.found
                              ? (result.productName ?? l.t('barcodeProduct'))
                              : l.t('barcodeNotFound'),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            height: 1.35,
                          ),
                        ),
                        if (result.brand != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            result.brand!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Text(
                          result.barcode,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            letterSpacing: 1.0,
                          ),
                        ),
                        if (result.quantity != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            '${l.t('barcodeQuantity')}: ${result.quantity}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (suggestion != null) ...[
            const SizedBox(height: 16),
            SoftCard(
              padding: const EdgeInsets.all(16),
              radius: 22,
              color: visual.color.withValues(alpha: 0.08),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: visual.color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(visual.icon, color: visual.color, size: 21),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l.t('barcodeSuggestion'),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: visual.strong,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              categoryLabel(context, suggestion.category),
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: visual.strong,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (suggestion.item != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      suggestion.item!.get(l.languageCode),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  if (suggestion.reason != null) ...[
                    const SizedBox(height: 5),
                    Text(
                      suggestion.reason!.get(l.languageCode),
                      style: theme.textTheme.bodySmall?.copyWith(
                        height: 1.55,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (suggestion.note != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.tips_and_updates_rounded,
                          size: 16,
                          color: visual.strong,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            suggestion.note!.get(l.languageCode),
                            style: theme.textTheme.bodySmall?.copyWith(
                              height: 1.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (result.found && result.packaging != null) ...[
            const SizedBox(height: 14),
            SoftCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.inventory_2_rounded,
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      '${l.t('barcodePackaging')}: ${result.packaging}',
                      style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFC0392B).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: const Color(0xFFC0392B).withValues(alpha: 0.24),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: Color(0xFFC0392B),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${l.t('barcodeAiNote')}\n\n${l.t('barcodeSourceNote')}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      height: 1.5,
                      color: theme.brightness == Brightness.dark
                          ? const Color(0xFFFF9A8F)
                          : const Color(0xFF8E2418),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.qr_code_scanner_rounded, size: 20),
            label: Text(l.t('barcodeScanAgain')),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => const BankScreen())),
            icon: const Icon(Icons.storefront_rounded, size: 19),
            label: Text(l.t('barcodeFindBank')),
          ),
        ],
      ),
    );
  }
}
