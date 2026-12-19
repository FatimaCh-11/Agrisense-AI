# AI recognition readiness

## Current state

Crop Doctor uses Gemini 3.8 Flash for image analysis. It is a general vision model, not a model trained or validated for Punjab crop disease diagnosis. Kisan Assistant uses verified, non-sample knowledge-base entries for disease and treatment answers. These are two separate systems: the knowledge base grounds advice, while image recognition still needs an independent accuracy evaluation.

The code now rejects images without a visible, assessable leaf; excludes sample or unverified disease records from diagnosis, disease chat, and disease-weather alerts; displays the exact reference used; and keeps every AI diagnosis pending expert review. The displayed numeric score is explicitly described as uncalibrated.

## Public datasets worth evaluating

These can provide a starting benchmark, but none is a substitute for a held-out set from the Sahiwal/Punjab pilot.

| Dataset | Useful scope | Limits to account for |
| --- | --- | --- |
| [NUST Wheat Rust Disease dataset](https://zenodo.org/records/21672928) | 100 field images with pixel masks for wheat stripe rust; Islamabad; CC BY 4.0 | One disease and one research site/season. It is not a general wheat disease classifier. |
| [Southern Punjab cotton dataset](https://zenodo.org/records/17011709) | Field images from Southern Punjab; CC BY 4.0 | Published classes include broad labels such as diseased/healthy leaf and plant plus pest classes. Inspect the files and expert labels before using it for disease-specific decisions. |
| [Rice Disease Image Dataset](https://data.mendeley.com/datasets/jw7hp6r5gj/1) | 500 original field images; CC BY 4.0 | Collected in Bangladesh and augmented to a larger count; augmented copies must stay in the same split as their originals. |
| [PlantCity](https://doi.org/10.1016/j.dib.2025.112130) | Pakistan field images including maize | CC BY-NC; do not include in an unrestricted or commercial deployment without permission. It was collected in Charsadda and Chitral, not the Sahiwal pilot. |

## Evaluation required before claiming dependable recognition

1. Build a licensed, expert-labelled dataset for each supported crop. Include healthy leaves, each disease/pest in the verified knowledge base, lookalike symptoms, nutrient/weather stress, non-leaf images, and poor-quality photos.
2. Record crop, disease label, field/site, date/season, device, image quality, and label reviewer. Collect consent for farmer photos and remove identifying metadata.
3. Split by field/plant/collection date before augmentation. Keep all images from one plant and every augmented copy in a single split to prevent leakage.
4. Compare the current Gemini pipeline with a crop-specific classifier or detector on the same untouched holdout set. Report per-crop/per-class precision, recall, confusion, abstention rate, and expert agreement. Calibrate any displayed score on a separate validation split.
5. Keep expert review enabled until local holdout results meet thresholds agreed with an agronomist. Do not use general benchmarks or the model's own confidence as proof of field accuracy.

## Production knowledge rules

- A disease record must have an HTTPS source and be explicitly verified by an authorized reviewer before AI can use it.
- Demo records remain sample and unverified. They are excluded from disease answers and diagnosis candidates.
- Chemical instructions must be reviewed against current local registration and product labels before they are entered as verified advice.
- When no verified record exists, the app should say reliable local guidance is unavailable and direct the farmer to a local agriculture expert.

## Remaining input needed for the model phase

- A Gemini API key configured only as a Supabase Edge Function secret before live model calls.
- Permission to use any third-party image dataset for the intended release.
- Field photos and disease labels reviewed by local crop experts, especially for crops/classes missing from public Punjab datasets.
- Agronomist-approved disease thresholds and chemical guidance sources.
