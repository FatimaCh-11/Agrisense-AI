import 'package:agrisense_ai/core/widgets/app_bar_locale_actions.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('screen controls sit below the title and switch language',
      (tester) async {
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
          home: const Scaffold(
            appBar: ScreenAppBar(
              title: Text('LeafSight'),
              actions: [AppBarLocaleActions(speechText: 'LeafSight')],
            ),
            body: Text('Current page content'),
          ),
        )),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('EN')).dy,
        greaterThan(tester.getBottomLeft(find.text('LeafSight')).dy));
    await tester.tap(find.text('EN'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('اردو').last);
    await tester.pumpAndSettle();
    expect(find.text('اردو'), findsOneWidget);
    expect(find.text('Current page content'), findsOneWidget);
  });
}
