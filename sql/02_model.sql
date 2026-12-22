/* =============================================================================
   02_model.sql — typed core schema and analytical layer
   -----------------------------------------------------------------------------
   staging.owid_raw  ──►  core.location        one row per location, static attributes
                     ──►  core.country_day     one row per country-day (countries only)
                     ──►  core.country_week    weekly grain, matching WHO's reporting
                     ──►  core.excess_mortality excess-death estimates (weekly/monthly)
                     ──►  core.period          pandemic phases used for grouping
   mart.country_snapshot(as_of)  table macro: everything known about each country
                                 at a given date (ASOF joins), used by SQL and Python

   Design decisions, each one tested in 03_data_quality.sql:
   * The file mixes countries with aggregates (World, continents, income groups,
     EU) and with the four UK nations. Summing over "continent IS NOT NULL", the
     usual tutorial filter, keeps England, Scotland, Wales and Northern Ireland,
     which double-counts 67 million people. Locations are therefore typed
     explicitly: country / subnational / aggregate.
   * WHO reports cases and deaths weekly: every non-zero value sits on a Sunday.
     Daily rows are mostly zeros, so trends are analysed at weekly grain.
   * 7,770 location-days appear twice in the source, split across two partial
     rows. They are merged, after checking that the twins never disagree.
   * Vaccination counts are cumulative and reported irregularly. They are carried
     forward (LOCF) with last_value(... IGNORE NULLS), never summed from daily doses.
   ========================================================================== */

CREATE SCHEMA IF NOT EXISTS core;
CREATE SCHEMA IF NOT EXISTS mart;

DROP TABLE IF EXISTS core.country_week;
DROP TABLE IF EXISTS core.excess_mortality;
DROP TABLE IF EXISTS core.country_day;
DROP TABLE IF EXISTS core.location;
DROP TABLE IF EXISTS core.period;

-- ---------------------------------------------------------------------------
-- 1. Location dimension
-- ---------------------------------------------------------------------------
CREATE TABLE core.location (
    iso_code                VARCHAR PRIMARY KEY,
    location                VARCHAR NOT NULL,
    continent               VARCHAR,
    location_type           VARCHAR NOT NULL
                            CHECK (location_type IN ('country', 'subnational', 'aggregate')),
    population              BIGINT  CHECK (population > 0),
    population_density      DOUBLE,
    median_age              DOUBLE,
    aged_65_older           DOUBLE  CHECK (aged_65_older BETWEEN 0 AND 100),
    aged_70_older           DOUBLE,
    gdp_per_capita          DOUBLE,
    human_development_index DOUBLE  CHECK (human_development_index BETWEEN 0 AND 1),
    life_expectancy         DOUBLE,
    diabetes_prevalence     DOUBLE,
    cardiovasc_death_rate   DOUBLE,
    hospital_beds_per_thousand DOUBLE
);

INSERT INTO core.location
SELECT
    iso_code,
    any_value(location),
    any_value(continent),
    CASE
        WHEN iso_code IN ('OWID_ENG', 'OWID_SCT', 'OWID_WLS', 'OWID_NIR') THEN 'subnational'
        WHEN iso_code LIKE 'OWID_%' AND any_value(continent) IS NULL      THEN 'aggregate'
        ELSE 'country'
    END,
    max(population),
    max(population_density),
    max(median_age),
    max(aged_65_older),
    max(aged_70_older),
    max(gdp_per_capita),
    max(human_development_index),
    max(life_expectancy),
    max(diabetes_prevalence),
    max(cardiovasc_death_rate),
    max(hospital_beds_per_thousand)
FROM staging.owid_raw
GROUP BY iso_code;          -- attributes are constant per location (checked in 03)

-- ---------------------------------------------------------------------------
-- 2. Country-day fact table (countries and territories only)
-- ---------------------------------------------------------------------------
CREATE TABLE core.country_day (
    iso_code                  VARCHAR NOT NULL REFERENCES core.location (iso_code),
    date                      DATE    NOT NULL,
    new_cases                 BIGINT  CHECK (new_cases  >= 0),
    new_deaths                BIGINT  CHECK (new_deaths >= 0),
    total_cases               BIGINT,
    total_deaths              BIGINT,
    total_vaccinations        BIGINT,          -- doses administered (cumulative)
    new_vaccinations          BIGINT,          -- doses administered that day
    people_vaccinated         BIGINT,          -- people with at least one dose (cumulative)
    people_fully_vaccinated   BIGINT,
    total_boosters            BIGINT,
    stringency_index          DOUBLE  CHECK (stringency_index BETWEEN 0 AND 100),
    PRIMARY KEY (iso_code, date)
);

-- The source holds 7,770 duplicated location-days (East Timor, Faroe Islands and
-- some aggregates): one row carries cases/deaths, its twin carries vaccinations
-- and stringency. No column ever holds two different non-null values for the
-- same key (checked in 03), so the twins are merged with max() per column.
INSERT INTO core.country_day
SELECT r.iso_code, r.date,
       max(r.new_cases), max(r.new_deaths), max(r.total_cases), max(r.total_deaths),
       max(r.total_vaccinations), max(r.new_vaccinations), max(r.people_vaccinated),
       max(r.people_fully_vaccinated), max(r.total_boosters), max(r.stringency_index)
