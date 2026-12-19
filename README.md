# LeafSight

LeafSight is a bilingual (English and Urdu) agricultural decision-support app for small and medium farms in Punjab, Pakistan. The first pilot is centred on Sahiwal. It retains the original AgriSense leaf-and-field logo.

## Phase 1–2 status

- Responsive Flutter Material 3 app shell for Android and Web
- English and Urdu onboarding and language switch, including RTL layout direction
- Supabase email/password sign-in and farmer self-registration; seeded demo sign-in is shown in debug builds only
- Role-aware home screens and router checks
- PostgreSQL schema, row-level policies, private leaf-image bucket and notification Realtime publication
- Bilingual crop disease knowledge base and labelled sample mandi prices and farms
- Crop Doctor on Android and Web with crop selection, camera/gallery, image validation, compression and EXIF stripping
- Private image uploads, signed image URLs, diagnosis history and role-guarded result routes
- Gemini 3.8 Flash vision gate followed by structured diagnosis grounded only in expert-reviewed, non-sample knowledge-base records
- Conservative review-first diagnosis status; model match scores are explicitly uncalibrated until field-photo evaluation is complete
- Realtime analysis stepper progress and animated result confidence gauge, Urdu/English read-aloud and limitations
- Firebase Hosting SPA configuration for the early Web demo

Weather and irrigation, market and profit tools, the bilingual Kisan Assistant, expert review, realtime notifications, admin analytics and user-scoped offline snapshots have implementation code. This is not yet a production-ready release: migrations/functions are not confirmed deployed, disease and mandi seed records are illustrative, recognition is not field-validated, and the latest Android build has not been confirmed after the login UI fix. Follow [the completion and data setup guide](docs/COMPLETION_AND_DATA_SETUP.md) before real-farm use.

## Stack

Flutter / Dart 3, Riverpod, go_router, easy_localization, Supabase Auth/Postgres/Storage/Realtime. The Gemini secret and calls belong in Supabase Edge Functions in the later AI phases. The Flutter app receives only the public Supabase URL and anon key through compile-time defines.

## Architecture

```mermaid
flowchart LR
  User[Farmer / Expert / Admin] --> Flutter[Flutter Android + Web]
  Flutter --> Auth[Supabase Auth]
  Flutter --> DB[(Postgres + RLS)]
  Flutter --> Storage[Private Supabase Storage]
  DB --> Realtime[Supabase Realtime notifications]
  Edge[Supabase Edge Functions] --> DB
  Edge --> Gemini[Gemini API, server-side only]
  Edge --> Weather[Open-Meteo]
```

## Setup

1. Install Flutter stable with Dart 3, Git, and the Supabase CLI. In this repository:

   ```powershell
   flutter pub get
   supabase start
   supabase db reset
   ```

   `supabase db reset` runs both migrations and `supabase/seed.sql` for a local Supabase stack. Start the local Gemini-backed function with the server-only key in an ignored file such as `supabase/functions/.env.local`:

   ```text
   GEMINI_API_KEY=your_gemini_key
   ```

   ```powershell
   supabase functions serve --env-file supabase/functions/.env.local
   ```

2. For a hosted Supabase project, link and apply the migration, then run the seed SQL in the SQL editor:

   ```powershell
   supabase login
   supabase link --project-ref YOUR_PROJECT_REF
   supabase db push
   ```

   For local development only, `supabase db reset` loads fictional sample records. Do not paste `supabase/seed.sql` into the production project's SQL editor: it creates public demo accounts with a shared password and synthetic farm, disease and mandi records.

   Store the Gemini API key as an Edge Function secret, never in Flutter or a committed file:

   ```powershell
   supabase secrets set GEMINI_API_KEY=YOUR_GEMINI_API_KEY
   supabase functions deploy diagnose-crop
   supabase functions deploy weather-forecast
   supabase functions deploy irrigation-plan
   supabase functions deploy request-expert-review
   supabase functions deploy diagnosis-image
   supabase functions deploy kisan-chat
   supabase functions deploy submit-expert-review
   supabase functions deploy admin-report
   ```

