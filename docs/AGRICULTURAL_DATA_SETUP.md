# Agricultural data setup

## Current results

The local staging file contains two dated MandiOye quotations, for Okara maize
and Chishtian sugarcane. Both are pending original-source verification. Neither
has been traced to an AMIS observation. The site labels the prices FQP, so
they are stored as FQP and never described as averages. The Chishtian
quotation is historical. The staging file is not production data.

The source register lists institutional references and the two aggregator
pages. An index or institutional page does not establish a disease record.
The disease source review and expert review CSVs are empty templates.
No agronomist approval or disease extraction is claimed.

The quality report in `data/agriculture/review/quality.json` lists the 28
crop/market combinations without a staged quotation. All 30 lack an
original-source-verified observation. Missing coverage does not imply a
market never publishes a quote. AMIS could not be reliably retrieved in this
environment, and no supported feed or download was established.

## Market review

1. Obtain an original dated AMIS publication or another permitted primary
   quotation. Record its exact URL, publisher, title, unit, date, grade and
   any supplied minimum, maximum and point price. Do not infer an average.
2. Work on a copy of `mandi_candidates.csv`. For an approved row, make the
   source title and institution describe the original publication, put its
   URL in `original_url`, record the reviewer and review date, and change
   `verification_status` only after review. Keep the aggregator URL if it
   was used for discovery. Set the delayed flag based on the observation.
3. Run the validator from the workspace root.

   ```powershell
   python tools/agri_data/prepare_market.py --input data/agriculture/mandi_candidates.csv --output data/agriculture/review
   ```

   On this machine, `C:\Users\liaqa\anaconda3\python.exe` can be used in
   place of `python`.
4. To prepare SQL for approved, non-sample rows, confirm the app's 40 kg
   maund convention explicitly.

   ```powershell
   python tools/agri_data/prepare_market.py --input data/agriculture/mandi_candidates.csv --output data/agriculture/review --prepare-sql --maund-kg 40
   ```

   The script preserves the original unit and converts PKR/100kg to
   PKR/40kg by multiplying by 0.4. It produces SQL locally and does not
   connect to Supabase. Existing matching observations are left unchanged.
   Review the migration and SQL before any production application.
5. The additive migration
   `supabase/migrations/202612180003_market_source_metadata.sql` is prepared
   locally and was applied to production on 2026-12-18. No market records
   were imported as part of that migration.

## Repeat local deliveries

Place market CSV deliveries with the same columns in a dedicated inbox.
Run the following command as needed.

```powershell
python tools/agri_data/update_market.py --inbox path\to\inbox --archive path\to\archive
```

The script archives each distinct file by content hash, validates changed
deliveries, and skips completed snapshots on later runs. Previous snapshots
remain available. It does not fetch AMIS or publish to Supabase. A scheduler
can run the command after an approved delivery mechanism is arranged.
No scheduled task has been installed. A live feed requires a documented,
permitted access method and a source-specific adapter.

## Expert review

Use `expert_review_template.csv` to record the reviewer, qualification,
institution, date, approved fields, corrections, status and comments.
The existing application's diagnosis reviews are separate from approval of
knowledge-base publications. The template does not itself approve a
knowledge-base record or update the app. Arrange qualified review before
publishing any knowledge. No reviewers have been contacted.

## Remaining work

Obtain permitted primary market data access, verify the quotations and
review any additional observations. Arrange agronomist review and a
knowledge-base publication process. The disease material has not been
compiled or imported. Live source collection, automated publication
discovery, and changes to the AI knowledge retrieval workflow remain
unfinished. The market metadata migration was applied to production.
