import csv
import unittest
from pathlib import Path

from prepare_market import market_name, validate, insert_statement


class MarketTests(unittest.TestCase):
    def setUp(self):
        path = Path(__file__).resolve().parents[2] / "data/agriculture/mandi_candidates.csv"
        with path.open(encoding="utf-8-sig", newline="") as handle:
            self.row = next(csv.DictReader(handle))

    def test_alias(self):
        self.assertEqual(market_name(" Chistian "), "Chishtian")

    def test_staged(self):
        self.assertEqual(validate(self.row)["verification_status"], "pending_source_verification")

    def test_approval_requires_original_and_reviewer(self):
        self.row["verification_status"] = "approved"
        with self.assertRaises(ValueError):
            validate(self.row)

    def test_range(self):
        self.row["min_price"] = "999999"
        with self.assertRaises(ValueError):
            validate(self.row)

    def test_conversion(self):
        # Synthetic test approval, never written to the dataset.
        self.row.update(original_url="https://example.org/observation",
                        reviewer="Test reviewer", reviewed_at="2026-12-18",
                        verification_status="approved")
        statement = insert_statement(validate(self.row))
        self.assertIn("2946", statement)
        self.assertIn("on conflict", statement)


if __name__ == "__main__":
    unittest.main()
