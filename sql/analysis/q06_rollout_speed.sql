/* Q06 · How fast did countries vaccinate?
   ---------------------------------------------------------------------------
   Business question: when did each country reach 50% and 70% of its population
                      with at least one dose?
   Technique:         conditional MIN (FILTER) to find threshold crossings,
                      date arithmetic, MEDIAN and COUNT as windows over the
                      continent.
   Pitfall avoided:   "days from the first reported dose" looks natural but is
                      wrong here: some series start months after the campaign
                      did (Ireland's begins in May 2021, at 36% coverage). Every
                      country is therefore measured from the same day, 8 Dec
                      2020, the first dose given outside a trial (UK).
   Caveat:            countries that never reached a threshold have NULL days.
*/
WITH crossings AS (
    SELECT
        iso_code,
        min(week_end) FILTER (WHERE first_dose_pct >= 50)    AS reached_50_week,
        min(week_end) FILTER (WHERE first_dose_pct >= 70)    AS reached_70_week,
        min(week_end) FILTER (WHERE people_vaccinated > 0)   AS first_reported_week,
        max(first_dose_pct)                                  AS max_first_dose_pct
    FROM core.country_week
    GROUP BY iso_code
)
SELECT
    l.location,
    l.continent,
    l.population,
    c.first_reported_week,
    c.reached_50_week,
    c.reached_70_week,
    c.reached_50_week - DATE '2020-12-08'                            AS days_to_50,
    c.reached_70_week - DATE '2020-12-08'                            AS days_to_70,
    round(least(c.max_first_dose_pct, 100), 1)                       AS final_first_dose_pct,
    median(c.reached_50_week - DATE '2020-12-08')
        OVER (PARTITION BY l.continent)                              AS continent_median_days_to_50,
    count(c.reached_50_week) OVER (PARTITION BY l.continent)         AS continent_n_reached_50,
    count(*)                 OVER (PARTITION BY l.continent)         AS continent_n
FROM crossings c
JOIN core.location l USING (iso_code)
WHERE l.population >= 1000000
  AND c.first_reported_week IS NOT NULL
ORDER BY days_to_50 NULLS LAST, l.location;
