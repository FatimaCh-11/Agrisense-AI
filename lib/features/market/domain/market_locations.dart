/// City centres used for approximate distance calculations.
/// Chishtian coordinates: https://mapcarta.com/14707824
const mandiCoordinates = <String, List<double>>{
  'Sahiwal': [30.6612, 73.1085],
  'Okara': [30.8138, 73.4534],
  'Pakpattan': [30.3410, 73.3866],
  'Multan': [30.1575, 71.5249],
  'Chishtian': [29.7946, 72.8578],
};

String canonicalMandiName(String name) {
  final trimmed = name.trim();
  final normalized = trimmed.toLowerCase();
  if (normalized == 'chistian' || normalized == 'chishtian') {
    return 'Chishtian';
  }
  for (final market in mandiCoordinates.keys) {
    if (market.toLowerCase() == normalized) return market;
  }
  return trimmed;
}

String canonicalMandiDistrict(String name, String district) =>
    canonicalMandiName(name) == 'Chishtian' ? 'Bahawalnagar' : district.trim();
