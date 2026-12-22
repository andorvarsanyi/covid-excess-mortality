"""Run every query in sql/analysis/, export one CSV per query, draw the SQL charts
and write the headline numbers to reports/results.json (section "sql").

Usage (from the repository root, after scripts/build_db.py):
    python scripts/run_analysis.py
"""
import os
import sys
from pathlib import Path

import matplotlib.dates as mdates
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "src"))
os.chdir(ROOT)

from covidsql import db, results  # noqa: E402
from covidsql import plotting as P  # noqa: E402
from covidsql.config import DB_PATH, FIG_DIR, RESULTS, SOURCE_NOTE, TAB_DIR  # noqa: E402

P.set_style()


def run_queries(con) -> dict[str, pd.DataFrame]:
    TAB_DIR.mkdir(parents=True, exist_ok=True)
    out = {}
    for f in db.analysis_files():
        df = db.run_file(con, f)
        df.to_csv(TAB_DIR / f"{f.stem}.csv", index=False)
        out[f.stem[:3]] = df
        print(f"  {f.name:<42} {len(df):>5} rows")
    return out


# ---------------------------------------------------------------------------
# Charts
# ---------------------------------------------------------------------------
def fig_headline(q09: pd.DataFrame) -> None:
    """Dumbbell: reported vs excess deaths per million, 20 highest excess."""
    d = q09.nlargest(20, "excess_deaths_per_million").iloc[::-1]
    fig, ax = plt.subplots(figsize=(10, 7.2))
    y = np.arange(len(d))
    ax.hlines(y, d.reported_deaths_per_million, d.excess_deaths_per_million, color=P.NEUTRAL, lw=2, zorder=1)
    ax.scatter(d.reported_deaths_per_million, y, s=70, color=P.BLUE, zorder=3, label="Reported COVID-19 deaths",
               edgecolor="white", linewidth=1.5)
    ax.scatter(d.excess_deaths_per_million, y, s=70, color=P.ORANGE, zorder=3, label="Excess deaths (all causes)",
               edgecolor="white", linewidth=1.5)
    for yi, r in zip(y, d.itertuples()):
        ax.text(r.excess_deaths_per_million + 180, yi, f"{r.excess_to_reported_ratio:.1f}×",
                va="center", fontsize=9, color=P.TEXT_2)
    ax.set_yticks(y, d.location)
    ax.grid(axis="y", visible=False)
    ax.set_xlabel("Deaths per million people, 1 Jan 2020 to 31 Dec 2022")
    ax.set_xlim(0, d.excess_deaths_per_million.max() * 1.12)
    ax.legend(loc="lower right", ncols=1)
    P.finish(fig, "Estimated excess deaths far exceed reported COVID-19 deaths in many countries",
            "20 countries with the highest excess mortality; label = excess ÷ reported", SOURCE_NOTE)
    P.save(fig, FIG_DIR / "fig01_headline_reported_vs_excess.png")


