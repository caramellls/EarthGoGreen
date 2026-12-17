class LText {
  const LText({required this.id, required this.en});

  final String id;
  final String en;

  factory LText.fromJson(dynamic value) {
    if (value is Map) {
      return LText(
        id: (value['id'] ?? value['en'] ?? '').toString(),
        en: (value['en'] ?? value['id'] ?? '').toString(),
      );
    }
    return LText(id: value?.toString() ?? '', en: value?.toString() ?? '');
  }

  String get(String locale) {
    if (locale == 'en' && en.isNotEmpty) return en;
    return id.isNotEmpty ? id : en;
  }
}

DateTime? _date(dynamic value) {
  if (value == null) return null;
  return DateTime.tryParse(value.toString());
}

double? _double(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}

Map<String, dynamic> _map(dynamic value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  return <String, dynamic>{};
}

List<LText> _ltextList(dynamic value) {
  if (value is! List) return const [];
  return value.map(LText.fromJson).toList();
}

class UserModel {
  const UserModel({
    required this.id,
    required this.email,
    required this.name,
    required this.locale,
    required this.pointsBalance,
    required this.streakDays,
    this.avatarUrl,
  });

  final String id;
  final String email;
  final String name;
  final String locale;
  final int pointsBalance;
  final int streakDays;
  final String? avatarUrl;

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'].toString(),
      email: json['email'].toString(),
      name: json['name'].toString(),
      locale: (json['locale'] ?? 'id').toString(),
      pointsBalance: (json['points_balance'] as num?)?.toInt() ?? 0,
      streakDays: (json['streak_days'] as num?)?.toInt() ?? 0,
      avatarUrl: json['avatar_url']?.toString(),
    );
  }

  UserModel copyWith({
    String? name,
    String? locale,
    int? pointsBalance,
    int? streakDays,
    String? avatarUrl,
    bool clearAvatar = false,
  }) {
    return UserModel(
      id: id,
      email: email,
      name: name ?? this.name,
      locale: locale ?? this.locale,
      pointsBalance: pointsBalance ?? this.pointsBalance,
      streakDays: streakDays ?? this.streakDays,
      avatarUrl: clearAvatar ? null : (avatarUrl ?? this.avatarUrl),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'name': name,
      'locale': locale,
      'points_balance': pointsBalance,
      'streak_days': streakDays,
      'avatar_url': avatarUrl,
    };
  }
}

class WasteCategoryModel {
  const WasteCategoryModel({
    required this.slug,
    required this.name,
    required this.description,
    required this.examples,
    required this.environmentalImpact,
    required this.disposalTips,
    required this.colorHex,
    required this.icon,
    this.sourceName,
    this.sourceUrl,
  });

  final String slug;
  final String name;
  final String description;
  final List<String> examples;
  final String environmentalImpact;
  final String disposalTips;
  final String colorHex;
  final String icon;
  final String? sourceName;
  final String? sourceUrl;

  factory WasteCategoryModel.fromJson(Map<String, dynamic> json) {
    return WasteCategoryModel(
      slug: json['slug'].toString(),
      name: json['name'].toString(),
      description: json['description'].toString(),
      examples:
          (json['examples'] as List?)?.map((e) => e.toString()).toList() ?? [],
      environmentalImpact: json['environmental_impact'].toString(),
      disposalTips: json['disposal_tips'].toString(),
      colorHex: (json['color_hex'] ?? '#43A047').toString(),
      icon: (json['icon'] ?? 'recycling').toString(),
      sourceName: json['source_name']?.toString(),
      sourceUrl: json['source_url']?.toString(),
    );
  }

