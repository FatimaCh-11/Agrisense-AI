import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router/app_router.dart';
import 'theme/app_theme.dart';
import 'offline/connectivity_banner.dart';

class AgriSenseApp extends ConsumerWidget {
  const AgriSenseApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
        title: 'LeafSight',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(urdu: context.locale.languageCode == 'ur'),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.light,
        locale: context.locale,
        supportedLocales: context.supportedLocales,
        localizationsDelegates: context.localizationDelegates,
        routerConfig: ref.watch(routerProvider),
        builder: (context, child) =>
            ConnectivityBanner(child: child ?? const SizedBox.shrink()),
      );
}
