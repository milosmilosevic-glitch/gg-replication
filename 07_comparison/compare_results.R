################################################################################
# Comparison table: published vs. Stage 1 vs. Stage 2 (Run 1, Run 2)
# Focal target: Table 3, column 2
#
# Written with AI support (Claude, Claude project). Works on aggregate
# regression output only (coefficients, SE, N, p-values) that the user enters
# in 07_comparison/results_input.csv. It never reads data files.
#
# The script reports deviations and the preregistered thresholds side by side.
# It does NOT assign "Reproduced / Partially reproduced / Diverged";
# that verdict is the user's (CLAUDE.md section 2, rule 3).
#
# Usage, from the project folder:
#   Rscript 07_comparison/compare_results.R
#   Rscript 07_comparison/compare_results.R path/to/results_input.csv
################################################################################

args    <- commandArgs(trailingOnly = TRUE)
in_file <- if (length(args) >= 1) args[1] else "07_comparison/results_input.csv"
out_dir <- dirname(in_file)

d <- read.csv(in_file, stringsAsFactors = FALSE, strip.white = TRUE, colClasses = "character")
stopifnot(all(c("source", "quantity", "value") %in% names(d)))

# Strict parsing: empty cells are "not yet available"; anything else must be a plain number
# with a decimal point (no thousands separators, no decimal comma, no "<0.001").
raw <- trimws(d$value)
raw[is.na(raw) | raw == "NA"] <- ""
num <- suppressWarnings(as.numeric(raw))
bad <- raw != "" & is.na(num)
if (any(bad)) {
  stop("Cannot read these values as numbers: ",
       paste0(d$source[bad], "/", d$quantity[bad], " = '", raw[bad], "'", collapse = "; "))
}
d$value <- num

sources <- c("published", "stage1", "stage2_run1", "stage2_run2")
unknown <- setdiff(unique(d$source), sources)
if (length(unknown) > 0) stop("Unknown source(s): ", paste(unknown, collapse = ", "))
dup <- duplicated(d[, c("source", "quantity")])
if (any(dup)) stop("Duplicate source/quantity rows in the input file.")

val <- function(s, q) {
  v <- d$value[d$source == s & d$quantity == q]
  if (length(v) == 1) v else NA_real_
}

# Significance level as number of stars: 3 = p < 0.01, 2 = p < 0.05, 1 = p < 0.10, 0 = p >= 0.10
stars_from_p <- function(p) {
  if (is.na(p)) return(NA_real_)
  if (p < 0.01) return(3)
  if (p < 0.05) return(2)
  if (p < 0.10) return(1)
  0
}
# Published table gives stars, not p-values; other sources give p-values.
stars_of <- function(s, coef) {
  if (s == "published") val(s, paste0("sigstars_", coef)) else stars_from_p(val(s, paste0("p_", coef)))
}

pct_dev <- function(x, ref) {
  if (is.na(x) || is.na(ref) || ref == 0) return(NA_real_)
  100 * (x - ref) / abs(ref)
}

# Reference for Stage 2: Stage 1 if available, otherwise the published value (fallback, CLAUDE.md section 9)
s1 <- d$value[d$source == "stage1"]
stage1_available <- length(s1) > 0 && all(!is.na(s1))
if (any(!is.na(s1)) && !stage1_available) {
  stop("Stage 1 is only partly filled in. Enter all Stage 1 values or leave all of them empty.")
}
ref_source <- if (stage1_available) "stage1" else "published"

rows <- list()
add_row <- function(label, vals, threshold) {
  ref <- vals[[ref_source]]
  rows[[length(rows) + 1]] <<- data.frame(
    quantity             = label,
    published            = vals[["published"]],
    stage1               = vals[["stage1"]],
    stage2_run1          = vals[["stage2_run1"]],
    stage2_run2          = vals[["stage2_run2"]],
    dev_stage1_vs_published_pct = pct_dev(vals[["stage1"]], vals[["published"]]),
    dev_run1_vs_ref_pct  = pct_dev(vals[["stage2_run1"]], ref),
    dev_run2_vs_ref_pct  = pct_dev(vals[["stage2_run2"]], ref),
    preregistered_threshold = threshold,
    stringsAsFactors = FALSE
  )
}
vals_of <- function(q) setNames(lapply(sources, val, q = q), sources)

