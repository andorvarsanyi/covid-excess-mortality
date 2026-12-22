"""Build data/covid.duckdb from scratch: staging -> core model -> data-quality checks.

Usage (from the repository root):
    python scripts/build_db.py

Exits with status 1 if any 'error'-severity data-quality check fails.
"""
import os
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "src"))
os.chdir(ROOT)  # the SQL files read data/raw/... relative to the repository root

from covidsql import db  # noqa: E402
from covidsql.config import DB_PATH, PIPELINE  # noqa: E402


def main() -> int:
    t0 = time.time()
    con = db.build(DB_PATH, PIPELINE)
    for table in ["staging.owid_raw", "core.location", "core.country_day",
                  "core.country_week", "core.excess_mortality"]:
        n = con.execute(f"SELECT count(*) FROM {table}").fetchone()[0]
        print(f"  {table:<24} {n:>10,} rows")

    dq = db.dq_results(con)
    print("\nData-quality checks")
    for r in dq.itertuples():
        mark = "PASS" if r.passed else "FAIL"
        tag = "" if r.severity == "error" else " (info)"
        print(f"  [{mark}] {r.check_name}{tag}: {r.n_failing:,} | {r.detail}")
    failed = dq[(dq.severity == "error") & (~dq.passed)]
    print(f"\nBuilt {DB_PATH.relative_to(ROOT)} in {time.time() - t0:.1f}s")
    if len(failed):
        print(f"{len(failed)} error-level check(s) failed", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