FROM staging.owid_raw r
JOIN core.location l USING (iso_code)
WHERE l.location_type = 'country'
GROUP BY r.iso_code, r.date;

-- ---------------------------------------------------------------------------
-- 3. Excess mortality (OWID / World Mortality Dataset, weekly or monthly series)
-- ---------------------------------------------------------------------------
CREATE TABLE core.excess_mortality (
    iso_code                    VARCHAR NOT NULL REFERENCES core.location (iso_code),
    date                        DATE    NOT NULL,
    p_score                     DOUBLE,   -- % above expected deaths in that period
    excess_cum_deaths           DOUBLE,   -- cumulative excess deaths since 2020-01-01
    excess_cum_per_million      DOUBLE,
    PRIMARY KEY (iso_code, date)
);

INSERT INTO core.excess_mortality
SELECT r.iso_code, r.date, max(r.excess_mortality),
       max(r.excess_mortality_cumulative_absolute), max(r.excess_mortality_cumulative_per_million)
FROM staging.owid_raw r
JOIN core.location l USING (iso_code)
WHERE l.location_type = 'country'
  AND r.excess_mortality_cumulative_per_million IS NOT NULL
GROUP BY r.iso_code, r.date;

-- ---------------------------------------------------------------------------
-- 4. Pandemic phases (global, approximate; used for grouping only)
-- ---------------------------------------------------------------------------
CREATE TABLE core.period (
    period_id   INTEGER PRIMARY KEY,
    period_name VARCHAR NOT NULL,
    start_date  DATE    NOT NULL,
    end_date    DATE    NOT NULL,
    CHECK (end_date >= start_date)
);

INSERT INTO core.period VALUES
    (1, '1 Pre-vaccine (2020)',          DATE '2020-01-01', DATE '2020-12-31'),
    (2, '2 Roll-out (H1 2021)',          DATE '2021-01-01', DATE '2021-06-30'),
    (3, '3 Delta (H2 2021)',             DATE '2021-07-01', DATE '2021-12-31'),
    (4, '4 Omicron (2022)',              DATE '2022-01-01', DATE '2022-12-31'),
    (5, '5 Endemic (2023 to Aug 2024)',  DATE '2023-01-01', DATE '2024-08-18');  -- to the Sunday closing the last (partial) week

