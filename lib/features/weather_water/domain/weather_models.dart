class FarmOption {
  const FarmOption(
      {required this.id,
      required this.name,
      required this.district,
      required this.sample});
  final String id, name, district;
  final bool sample;
  factory FarmOption.fromJson(Map<String, dynamic> j) => FarmOption(
      id: j['id'] as String,
      name: j['name'] as String,
      district: j['district'] as String,
      sample: j['is_sample_data'] as bool? ?? false);
}

class CropOption {
  const CropOption(
      {required this.id,
      required this.type,
      required this.stage,
      required this.sample});
  final String id, type, stage;
  final bool sample;
  factory CropOption.fromJson(Map<String, dynamic> j) => CropOption(
      id: j['id'] as String,
      type: j['crop_type'] as String,
      stage: j['growth_stage'] as String? ?? 'vegetative',
      sample: j['is_sample_data'] as bool? ?? false);
}

class ForecastDay {
  const ForecastDay(
      {required this.date,
      required this.high,
      required this.low,
      required this.rain,
      required this.humidity,
      required this.et0,
      required this.wind});
  final DateTime date;
  final double high, low, rain, humidity, et0, wind;
  factory ForecastDay.fromJson(Map<String, dynamic> j) => ForecastDay(
      date: DateTime.parse(j['date'] as String),
      high: _n(j['temp_max_c']),
      low: _n(j['temp_min_c']),
      rain: _n(j['precipitation_mm']),
      humidity: _n(j['humidity_percent']),
      et0: _n(j['et0_mm']),
      wind: _n(j['wind_max_kmh']));
  Map<String, dynamic> toJson() => {
        'date': date.toIso8601String(),
        'temp_max_c': high,
        'temp_min_c': low,
        'precipitation_mm': rain,
        'humidity_percent': humidity,
        'et0_mm': et0,
        'wind_max_kmh': wind
      };
}

class WeatherAlert {
  const WeatherAlert(
      {required this.date,
      required this.type,
      required this.severity,
      required this.evidence});
  final DateTime date;
  final String type, severity, evidence;
  factory WeatherAlert.fromJson(Map<String, dynamic> j) => WeatherAlert(
      date: DateTime.parse(j['date'] as String),
      type: j['type'] as String,
      severity: j['severity'] as String,
      evidence: j['evidence'] as String);
  Map<String, dynamic> toJson() => {
        'date': date.toIso8601String(),
        'type': type,
        'severity': severity,
        'evidence': evidence
      };
}

class WeatherReport {
  const WeatherReport(
      {required this.days,
      required this.alerts,
      this.areaFallback = false,
      this.cached = false});
  final List<ForecastDay> days;
  final List<WeatherAlert> alerts;
  final bool areaFallback;
  final bool cached;
  factory WeatherReport.fromJson(Map<String, dynamic> j) => WeatherReport(
      days: (j['days'] as List)
          .map((e) => ForecastDay.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      areaFallback: j['area_fallback'] as bool? ?? false,
      alerts: (j['alerts'] as List)
          .map(
              (e) => WeatherAlert.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList());
  Map<String, dynamic> toJson() => {
        'area_fallback': areaFallback,
        'days': days.map((e) => e.toJson()).toList(),
        'alerts': alerts.map((e) => e.toJson()).toList()
      };
}

class IrrigationDay {
  const IrrigationDay(
      {required this.date,
      required this.et0,
      required this.rain,
      required this.cropUse,
      required this.mm,
      required this.inches,
      required this.litres});
  final DateTime date;
  final double et0, rain, cropUse, mm, inches, litres;
  factory IrrigationDay.fromJson(Map<String, dynamic> j) => IrrigationDay(
      date: DateTime.parse(j['date'] as String),
      et0: _n(j['et0_mm']),
      rain: _n(j['rainfall_mm']),
      cropUse: _n(j['crop_use_mm']),
      mm: _n(j['irrigation_mm']),
      inches: _n(j['irrigation_inches']),
      litres: _n(j['litres_per_acre']));
  Map<String, dynamic> toJson() => {
        'date': date.toIso8601String(),
        'et0_mm': et0,
        'rainfall_mm': rain,
        'crop_use_mm': cropUse,
        'irrigation_mm': mm,
        'irrigation_inches': inches,
        'litres_per_acre': litres
      };
}

class IrrigationPlan {
  const IrrigationPlan(
      {required this.summary,
      required this.kc,
      required this.days,
      required this.assumptions,
      required this.stage,
      required this.cropType,
      this.cached = false});
  final String summary, stage, cropType;
  final bool cached;
  final double kc;
  final List<IrrigationDay> days;
  final List<String> assumptions;
  factory IrrigationPlan.fromJson(Map<String, dynamic> j,
          {bool cached = false}) =>
      IrrigationPlan(
          cached: cached,
          summary: j['summary'] as String,
          kc: _n(j['kc']),
          stage: j['growth_stage'] as String,
          cropType: j['crop_type'] as String,
          days: (j['days'] as List)
              .map((e) =>
                  IrrigationDay.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList(),
          assumptions: (j['assumptions'] as List).cast<String>());
  Map<String, dynamic> toJson() => {
        'summary': summary,
        'kc': kc,
        'days': days.map((e) => e.toJson()).toList(),
        'assumptions': assumptions,
        'growth_stage': stage,
        'crop_type': cropType
      };
}

double calculateNetIrrigationMm(
        {required double et0Mm,
        required double cropCoefficient,
        required double rainfallMm}) =>
    (et0Mm * cropCoefficient - rainfallMm).clamp(0, double.infinity).toDouble();

String confidenceBandFor(double confidence) => confidence >= 0.75
    ? 'likely'
    : confidence >= 0.50
        ? 'possible'
        : 'uncertain';

double _n(dynamic value) => (value as num?)?.toDouble() ?? 0;
