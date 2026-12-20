class AdminMetric {
  const AdminMetric(this.label, this.count, {this.secondary = ''});
  final String label;
  final int count;
  final String secondary;
  factory AdminMetric.fromJson(Map<String, dynamic> json) => AdminMetric(
        json['label'] as String? ?? '',
        (json['count'] as num?)?.toInt() ?? 0,
        secondary: json['secondary'] as String? ?? '',
      );
}

class AdminDayCount {
  const AdminDayCount(this.date, this.count);
  final DateTime date;
  final int count;
  factory AdminDayCount.fromJson(Map<String, dynamic> json) => AdminDayCount(
      DateTime.parse(json['date'] as String),
      (json['count'] as num?)?.toInt() ?? 0);
}

class OutbreakCell {
  const OutbreakCell({
    required this.latitude,
    required this.longitude,
    required this.count,
    required this.district,
    required this.cropType,
    required this.disease,
    required this.highSeverityCount,
  });
  final double latitude, longitude;
  final int count, highSeverityCount;
  final String district, cropType, disease;
  factory OutbreakCell.fromJson(Map<String, dynamic> json) => OutbreakCell(
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
        count: (json['count'] as num).toInt(),
        district: json['district'] as String? ?? '',
        cropType: json['crop_type'] as String? ?? 'unknown',
        disease: json['disease'] as String? ?? 'Unknown',
        highSeverityCount: (json['high_severity_count'] as num?)?.toInt() ?? 0,
      );
}

class AdminDashboardData {
  const AdminDashboardData({
    required this.totalUsers,
    required this.farmers,
    required this.experts,
    required this.admins,
    required this.totalDiagnoses,
    required this.pendingReviews,
    required this.reviewRate,
    required this.agreementRate,
    required this.reviewCount,
    required this.diagnosesOverTime,
    required this.byDisease,
    required this.byCrop,
    required this.byDistrict,
    required this.outbreakCells,
    this.aiReport,
  });
  final int totalUsers, farmers, experts, admins;
  final int totalDiagnoses, pendingReviews, reviewCount;
  final double reviewRate, agreementRate;
  final List<AdminDayCount> diagnosesOverTime;
  final List<AdminMetric> byDisease, byCrop, byDistrict;
  final List<OutbreakCell> outbreakCells;
  final String? aiReport;

  factory AdminDashboardData.fromJson(Map<String, dynamic> json) =>
      AdminDashboardData(
        totalUsers: _int(json, 'total_users'),
        farmers: _int(json, 'farmers'),
        experts: _int(json, 'experts'),
        admins: _int(json, 'admins'),
        totalDiagnoses: _int(json, 'total_diagnoses'),
        pendingReviews: _int(json, 'pending_reviews'),
        reviewRate: _double(json, 'review_rate'),
        agreementRate: _double(json, 'agreement_rate'),
        reviewCount: _int(json, 'review_count'),
        diagnosesOverTime:
            _list(json, 'diagnoses_over_time', AdminDayCount.fromJson),
        byDisease: _list(json, 'by_disease', AdminMetric.fromJson),
        byCrop: _list(json, 'by_crop', AdminMetric.fromJson),
        byDistrict: _list(json, 'by_district', AdminMetric.fromJson),
        outbreakCells: _list(json, 'outbreak_cells', OutbreakCell.fromJson),
        aiReport: json['ai_report'] as String?,
      );
}

int _int(Map<String, dynamic> json, String key) =>
    (json[key] as num?)?.toInt() ?? 0;
double _double(Map<String, dynamic> json, String key) =>
    (json[key] as num?)?.toDouble() ?? 0;
List<T> _list<T>(Map<String, dynamic> json, String key,
        T Function(Map<String, dynamic>) parse) =>
    (json[key] as List? ?? const [])
        .whereType<Map>()
        .map((item) => parse(Map<String, dynamic>.from(item)))
        .toList(growable: false);

class AdminUser {
  const AdminUser({
    required this.id,
    required this.fullName,
    required this.phone,
    required this.role,
    required this.district,
    required this.language,
    required this.createdAt,
  });
  final String id, fullName, role, district, language;
  final String? phone;
  final DateTime createdAt;
  factory AdminUser.fromJson(Map<String, dynamic> json) => AdminUser(
        id: json['id'] as String,
        fullName: json['full_name'] as String? ?? '',
        phone: json['phone'] as String?,
        role: json['role'] as String,
        district: json['district'] as String? ?? '',
        language: json['preferred_language'] as String? ?? 'en',
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}

class AdminAuditEntry {
  const AdminAuditEntry({
    required this.id,
    required this.actorId,
    required this.actorName,
    required this.action,
    required this.entity,
    required this.entityId,
    required this.metadata,
    required this.createdAt,
  });
  final String id, action, entity;
  final String? actorId, actorName, entityId;
  final Map<String, dynamic> metadata;
  final DateTime createdAt;
  factory AdminAuditEntry.fromJson(Map<String, dynamic> json) =>
      AdminAuditEntry(
        id: json['id'] as String,
        actorId: json['actor_id'] as String?,
        actorName: json['actor_name'] as String?,
        action: json['action'] as String,
        entity: json['entity'] as String,
        entityId: json['entity_id'] as String?,
        metadata: json['metadata'] is Map
            ? Map<String, dynamic>.from(json['metadata'] as Map)
            : const {},
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}

class AdminDisease {
  const AdminDisease({
    required this.id,
    required this.cropType,
    required this.nameEn,
    required this.nameUr,
    required this.symptoms,
    required this.causes,
    required this.organicTreatment,
    required this.chemicalTreatment,
    required this.prevention,
    required this.favorableWeather,
    required this.severityGuide,
    required this.sourceReference,
    required this.sample,
    required this.verified,
    this.sourceVerified = false,
    this.sourceName = '',
    this.spreadingNature = '',
    this.agronomistReviewStatus = 'pending',
  });
  final String id, cropType, nameEn, nameUr, symptoms, causes;
  final String organicTreatment, chemicalTreatment, prevention, sourceReference;
  final Map<String, dynamic> favorableWeather, severityGuide;
  final bool sample, verified, sourceVerified;
  final String sourceName, spreadingNature, agronomistReviewStatus;
  factory AdminDisease.fromJson(Map<String, dynamic> json) => AdminDisease(
        id: json['id'] as String,
        cropType: json['crop_type'] as String,
        nameEn: json['name_en'] as String,
        nameUr: json['name_ur'] as String,
        symptoms: json['symptoms'] as String,
        causes: json['causes'] as String,
        organicTreatment: json['organic_treatment'] as String,
        chemicalTreatment: json['chemical_treatment'] as String,
        prevention: json['prevention'] as String,
        favorableWeather: Map<String, dynamic>.from(
            json['favorable_weather'] as Map? ?? const {}),
        severityGuide: Map<String, dynamic>.from(
            json['severity_guide'] as Map? ?? const {}),
        sourceReference: json['source_reference'] as String,
        sample: json['is_sample_data'] as bool? ?? false,
        verified: json['is_verified'] as bool? ?? false,
        sourceVerified: json['source_verified'] as bool? ?? false,
        sourceName: json['source_name'] as String? ?? '',
        spreadingNature: json['spreading_nature'] as String? ?? '',
        agronomistReviewStatus:
            json['agronomist_review_status'] as String? ?? 'pending',
      );
}