def fig_global_weekly(q02: pd.DataFrame) -> None:
    d = q02.copy()
    d["week_end"] = pd.to_datetime(d.week_end)
    fig, ax = plt.subplots(figsize=(11, 4.6))
    ax.bar(d.week_end, d.deaths / 1000, width=6, color=P.BLUE, linewidth=0)
    bounds = [("2021-01-01", "Roll-out"), ("2021-07-01", "Delta"), ("2022-01-01", "Omicron"), ("2023-01-01", "Endemic")]
    for date, name in bounds:
        ax.axvline(pd.Timestamp(date), color=P.NEUTRAL, lw=1, ls="--")
        ax.text(pd.Timestamp(date) + pd.Timedelta(days=6), ax.get_ylim()[1] * 0.97, name,
                fontsize=9, color=P.TEXT_2, va="top")
    ax.text(pd.Timestamp("2020-01-20"), ax.get_ylim()[1] * 0.97, "Pre-vaccine", fontsize=9, color=P.TEXT_2, va="top")
    peak = d.loc[d.deaths.idxmax()]
    ax.annotate(f"Deadliest week: {peak.deaths:,.0f} deaths\n(week ending {peak.week_end:%d %b %Y})",
                xy=(peak.week_end, peak.deaths / 1000), xytext=(pd.Timestamp("2020-03-20"), peak.deaths / 1000 * 0.82), ha="left",
                fontsize=9, color=P.TEXT, arrowprops=dict(arrowstyle="-", color=P.TEXT_2, lw=0.8))
    china = d[(d.week_end > "2023-01-25") & (d.week_end < "2023-02-12")].deaths.max() / 1000
    ax.annotate("China reports a backlog\n(week ending 5 Feb 2023)", xy=(pd.Timestamp("2023-02-05"), china),
                xytext=(pd.Timestamp("2023-06-01"), china * 0.85), fontsize=9, color=P.TEXT,
                arrowprops=dict(arrowstyle="-", color=P.TEXT_2, lw=0.8))
    ax.set_ylabel("Reported deaths per week (thousands)")
    ax.xaxis.set_major_locator(mdates.YearLocator())
    ax.xaxis.set_major_formatter(mdates.DateFormatter("%Y"))
    ax.grid(axis="x", visible=False)
    P.finish(fig, "Weekly reported COVID-19 deaths worldwide",
            "Sum over 239 countries and territories; WHO reports weekly, so the weekly grain is the true grain", SOURCE_NOTE)
    P.save(fig, FIG_DIR / "fig02_global_weekly_deaths.png")


def fig_continent_share(q03: pd.DataFrame) -> None:
    d = q03[(q03.period == "All periods") & (q03.continent != "World")].sort_values("pct_of_world_deaths")
    fig, ax = plt.subplots(figsize=(9, 4.4))
    y = np.arange(len(d))
    h = 0.38
    ax.barh(y + h / 2, d.pct_of_world_deaths, height=h - 0.04, color=P.BLUE, label="Share of reported deaths")
    ax.barh(y - h / 2, d.pct_of_world_population, height=h - 0.04, color=P.NEUTRAL, label="Share of world population")
    for yi, r in zip(y, d.itertuples()):
        ax.text(r.pct_of_world_deaths + 0.6, yi + h / 2, f"{r.pct_of_world_deaths:.0f}%" if r.pct_of_world_deaths >= 1
                else f"{r.pct_of_world_deaths:.1f}%", va="center", fontsize=9)
        ax.text(r.pct_of_world_population + 0.6, yi - h / 2, f"{r.pct_of_world_population:.0f}%", va="center",
                fontsize=9, color=P.TEXT_2)
    ax.set_yticks(y, d.continent)
    ax.grid(axis="y", visible=False)
    ax.set_xlabel("% of world total, Jan 2020 to Aug 2024")
    ax.legend(loc="lower right")
    share_d = d[d.continent.isin(["Europe", "North America", "South America"])].pct_of_world_deaths.sum()
    share_p = d[d.continent.isin(["Europe", "North America", "South America"])].pct_of_world_population.sum()
    P.finish(fig, f"Europe and the Americas: {share_p:.0f}% of people, {share_d:.0f}% of reported deaths",
            "Reported deaths also reflect testing capacity; excess mortality (Q09) gives a fuller picture", SOURCE_NOTE)
    P.save(fig, FIG_DIR / "fig03_continent_share.png")


