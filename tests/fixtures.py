"""A tiny hand-built version of the OWID file, so the SQL model can be tested
against answers worked out by hand."""
from datetime import date, timedelta

import duckdb

COLUMNS = {
    "iso_code": "VARCHAR", "continent": "VARCHAR", "location": "VARCHAR", "date": "DATE",
    "total_cases": "BIGINT", "new_cases": "BIGINT", "total_deaths": "BIGINT", "new_deaths": "BIGINT",
    "total_vaccinations": "BIGINT", "people_vaccinated": "BIGINT", "people_fully_vaccinated": "BIGINT",
    "total_boosters": "BIGINT", "new_vaccinations": "BIGINT", "stringency_index": "DOUBLE",
    "population_density": "DOUBLE", "median_age": "DOUBLE", "aged_65_older": "DOUBLE", "aged_70_older": "DOUBLE",
    "gdp_per_capita": "DOUBLE", "cardiovasc_death_rate": "DOUBLE", "diabetes_prevalence": "DOUBLE",
    "hospital_beds_per_thousand": "DOUBLE", "life_expectancy": "DOUBLE", "human_development_index": "DOUBLE",
    "population": "BIGINT", "excess_mortality_cumulative_absolute": "DOUBLE",
    "excess_mortality_cumulative": "DOUBLE", "excess_mortality": "DOUBLE",
    "excess_mortality_cumulative_per_million": "DOUBLE",
}

START = date(2021, 1, 4)  # a Monday


def _row(iso, continent, location, d, population, **values):
    r = dict.fromkeys(COLUMNS)
    r.update(iso_code=iso, continent=continent, location=location, date=d, population=population,
             median_age=40.0, aged_65_older=15.0, gdp_per_capita=30000.0)
    r.update(values)
    return r


def build_fixture() -> duckdb.DuckDBPyConnection:
    rows = []
    # Country AAA: two weeks. Deaths reported on Sundays; vaccination reported
    # irregularly; one location-day split across two rows (as in the real file).
    deaths = {date(2021, 1, 10): 70, date(2021, 1, 17): 7}
    vacc = {date(2021, 1, 5): 100_000, date(2021, 1, 13): 300_000}
    excess = {date(2021, 1, 10): 500.0, date(2021, 1, 17): 650.0}
    for i in range(14):
        d = START + timedelta(days=i)
        if d == date(2021, 1, 13):  # the split duplicate
            rows.append(_row("AAA", "Europe", "Alpha", d, 1_000_000, new_cases=0, new_deaths=0))
            rows.append(_row("AAA", "Europe", "Alpha", d, 1_000_000, people_vaccinated=300_000,
                             total_vaccinations=300_000))
            continue
        rows.append(_row("AAA", "Europe", "Alpha", d, 1_000_000,
                         new_cases=deaths.get(d, 0) * 10, new_deaths=deaths.get(d, 0),
                         people_vaccinated=vacc.get(d), total_vaccinations=vacc.get(d),
                         excess_mortality_cumulative_per_million=excess.get(d),
                         excess_mortality_cumulative_absolute=excess[d] if d in excess else None))
    # World aggregate and a UK nation: must be typed and kept out of the facts
    for i in range(14):
        d = START + timedelta(days=i)
        w = deaths.get(d, 0)
        rows.append(_row("OWID_WRL", None, "World", d, 1_000_000, new_cases=w * 10, new_deaths=w))
        rows.append(_row("OWID_ENG", "Europe", "England", d, 500_000))

    con = duckdb.connect()
    con.execute("CREATE SCHEMA staging")
    cols = ", ".join(f"{k} {v}" for k, v in COLUMNS.items())
    con.execute(f"CREATE TABLE staging.owid_raw ({cols})")
    con.executemany(f"INSERT INTO staging.owid_raw VALUES ({', '.join(['?'] * len(COLUMNS))})",
                    [list(r[k] for k in COLUMNS) for r in rows])
    return con


def build_wave_fixture() -> duckdb.DuckDBPyConnection:
    """One country, 30 weeks: low, wave (weeks 4-8, 200/week), low, bigger wave (15-19, 300/week), low."""
    rows = []
    for week in range(30):
        weekly = 300 if 14 <= week <= 18 else 200 if 3 <= week <= 7 else 10
        for day in range(7):
            d = START + timedelta(days=7 * week + day)
            rows.append(_row("BBB", "Asia", "Beta", d, 2_000_000,
                             new_cases=0 if day < 6 else weekly * 10,
                             new_deaths=0 if day < 6 else weekly))
    con = duckdb.connect()
    con.execute("CREATE SCHEMA staging")
    cols = ", ".join(f"{k} {v}" for k, v in COLUMNS.items())
    con.execute(f"CREATE TABLE staging.owid_raw ({cols})")
    con.executemany(f"INSERT INTO staging.owid_raw VALUES ({', '.join(['?'] * len(COLUMNS))})",
                    [list(r[k] for k in COLUMNS) for r in rows])
    return con
