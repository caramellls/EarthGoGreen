import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'models.dart';

/// Reads the bundled KLHK/SIPSN + Kaggle metadata so the app keeps working
/// without a network connection.
class OfflineContent {
  OfflineContent._();

  static final OfflineContent instance = OfflineContent._();

  bool _loaded = false;

  List<dynamic> _categories = [];
  List<dynamic> _articles = [];
  List<dynamic> _tutorials = [];
  List<dynamic> _sources = [];
  Map<String, dynamic> _fallback = {};
  Map<String, dynamic> _nationalWaste = {};
  List<dynamic> _referenceSources = [];

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    final files = await Future.wait([
      rootBundle.loadString('assets/content/waste_categories.json'),
      rootBundle.loadString('assets/content/education_articles_1.json'),
      rootBundle.loadString('assets/content/education_articles_2.json'),
      rootBundle.loadString('assets/content/tutorials_1.json'),
      rootBundle.loadString('assets/content/tutorials_2.json'),
      rootBundle.loadString('assets/content/fallback_tips.json'),
      rootBundle.loadString('assets/content/sources.json'),
      rootBundle.loadString('assets/content/national_waste_data.json'),
      rootBundle.loadString('assets/content/reference_sources.json'),
    ]);
    _categories = _asList(jsonDecode(files[0]));
    _articles = [
      ..._asList(jsonDecode(files[1])),
      ..._asList(jsonDecode(files[2])),
    ];
    _tutorials = [
      ..._asList(jsonDecode(files[3])),
      ..._asList(jsonDecode(files[4])),
    ];
    final fallback = jsonDecode(files[5]);
    _fallback = fallback is Map
        ? Map<String, dynamic>.from(fallback)
        : <String, dynamic>{};
    _sources = _asList(jsonDecode(files[6]));
    _nationalWaste = _asMap(jsonDecode(files[7]));
    _referenceSources = _asList(jsonDecode(files[8]));
    _loaded = true;
  }

  List<dynamic> _asList(dynamic value) {
    return value is List ? value : <dynamic>[];
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map) return Map<String, dynamic>.from(value);
    return <String, dynamic>{};
  }

  List<WasteCategoryModel> categories(String locale) {
    return _categories
        .whereType<Map>()
        .map(
          (item) => WasteCategoryModel.fromOffline(
            Map<String, dynamic>.from(item),
            locale,
          ),
        )
        .toList();
  }

  List<ArticleModel> articles(String locale) {
    return _articles
        .whereType<Map>()
        .map(
          (item) =>
              ArticleModel.fromOffline(Map<String, dynamic>.from(item), locale),
        )
        .toList();
  }

  List<TutorialModel> tutorials(String locale) {
    return _tutorials
        .whereType<Map>()
        .map(
          (item) => TutorialModel.fromOffline(
            Map<String, dynamic>.from(item),
            locale,
          ),
        )
        .toList();
  }

  List<SourceModel> sources() {
    return _sources
        .whereType<Map>()
        .map((item) => SourceModel.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  NationalWasteModel? nationalWaste() {
    if (_nationalWaste.isEmpty) return null;
    return NationalWasteModel.fromJson(_nationalWaste);
  }

  List<ReferenceSourceModel> referenceSources() {
    return _referenceSources
        .whereType<Map>()
        .map(
          (item) =>
              ReferenceSourceModel.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }

  ArticleModel? articleBySlug(String slug, String locale) {
    for (final article in articles(locale)) {
      if (article.slug == slug) return article;
    }
    return null;
  }

  TutorialModel? tutorialBySlug(String slug, String locale) {
    for (final tutorial in tutorials(locale)) {
      if (tutorial.id == slug) return tutorial;
    }
    return null;
  }

  WasteCategoryModel? categoryBySlug(String slug, String locale) {
    for (final category in categories(locale)) {
      if (category.slug == slug) return category;
    }
    return null;
  }

  List<String> tipsFor(String category, String locale) {
    final categories = _asMap(_fallback['categories']);
    final entry = _asMap(categories[category]);
    final tips = entry['tips'];
    if (tips is! List) return [];
    return tips
        .map((tip) => LText.fromJson(tip).get(locale))
        .where((tip) => tip.isNotEmpty)
        .toList();
  }

  String categoryName(String category, String locale) {
    final categories = _asMap(_fallback['categories']);
    final entry = _asMap(categories[category]);
    final name = entry['name'];
    if (name != null) {
      return LText.fromJson(name).get(locale);
    }
    return category;
  }

  Map<String, String> classLabels(String locale) {
    final labels = _asMap(_fallback['class_labels']);
    return labels.map(
      (key, value) => MapEntry(key, LText.fromJson(value).get(locale)),
    );
  }

  Map<String, String> get classMapping {
    final mapping = _asMap(_fallback['class_mapping']);
    return mapping.map((key, value) => MapEntry(key, value.toString()));
  }

  List<ScanIdeaModel> offlineIdeas(String category, String locale) {
    final tips = tipsFor(category, locale);
    final label = categoryName(category, locale);
    return [
      for (var index = 0; index < tips.length; index++)
        ScanIdeaModel(
          id: 'offline-$category-$index',
          title: LText(
            id: '$label · Tips ${index + 1}',
            en: '$label · Tip ${index + 1}',
          ),
          description: LText(id: tips[index], en: tips[index]),
          difficulty: 'mudah',
        ),
    ];
  }
}
