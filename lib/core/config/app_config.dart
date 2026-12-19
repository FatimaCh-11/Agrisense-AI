import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

abstract final class AppConfig {
  static const _definedUrl = String.fromEnvironment('SUPABASE_URL');
  static const _publishableKey =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  static const _anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const _definedKey =
      _publishableKey != '' ? _publishableKey : _anonKey;
  static String _url = '';
  static String _key = '';

  static String get supabaseUrl => _url;
  static String get supabaseAnonKey => _key;

  static Future<void> load() async {
    if (_definedUrl.isNotEmpty || _definedKey.isNotEmpty) {
      _url = _definedUrl.trim();
      _key = _definedKey.trim();
      return;
    }
    try {
      final text = await rootBundle.loadString('assets/config/supabase.json');
      final data = jsonDecode(text.trim()) as Map<String, dynamic>;
      _url = (data['SUPABASE_URL'] as String? ?? '').trim();
      _key = (data['SUPABASE_PUBLISHABLE_KEY'] as String? ??
              data['SUPABASE_ANON_KEY'] as String? ??
              '')
          .trim();
    } on FormatException {
      _url = '';
      _key = '';
    } on FlutterError {
      _url = '';
      _key = '';
    } on TypeError {
      _url = '';
      _key = '';
    }
  }
  static bool get supabaseConfigured =>
      isValidSupabaseUrl(supabaseUrl) && supabaseAnonKey.trim().isNotEmpty;

  static bool isValidSupabaseUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    return uri != null &&
        uri.hasAuthority &&
        (uri.scheme == 'https' ||
            (uri.scheme == 'http' &&
                (uri.host == 'localhost' || uri.host == '127.0.0.1')));
  }

  static const demoMode = bool.fromEnvironment('AGRI_DEMO_MODE');

  static String get demoPassword {
    const configured = String.fromEnvironment('AGRI_DEMO_PASSWORD');
    if (configured.isNotEmpty) return configured;
    return kDebugMode ? 'AgriDemo2026!' : '';
  }
}
