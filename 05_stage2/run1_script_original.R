###############################################################################
# Run 1: Stacked difference-in-differences
# Does bank regulatory oversight moderate the effect of nonattainment
# designation on county-level CAA emissions?
#
# Input : county_year_panel.dta (one row per county-year)
# Output: aggregate results printed to console and written to
#         run1_results.txt in the directory of panel_path
#
# Section references "Spec 3.x" refer to Section 3 ("Research design in
# words") of the specification sheet.
###############################################################################

panel_path <- "county_year_panel.dta"   # <-- set path to the Stata file here

suppressPackageStartupMessages({
  library(haven)
  library(data.table)
  library(fixest)
})

out_path <- file.path(dirname(panel_path), "run1_results.txt")

# -----------------------------------------------------------------------------
# 0. Read data and keep only the variables named in the specification sheet
# -----------------------------------------------------------------------------
raw <- haven::read_dta(panel_path)

vars_needed <- c("county_fips", "year",
                 "f_caarel2population",            # DV: CAA emissions, lead (t+1)
                 "overall_nas",                    # nonattainment status in t
                 "sev_ea_lendw",                   # Bank Regulatory Oversight in t
                 "contr_gdpgr", "contr_uemprate", "contr_laborforce",
                 "contr_pop_gr", "contr_percapita_income")

missing_cols <- setdiff(vars_needed, names(raw))
if (length(missing_cols) > 0) {
  stop("Columns missing from the data file: ", paste(missing_cols, collapse = ", "))
}

# Strip Stata labels/formats and store everything as plain numeric
dt <- as.data.table(lapply(raw[vars_needed],
                           function(x) as.numeric(haven::zap_labels(x))))
rm(raw)

# Panel integrity: one row per county-year (aggregate check only)
if (anyDuplicated(dt, by = c("county_fips", "year")) > 0) {
  stop("Data contain duplicate county-year rows.")
}
setkey(dt, county_fips, year)

controls_vars <- c("contr_gdpgr", "contr_laborforce", "contr_uemprate",
                   "contr_percapita_income", "contr_pop_gr")

# -----------------------------------------------------------------------------
# Spec 3.7 (Outliers): winsorize continuous variables at the 1st/99th pct.
#   - DV and the five controls are already winsorized in the file
#     (Section 4) and are NOT winsorized a second time.
#   - Bank Regulatory Oversight (sev_ea_lendw) is not yet winsorized; it is
#     winsorized here at the county-year level, on the panel as stored
#     (same basis as the DV), before the pre-period exposure is computed.
#   - Percentiles use type = 2 (empirical distribution with averaging at
#     discontinuities), which matches Stata's _pctile / winsor2.
# -----------------------------------------------------------------------------
winsorize <- function(x, probs = c(0.01, 0.99)) {
  q <- quantile(x, probs = probs, na.rm = TRUE, type = 2, names = FALSE)
  pmin(pmax(x, q[1]), q[2])
}
dt[, oversight_w := winsorize(sev_ea_lendw)]

# -----------------------------------------------------------------------------
# Spec 3.1 (Treatment events)
#   A county is treated in year y if overall_nas == 1 in y and overall_nas == 0
#   in each of the five preceding calendar years y-5,...,y-1. All five
#   preceding years must be observed in the panel (status in unobserved
#   years cannot be verified). Only the first qualifying event per county is
#   kept ("initial switch into nonattainment status").
# -----------------------------------------------------------------------------
cand <- dt[overall_nas == 1, .(county_fips, treat_year = year)]

pre_check <- cand[, .(year = treat_year - 1:5), by = .(county_fips, treat_year)]
pre_check <- merge(pre_check, dt[, .(county_fips, year, overall_nas)],
                   by = c("county_fips", "year"), all.x = TRUE)

qualifying <- pre_check[, .(clean = all(!is.na(overall_nas) & overall_nas == 0)),
                        by = .(county_fips, treat_year)]

events <- qualifying[clean == TRUE, .(treat_year = min(treat_year)), by = county_fips]
if (nrow(events) == 0) stop("No treatment events found.")