  factory WasteCategoryModel.fromOffline(
    Map<String, dynamic> json,
    String locale,
  ) {
    return WasteCategoryModel(
      slug: json['slug'].toString(),
      name: LText.fromJson(json['name']).get(locale),
      description: LText.fromJson(json['description']).get(locale),
      examples: (json['examples'] as List? ?? [])
          .map((e) => LText.fromJson(e).get(locale))
          .toList(),
      environmentalImpact: LText.fromJson(json['environmental_impact'])
          .get(locale),
      disposalTips: LText.fromJson(json['disposal_tips']).get(locale),
      colorHex: (json['color_hex'] ?? '#43A047').toString(),
      icon: (json['icon'] ?? 'recycling').toString(),
      sourceName: json['source_name']?.toString(),
      sourceUrl: json['source_url']?.toString(),
    );
  }
}

class ArticleSectionModel {
  const ArticleSectionModel({
    required this.heading,
    required this.paragraphs,
    required this.tips,
  });

  final String heading;
  final List<String> paragraphs;
  final List<String> tips;

  factory ArticleSectionModel.fromJson(Map<String, dynamic> json) {
    return ArticleSectionModel(
      heading: (json['heading'] ?? '').toString(),
      paragraphs: (json['paragraphs'] as List? ?? [])
          .map((e) => e.toString())
          .toList(),
      tips: (json['tips'] as List? ?? []).map((e) => e.toString()).toList(),
    );
  }
}

class ArticleModel {
  const ArticleModel({
    required this.id,
    required this.category,
    required this.slug,
    required this.title,
    required this.summary,
    this.body = const [],
    this.sourceName,
    this.sourceUrl,
  });

  final String id;
  final String category;
  final String slug;
  final String title;
  final String summary;
  final List<ArticleSectionModel> body;
  final String? sourceName;
  final String? sourceUrl;

  factory ArticleModel.fromJson(Map<String, dynamic> json) {
    return ArticleModel(
      id: json['id'].toString(),
      category: json['category'].toString(),
      slug: json['slug'].toString(),
      title: json['title'].toString(),
      summary: json['summary'].toString(),
      body: (json['body'] as List? ?? [])
          .whereType<Map>()
          .map(
            (e) => ArticleSectionModel.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList(),
      sourceName: json['source_name']?.toString(),
      sourceUrl: json['source_url']?.toString(),
    );
  }

  factory ArticleModel.fromOffline(Map<String, dynamic> json, String locale) {
    return ArticleModel(
      id: json['slug'].toString(),
      category: json['category'].toString(),
      slug: json['slug'].toString(),
      title: LText.fromJson(json['title']).get(locale),
      summary: LText.fromJson(json['summary']).get(locale),
      body: (json['body'] as List? ?? []).whereType<Map>().map((section) {
        final data = Map<String, dynamic>.from(section);
        return ArticleSectionModel(
          heading: LText.fromJson(data['heading']).get(locale),
          paragraphs: (data['paragraphs'] as List? ?? [])
              .map((e) => LText.fromJson(e).get(locale))
              .toList(),
          tips: (data['tips'] as List? ?? [])
              .map((e) => LText.fromJson(e).get(locale))
              .toList(),
        );
      }).toList(),
      sourceName: json['source_name']?.toString(),
      sourceUrl: json['source_url']?.toString(),
    );
  }
}

class TutorialStepModel {
  const TutorialStepModel({required this.title, required this.description});

  final LText title;
  final LText description;

  factory TutorialStepModel.fromJson(Map<String, dynamic> json) {
    return TutorialStepModel(
      title: LText.fromJson(json['title']),
      description: LText.fromJson(json['description']),
    );
  }

  factory TutorialStepModel.fromOffline(Map<String, dynamic> json) {
    return TutorialStepModel(
      title: LText.fromJson(json['title']),
      description: LText.fromJson(json['description']),
    );
  }
}

class TutorialModel {
  const TutorialModel({
    required this.id,
    required this.category,
    required this.title,
    required this.summary,
    required this.difficulty,
    required this.durationMinutes,
    required this.pointsReward,
    this.tools = const [],
    this.materials = const [],
    this.steps = const [],
    this.sourceName,
    this.sourceUrl,
  });

  final String id;
  final String category;
  final String title;
  final String summary;
  final String difficulty;
  final int durationMinutes;
  final int pointsReward;
  final List<String> tools;
  final List<String> materials;
  final List<TutorialStepModel> steps;
  final String? sourceName;
  final String? sourceUrl;

