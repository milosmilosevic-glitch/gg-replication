# Diagnosis of the Stage 2 deviations (Run 1 and Run 2) against Stage 1.
# Written by Claude Code as an analysis tool, like the stress test. It is NOT a
# correction of the Stage 2 scripts: 05_stage2/run1_script_original.R and
# run2_script_original.R stay untouched and remain the results of Run 1 and Run 2.
#
# Idea: one function builds the stacked sample and estimates Table 3, column 2
# under a set of switches. Each switch has the choice of Run 1 / Run 2 and the
# choice of the authors' code (03_stage1/3_Sample.do lines 196-381):
#
#   period    FALSE = no restriction (Run 1)      TRUE = years 1999-2021 (Run 2, CHANGE 1)
#   shock     "ai5"     = treated in y if NAS in y and NAS == 0 in all five
#                         preceding calendar years, all observed; first event
#                         per county only (Run 1 and Run 2)
#             "authors" = every switch 0 -> 1 against the previous observation,
#                         first observation never a switch; units with another
#                         switch in the pre-window dropped (3_Sample.do 196-200, 308-312)
#   controls  "never_nas" = NAS == 0 in every observed year (Run 1)
#             "no_switch" = no switch against the previous observation (Run 2,
#                           CHANGE 2; equals the authors' never_treated)
#   obs_g     FALSE = controls enter every cohort (Run 1, Run 2)
#             TRUE  = controls enter a cohort only if observed in its treatment
#                     year (authors, 3_Sample.do 232, 252-255)
#   value     "winsor" = Bank Regulatory Oversight winsorized 1/99 on the panel
#                        (Run 1, Run 2)   "raw" = as stored (authors)
#   agg       "mean" (Run 1) / "median" (Run 2, CHANGE 3; authors) of the
#             pre-period values of a cohort-county
#   threshold "units"     = median over cohort-counties of the final sample,
#                           each counted once (Run 1, Run 2)
#             "rows_full" = median over all rows of the full stack incl.
#                           not-yet-treated controls (authors, 3_Sample.do 354)
#   sample    "ai"      = drop units without pre-period value and cohorts
#                         without treated counties, estimate once (Run 1, Run 2)
#             "authors" = estimate on the full stack incl. not-yet-treated
#                         controls, keep the estimation sample, then keep only
#                         treated and never-treated units and estimate again
#                         (3_Sample.do 373-381)
#
# The model is the same in all variants and in all three implementations:
#   y(t+1) ~ Nonattain + Nonattain x High + Post x High + 5 controls
#            | cohort-county FE + cohort-year FE, SE clustered by cohort-county
# fixest's default treatment of singletons is used throughout (as in both runs).
#
# Checks built in: variant R1 must reproduce 05_stage2/run1_results.txt, R2 must
# reproduce run2_results.txt, and AU (all authors' choices) must equal Stage 1
# (N 251,051, interaction 6.4805, Nonattain -7.4155). On invented data all three
# matched exactly (AU against the authors' Stata code, incl. standard errors).
# If any of them fails on the real data, the decomposition must not be read.
#
# Notes for reading the variants:
# - "threshold = units" means the cohort-counties of the final sample under
#   sample = "ai", but the cohort-counties of the full stack before e(sample)
#   under sample = "authors" (so AU-threshold_units is not R2's threshold).
# - "shock" bundles four things (five observed clean years, first event only,
#   all switches, contamination drop); "period" is expected to change nothing,
#   because the file already covers 1999-2021 only.
#
# Usage (run by the user; prints and writes aggregates only):
#   cd "<folder of county_year_panel.dta>" && Rscript --vanilla /abs/path/diagnose_stage2.R
# Output: diagnosis_results.csv next to the data file (delete it before a re-run).

panel_path <- "county_year_panel.dta"

suppressPackageStartupMessages({
  library(haven)
  library(data.table)
  library(fixest)
})
out_path <- file.path(dirname(panel_path), "diagnosis_results.csv")
if (file.exists(out_path)) stop("target exists, nothing written: ", out_path)

raw <- haven::read_dta(panel_path)
vars <- c("county_fips", "year", "f_caarel2population", "overall_nas", "sev_ea_lendw",
          "contr_gdpgr", "contr_uemprate", "contr_laborforce", "contr_pop_gr",
          "contr_percapita_income")
miss <- setdiff(vars, names(raw))
if (length(miss)) stop("columns missing: ", paste(miss, collapse = ", "))
dt0 <- as.data.table(lapply(raw[vars], function(x) as.numeric(haven::zap_labels(x))))
rm(raw)
if (anyDuplicated(dt0, by = c("county_fips", "year"))) stop("duplicate county-years")
setkey(dt0, county_fips, year)
controls_vars <- c("contr_gdpgr", "contr_laborforce", "contr_uemprate",
                   "contr_percapita_income", "contr_pop_gr")

