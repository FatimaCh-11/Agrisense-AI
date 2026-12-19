import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final farmRepositoryProvider =
    Provider((ref) => FarmRepository(Supabase.instance.client));
final myFarmsProvider = FutureProvider.autoDispose((ref) {
  return ref.watch(farmRepositoryProvider).myFarms();
});

class FarmRepository {
  FarmRepository(this._client);
  final SupabaseClient _client;

  Future<List<Map<String, dynamic>>> myFarms() async {
    final rows = await _client
        .from('farms')
        .select('id,name,district,tehsil,latitude,longitude,area_acres,soil_type')
        .eq('is_sample_data', false)
        .order('name');
    final farms = rows.map((row) => Map<String, dynamic>.from(row)).toList();
    if (farms.isEmpty) return farms;
    final farmIds = farms.map((farm) => farm['id'] as String).toList();
    final cropRows = await _client
        .from('crops_with_current_stage')
        .select('id,farm_id,crop_type,variety,sowing_date,growth_stage,status,is_sample_data')
        .inFilter('farm_id', farmIds);
    final cropsByFarm = <String, List<Map<String, dynamic>>>{};
    for (final row in cropRows) {
      final crop = Map<String, dynamic>.from(row);
      (cropsByFarm[crop['farm_id'] as String] ??= []).add(crop);
    }
    for (final farm in farms) {
      farm['crops'] = cropsByFarm[farm['id']] ?? <Map<String, dynamic>>[];
    }
    return farms;
  }

  Future<void> createFarm(Map<String, dynamic> values) async {
    final ownerId = _client.auth.currentUser?.id;
    if (ownerId == null) throw StateError('Sign in to add a farm.');
    await _client.from('farms').insert({
      ...values,
      'owner_id': ownerId,
      'is_sample_data': false,
    });
  }

  Future<void> addCrop(String farmId, Map<String, dynamic> values) async {
    await _client.from('crops').insert({
      ...values,
      'farm_id': farmId,
      'is_sample_data': false,
    });
  }

  Future<void> updateCropStage(String cropId, String stage) async {
    await _client
        .from('crops')
        .update({'growth_stage': stage})
        .eq('id', cropId);
  }

  Future<void> deleteFarm(String farmId) async {
    await _client.from('farms').delete().eq('id', farmId);
  }
}