  factory TutorialModel.fromJson(Map<String, dynamic> json) {
    return TutorialModel(
      id: json['id'].toString(),
      category: json['category'].toString(),
      title: json['title'].toString(),
      summary: json['summary'].toString(),
      difficulty: (json['difficulty'] ?? 'mudah').toString(),
      durationMinutes: (json['duration_minutes'] as num?)?.toInt() ?? 15,
      pointsReward: (json['points_reward'] as num?)?.toInt() ?? 15,
      tools: (json['tools'] as List? ?? []).map((e) => e.toString()).toList(),
      materials: (json['materials'] as List? ?? [])
          .map((e) => e.toString())
          .toList(),
      steps: (json['steps'] as List? ?? [])
          .whereType<Map>()
          .map((e) => TutorialStepModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      sourceName: json['source_name']?.toString(),
      sourceUrl: json['source_url']?.toString(),
    );
  }

  factory TutorialModel.fromOffline(Map<String, dynamic> json, String locale) {
    return TutorialModel(
      id: json['slug'].toString(),
      category: json['category'].toString(),
      title: LText.fromJson(json['title']).get(locale),
      summary: LText.fromJson(json['summary']).get(locale),
      difficulty: (json['difficulty'] ?? 'mudah').toString(),
      durationMinutes: (json['duration_minutes'] as num?)?.toInt() ?? 15,
      pointsReward: (json['points_reward'] as num?)?.toInt() ?? 15,
      tools: (json['tools'] as List? ?? [])
          .map((e) => LText.fromJson(e).get(locale))
          .toList(),
      materials: (json['materials'] as List? ?? [])
          .map((e) => LText.fromJson(e).get(locale))
          .toList(),
      steps: (json['steps'] as List? ?? []).whereType<Map>().map((e) {
        return TutorialStepModel.fromOffline(Map<String, dynamic>.from(e));
      }).toList(),
      sourceName: json['source_name']?.toString(),
      sourceUrl: json['source_url']?.toString(),
    );
  }
}

class ScanIdeaModel {
  const ScanIdeaModel({
    required this.id,
    required this.title,
    required this.description,
    required this.difficulty,
    this.tutorialId,
    this.tools = const [],
    this.materials = const [],
    this.steps = const [],
    this.safety,
  });

  final String id;
  final LText title;
  final LText description;
  final String difficulty;
  final String? tutorialId;
  final List<LText> tools;
  final List<LText> materials;
  final List<TutorialStepModel> steps;
  final LText? safety;

  bool get hasGuide => steps.isNotEmpty;

  factory ScanIdeaModel.fromJson(Map<String, dynamic> json) {
    return ScanIdeaModel(
      id: json['id'].toString(),
      title: LText.fromJson(json['title']),
      description: LText.fromJson(json['description']),
      difficulty: (json['difficulty'] ?? 'mudah').toString(),
      tutorialId: json['tutorial_id']?.toString(),
      tools: _ltextList(json['tools']),
      materials: _ltextList(json['materials']),
      steps: (json['steps'] as List? ?? [])
          .whereType<Map>()
          .map(
            (step) =>
                TutorialStepModel.fromJson(Map<String, dynamic>.from(step)),
          )
          .toList(),
      safety: json['safety'] == null ? null : LText.fromJson(json['safety']),
    );
  }
}

class BankModel {
  const BankModel({
    required this.id,
    required this.name,
    required this.isVerified,
    this.address,
    this.city,
    this.province,
    this.kelurahan,
    this.kecamatan,
    this.bankType = 'unknown',
    this.verification = 'unverified',
    this.source = 'unknown',
    this.sourceUrl,
    this.phone,
    this.openingHours,
    this.latitude,
    this.longitude,
    this.distanceKm,
  });

  final String id;
  final String name;
  final bool isVerified;
  final String? address;
  final String? city;
  final String? province;
  final String? kelurahan;
  final String? kecamatan;
  final String bankType;
  final String verification;
  final String source;
  final String? sourceUrl;
  final String? phone;
  final String? openingHours;
  final double? latitude;
  final double? longitude;
  final double? distanceKm;