def fig_vaccination_pitfall(q05: pd.DataFrame) -> None:
    fig, ax = plt.subplots(figsize=(8.5, 6))
    over = q05.tutorial_pct_vaccinated > 100
    ax.scatter(q05.first_dose_pct[~over], q05.tutorial_pct_vaccinated[~over], s=28, color=P.BLUE, alpha=0.85,
               label="tutorial ≤ 100%", edgecolor="white", linewidth=0.8)
    ax.scatter(q05.first_dose_pct[over], q05.tutorial_pct_vaccinated[over], s=28, color=P.ORANGE, alpha=0.9,
               label="tutorial > 100% (impossible)", edgecolor="white", linewidth=0.8)
    ax.plot([0, 100], [0, 100], color=P.TEXT_2, lw=1, ls="--")
    ax.axhline(100, color=P.RED, lw=1)
    ax.text(2, 104, "100% of the population", color=P.TEXT_2, fontsize=9)
    ax.text(70, 60, "correct = tutorial", color=P.TEXT_2, fontsize=9, rotation=36)
    for name in ["Cuba", "Chile", "Japan", "Nigeria", "India", "Germany"]:
        r = q05[q05.location == name]
        if len(r):
            r = r.iloc[0]
            ax.annotate(name, (r.first_dose_pct, r.tutorial_pct_vaccinated), xytext=(5, 3),
                        textcoords="offset points", fontsize=8.5, color=P.TEXT)
    ax.set_xlabel("Correct: people with at least one dose, % of population")
    ax.set_ylabel("Tutorial query: running sum of daily doses, % of population")
    ax.set_xlim(0, 105)
    ax.legend(loc="upper left", bbox_to_anchor=(0, 0.93))
    P.finish(fig, "The classic 'rolling people vaccinated' query counts doses, not people",
            f"{over.sum()} of {len(q05)} countries (≥1m people) end above 100% with the tutorial method", SOURCE_NOTE)
    P.save(fig, FIG_DIR / "fig04_vaccination_pitfall.png")


def fig_rollout(q06: pd.DataFrame) -> None:
    d = q06.dropna(subset=["days_to_50"]).copy()
    order = d.groupby("continent").days_to_50.median().sort_values().index
    fig, ax = plt.subplots(figsize=(10, 4.8))
    rng = np.random.default_rng(7)
    for i, c in enumerate(order):
        v = d[d.continent == c].days_to_50
        ax.scatter(v, i + rng.uniform(-0.18, 0.18, len(v)), s=26, color=P.BLUE, alpha=0.7,
                   edgecolor="white", linewidth=0.6)
        ax.plot([v.median()] * 2, [i - 0.3, i + 0.3], color=P.ORANGE, lw=3, solid_capstyle="round")
        n_all = q06[q06.continent == c].shape[0]
        ax.text(d.days_to_50.max() + 25, i, f"median {v.median():.0f} days · {len(v)} of {n_all} reached 50%",
                va="center", fontsize=9, color=P.TEXT_2)
    ax.set_yticks(range(len(order)), order)
    ax.set_xlim(0, d.days_to_50.max() + 320)
    ax.grid(axis="y", visible=False)
    ax.set_xlabel("Days from 8 Dec 2020 (first dose worldwide) to 50% of the population with at least one dose")
    P.finish(fig, "How fast countries reached 50% first-dose coverage",
            "Each dot is a country (≥1m people); orange bar = continent median; countries that never reached 50% are excluded", SOURCE_NOTE)
    P.save(fig, FIG_DIR / "fig05_rollout_speed.png")


