# LeafSight data acquisition report

## Market sources

The Punjab Agriculture Marketing Information Service is described by
[PITB](https://pitb.gov.pk/amis) and is available at
[AMIS](https://www.amis.pk/). The AMIS homepage could not be retrieved by the
research browser. No official public API or stable direct CSV endpoint was
confirmed. A third-party report describes CSV export through the AMIS report
interface, but this was not verified here.

[PakDataHub's wholesale API](https://pakdatahub.com/docs/api-agri) is an
intermediary reporting AMIS Punjab data. Its [terms](https://pakdatahub.com/terms)
allow use in products with attribution and prohibit automated website scraping.
Use the API or permitted downloads. Its [plans](https://pakdatahub.com/pricing)
have quotas, including a published free allowance of 20 calls/day and 10/minute.
The actual account plan was not checked.

The public market catalog lists Sahiwal, Okara, Pakpattan, Multan and
Chishtian (slug `chistian`). The commodity catalog lists wheat, maize,
sugarcane, seed cotton (Phutti), several rice varieties and potato varieties.
Catalog presence does not guarantee a recent quote. Prices are fair-quality
prices, not necessarily arithmetic averages. Punjab prices in the supported
feed are PKR/100 kg; the app uses PKR/40 kg.

The deployed `pakdatahub-prices` function previously returned 2 wheat,
0 cotton, 4 maize, 4 rice, 5 potato and 5 sugarcane quotations. During this
review every request returned HTTP 503, including a retry. The cause is
unconfirmed. The failed collection is recorded in
`data_sources/market/pakdatahub/fetch_errors.json`. No new observations were
obtained in this run. No production prices were inserted.

## Local import

`tools/agri_data/prepare_market.py` validates CSV or XLSX with the staging
columns. XLSX requires openpyxl. It checks units, dates, prices, markets,
duplicates and review metadata. It writes a quality report without connecting
to the database. `--prepare-sql --maund-kg 40` emits SQL only for manually
approved non-sample rows with an original URL and reviewer. Review that SQL
and obtain approval before execution. Existing rows are not overwritten.

```powershell
python tools/agri_data/prepare_market.py --input data/agriculture/mandi_candidates.csv --output tmp/market_review
```

To collect a new local snapshot, run
`./tools/agri_data/collect_pakdatahub.ps1` from the repository root.
Convert a successful snapshot with
`python tools/agri_data/edge_snapshot_to_csv.py --input <snapshot.json> --output <review.csv>`.
Then validate the CSV with `prepare_market.py`. These commands do not insert
production records. The collector consumes provider calls, so check the
account's daily quota before scheduling it.

The proposed additive `202612180004_market_source_type.sql` is local only.
It adds optional provenance classification. It has not been applied.
The existing market metadata migration through 003 is deployed. SQL containing
the new field requires migration 004 first.

## Weather and irrigation

The [forecast API](https://open-meteo.com/en/docs) returned seven days for the
public Sahiwal-area coordinates 30.7, 73.1. The first day was 2026-12-18 in
Asia/Karachi, high 18.5°C, low 8°C, precipitation 0 mm and ET0 1.84 mm.
The first hourly humidity reading was 84%. The API returned hourly timestamps
and declared units. Values are model forecasts, not field measurements.

The [historical API](https://open-meteo.com/en/docs/historical-weather-api)
provides reanalysis data for past dates. No historical data was imported.
Production schema inspection confirmed the existing `weather_cache` and
`irrigation_plans` tables. Both had zero rows in the read-only check.
No live plan or cache write was attempted because production inserts require
approval. Therefore the reported irrigation failure was not reproduced
end-to-end or resolved. The local calculation and forecast parsing tests
passed. A permitted test with a real farm and crop is needed to verify saving
and reading a plan.

## Publications and images

Institutional references include [PPRI](https://agripunjab.gov.pk/ppri-achievements),
[AARI](https://agripunjab.gov.pk/aari-publications-PPRISPR), and the
[Punjab crop advisory index](https://www.agripunjab.gov.pk/crop_advisory).
No pathogen-development records or disease-image training collections were
compiled or downloaded. No agronomist approval was recorded. Existing
review templates remain available in `data/agriculture`.

## Production and remaining work

Read-only schema inspection confirmed the existing crop, farm, price,
disease, expert-review, weather-cache and irrigation-plan tables. The
production count was zero non-sample prices and zero verified non-sample
disease records. No production rows or schema changes were made in this
review.

Resolve the feed's 503 and confirm the account quota before scheduling.
The deployed function is on-demand; no durable scheduled sync is installed.
Use reviewed source data for imports. Obtain explicit approval before any
production insertion. A real qualified agronomist must perform disease review.