  bool get isOfficial => verification == 'official';
  bool get hasCoordinates => latitude != null && longitude != null;

  String get areaText => [
    kelurahan,
    kecamatan,
  ].where((e) => e != null && e.trim().isNotEmpty).join(', ');

  String get locationText => [
    address,
    city,
    province,
  ].where((e) => e != null && e.trim().isNotEmpty).join(', ');

  factory BankModel.fromJson(Map<String, dynamic> json) {
    return BankModel(
      id: json['id'].toString(),
      name: (json['name'] ?? '').toString(),
      isVerified: json['is_verified'] == true,
      address: json['address']?.toString(),
      city: json['city']?.toString(),
      province: json['province']?.toString(),
      kelurahan: json['kelurahan']?.toString(),
      kecamatan: json['kecamatan']?.toString(),
      bankType: (json['bank_type'] ?? 'unknown').toString(),
      verification: (json['verification'] ?? 'unverified').toString(),
      source: (json['source'] ?? 'unknown').toString(),
      sourceUrl: json['source_url']?.toString(),
      phone: json['phone']?.toString(),
      openingHours: json['opening_hours']?.toString(),
      latitude: _double(json['latitude']),
      longitude: _double(json['longitude']),
      distanceKm: _double(json['distance_km']),
    );
  }
}

class ProvinceCityModel {
  const ProvinceCityModel({
    required this.city,
    required this.tpd,
    required this.managedPercent,
    this.tpaType,
  });

  final String city;
  final double tpd;
  final double managedPercent;
  final String? tpaType;

  factory ProvinceCityModel.fromJson(Map<String, dynamic> json) {
    return ProvinceCityModel(
      city: (json['city'] ?? '').toString(),
      tpd: _double(json['tpd']) ?? 0,
      managedPercent: _double(json['managed_pct']) ?? 0,
      tpaType: json['tpa_type']?.toString(),
    );
  }
}

class ProvinceStatModel {
  const ProvinceStatModel({
    required this.province,
    required this.tpd,
    required this.annualTon,
    required this.bsuActive,
    required this.bsiActive,
    required this.cityCount,
    this.managedPercent,
    this.cities = const [],
  });

  final String province;
  final double tpd;
  final double annualTon;
  final double? managedPercent;
  final int bsuActive;
  final int bsiActive;
  final int cityCount;
  final List<ProvinceCityModel> cities;

  factory ProvinceStatModel.fromJson(Map<String, dynamic> json) {
    final rawCities = json['cities'];
    return ProvinceStatModel(
      province: (json['province'] ?? '').toString(),
      tpd: _double(json['tpd']) ?? 0,
      annualTon: _double(json['annual_ton']) ?? 0,
      managedPercent: _double(json['managed_pct']),
      bsuActive: (json['bsu_active'] as num?)?.toInt() ?? 0,
      bsiActive: (json['bsi_active'] as num?)?.toInt() ?? 0,
      cityCount: (json['city_count'] as num?)?.toInt() ?? 0,
      cities: rawCities is List
          ? rawCities
                .whereType<Map>()
                .map((item) => ProvinceCityModel.fromJson(_map(item)))
                .toList()
          : const [],
    );
  }
}

class ProvinceOverviewModel {
  const ProvinceOverviewModel({
    required this.source,
    required this.period,
    required this.nationalTpd,
    required this.nationalAnnualTon,
    required this.managedPercent,
    required this.bsuActive,
    required this.bsiActive,
    required this.provinces,
  });

  final String source;
  final String period;
  final double nationalTpd;
  final double nationalAnnualTon;
  final double managedPercent;
  final int bsuActive;
  final int bsiActive;
  final List<ProvinceStatModel> provinces;