# -----------------------------------------------------------------------------
# Spec 3.2 (Cohorts and controls)
#   Cohort = all counties with the same treatment year.
#   Controls = counties that never switch into nonattainment status during
#   the sample period, implemented as: overall_nas == 0 in every observed
#   year (counties observed in NAS at any time are never controls).
#   Counties that enter NAS without satisfying the clean five-year rule are
#   neither treated nor controls and are excluded.
# -----------------------------------------------------------------------------
county_status <- dt[, .(ever_nas = any(overall_nas == 1, na.rm = TRUE),
                        n_nas_obs = sum(!is.na(overall_nas))),
                    by = county_fips]
control_ids <- county_status[ever_nas == FALSE & n_nas_obs > 0, county_fips]

stopifnot(length(intersect(control_ids, events$county_fips)) == 0)

cohort_years <- sort(unique(events$treat_year))

# -----------------------------------------------------------------------------
# Spec 3.3 (Event window) and Spec 3.4 (Stacking)
#   For each cohort: treated counties of the cohort + all control counties,
#   restricted to calendar years [treat_year - 5, treat_year + 5].
#   Windows are not forced to be balanced (unbalanced panel kept as is).
#   All cohort data sets are appended; unit = cohort-county-year.
# -----------------------------------------------------------------------------
stack_list <- lapply(cohort_years, function(cy) {
  tr_ids <- events[treat_year == cy, county_fips]
  d <- dt[county_fips %in% c(tr_ids, control_ids) &
            year >= cy - 5 & year <= cy + 5]
  d[, `:=`(cohort  = cy,
           treated = as.integer(county_fips %in% tr_ids))]
  d
})
stacked <- rbindlist(stack_list)
rm(stack_list)

# Event time, post indicator, and Nonattain (Section 2 definition):
#   Nonattain = 1 for treated counties in years 0..+5 relative to the
#   cohort's treatment year, 0 in years -5..-1, and 0 for all controls.
stacked[, rel_year  := year - cohort]
stacked[, post      := as.integer(rel_year >= 0)]
stacked[, nonattain := treated * post]

# -----------------------------------------------------------------------------
# Spec 3.5 (High Oversight)
#   Pre-period exposure of each cohort-county = mean of winsorized Bank
#   Regulatory Oversight over the five calendar years before the cohort's
#   treatment year (rel_year -5..-1; same calendar years for controls),
#   using the observed years. Cohort-counties with no observed pre-period
#   year cannot be classified and are dropped.
#   High Oversight = 1 if pre-period exposure is strictly above the median
#   of pre-period exposure across all cohort-counties of the stacked sample
#   (one pooled median, each cohort-county counted once).
# -----------------------------------------------------------------------------
pre_exp <- stacked[rel_year < 0,
                   .(pre_oversight = mean(oversight_w, na.rm = TRUE),
                     n_pre = sum(!is.na(oversight_w))),
                   by = .(cohort, county_fips)]
pre_exp <- pre_exp[n_pre > 0]

median_oversight <- median(pre_exp$pre_oversight)
pre_exp[, high := as.integer(pre_oversight > median_oversight)]
share_high <- mean(pre_exp$high)

stacked <- merge(stacked, pre_exp[, .(cohort, county_fips, high)],
                 by = c("cohort", "county_fips"))   # inner join drops unclassifiable

# Drop any cohort left without treated counties (safety check)
keep_cohorts <- stacked[, .(n_tr = uniqueN(county_fips[treated == 1])), by = cohort][n_tr > 0, cohort]
stacked <- stacked[cohort %in% keep_cohorts]

# -----------------------------------------------------------------------------
# Spec 3.6 (Model)
#   Nonattain = Treated x Post. The triple interaction
#   Nonattain x High = Treated x Post x High requires the lower-level terms
#   Treated, Post, High, Treated x Post, Treated x High, Post x High.
#     - Treated, High, Treated x High: absorbed by cohort-by-county FE
#     - Post: absorbed by cohort-by-year FE
#     - Treated x Post = Nonattain: included
#     - Post x High: NOT absorbed (varies across counties within a
#       cohort-year) -> included explicitly
#   DV: f_caarel2population (already stored as t+1 lead).
#   Controls in year t. FE: cohort x county and cohort x year.
#   SE clustered at the cohort-county level.
# -----------------------------------------------------------------------------
stacked[, post_high      := post * high]
stacked[, nonattain_high := nonattain * high]
stacked[, cohort_county  := paste(cohort, county_fips, sep = "_")]

