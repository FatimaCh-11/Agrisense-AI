"""Process changed local CSV deliveries into immutable review snapshots."""
import argparse
import csv
import hashlib
import json
import shutil
import subprocess
import sys
from datetime import datetime
from pathlib import Path


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--inbox", type=Path, required=True)
    parser.add_argument("--archive", type=Path, required=True)
    args = parser.parse_args()
    args.inbox.mkdir(parents=True, exist_ok=True)
    args.archive.mkdir(parents=True, exist_ok=True)
    processed = 0
    failed = []
    skipped = []
    for path in sorted(args.inbox.glob("*.csv")):
        with path.open(encoding="utf-8-sig", newline="") as handle:
            columns = set(next(csv.reader(handle), []))
        if not {"crop", "market", "price_date", "verification_status"} <= columns:
            skipped.append(path.name)
            continue
        digest = hashlib.sha256(path.read_bytes()).hexdigest()
        snapshot = args.archive / digest
        if (snapshot / "complete.json").exists():
            continue
        snapshot.mkdir(exist_ok=True)
        shutil.copyfile(path, snapshot / "input.csv")
        result = subprocess.run([
            sys.executable, str(Path(__file__).with_name("prepare_market.py")),
            "--input", str(snapshot / "input.csv"), "--output", str(snapshot / "review"),
        ], capture_output=True, text=True)
        if result.returncode:
            failed.append({"file": path.name, "error": result.stderr or result.stdout})
            continue
        (snapshot / "complete.json").write_text(json.dumps({
            "input_name": path.name, "sha256": digest,
            "processed_at": datetime.now().astimezone().isoformat(),
        }, indent=2), encoding="utf-8")
        processed += 1
    print(json.dumps({"new_snapshots": processed, "failed": failed, "skipped": skipped}, indent=2))
    return bool(failed)


if __name__ == "__main__":
    raise SystemExit(main())
