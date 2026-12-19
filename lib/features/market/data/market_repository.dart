import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/market_models.dart';
import '../domain/market_locations.dart';

final marketRepositoryProvider =
    Provider((ref) => MarketRepository(Supabase.instance.client));
final marketFarmLocationsProvider =
    FutureProvider((ref) => ref.watch(marketRepositoryProvider).farms());

class MarketRepository {
  MarketRepository(this.client);
  final SupabaseClient client;

  Future<List<MarketPrice>> prices(String crop) async {
    final rows = await client
        .from('mandi_prices')
        .select()
        .eq('crop_type', crop)
        .order('date');
    final stored = rows.map((e) => MarketPrice.fromJson(e)).toList();
    try {
      final response = await client.functions
          .invoke('pakdatahub-prices', body: {'crop': crop});
      final data = response.data as Map;
      final live = (data['rows'] as List)
          .map((e) => MarketPrice.fromJson(Map<String, dynamic>.from(e as Map)))
          .where((p) => !stored.any((s) =>
              s.mandi == p.mandi && s.date == p.date && !s.sample));
      return [...stored, ...live]..sort((a, b) => a.date.compareTo(b.date));
    } catch (_) {
      if (stored.isEmpty) rethrow;
      return stored;
    }
  }

  Future<List<FarmLocation>> farms() async {
    final rows = await client
        .from('farms')
        .select('name,district,latitude,longitude')
        .order('name');
    return rows.map((e) => FarmLocation.fromJson(e)).toList();
  }

  Future<void> savePrice(
      {String? id,
      required String crop,
      required String mandi,
      required String district,
      required double price,
      required DateTime date,
      required String source}) async {
    final payload = {
      'crop_type': crop,
      'mandi_name': canonicalMandiName(mandi),
      'district': canonicalMandiDistrict(mandi, district),
      'price_per_maund_pkr': price,
      'date': date.toIso8601String().substring(0, 10),
      'source': source.trim(),
      'is_sample_data': false
    };
    if (id == null) {
      await client
          .from('mandi_prices')
          .upsert(payload, onConflict: 'crop_type,mandi_name,date,source');
    } else {
      await client.from('mandi_prices').update(payload).eq('id', id);
    }
  }
}
