import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/weather_models.dart';

/// Fetches a public forecast for an approximate area, without sending farm IDs.
class AreaForecast {
  AreaForecast({this.client});
  final http.Client? client;

  Future<WeatherReport> load(double latitude, double longitude) async {
    if (!latitude.isFinite || !longitude.isFinite ||
        latitude.abs() > 90 || longitude.abs() > 180) {
      throw const FormatException('Invalid coordinates');
    }
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': latitude.toStringAsFixed(1),
      'longitude': longitude.toStringAsFixed(1),
      'daily': 'temperature_2m_max,temperature_2m_min,precipitation_sum,'
          'et0_fao_evapotranspiration,wind_speed_10m_max',
      'hourly': 'relative_humidity_2m',
      'timezone': 'Asia/Karachi',
      'forecast_days': '7',
    });
    final response = await (client?.get(uri) ?? http.get(uri))
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw Exception('Weather provider returned ${response.statusCode}');
    }
    return parse(jsonDecode(response.body) as Map<String, dynamic>);
  }

  static WeatherReport parse(Map<String, dynamic> json) {
    final daily = json['daily'] as Map<String, dynamic>;
    final hourly = json['hourly'] as Map<String, dynamic>;
    final dates = (daily['time'] as List).cast<String>();
    final times = (hourly['time'] as List).cast<String>();
    final humidity = hourly['relative_humidity_2m'] as List;
    if (dates.isEmpty || times.length != humidity.length) {
      throw const FormatException('Incomplete forecast');
    }
    double value(String key, int index) {
      final v = (daily[key] as List)[index];
      if (v is! num || !v.isFinite) {
        throw const FormatException('Incomplete daily forecast');
      }
      return v.toDouble();
    }

    final days = <ForecastDay>[];
    for (var i = 0; i < dates.length; i++) {
      final readings = <double>[];
      for (var h = 0; h < times.length; h++) {
        final v = humidity[h];
        if (times[h].startsWith(dates[i]) && v is num && v.isFinite) {
          readings.add(v.toDouble());
        }
      }
      if (readings.isEmpty) {
        throw const FormatException('Missing humidity');
      }
      days.add(ForecastDay(
        date: DateTime.parse(dates[i]),
        high: value('temperature_2m_max', i),
        low: value('temperature_2m_min', i),
        rain: value('precipitation_sum', i),
        et0: value('et0_fao_evapotranspiration', i),
        wind: value('wind_speed_10m_max', i),
        humidity: readings.reduce((a, b) => a + b) / readings.length,
      ));
    }
    return WeatherReport(days: days, alerts: const [], areaFallback: true);
  }
}
