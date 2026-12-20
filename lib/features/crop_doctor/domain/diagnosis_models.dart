import 'dart:typed_data';

class CropChoice {
  const CropChoice(
      {required this.id,
      required this.cropType,
      required this.variety,
      required this.growthStage,
      required this.isSampleData});
  final String id;
  final String cropType;
  final String variety;
  final String growthStage;
  final bool isSampleData;

  factory CropChoice.fromJson(Map<String, Object?> json) => CropChoice(
        id: json['id'] as String,
        cropType: json['crop_type'] as String,
        variety: json['variety'] as String? ?? '',
        growthStage: json['growth_stage'] as String? ?? 'seedling',
        isSampleData: json['is_sample_data'] as bool? ?? false,
      );
}

class DiseasePrediction {
  const DiseasePrediction({
    required this.diseaseId,
    required this.name,
    required this.confidence,
    required this.visibleEvidence,
    this.pathogenScientificName = '',
    this.sourceReference = '',
    this.sourceName = '',
    this.spreadingNature = '',
    this.sourceVerified = false,
    this.agronomistReviewStatus = 'pending',
  });
  final String diseaseId;
  final String name;
  final double confidence;
  final List<String> visibleEvidence;
  final String pathogenScientificName;
  final String sourceReference;
  final String sourceName;
  final String spreadingNature;
  final bool sourceVerified;
  final String agronomistReviewStatus;

  factory DiseasePrediction.fromJson(Map<String, Object?> json) =>
      DiseasePrediction(
        diseaseId: json['disease_id'] as String? ?? 'uncertain',
        name: json['disease_name'] as String? ?? 'Uncertain / other',
        confidence: (json['confidence'] as num?)?.toDouble() ?? 0,
        pathogenScientificName:
            json['pathogen_scientific_name'] as String? ?? '',
        sourceReference: json['source_reference'] as String? ?? '',
        sourceName: json['source_name'] as String? ?? '',
        spreadingNature: json['spreading_nature'] as String? ?? '',
        sourceVerified: json['source_verified'] as bool? ?? false,
        agronomistReviewStatus:
            json['agronomist_review_status'] as String? ?? 'pending',
        visibleEvidence: (json['visible_evidence'] as List? ?? const [])
            .whereType<String>()
            .toList(),
      );
}

class TreatmentAdvice {
  const TreatmentAdvice({
    required this.organic,
    required this.chemical,
    required this.prevention,
    required this.sourceReference,
  });
  final String organic;
  final String chemical;
  final String prevention;
  final String sourceReference;

  factory TreatmentAdvice.fromJson(Map<String, Object?> json) =>
      TreatmentAdvice(
        organic: json['organic'] as String? ?? '',
        chemical: json['chemical'] as String? ?? '',
        prevention: json['prevention'] as String? ?? '',
        sourceReference: json['source_reference'] as String? ?? '',
      );
}

class WeatherSnapshot {
  const WeatherSnapshot({
    this.temperatureC,
    this.humidityPercent,
    this.precipitationMm,
    this.windKmh,
    this.rainExpected36h = false,
    this.unavailable = false,
  });
  final double? temperatureC;
  final double? humidityPercent;
  final double? precipitationMm;
  final double? windKmh;
  final bool rainExpected36h;
  final bool unavailable;

  factory WeatherSnapshot.fromJson(Map<String, Object?> json) =>
      WeatherSnapshot(
        temperatureC: (json['temperature_c'] as num?)?.toDouble(),
        humidityPercent: (json['humidity_percent'] as num?)?.toDouble(),
        precipitationMm: (json['precipitation_mm'] as num?)?.toDouble(),
        windKmh: (json['wind_kmh'] as num?)?.toDouble(),
        rainExpected36h: json['rain_expected_36h'] as bool? ?? false,
        unavailable: json['unavailable'] as bool? ?? false,
      );
}

class DiagnosisResult {
  const DiagnosisResult({
    required this.id,
    required this.imagePath,
    required this.cropType,
    required this.imageQuality,
    required this.predictions,
    required this.confidence,
    required this.confidenceBand,
    required this.severity,
    required this.affectedAreaPercent,
    required this.reasoningSummary,
    required this.limitations,
    required this.needsExpertReview,
    required this.status,
    required this.weatherNote,
    required this.weather,
    required this.treatments,
    required this.createdAt,
    required this.promptVersion,
    required this.modelVersion,
    this.treatmentApproved = false,
  });

  final String id;
  final String imagePath;
  final String cropType;
  final String imageQuality;
  final List<DiseasePrediction> predictions;
  final double confidence;
  final String confidenceBand;
  final String severity;
  final double affectedAreaPercent;
  final String reasoningSummary;
  final List<String> limitations;
  final bool needsExpertReview;
  final String status;
  final String weatherNote;
  final WeatherSnapshot weather;
  final TreatmentAdvice treatments;
  final DateTime createdAt;
  final String promptVersion;
  final String modelVersion;
  final bool treatmentApproved;

  DiseasePrediction get topPrediction => predictions.isEmpty
      ? const DiseasePrediction(
          diseaseId: 'uncertain',
          name: 'Uncertain / other',
          confidence: 0,
          visibleEvidence: [])
      : predictions.first;

  factory DiagnosisResult.fromJson(Map<String, Object?> json) {
    final rawResult = json['ai_result'];
    final ai = rawResult is Map ? Map<String, Object?>.from(rawResult) : json;
    final rawTreatments = ai['treatments'];
    final rawWeather = json['weather_snapshot'];
    return DiagnosisResult(
      id: json['id'] as String? ?? '',
      imagePath: json['image_path'] as String? ?? '',
      cropType: json['crop_type'] as String? ??
          ai['crop_type'] as String? ??
          'unknown',
      imageQuality: ai['image_quality'] as String? ?? 'fair',
      predictions: (ai['predictions'] as List? ?? const [])
          .whereType<Map>()
          .map((item) =>
              DiseasePrediction.fromJson(Map<String, Object?>.from(item)))
          .toList(growable: false),
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0,
      confidenceBand: ai['confidence_band'] as String? ?? 'uncertain',
      severity:
          ai['severity'] as String? ?? json['severity'] as String? ?? 'low',
      affectedAreaPercent:
          (ai['affected_area_estimate_percent'] as num?)?.toDouble() ?? 0,
      reasoningSummary: ai['reasoning_summary'] as String? ?? '',
      limitations: (ai['limitations'] as List? ?? const [])
          .whereType<String>()
          .toList(growable: false),
      needsExpertReview: ai['needs_expert_review'] as bool? ?? false,
      status: json['status'] as String? ?? 'ai_only',
      weatherNote: ai['weather_note'] as String? ?? '',
      weather: rawWeather is Map
          ? WeatherSnapshot.fromJson(Map<String, Object?>.from(rawWeather))
          : const WeatherSnapshot(unavailable: true),
      treatments: rawTreatments is Map
          ? TreatmentAdvice.fromJson(Map<String, Object?>.from(rawTreatments))
          : const TreatmentAdvice(
              organic: '', chemical: '', prevention: '', sourceReference: ''),
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now(),
      promptVersion: json['prompt_version'] as String? ?? '',
      modelVersion: json['model_version'] as String? ?? '',
      treatmentApproved: ai['treatment_approved'] as bool? ?? false,
    );
  }
}

class DiagnosisRouteData {
  const DiagnosisRouteData({required this.result, this.imageBytes});
  final DiagnosisResult result;
  final Uint8List? imageBytes;
}
