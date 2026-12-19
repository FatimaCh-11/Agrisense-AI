"""Convert a LeafSight PakDataHub Edge Function snapshot to review CSV."""
import argparse
import csv
import json
from decimal import Decimal
from pathlib import Path

from pakdatahub_to_csv import COMMODITIES, FIELDS
from prepare_market import CROPS, MARKETS, market_name, validate


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    snapshots = json.loads(args.input.read_text(encoding="utf-8-sig"))
    rows, errors = [], []
    for snapshot in snapshots:
        crop = snapshot.get("crop")
        if crop not in CROPS or snapshot.get("error"):
            errors.append({"crop": crop, "error": snapshot.get("error", "Unsupported crop")})
            continue
        collected = snapshot["retrieved_at"]
        for item in snapshot.get("rows", []):
            try:
                parts = item["id"].split(":")
                market = market_name(item["mandi_name"])
                if (len(parts) != 4 or parts[0] != "pakdatahub" or
                        parts[2] not in COMMODITIES[crop] or not market or
                        item["crop_type"] != crop or item["original_unit"] != "PKR/100kg"):
                    raise ValueError("Unexpected source, market, crop or unit")
                point = Decimal(str(item["price_per_maund_pkr"])) / Decimal("0.4")
                row = dict.fromkeys(FIELDS, "")
                row.update(
                    crop=crop, market=market, district=MARKETS[market],
                    price_date=item["date"], unit="PKR/100kg",
                    point_price=str(point), point_kind="fqp",
                    variety=item["source"].split(" · ")[-1],
                    source_title="PakDataHub wholesale prices",
                    source_url=f"https://api.pakdatahub.com/v1/agri/latest?commodity={parts[2]}",
                    source_institution="PakDataHub", source_type="aggregator",
                    collected_at=collected, is_delayed=str(item["is_delayed"]).lower(),
                    is_sample="false", verification_status="pending_source_verification",
                )
                rows.append(validate(row))
            except (ValueError, KeyError, TypeError, ArithmeticError) as exc:
                errors.append({"crop": crop, "error": str(exc)})
    with args.output.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=FIELDS)
        writer.writeheader()
        writer.writerows(rows)
    print(json.dumps({"staged": len(rows), "errors": errors}, indent=2))
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
