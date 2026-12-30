# Reported COVID-19 Deaths vs. Excess Mortality

**How far official counts and all-cause excess deaths diverge across countries, and an exploratory look at early vaccination, in SQL (DuckDB) and Python**

Andor Varsanyi · MSc Banking and Finance · ZHAW School of Management and Law

🌐 [See all my projects on my portfolio website](https://andorvarsanyi.github.io)

**📊 [Open the interactive Tableau dashboard](https://public.tableau.com/app/profile/andor.varsanyi5689/viz/COVID-19_17283452139880/Dashboard)** to explore the data behind this project.

[![Tableau dashboard](reports/dashboard/tableau_dashboard.png)](https://public.tableau.com/app/profile/andor.varsanyi5689/viz/COVID-19_17283452139880/Dashboard)

<sub>Click the picture to open the live dashboard.</sub>

SQL (CTEs, window functions, ASOF joins, GROUPING SETS) · data modelling and data-quality testing · Python (pandas, statsmodels) · regression · pytest and GitHub Actions

![Python](https://img.shields.io/badge/Python-3.13-blue) ![DuckDB](https://img.shields.io/badge/DuckDB-SQL-yellow) ![statsmodels](https://img.shields.io/badge/statsmodels-OLS%20%7C%20HC3-orange) ![Tests](https://img.shields.io/badge/tests-pytest-brightgreen) ![Data](https://img.shields.io/badge/data-OWID%20CC%20BY%204.0-lightgrey) [![Tableau dashboard](https://img.shields.io/badge/Tableau-Interactive%20dashboard-E97627?logo=tableau&logoColor=white)](https://public.tableau.com/app/profile/andor.varsanyi5689/viz/COVID-19_17283452139880/Dashboard)

### Quick access

- 🗄 **SQL pipeline:** [`sql/`](sql/): staging → typed core model → analytical layer → [14 data-quality checks](sql/03_data_quality.sql)
- 🔎 **10 analysis queries:** [`sql/analysis/`](sql/analysis/), each with a header comment on the business question and the SQL technique
- 🐍 **Python notebook:** [`notebooks/covid_excess_mortality.ipynb`](notebooks/covid_excess_mortality.ipynb) *(executed, with all outputs)*
- 📊 **Results:** [`reports/tables/`](reports/tables/) (one CSV per query) · [`reports/figures/`](reports/figures/) (11 charts) · [`reports/results.json`](reports/results.json)
- ✅ **Tests:** [`tests/`](tests/): the SQL is run against a hand-built fixture with known answers, plus data-quality and README checks, in CI on every push
- 🔁 **Reproduce:** [three commands](#reproduce), no database server needed

---

![Headline result](reports/figures/fig01_headline_reported_vs_excess.png)

## The question

Official COVID-19 death counts depend on how much a country tested and on what doctors wrote on death certificates. **Excess mortality**, the number of deaths from all causes above what pre-pandemic trends predicted, does not. It is not the same as "uncounted COVID-19 deaths", though: it also contains indirect effects of the pandemic (delayed treatment, overloaded hospitals) and is lowered by deaths that fell (flu, traffic). This project asks:

1. **How far apart are the two measures, and does the country ranking change?**
2. **Exploratory:** did countries that vaccinated earlier have fewer excess deaths afterwards, once age, income and the earlier toll are accounted for?

The data is the [Our World in Data COVID-19 dataset](https://github.com/owid/covid-19-data): 429,435 rows, one per location and day, January 2020 to August 2024. SQL does the cleaning, modelling, data-quality checks and the descriptive analysis; Python does the statistics.

## Key findings

| | Result |
|---|---|
| Reported COVID-19 deaths vs. estimated excess deaths (78 countries, 2020–2022) | **5,092,908 reported, 8,519,950 excess: 1.67×** (95% bootstrap CI 1.37 to 2.13) |
| Countries where excess deaths are more than twice the official count | **25 of 78** (median ratio 1.44) |
| Largest move in the ranking, reported → excess deaths per million | **Cuba, up 45 places** (Russia's excess is 3.22× its reported deaths) |
| Exploratory: +10 pp first-dose coverage on 30 June 2021 and excess deaths Jul 2021 – Dec 2022 | **−190 per million** (95% CI −361 to −19, p = 0.029, n = 73), adjusted for age, income and earlier toll |
| How firm is that? | **every point estimate is negative, but only 6 of 12 specifications are significant at 5%**; much of the signal comes from Europe |
| The classic "rolling people vaccinated" tutorial query | **above 100% in 52 of 136 countries** (Cuba: 342.5%) |

1. **Estimated excess mortality was 1.67 times reported COVID-19 deaths.** Across the 78 countries with current all-cause mortality data, the difference reflects both under-reporting and indirect pandemic mortality, and the data cannot separate the two. The gap is largest where testing and registration were weakest: in Tajikistan, Nicaragua, Uzbekistan, Algeria and Egypt reported COVID-19 deaths are less than a tenth of excess deaths.
2. **The league table changes.** The two rankings agree broadly (Spearman ρ = 0.7), but Cuba, Albania, Egypt and Algeria rise 39 to 45 places when ranked by excess deaths. Bulgaria tops both lists.
3. **Exploratory: earlier vaccination goes with fewer later excess deaths, but the evidence is modest.** In the baseline model, each additional 10 percentage points of first-dose coverage by mid-2021 is associated with 190 fewer excess deaths per million over the next 18 months, about 11% of the average. Every alternative specification points the same way, but only half are significant at 5%, the size ranges from −76 to −476, and the association is strong in Europe and not significant elsewhere. Without any adjustment it is weak (−125), because the best-vaccinated countries are also the oldest. This is a country-level association, not a causal effect.
4. **Europe and the Americas: 22.4% of the world's population, 72.7% of reported deaths.** Part of this reflects real mortality, part reflects where deaths were counted (see point 1).
5. **The pandemic came in waves, and the worst was rarely the first.** The median country went through 3 distinct waves; for 73.8% of countries the deadliest wave fell in 2021 (Alpha or Delta), while vaccines were being rolled out. The deadliest week worldwide ended on 24 January 2021, with 103,719 reported deaths.
6. **Vaccination speed differed by a factor of three.** Measured from the first dose given anywhere (8 December 2020), the median European country reached 50% first-dose coverage after 208 days, the median African country that got there at all after 677 days. Only 98 of 157 countries (≥ 1 million people) ever reached 50%.

## Three pitfalls in the standard tutorial approach

Many COVID SQL tutorials use the same three steps. On this data, each gives a wrong answer:

| Tutorial step | What goes wrong | What this version does |
|---|---|---|
| `WHERE continent IS NOT NULL` to keep countries | Keeps England, Scotland, Wales and Northern Ireland **and** the United Kingdom: world population is overstated by 0.88% | Types every location as country, subnational or aggregate; populations now reconcile to the World row within 0.04% |
| `SUM(new_vaccinations) OVER (...) / population` as "% vaccinated" | Counts **doses**, not people: 52 countries end above 100%; 60 others end far too low because daily dose counts are missing | Uses `people_vaccinated`, carried forward with an ASOF join ([q05](sql/analysis/q05_vaccination_pitfall.sql), [chart](reports/figures/fig04_vaccination_pitfall.png)) |
| Daily trends of `new_cases` / `new_deaths` | WHO reports weekly: every non-zero value is on a Sunday, and 93.7% of country-days show zero deaths | Analyses at weekly grain (`core.country_week`) |

It also found 7,770 location-days that appear twice in the source, each split across two partial rows, and merges them after a check that the twins never disagree.

<table>
<tr>
<td><img src="reports/figures/fig08_reported_vs_excess_scatter.png" width="100%"><br><sub>Reported vs. excess deaths per million (log scale)</sub></td>
<td><img src="reports/figures/fig09_rank_shift.png" width="100%"><br><sub>The excess-mortality top 15 and where those countries rank on reported deaths</sub></td>
</tr>
<tr>
<td><img src="reports/figures/fig10_vaccination_added_variable.png" width="100%"><br><sub>Coverage and later excess deaths, after adjusting both for age, income and the earlier toll</sub></td>
<td><img src="reports/figures/fig11_robustness.png" width="100%"><br><sub>The same estimate under twelve alternative specifications</sub></td>
</tr>
<tr>
<td><img src="reports/figures/fig02_global_weekly_deaths.png" width="100%"><br><sub>Weekly reported deaths worldwide, by pandemic phase</sub></td>
<td><img src="reports/figures/fig06_waves_heatmap.png" width="100%"><br><sub>Waves by country: weekly deaths per million</sub></td>
</tr>
<tr>
<td><img src="reports/figures/fig04_vaccination_pitfall.png" width="100%"><br><sub>Tutorial "% vaccinated" vs. the correct measure</sub></td>
<td><img src="reports/figures/fig05_rollout_speed.png" width="100%"><br><sub>Days to 50% first-dose coverage, by continent</sub></td>
</tr>
</table>

## Data model

The raw file is loaded unchanged into `staging`, then typed into a small star-like model with primary keys, foreign keys and CHECK constraints:

```mermaid
flowchart LR
    A[owid-covid-data.csv.gz<br/>429,435 rows] --> B[staging.owid_raw]
    B --> C[core.location<br/>255 locations, typed]
    B --> D[core.country_day<br/>396,268 rows, duplicates merged]
    B --> E[core.excess_mortality<br/>13,411 estimates]
    D --> F[core.country_week<br/>WHO reporting grain, LOCF vaccination]
    C & D & E --> G["mart.country_snapshot(as_of)<br/>table macro, ASOF joins"]
    G --> H[mart.excess_panel<br/>80 countries x 3 cut-offs]
    F --> Q[sql/analysis q01-q10]
    H --> Q
    H --> P[Python notebook<br/>regression, robustness]
```

| Table | Grain | Notes |
|---|---|---|
| `core.location` | location | `location_type` ∈ country / subnational / aggregate; population and demographics (checked constant per location) |
| `core.country_day` | country × day | 239 countries and territories; `CHECK (new_deaths >= 0)`; duplicated source rows merged |
| `core.country_week` | country × ISO week | weekly cases and deaths; first-dose coverage carried forward with `last_value(... IGNORE NULLS)` |
| `core.excess_mortality` | country × date | cumulative excess deaths since 1 Jan 2020 (weekly or monthly series) |
| `core.period` | phase | pre-vaccine 2020, roll-out H1 2021, Delta H2 2021, Omicron 2022, endemic 2023–24 |
| `mart.country_snapshot(as_of)` | country | everything known about a country on any date: one macro, used by SQL and Python |

## How the analysis avoids common pitfalls

* **No double counting.** Aggregates (World, continents, income groups, EU) and the four UK nations are typed out of the fact tables. Two checks confirm that country deaths sum exactly to the World row (7,060,988) and that populations match within 0.5%.
* **Right grain.** Daily rows are 93.7% zeros because the WHO publishes weekly. All trends use `core.country_week`.
* **People, not doses.** Vaccination coverage uses `people_vaccinated`, never a running sum of daily doses.
* **Same-day comparisons.** Countries publish excess mortality weekly or monthly and vaccination irregularly. ASOF joins take the latest value on or before each cut-off, and the same 31-day freshness rule applies to both: a stale excess estimate or a stale vaccination reading is excluded, not silently carried forward (this removes Algeria, Kuwait and Nicaragua from the baseline regression; a robustness check puts them back).
* **A common start line.** Some vaccination series begin months after the campaign did (Ireland's starts in May 2021 at 36% coverage). Roll-out speed is therefore measured from one date for everyone, not from each country's first report.
* **Noise filters stated, not hidden.** Per-person rankings use countries with at least 1 million people; wave detection needs at least 1,000 deaths.
* **Confounding shown before it is modelled.** The quintile table ([q10](sql/analysis/q10_vaccination_vs_later_excess.sql)) shows that high-coverage countries are three times older (median 17.0% vs 5.9% aged 65+). The regression then adjusts for age, income and the earlier toll and is re-run twelve ways.

## SQL highlights

**1. A parameterised view with ASOF joins** ([02_model.sql](sql/02_model.sql)). One table macro returns everything known about every country on any date, so "coverage on 30 June 2021" and "excess deaths by 31 December 2022" use exactly the same logic:

```sql
CREATE OR REPLACE MACRO mart.country_snapshot(as_of) AS TABLE
WITH cal AS (
    SELECT iso_code, CAST(as_of AS DATE) AS as_of_date
    FROM core.location WHERE location_type = 'country'
),
excess AS (
    SELECT c.iso_code, e.date AS excess_date, e.excess_cum_per_million
    FROM cal c
    ASOF LEFT JOIN core.excess_mortality e
           ON c.iso_code = e.iso_code AND c.as_of_date >= e.date   -- latest estimate on or before the cut-off
)
...
SELECT ..., (CAST(as_of AS DATE) - x.excess_date) <= 31 AS excess_is_current,
            (CAST(as_of AS DATE) - v.vax_date)    <= 31 AS vax_is_current
```

**2. Carrying cumulative counts forward** ([02_model.sql](sql/02_model.sql)). Vaccination is reported on irregular days; the last known value is carried to the end of each week:

```sql
last_value(d.people_vaccinated IGNORE NULLS) OVER (
    PARTITION BY d.iso_code ORDER BY d.date
    ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS people_vaccinated_locf
```

**3. Gaps-and-islands to count waves** ([q07](sql/analysis/q07_waves.sql)). A week is "in a wave" when smoothed deaths reach 25% of the country's own peak; consecutive wave weeks become one island:

```sql
row_number() OVER (PARTITION BY iso_code ORDER BY week_start)
  - row_number() OVER (PARTITION BY iso_code, in_wave ORDER BY week_start) AS island_id
...
QUALIFY row_number() OVER (PARTITION BY n.iso_code ORDER BY n.wave_deaths DESC) = 1
```

**4. Subtotals in one pass** ([q03](sql/analysis/q03_continent_period_summary.sql)):

```sql
GROUP BY GROUPING SETS ((continent, period_name), (continent), (period_name), ())
-- labelled with: CASE WHEN grouping(continent) = 1 THEN 'World' ELSE continent END
```

Also used: `PIVOT` (q08), `FILTER` aggregates, `RANK` / `PERCENT_RANK` / `NTILE`, `MEDIAN` as a window, `arg_max`, `string_agg ... ORDER BY`, range joins to a period table, and `format()` for readable check output.

## The 10 analysis queries

| # | Business question | Main techniques |
|---|---|---|
| [q01](sql/analysis/q01_reporting_cadence.sql) | Can daily rows be read as daily events? | `FILTER`, `dayname()` |
| [q02](sql/analysis/q02_global_weekly_trend.sql) | How did deaths evolve week by week? | rolling `AVG` (ROWS frame), `LAG`, running `SUM`, `RANK` |
| [q03](sql/analysis/q03_continent_period_summary.sql) | Share of deaths vs. share of population, by continent and phase | `GROUPING SETS`, `grouping()`, window share-of-total |
| [q04](sql/analysis/q04_country_league_table.sql) | Reported deaths per million: league table | table macro, `RANK`, `PERCENT_RANK`, `NTILE` |
| [q05](sql/analysis/q05_vaccination_pitfall.sql) | Why the tutorial "% vaccinated" is wrong | running `SUM` vs. ASOF snapshot |
| [q06](sql/analysis/q06_rollout_speed.sql) | When did each country reach 50% and 70% coverage? | conditional `MIN`, date arithmetic, `MEDIAN` window |
| [q07](sql/analysis/q07_waves.sql) | How many waves, and which was deadliest? | gaps-and-islands, `QUALIFY` |
| [q08](sql/analysis/q08_deadliest_week_by_period.sql) | In which phase did each country have its deadliest week? | `QUALIFY`, `PIVOT` |
| [q09](sql/analysis/q09_excess_vs_reported.sql) | How far apart are reported and excess deaths? | ratio classes, two `RANK`s and the rank shift |
| [q10](sql/analysis/q10_vaccination_vs_later_excess.sql) | Earlier vaccination, fewer later deaths? | `NTILE` quintiles, `MEDIAN`, confounder columns |

## Python: the statistics

The notebook reads `mart.excess_panel` from DuckDB and adds what SQL alone cannot:

* **Bootstrap confidence interval** for the pooled excess-to-reported ratio (5,000 resamples of countries).
* **OLS with HC3 robust standard errors** (preferred to HC0/HC1 in small samples): excess deaths per million (Jul 2021 – Dec 2022) on first-dose coverage (30 Jun 2021, the eve of the Delta wave), share aged 65+, log GDP per capita and excess deaths before July 2021. n = 73, R² = 0.5, largest VIF 2.56.
* **Added-variable plot** (Frisch–Waugh–Lovell) to show the adjusted relationship.
* **Eleven alternative specifications:** stale coverage readings put back, full vaccination instead of first doses, a later coverage date, Europe only, outside Europe, Huber robust regression, population weights, dropping influential countries (Cook's distance), extra health controls, fewer controls.

| Specification | Coefficient per +10 pp | Significant at 5%? |
|---|---|---|
| Baseline (n = 73) | −190 (95% CI −361 to −19) | yes |
| Stale coverage readings included (n = 76) | −182 | yes |
| Fully vaccinated instead of first dose | −99 | no |
| Coverage on 30 Sep 2021 | −76 | no |
| Europe only (n = 33) | −476 | yes |
| Outside Europe (n = 40) | −113 | no |
| Population-weighted | −333 | no |

All twelve are in [`reports/tables/py_robustness.csv`](reports/tables/py_robustness.csv). Read together: the sign is consistent, but the evidence is modest and sensitive to region, weighting and timing. One caveat on the controls: the outcome is the *change* in cumulative excess deaths after 30 June 2021 and the earlier-toll control is the cumulative value *at* that date, so estimation error at the boundary enters both; the model without that control is also reported (−234, significant).

## Data quality

[`03_data_quality.sql`](sql/03_data_quality.sql) creates `dq.check_results` with 14 checks; the 9 error-level checks must pass or the build fails in CI:

* completeness: every source row is typed as country, subnational or aggregate
* duplicated location-days never hold conflicting values in any of the 67 columns (so merging is safe)
* every location-level attribute (population, demographics, names) is constant per location
* country deaths and cases sum exactly to the World row; populations within 0.5%
* every non-zero case and death value falls on a Sunday (the weekly grain is valid)
* weekly totals equal daily totals; no aggregates in the fact tables; one snapshot row per country

Information-level findings worth knowing: in 13 countries the cumulative death total differs from the running sum of new deaths (negative WHO revisions were set to zero, up to 3,432 deaths); in 6 places more people are recorded with a first dose than live there (Gibraltar, Qatar, UAE and others vaccinated non-residents); only 102 of 126 countries with any excess-mortality series have a current estimate at the end of 2022; 5 panel countries have a vaccination reading more than 31 days old at one of the cut-offs.

The tests also run the real SQL against a small **hand-built fixture** where the right answers are known: the split duplicate is merged, the weekly LOCF gives 10% and 30%, the ASOF snapshot picks the right estimate and flags a stale one, and the gaps-and-islands query finds exactly two waves.

## Limitations

* **Excess mortality is an estimate.** It depends on the baseline (projected from 2015–2019) and is less precise for countries with short or monthly series. It also includes indirect effects of the pandemic (delayed care, fewer traffic deaths, less flu), not only COVID-19.
* **Coverage is uneven.** Only 80 countries (≥ 1 million people) have current excess-mortality estimates at all three cut-offs. Most of Africa and South Asia are missing, so the regression describes mostly middle- and high-income countries.
* **Association, not causation.** The vaccination regression compares countries, not people, and cannot rule out confounders such as trust in institutions, health-system quality or the timing of variant waves. With 73 countries the size of the effect is imprecise, and it depends heavily on the European countries.
* **Reported cases and deaths** reflect testing and certification as much as the epidemic; reported case-fatality rates in particular are not comparable across countries.
* **Wave definition.** A "wave" is any run of weeks at ≥ 25% of a country's own peak. Countries with long plateaus get very long waves (76 weeks in Belarus), so wave counts are descriptive, not epidemiological.
* **Snapshot data.** The file ends on 14 August 2024; OWID's figures may since have been revised.

## Repository structure

```
covid-excess-mortality/
├── data/raw/owid-covid-data.csv.gz      # OWID file, 10 MB compressed (CC BY 4.0)
├── data/README.md                       # source, licence, checksums, data dictionary
├── sql/
│   ├── 01_staging.sql                   # raw landing table
│   ├── 02_model.sql                     # typed core schema (PK, FK, CHECK), weekly grain, table macro, mart
│   ├── 03_data_quality.sql              # 14 automated checks -> dq.check_results
│   └── analysis/q01..q10_*.sql          # the business questions
├── scripts/
│   ├── build_db.py                      # build data/covid.duckdb from scratch (~5 s)
│   └── run_analysis.py                  # run q01-q10 -> CSV tables, charts, results.json
├── notebooks/covid_excess_mortality.ipynb   # statistics, executed with outputs
├── src/covidsql/                        # small helpers: database access, chart style, results
├── reports/tables/  reports/figures/  reports/results.json
├── tests/                               # SQL unit tests on a fixture, data quality, README numbers
└── .github/workflows/ci.yml             # build, analysis, notebook, then tests, on every push
```

## Reproduce

No database server is needed: DuckDB runs inside Python.

```bash
git clone https://github.com/andorvarsanyi/covid-excess-mortality.git
cd covid-excess-mortality
python -m venv .venv && source .venv/bin/activate      # Windows: .venv\Scripts\activate
pip install -r requirements.txt     # or requirements-lock.txt for the exact tested versions
python scripts/build_db.py          # staging -> core -> data-quality checks (~5 s)
python scripts/run_analysis.py      # 10 queries -> tables, charts, results.json
jupyter nbconvert --to notebook --execute --inplace notebooks/covid_excess_mortality.ipynb
pytest -q                           # last: the README test reads results.json from both steps
```

The pipeline files `01`–`03` must run in order (each builds on the previous one). After the build, every analysis query runs on its own in the DuckDB CLI or DBeaver, from the repository root: `duckdb data/covid.duckdb < sql/analysis/q09_excess_vs_reported.sql`.

## Data and references

* **Data:** Mathieu, E., Ritchie, H., Rodés-Guirao, L., et al. (2020). *Coronavirus Pandemic (COVID-19).* Our World in Data. [github.com/owid/covid-19-data](https://github.com/owid/covid-19-data), CC BY 4.0. Cases and deaths from the WHO COVID-19 dashboard; vaccinations from official national sources. See [`data/README.md`](data/README.md).
* Karlinsky, A., & Kobak, D. (2021). Tracking excess mortality across countries during the COVID-19 pandemic with the World Mortality Dataset. *eLife*, 10, e69336. [doi:10.7554/eLife.69336](https://doi.org/10.7554/eLife.69336). The source of the excess-mortality estimates.
* Msemburi, W., Karlinsky, A., Knutson, V., et al. (2023). The WHO estimates of excess mortality associated with the COVID-19 pandemic. *Nature*, 613, 130–137. [doi:10.1038/s41586-022-05522-2](https://doi.org/10.1038/s41586-022-05522-2).
* Long, J. S., & Ervin, L. H. (2000). Using heteroscedasticity consistent standard errors in the linear regression model. *The American Statistician*, 54(3), 217–224. Why HC3 suits small samples.
* Efron, B., & Tibshirani, R. J. (1993). *An Introduction to the Bootstrap.* Chapman & Hall.

## Author

**Andor Varsanyi** · Banking and Finance MSc · School of Management and Law, ZHAW Zurich University of Applied Sciences

Code: MIT license. Data: CC BY 4.0 (Our World in Data).
