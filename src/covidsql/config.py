from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DB_PATH = ROOT / "data" / "covid.duckdb"
FIG_DIR = ROOT / "reports" / "figures"
TAB_DIR = ROOT / "reports" / "tables"
RESULTS = ROOT / "reports" / "results.json"
PIPELINE = ["01_staging.sql", "02_model.sql", "03_data_quality.sql"]
SOURCE_NOTE = "Source: Our World in Data COVID-19 dataset (WHO counts; excess mortality from the World Mortality Dataset), CC BY 4.0"
