"""Integration tests on the full database built from the real OWID file."""


def test_all_error_level_checks_pass(con):
    failed = con.execute("SELECT check_name, n_failing, detail FROM dq.check_results "
                         "WHERE severity = 'error' AND NOT passed").fetchall()
    assert failed == [], failed


def test_grain_is_unique(con):
    dupes = con.execute("SELECT count(*) FROM (SELECT iso_code, date FROM core.country_day "
                        "GROUP BY ALL HAVING count(*) > 1)").fetchone()[0]
    assert dupes == 0


def test_uk_nations_not_double_counted(con):
    n = con.execute("SELECT count(*) FROM core.location WHERE location_type = 'country' "
                    "AND location IN ('England', 'Scotland', 'Wales', 'Northern Ireland')").fetchone()[0]
    assert n == 0


def test_excess_panel_one_row_per_country(con):
    n, k = con.execute("SELECT count(*), count(DISTINCT iso_code) FROM mart.excess_panel").fetchone()
    assert n == k > 50


def test_every_analysis_query_runs(con):
    from covidsql import db
    for f in db.analysis_files():
        df = db.run_file(con, f)
        assert df is not None and len(df) > 0, f.name


def test_every_country_week_falls_in_exactly_one_period(con):
    """Guards the range join in q02/q03/q08: no week may be silently dropped (e.g. the final partial week)."""
    n_weeks = con.execute("SELECT count(*) FROM core.country_week").fetchone()[0]
    n_joined = con.execute("SELECT count(*) FROM core.country_week w JOIN core.period p "
                           "ON w.week_end BETWEEN p.start_date AND p.end_date").fetchone()[0]
    assert n_joined == n_weeks


def test_no_stale_vaccination_reading_enters_the_panel(con):
    n = con.execute("SELECT count(*) FROM mart.excess_panel "
                    "WHERE (first_dose_pct_jun21 IS NOT NULL AND vax_age_days_jun21 > 31) "
                    "   OR (first_dose_pct_sep21 IS NOT NULL AND vax_age_days_sep21 > 31)").fetchone()[0]
    assert n == 0