3. Run the Flutter app with the public project settings:

   Save your local settings in `supabase/.env.local.json` (this path is ignored by Git):

   ```json
   {
     "SUPABASE_URL": "https://YOUR_PROJECT.supabase.co",
     "SUPABASE_ANON_KEY": "YOUR_PUBLIC_PUBLISHABLE_OR_ANON_KEY"
   }
   ```

   The publishable/anon key is for the client. Never put the database password, service-role/secret key, or Gemini key in this file.

   ```powershell
   flutter run -d chrome --dart-define-from-file=supabase/.env.local.json
   flutter run -d android --dart-define-from-file=supabase/.env.local.json
   ```

   To explore the welcome screen before configuring Supabase, run `flutter run -d chrome` without defines; sign-in correctly explains that the backend must be configured.

4. Build release artifacts and deploy the web app after choosing your Firebase project:

   ```powershell
   Copy-Item .firebaserc.example .firebaserc
   # Edit .firebaserc and replace YOUR_FIREBASE_PROJECT_ID with your AgriSense Firebase project.
   flutter build web --release --dart-define-from-file=supabase/.env.local.json
   flutter build apk --release --dart-define-from-file=supabase/.env.local.json
   firebase deploy --only hosting
   ```

   The web bundle is in `build/web`; the APK is in `build/app/outputs/flutter-apk/app-release.apk`. `firebase.json` serves build/web, applies SPA rewrites and sets no-cache headers for the Flutter entry point and service worker. Set the Firebase project ID in `.firebaserc` locally; that file is ignored. The APK currently uses the Android debug signing configuration for review installs. Configure a private release keystore before Play Store distribution. Never commit signing keys or production secrets.

## Demo accounts

| Role | Email | Password |
| --- | --- | --- |
| Farmer | `farmer@agrisense.demo` | `AgriDemo2026!` (local seed only) |
| Agri-expert | `expert@agrisense.demo` | `AgriDemo2026!` (local seed only) |
| Administrator | `admin@agrisense.demo` | `AgriDemo2026!` (local seed only) |

The login screen exposes one-tap demo accounts only in debug builds. These identities and their shared password are for a local/demo database only. Never create them in production. The demo data is fictional and marked as sample data in relevant views.

## Data and responsible AI

The seed dataset includes 25 bilingual disease records across six Punjab crops, six monthly illustrative price observations for Sahiwal, Okara, Pakpattan and Multan, and two farms near Sahiwal. Sample prices are synthetic examples, not official market quotations. Never use the demo identities or sample data for production decisions.

The image pipeline first gates plant relevance, visible leaf area, and photo quality. A second Gemini 3.8 Flash call receives only crop-matched records explicitly marked verified and non-sample, and returns schema-constrained JSON. Server-side validation drops unsupported disease IDs. The model's numeric match score is not a tested probability; all machine diagnoses remain pending expert review until per-crop field-photo evaluation establishes reliable thresholds. Sample KB rows are excluded from diagnosis and disease advice. Treatment text is retrieved only from verified bilingual records, and prompt/model versions and the weather snapshot are stored with each result. The admin knowledge form requires an HTTPS source link and an explicit verification attestation; sample records cannot be verified.

Recognition quality is not yet validated for production. Before removing review-first behavior or advertising accuracy, evaluate against locally collected field photos independently labelled by qualified crop experts, with a held-out set covering healthy plants, the supported diseases, lookalike symptoms, low-quality photos, and non-leaf images for each crop. Record per-crop precision/recall and abstention results; do not use the model's own scores as accuracy evidence.

The application is a decision-support tool. Results show confidence, visible evidence and limitations. Chemical decisions need confirmation from a local agriculture extension office and the registered product label. AI must not replace a qualified agronomist.

## Phase 3: Weather & Water

- The farmer Weather & Water screen loads a seven-day Open-Meteo forecast in Asia/Karachi time. Forecast results are cached for three hours using a coordinate-prefixed key.
- Heat (40°C), heavy-rain (25 mm/day), frost (0°C) and high-wind (10 km/h) notices show the observed forecast value and threshold. Humid-condition notices are emitted only when weather meets favorable-weather fields in the crop-specific knowledge base; they describe conditions, not confirmed disease.
- Irrigation estimates apply the crop and stage Kc lookup in `supabase/functions/irrigation-plan/index.ts`: ETc = ET0 × Kc; net depth = max(0, ETc − forecast rainfall). The schedule shows millimetres, inches and litres per acre.
- Estimates assume all forecast rain is effective and do not model soil moisture, irrigation efficiency, salinity or pump runtime. Verify field conditions before irrigating. The server-side Gemini summary uses only the computed schedule and has a deterministic fallback.
- Apply migrations and deploy both Edge Functions before using the page. Set `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY` and `GEMINI_API_KEY` as Edge Function secrets; never place service-role or Gemini keys in Flutter.

