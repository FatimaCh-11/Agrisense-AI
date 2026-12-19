"""Validate local market CSV files and prepare review artifacts. No database connection."""
import argparse
import csv
import json
from datetime import date, datetime
from decimal import Decimal, InvalidOperation
from pathlib import Path
from urllib.parse import urlparse

CROPS = ("wheat", "cotton", "maize", "rice", "potato", "sugarcane")
MARKETS = {
    "Sahiwal": "Sahiwal", "Okara": "Okara", "Pakpattan": "Pakpattan",
    "Multan": "Multan", "Chishtian": "Bahawalnagar",
}
STATUSES = {"pending_source_verification", "pending_review", "approved", "rejected"}

def read_rows(path):
    """Read CSV or XLSX using the staging column names."""
    if path.suffix.lower() == ".xlsx":
        try:
            from openpyxl import load_workbook
        except ImportError as exc:
            raise ValueError("XLSX input requires openpyxl") from exc
        book = load_workbook(path, read_only=True, data_only=True)
        try:
            sheet = book.active
            values = sheet.iter_rows(values_only=True)
            fields = [str(v or "").strip() for v in next(values, ())]
            if not fields or len(set(fields)) != len(fields):
                raise ValueError("Missing or duplicate column names")
            for line, cells in enumerate(values, 2):
                if all(v is None for v in cells):
                    continue
                def cell_text(v, column):
                    if v is None:
                        return ""
                    if isinstance(v, bool):
                        return str(v).lower()
                    if isinstance(v, datetime):
                        return v.isoformat() if column == "collected_at" else v.date().isoformat()
                    if isinstance(v, date):
                        return v.isoformat()
                    return str(v)
                yield line, {k: cell_text(v, k) for k, v in zip(fields, cells)}, fields
        finally:
            book.close()
    else:
        with path.open(encoding="utf-8-sig", newline="") as handle:
            reader = csv.DictReader(handle)
            if not reader.fieldnames or len(set(reader.fieldnames)) != len(reader.fieldnames):
                raise ValueError("Missing or duplicate column names")
            for line, row in enumerate(reader, 2):
                yield line, row, reader.fieldnames


def market_name(value):
    value = value.strip().casefold()
    if value == "chistian":
        return "Chishtian"
    return next((m for m in MARKETS if m.casefold() == value), None)


def valid_url(value):
    parsed = urlparse(value)
    return parsed.scheme in ("http", "https") and bool(parsed.hostname)


def number(value):
    if not value:
        return None
    try:
        n = Decimal(value)
    except InvalidOperation as exc:
        raise ValueError("invalid price") from exc
    if not n.is_finite() or n <= 0:
        raise ValueError("price must be finite and positive")
    return n


def validate(row):
    if None in row:
        raise ValueError("extra CSV fields")
    row = {k: (v or "").strip() for k, v in row.items()}
    market = market_name(row["market"])
    if row["crop"] not in CROPS or not market:
        raise ValueError("unsupported crop or market")
    if row["district"].casefold() != MARKETS[market].casefold():
        raise ValueError("district does not match market")
    row["market"] = market
    row["district"] = MARKETS[market]
    price_date = date.fromisoformat(row["price_date"])
    collected = datetime.fromisoformat(row["collected_at"].replace("Z", "+00:00"))
    if collected.tzinfo is None or price_date > collected.date():
        raise ValueError("invalid collection timestamp or future price date")
    if row["unit"] not in ("PKR/100kg", "PKR/40kg"):
        raise ValueError("unsupported unit")
    if not row["source_title"] or not row["source_institution"] or not valid_url(row["source_url"]):
        raise ValueError("missing source metadata")
    if row["original_url"] and not valid_url(row["original_url"]):
        raise ValueError("invalid original URL")
    if row["verification_status"] not in STATUSES:
        raise ValueError("unknown verification status")
    if row.get("source_type", "") not in ("", "official", "aggregator", "manual"):
        raise ValueError("unknown source type")
    if row["is_sample"] not in ("true", "false") or row["is_delayed"] not in ("true", "false"):
        raise ValueError("invalid boolean")
    low, high, point = (number(row[k]) for k in ("min_price", "max_price", "point_price"))
    if low is not None and high is not None and low > high:
        raise ValueError("minimum exceeds maximum")
    if point is not None and ((low is not None and point < low) or (high is not None and point > high)):
        raise ValueError("point outside range")
    if point is not None and row["point_kind"] not in ("fqp", "average"):
        raise ValueError("point price requires a documented kind")
    if row["verification_status"] == "approved":
        if not row["original_url"] or not row["reviewer"] or not row["reviewed_at"]:
            raise ValueError("approval requires original URL, reviewer and date")
        if date.fromisoformat(row["reviewed_at"]) < price_date:
            raise ValueError("review predates observation")
    return row


