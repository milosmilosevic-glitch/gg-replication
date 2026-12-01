# Variable Map – Gallemore & Giese (2026), Table 3, column 2

Part of the replication pack. For every variable and design element that enters the focal estimate, the map lists:

- the paper's definition (Appendix B, or the text where Appendix B is silent);
- its name and construction in the authors' code (`03_stage1/` = unchanged active code of `02_package/`);
- its name in the AI scripts of Run 1 and Run 2 (`05_stage2/run1_script_original.R`, `run2_script_original.R`);
- where the AI differs from the authors, with the documentation gap (G1–G7, report Table "gaps") or the error class.

The effects on the estimate come from the diagnosis (`05_stage2/diagnosis/diagnosis_results.csv`). Line numbers refer to the files in `03_stage1/`. Variables of other tables are not included. All information comes from code, schemas and aggregate outputs; no data file was read to compile this map.

Both AI runs start from the authors' county-year panel `county_year_panel.dta` (written by `3_Sample.do`, line 181). They therefore share the authors' dependent variable, NAS status, raw exposure and controls. They differ from the exposure winsorizing (G4) and, in Run 2, the sample period (CHANGE 1) onward, and above all in the treatment definition and the High Oversight split.

## A. Dependent variable

| Element | Paper (Appendix B) | Authors' code | Run 1 | Run 2 | Difference |
|---|---|---|---|---|---|
| CAA Emissions, t+1 | County-level TRI emissions of Clean Air Act pollutants, scaled by lagged county population | `f_caarel2population = f.caarel2population`, with `caarel2population = caa_releases / l.population` (`3_Sample.do` 104–109); winsorized 1/99 % after the missing-value and 1999 filters (`winsor2 f_*`, line 157) | `f_caarel2population` (from the panel) | same as Run 1 | None (same input). The lead uses calendar `f.`, the shock the previous observation (finding 16). |

## B. Treatment

| Element | Paper | Authors' code | Run 1 | Run 2 | Difference |
|---|---|---|---|---|---|
| NAS status | County in nonattainment under the Clean Air Act (EPA Green Book) | `overall_nas = (nas_degree > 0)`, any pollutant (`3_Sample.do` 45–46) | `overall_nas` | `overall_nas` | None |
| Treatment event | County assigned NAS that was "not designated as having nonattainment status in the prior five years" (text); table notes speak of a "switch from attainment to nonattainment" | `ind_nas_shock = 1` if `overall_nas == 1` and the previous **observation** is 0; first observation never a shock; `shock_year` (lines 197–201) | Event in year *y* if NAS in *y* and NAS = 0 in all five preceding **calendar** years, all observed; first qualifying event per county (`events`, `treat_year`) | unchanged from Run 1 | **G6**, main source of Run 2's gap: 235 instead of 292 treated counties, 12 instead of 13 cohorts. Authors' rule: interaction 6.51 on Run 2's settings. |
| Cohort | Yearly cohort of counties newly in NAS | `group_id` = shock year (13 cohorts, 2004–2021) | `cohort` = `treat_year` (12 cohorts) | same as Run 1 | Follows from G6 |
| Event window | ±5 years around the cohort year | `keep if year <= group_id + 5` and `>= group_id − 5` (lines 303–304) | `year >= cy − 5 & year <= cy + 5` | same | None |
| Treated unit | Treatment county of the cohort | `treat = 1` if `time_to_treat != .`: county with a shock in the cohort year, also on a repeated shock; units with a shock in the pre-window removed (`ind_contaminated`, lines 308–312; `treat` line 315) | `treated = 1` for counties in `events` of the cohort | same | Part of **G6** (repeated switches, G2) |
| Control group | Counties that never switch into NAS (sheet and text) | `never_treated = (max(ind_nas_shock) == 0)`: counties in NAS throughout stay controls; not-yet-treated rows (`alt_control`) removed through `main_sample` (lines 205–206, 295–296, 376); controls enter a cohort only if observed in the cohort year (line 232) | `control_ids`: counties **never in NAS** in any year | `control_ids`: counties without a switch into NAS (`any_switch == FALSE`, CHANGE 2) | Run 1: **AI error** under the pre-registered rule (contradicts the sheet). Correcting it alone moves Run 1's interaction from 3.32 to 2.27, further from Stage 1, so it does not explain the gap. Run 2 corrected. Controls must be observed in the cohort year in the authors' code but not in the runs: **G7** (N and controls only). |
| Post | Years from the cohort year on | `post = (overall_event_time >= 0)` | `post = (rel_year >= 0)` | same | None |
| *Nonattain* | 1 for treatment counties in the cohort year and the five following years; 0 for their pre-years and for all controls | `post_treat = post × treat` | `nonattain = treated × post` | same | None in construction; values differ through G6 |

## C. Moderator

