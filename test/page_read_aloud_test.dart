import 'package:agrisense_ai/core/tts/read_aloud_view_model.dart';
import 'package:agrisense_ai/core/tts/tts_service.dart';
import 'package:agrisense_ai/core/widgets/app_bar_locale_actions.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeTtsService implements TtsService {
  final List<(String text, String language)> spoken = [];
  int stopCalls = 0;
  TtsStartResult nextResult = TtsStartResult.started;
  VoidCallback? lastOnFinished;

  @override
  Future<TtsStartResult> speak({
    required String text,
    required String languageCode,
    required VoidCallback onFinished,
  }) async {
    if (nextResult != TtsStartResult.started) return nextResult;
    spoken.add((text, languageCode));
    lastOnFinished = onFinished;
    return TtsStartResult.started;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    lastOnFinished = null;
  }
}

void main() {
  test('selectBestVoice prioritizes ur-PK over other Urdu variants', () {
    final selected = selectBestVoice([
      {'name': 'Urdu India', 'locale': 'ur_IN'},
      {'name': 'Microsoft Uzma Online (Natural)', 'locale': 'ur-PK'},
      {'name': 'English US', 'locale': 'en-US'},
    ], 'ur');
    expect(selected?['locale'], 'ur-PK');
    expect(selected?['name'], contains('Uzma'));
    expect(selectBestVoice([{'name': 'English US', 'locale': 'en-US'}], 'ur'),
        isNull);
  });

  test('chunkTextForSpeech splits English and Urdu along sentence boundaries',
      () {
    final enChunks = chunkTextForSpeech(
      'First sentence here. Second sentence here. Third sentence here.',
      maxLength: 35,
    );
    expect(enChunks.length, greaterThan(1));
    expect(enChunks.every((c) => c.length <= 35), isTrue);

    final urChunks = chunkTextForSpeech(
      'یہ پہلا جملہ ہے۔ یہ دوسرا جملہ ہے۔ یہ تیسرا جملہ ہے۔',
      maxLength: 25,
    );
    expect(urChunks.length, greaterThan(1));
  });

  testWidgets('speaks the page summary directly and stops on completion',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    final fakeTts = _FakeTtsService();

    await tester.pumpWidget(ProviderScope(
      overrides: [ttsServiceProvider.overrideWithValue(fakeTts)],
      child: EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('ur')],
        path: 'assets/translations',
        startLocale: const Locale('en'),
        child: Builder(
          builder: (context) => MaterialApp(
            locale: context.locale,
            supportedLocales: context.supportedLocales,
            localizationsDelegates: context.localizationDelegates,
            home: const Scaffold(
              appBar: ScreenAppBar(
                title: Text('Market'),
                actions: [
                  AppBarLocaleActions(
                    speechText: 'Mandi Prices summary.',
                  ),
                ],
              ),
              body: Text('Raw chart metric 4200 PKR © OpenStreetMap'),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Listen to this screen'));
    await tester.pumpAndSettle();

    expect(fakeTts.spoken, [('Mandi Prices summary.', 'en')]);
    expect(find.text('Stop listening'), findsOneWidget);

    fakeTts.lastOnFinished?.call();
    await tester.pumpAndSettle();
    expect(find.text('Listen to this screen'), findsOneWidget);
  });

  testWidgets('shows helpful message when no Urdu voice is installed',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    final fakeTts = _FakeTtsService()
      ..nextResult = TtsStartResult.urduVoiceUnavailable;

    await tester.pumpWidget(ProviderScope(
      overrides: [ttsServiceProvider.overrideWithValue(fakeTts)],
      child: EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('ur')],
        path: 'assets/translations',
        startLocale: const Locale('ur'),
        child: Builder(
          builder: (context) => MaterialApp(
            locale: context.locale,
            supportedLocales: context.supportedLocales,
            localizationsDelegates: context.localizationDelegates,
            home: const Scaffold(
              appBar: ScreenAppBar(
                title: Text('منڈی'),
                actions: [
                  AppBarLocaleActions(speechText: 'منڈی کے نرخ کا خلاصہ۔'),
                ],
              ),
              body: Text('محتوا'),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('یہ صفحہ سنیں'));
    await tester.pumpAndSettle();

    expect(find.text('یہ صفحہ سنیں'), findsOneWidget);
    expect(find.textContaining('اردو کی آواز نصب نہیں'), findsOneWidget);
  });
}
