/* Q02 · How did the pandemic evolve week by week?
   ---------------------------------------------------------------------------
   Business question: when were the deadliest weeks, and how fast did deaths
                      rise and fall?
   Technique:         window functions over an aggregate: rolling 4-week mean
                      (ROWS frame), week-on-week change (LAG), running total,
                      range join to the period table.
*/
WITH world_week AS (
    SELECT week_start, week_end,
           sum(cases)  AS cases,
           sum(deaths) AS deaths
    FROM core.country_week
    GROUP BY week_start, week_end
)
SELECT
    w.week_start,
    w.week_end,
    p.period_name,
    w.cases,
    w.deaths,
    round(avg(w.deaths) OVER (ORDER BY w.week_start
                              ROWS BETWEEN 3 PRECEDING AND CURRENT ROW))          AS deaths_4wk_avg,
    round(100.0 * (w.deaths / nullif(lag(w.deaths) OVER (ORDER BY w.week_start), 0) - 1), 1)
                                                                                  AS deaths_wow_pct,
    sum(w.deaths) OVER (ORDER BY w.week_start)                                    AS cumulative_deaths,
    rank() OVER (ORDER BY w.deaths DESC)                                          AS deadliest_week_rank
FROM world_week w
JOIN core.period p
  ON w.week_end BETWEEN p.start_date AND p.end_date     -- the Sunday report date decides the period
ORDER BY w.week_start;
