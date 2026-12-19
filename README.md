# LeafSight 🌱

**Every leaf, understood.**

LeafSight (AgriSense AI) is a Flutter agricultural decision-support app for small and medium farms in Punjab, Pakistan. Its pilot focus is Sahiwal. The Android and web interfaces support English and Urdu, including right-to-left layouts and read-aloud controls.

## Features

- **Crop Doctor** — Photograph or select a leaf image and view an AI-assisted assessment when the service is available.
- **Kisan Assistant** — Ask agricultural questions in English or Urdu.
- **Weather & Water** — View location-based forecasts and irrigation estimates.
- **Mandi Prices** — Compare available market observations and calculate estimated profit.
- **My Farm** — Manage farm and crop records.
- **Expert Panel** — Review cases and provide feedback.
- **Admin Dashboard** — View administrative tools and agricultural records.

Supported crops include wheat, cotton, maize, rice, potato and sugarcane. Market selection includes Sahiwal, Okara, Pakpattan, Multan and Chishtian.

## Technology

| Component | Technology |
|---|---|
| App | Flutter, Dart, Riverpod, GoRouter |
| Localization | easy_localization, English and Urdu |
| Backend | Supabase Postgres, Storage, Auth and Realtime |
| AI | Google Gemini through Supabase Edge Functions |
| Weather | Open-Meteo |
| Market data | PakDataHub integration and CSV import |
| Web hosting target | Firebase Hosting |

## Project layout

```text
lib/                 Flutter application and feature modules
assets/translations/ English and Urdu translations
supabase/            Database migrations and Edge Functions
data/                Local data templates
data_sources/        Source records and collection reports
tools/               Data preparation utilities
test/                Flutter tests
docs/                Setup and verification reports
android/             Android project
web/                 Web entry point
```

## Run locally

Install Flutter with Dart 3 and check your environment.

```powershell
flutter doctor
flutter pub get
```

Use your local Flutter build settings file for the connected backend. The repository's existing commands use `supabase/.env.local.json` for local runs and `supabase/.env.reviewer.json` for reviewer builds. These local files are not distributed with the source.

```powershell
flutter run -d chrome --dart-define-from-file=supabase/.env.local.json
flutter devices
flutter run -d YOUR_DEVICE_ID --dart-define-from-file=supabase/.env.local.json
```

See [the completion and data setup guide](docs/COMPLETION_AND_DATA_SETUP.md) for backend prerequisites and project-specific setup notes.

## Tests and builds

```powershell
flutter analyze
flutter test
flutter build apk --release --dart-define-from-file=supabase/.env.reviewer.json
flutter build web --release --dart-define-from-file=supabase/.env.reviewer.json
```

The APK is generated at `build/app/outputs/flutter-apk/app-release.apk`. The web output is in `build/web/`. Reviewer builds are intended for evaluation.

## Firebase Hosting

This checkout is linked to the Firebase project `leafsight-99503` (LeafSight) through `.firebaserc`. The hosting configuration serves `build/web`.

From the repository root, build the web app and then publish it when ready.

```powershell
flutter pub get
flutter build web --release
firebase use
firebase deploy --only hosting
```

Firebase prints the hosting URL after deployment. The default site address is [leafsight-99503.web.app](https://leafsight-99503.web.app). Building alone does not publish the site.

## Verification status

The 19 December 2026 local check passed Flutter analysis and 10 selected tests. Android and web release builds succeeded. Chrome displayed the welcome, login and registration screens, and the registration language switch changed the layout to RTL. A public Open-Meteo request returned a seven-day Sahiwal-area forecast.

Live AI responses, database persistence, current market prices, expert review and public hosting still require end-to-end verification. Catalog coverage alone does not guarantee a current price for every crop and market. Disease information requires qualified review before authoritative treatment guidance is used.

Read the [local verification report](docs/LOCAL_VERIFICATION_2026-12-19.md) and [data acquisition report](docs/DATA_ACQUISITION_REPORT.md) for details.

## Responsible use

LeafSight provides decision support. AI assessments can be uncertain. Consult a qualified local agricultural expert before making pesticide or treatment decisions.

## Data sources

- [Open-Meteo](https://open-meteo.com/)
- [Punjab Agriculture Department](https://agripunjab.gov.pk/)
- [Punjab Agriculture Marketing Information Service](https://pitb.gov.pk/amis)
- [PakDataHub](https://pakdatahub.com/)