def fig_waves_heatmap(con) -> None:
    d = con.execute("""
        WITH top AS (
            SELECT iso_code
            FROM core.country_week JOIN core.location USING (iso_code)
            WHERE population >= 5000000
            GROUP BY iso_code
            ORDER BY sum(deaths) / any_value(population) DESC
            LIMIT 30)
        SELECT l.location, w.week_start,
               avg(w.deaths_per_million) OVER (PARTITION BY w.iso_code ORDER BY w.week_start
                                               ROWS BETWEEN 1 PRECEDING AND 1 FOLLOWING) AS dpm
        FROM core.country_week w JOIN top USING (iso_code) JOIN core.location l USING (iso_code)
        WHERE w.week_start < DATE '2023-07-01'
    """).df()
    m = d.pivot(index="location", columns="week_start", values="dpm").fillna(0)
    m = m.loc[m.idxmax(axis=1).sort_values().index]  # sort by date of peak
    fig, ax = plt.subplots(figsize=(11, 8))
    cmap = plt.matplotlib.colors.LinearSegmentedColormap.from_list("seq", P.SEQ_BLUE)
    im = ax.imshow(m.values, aspect="auto", cmap=cmap, vmin=0, vmax=np.percentile(m.values, 99.5),
                   interpolation="nearest")
    ax.set_yticks(range(len(m)), m.index, fontsize=9)
    cols = pd.to_datetime(m.columns)
    ticks = [i for i, c in enumerate(cols) if c.month in (1, 7) and c.day <= 7]
    ax.set_xticks(ticks, [cols[i].strftime("%b %Y") for i in ticks], fontsize=9)
    ax.grid(False)
    cb = fig.colorbar(im, ax=ax, fraction=0.025, pad=0.01)
    cb.set_label("Weekly deaths per million (3-week mean)", color=P.TEXT_2)
    cb.outline.set_visible(False)
    P.finish(fig, "Waves arrived at different times in different countries",
            "30 countries (≥5m people) with the highest reported death rate, sorted by the week of their peak", SOURCE_NOTE)
    P.save(fig, FIG_DIR / "fig06_waves_heatmap.png")


def fig_excess_gap_classes(q09: pd.DataFrame) -> None:
    order = ["reported >= excess", "excess up to 2x reported", "excess 2x to 5x reported",
             "excess more than 5x reported"]
    counts = q09.gap_class.value_counts().reindex(order).fillna(0)
    fig, ax = plt.subplots(figsize=(9, 3.6))
    colors = [P.NEUTRAL, P.BLUE, P.ORANGE, P.RED]
    ax.barh(range(len(order)), counts.values, color=colors, height=0.6)
    for i, v in enumerate(counts.values):
        ax.text(v + 0.4, i, f"{int(v)}", va="center", fontsize=10)
    ax.set_yticks(range(len(order)), ["Reported ≥ excess", "Excess up to 2× reported",
                                      "Excess 2× to 5× reported", "Excess more than 5× reported"])
    ax.invert_yaxis()
    ax.grid(axis="y", visible=False)
    ax.set_xlabel("Number of countries")
    P.finish(fig, "In most countries, excess deaths exceed the official COVID-19 count",
            f"{len(q09)} countries with ≥1m people and current excess-mortality estimates, 2020 to 2022", SOURCE_NOTE)
    P.save(fig, FIG_DIR / "fig07_excess_gap_classes.png")


