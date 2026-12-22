"""Thin helpers around DuckDB: build the database from the numbered SQL files
and run analysis queries. All paths are relative to the repository root."""
from __future__ import annotations

from pathlib import Path

import duckdb
import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
SQL_DIR = ROOT / "sql"
ANALYSIS_DIR = SQL_DIR / "analysis"


def connect(db_path: str | Path, read_only: bool = False) -> duckdb.DuckDBPyConnection:
    con = duckdb.connect(str(db_path), read_only=read_only)
    try:
        con.execute("SET enable_progress_bar = false")
    except duckdb.Error:  # inside Jupyter without ipywidgets the setting cannot be changed
        pass
    return con


def run_file(con: duckdb.DuckDBPyConnection, path: str | Path) -> pd.DataFrame | None:
    """Execute a .sql file. Returns the result of its last statement, if any."""
    sql = Path(path).read_text(encoding="utf-8")
    rel = con.execute(sql)
    try:
        return rel.df()
    except duckdb.InvalidInputException:  # last statement returned nothing
        return None


def analysis_files() -> list[Path]:
    return sorted(ANALYSIS_DIR.glob("q*.sql"))


def build(db_path: str | Path, files: list[str]) -> duckdb.DuckDBPyConnection:
    """Rebuild the database from scratch from the given pipeline files."""
    db_path = Path(db_path)
    if db_path.exists():
        db_path.unlink()
    con = connect(db_path)
    for name in files:
        run_file(con, SQL_DIR / name)
    return con


def dq_results(con: duckdb.DuckDBPyConnection) -> pd.DataFrame:
    return con.execute("SELECT * FROM dq.check_results ORDER BY check_id").df()
