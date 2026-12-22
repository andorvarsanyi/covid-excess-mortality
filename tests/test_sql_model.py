"""Unit tests: run the real SQL files against a hand-built fixture and compare
with answers worked out by hand."""
from datetime import date

import pytest

from covidsql import db
from covidsql.db import SQL_DIR
from fixtures import build_fixture, build_wave_fixture


@pytest.fixture()
def fx():
    con = build_fixture()
    db.run_file(con, SQL_DIR / "02_model.sql")
    db.run_file(con, SQL_DIR / "03_data_quality.sql")
    yield con
    con.close()


def test_locations_are_typed(fx):
    types = dict(fx.execute("SELECT iso_code, location_type FROM core.location").fetchall())
    assert types == {"AAA": "country", "OWID_WRL": "aggregate", "OWID_ENG": "subnational"}


def test_split_duplicate_is_merged(fx):
    n = fx.execute("SELECT count(*) FROM core.country_day WHERE iso_code = 'AAA'").fetchone()[0]
    assert n == 14
    row = fx.execute("SELECT new_deaths, people_vaccinated FROM core.country_day "
                     "WHERE iso_code = 'AAA' AND date = DATE '2021-01-13'").fetchone()
    assert row == (0, 300_000)


def test_weekly_grain_and_locf(fx):
    weeks = fx.execute("SELECT week_start, deaths, first_dose_pct FROM core.country_week "
                       "WHERE iso_code = 'AAA' ORDER BY week_start").fetchall()
    # week 1: 70 deaths; coverage carried forward from the 5 Jan report (100k / 1m)
    # week 2: 7 deaths; coverage from the 13 Jan report (300k / 1m)
    assert weeks == [(date(2021, 1, 4), 70, 10.0), (date(2021, 1, 11), 7, 30.0)]


def test_snapshot_uses_latest_observation_on_or_before_cutoff(fx):
    r = fx.execute("SELECT excess_date, excess_cum_per_million, first_dose_pct, reported_deaths, excess_is_current "
                   "FROM mart.country_snapshot('2021-01-12')").fetchone()
    assert r == (date(2021, 1, 10), 500.0, 10.0, 70, True)


def test_snapshot_flags_stale_excess_estimates(fx):
    r = fx.execute("SELECT excess_date, excess_is_current FROM mart.country_snapshot('2021-03-31')").fetchone()
    assert r == (date(2021, 1, 17), False)


def test_quality_checks_pass_on_fixture(fx):
    failed = fx.execute("SELECT check_name FROM dq.check_results WHERE NOT passed").fetchall()
    assert failed == []


def test_waves_are_found_with_gaps_and_islands():
    con = build_wave_fixture()
    db.run_file(con, SQL_DIR / "02_model.sql")
    out = db.run_file(con, SQL_DIR / "analysis" / "q07_waves.sql")
    assert len(out) == 1
    r = out.iloc[0]
    assert r.n_waves == 2
    assert r.deadliest_wave_no == 2
    assert r.wave_deaths == 5 * 300 + 2 * 10  # the five 300-weeks plus one smoothing week on each side


def test_snapshot_flags_stale_vaccination_readings(fx):
    r = fx.execute("SELECT vax_date, vax_is_current FROM mart.country_snapshot('2021-01-14')").fetchone()
    assert r == (date(2021, 1, 13), True)
    r = fx.execute("SELECT vax_date, vax_is_current FROM mart.country_snapshot('2021-03-31')").fetchone()
    assert r == (date(2021, 1, 13), False)
