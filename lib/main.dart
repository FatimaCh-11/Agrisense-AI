import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/app.dart';
import 'core/config/app_config.dart';
import 'core/data/auth_repository.dart';
import 'core/offline/local_cache.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await EasyLocalization.ensureInitialized();
  await LocalCache.instance.initialize();

  await AppConfig.load();
  final url = AppConfig.supabaseUrl;
  final anonKey = AppConfig.supabaseAnonKey;
  if (AppConfig.supabaseConfigured) {
    await Supabase.initialize(url: url, publishableKey: anonKey);
  }

  runApp(
    EasyLocalization(
      supportedLocales: const [Locale('en'), Locale('ur')],
      path: 'assets/translations',
      fallbackLocale: const Locale('en'),
      startLocale: const Locale('en'),
      useFallbackTranslations: true,
      child: ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            AuthRepository(isConfigured: AppConfig.supabaseConfigured),
          ),
        ],
        child: const AgriSenseApp(),
      ),
    ),
  );
}
