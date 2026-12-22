/* Q08 · In which phase of the pandemic did each country have its deadliest week?
   ---------------------------------------------------------------------------
   Business question: did vaccination-era phases (Delta, Omicron) still produce
                      record weeks, and where?
   Technique:         QUALIFY with ROW_NUMBER to pick each country's peak week,
                      then PIVOT continents into columns.
*/
WITH peak AS (
    SELECT l.continent, p.period_name, w.iso_code, w.week_end, w.deaths_per_million
    FROM core.country_week w
    JOIN core.location l USING (iso_code)
    JOIN core.period   p ON w.week_end BETWEEN p.start_date AND p.end_date
    WHERE l.population >= 1000000 AND w.deaths > 0
    QUALIFY row_number() OVER (PARTITION BY w.iso_code ORDER BY w.deaths_per_million DESC, w.week_end) = 1
)
PIVOT (SELECT period_name, continent FROM peak)
ON continent IN ('Africa', 'Asia', 'Europe', 'North America', 'Oceania', 'South America')
USING count(*)
GROUP BY period_name
ORDER BY period_name;
