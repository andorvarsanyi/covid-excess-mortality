import os
import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "src"))
os.chdir(ROOT)

from covidsql import db  # noqa: E402
from covidsql.config import DB_PATH, PIPELINE  # noqa: E402


@pytest.fixture(scope="session")
def con():
    """Connection to the full database; builds it first if it does not exist."""
    if not DB_PATH.exists():
        db.build(DB_PATH, PIPELINE).close()
    c = db.connect(DB_PATH, read_only=True)
    yield c
    c.close()
