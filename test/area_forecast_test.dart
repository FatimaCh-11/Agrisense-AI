import 'package:agrisense_ai/features/weather_water/data/area_forecast.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('maps daily values and averages hourly humidity by date', () {
    final report = AreaForecast.parse({
      'daily': {
        'time': ['2026-12-18'],
        'temperature_2m_max': [20],
        'temperature_2m_min': [8],
        'precipitation_sum': [2],
        'et0_fao_evapotranspiration': [1.5],
        'wind_speed_10m_max': [12],
      },
      'hourly': {
        'time': ['2026-12-18T00:00', '2026-12-18T01:00'],
        'relative_humidity_2m': [70, 80],
      },
    });
    expect(report.areaFallback, isTrue);
    expect(report.days.single.humidity, 75);
    expect(report.days.single.et0, 1.5);
    expect(report.days.single.rain, 2);
  });
}