## Phase 4: Mandi prices and profit planning

- The Market screen compares six months of observed prices by crop and mandi, shows source and observation date, marks illustrative rows as sample data, and displays a simple four-observation moving average as a 30-day estimate. It is not a guaranteed forecast.
- Nearby market distances are straight-line estimates from approximate town coordinates; transport costs are not included. The “best” listed mandi sorts nearby options by the latest available price.
- The profit calculator pre-fills Punjab Agriculture Department 2024–25 crop-report yields (maunds/acre): wheat 33.92, cotton 14.30, autumn maize 67.15, rice 22.48, potato 266 and sugarcane 745. Farmers can edit yield. Seed, fertilizer, pesticide, water, labour and diesel costs are editable planning assumptions. Revenue = acres × yield per acre × selected mandi price; profit = revenue − total costs; break-even = total cost ÷ expected maunds.
- Yield references: [wheat](https://agripunjab.gov.pk/system/files/Final%20Rabi%20Estimates%202024-25.pdf#page=5), [cotton](https://agripunjab.gov.pk/system/files/Final%20Kharif%20Estimates%202024-25_0.pdf#page=5), [autumn maize](https://agripunjab.gov.pk/system/files/Final%20Kharif%20Estimates%202024-25_0.pdf#page=15), [rice](https://agripunjab.gov.pk/system/files/Final%20Kharif%20Estimates%202024-25.pdf#page=10), [potato](https://agripunjab.gov.pk/system/files/Final%20Rabi%20Estimates%202024-25.pdf#page=36) and [sugarcane](https://agripunjab.gov.pk/system/files/Final%20Kharif%20Estimates%202024-25_0.pdf#page=20). These are province-level seasonal references, not a yield guarantee for an individual farm.
- Admin users can add/edit records and import CSV with headers `crop_type,mandi_name,district,price_per_maund_pkr,date,source`. A header template is in `supabase/mandi_prices_template.csv`. Database RLS restricts writes to admins; imported records are marked as non-sample data. The public price table remains readable to signed-in users.

## Security in Phase 1

- Authentication uses Supabase email/password; the client accepts only the public anon key.
- RLS scopes farm, crop, diagnosis, chat, plan and notification records; expert access is limited to pending or assigned cases; role changes and admin-managed data are protected.
- Leaf images use a private bucket with per-user storage paths and a five-minute signed URL issued only after the server checks diagnosis access.
- Gemini and Open-Meteo calls run in Edge Functions with 30-second upstream timeouts and one retry. Gemini credentials are read only from Edge Function secrets.
- diagnose-crop verifies the JWT and farmer role, applies a per-user hourly rate limit, validates the request with Zod, checks image signatures and size, writes prompt/model versions and audits results.
- Audit triggers capture diagnosis, expert review, knowledge-base, market-price and role-change mutations.
- No Gemini API key or model call is included in the Flutter app.

## Phase 5: Bilingual Kisan Assistant

- `/assistant` is available to farmer accounts. It supports Urdu and English replies, understands Roman Urdu, stores conversation history under the signed-in farmer, and offers quick questions, speech-to-text input and read-aloud.
- Replies stream from the `kisan-chat` Supabase Edge Function. The function checks the JWT, farmer role and conversation ownership, limits each farmer to 20 messages per hour, filters prompt-injection attempts, and logs blocked attempts.
- The function supplies only the farmer’s active crops, recent diagnoses, cached forecast alerts and latest crop-specific mandi observations as context. Disease and treatment questions retrieve matching AgriSense knowledge-base records; if no relevant record is found, the assistant declines to guess. It does not prescribe pesticide rates.
- Conversation text and farm context are treated as untrusted data in the Gemini prompt. Gemini credentials remain in Edge Function secrets. Replies display when a disease answer used the knowledge base; message records retain that source flag.
- Apply the new migrations and deploy `kisan-chat` before using hosted chat. Configure `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY` and `GEMINI_API_KEY` as Edge Function secrets. The Flutter app still needs only the public URL and anon key at build time.
- Voice recognition and read-aloud depend on device/browser speech services and installed Urdu language support; those controls may be unavailable on some devices.

## Phase 6: Expert review and notifications

- Expert accounts have a live-workflow queue of pending diagnoses with farmer, crop, district, date and confidence. Search and crop/severity filters narrow the queue.
- Reviewers open the private leaf image in a pinch-to-zoom view, compare the AI evidence with the crop-matched AgriSense knowledge-base record, and confirm or correct the diagnosis with required notes.
- `submit-expert-review` verifies the JWT and expert role, rate-limits submissions and calls a database transaction. The transaction prevents duplicate reviews, updates the diagnosis status and corrected disease when applicable, stores the expert verdict and creates a farmer notification in the farmer’s selected language.
- The notifications inbox receives new rows over Supabase Realtime and lets users mark individual or all notifications as read. RLS scopes notification access to the recipient; expert diagnosis/photo access continues to use the pending-review rules and short-lived signed image URLs.
- Apply the new migration and deploy `submit-expert-review` before using hosted reviews. The notifications table is already in the Realtime publication from the Phase 1 migration.

## Phase 7: Admin dashboard

- Admin overview shows user and diagnosis totals, pending review count, review rate, AI–expert agreement and daily diagnosis counts for a selectable 30/90/365-day window. The diagnosis map clusters aggregated disease markers around rounded farm coordinates; it represents reported diagnoses, not confirmed prevalence.
- Admins can create, edit and delete bilingual disease knowledge-base entries, including weather guidance, severity guide and source reference. Existing admin mandi-price forms and CSV import remain available from the dashboard’s market button.
- User-role management reads profile data and updates roles through RLS-protected writes. Changing a user role is audited; the signed-in admin cannot change their own role from the UI.
- The audit viewer filters by date range and searches actions, actors, entities and metadata. CSV export is available for the current filtered result set and neutralizes formula-like cell values.
- `admin-report` verifies the admin role, rate-limits dashboard/report requests, and generates optional Gemini briefings from aggregated counts only. It does not send farmer names, contact information or exact farm coordinates to Gemini. The map receives grouped and rounded coordinates for visualization.
- Apply `202612100007_admin_report_limits.sql` and deploy `admin-report`. Configure the existing `GEMINI_API_KEY` secret for Gemini summaries; if the model is unavailable, the function returns a deterministic aggregate summary.

## Phase 8: Offline support, responsible AI and hardening

- A Hive cache keeps the signed-in user's recent diagnosis history, last weather forecast and irrigation plans available after a network error. Cache keys include the authenticated user ID; signing out clears that user's private snapshots. Private signed photo URLs and chat content are not cached.
- A connectivity banner reports offline status. Cached forecast and plan data can be stale; confirm current conditions before using estimates.
- The Responsible AI page explains confidence bands, expert review, chemical guidance limits, weather estimates and private image handling in English and Urdu.
- `request-expert-review` is limited to five submissions per user per hour. Apply `202612100008_phase8_expert_review_rate_limit.sql` before deploying the updated function.
- Phase 8 tests cover the server-aligned confidence thresholds, net irrigation depth, profit arithmetic and Responsible AI screen rendering.

## Phase 9: Release polish

- LeafSight launcher icons use the original AgriSense logo from `assets/branding/agrisense_brand.png`. Android and Web launch screens use the bilingual LeafSight wordmark and the forest-green, field-neutral palette.
- The release web bundle and Android APK build with the commands above. These builds receive only the public Supabase URL and anon key through compile-time defines. Gemini and service-role credentials remain server-side Edge Function secrets.
- Before launch, apply pending Supabase migrations, deploy every Edge Function, configure the Firebase project, supply the public Supabase build settings, and replace debug APK signing with a private release keystore for store distribution.

### Final release checklist

- [ ] Re-run `flutter analyze`, `flutter test`, and release builds after the latest UI and data-access changes. Previous README checkmarks are historical and do not verify the current tree.
- [ ] Apply pending migrations and deploy all Supabase Edge Functions to the target project.
- [ ] Rebuild with the project's public Supabase URL and anon key; use a private release keystore for distribution.
- [ ] Set the Firebase project ID and publish the final Web bundle. Firebase CLI and project credentials are required.

## Current limits and next phases

Phases 1–9 include the Flutter shell, crop diagnosis, Weather & Water, mandi/profit planning, grounded Kisan Assistant, expert reviews, realtime notifications, admin dashboard, offline snapshots and local release builds. Hosted deployment requires the project owner’s Supabase URL/anon key and Firebase project ID. Planned scale paths include SMS/IVR for feature phones, an on-device TFLite diagnosis model, and integration with Punjab Agriculture Department data.
