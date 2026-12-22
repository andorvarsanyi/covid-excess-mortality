/* Q07 · How many distinct waves did each country go through?
   ---------------------------------------------------------------------------
   Business question: was COVID one long event or a series of waves, and which
                      wave was the deadliest in each country?
   Technique:         gaps-and-islands. A week is "in a wave" when the centred
                      3-week mean of deaths per million is at least 25% of the
                      country's own peak. Consecutive wave weeks form an island
                      (row_number difference trick); islands of >= 3 weeks
                      count as waves. QUALIFY keeps the top wave per country.
   Scope:             countries with >= 1 million people and >= 1,000 reported
                      deaths, so that weekly counts are not dominated by noise.
*/
WITH eligible AS (
    SELECT iso_code
    FROM core.country_week JOIN core.location USING (iso_code)
    WHERE population >= 1000000
    GROUP BY iso_code
    HAVING sum(deaths) >= 1000
),
smoothed AS (
    SELECT w.iso_code, w.week_start, w.deaths,
           avg(w.deaths_per_million) OVER (PARTITION BY w.iso_code ORDER BY w.week_start
                                           ROWS BETWEEN 1 PRECEDING AND 1 FOLLOWING) AS dpm_3wk
    FROM core.country_week w
    JOIN eligible USING (iso_code)
),
flagged AS (
    SELECT *,
           dpm_3wk >= 0.25 * max(dpm_3wk) OVER (PARTITION BY iso_code)
           AND dpm_3wk > 0                                                  AS in_wave
    FROM smoothed
),
islands AS (
    SELECT *,
           row_number() OVER (PARTITION BY iso_code ORDER BY week_start)
         - row_number() OVER (PARTITION BY iso_code, in_wave ORDER BY week_start) AS island_id
    FROM flagged
),
waves AS (
    SELECT iso_code, island_id,
           min(week_start)            AS wave_start,
           max(week_start) + 6        AS wave_end,
           count(*)                   AS weeks,
           sum(deaths)                AS wave_deaths,
           max(dpm_3wk)               AS peak_dpm_3wk
    FROM islands
    WHERE in_wave
    GROUP BY iso_code, island_id
    HAVING count(*) >= 3
),
numbered AS (
    SELECT w.*,
           row_number() OVER (PARTITION BY iso_code ORDER BY wave_start)            AS wave_no,
           count(*)     OVER (PARTITION BY iso_code)                                AS n_waves,
           round(100.0 * wave_deaths / sum(wave_deaths) OVER (PARTITION BY iso_code), 1)
                                                                                   AS pct_of_wave_deaths
    FROM waves w
)
SELECT l.location, l.continent, n.n_waves, n.wave_no AS deadliest_wave_no,
       n.wave_start, n.wave_end, n.weeks, n.wave_deaths,
       round(n.peak_dpm_3wk, 1) AS peak_weekly_deaths_per_million,
       n.pct_of_wave_deaths,
       p.period_name           AS deadliest_wave_period
FROM numbered n
JOIN core.location l USING (iso_code)
JOIN core.period   p ON n.wave_start + CAST((n.wave_end - n.wave_start) / 2 AS INTEGER)   -- wave midpoint
                      BETWEEN p.start_date AND p.end_date
QUALIFY row_number() OVER (PARTITION BY n.iso_code ORDER BY n.wave_deaths DESC) = 1
ORDER BY n.n_waves DESC, l.location;
