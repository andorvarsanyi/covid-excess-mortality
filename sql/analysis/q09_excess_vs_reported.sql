/* Q09 · How many deaths did official COVID-19 counts miss?
   ---------------------------------------------------------------------------
   Business question: reported COVID deaths depend on testing and certification.
                      Excess mortality (deaths above the expected level from
                      pre-pandemic trends) captures the full toll. How far
                      apart are the two, and does the country ranking change?
   Window:            2020-01-01 to 2022-12-31 (three full years, best coverage).
   Technique:         mart.excess_panel (ASOF-joined snapshots), ratio
                      classification with CASE, two RANKs and the rank shift.
*/
SELECT
    location,
    continent,
    round(reported_pm_to_dec22)                                       AS reported_deaths_per_million,
    round(excess_pm_to_dec22)                                         AS excess_deaths_per_million,
    round(excess_pm_to_dec22 / nullif(reported_pm_to_dec22, 0), 2)    AS excess_to_reported_ratio,
    CASE
        WHEN reported_pm_to_dec22 IS NULL OR reported_pm_to_dec22 = 0 THEN 'no reported deaths'
        WHEN excess_pm_to_dec22 <= reported_pm_to_dec22               THEN 'reported >= excess'
        WHEN excess_pm_to_dec22 <= 2 * reported_pm_to_dec22           THEN 'excess up to 2x reported'
        WHEN excess_pm_to_dec22 <= 5 * reported_pm_to_dec22           THEN 'excess 2x to 5x reported'
        ELSE 'excess more than 5x reported'
    END                                                               AS gap_class,
    rank() OVER (ORDER BY reported_pm_to_dec22 DESC NULLS LAST)       AS rank_reported,
    rank() OVER (ORDER BY excess_pm_to_dec22 DESC)                    AS rank_excess,
    rank() OVER (ORDER BY reported_pm_to_dec22 DESC NULLS LAST)
  - rank() OVER (ORDER BY excess_pm_to_dec22 DESC)                    AS places_moved_up,
    round(excess_deaths_to_dec22)                                     AS excess_deaths,
    reported_deaths_to_dec22                                          AS reported_deaths
FROM mart.excess_panel
ORDER BY excess_deaths_per_million DESC;