# ---------------------------------------------------------------------------
# Headline numbers
# ---------------------------------------------------------------------------
def headline_numbers(con, q: dict[str, pd.DataFrame]) -> dict:
    dq = db.dq_results(con).set_index("check_id")
    q02, q03, q05, q06, q07, q09, q10 = (q[k] for k in ["q02", "q03", "q05", "q06", "q07", "q09", "q10"])
    world = q03[(q03.continent == "World") & (q03.period == "All periods")].iloc[0]
    eu_am = q03[(q03.period == "All periods") & q03.continent.isin(["Europe", "North America", "South America"])]
    peak = q02.loc[q02.deaths.idxmax()]
    rollout_med = q06.dropna(subset=["days_to_50"]).groupby("continent").days_to_50.median()
    over100 = q05[q05.tutorial_pct_vaccinated > 100]
    moved = q09.sort_values("places_moved_up", ascending=False).iloc[0]
    n = {
        "source_rows": int(con.execute("SELECT count(*) FROM staging.owid_raw").fetchone()[0]),
        "n_countries": int(con.execute("SELECT count(*) FROM core.location WHERE location_type='country'").fetchone()[0]),
        "duplicated_location_days": int(con.execute(
            "SELECT count(*) FROM (SELECT 1 FROM staging.owid_raw GROUP BY iso_code, date HAVING count(*) > 1)"
        ).fetchone()[0]),
        "pct_zero_death_days": float(dq.loc[6, "detail"].split("%")[0]),
        "world_reported_deaths": int(world.deaths),
        "world_reported_cases": int(world.cases),
        "deadliest_week_end": str(pd.Timestamp(peak.week_end).date()),
        "deadliest_week_deaths": int(peak.deaths),
        "europe_americas_pct_deaths": round(float(eu_am.pct_of_world_deaths.sum()), 1),
        "europe_americas_pct_population": round(float(eu_am.pct_of_world_population.sum()), 1),
        "tutorial_over_100_countries": int(len(over100)),
        "tutorial_countries_compared": int(len(q05)),
        "tutorial_max_pct": float(q05.tutorial_pct_vaccinated.max()),
        "tutorial_max_country": str(q05.iloc[0].location),
        "n_reached_50": int(q06.days_to_50.notna().sum()),
        "n_rollout_countries": int(len(q06)),
        "median_days_to_50_europe": float(rollout_med["Europe"]),
        "median_days_to_50_africa": float(rollout_med["Africa"]),
        "fastest_to_50": str(q06.iloc[0].location),
        "fastest_days_to_50": int(q06.iloc[0].days_to_50),
        "waves_median": float(q07.n_waves.median()),
        "waves_countries": int(len(q07)),
        "pct_deadliest_wave_delta_or_rollout": round(100 * q07.deadliest_wave_period.str.contains("Delta|Roll-out").mean(), 1),
        "excess_panel_countries": int(len(q09)),
        # pooled over countries with both measures (Hong Kong and Taiwan have no WHO death series),
        # summed from unrounded values in the mart so SQL and Python agree to the death
        **dict(zip(["excess_pooled_deaths", "reported_pooled_deaths", "excess_pooled_ratio"], (lambda r: (
            int(round(r[0])), int(r[1]), round(r[0] / r[1], 2)))(con.execute(
            "SELECT sum(excess_deaths_to_dec22), sum(reported_deaths_to_dec22) FROM mart.excess_panel "
            "WHERE reported_deaths_to_dec22 IS NOT NULL").fetchone()))),
        "excess_median_ratio": round(float(q09.excess_to_reported_ratio.median()), 2),
        "n_ratio_over_2": int((q09.excess_to_reported_ratio > 2).sum()),
        "n_reported_ge_excess": int((q09.gap_class == "reported >= excess").sum()),
        "biggest_rank_jump_country": str(moved.location),
        "biggest_rank_jump_places": int(moved.places_moved_up),
        "russia_ratio": float(q09.set_index("location").loc["Russia", "excess_to_reported_ratio"]),
        "q10_q1_median_later_excess": float(q10.iloc[0].median_excess_pm_jul21_dec22),
        "q10_q5_median_later_excess": float(q10.iloc[-1].median_excess_pm_jul21_dec22),
        "q10_q1_median_age65": float(q10.iloc[0].median_pct_aged_65_plus),
        "q10_q5_median_age65": float(q10.iloc[-1].median_pct_aged_65_plus),
        "dq_checks_total": int(len(dq)),
        "dq_checks_error_level": int((dq.severity == "error").sum()),
    }
    return n


def main() -> None:
    con = db.connect(DB_PATH, read_only=True)
    print("Running analysis queries")
    q = run_queries(con)
    print("Drawing charts")
    fig_headline(q["q09"])
    fig_global_weekly(q["q02"])
    fig_continent_share(q["q03"])
    fig_vaccination_pitfall(q["q05"])
    fig_rollout(q["q06"])
    fig_waves_heatmap(con)
    fig_excess_gap_classes(q["q09"])
    nums = headline_numbers(con, q)
    results.update(RESULTS, "sql", nums)
    for k, v in nums.items():
        print(f"  {k:<40} {v}")


if __name__ == "__main__":
    main()
