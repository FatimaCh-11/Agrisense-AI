import 'package:hive_flutter/hive_flutter.dart';

/// Private snapshots are namespaced by Supabase user ID.
class LocalCache {
  LocalCache._();
  static final instance = LocalCache._();
  static const _boxName = 'agrisense_offline_v1';
  Box<dynamic>? _box;

  Future<void> initialize() async {
    await Hive.initFlutter();
    _box = await Hive.openBox<dynamic>(_boxName);
  }

  String _key(String userId, String feature, String id) =>
      '$userId:$feature:$id';

  List<Map<String, dynamic>>? getRows(
      String userId, String feature, String id) {
    final value = _box?.get(_key(userId, feature, id));
    if (value is! List) return null;
    return value
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  Future<void> putRows(String userId, String feature, String id,
      List<Map<String, dynamic>> rows) async {
    await _box?.put(_key(userId, feature, id), rows);
  }

  Map<String, dynamic>? getMap(String userId, String feature, String id) {
    final value = _box?.get(_key(userId, feature, id));
    return value is Map ? Map<String, dynamic>.from(value) : null;
  }

  Future<void> putMap(String userId, String feature, String id,
      Map<String, dynamic> value) async {
    await _box?.put(_key(userId, feature, id), value);
  }

  Future<void> clearUser(String userId) async {
    final box = _box;
    if (box == null) return;
    final keys = box.keys
        .whereType<String>()
        .where((key) => key.startsWith('$userId:'))
        .toList();
    await box.deleteAll(keys);
  }
}