winsorize <- function(x, probs = c(0.01, 0.99)) {   # as in both runs (type 2 = Stata)
  q <- quantile(x, probs = probs, na.rm = TRUE, type = 2, names = FALSE)
  pmin(pmax(x, q[1]), q[2])
}

run_variant <- function(o) {
  d <- copy(dt0)
  if (o$period) d <- d[year >= 1999 & year <= 2021]
  d[, ov := if (o$value == "winsor") winsorize(sev_ea_lendw) else sev_ea_lendw]

  # switch against the previous row of the county (authors; Run 2 uses the
  # previous non-missing row, identical when overall_nas has no missing values)
  setorder(d, county_fips, year)
  d[, prev_nas := shift(overall_nas), by = county_fips]
  d[, sw := as.integer(!is.na(overall_nas) & overall_nas == 1 & !is.na(prev_nas) & prev_nas == 0)]

  # ---- treatment events
  if (o$shock == "ai5") {
    cand <- d[overall_nas == 1, .(county_fips, treat_year = year)]
    pre <- cand[, .(year = treat_year - 1:5), by = .(county_fips, treat_year)]
    pre <- merge(pre, d[, .(county_fips, year, overall_nas)], by = c("county_fips", "year"), all.x = TRUE)
    q <- pre[, .(clean = all(!is.na(overall_nas) & overall_nas == 0)), by = .(county_fips, treat_year)]
    events <- q[clean == TRUE, .(treat_year = min(treat_year)), by = county_fips]
  } else {
    events <- d[sw == 1, .(county_fips, treat_year = year)]
  }

  # ---- controls
  if (o$controls == "never_nas") {
    st <- d[, .(bad = any(overall_nas == 1, na.rm = TRUE), n = sum(!is.na(overall_nas))), by = county_fips]
  } else {
    st <- d[, .(bad = any(sw == 1), n = sum(!is.na(overall_nas))), by = county_fips]
  }
  control_ids <- st[bad == FALSE & n > 0, county_fips]
  control_ids <- setdiff(control_ids, events$county_fips)

  # not-yet-treated controls (authors): counties with a switch whose first
  # switch comes after the cohort year; needed only for the authors' threshold
  # and sample
  need_ny <- o$threshold == "rows_full" || o$sample == "authors"
  first_sw <- d[sw == 1, .(min_sw = min(year)), by = county_fips]

  cohorts <- sort(unique(events$treat_year))
  st_list <- lapply(cohorts, function(g) {
    tr <- events[treat_year == g, county_fips]
    obs_g <- d[year == g, county_fips]
    ct <- if (o$obs_g) intersect(control_ids, obs_g) else control_ids
    ny <- if (need_ny) setdiff(intersect(first_sw[min_sw > g, county_fips], obs_g), c(tr, ct)) else numeric(0)
    x <- d[county_fips %in% c(tr, ct, ny) & year >= g - 5 & year <= g + 5]
    x[, `:=`(cohort = g, treated = as.integer(county_fips %in% tr),
             notyet = as.integer(county_fips %in% ny))]
    x
  })
  s <- rbindlist(st_list)
  s[, rel := year - cohort]
  if (o$shock == "authors") {   # drop units with another switch in the pre-window
    s[, contam := any(sw == 1 & rel < 0), by = .(cohort, county_fips)]
    s <- s[contam == FALSE][, contam := NULL]
  }
  s[, post := as.integer(rel >= 0)]
  s[, nonattain := treated * post]

  # ---- pre-period exposure per cohort-county and High Oversight
  pe <- s[rel < 0, .(v = if (o$agg == "mean") mean(ov, na.rm = TRUE) else median(ov, na.rm = TRUE),
                     n_pre = sum(!is.na(ov))), by = .(cohort, county_fips)]
  pe <- pe[n_pre > 0]
  s <- merge(s, pe[, .(cohort, county_fips, v)], by = c("cohort", "county_fips"), all.x = TRUE)
  s <- s[!is.na(v)]                                   # unclassifiable units leave
  thr_full <- median(s$v)                             # authors: all rows of the full stack
  if (o$sample == "ai") {
    s <- s[notyet == 0]
    keep <- s[, .(k = any(treated == 1)), by = cohort][k == TRUE, cohort]
    s <- s[cohort %in% keep]
  }
  thr <- if (o$threshold == "rows_full") thr_full else
    median(unique(s[notyet == 0, .(cohort, county_fips, v)])$v)
  s[, high := as.integer(v > thr)]
  share_high <- mean(unique(s[notyet == 0, .(cohort, county_fips, high)])$high)

  s[, post_high := post * high]
  s[, nonattain_high := nonattain * high]
  s[, cc := paste(cohort, county_fips, sep = "_")]
  fml <- as.formula(paste("f_caarel2population ~ nonattain + nonattain_high + post_high +",
                          paste(controls_vars, collapse = " + "), "| cc + cohort^year"))
  if (o$sample == "authors") {
    m0 <- feols(fml, data = s, cluster = ~cc, notes = FALSE)
    s <- s[obs(m0)]                                     # estimation sample of the full stack
    s <- s[notyet == 0]                                 # treated and never-treated units
  }
  m <- feols(fml, data = s, cluster = ~cc, notes = FALSE)
  k <- c("nonattain", "nonattain_high")
  if (!all(k %in% names(coef(m)))) stop("coefficient dropped in variant ", o$id)
  ct <- coeftable(m)[k, , drop = FALSE]; V <- vcov(m)[k, k]
  sm <- sum(coef(m)[k]); se_sm <- sqrt(V[1, 1] + V[2, 2] + 2 * V[1, 2])
  dft <- fixest::degrees_freedom(m, type = "t")
  used <- s[obs(m)]
  data.table(variant = o$id, n_obs = nobs(m), n_counties = uniqueN(used$county_fips),
             n_treated = uniqueN(used[treated == 1, county_fips]),
             n_control = uniqueN(used[treated == 0, county_fips]),
             n_cohorts = uniqueN(used$cohort), threshold = thr, share_high = share_high,
             b_nonattain = ct[1, 1], se_nonattain = ct[1, 2], p_nonattain = ct[1, 4],
             b_interaction = ct[2, 1], se_interaction = ct[2, 2], p_interaction = ct[2, 4],
             sum = sm, se_sum = se_sm, p_sum = 2 * pt(abs(sm / se_sm), dft, lower.tail = FALSE),
             r2 = as.numeric(fitstat(m, ~r2)$r2))
}