| Element | Paper | Authors' code | Run 1 | Run 2 | Difference |
|---|---|---|---|---|---|
| Bank Regulatory Oversight | Lagged bank-county small-business lending shares times an indicator for a severe enforcement action (SEA) in year *t*, summed to the county-year | `sev_ea_lendw = Σ ind_severe_enf × l_lending_weight` (`2_Data_Processing.do` 558–559); missing set to 0 (`3_Sample.do` 177–179); **not** winsorized. SEA spells capped at 10 years (`2_Data_Processing.do` 528–529); non-terminated SEAs count only in the year issued (finding 2) | `sev_ea_lendw`, winsorized 1/99 % on the panel (`oversight_w`) | same as Run 1 | **G4**: winsorizing; no effect on the estimate |
| Pre-period exposure of a unit | "above the sample median in the pre-nonattainment period" (Appendix B); fn. 13: "positive median value" | `median_sev_ea_lendw` = **median** of `sev_ea_lendw` over the unit's rows with `overall_event_time < 0` (unit `id_new` = cohort × county; line 353) | `pre_oversight` = **mean** of `oversight_w` over the unit's pre-years | `pre_oversight` = **median** (CHANGE 3, citing fn. 13) | **G1**, decisive for Run 1: mean → median alone moves the interaction from 3.33 (p .413) to 7.85 (p .009) |
| Threshold | "sample median" | `gr_median_pre_lendw_sev` = median of `median_sev_ea_lendw` over **all rows of the full stack**, incl. not-yet-treated (= 0; line 354) | `median_oversight` = median over cohort-county units (0.021) | median over units of the kept cohorts (0; CHANGE 4 fixed the order) | **G1** (sample for the median); no effect once the unit measure is the median, because the threshold is 0 on every basis |
| *High Oversight* | 1 if pre-period exposure is above the sample median | `split_lendw_ea_pre = (median_sev_ea_lendw > threshold)`, strict; units without pre-period rows stay missing and drop out (lines 355–356; finding 13) | `high = (pre_oversight > median_oversight)`, strict; units with `n_pre == 0` dropped | same as Run 1 | Authors and Run 2 (threshold 0): "high" means positive exposure in at least about half of the pre-years. Run 1 (mean, threshold 0.021): a single year of strong exposure can suffice. Share high: Run 1 0.50, Run 2 0.41. |
| *Nonattain × High Oversight* | Interaction of interest | `post_treat_highov = post_treat × split_lendw_ea_pre` | `nonattain_high = nonattain × high` | same | Values differ through G1 and G6 |
| Lower-level terms | Not stated | `post_highov` included; `treat_highov`, `treat`, `post`, `split_lendw_ea_pre` absorbed by the fixed effects (lines 362–364) | `post_high` included | same | **G5**: same choice as the authors; no effect |

## D. Control variables (year *t*, i.e. lagged relative to the t+1 outcome)

All five are built in `1_Data_Import_Cleaning.R` or `3_Sample.do`, winsorized 1/99 % on the county-year panel **before** the missing-value and 1999 filters (`3_Sample.do` line 94). Both runs take them from the panel unchanged.

| Control | Paper (Appendix B) | Authors' code | Runs 1 and 2 | Note |
|---|---|---|---|---|
| GDP Growth | Growth of state GDP (%) (BEA) | `contr_gdpgr = (gdp − lag(gdp)) / lag(gdp) × 100`, state level (`1_Data_Import_Cleaning.R` 604) | `contr_gdpgr` | None |
| Unemployment | County unemployment rate (%) (BLS) | `contr_uemprate = n_unemployed / laborforce × 100` (R 530, 542) | `contr_uemprate` | None |
| Labor Force | Natural log of county labor force (BLS) | `contr_laborforce = log(1 + laborforce)` (R 529) | `contr_laborforce` | Code uses log(1 + x), the paper says ln(x); negligible for county labor forces |
| Population Growth | Year-over-year county population growth (%) (Census) | `contr_pop_gr = (population − lag) / lag × 100` (R 672) | `contr_pop_gr` | None |
| Per Capita Income | Natural log of county per capita income (BEA) | `contr_percapita_income = ln(percapita_income)` (`3_Sample.do` 65) | `contr_percapita_income` | The missing-value filter `no_miss` lacks `!= .` for this control (finding 5); no effect on the estimate |

## E. Estimation

| Element | Paper | Authors' code | Run 1 | Run 2 | Difference |
|---|---|---|---|---|---|
| Fixed effects | Cohort × county and cohort × year | `absorb(county_fips#group_id group_id#year)` | `cohort_county + cohort^year` | same | None |
| Standard errors | Clustered by cohort-county | `vce(cluster county_fips#group_id)` | `cluster = ~cohort_county` | same | None |
| Estimator | OLS with high-dimensional FE | `reghdfe` (Stata) | `feols` (R `fixest` 0.14.2) | same | None; both drop singletons (Run 1: 243 rows, 209,466 → 209,223; Run 2: 249 rows) |
| Estimation sample | Not stated | `main_sample == 1` (treated and never-treated) within `e(sample)` of a first regression on the full stack (lines 374–381; finding 12) | all stacked rows of units with a pre-period, cohorts with treated counties | as Run 1, years restricted to 1999–2021 (CHANGE 1) | **G3**; no effect. Period: no effect. |
| Sum *Nonattain* + interaction | Implied effect under high oversight, F-test | `test post_treat_highov + post_treat = 0` (`4_Tests.do` line 320, after the column 2 regression in line 315) | `implied_est`, SE from the coefficient covariance, t-test with the model's degrees of freedom | same | None in method |

## F. Sample checkpoints

| Checkpoint | Published | Stage 1 | Run 1 | Run 2 |
|---|---|---|---|---|
| N (stacked) | 251,008 | 251,051 | 209,223 | 234,508 |
| Treated / control counties (estimation sample) | 292 / — | 292 / 2,096 | 235 / 1,951 | 235 / 2,222 |
| Cohorts | — | 13 | 12 | 12 |

Run 1 and Run 2 counts of control counties are from the diagnosis (estimation sample after singletons); the run output files count before singleton removal (1,981 and 2,254).
