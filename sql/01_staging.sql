/* =============================================================================
   01_staging.sql — land the raw OWID file unchanged
   -----------------------------------------------------------------------------
   The Our World in Data COVID-19 file is loaded as-is into a staging schema.
   Nothing is filtered or renamed here, so every later step can be reconciled
   back to the source (see 03_data_quality.sql, check "completeness").

   Run from the repository root:
       duckdb data/covid.duckdb < sql/01_staging.sql
   ========================================================================== */

CREATE SCHEMA IF NOT EXISTS staging;

CREATE OR REPLACE TABLE staging.owid_raw AS
SELECT *
FROM read_csv(
        'data/raw/owid-covid-data.csv.gz',
        header      = true,
        sample_size = -1          -- scan the whole file before choosing types
     );

-- Typed check of the grain: one row per location and day (enforced in 03).
COMMENT ON TABLE staging.owid_raw IS
    'OWID COVID-19 dataset, 2020-01-01 to 2024-08-14, one row per location-day, unmodified';
