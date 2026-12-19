import 'dart:io';

import 'package:agrisense_ai/features/crop_doctor/domain/diagnosis_models.dart';
import 'package:agrisense_ai/features/crop_doctor/presentation/diagnosis_result_screen.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('displays an uncertain photo assessment and review action',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    final result = DiagnosisResult.fromJson({
      'id': 'test',
      'crop_type': 'wheat',
      'confidence': 0.2,
      'status': 'ai_only',
      'ai_result': {
        'confidence_band': 'uncertain',
        'predictions': [
          {
            'disease_id': 'uncertain',
            'disease_name': 'Uncertain / other',
            'confidence': 0.2,
            'visible_evidence': ['Visible yellowing'],
          }
        ],
        'reasoning_summary': 'The image is inconclusive.',
        'limitations': ['Photo assessment only.'],
      },
    });
    await tester.pumpWidget(ProviderScope(
      child: EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('ur')],
        path: 'assets/translations',
        startLocale: const Locale('en'),
        child: Builder(
            builder: (context) => MaterialApp(
                  locale: context.locale,
                  supportedLocales: context.supportedLocales,
                  localizationsDelegates: context.localizationDelegates,
                  home: DiagnosisResultScreen(
                    result: result,
                    imageBytes:
                        File('test/fixtures/wheat_leaf.jpg').readAsBytesSync(),
                  ),
                )),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Uncertain / other'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Visible yellowing'), 350,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Visible yellowing'), findsOneWidget);
    expect(find.text('The image is inconclusive.'), findsOneWidget);
  });
}
