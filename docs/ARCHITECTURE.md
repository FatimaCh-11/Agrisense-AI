# LeafSight architecture

```mermaid
flowchart TD
  Farmer[Farmer / Expert / Admin] --> Flutter[Flutter Android and Web app]
  Flutter --> Router[GoRouter and Riverpod]
  Router --> Features[Feature screens and repositories]
  Features --> Auth[Supabase Auth]
  Features --> Postgres[(Supabase Postgres with RLS)]
  Features --> Storage[Private Supabase Storage]
  Features --> Functions[Supabase Edge Functions]
  Functions --> Gemini[Google Gemini API]
  Functions --> Weather[Open-Meteo forecast API]
  Functions --> Markets[PakDataHub market API]
  Functions --> Postgres
  Flutter --> Hosting[Firebase Hosting]
```

## Responsibilities

- Flutter provides Android and web user interfaces, English/Urdu localization, feature screens, and client-side input checks.
- Supabase Auth identifies signed-in users. Postgres stores farms, crops, observations, diagnoses, reviews, and application records. Row-level security policies are part of the database schema.
- Supabase Storage stores uploaded leaf images in the configured private bucket.
- Edge Functions perform server-side integrations with Gemini, Open-Meteo, and PakDataHub. Provider secrets belong in Supabase function secrets.
- Firebase Hosting serves the compiled Flutter web bundle and rewrites app routes to `index.html`.

## Evidence limits

This diagram describes the intended code architecture. It does not certify access policies or a complete live user flow. Refer to `CURRENT_FUNCTIONAL_STATUS.md`, `DATA_ACQUISITION_REPORT.md`, and `LOCAL_VERIFICATION_2026-12-19.md` for what was and was not verified.
