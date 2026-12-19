import '../../crop_doctor/domain/diagnosis_models.dart';

class ExpertReviewCase {
  const ExpertReviewCase({
    required this.diagnosis,
    required this.farmerId,
    required this.farmerName,
    required this.cropId,
    required this.cropType,
    required this.variety,
    required this.farmName,
    required this.district,
    required this.topDiseaseId,
  });

  final DiagnosisResult diagnosis;
  final String farmerId;
  final String farmerName;
  final String? cropId;
  final String cropType;
  final String variety;
  final String farmName;
  final String district;
  final String? topDiseaseId;
}

class KnowledgeBaseDisease {
  const KnowledgeBaseDisease({
    required this.id,
    required this.cropType,
    required this.nameEn,
    required this.nameUr,
    required this.symptoms,
    required this.causes,
    required this.organicTreatment,
    required this.chemicalTreatment,
    required this.prevention,
    required this.sourceReference,
  });

  final String id, cropType, nameEn, nameUr, symptoms, causes;
  final String organicTreatment, chemicalTreatment, prevention, sourceReference;

  factory KnowledgeBaseDisease.fromJson(Map<String, dynamic> json) =>
      KnowledgeBaseDisease(
        id: json['id'] as String,
        cropType: json['crop_type'] as String,
        nameEn: json['name_en'] as String,
        nameUr: json['name_ur'] as String,
        symptoms: json['symptoms'] as String,
        causes: json['causes'] as String,
        organicTreatment: json['organic_treatment'] as String,
        chemicalTreatment: json['chemical_treatment'] as String,
        prevention: json['prevention'] as String,
        sourceReference: json['source_reference'] as String,
      );
}
