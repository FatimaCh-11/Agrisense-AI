import 'package:agrisense_ai/features/weather_water/domain/weather_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('restored irrigation estimates are explicitly marked as saved', () {
    final json = {
      'summary': 'Check soil moisture',
      'kc': 0.8,
      'growth_stage': 'vegetative',
      'crop_type': 'wheat',
      'days': <Map<String, dynamic>>[],
      'assumptions': ['Forecast rainfall'],
    };
    expect(IrrigationPlan.fromJson(json).cached, isFalse);
    expect(IrrigationPlan.fromJson(json, cached: true).cached, isTrue);
  });
}
