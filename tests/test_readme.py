"""Every headline number in the README must match reports/results.json, so the
README cannot drift away from the code that produced it."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
README = (ROOT / "README.md").read_text(encoding="utf-8").replace("\u2212", "-")  # typographic minus
R = json.loads((ROOT / "reports" / "results.json").read_text())
S, P = R["sql"], R["python"]


def present(text: str) -> None:
    assert text in README, f"README does not contain: {text!r}"


def test_sql_numbers_in_readme():
    present(f"{S['reported_pooled_deaths']:,} reported, {S['excess_pooled_deaths']:,} excess")
    present(f"{S['excess_pooled_ratio']:.2f}×")
    present(f"**{S['n_ratio_over_2']} of {S['excess_panel_countries'] - 2}**")
    present(f"median ratio {S['excess_median_ratio']:.2f}")
    present(f"{S['biggest_rank_jump_country']}, up {S['biggest_rank_jump_places']} places")
    present(f"{S['russia_ratio']:.2f}× its reported deaths")
    present(f"above 100% in {S['tutorial_over_100_countries']} of {S['tutorial_countries_compared']} countries")
    present(f"{S['tutorial_max_country']}: {S['tutorial_max_pct']}%")
    present(f"{S['europe_americas_pct_population']}% of the world's population, {S['europe_americas_pct_deaths']}% of reported deaths")
    present(f"{S['pct_deadliest_wave_delta_or_rollout']}% of countries")
    present(f"{S['deadliest_week_deaths']:,} reported deaths")
    present(f"after {S['median_days_to_50_europe']:.0f} days")
    present(f"after {S['median_days_to_50_africa']:.0f} days")
    present(f"Only {S['n_reached_50']} of {S['n_rollout_countries']} countries")
    present(f"{S['pct_zero_death_days']}% of country-days")
    present(f"{S['duplicated_location_days']:,} location-days")
    present(f"{S['source_rows']:,} rows")
    present(f"{S['dq_checks_total']} checks")
    present(f"{S['dq_checks_error_level']} error-level checks")
    present(f"(median {S['q10_q5_median_age65']}% vs {S['q10_q1_median_age65']}% aged 65+)")


def test_python_numbers_in_readme():
    present(f"95% bootstrap CI {P['pooled_ratio_ci_low']:.2f} to {P['pooled_ratio_ci_high']:.2f}")
    present(f"Spearman ρ = {P['spearman_reported_vs_excess']}")
    present(f"**-{abs(P['vax_coef_per_10pp'])} per million** (95% CI -{abs(P['vax_ci_low'])} to -{abs(P['vax_ci_high'])}, "
            f"p = {P['vax_p_value']}, n = {P['regression_n']})")
    present(f"| Baseline (n = {P['regression_n']}) | -{abs(P['vax_coef_per_10pp'])} (95% CI -{abs(P['vax_ci_low'])} to -{abs(P['vax_ci_high'])}) | yes |")
    present(f"about {P['coef_pct_of_mean']}% of the average")
    present(f"only {P['robustness_significant']} of {P['robustness_specs']} specifications are significant at 5%")
    present(f"ranges from -{abs(P['robustness_min_coef'])} to -{abs(P['robustness_max_coef'])}")
    present(f"(-{abs(P['no_controls_coef'])}), because")
    present(f"n = {P['regression_n']}, R² = {P['regression_r2']}, largest VIF {P['max_vif']}")
    present(f"| Stale coverage readings included (n = {P['regression_n'] + 3}) | {P['stale_included_coef']} |")
    present(f"| Fully vaccinated instead of first dose | {P['full_vax_coef']} | no |")
    present(f"| Coverage on 30 Sep 2021 | {P['sep_coef']} | no |")
    present(f"| Outside Europe (n = 40) | {P['outside_europe_coef']} | no |")
    present(f"| Population-weighted | {P['wls_coef']} | no |")
    present(f"| Europe only (n = 33) | {P['europe_coef']} | yes |")
    assert P["stale_excluded"] == "Algeria, Kuwait, Nicaragua"
    assert P["robustness_all_negative"] is True and P["full_vax_p"] >= 0.05
