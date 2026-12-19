# Completion status and setup plan

## What the original brief asks for

The target is a bilingual English/Urdu Flutter Android + Web decision-support app for Punjab farmers, with farmer/expert/admin roles; Supabase Auth, Postgres, Storage, RLS and Realtime; Gemini only in Edge Functions; Open-Meteo weather; disease photo triage, irrigation, market prices/profit planning, Kisan Assistant, expert review, admin tools, offline support, responsible-AI notices, Firebase Hosting, and a release APK. The original brief explicitly requires real source-reviewed disease references, true data provenance, locally validated recognition, and a working deployed system. Having screens and code for these modules does not complete those operational requirements.

## Status against the brief

| Area | In the repository | Still required before calling it complete |
|---|---|---|
| Flutter Android/Web UI, navigation and roles | Implemented screens and role-aware routing; Android debug APK built, installed and launched on the connected phone on 18 Dec 2026 | After applying the grants migration, Chrome rendered the admin area and the earlier profile/notification 403s no longer appeared in the fresh startup console. The admin report panel still says it could not load its report; Supabase's function overview showed zero invocations and no errors, so capture the client exception and inspect the request path. Inspect every flow on phone/browser, including Urdu RTL. Android startup logs showed frame skips; that phone run was not visually inspected. |
| English/Urdu and voice | Localization, RTL, language/listen actions, speech input/read-aloud are wired | Human review of every translation and real device testing. Speech recognition/TTS availability depends on the device/browser voice service and installed Urdu voice. Some disease explanation fields are only stored once, so they cannot yet be reliably served in both languages. |
| Auth, signup, farms | Email/password sign-in and farmer signup; My Farm CRUD; database migrations deployed | Confirm email/password reset and signup redirect settings, then test signup/profile/farm creation with a real pilot farmer. App roles must be granted by a trusted admin; self-signup must never create expert/admin. |
| Crop Doctor | Private image upload, image gate, verified-KB candidate selection, result/history and expert referral function deployed; crop-type fallback now appears if saved-crop loading fails | The grant migration is applied, but the crop selector and diagnosis flow still need a post-migration check. The current seed KB is all sample data and excluded from diagnosis. With zero reviewed non-sample KB entries the function correctly refuses diagnosis. Collect expert-approved entries and field photos, then measure accuracy per crop; AI confidence is not calibrated. |
| Weather/irrigation | Open-Meteo and irrigation functions deployed; 7-day view, Kc calculations and cached summaries in source | Test representative farm coordinates, units, crop stages, bad network and forecast failures. Values are estimates; validate agronomic assumptions locally. |
| Mandi/profit | Market charts, calculator and admin CSV import | Current price seed is synthetic. No confirmed official public AMIS API is configured. Obtain an authorized feed or maintain sourced CSV imports with date, mandi, unit and source. |
| Kisan Assistant | Chat Edge Function deployed; KB retrieval, Urdu/English prompt, voice controls and rate limit in source | Test with reviewed KB. Confirm abstention without local references, Urdu/Roman Urdu quality, and no invented spray doses. |
| Expert review/notifications | Queue, image review, verdict submission and realtime notification functions deployed | Create real expert accounts securely; confirm authorization and end-to-end review/notification on deployed Supabase. |
| Admin | Admin app profile created; disease KB, mandi import, audit and aggregate report code; report function deployed | Have an agronomist validate/author content. No production admin/demo seed should be used. |
| Offline/responsible AI | User-scoped snapshots, connectivity notice and responsible-AI page | Test airplane mode, stale-data labels, logout, another user login and storage boundaries. |
| Security/data quality | Migrations applied remotely; RLS, private image storage and server-side Gemini secret configured; eight functions deployed | Review RLS policies and account access in a farmer/admin pilot; configure backups, retention/consent and production email settings. |
| Release | Firebase config/build instructions exist; Android debug build and device install succeeded | Firebase project ID/login, signed release build/keystore, visual UI inspection and end-to-end smoke test are not confirmed. |

## The right database and data architecture