thr_n    <- "Reproduced: within +/-1 %; partially: 1-5 %; diverged: > 5 %"
thr_coef <- "Reproduced: same sign, within +/-10 %; partially: same sign, > 10 %; diverged: sign change"
thr_inf  <- "Reproduced: same level; partially: one level off; diverged: interaction insignificant at 10 %"
thr_sum  <- "Checked only: p on the same side of 0.10 as published (0.180)"

add_row("N (observations)",               vals_of("n_obs"),          thr_n)
add_row("Unique counties",                vals_of("n_counties"),     "Checkpoint (no threshold)")
add_row("Nonattain: coefficient",         vals_of("b_nonattain"),    thr_coef)
add_row("Nonattain: SE",                  vals_of("se_nonattain"),   "Reported (no threshold)")
add_row("Nonattain: stars (0-3)",
        setNames(lapply(sources, stars_of, coef = "nonattain"), sources), thr_inf)
add_row("Interaction: coefficient",       vals_of("b_interaction"),  thr_coef)
add_row("Interaction: SE",                vals_of("se_interaction"), "Reported (no threshold)")
add_row("Interaction: stars (0-3)",
        setNames(lapply(sources, stars_of, coef = "interaction"), sources), thr_inf)
add_row("Sum of coefficients",            vals_of("sum"),            "Reported (no threshold)")
add_row("Sum: p-value",                   vals_of("p_sum"),          thr_sum)
add_row("R-squared",                      vals_of("r2"),             "Reported (no threshold)")

tab <- do.call(rbind, rows)

# Percentage deviations are not meaningful for star counts and p-values: blank them
no_pct <- grepl("stars|p-value", tab$quantity)
tab[no_pct, c("dev_stage1_vs_published_pct", "dev_run1_vs_ref_pct", "dev_run2_vs_ref_pct")] <- NA

write.csv(tab, file.path(out_dir, "comparison_table.csv"), row.names = FALSE, na = "")

# Markdown version for the report
fmt <- function(x, digits = 3) {
  ifelse(is.na(x), "", formatC(x, format = "f", digits = digits, big.mark = ","))
}
fmt_row <- function(r) {
  is_count <- r$quantity %in% c("N (observations)", "Unique counties") || grepl("stars", r$quantity)
  dg <- if (is_count) 0 else 3
  paste0("| ", paste(c(
    r$quantity,
    fmt(r$published, dg), fmt(r$stage1, dg), fmt(r$stage2_run1, dg), fmt(r$stage2_run2, dg),
    fmt(r$dev_stage1_vs_published_pct, 1), fmt(r$dev_run1_vs_ref_pct, 1), fmt(r$dev_run2_vs_ref_pct, 1),
    r$preregistered_threshold, ""
  ), collapse = " | "), " |")
}
header <- c(
  "# Original vs. independently reconstructed result (Table 3, column 2)",
  "",
  paste0("Reference for the Stage 2 deviations: ", ref_source,
         if (!stage1_available) " (fallback: Stage 1 not available)" else "", "."),
  "Deviations in percent of the reference value. Stars: 3 = p < 0.01, 2 = p < 0.05, 1 = p < 0.10, 0 = p >= 0.10.",
  "The verdict column is filled in by the user.",
  "",
  paste0("| Quantity | Published | Stage 1 | Stage 2 Run 1 | Stage 2 Run 2 | Stage 1 vs. published (%) | Run 1 vs. ",
         ref_source, " (%) | Run 2 vs. ", ref_source, " (%) | Preregistered threshold | Verdict (user) |"),
  "|---|---|---|---|---|---|---|---|---|---|"
)
body <- vapply(seq_len(nrow(tab)), function(i) fmt_row(tab[i, ]), character(1))
writeLines(c(header, body), file.path(out_dir, "comparison_table.md"))

cat("Written:", file.path(out_dir, "comparison_table.csv"), "and", file.path(out_dir, "comparison_table.md"), "\n")