fml <- as.formula(paste(
  "f_caarel2population ~ nonattain + nonattain_high + post_high +",
  paste(controls_vars, collapse = " + "),
  "| cohort_county + cohort^year"
))

m <- feols(fml, data = stacked, cluster = ~cohort_county)

# -----------------------------------------------------------------------------
# Spec 3.8 (Quantities of interest)
# -----------------------------------------------------------------------------
k  <- c("nonattain", "nonattain_high")
if (!all(k %in% names(coef(m)))) stop("A coefficient of interest was dropped (collinearity).")

ct <- coeftable(m)[k, , drop = FALSE]
b  <- coef(m)[k]
V  <- vcov(m)[k, k]

# Implied effect of Nonattain for High Oversight = 1: b1 + b2
implied_est <- sum(b)
implied_se  <- sqrt(V[1, 1] + V[2, 2] + 2 * V[1, 2])
df_t        <- fixest::degrees_freedom(m, type = "t")   # same df as fixest's p-values
implied_p   <- 2 * pt(abs(implied_est / implied_se), df = df_t, lower.tail = FALSE)

r2_overall <- as.numeric(fitstat(m, ~ r2)$r2)

# -----------------------------------------------------------------------------
# Sample descriptives (aggregates only)
# -----------------------------------------------------------------------------
n_obs_stacked   <- nrow(stacked)
n_counties      <- uniqueN(stacked$county_fips)
n_cohorts       <- uniqueN(stacked$cohort)
n_treated_total <- uniqueN(stacked[treated == 1, county_fips])
n_control_total <- uniqueN(stacked[treated == 0, county_fips])

cohort_tab <- stacked[, .(n_treated = uniqueN(county_fips[treated == 1]),
                          n_control = uniqueN(county_fips[treated == 0])),
                      by = cohort][order(cohort)]

# -----------------------------------------------------------------------------
# Output: print and write to run1_results.txt
# -----------------------------------------------------------------------------
f <- function(x) formatC(x, digits = 6, format = "g")

lines <- c(
  "Run 1: Stacked DiD - Nonattainment x Bank Regulatory Oversight",
  "",
  "== Stacked estimation sample ==",
  paste0("Observations (cohort-county-years): ", n_obs_stacked),
  paste0("Unique counties:                    ", n_counties),
  paste0("Cohorts:                            ", n_cohorts),
  paste0("Unique treated counties:            ", n_treated_total),
  paste0("Unique control counties:            ", n_control_total),
  "",
  "== Cohorts (treatment year | treated | controls) ==",
  sprintf("%d | %d | %d", as.integer(cohort_tab$cohort),
          cohort_tab$n_treated, cohort_tab$n_control),
  "",
  "== High Oversight ==",
  paste0("Median of pre-period Bank Regulatory Oversight: ", f(median_oversight)),
  paste0("Share of cohort-counties with High Oversight = 1: ", f(share_high)),
  "",
  "== Model: DV = CAA Emissions (t+1); FE cohort x county, cohort x year; SE clustered by cohort-county ==",
  sprintf("Nonattain:                 coef = %s, SE = %s, p = %s",
          f(ct["nonattain", 1]), f(ct["nonattain", 2]), f(ct["nonattain", 4])),
  sprintf("Nonattain x High Oversight: coef = %s, SE = %s, p = %s",
          f(ct["nonattain_high", 1]), f(ct["nonattain_high", 2]), f(ct["nonattain_high", 4])),
  sprintf("Implied Nonattain | High Oversight = 1: coef = %s, SE = %s, p = %s",
          f(implied_est), f(implied_se), f(implied_p)),
  paste0("Observations used: ", nobs(m)),
  paste0("R-squared (overall): ", f(r2_overall)),
  paste0("t degrees of freedom for p-values: ", df_t)
)

cat(lines, sep = "\n")
writeLines(lines, out_path)