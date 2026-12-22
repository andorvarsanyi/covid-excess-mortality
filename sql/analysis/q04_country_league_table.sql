/* Q04 · Which countries reported the most COVID-19 deaths per person?
   ---------------------------------------------------------------------------
   Business question: a fair league table across countries of very different size.
   Technique:         table macro (parameterised view) mart.country_snapshot(),
                      RANK / PERCENT_RANK / NTILE, population threshold.
   Caveat:            reported deaths depend on testing and death certification;
                      Q09 compares them with excess mortality.
*/
SELECT
    location,
    continent,
    population,
    reported_deaths,
    round(reported_deaths_per_million, 1)                                   AS deaths_per_million,
    round(100.0 * reported_deaths / nullif(reported_cases, 0), 2)           AS reported_cfr_pct,
    rank()         OVER (ORDER BY reported_deaths_per_million DESC)         AS world_rank,
    rank()         OVER (PARTITION BY continent
                         ORDER BY reported_deaths_per_million DESC)         AS continent_rank,
    round(percent_rank() OVER (ORDER BY reported_deaths_per_million), 3)    AS percentile,
    ntile(4)       OVER (ORDER BY reported_deaths_per_million DESC)         AS quartile
FROM mart.country_snapshot('2024-08-14')
WHERE population >= 1000000
  AND reported_deaths IS NOT NULL
ORDER BY world_rank, location;