  factory ProvinceOverviewModel.fromJson(Map<String, dynamic> json) {
    final national = _map(json['national']);
    final raw = json['provinces'];
    return ProvinceOverviewModel(
      source: (json['source'] ?? 'SIPSN').toString(),
      period: (json['period'] ?? '').toString(),
      nationalTpd: _double(national['tpd']) ?? 0,
      nationalAnnualTon: _double(national['annual_ton']) ?? 0,
      managedPercent: _double(national['managed_pct']) ?? 0,
      bsuActive: (national['bsu_active'] as num?)?.toInt() ?? 0,
      bsiActive: (national['bsi_active'] as num?)?.toInt() ?? 0,
      provinces: raw is List
          ? raw
                .whereType<Map>()
                .map((item) => ProvinceStatModel.fromJson(_map(item)))
                .toList()
          : const [],
    );
  }
}

class BarcodeSuggestionModel {
  const BarcodeSuggestionModel({
    required this.category,
    this.item,
    this.reason,
    this.note,
  });

  final String category;
  final LText? item;
  final LText? reason;
  final LText? note;

  factory BarcodeSuggestionModel.fromJson(Map<String, dynamic> json) {
    return BarcodeSuggestionModel(
      category: (json['category'] ?? '').toString(),
      item: json['item'] == null ? null : LText.fromJson(json['item']),
      reason: json['reason'] == null ? null : LText.fromJson(json['reason']),
      note: json['note'] == null ? null : LText.fromJson(json['note']),
    );
  }
}

class BarcodeResultModel {
  const BarcodeResultModel({
    required this.barcode,
    required this.found,
    required this.source,
    this.productName,
    this.brand,
    this.quantity,
    this.categories,
    this.packaging,
    this.imageUrl,
    this.suggestion,
  });

  final String barcode;
  final bool found;
  final String source;
  final String? productName;
  final String? brand;
  final String? quantity;
  final String? categories;
  final String? packaging;
  final String? imageUrl;
  final BarcodeSuggestionModel? suggestion;

