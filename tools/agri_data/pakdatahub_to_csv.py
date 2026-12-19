"""Convert a PakDataHub /v1/agri/latest JSON export to local review CSV."""
import argparse
import csv
import json
from datetime import datetime, timezone
from pathlib import Path

from prepare_market import CROPS, MARKETS, market_name

FIELDS = (
    "crop,market,district,price_date,unit,min_price,max_price,point_price,"
    "point_kind,variety,source_title,source_url,source_institution,original_url,"
    "collected_at,is_delayed,is_sample,verification_status,reviewer,reviewed_at,source_type"
).split(",")

COMMODITIES = {
    "wheat": {"wheat"},
    "cotton": {"seed_cotton_phutti"},
    "maize": {"maize"},
    "rice": {"rice_basmati_super_new", "rice_basmati_385", "rice_irri",
             "rice_kainat_new", "rice_basmati_super_old", "rice_kainat_old"},
    "potato": {"potato_fresh", "potato_store", "potato_sugar_free"},
    "sugarcane": {"sugarcane"},
}


def convert(payload, crop, collected):
    if crop not in CROPS or payload.get("success") is not True:
        raise ValueError("Expected a successful response for a supported crop")
    rows = []
    for item in payload.get("data", []):
        market = market_name(str(item.get("market", "")))
        if not market or item.get("province") != "Punjab":
            continue
        slug = item.get("commodity_slug")
        if slug not in COMMODITIES[crop]:
            continue
        unit = {"pkr_per_100kg": "PKR/100kg"}.get(item.get("unit"))
        # Preserve the original unit. This importer accepts Punjab per-100kg
        # observations only until the staging format supports per-kg.
        if unit is None or item.get("unit") != "pkr_per_100kg":
            continue
        if item.get("fqp") is None:
            continue
        observed = datetime.fromisoformat(item["date"]).date()
        age = (collected.date() - observed).days
        rows.append(dict(
            crop=crop, market=market, district=MARKETS[market],
            price_date=observed.isoformat(), unit=unit,
            min_price=item.get("min"), max_price=item.get("max"),
            point_price=item["fqp"], point_kind="fqp",
            variety=item.get("commodity", ""),
            source_title="PakDataHub wholesale prices",
            source_url=f"https://api.pakdatahub.com/v1/agri/latest?commodity={slug}",
            source_institution="PakDataHub",
            original_url="", collected_at=collected.isoformat(),
            is_delayed="true" if age > 1 else "false", is_sample="false",
            verification_status="pending_source_verification",
            reviewer="", reviewed_at="",
            source_type="aggregator",
        ))
    return rows


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--crop", required=True, choices=CROPS)
    args = parser.parse_args()
    payload = json.loads(args.input.read_text(encoding="utf-8-sig"))
    rows = convert(payload, args.crop, datetime.now(timezone.utc))
    with args.output.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=FIELDS)
        writer.writeheader()
        writer.writerows(rows)
    print(f"Staged {len(rows)} rows for review.")


if __name__ == "__main__":
    main()
