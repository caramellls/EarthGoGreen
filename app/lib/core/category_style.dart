import 'package:flutter/material.dart';

import 'l10n.dart';

class CategoryVisual {
  const CategoryVisual({
    required this.slug,
    required this.color,
    required this.strong,
    required this.icon,
    required this.labelKey,
  });

  final String slug;
  final Color color;
  final Color strong;
  final IconData icon;
  final String labelKey;

  static const organik = CategoryVisual(
    slug: 'organik',
    color: Color(0xFF3F9E5F),
    strong: Color(0xFF1B5E35),
    icon: Icons.compost_rounded,
    labelKey: 'catOrganik',
  );

  static const gunaUlang = CategoryVisual(
    slug: 'anorganik_guna_ulang',
    color: Color(0xFF0E9384),
    strong: Color(0xFF0A6B60),
    icon: Icons.autorenew_rounded,
    labelKey: 'catGunaUlang',
  );

  static const daurUlang = CategoryVisual(
    slug: 'anorganik_daur_ulang',
    color: Color(0xFF2F80ED),
    strong: Color(0xFF1A5DB8),
    icon: Icons.recycling_rounded,
    labelKey: 'catDaurUlang',
  );

  static const b3 = CategoryVisual(
    slug: 'b3',
    color: Color(0xFFE05252),
    strong: Color(0xFFA83232),
    icon: Icons.warning_amber_rounded,
    labelKey: 'catB3',
  );

  static const residu = CategoryVisual(
    slug: 'residu',
    color: Color(0xFF7C8B82),
    strong: Color(0xFF4F5C54),
    icon: Icons.delete_outline_rounded,
    labelKey: 'catResidu',
  );

  static const all = [organik, gunaUlang, daurUlang, b3, residu];

  static CategoryVisual of(String? slug) {
    for (final visual in all) {
      if (visual.slug == slug) return visual;
    }
    return residu;
  }
}

String categoryLabel(BuildContext context, String? slug) {
  return L10n.of(context).t(CategoryVisual.of(slug).labelKey);
}

String difficultyLabel(BuildContext context, String difficulty) {
  final l = L10n.of(context);
  switch (difficulty) {
    case 'sedang':
    case 'medium':
      return l.t('medium');
    case 'sulit':
    case 'hard':
      return l.t('hard');
    default:
      return l.t('easy');
  }
}
