"""Read and update reports/results.json, the single source for every number quoted in the README."""
import json
from pathlib import Path


def update(path: Path, section: str, values: dict) -> dict:
    data = json.loads(path.read_text()) if path.exists() else {}
    data[section] = values
    path.write_text(json.dumps(data, indent=2, default=str) + "\n")
    return data


def load(path: Path) -> dict:
    return json.loads(path.read_text())
