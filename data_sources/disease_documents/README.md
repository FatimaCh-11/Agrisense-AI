# LeafSight disease source archive

These source files support a staged, source-cited disease knowledge import. A checked source is not an agronomist approval.

## Archived files

- `ppri-achievements.html` — official Punjab Agriculture Department / Plant Pathology Research Institute (PPRI), Faisalabad achievements page.
- `punjab-potato-production-plan-2026-27.pdf` — official Punjab Agriculture Department potato production plan.
- `punjab-wheat-disease-advisory-2026-01-15.pdf` — official Punjab Agriculture Department Ziraat Nama disease advisory.

## Prepared records

`supabase/imports/ppri_source_verified_diseases.sql` stages 14 distinct disease/crop records (wheat 4, sugarcane 2, maize 1, rice 5, cotton 1, potato 1). Each is marked `source_verified=true` and `agronomist_review_status='pending'`; no old rows are updated, and no treatment or pesticide guidance is populated.

| Crop | Records | Source checked | Agronomist status | Data left empty rather than invented |
|---|---:|---|---|---|
| Wheat | 4 | PPRI achievements and Punjab Ziraat Nama | Pending | management, prevention, favorable weather; PPRI-only rows also symptoms |
| Sugarcane | 2 | PPRI achievements | Pending | symptoms, weather, management, prevention |
| Maize | 1 | PPRI achievements | Pending | symptoms, weather, management, prevention; PPRI organism attribution needs review against a Punjab manual that reports a multi-agent complex |
| Rice | 5 | PPRI achievements | Pending | symptoms, weather, management, prevention |
| Cotton | 1 | PPRI achievements | Pending | symptoms, weather, management, prevention; PPRI pathogen nomenclature differs from another Punjab crop plan and is flagged for review |
| Potato | 1 | Punjab Potato Production Plan 2026–27 | Pending | spread, management, prevention; no chemical guidance imported |

## Important operational note

The SQL import is prepared but has not been applied to production. Apply the migration first, inspect the target table for same-name entries, and obtain explicit production-import approval. The import uses `ON CONFLICT DO NOTHING` and skips any existing crop/name pair. Never change its pending status to approved without a qualified agronomist actually reviewing the record.

The review RPC authorizes the existing `expert` app role. An administrator must assign that role only to people qualified to review agricultural disease facts; role assignment itself is not a qualification check. The expert interface disables approval checks where the facts are missing, so an administrator must first add sourced facts and a qualified expert must verify them.
