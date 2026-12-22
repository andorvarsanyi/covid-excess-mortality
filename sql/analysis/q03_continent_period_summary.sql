/* Q03 · Where and when did reported deaths concentrate?
   ---------------------------------------------------------------------------
   Business question: how does each continent's share of deaths compare with
                      its share of the world population, overall and by phase?
   Technique:         GROUPING SETS with grouping() labels for subtotals,
                      window share-of-total, separate population CTE so the
                      denominator is never double counted.
*/
WITH pop AS (
    SELECT continent, sum(population) AS population
    FROM core.location
    WHERE location_type = 'country'
    GROUP BY continent
),
facts AS (
    SELECT l.continent, p.period_name, w.deaths, w.cases
    FROM core.country_week w
    JOIN core.location l USING (iso_code)
    JOIN core.period   p ON w.week_end BETWEEN p.start_date AND p.end_date
),
cube AS (
    SELECT
        CASE WHEN grouping(continent)   = 1 THEN 'World'       ELSE continent   END AS continent,
        CASE WHEN grouping(period_name) = 1 THEN 'All periods' ELSE period_name END AS period,
        sum(deaths) AS deaths,
        sum(cases)  AS cases
    FROM facts
    GROUP BY GROUPING SETS ((continent, period_name), (continent), (period_name), ())
)
SELECT
    c.continent,
    c.period,
    c.deaths,
    c.cases,
    round(1e6 * c.deaths / coalesce(p.population, (SELECT sum(population) FROM pop)), 1) AS deaths_per_million,
    round(100.0 * c.deaths / nullif(c.cases, 0), 2)                                       AS reported_cfr_pct,
    round(100.0 * c.deaths / sum(c.deaths) FILTER (WHERE c.continent <> 'World')
                             OVER (PARTITION BY c.period), 1)                             AS pct_of_world_deaths,
    round(100.0 * coalesce(p.population, (SELECT sum(population) FROM pop))
                / (SELECT sum(population) FROM pop), 1)                                   AS pct_of_world_population
FROM cube c
LEFT JOIN pop p USING (continent)
ORDER BY c.period, c.continent = 'World', c.deaths DESC;