base_r1 <- list(period = FALSE, shock = "ai5", controls = "never_nas", obs_g = FALSE,
                value = "winsor", agg = "mean", threshold = "units", sample = "ai")
base_r2 <- modifyList(base_r1, list(period = TRUE, controls = "no_switch", agg = "median"))
base_au <- list(period = TRUE, shock = "authors", controls = "no_switch", obs_g = TRUE,
                value = "raw", agg = "median", threshold = "rows_full", sample = "authors")
v <- function(id, base, ch = list()) c(list(id = id), modifyList(base, ch))
variants <- list(
  v("R1", base_r1),                                        # must equal run1_results.txt
  v("R1+median", base_r1, list(agg = "median")),
  v("R1+no_switch", base_r1, list(controls = "no_switch")),
  v("R2", base_r2),                                        # must equal run2_results.txt
  v("R2+shock_authors", base_r2, list(shock = "authors")),
  v("R2+obs_g", base_r2, list(obs_g = TRUE)),
  v("R2+raw", base_r2, list(value = "raw")),
  v("R2+threshold_rows_full", base_r2, list(threshold = "rows_full")),
  v("R2+sample_authors", base_r2, list(sample = "authors")),
  v("AU", base_au),                                        # should be close to Stage 1
  v("AU-shock_ai5", base_au, list(shock = "ai5")),
  v("AU-no_obs_g", base_au, list(obs_g = FALSE)),
  v("AU-winsor", base_au, list(value = "winsor")),
  v("AU-threshold_units", base_au, list(threshold = "units")),
  v("AU-sample_ai", base_au, list(sample = "ai"))
)

res <- rbindlist(lapply(variants, function(o) {
  cat("variant", o$id, "\n")
  tryCatch(run_variant(o), error = function(e) {
    message("variant ", o$id, " failed: ", conditionMessage(e))
    data.table(variant = o$id)
  })
}), fill = TRUE)
res[, fixest_version := as.character(packageVersion("fixest"))]
fwrite(res, out_path)
show <- copy(res)
num <- names(show)[vapply(show, is.numeric, logical(1))]
show[, (num) := lapply(.SD, function(x) signif(x, 6)), .SDcols = num]
print(show[, .(variant, n_obs, n_treated, n_control, threshold, share_high,
               b_nonattain, p_nonattain, b_interaction, p_interaction, sum, p_sum)], row.names = FALSE)
cat("\nwritten", out_path, "\n")
