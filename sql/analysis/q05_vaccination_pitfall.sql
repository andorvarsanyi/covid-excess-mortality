/* Q05 · What share of each country is vaccinated? (and why my old query got it wrong)
   ---------------------------------------------------------------------------
   The popular tutorial query, which my original version of this project used:
       SUM(new_vaccinations) OVER (PARTITION BY location ORDER BY date) / population
   new_vaccinations counts DOSES, not people. With two doses plus boosters the
   "percent vaccinated" passes 100%. It is also biased the other way wherever
   daily dose counts are missing.
   Correct measure: people_vaccinated (people with >= 1 dose), a cumulative
   count, taken as of a date with an ASOF join (inside mart.country_snapshot).
   Technique: running SUM window, ASOF join, side-by-side comparison.
*/
WITH tutorial AS (
    SELECT iso_code,
           arg_max(rolling_doses, date) AS rolling_doses
    FROM (SELECT iso_code, date,
                 sum(new_vaccinations) OVER (PARTITION BY iso_code ORDER BY date) AS rolling_doses
          FROM core.country_day)
    GROUP BY iso_code
)
SELECT
    s.location,
    s.continent,
    s.population,
    round(100.0 * t.rolling_doses / s.population, 1)        AS tutorial_pct_vaccinated,
    round(s.first_dose_pct, 1)                              AS first_dose_pct,
    round(100.0 * t.rolling_doses / s.population - s.first_dose_pct, 1) AS error_pp,
    CASE
        WHEN 100.0 * t.rolling_doses / s.population > 100 THEN 'tutorial exceeds 100%'
        WHEN 100.0 * t.rolling_doses / s.population < s.first_dose_pct - 5 THEN 'tutorial undercounts (missing daily doses)'
        ELSE 'within 5 pp or above'
    END                                                     AS diagnosis
FROM mart.country_snapshot('2024-08-14') s
JOIN tutorial t USING (iso_code)
WHERE s.population >= 1000000
  AND t.rolling_doses IS NOT NULL
  AND s.first_dose_pct IS NOT NULL
ORDER BY tutorial_pct_vaccinated DESC, s.location;
