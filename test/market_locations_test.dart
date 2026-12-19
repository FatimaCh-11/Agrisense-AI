import 'package:flutter_test/flutter_test.dart';
import 'package:agrisense_ai/features/market/domain/market_locations.dart';

void main() {
  test('normalizes Chistian to Chishtian in Bahawalnagar', () {
    expect(canonicalMandiName(' chistian '), 'Chishtian');
    expect(canonicalMandiDistrict('Chistian', 'Other'), 'Bahawalnagar');
    expect(mandiCoordinates.containsKey('Chishtian'), isTrue);
  });

  test('preserves other market names and districts', () {
    expect(canonicalMandiName(' okara '), 'Okara');
    expect(canonicalMandiDistrict('Okara', 'Okara'), 'Okara');
    expect(canonicalMandiName('Another market'), 'Another market');
  });
}
