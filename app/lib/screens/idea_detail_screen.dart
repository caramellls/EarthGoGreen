import 'package:flutter/material.dart';

import '../core/category_style.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../widgets/common.dart';
import 'tutorial_screen.dart';

/// Full recipe for an AI-generated recycling idea: tools, materials, and steps.
class IdeaDetailScreen extends StatelessWidget {
  const IdeaDetailScreen({super.key, required this.idea, this.category});

  final ScanIdeaModel idea;
  final String? category;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final locale = l.languageCode;
    final visual = CategoryVisual.of(category ?? 'residu');
    final tools = idea.tools
        .map((item) => item.get(locale))
        .where((text) => text.isNotEmpty)
        .toList();
    final materials = idea.materials
        .map((item) => item.get(locale))
        .where((text) => text.isNotEmpty)
        .toList();
    final safety = idea.safety?.get(locale) ?? '';

    return Scaffold(
      appBar: AppBar(
        title: Text(l.t('ideaDetailTitle')),
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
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
                  colors: [
                    visual.color.withValues(alpha: 0.22),
                    visual.color.withValues(alpha: 0.06),
                  ],
                ),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: visual.color.withValues(alpha: 0.2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: visual.color.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Icon(
                          Icons.auto_awesome_rounded,
                          color: visual.strong,
                          size: 24,
                        ),
                      ),
                      const Spacer(),
                      _Pill(
                        label: _difficultyLabel(l, idea.difficulty),
                        color: visual.strong,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    idea.title.get(locale),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                  ),
                  if (idea.description.get(locale).isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      idea.description.get(locale),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        height: 1.6,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (tools.isNotEmpty || materials.isNotEmpty) ...[
            const SizedBox(height: 18),
            Reveal(
              delay: const Duration(milliseconds: 60),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (tools.isNotEmpty)
                    Expanded(
                      child: _ChecklistCard(
                        icon: Icons.handyman_rounded,
                        title: l.t('toolsLabel'),
                        items: tools,
                        color: visual.color,
                      ),
                    ),
                  if (tools.isNotEmpty && materials.isNotEmpty)
                    const SizedBox(width: 10),
                  if (materials.isNotEmpty)
                    Expanded(
                      child: _ChecklistCard(
                        icon: Icons.inventory_2_rounded,
                        title: l.t('materials'),
                        items: materials,
                        color: visual.color,
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (idea.steps.isNotEmpty) ...[
            const SizedBox(height: 24),
            Reveal(
              delay: const Duration(milliseconds: 100),
              child: SectionHeader(title: l.t('howToMake')),
            ),
            for (var index = 0; index < idea.steps.length; index++)
              Reveal(
                delay: Duration(
                  milliseconds: 120 + 45 * (index > 6 ? 6 : index),
                ),
                child: _StepRow(
                  index: index,
                  step: idea.steps[index],
                  color: visual.strong,
                  last: index == idea.steps.length - 1,
                ),
              ),
          ],
          if (safety.isNotEmpty) ...[
            const SizedBox(height: 20),
            Reveal(
              delay: const Duration(milliseconds: 160),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFB07A00).withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: const Color(0xFFB07A00).withValues(alpha: 0.18),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.health_and_safety_rounded,
                      size: 20,
                      color: Color(0xFFB07A00),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.t('safetyNote'),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: const Color(0xFF8A5F00),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            safety,
                            style: theme.textTheme.bodySmall?.copyWith(
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (idea.tutorialId != null) ...[
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => TutorialScreen(tutorialId: idea.tutorialId),
                ),
              ),
              icon: const Icon(Icons.menu_book_rounded, size: 20),
              label: Text(l.t('relatedTutorials')),
            ),
          ],
        ],
      ),
    );
  }

  String _difficultyLabel(L10n l, String value) {
    return switch (value) {
      'sedang' => l.t('medium'),
      'sulit' => l.t('hard'),
      _ => l.t('easy'),
    };
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _ChecklistCard extends StatelessWidget {
  const _ChecklistCard({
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
    return SoftCard(
      padding: const EdgeInsets.all(15),
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      item,
                      style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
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
        crossAxisAlignment: CrossAxisAlignment.start,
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
              padding: EdgeInsets.only(bottom: last ? 0 : 18),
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
                      height: 1.55,
                      color: theme.colorScheme.onSurfaceVariant,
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
