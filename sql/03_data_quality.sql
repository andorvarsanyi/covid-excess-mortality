/* =============================================================================
   03_data_quality.sql — automated data-quality checks
   -----------------------------------------------------------------------------
   Creates dq.check_results: one row per check.
     severity = 'error' : an assumption the analysis depends on. Must pass (CI fails otherwise).
     severity = 'info'  : a property of the source worth knowing; reported, not enforced.
   ========================================================================== */

CREATE SCHEMA IF NOT EXISTS dq;

CREATE OR REPLACE VIEW dq.check_results AS
WITH
-- 1. every staging row is classified exactly once
completeness AS (
    SELECT 'completeness: every source row is typed as country, subnational or aggregate' AS check_name,
           'error' AS severity,
           abs((SELECT count(*) FROM staging.owid_raw)
             - (SELECT count(*) FROM staging.owid_raw r JOIN core.location l USING (iso_code))) AS n_failing,
           (SELECT count(*) FROM staging.owid_raw)::VARCHAR || ' source rows' AS detail
),
-- 2. duplicated keys in the source never disagree, in ANY column (so merging them is safe)
dup_cells AS (
    SELECT iso_code, date, col, count(DISTINCT val) AS n_values
    FROM (
        UNPIVOT (
            SELECT iso_code, date, COLUMNS(* EXCLUDE (iso_code, date))::VARCHAR
            FROM staging.owid_raw
            WHERE (iso_code, date) IN (SELECT (iso_code, date) FROM staging.owid_raw
                                       GROUP BY iso_code, date HAVING count(*) > 1)
        )
        ON COLUMNS(* EXCLUDE (iso_code, date)) INTO NAME col VALUE val      -- NULLs are dropped
    )
    GROUP BY iso_code, date, col
),
dup_conflict AS (
    SELECT 'duplicates: duplicated location-days never hold conflicting values in any column' AS check_name,
           'error' AS severity,
           count(*) FILTER (WHERE n_values > 1) AS n_failing,
           (SELECT count(*) FROM (SELECT 1 FROM staging.owid_raw GROUP BY iso_code, date HAVING count(*) > 1))::VARCHAR
               || ' duplicated location-days merged' AS detail
    FROM dup_cells
),
-- 3. every attribute loaded into core.location is constant per location
static_attr AS (
    SELECT 'static attributes: every location-level attribute is constant per location' AS check_name,
           'error' AS severity,
           count(*) FILTER (WHERE n_values > 1) AS n_failing,
           'location-attribute pairs with more than one distinct value' AS detail
    FROM (
        SELECT iso_code, col, count(DISTINCT val) AS n_values
        FROM (UNPIVOT (SELECT iso_code,
                              location::VARCHAR AS location, continent::VARCHAR AS continent,
                              population::VARCHAR AS population, population_density::VARCHAR AS population_density,
                              median_age::VARCHAR AS median_age, aged_65_older::VARCHAR AS aged_65_older,
                              aged_70_older::VARCHAR AS aged_70_older, gdp_per_capita::VARCHAR AS gdp_per_capita,
                              human_development_index::VARCHAR AS human_development_index,
                              life_expectancy::VARCHAR AS life_expectancy,
                              diabetes_prevalence::VARCHAR AS diabetes_prevalence,
                              cardiovasc_death_rate::VARCHAR AS cardiovasc_death_rate,
                              hospital_beds_per_thousand::VARCHAR AS hospital_beds_per_thousand
                       FROM staging.owid_raw)
              ON COLUMNS(* EXCLUDE (iso_code)) INTO NAME col VALUE val)
        GROUP BY iso_code, col
    )
),
-- 4. country deaths and cases add up to the World aggregate
world AS (
    SELECT sum(new_deaths) AS deaths, sum(new_cases) AS cases, max(population) AS population
    FROM staging.owid_raw WHERE iso_code = 'OWID_WRL'
),
countries AS (
    SELECT sum(new_deaths) AS deaths, sum(new_cases) AS cases FROM core.country_day
),
reconcile AS (
    SELECT 'reconciliation: country deaths and cases sum to the World row' AS check_name,
           'error' AS severity,
           abs(c.deaths - w.deaths) + abs(c.cases - w.cases) AS n_failing,
           format('{:,} deaths, {:,} cases', c.deaths::BIGINT, c.cases::BIGINT) AS detail
    FROM countries c, world w
),
-- 5. population of typed countries matches World; the tutorial filter does not
pop AS (
    SELECT (SELECT sum(population) FROM core.location WHERE location_type = 'country')         AS typed,
           (SELECT sum(population) FROM core.location WHERE continent IS NOT NULL)            AS tutorial_filter,
           (SELECT population FROM world)                                                     AS world
),
pop_check AS (
    SELECT 'reconciliation: country populations sum to World within 0.5%' AS check_name,
           'error' AS severity,
           (abs(typed / world - 1) > 0.005)::INT AS n_failing,
           format('typed countries {:+.2f}% vs World; "continent IS NOT NULL" filter {:+.2f}% (UK nations counted twice)',
                  100 * (typed / world - 1), 100 * (tutorial_filter / world - 1)) AS detail
    FROM pop
),
-- 6. WHO weekly cadence: every non-zero case/death value is on a Sunday
cadence AS (
    SELECT 'cadence: all non-zero cases and deaths are reported on Sundays' AS check_name,
           'error' AS severity,
           count(*) FILTER (WHERE dayofweek(date) <> 0) AS n_failing,
           format('{:.1f}% of country-days carry no new deaths',
                  100.0 * (SELECT count(*) FROM core.country_day WHERE coalesce(new_deaths, 0) = 0)
                        / (SELECT count(*) FROM core.country_day)) AS detail
    FROM core.country_day
    WHERE new_cases > 0 OR new_deaths > 0
),
-- 7. weekly table loses nothing
weekly AS (
    SELECT 'weekly grain: weekly totals equal daily totals' AS check_name,
           'error' AS severity,
           abs((SELECT sum(deaths) FROM core.country_week) - (SELECT sum(new_deaths) FROM core.country_day))
         + abs((SELECT sum(cases)  FROM core.country_week) - (SELECT sum(new_cases)  FROM core.country_day)) AS n_failing,
           (SELECT count(*) FROM core.country_week)::VARCHAR || ' country-weeks' AS detail
),
-- 8. aggregates and UK nations are out of the fact tables
scope AS (
    SELECT 'scope: no aggregate or subnational rows in core.country_day' AS check_name,
           'error' AS severity,
           count(*) AS n_failing,
           '' AS detail
    FROM core.country_day d JOIN core.location l USING (iso_code)
    WHERE l.location_type <> 'country'
),
-- 9. snapshot macro returns one row per country
snapshot AS (
    SELECT 'mart: country_snapshot() returns exactly one row per country' AS check_name,
           'error' AS severity,
           abs((SELECT count(*) FROM mart.country_snapshot('2022-12-31'))
             - (SELECT count(*) FROM core.location WHERE location_type = 'country')) AS n_failing,
           '' AS detail
),
-- 10. INFO: cumulative totals vs running sum of new deaths (OWID clips negative revisions)
running AS (
    SELECT iso_code, max(abs(total_deaths - run)) AS gap
    FROM (SELECT iso_code, total_deaths,
                 sum(coalesce(new_deaths, 0)) OVER (PARTITION BY iso_code ORDER BY date) AS run
          FROM core.country_day)
    GROUP BY iso_code
),
running_info AS (
    SELECT 'info: total_deaths differs from the running sum of new_deaths' AS check_name,
           'info' AS severity,
           count(*) FILTER (WHERE gap > 0) AS n_failing,
           format('countries affected; largest gap {} deaths (negative WHO revisions clipped to 0)',
                  max(gap)::BIGINT) AS detail
    FROM running
),
-- 11. INFO: first-dose counts above population (non-residents, population estimates)
over_100 AS (
    SELECT 'info: people_vaccinated exceeds population at some point' AS check_name,
           'info' AS severity,
           count(DISTINCT d.iso_code) AS n_failing,
           string_agg(DISTINCT l.location, ', ' ORDER BY l.location) AS detail
    FROM core.country_day d JOIN core.location l USING (iso_code)
    WHERE d.people_vaccinated > l.population
),
-- 12. INFO: cumulative first-dose counts that fall (revisions)
non_monotone AS (
    SELECT 'info: people_vaccinated decreases between two reports' AS check_name,
           'info' AS severity,
           count(*) AS n_failing,
           'country-days with a downward revision' AS detail
    FROM (SELECT people_vaccinated,
                 lag(people_vaccinated) OVER (PARTITION BY iso_code ORDER BY date) AS prev
          FROM core.country_day WHERE people_vaccinated IS NOT NULL)
    WHERE people_vaccinated < prev
),
-- 13. INFO: excess-mortality coverage at the analysis cut-off
excess_cov AS (
    SELECT 'info: countries whose latest excess-mortality estimate is stale (> 31 days) at 2022-12-31' AS check_name,
           'info' AS severity,
           count(*) FILTER (WHERE excess_date IS NOT NULL AND NOT excess_is_current) AS n_failing,
           format('{} of {} countries with any estimate are current',
                  count(*) FILTER (WHERE excess_is_current),
                  count(*) FILTER (WHERE excess_date IS NOT NULL)) AS detail
    FROM mart.country_snapshot('2022-12-31')
),
-- 14. INFO: vaccination readings too old to use at the regression cut-offs
stale_vax AS (
    SELECT 'info: panel countries whose vaccination reading is > 31 days old (excluded from the regression)' AS check_name,
           'info' AS severity,
           count(*) FILTER (WHERE vax_age_days_jun21 > 31 OR vax_age_days_sep21 > 31) AS n_failing,
           coalesce(string_agg(location || ' (' || vax_age_days_jun21 || ' / ' || vax_age_days_sep21 || ' days)', ', '
                               ORDER BY location) FILTER (WHERE vax_age_days_jun21 > 31 OR vax_age_days_sep21 > 31), '')
               || ' [age at 30 Jun / 30 Sep 2021]' AS detail
    FROM mart.excess_panel
)
SELECT row_number() OVER () AS check_id, check_name, severity,
       CAST(n_failing AS BIGINT) AS n_failing,
       (severity = 'info' OR n_failing = 0) AS passed,
       detail
FROM (
SELECT * FROM completeness  UNION ALL
SELECT * FROM dup_conflict  UNION ALL
SELECT * FROM static_attr   UNION ALL
SELECT * FROM reconcile     UNION ALL
SELECT * FROM pop_check     UNION ALL
SELECT * FROM cadence       UNION ALL
SELECT * FROM weekly        UNION ALL
SELECT * FROM scope         UNION ALL
SELECT * FROM snapshot      UNION ALL
SELECT * FROM running_info  UNION ALL
SELECT * FROM over_100      UNION ALL
SELECT * FROM non_monotone  UNION ALL
SELECT * FROM excess_cov    UNION ALL
SELECT * FROM stale_vax
);
