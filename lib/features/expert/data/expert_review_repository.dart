import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/expert_review_models.dart';
import '../../crop_doctor/domain/diagnosis_models.dart';

final expertReviewRepositoryProvider =
    Provider((ref) => ExpertReviewRepository(Supabase.instance.client));

class ExpertReviewRepository {
  ExpertReviewRepository(this._client);
  final SupabaseClient _client;

  Future<List<ExpertReviewCase>> pendingCases() async {
    final rows = await _client
        .from('diagnoses')
        .select(
            'id,farmer_id,crop_id,top_disease_id,image_path,ai_result,confidence,severity,status,weather_snapshot,model_version,prompt_version,created_at')
        .eq('status', 'pending_review')
        .order('created_at')
        .limit(100);
    return _hydrate(rows.map((row) => Map<String, dynamic>.from(row)).toList());
  }

  Future<ExpertReviewCase> caseById(String id) async {
    final row = await _client
        .from('diagnoses')
        .select(
            'id,farmer_id,crop_id,top_disease_id,image_path,ai_result,confidence,severity,status,weather_snapshot,model_version,prompt_version,created_at')
        .eq('id', id)
        .single();
    final cases = await _hydrate([Map<String, dynamic>.from(row)]);
    if (cases.isEmpty) throw Exception('This review case is unavailable.');
    return cases.first;
  }

  Future<List<ExpertReviewCase>> _hydrate(
      List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty) return const [];
    final cropIds = rows
        .map((row) => row['crop_id'] as String?)
        .whereType<String>()
        .toSet()
        .toList();
    final farmerIds =
        rows.map((row) => row['farmer_id'] as String).toSet().toList();
    final crops = cropIds.isEmpty
        ? <Map<String, dynamic>>[]
        : (await _client
                .from('crops_with_current_stage')
                .select('id,crop_type,variety,farm_id')
                .inFilter('id', cropIds))
            .map((row) => Map<String, dynamic>.from(row))
            .toList();
    final farmIds = crops
        .map((crop) => crop['farm_id'] as String?)
        .whereType<String>()
        .toSet()
        .toList();
    final farms = farmIds.isEmpty
        ? <Map<String, dynamic>>[]
        : (await _client
                .from('farms')
                .select('id,name,district')
                .inFilter('id', farmIds))
            .map((row) => Map<String, dynamic>.from(row))
            .toList();
    final profiles = (await _client
            .from('profiles')
            .select('id,full_name,district')
            .inFilter('id', farmerIds))
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
    final cropById = {for (final crop in crops) crop['id'] as String: crop};
    final farmById = {for (final farm in farms) farm['id'] as String: farm};
    final profileById = {
      for (final profile in profiles) profile['id'] as String: profile
    };

    return rows.map((row) {
      final crop = cropById[row['crop_id']] ?? const <String, dynamic>{};
      final farm = farmById[crop['farm_id']] ?? const <String, dynamic>{};
      final profile =
          profileById[row['farmer_id']] ?? const <String, dynamic>{};
      final disease = row['ai_result'] is Map
          ? Map<String, dynamic>.from(row['ai_result'] as Map)
          : <String, dynamic>{};
      final diagnosisJson = <String, dynamic>{
        ...row,
        'crop_type': crop['crop_type'] ?? 'unknown'
      };
      final diagnosis = DiagnosisResult.fromJson(diagnosisJson);
      return ExpertReviewCase(
        diagnosis: diagnosis,
        farmerId: row['farmer_id'] as String,
        farmerName: (profile['full_name'] as String?)?.trim().isNotEmpty == true
            ? (profile['full_name'] as String).trim()
            : 'Farmer',
        cropId: row['crop_id'] as String?,
        cropType: crop['crop_type'] as String? ?? 'unknown',
        variety: crop['variety'] as String? ?? '',
        farmName: farm['name'] as String? ?? '',
        district:
            farm['district'] as String? ?? profile['district'] as String? ?? '',
        topDiseaseId: row['top_disease_id'] as String? ??
            (disease['predictions'] is List &&
                    (disease['predictions'] as List).isNotEmpty
                ? ((disease['predictions'] as List).first as Map)['disease_id']
                    as String?
                : null),
      );
    }).toList(growable: false);
  }

  Future<List<KnowledgeBaseDisease>> knowledgeForCrop(String cropType) async {
    final rows = await _client
        .from('diseases_kb')
        .select(
            'id,crop_type,name_en,name_ur,symptoms,causes,organic_treatment,chemical_treatment,prevention,source_reference')
        .eq('crop_type', cropType)
        .order('name_en');
    return rows
        .map((row) =>
            KnowledgeBaseDisease.fromJson(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }

  Future<String> signedImageUrl(String diagnosisId) async {
    final response = await _client.functions
        .invoke('diagnosis-image', body: {'diagnosis_id': diagnosisId});
    if (response.data is! Map ||
        (response.data as Map)['signed_url'] is! String) {
      throw Exception('The private photo is temporarily unavailable.');
    }
    return (response.data as Map)['signed_url'] as String;
  }

  Future<void> submit({
    required String diagnosisId,
    required String verdict,
    required String notes,
    String? correctedDiseaseId,
  }) async {
    await _client.functions.invoke('submit-expert-review', body: {
      'diagnosis_id': diagnosisId,
      'verdict': verdict,
      'corrected_disease_id': correctedDiseaseId,
      'notes': notes,
    });
  }
}
