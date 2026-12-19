import 'package:agrisense_ai/core/config/app_config.dart';
import 'package:agrisense_ai/features/crop_doctor/domain/diagnosis_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads the bundled public Supabase configuration', () async {
    await AppConfig.load();
    expect(AppConfig.supabaseConfigured, isTrue);
  });

  test('Supabase URL validation accepts hosted and local projects', () {
    expect(AppConfig.isValidSupabaseUrl('https://example.supabase.co'), isTrue);
    expect(AppConfig.isValidSupabaseUrl('http://localhost:54321'), isTrue);
    expect(AppConfig.isValidSupabaseUrl(''), isFalse);
    expect(AppConfig.isValidSupabaseUrl('example.supabase.co'), isFalse);
  });

  test('saved manual crop retains reference metadata and uncertainty', () {
    final result = DiagnosisResult.fromJson({
      'id': 'diagnosis-1',
      'ai_result': {
        'crop_type': 'wheat',
        'confidence_band': 'uncertain',
        'predictions': [
          {
            'disease_id': 'uncertain',
            'disease_name': 'Uncertain / other',
            'confidence': 0.2,
            'visible_evidence': ['Visible yellowing'],
            'pathogen_scientific_name': null,
            'source_reference': '',
          }
        ],
      },
      'confidence': 0.2,
    });
    expect(result.cropType, 'wheat');
    expect(result.confidenceBand, 'uncertain');
    expect(result.topPrediction.visibleEvidence, ['Visible yellowing']);
    expect(result.topPrediction.pathogenScientificName, isEmpty);
  });

  test('prediction preserves supplied scientific name and citation', () {
    final prediction = DiseasePrediction.fromJson({
      'disease_id': 'record',
      'disease_name': 'Reference disease',
      'pathogen_scientific_name': 'Source supplied name',
      'source_reference': 'https://example.org/reference',
    });
    expect(prediction.pathogenScientificName, 'Source supplied name');
    expect(prediction.sourceReference, 'https://example.org/reference');
  });
}
