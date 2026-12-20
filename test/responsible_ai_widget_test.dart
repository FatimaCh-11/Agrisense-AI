import 'package:agrisense_ai/features/responsible_ai/presentation/responsible_ai_screen.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('shows the Responsible AI guidance', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    await tester.pumpWidget(ProviderScope(
      child: EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('ur')],
        path: 'assets/translations',
        startLocale: const Locale('en'),
        child: Builder(builder: (context) => MaterialApp(
          locale: context.locale,
          supportedLocales: context.supportedLocales,
          localizationsDelegates: context.localizationDelegates,
          home: const ResponsibleAiScreen(),
        )),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Responsible AI'), findsOneWidget);
    expect(find.text('Chemical safety'), findsOneWidget);
    expect(find.textContaining('registered product label'), findsOneWidget);
  });
}
