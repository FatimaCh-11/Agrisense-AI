import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/admin_models.dart';

final adminRepositoryProvider =
    Provider((ref) => AdminRepository(Supabase.instance.client));

class AdminRepository {
  AdminRepository(this._client);
  final SupabaseClient _client;

  Future<AdminDashboardData> report({
    required DateTime from,
    required DateTime to,
    required String language,
    bool generateAiReport = false,
  }) async {
    final response = await _client.functions.invoke('admin-report', body: {
      'from': _date(from),
      'to': _date(to),
      'timezone_offset_minutes': DateTime.now().timeZoneOffset.inMinutes,
      'language': language,
      'generate_ai_report': generateAiReport,
    });
    if (response.data is! Map) {
      throw Exception('The report response was unreadable.');
    }
    return AdminDashboardData.fromJson(
        Map<String, dynamic>.from(response.data as Map));
  }

  Future<List<AdminUser>> users() async {
    final rows = await _client
        .from('profiles')
        .select(
            'id,full_name,phone,role,district,preferred_language,created_at')
        .order('created_at', ascending: false)
        .limit(1000);
    return rows
        .map((row) => AdminUser.fromJson(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }

  Future<void> setUserRole(String userId, String role) async {
    if (!const ['farmer', 'expert', 'admin'].contains(role)) {
      throw ArgumentError.value(role, 'role');
    }
    if (_client.auth.currentUser?.id == userId) {
      throw StateError('Administrators cannot change their own role.');
    }
    await _client.from('profiles').update({'role': role}).eq('id', userId);
  }

  Future<List<AdminDisease>> diseases() async {
    final rows = await _client
        .from('diseases_kb')
        .select(
            'id,crop_type,name_en,name_ur,symptoms,causes,organic_treatment,chemical_treatment,prevention,favorable_weather,severity_guide,source_reference,is_sample_data,is_verified')
        .order('crop_type')
        .order('name_en')
        .limit(1000);
    return rows
        .map((row) => AdminDisease.fromJson(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }

  Future<void> saveDisease(
      {String? id, required Map<String, dynamic> values}) async {
    final verified = values['is_verified'] == true;
    values = {
      ...values,
      'verified_by': verified ? _client.auth.currentUser?.id : null,
      'verified_at': verified ? DateTime.now().toUtc().toIso8601String() : null,
    };
    if (id == null) {
      await _client.from('diseases_kb').insert(values);
    } else {
      await _client.from('diseases_kb').update(values).eq('id', id);
    }
  }

  Future<void> deleteDisease(String id) async {
    await _client.from('diseases_kb').delete().eq('id', id);
  }

  Future<List<AdminAuditEntry>> auditLogs({
    required DateTime from,
    required DateTime to,
  }) async {
    final entries = <Map<String, dynamic>>[];
    const pageSize = 1000;
    for (var offset = 0;; offset += pageSize) {
      final rows = await _client
          .from('audit_logs')
          .select('id,actor_id,action,entity,entity_id,metadata,created_at')
          .gte('created_at', from.toUtc().toIso8601String())
          .lt('created_at',
              to.add(const Duration(days: 1)).toUtc().toIso8601String())
          .order('created_at', ascending: false)
          .order('id', ascending: false)
          .range(offset, offset + pageSize - 1);
      entries.addAll(rows.map((row) => Map<String, dynamic>.from(row)));
      if (rows.length < pageSize) break;
    }
    final actorIds = entries
        .map((row) => row['actor_id'] as String?)
        .whereType<String>()
        .toSet()
        .toList();
    final profiles = <Map<String, dynamic>>[];
    for (var offset = 0; offset < actorIds.length; offset += 200) {
      final end =
          (offset + 200 < actorIds.length) ? offset + 200 : actorIds.length;
      final rows = await _client
          .from('profiles')
          .select('id,full_name')
          .inFilter('id', actorIds.sublist(offset, end));
      profiles.addAll(rows.map((row) => Map<String, dynamic>.from(row)));
    }
    final names = {
      for (final row in profiles)
        row['id'] as String: row['full_name'] as String? ?? ''
    };
    return entries
        .map((row) => AdminAuditEntry.fromJson({
              ...row,
              'actor_name': names[row['actor_id']],
            }))
        .toList(growable: false);
  }

  String _date(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
