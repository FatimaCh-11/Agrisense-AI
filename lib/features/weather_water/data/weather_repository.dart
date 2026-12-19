import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/weather_models.dart';
import 'area_forecast.dart';
import '../../../core/offline/local_cache.dart';

final weatherRepositoryProvider =
    Provider((ref) => WeatherRepository(Supabase.instance.client));
final farmOptionsProvider =
    FutureProvider((ref) => ref.watch(weatherRepositoryProvider).farms());

class WeatherRepository {
  WeatherRepository(this.client);
  final SupabaseClient client;

  Future<List<FarmOption>> farms() async {
    final userId = client.auth.currentUser?.id;
    try {
      final rows = await client
          .from('farms')
          .select('id,name,district,is_sample_data')
          .eq('is_sample_data', false)
          .order('name');
      if (userId != null) {
        try {
          await LocalCache.instance.putRows(userId, 'farms', 'list',
              rows.map((e) => Map<String, dynamic>.from(e)).toList());
        } catch (_) {}
      }
      return rows.map((e) => FarmOption.fromJson(e)).toList();
    } catch (_) {
      final cached = userId == null
          ? null
          : LocalCache.instance.getRows(userId, 'farms', 'list');
      if (cached != null) {
        return cached
            .where((row) => row['is_sample_data'] != true)
            .map(FarmOption.fromJson)
            .toList();
      }
      rethrow;
    }
  }

  Future<List<CropOption>> crops(String farmId) async {
    final userId = client.auth.currentUser?.id;
    try {
      final rows = await client
          .from('crops_with_current_stage')
          .select('id,crop_type,growth_stage,is_sample_data')
          .eq('farm_id', farmId)
          .eq('is_sample_data', false)
          .eq('status', 'active')
          .order('created_at');
      if (userId != null) {
        try {
          await LocalCache.instance.putRows(userId, 'crops', farmId,
              rows.map((e) => Map<String, dynamic>.from(e)).toList());
        } catch (_) {}
      }
      return rows.map((e) => CropOption.fromJson(e)).toList();
    } catch (_) {
      final cached = userId == null
          ? null
          : LocalCache.instance.getRows(userId, 'crops', farmId);
      if (cached != null) {
        return cached
            .where((row) => row['is_sample_data'] != true)
            .map(CropOption.fromJson)
            .toList();
      }
      rethrow;
    }
  }

  Future<WeatherReport> forecast(String farmId) async {
    final userId = client.auth.currentUser?.id;
    try {
      final response = await client.functions
          .invoke('weather-forecast', body: {'farm_id': farmId});
      if (response.status != 200) {
        throw Exception(
            (response.data as Map?)?['error'] ?? 'weather_water.load_error');
      }
      final report = WeatherReport.fromJson(
          Map<String, dynamic>.from(response.data as Map));
      if (userId != null) {
        try {
          await LocalCache.instance
              .putMap(userId, 'weather', farmId, report.toJson());
        } catch (_) {}
      }
      return report;
    } catch (error) {
      // Keep farm-specific service responses authoritative.
      final unavailable = (error is FunctionException &&
              (error.status == 404 || error.status >= 500)) ||
          error is http.ClientException ||
          error is TimeoutException;
      if (unavailable) {
        try {
          final farm = await client
              .from('farms')
              .select('latitude,longitude')
              .eq('id', farmId)
              .eq('is_sample_data', false)
              .single();
          final lat = (farm['latitude'] as num).toDouble();
          final lon = (farm['longitude'] as num).toDouble();
          final report = await AreaForecast().load(lat, lon);
          if (userId != null) {
            try {
              await LocalCache.instance
                  .putMap(userId, 'weather', farmId, report.toJson());
            } catch (_) {}
          }
          return report;
        } catch (_) {
          // Continue to the existing cached forecast if the provider fails.
        }
      }
      final cached = !unavailable || userId == null
          ? null
          : LocalCache.instance.getMap(userId, 'weather', farmId);
      if (cached != null) {
        final report = WeatherReport.fromJson(cached);
        return WeatherReport(
            days: report.days,
            alerts: report.alerts,
            areaFallback: report.areaFallback,
            cached: true);
      }
      rethrow;
    }
  }

  Future<IrrigationPlan> plan(
      String farmId, String cropId, String language) async {
    final userId = client.auth.currentUser?.id;
    final cacheId = '$farmId:$cropId:$language';
    try {
      final response = await client.functions.invoke('irrigation-plan',
          body: {'farm_id': farmId, 'crop_id': cropId, 'language': language});
      if (response.status != 200) {
        throw Exception((response.data as Map?)?['error'] ??
            'Could not create the estimate.');
      }
      final plan = IrrigationPlan.fromJson(
          Map<String, dynamic>.from(response.data as Map));
      if (userId != null) {
        try {
          await LocalCache.instance
              .putMap(userId, 'plans', cacheId, plan.toJson());
        } catch (_) {}
      }
      return plan;
    } catch (_) {
      final cached = userId == null
          ? null
          : LocalCache.instance.getMap(userId, 'plans', cacheId);
      if (cached != null) return IrrigationPlan.fromJson(cached, cached: true);
      rethrow;
    }
  }
}
