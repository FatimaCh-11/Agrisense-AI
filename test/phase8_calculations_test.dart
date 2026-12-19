import 'package:flutter_test/flutter_test.dart';
import 'package:agrisense_ai/features/market/domain/market_models.dart';
import 'package:agrisense_ai/features/weather_water/domain/weather_models.dart';

void main() {
  group('confidence policy', () {
    test('uses the documented thresholds', () {
      expect(confidenceBandFor(0.75), 'likely');
      expect(confidenceBandFor(0.50), 'possible');
      expect(confidenceBandFor(0.49), 'uncertain');
    });
  });

  test('irrigation subtracts rainfall and never goes below zero', () {
    expect(
        calculateNetIrrigationMm(et0Mm: 5, cropCoefficient: 1.2, rainfallMm: 2),
        closeTo(4, 0.0001));
    expect(
        calculateNetIrrigationMm(et0Mm: 5, cropCoefficient: 1.2, rainfallMm: 8),
        0);
  });

  test('profit estimate calculates revenue, costs and break-even', () {
    final estimate = ProfitEstimate.calculate(
        acres: 2, yieldPerAcre: 30, pricePerMaund: 3000, costsPerAcre: 20000);
    expect(estimate.revenue, 180000);
    expect(estimate.totalCost, 40000);
    expect(estimate.profit, 140000);
    expect(estimate.breakEvenPrice, closeTo(666.6667, 0.001));
  });
}