def sql_text(value):
    return "'" + value.replace("'", "''") + "'" if value else "NULL"


def insert_statement(row):
    point = number(row["point_price"])
    if point is None:
        raise ValueError("a documented point price is required for app import")
    per_maund = point * Decimal("40") / Decimal("100") if row["unit"] == "PKR/100kg" else point
    fields = ("crop_type,mandi_name,district,price_per_maund_pkr,date,source,is_sample_data,"
              "source_url,source_title,source_institution,collected_at,original_unit,"
              "original_min_price,original_max_price,original_point_price,point_price_kind,"
              "variety,is_delayed,verification_status,source_type")
    values = [
        sql_text(row["crop"]), sql_text(row["market"]), sql_text(row["district"]),
        str(per_maund), sql_text(row["price_date"]), sql_text(row["source_institution"]),
        "false", sql_text(row["original_url"]), sql_text(row["source_title"]),
        sql_text(row["source_institution"]), sql_text(row["collected_at"]), sql_text(row["unit"]),
        str(number(row["min_price"])) if row["min_price"] else "NULL",
        str(number(row["max_price"])) if row["max_price"] else "NULL", str(point),
        sql_text(row["point_kind"]), sql_text(row["variety"]), row["is_delayed"], "'approved'",
        sql_text(row.get("source_type", "")),
    ]
    return (f"insert into public.mandi_prices ({fields}) values ({','.join(values)}) "
            "on conflict (crop_type,mandi_name,date,source) do nothing;")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--prepare-sql", action="store_true",
                        help="Prepare SQL for manually approved rows only; never executes it")
    parser.add_argument("--maund-kg", type=int, choices=[40],
                        help="Explicitly confirm the application's 40 kg maund convention")
    args = parser.parse_args()
    if args.prepare_sql and args.maund_kg != 40:
        parser.error("--prepare-sql requires --maund-kg 40")
    args.output.mkdir(parents=True, exist_ok=True)
    accepted, errors, statements, seen = [], [], [], set()
    duplicates = 0
    fields = None
    for line, raw, fields in read_rows(args.input):
            try:
                row = validate(raw)
                key = tuple(row[k] for k in ("crop", "market", "price_date", "source_url"))
                if key in seen:
                    duplicates += 1
                    continue
                seen.add(key)
                accepted.append(row)
                if args.prepare_sql and row["verification_status"] == "approved" and row["is_sample"] == "false":
                    statements.append(insert_statement(row))
            except (ValueError, KeyError, TypeError) as exc:
                errors.append({"line": line, "error": str(exc)})
    if fields is None:
        parser.error("input requires at least one data row")
    with (args.output / "validated.csv").open("w", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=fields)
        writer.writeheader()
        writer.writerows(accepted)
    covered = {(r["crop"], r["market"]) for r in accepted}
    report = {
        "observations_staged": len(accepted),
        "rows_with_original_url": sum(bool(r["original_url"]) for r in accepted),
        "approved_with_original_url": sum(
            bool(r["original_url"]) and r["verification_status"] == "approved" for r in accepted
        ),
        "approved": sum(r["verification_status"] == "approved" for r in accepted),
        "markets_with_observations": sorted({r["market"] for r in accepted}),
        "combinations_without_observations": [
            f"{c}/{m}" for c in CROPS for m in MARKETS if (c, m) not in covered
        ],
        "duplicates_rejected": duplicates, "invalid_rows": errors,
        "sql_statements_prepared": len(statements),
        "last_successful_local_run": datetime.now().astimezone().isoformat(),
    }
    (args.output / "quality.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    if args.prepare_sql:
        (args.output / "reviewed_import.sql").write_text(
            "-- Review before executing. No production connection was made.\n" +
            "\n".join(statements) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
