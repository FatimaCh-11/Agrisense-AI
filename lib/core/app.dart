import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router/app_router.dart';
import 'theme/app_theme.dart';
import 'offline/connectivity_banner.dart';
import 'widgets/leafsight_app_backdrop.dart';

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
        builder: (context, child) {
          final media = MediaQuery.of(context);
          final systemScale = media.textScaler.scale(1.0);
          return MediaQuery(
            data: media.copyWith(
              textScaler: TextScaler.linear(systemScale * 1.12),
            ),
            child: LeafSightAppBackdrop(
              child:
                  ConnectivityBanner(child: child ?? const SizedBox.shrink()),
            ),
          );
        },
      );
}
