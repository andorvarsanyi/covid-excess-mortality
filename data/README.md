# Data

## Source

**Our World in Data, COVID-19 dataset** (`owid-covid-data.csv`), snapshot ending 14 August 2024.
Mathieu, E., Ritchie, H., Rodés-Guirao, L., et al. (2020). *Coronavirus Pandemic (COVID-19).* Our World in Data.
Repository: <https://github.com/owid/covid-19-data> · Licence: [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)

OWID compiles the file from:

| Fields | Original source |
|---|---|
| cases, deaths | WHO COVID-19 dashboard (weekly reports) |
| vaccinations | official national sources, compiled by OWID |
| excess mortality | World Mortality Dataset (Karlinsky & Kobak, 2021) and Human Mortality Database; OWID's projection of 2015–2019 deaths as the baseline |
| population, demographics | UN World Population Prospects, World Bank, UNDP |
| stringency index | Oxford COVID-19 Government Response Tracker |

## File in this repository

| | |
|---|---|
| File | `raw/owid-covid-data.csv.gz` (gzip of the original CSV; DuckDB reads it directly) |
| Size | 102.9 MB uncompressed, 10.5 MB compressed (GitHub's limit is 100 MB per file, hence the compression) |
| Rows × columns | 429,435 × 67 |
| Period | 1 Jan 2020 to 14 Aug 2024 |
| SHA-256, original CSV | `9012f7faa3755733a2e637e17a1e8e131b80f6e0dc319ec08ea34b0a27e04e6b` |
| SHA-256, `.csv.gz` | `0ceede760f2d370e79eeb944f58a6a018da35b2bf0e5339e72d55ca883e3e3c2` |

## Properties of the file found during the build

All of these are tested in `sql/03_data_quality.sql`:

* **255 locations:** 239 countries and territories, 12 aggregates (World, 6 continents, EU, 4 income groups) and the 4 UK nations. Aggregates have `continent` empty, but the UK nations do not, so `WHERE continent IS NOT NULL` keeps them and double counts the UK.
* **7,770 location-days appear twice** (East Timor, Faroe Islands, EU and income groups): one row holds cases and deaths, the other vaccinations and stringency. The two rows never disagree, so they are merged.
* **Weekly reporting:** every non-zero `new_cases` and `new_deaths` value falls on a Sunday.
* **Revisions:** in 13 countries `total_deaths` is below the running sum of `new_deaths` (negative WHO revisions were set to zero), by up to 3,432 deaths.
* **Coverage above 100%:** six places record more people with a first dose than residents (Brunei, Gibraltar, Nauru, Qatar, Tokelau, UAE), mainly because non-residents were vaccinated.
* **Late-starting series:** some vaccination series start months after the campaign (Ireland's first value, in May 2021, is already 36%).

## Data dictionary (fields used)

| Field | Meaning | Used in |
|---|---|---|
| `iso_code`, `location`, `continent` | identifiers; `OWID_*` codes for aggregates and some territories | `core.location` |
| `population` | population estimate (one value per location) | per-capita rates |
| `new_cases`, `new_deaths` | confirmed cases / deaths reported that day (weekly in practice) | `core.country_day`, `core.country_week` |
| `total_cases`, `total_deaths` | cumulative counts | quality checks |
| `people_vaccinated` | people with at least one dose (cumulative) | coverage |
| `new_vaccinations`, `total_vaccinations` | doses administered (daily / cumulative) | q05 pitfall demonstration, first-dose date |
| `excess_mortality_cumulative_absolute` | cumulative excess deaths since 1 Jan 2020 | `core.excess_mortality` |
| `excess_mortality_cumulative_per_million` | the same per million people | `core.excess_mortality` |
| `excess_mortality` | P-score: % above expected deaths in that week or month | `core.excess_mortality` |
| `aged_65_older` | % of population aged 65+ | regression control |
| `gdp_per_capita` | GDP per capita, PPP (constant 2011 international $) | regression control |
| `human_development_index`, `diabetes_prevalence`, `hospital_beds_per_thousand` | health and development indicators | robustness controls |
| `stringency_index` | government response stringency, 0–100 | `core.country_week` |
