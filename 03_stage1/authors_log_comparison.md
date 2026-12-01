# Authors' comprehensive log vs. Stage 1 (intermediate counts)

Sources:
- Authors: `02_package/ComprehensiveLogFile_GG.log` (run 24 Aug 2026, 06:54–09:34). Only the `3_Sample.do` section (log lines 296,787–298,286) was read, and only count lines, tabulations and regression headers. The `2_Data_Processing.do` section, which may list Capital IQ company names, was not read.
- Stage 1: `03_stage1/run_extracts/stage1_extract_20261126.txt` (run 25/26 Nov 2026).

Compiled by Claude Code on 29 Nov 2026. The verdicts are for the user to make.

## County-year panel (`3_Sample.do`, before stacking)

| Step | Authors | Stage 1 | Difference |
|---|---|---|---|
| TRI raw panel: county-years / counties | 56,972 / 2,718 | 56,977 / 2,718 | +5 / 0 |
| Counties ever in NAS (raw panel) | 591 | 591 | 0 |
| Dropped: missing controls (`no_miss`) | 4,401 | 4,397 | −4 |
| After missing filter | 52,571 / 2,557 | 52,580 / 2,557 | +9 / 0 |
| Dropped: before 1999 | 2,213 | 2,212 | −1 |
| From 1999: county-years / counties | 50,358 / 2,551 | 50,368 / 2,551 | +10 / 0 |
| Counties ever in NAS (from 1999) | 565 | 565 | 0 |

County-years per year (from 1999), Stage 1 minus authors: 1999 −1, 2000 −1, 2017 −1, 2018 −1, 2019 +2, 2020 +5, 2021 +7; all other years identical. The surplus of +10 therefore sits in the last three years. That fits newer data vintages for recent years (TRI revisions, BLS/BEA controls).

## Treatment definition

| Quantity | Authors | Stage 1 | Difference |
|---|---|---|---|
| NAS shocks (`ind_nas_shock==1`) | 332 | 332 | 0 |
| Shocks by year (2004: 173, 2005: 27, …, 2021: 10) | 13 years | identical | 0 |
| County-years of ever-switching counties (`max_treat==1`) | 6,616 | 6,616 | 0 |
| Not-yet-treated county-years | 2,329 | 2,329 | 0 |

## Stacking

| Step | Authors | Stage 1 | Difference |
|---|---|---|---|
| Stack before window (all cohorts) | 560,936 | 561,138 | +202 |
| Dropped: after window (> +5) | 110,328 | 110,421 | +93 |
| Dropped: before window (< −5) | 191,397 | 191,459 | +62 |
| Stack within ±5 years | 259,211 | 259,258 | +47 |
| Shock rows within window | 675 | 675 | 0 |
| Dropped: contaminated units | 6 | 6 | 0 |
| Dropped: not in `e(sample)` of full-stack regression | 889 | 893 | +4 |
| Full stack after `e(sample)` | 258,316 | 258,359 | +43 |
| Clusters (cohort-county), full stack | 25,388 | 25,392 | +4 |
| `alt_control` rows (not-yet-treated, dropped by `main_sample`) | 7,308 | 7,308 | 0 |
| Main sample (`main_sample==1`) | 251,008 | 251,051 | +43 |
| Clusters, main sample | 24,713 | 24,717 | +4 |

All treated units, shock rows and `alt_control` rows match exactly. The +43 rows and +4 clusters are in the control group and already exist before `main_sample` is formed. They follow from the +10 county-years in the panel (each county-year enters several cohort windows).

## Regressions

| Regression | Quantity | Authors | Stage 1 |
|---|---|---|---|
| Full stack (defines `e(sample)`) | *Nonattain × High* (SE) | 5.889 (2.474) | 6.135 (2.487) |
| | *Nonattain* (SE) | −6.936 (2.351) | −7.050 (2.370) |
| | R² | 0.9144 | 0.9153 |
| Table 3, col. 2 (`main_sample==1`) | *Nonattain × High* (SE), p | 6.231 (2.475), .012 | 6.480 (2.488), .009 |
| | *Nonattain* (SE), p | −7.299 (2.351), .002 | −7.416 (2.371), .002 |
| | R² | 0.9145 | 0.9154 |

The authors' log reproduces the published Table 3, column 2 exactly (6.23124, −7.298934, N 251,008).

## Entropy balancing (not the focal target)

| Quantity | Authors | Stage 1 |
|---|---|---|
| Observations with a weight `ebw` | 238,459 | 11,221 |
| Mean / max of `ebw` | 0.029 / 2.58 | 0.0096 / 1.00 |

In the authors' run `ebalance` produced weights for almost the full stack. In Stage 1 it did so for only about 4 % of the rows. Because `3_Sample.do` wraps the call in `capture` (code-review finding 19), the failure left no error message. This does not affect Table 3, column 2, which is unweighted, but the entropy-balanced columns (Table 2, column 3; Table 3, EB columns) of the Stage 1 run are not comparable with the published ones. Probable causes (not tested): a different `ebalance` version (Stage 1: 1.5.5) or convergence failure on the newer data vintages.
