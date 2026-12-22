/* Q01 · How is the data actually reported?
   ---------------------------------------------------------------------------
   Business question: can daily rows be read as daily events?
   Technique:         FILTER aggregates, dayname(), ordering Monday-first.
   Finding:           every non-zero case and death count falls on a Sunday:
                      the WHO publishes weekly. Daily charts would show a
                      saw-tooth of zeros, so all trends use core.country_week.
*/
SELECT
    dayname(date)                                                     AS weekday,
    count(*)                                                          AS country_days,
    count(*) FILTER (WHERE new_deaths > 0)                            AS days_with_deaths,
    count(*) FILTER (WHERE new_cases  > 0)                            AS days_with_cases,
    round(100.0 * count(*) FILTER (WHERE new_deaths > 0) / count(*), 1) AS pct_days_with_deaths,
    sum(new_deaths)                                                   AS deaths_reported
FROM core.country_day
GROUP BY dayname(date), dayofweek(date)
ORDER BY (dayofweek(date) + 6) % 7;      -- Monday first