  factory BarcodeResultModel.fromJson(Map<String, dynamic> json) {
    return BarcodeResultModel(
      barcode: (json['barcode'] ?? '').toString(),
      found: json['found'] == true,
      source: (json['source'] ?? 'local').toString(),
      productName: json['product_name']?.toString(),
      brand: json['brand']?.toString(),
      quantity: json['quantity']?.toString(),
      categories: json['categories']?.toString(),
      packaging: json['packaging']?.toString(),
      imageUrl: json['image_url']?.toString(),
      suggestion: json['suggestion'] == null
          ? null
          : BarcodeSuggestionModel.fromJson(_map(json['suggestion'])),
    );
  }
}

class ScanBoundingBoxModel {
  const ScanBoundingBoxModel({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  final double x;
  final double y;
  final double width;
  final double height;

  bool get isValid =>
      x >= 0 && y >= 0 && width > 0 && height > 0 && x <= 1 && y <= 1;

  factory ScanBoundingBoxModel.fromJson(Map<String, dynamic> json) {
    return ScanBoundingBoxModel(
      x: _double(json['x']) ?? 0,
      y: _double(json['y']) ?? 0,
      width: _double(json['width']) ?? 0,
      height: _double(json['height']) ?? 0,
    );
  }
}

class ScanObjectModel {
  const ScanObjectModel({
    required this.item,
    required this.category,
    required this.confidence,
    required this.recyclability,
    this.material,
    this.recyclabilityNote,
    this.detectedText,
    this.textConfidence = 0,
    this.boundingBox,
  });

  final LText item;
  final String category;
  final double confidence;
  final LText? material;
  final String recyclability;
  final LText? recyclabilityNote;
  final String? detectedText;
  final double textConfidence;
  final ScanBoundingBoxModel? boundingBox;

  factory ScanObjectModel.fromJson(Map<String, dynamic> json) {
    final box = json['bounding_box'];
    return ScanObjectModel(
      item: LText.fromJson(json['item']),
      category: (json['category'] ?? 'residu').toString(),
      confidence: _double(json['confidence']) ?? 0,
      material: json['material'] == null
          ? null
          : LText.fromJson(json['material']),
      recyclability: (json['recyclability'] ?? 'residual').toString(),
      recyclabilityNote: json['recyclability_note'] == null
          ? null
          : LText.fromJson(json['recyclability_note']),
      detectedText: (json['detected_text'] ?? '').toString().trim(),
      textConfidence: _double(json['text_confidence']) ?? 0,
      boundingBox: box is Map
          ? ScanBoundingBoxModel.fromJson(Map<String, dynamic>.from(box))
          : null,
    );
  }
}

class ScanResultModel {
  const ScanResultModel({
    required this.id,
    required this.status,
    required this.category,
    required this.imageUrl,
    required this.source,
    required this.createdAt,
    this.item,
    this.confidence,
    this.reason,
    this.material,
    this.detectedText,
    this.objects = const [],
    this.ideas = const [],
    this.pointsAwarded = 0,
    this.isCached = false,
  });

  final String id;
  final String status;
  final LText? item;
  final String? category;
  final double? confidence;
  final LText? reason;
  final LText? material;
  final String? detectedText;
  final List<ScanObjectModel> objects;
  final String imageUrl;
  final List<ScanIdeaModel> ideas;
  final int pointsAwarded;
  final String source;
  final bool isCached;
  final DateTime? createdAt;

  factory ScanResultModel.fromJson(Map<String, dynamic> json) {
    return ScanResultModel(
      id: json['id'].toString(),
      status: (json['status'] ?? 'completed').toString(),
      item: json['item'] == null ? null : LText.fromJson(json['item']),
      category: json['category']?.toString(),
      confidence: _double(json['confidence']),
      reason: json['reason'] == null ? null : LText.fromJson(json['reason']),
      material: json['material'] == null
          ? null
          : LText.fromJson(json['material']),
      detectedText: (json['detected_text'] ?? '').toString().trim(),
      objects: (json['objects'] as List? ?? [])
          .whereType<Map>()
          .map((e) => ScanObjectModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      imageUrl: (json['image_url'] ?? '').toString(),
      ideas: (json['ideas'] as List? ?? [])
          .whereType<Map>()
          .map((e) => ScanIdeaModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      pointsAwarded: (json['points_awarded'] as num?)?.toInt() ?? 0,
      source: (json['source'] ?? 'gemini').toString(),
      isCached: json['is_cached'] == true,
      createdAt: _date(json['created_at']),
    );
  }

  factory ScanResultModel.offline({
    required String category,
    required LText item,
    required LText reason,
    required List<ScanIdeaModel> ideas,
    String? imageUrl,
  }) {
    return ScanResultModel(
      id: 'offline-${DateTime.now().millisecondsSinceEpoch}',
      status: 'completed',
      item: item,
      category: category,
      reason: reason,
      imageUrl: imageUrl ?? '',
      ideas: ideas,
      source: 'offline',
      createdAt: DateTime.now(),
    );
  }
}

class ScanHistoryItemModel {
  const ScanHistoryItemModel({
    required this.id,
    required this.imageUrl,
    required this.source,
    this.item,
    this.category,
    this.confidence,
    this.createdAt,
  });

  final String id;
  final LText? item;
  final String? category;
  final double? confidence;
  final String imageUrl;
  final String source;
  final DateTime? createdAt;

  factory ScanHistoryItemModel.fromJson(Map<String, dynamic> json) {
    return ScanHistoryItemModel(
      id: json['id'].toString(),
      item: json['item'] == null ? null : LText.fromJson(json['item']),
      category: json['category']?.toString(),
      confidence: _double(json['confidence']),
      imageUrl: (json['image_url'] ?? '').toString(),
      source: (json['source'] ?? 'gemini').toString(),
      createdAt: _date(json['created_at']),
    );
  }
}

class PointsInfoModel {
  const PointsInfoModel({
    required this.balance,
    required this.level,
    required this.levelName,
    required this.progress,
    this.nextLevelMin,
  });

  final int balance;
  final int level;
  final String levelName;
  final double progress;
  final int? nextLevelMin;

  factory PointsInfoModel.fromJson(Map<String, dynamic> json) {
    return PointsInfoModel(
      balance: (json['balance'] as num?)?.toInt() ?? 0,
      level: (json['level'] as num?)?.toInt() ?? 1,
      levelName: (json['level_name'] ?? 'Seedling').toString(),
      progress: _double(json['progress']) ?? 0,
      nextLevelMin: (json['next_level_min'] as num?)?.toInt(),
    );
  }
}

class ChallengeModel {
  const ChallengeModel({
    required this.id,
    required this.title,
    required this.description,
    required this.targetValue,
    required this.progress,
    required this.pointsReward,
    required this.completed,
    required this.claimed,
  });

  final String id;
  final String title;
  final String description;
  final int targetValue;
  final int progress;
  final int pointsReward;
  final bool completed;
  final bool claimed;

  factory ChallengeModel.fromJson(Map<String, dynamic> json) {
    return ChallengeModel(
      id: json['id'].toString(),
      title: json['title'].toString(),
      description: json['description'].toString(),
      targetValue: (json['target_value'] as num?)?.toInt() ?? 1,
      progress: (json['progress'] as num?)?.toInt() ?? 0,
      pointsReward: (json['points_reward'] as num?)?.toInt() ?? 20,
      completed: json['completed'] == true,
      claimed: json['claimed'] == true,
    );
  }
}

class SourceModel {
  const SourceModel({
    required this.name,
    required this.url,
    required this.license,
    required this.usage,
    this.licenseEn,
    this.usageEn,
  });

  final String name;
  final String url;
  final String license;
  final String usage;
  final String? licenseEn;
  final String? usageEn;

  String licenseFor(String locale) {
    if (locale == 'en' && (licenseEn?.isNotEmpty ?? false)) return licenseEn!;
    return license;
  }

  String usageFor(String locale) {
    if (locale == 'en' && (usageEn?.isNotEmpty ?? false)) return usageEn!;
    return usage;
  }

  factory SourceModel.fromJson(Map<String, dynamic> json) {
    return SourceModel(
      name: json['name'].toString(),
      url: json['url'].toString(),
      license: (json['license'] ?? '').toString(),
      usage: (json['usage'] ?? '').toString(),
      licenseEn: json['license_en']?.toString(),
      usageEn: json['usage_en']?.toString(),
    );
  }
}

class WasteProvinceModel {
  const WasteProvinceModel({
    required this.name,
    required this.wasteTpd,
    required this.managedTpd,
    required this.managedPercent,
    required this.regencies,
  });

  final String name;
  final double wasteTpd;
  final double managedTpd;
  final double managedPercent;
  final int regencies;

  factory WasteProvinceModel.fromJson(Map<String, dynamic> json) {
    return WasteProvinceModel(
      name: (json['name'] ?? '').toString(),
      wasteTpd: _double(json['waste_tpd']) ?? 0,
      managedTpd: _double(json['managed_tpd']) ?? 0,
      managedPercent: _double(json['managed_percent']) ?? 0,
      regencies: (json['regencies'] as num?)?.toInt() ?? 0,
    );
  }
}

class NationalWasteModel {
  const NationalWasteModel({
    required this.scrapedAt,
    required this.sourceName,
    required this.sourceUrl,
    required this.siteLabel,
    required this.population,
    required this.tpaCount,
    required this.regenciesTotal,
    required this.regenciesWithData,
    required this.wasteGeneratedTpd,
    required this.wasteManagedTpd,
    required this.wasteUnmanagedTpd,
    required this.managedPercent,
    required this.verifiedRegencies,
    required this.sanctionProgressPercent,
    required this.provinces,
  });

  final DateTime? scrapedAt;
  final String sourceName;
  final String sourceUrl;
  final String siteLabel;
  final int? population;
  final int? tpaCount;
  final int regenciesTotal;
  final int regenciesWithData;
  final double wasteGeneratedTpd;
  final double wasteManagedTpd;
  final double wasteUnmanagedTpd;
  final double managedPercent;
  final int? verifiedRegencies;
  final double? sanctionProgressPercent;
  final List<WasteProvinceModel> provinces;

  factory NationalWasteModel.fromJson(Map<String, dynamic> json) {
    final source = _map(json['source']);
    final national = _map(json['national']);
    return NationalWasteModel(
      scrapedAt: _date(json['scraped_at']),
      sourceName: (source['name'] ?? 'SIPSN').toString(),
      sourceUrl: (source['url'] ?? '').toString(),
      siteLabel: (source['site_label'] ?? '').toString(),
      population: (national['population'] as num?)?.toInt(),
      tpaCount: (national['tpa_count'] as num?)?.toInt(),
      regenciesTotal: (national['regencies_total'] as num?)?.toInt() ?? 0,
      regenciesWithData:
          (national['regencies_with_data'] as num?)?.toInt() ?? 0,
      wasteGeneratedTpd: _double(national['waste_generated_tpd']) ?? 0,
      wasteManagedTpd: _double(national['waste_managed_tpd']) ?? 0,
      wasteUnmanagedTpd: _double(national['waste_unmanaged_tpd']) ?? 0,
      managedPercent: _double(national['managed_percent']) ?? 0,
      verifiedRegencies: (national['verified_regencies'] as num?)?.toInt(),
      sanctionProgressPercent: _double(national['sanction_progress_percent']),
      provinces: (json['provinces'] as List? ?? [])
          .whereType<Map>()
          .map(
            (item) =>
                WasteProvinceModel.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList(),
    );
  }
}

class ReferenceFigureModel {
  const ReferenceFigureModel({
    required this.value,
    required this.unit,
    required this.label,
  });

  final double value;
  final LText unit;
  final LText label;

  factory ReferenceFigureModel.fromJson(Map<String, dynamic> json) {
    return ReferenceFigureModel(
      value: _double(json['value']) ?? 0,
      unit: LText.fromJson(json['unit']),
      label: LText.fromJson(json['label']),
    );
  }
}

class ReferenceLinkModel {
  const ReferenceLinkModel({required this.label, required this.url});

  final LText label;
  final String url;

  factory ReferenceLinkModel.fromJson(Map<String, dynamic> json) {
    return ReferenceLinkModel(
      label: LText.fromJson(json['label']),
      url: (json['url'] ?? '').toString(),
    );
  }
}

class ReferenceSourceModel {
  const ReferenceSourceModel({
    required this.id,
    required this.scope,
    required this.year,
    required this.name,
    required this.publisher,
    required this.summary,
    required this.license,
    this.note,
    this.figures = const [],
    this.links = const [],
  });

  final String id;
  final String scope;
  final String year;
  final LText name;
  final LText publisher;
  final LText summary;
  final LText license;
  final LText? note;
  final List<ReferenceFigureModel> figures;
  final List<ReferenceLinkModel> links;

  bool get isNational => scope == 'national';
  String get primaryUrl => links.isEmpty ? '' : links.first.url;

  factory ReferenceSourceModel.fromJson(Map<String, dynamic> json) {
    return ReferenceSourceModel(
      id: (json['id'] ?? '').toString(),
      scope: (json['scope'] ?? 'national').toString(),
      year: (json['year'] ?? '').toString(),
      name: LText.fromJson(json['name']),
      publisher: LText.fromJson(json['publisher']),
      summary: LText.fromJson(json['summary']),
      license: LText.fromJson(json['license']),
      note: json['note'] == null ? null : LText.fromJson(json['note']),
      figures: (json['figures'] as List? ?? [])
          .whereType<Map>()
          .map(
            (item) =>
                ReferenceFigureModel.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList(),
      links: (json['links'] as List? ?? [])
          .whereType<Map>()
          .map(
            (item) =>
                ReferenceLinkModel.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList(),
    );
  }
}

class PagedResult<T> {
  const PagedResult({required this.items, this.nextCursor, this.total = 0});

  final List<T> items;
  final String? nextCursor;
  final int total;
}