-- ---------------------------------------------------------------------------
-- 5. Weekly grain. WHO publishes weekly; the ISO week (Mon–Sun) containing the
--    Sunday report equals the reporting week. Cumulative vaccination counts are
--    carried forward from the last report on or before the end of the week.
-- ---------------------------------------------------------------------------
CREATE TABLE core.country_week AS
WITH day_locf AS (
    SELECT
        d.*,
        CAST(date_trunc('week', d.date) AS DATE)                      AS week_start,
        last_value(d.people_vaccinated       IGNORE NULLS) OVER w     AS people_vaccinated_locf,
        last_value(d.people_fully_vaccinated IGNORE NULLS) OVER w     AS people_fully_vaccinated_locf,
        last_value(d.total_boosters          IGNORE NULLS) OVER w     AS total_boosters_locf
    FROM core.country_day d
    WINDOW w AS (PARTITION BY d.iso_code ORDER BY d.date
                 ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
)
SELECT
    dl.iso_code,
    dl.week_start,
    dl.week_start + 6                                                    AS week_end,
    count(*)                                                             AS n_days,
    sum(dl.new_cases)                                                    AS cases,
    sum(dl.new_deaths)                                                   AS deaths,
    1e6 * sum(dl.new_deaths) / any_value(l.population)                   AS deaths_per_million,
    arg_max(dl.people_vaccinated_locf,       dl.date)                    AS people_vaccinated,
    arg_max(dl.people_fully_vaccinated_locf, dl.date)                    AS people_fully_vaccinated,
    arg_max(dl.total_boosters_locf,          dl.date)                    AS total_boosters,
    100.0 * arg_max(dl.people_vaccinated_locf, dl.date)
          / any_value(l.population)                                      AS first_dose_pct,
    avg(dl.stringency_index)                                             AS stringency_index
FROM day_locf dl
JOIN core.location l USING (iso_code)
GROUP BY dl.iso_code, dl.week_start;

ALTER TABLE core.country_week ADD PRIMARY KEY (iso_code, week_start);

-- ---------------------------------------------------------------------------
-- 6. mart.country_snapshot(as_of): one row per country with everything known
--    on a given date. ASOF joins pick the latest observation on or before the
--    cut-off, so series reported weekly, monthly or irregularly line up.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE MACRO mart.country_snapshot(as_of) AS TABLE
WITH cal AS (
    SELECT iso_code, CAST(as_of AS DATE) AS as_of_date
    FROM core.location
    WHERE location_type = 'country'
),
excess AS (
    SELECT c.iso_code, e.date AS excess_date, e.excess_cum_deaths, e.excess_cum_per_million
    FROM cal c
    ASOF LEFT JOIN core.excess_mortality e
           ON c.iso_code = e.iso_code AND c.as_of_date >= e.date
),
vax AS (
    SELECT c.iso_code, v.date AS vax_date, v.people_vaccinated
    FROM cal c
    ASOF LEFT JOIN (SELECT iso_code, date, people_vaccinated
                    FROM core.country_day
                    WHERE people_vaccinated IS NOT NULL) v
           ON c.iso_code = v.iso_code AND c.as_of_date >= v.date
),
full_vax AS (
    SELECT c.iso_code, f.date AS full_vax_date, f.people_fully_vaccinated
    FROM cal c
    ASOF LEFT JOIN (SELECT iso_code, date, people_fully_vaccinated
                    FROM core.country_day
                    WHERE people_fully_vaccinated IS NOT NULL) f
           ON c.iso_code = f.iso_code AND c.as_of_date >= f.date
),
reported AS (
    SELECT iso_code, sum(new_deaths) AS reported_deaths, sum(new_cases) AS reported_cases
    FROM core.country_day
    WHERE date <= CAST(as_of AS DATE)
    GROUP BY iso_code
)
SELECT
    l.iso_code, l.location, l.continent, l.population,
    l.median_age, l.aged_65_older, l.gdp_per_capita, l.human_development_index,
    l.diabetes_prevalence, l.hospital_beds_per_thousand,
    CAST(as_of AS DATE)                                       AS as_of_date,
    r.reported_cases,
    r.reported_deaths,
    1e6 * r.reported_deaths / l.population                    AS reported_deaths_per_million,
    x.excess_date,
    x.excess_cum_deaths,
    x.excess_cum_per_million,
    -- an excess estimate counts as current only if it is at most 31 days old
    (CAST(as_of AS DATE) - x.excess_date) <= 31               AS excess_is_current,
    -- the same 31-day freshness rule applies to vaccination readings
    v.vax_date,
    (CAST(as_of AS DATE) - v.vax_date) <= 31                  AS vax_is_current,
    100.0 * v.people_vaccinated / l.population                AS first_dose_pct,
    fv.full_vax_date,
    (CAST(as_of AS DATE) - fv.full_vax_date) <= 31            AS full_vax_is_current,
    100.0 * fv.people_fully_vaccinated / l.population         AS full_vax_pct
FROM core.location l
JOIN cal       c USING (iso_code)
LEFT JOIN reported r USING (iso_code)
LEFT JOIN excess   x USING (iso_code)
LEFT JOIN vax      v USING (iso_code)
LEFT JOIN full_vax fv USING (iso_code);

-- ---------------------------------------------------------------------------
-- 7. mart.excess_panel: the cross-country panel shared by SQL (q09, q10) and
--    Python. Countries with >= 1 million people and an excess-mortality
--    estimate that is current at every cut-off used. A vaccination reading
--    more than 31 days older than the cut-off is set to NULL (not carried
--    forward), so stale coverage never enters the regression; the raw value
--    and its date stay available for the sensitivity check.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW mart.excess_panel AS
SELECT
    d22.iso_code, d22.location, d22.continent, d22.population,
    d22.median_age, d22.aged_65_older, d22.gdp_per_capita,
    d22.human_development_index, d22.diabetes_prevalence, d22.hospital_beds_per_thousand,
    -- vaccination coverage (share of people with at least one dose / fully vaccinated)
    CASE WHEN j21.vax_is_current THEN j21.first_dose_pct END  AS first_dose_pct_jun21,
    CASE WHEN s21.vax_is_current THEN s21.first_dose_pct END  AS first_dose_pct_sep21,
    CASE WHEN j21.full_vax_is_current THEN j21.full_vax_pct END AS full_vax_pct_jun21,
    j21.first_dose_pct                                        AS first_dose_pct_jun21_incl_stale,
    j21.as_of_date - j21.vax_date                             AS vax_age_days_jun21,
    s21.as_of_date - s21.vax_date                             AS vax_age_days_sep21,
    -- cumulative excess deaths per million since 2020-01-01
    j21.excess_cum_per_million                                AS excess_pm_to_jun21,
    s21.excess_cum_per_million                                AS excess_pm_to_sep21,
    d22.excess_cum_per_million                                AS excess_pm_to_dec22,
    d22.excess_cum_per_million - j21.excess_cum_per_million   AS excess_pm_jul21_dec22,
    d22.excess_cum_per_million - s21.excess_cum_per_million   AS excess_pm_oct21_dec22,
    -- officially reported COVID-19 deaths
    j21.reported_deaths_per_million                           AS reported_pm_to_jun21,
    d22.reported_deaths_per_million                           AS reported_pm_to_dec22,
    d22.excess_cum_deaths                                     AS excess_deaths_to_dec22,
    d22.reported_deaths                                       AS reported_deaths_to_dec22
FROM mart.country_snapshot('2022-12-31') d22
JOIN mart.country_snapshot('2021-06-30') j21 USING (iso_code)
JOIN mart.country_snapshot('2021-09-30') s21 USING (iso_code)
WHERE d22.population >= 1000000
  AND d22.excess_is_current
  AND j21.excess_is_current
  AND s21.excess_is_current;
