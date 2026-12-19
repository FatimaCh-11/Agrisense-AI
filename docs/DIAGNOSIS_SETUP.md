# Android and diagnosis setup

Flutter reads Supabase settings at compile time. A JSON file in `supabase/` is not loaded automatically by Android Studio or Flutter. Use the provided launch configurations or run

```powershell
./tools/run_android.ps1 -DeviceId YOUR_ANDROID_DEVICE_ID
./tools/run_android.ps1 -Reviewer -DeviceId YOUR_ANDROID_DEVICE_ID
./tools/run_android.ps1 -Action build
```

The default file is `supabase/.env.local.json`. The reviewer launch uses `supabase/.env.reviewer.json` for debug use. Set `SUPABASE_URL` and either `SUPABASE_PUBLISHABLE_KEY` or `SUPABASE_ANON_KEY`. Keep server credentials in Supabase Edge Function secrets.

## Server changes

The local function requires the new `202612190001_diagnosis_reference_metadata.sql` migration before deployment. Neither has been applied remotely. Existing records keep their values and start without treatment approval or a scientific name.

Populate `pathogen_scientific_name` only from the cited source. A verified, non-sample record with a reference is eligible for visual matching. Treatment is displayed only when `treatment_approved_by` identifies an expert profile and `treatment_approved_at` is set after actual agronomist review. These fields require a separate reviewed data-entry process. Do not infer approval from source verification alone.

The function sends the downloaded photo as inline image bytes to Gemini 3.8 Flash, which supports image input and structured output. Results are suggestions and remain available for a farmer to request expert review. A missing reference or ambiguous photo must not produce an authoritative treatment recommendation.

## Live test

`tools/test_live_diagnosis.ps1 -AllowProductionTest` uses the existing reviewer farmer and the public-domain fixture. It uploads a photo and, if diagnosis succeeds, creates a new diagnosis in the configured project. Failed attempts can leave an uploaded test photo. The script does not remove records.

The deployed endpoint returned HTTP 403 during the December 19 test after the photo upload. Live Gemini processing and saved history could not be verified. Local changes require an authorized migration and function deployment before they can be tested remotely.