Use the hosted Supabase Postgres database as the app's source of truth. The Flutter app reads and writes only the signed-in user's permitted data through Supabase Auth + RLS. Put scheduled imports, external API calls, credentials and privileged writes in server-side Edge Functions or a trusted import script. Do not package disease or market databases into the app binary as the live source: app releases become stale, users cannot see updates, and access control/audit become harder.

Use versioned SQL migrations for schema and policy changes. Use CSV for a small, reviewed initial batch, then an authenticated admin importer or server-side scheduled importer for repeat updates. Supabase's dashboard CSV import is suitable for small/manual loads; larger/recurring jobs should use controlled bulk import/API with validation and a backup. Preserve the original source name/URL, observation or publication date, import time, license/permission, language, units, geographic scope and reviewer. Validate rows in a staging file/table, deduplicate, then upsert. Keep synthetic/demo rows marked `is_sample_data=true`; never present them as live.

### Disease and treatment knowledge

1. Start with official Punjab Agriculture Department advisories and Plant Pathology Research Institute (PPRI) resources. The Department publishes current crop advisories and pest alerts ([crop advisories](https://agripunjab.punjab.gov.pk/crop_advisory), [pest alerts](https://agripunjab.punjab.gov.pk/pw_alerts)). Those are source documents, not automatically a reusable structured database or blanket permission to republish.
2. A qualified agronomist/plant pathologist converts each relevant source into one disease record per crop and validates symptoms, differential diagnoses, prevention and safe local advice. Include English and Urdu text, source title and exact URL, date accessed, source/license/permission, reviewer name/id and review date. Chemical recommendations must follow current local registration and label; omit rates unless a qualified local authority approves them.
3. Keep new records unverified and not visible to AI diagnosis until the expert checks them. The current app gate requires `is_verified=true`, `is_sample_data=false`, `verified_by`, and `verified_at`. Seed rows are all samples, so they are intentionally excluded from production diagnosis.
4. Keep disease knowledge separate from image training/evaluation datasets. For images, record consent, crop/variety, district/date/growth stage, confirmed label and reviewer; remove identifying EXIF; license-check each public dataset. Split by farm/collection session into train/validation/held-out data to avoid near-duplicate leakage. A model-generated label is not ground truth.
5. The present schema has English/Urdu disease names, but descriptive/treatment fields are single text fields. The admin form and function need bilingual per-field support before you can promise fully bilingual agronomic answers; do not just copy English text into the Urdu field or machine-translate chemical guidance without review.

### Mandi prices

Punjab's Agriculture Marketing Information Service (AMIS) is the official channel described by PITB for daily notified market-committee rates ([AMIS](https://pitb.gov.pk/amis)). I did not find a documented public AMIS API contract in the sources checked, so do not assume there is a stable, permitted API. First request an official data feed/export and reuse terms from Agriculture Marketing/AMIS. If there is no approved feed, an admin can import official rate-list CSVs with the existing template [mandi_prices_template.csv](../supabase/mandi_prices_template.csv). Add only genuinely observed rows, never generate interpolated prices and label them real. Store the mandi and district as reported, currency, maund/other unit, date/time, source URL/document and import date. If using a third-party aggregator, validate its upstream source, update schedule, accuracy and reuse license before connecting it.

## Supabase setup you do

### Connected project status (18 Dec 2026)

The authenticated Supabase CLI is linked to project `irfrxhlooxvejndlqjyx`. All 11 repository migrations are now applied; `migration list --remote` confirmed local and remote versions match. All eight Edge Functions (`diagnose-crop`, `diagnosis-image`, `weather-forecast`, `irrigation-plan`, `kisan-chat`, `request-expert-review`, `submit-expert-review`, `admin-report`) are deployed. No demo/sample records were added. On 18 Dec 2026, I confirmed `GEMINI_API_KEY` is listed among the project's custom function secrets and created/promoted the first AgriSense admin profile for the existing Auth user. I checked only the secret name, not its value. Migration `202612180002_authenticated_api_grants.sql` was applied to the linked production project after a dry run showed only that migration would be pushed.

### Chrome smoke check — 18 Dec 2026

- The web-server target served the updated app at `http://127.0.0.1:8765`; Chrome rendered the administrator area.
- Before the migration, the console showed HTTP 403 responses on profile and notification requests, and Crop Doctor showed a saved-crops load error. After the migration and reload, the app recognized the administrator session and the fresh startup console no longer showed those profile/notification 403s. The admin report panel still showed “Could not load the admin report”; its Edge Function or request path needs a separate investigation.
- Crop Doctor keeps a static crop-type dropdown available if the saved-crops query fails. It also logs the PostgREST code/message to the debug console without displaying database internals to the farmer. A post-migration Crop Doctor check is still outstanding.
- The admin overview now logs caught report-request errors to the debug console. The modified Dart files pass `dart analyze`; a signed-in hot reload is still needed to capture the error.
- The first web load showed a transient Dart dev-compiler initialization error; reloading and waiting for compilation loaded the app. Chrome also reports a viewport-meta warning. No diagnosis/photo submission was performed.

### Demo build for reviewers

- The login screen exposes demo accounts only in debug builds by default. A release reviewer build can show them with `AGRI_DEMO_MODE=true`; its password is supplied through `AGRI_DEMO_PASSWORD` and is intentionally public to reviewers.
- The linked project is the production project in West EU (Ireland). Reviewer Farmer and Expert accounts use the shared public demo password and may create or change only their own records. The release app hides the Admin demo button because any shared Admin password would expose production administration.
- `supabase/seed.sql` is for a disposable local database only. It contains a full-access Admin account and fictional disease and mandi rows. Do not run it against production. `supabase/demo_reviewers_production.sql` provisions only Farmer and Expert accounts plus a small farm/crop example, all marked as sample data.
- Use the existing production project URL and public anon key from the ignored `supabase/.env.local.json` to build the reviewer APK/Web. Set `AGRI_DEMO_MODE=true` and `AGRI_DEMO_PASSWORD=AgriDemo2026!` in the same ignored build settings JSON, then build with `flutter build apk --release --dart-define-from-file=<settings-json>` (or `flutter build web --release --dart-define-from-file=<settings-json>`). Do not include service-role, database, or Gemini secrets in build settings.
- This production setup intentionally does not seed fictional disease knowledge or mandi quotations. Keep those screens connected to validated production data; reviewers should see the app's normal empty/unavailable states until reviewed real records are loaded.

The Gemini secret is configured. Keep it in Supabase; do not send it in chat, put it in Flutter, or commit it. Redeploying functions is not required after changing a secret.

You already supplied the project URL and a public publishable key in the ignored local file `supabase/.env.local.json`; the key is intentionally not repeated here. It is okay for a public app key to be in the built Flutter app because RLS is the security boundary. Do not share or put the database password, Supabase secret/service-role key, Gemini key, or Firebase token in chat or Flutter.

1. In the Supabase Dashboard, confirm the project is the intended region and open **SQL Editor**. Before applying migrations to a project containing data, take a backup/export. From PowerShell at the repo root, install/use the Supabase CLI, authenticate in your own terminal, link to the project ref, inspect the linked project, then apply migrations:

   ```powershell
   supabase login
   supabase link --project-ref irfrxhlooxvejndlqjyx
   supabase migration list --remote
   supabase db push --remote
   ```

   Supabase CLI v3 defaults database commands to the local Docker stack. The `--remote` flag targets the linked hosted project. `db push --remote` applies pending repo migrations, including the sample-data protections and authenticated API grants. Do not run `supabase/seed.sql` against production: it creates a public full-access Admin identity and fictional disease rows and mandi prices. Use it only for a disposable local development database.

2. **Completed:** migrations, all eight Edge Functions and the `GEMINI_API_KEY` secret are configured. Use the following only when function code changes later:

   ```powershell
   supabase functions deploy diagnose-crop
   supabase functions deploy diagnosis-image
   supabase functions deploy weather-forecast
   supabase functions deploy irrigation-plan
   supabase functions deploy kisan-chat
   supabase functions deploy request-expert-review
   supabase functions deploy submit-expert-review
   supabase functions deploy admin-report
   ```

3. Configure **Authentication > URL Configuration** with the final app/web URL and allowed password-reset/invitation redirects. For pilot use, decide whether email confirmation is required and configure SMTP if you need reliable production email. Test signup, confirmation, sign-in, reset and sign-out.

4. Build the app with the local public settings (do not paste secrets into this JSON):

   ```powershell
   flutter run -d 2201117TG --dart-define-from-file=supabase/.env.local.json
   ```

## How to grant application roles

An “admin” in the AgriSense app is a row in `public.profiles.role`; it is not the same as the Supabase project owner/organization administrator. The first app admin profile has now been created for the existing confirmed Auth account. Keep project owner access private. For additional roles, create a normal Auth user first using **Authentication > Users > Add user** (or Invite user). Supabase documents invitation as a Dashboard/server-side admin action; its secret key bypasses RLS and must stay server-side ([Supabase Auth users](https://supabase.com/docs/guides/auth/users)). Do not set the role from user-editable signup metadata.

For another account, while signed in as the project owner, use SQL Editor to promote exactly the email you just created:

```sql
update public.profiles
set role = 'admin'
where id = (select id from auth.users where lower(email) = lower('YOUR_ADMIN_EMAIL'));
```

Check that exactly one row was updated and verify it in `public.profiles`. Sign into the app with that account and confirm admin-only screens work. To create an expert, follow the same flow and set role to `'expert'`. Grant the smallest necessary app role; do not make agronomists Supabase project owners. Never use the seeded demo admin in production.

## Order to finish the app

1. **Mostly done:** the first ten migrations, Edge Functions, Gemini secret and first AgriSense admin profile are configured. Push the new grant migration, then sign in with that account and confirm profile, notification, farm and crop reads/writes; verify a farmer signup can create a farm/crop.
2. Sign in with your newly promoted admin. Add reviewed, sourced disease records; currently the KB sample records will not power AI responses. Add bilingual descriptive/treatment fields in the schema/admin UI and have the agronomist approve both languages.
3. Get authorized current AMIS data or start controlled real CSV imports; verify units/date/source in the UI. Keep sample/demo prices out of user-facing live price series.
4. Create an expert Auth user and promote to expert. Test a diagnosis request through a reviewed crop KB entry, expert correction and farmer notification.
5. Test weather and irrigation on known Sahiwal coordinates; test market/profit math and CSV import; test Kisan Assistant abstention, English/Urdu, Roman Urdu, voice and no-network behavior.
6. Collect consented field images and expert labels. Report per-crop precision/recall, confusion/lookalikes and abstention on a held-out set before promoting image output as dependable. Keep all AI suggestions review-first until thresholds are evidence-based.
7. Rebuild and validate all screens at phone width and desktop Web; verify RTL, keyboard/overflow, screen-reader labels, contrast, login/signup, network errors, demo indicators and stale/offline labels. Resolve the previously observed login-row overflow and any current build/compiler issues.
8. For web release, set a Firebase project ID in the ignored `.firebaserc`, run the release build with public Supabase defines, then deploy Firebase Hosting from your authenticated terminal. For Android distribution, create and back up a private release keystore outside the repository, configure release signing, build the APK/AAB and verify the signed artifact. Never use a debug-signed APK for Play Store.
9. After release, monitor Edge Function errors, AI usage/cost/rate limits, database backups, abuse reports and agronomist feedback. Document data retention and obtain user consent for uploaded crop images and account information.

## What I can do versus what needs you

I can maintain the Flutter code, migrations, Edge Function code, CSV templates, validation, docs and local builds in this workspace. The Supabase CLI is connected; migrations, functions and Gemini secret are configured. Your Firebase login/project is needed to deploy hosting; Android signing requires your private keystore. A qualified local agronomist must review disease and treatment guidance and label local photos. AMIS or its authorized data owner must confirm feed access and reuse terms. These are real external permissions/credentials or domain review, not code tasks I can truthfully complete from this workspace.
