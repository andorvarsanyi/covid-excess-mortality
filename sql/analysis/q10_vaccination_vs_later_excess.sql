/* Q10 · Did countries that vaccinated earlier have fewer excess deaths later?
   ---------------------------------------------------------------------------
   Business question: compare countries by first-dose coverage on 30 June 2021
                      with their excess deaths from July 2021 to December 2022.
   Technique:         NTILE quintiles, conditional aggregates, MEDIAN.
   Read with care:    the quintiles also differ in age and income (shown in the
                      last columns), so this table alone is not a causal
                      estimate. The Python notebook adjusts for age, income
                      and the earlier toll with a regression.
*/
WITH q AS (
    SELECT *,
           ntile(5) OVER (ORDER BY first_dose_pct_jun21) AS coverage_quintile
    FROM mart.excess_panel
    WHERE first_dose_pct_jun21 IS NOT NULL
)
SELECT
    coverage_quintile,
    count(*)                                           AS countries,
    round(min(first_dose_pct_jun21), 1)                AS min_first_dose_pct,
    round(max(first_dose_pct_jun21), 1)                AS max_first_dose_pct,
    round(median(excess_pm_jul21_dec22))               AS median_excess_pm_jul21_dec22,
    round(avg(excess_pm_jul21_dec22))                  AS mean_excess_pm_jul21_dec22,
    round(median(excess_pm_to_jun21))                  AS median_excess_pm_before_jul21,
    round(median(aged_65_older), 1)                    AS median_pct_aged_65_plus,
    round(median(gdp_per_capita))                      AS median_gdp_per_capita,
    string_agg(location, ', ' ORDER BY first_dose_pct_jun21 DESC) AS countries_list
FROM q
GROUP BY coverage_quintile
ORDER BY coverage_quintile;
