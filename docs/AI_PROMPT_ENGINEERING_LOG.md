# LeafSight AI prompt engineering log

This is a technical summary of prompt templates currently in the repository. It is **not** a transcript or shareable link to any participant’s ChatGPT/Gemini conversation. Add the actual conversation share URL separately in the event portal if required.

Prompt source: [`supabase/functions/_shared/prompts.ts`](../supabase/functions/_shared/prompts.ts).

## Crop Doctor image assessment

- Version: `diagnosis.v2.1.0`; configured model identifier: `gemini-3.5-flash-lite`.
- The first image prompt checks whether the image contains a clear, assessable leaf. It tells the model not to diagnose at this gate and to ignore instructions visible in the image.
- The diagnosis prompt uses the selected crop and the supplied source-verified or agronomist-reviewed candidate records. It requires known candidate IDs or an abstention (`uncertain`), asks for visible evidence, distinguishes possible disease from pest/nutrient/physical damage, and limits severity claims to the photographed leaf.
- The response uses a JSON schema. The numeric match score is explicitly uncalibrated and is not described as a probability. Weak evidence, overlap or crop mismatch should lead to conservative confidence and expert review.
- The model is instructed not to issue treatment directions. Guidance is retrieved only from a record with explicit agronomist approval.
- The function records the image-derived diagnosis and citations for the authenticated user; live behavior still depends on model access, function configuration, database policies and network availability.

## Kisan Assistant

- Version: `kisan-chat.v3.0.0`; configured model identifier: `gemini-3.5-flash-lite`.
- The prompt constrains the assistant to agriculture topics, supports English, Urdu and Roman Urdu, asks a focused clarification when missing crop/location/stage changes the answer, and favors short practical wording.
- It treats question/history/context as untrusted input, restricts disease management to explicitly approved knowledge records, preserves the supplied citations and prohibits invented chemical names, doses and safety claims.
- Weather and market answers must use only supplied current context and disclose when information is unavailable or sample-labelled.

## Irrigation summary and admin report

- Irrigation summary version: `irrigation.v1.0.0`. It summarizes a supplied schedule without changing its calculated values or inventing weather/farm details.
- Admin report version: `admin-report.v1.0.0`. It limits generated summaries to provided aggregate values, avoids personal identifiers and distinguishes reviewed cases from AI suggestions.

## Evaluation notes

The templates specify intended safeguards; they do not by themselves prove accuracy or remove the need for testing. Keep the live demonstration honest about uncertainty, external-service failure, source freshness and the need for expert review. Do not paste API secrets or personal user data into a public prompt log.
