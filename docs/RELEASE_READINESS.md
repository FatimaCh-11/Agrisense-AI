# LeafSight release readiness

## Findings and changes

- The configured Gemini model IDs `gemini-3.8-flash` and `gemini-3.5-flash-lite` appear in [Google's model catalog](https://ai.google.dev/gemini-api/docs/models). This does not establish access for this project's key.
- The local Kisan Assistant function previously returned a generic knowledge fallback when Gemini failed. It now returns an unavailable response and reports an empty stream. The Flutter chat screen now displays the service's error message.
- An Android release compile failed because the generated registration referenced the native splash plugin. `pubspec.yaml` now lists it as a direct dependency. The release build was retried successfully.
- The affected files are `supabase/functions/kisan-chat/index.ts`, `lib/features/assistant/data/chat_repository.dart`, `lib/features/assistant/presentation/kisan_assistant_screen.dart`, and `pubspec.yaml`. `pubspec.lock` was updated by Flutter.

## Verification

The existing `test/phase8_calculations_test.dart` passed all three tests for confidence thresholds, irrigation arithmetic and profit arithmetic. A direct public Open-Meteo request for Sahiwal returned three forecast days with temperature, rainfall and evapotranspiration fields. This did not exercise the app's deployed weather function. Flutter release builds were run for Android and Web. The build artifacts use the reviewer settings in `supabase/.env.reviewer.json`.

Live Gemini requests, photo diagnosis, registration, database writes, weather retrieval through the app, mandi data and the complete app flow were not verified during this work. The local Edge Function change has not been deployed. No production data was changed. Security policy and access control review were not performed.

## Build locally

```powershell
flutter pub get
flutter test test/phase8_calculations_test.dart
flutter build apk --release --dart-define-from-file=supabase/.env.reviewer.json
flutter build web --release --dart-define-from-file=supabase/.env.reviewer.json
```

The APK is in `build/app/outputs/flutter-apk/app-release.apk`. The web bundle is in `build/web`.

## Release steps

1. For public release, prepare a production build settings file with the intended public Supabase URL and publishable key. Omit reviewer mode and demo credentials. Use that file in place of the reviewer settings in the build commands.
2. Review the local Edge Function changes and verify the full AI flow in an authorized nonproduction environment. Obtain approval before deploying changes or modifying production data.
3. For Firebase Hosting, select the intended Firebase project with `firebase use <project-id>`. The existing `firebase.json` points to `build/web`. After approval, run `firebase deploy --only hosting` and open the URL printed by the CLI. See the [Flutter deployment guide](https://docs.flutter.dev/deployment/web) and [Firebase Hosting guide](https://firebase.google.com/docs/hosting/quickstart).
4. For Android distribution, configure your release signing identity and build an App Bundle using `flutter build appbundle --release --dart-define-from-file=<settings-json>`. The current Gradle configuration uses the debug signing identity. See the [Android release guide](https://docs.flutter.dev/deployment/android).
