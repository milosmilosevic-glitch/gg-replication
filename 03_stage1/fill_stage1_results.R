# Stage 1: carry the Stage 1 baseline of Table 3, column 2 into the input format of
# 07_comparison/compare_results.R. Aggregates only (coefficients, SE, p, N, R2).
# Run by the user. Never overwrites; writes a new file next to the template.
#
#   Rscript fill_stage1_results.R STRESS_CSV TEMPLATE_CSV [TABLE3_CSV]
#
# STRESS_CSV    3_Output Files/stresstest_results.csv from 06_stresstest/stresstest.do,
#               rows with model == "baseline" (Table 3, column 2 re-estimated on Stage 1 data)
# TEMPLATE_CSV  07_comparison/results_input.csv (source, quantity, value); stays unchanged
# TABLE3_CSV    optional: 3_Output Files/TABLE_3.csv from 4_Tests.do; column 2 is compared with
#               the baseline (3 decimals), so that both runs of column 2 are shown to agree
# Output: <TEMPLATE without .csv>_stage1.csv, stage1 rows filled, all other rows as in the template.
a <- commandArgs(trailingOnly = TRUE)
if (length(a) < 2) stop("usage: fill_stage1_results.R STRESS_CSV TEMPLATE_CSV [TABLE3_CSV]")
s <- read.csv(a[1], stringsAsFactors = FALSE, colClasses = "character", strip.white = TRUE)
if (!all(c("model", "quantity", "value") %in% names(s))) stop("STRESS_CSV lacks model/quantity/value")
s <- s[s$model == "baseline", ]
if (!nrow(s)) stop("no baseline rows in ", a[1])
s$value <- as.numeric(s$value)
if (anyDuplicated(s$quantity)) stop("baseline quantities repeat")
t <- read.csv(a[2], stringsAsFactors = FALSE, colClasses = "character", strip.white = TRUE)
if (!all(c("source", "quantity", "value") %in% names(t))) stop("TEMPLATE_CSV lacks source/quantity/value")
out <- sub("\\.csv$", "_stage1.csv", a[2])
if (file.exists(out)) stop("target exists, nothing written: ", out)

want <- t$quantity[t$source == "stage1"]
miss <- setdiff(want, s$quantity)
if (length(miss)) stop("not in the baseline rows: ", paste(miss, collapse = ", "))
already <- t$value[t$source == "stage1"]
if (any(!is.na(already) & already != "")) stop("the template already has stage1 values; nothing written")
i <- t$source == "stage1"
t$value[i] <- formatC(s$value[match(t$quantity[i], s$quantity)], format = "g", digits = 10)
t$value[i] <- trimws(t$value[i])

cat("Stage 1 baseline (Table 3, column 2):\n")
for (q in want) cat(sprintf("  %-16s %s\n", q, t$value[i][want == q]))

if (length(a) >= 3) {
  r <- readLines(a[3], warn = FALSE)
  cells <- lapply(strsplit(r, ";", fixed = TRUE), function(x) gsub('^="?|"$|^"', "", trimws(x)))
  num <- function(x) suppressWarnings(as.numeric(gsub("[*()]|,", "", x)))
  col2 <- function(pat) { j <- which(sapply(cells, function(x) length(x) >= 3 && grepl(pat, x[1]))); if (!length(j)) return(c(NA, NA)); c(num(cells[[j[1]]][3]), num(cells[[j[1] + 1]][3])) }
  one <- function(pat) { j <- which(sapply(cells, function(x) length(x) >= 3 && grepl(pat, x[1]))); if (!length(j)) NA else num(cells[[j[1]]][3]) }
  t3 <- c(b_nonattain = col2("Nonattain$")[1], se_nonattain = col2("Nonattain$")[2],
          b_interaction = col2("High Oversight")[1], se_interaction = col2("High Oversight")[2],
          sum = one("Coefficients"), p_sum = one("F-Test"), n_obs = one("Observations"), r2 = one("R-squared"))
  base <- s$value[match(names(t3), s$quantity)]
  digits <- c(3, 3, 3, 3, 3, 3, 0, 3)
  agree <- !is.na(t3) & !is.na(base) & abs(round(base, digits) - t3) <= 10^-digits * 0.51 + 1e-9
  cat("\nTABLE_3.csv column 2 vs. baseline (rounded as in the table):\n")
  for (k in seq_along(t3)) cat(sprintf("  %-16s table %-12s baseline %-14s %s\n", names(t3)[k], format(t3[k]), format(round(base[k], digits[k]), big.mark = ","), if (agree[k]) "same" else "DIFFERENT OR NOT FOUND"))
  if (!all(agree)) cat("Check before using the baseline: TABLE_3.csv and the stress test baseline do not agree in every cell.\n")
}
write.csv(t, out, row.names = FALSE, quote = FALSE)
cat("\nwritten", out, "\nnext: Rscript 07_comparison/compare_results.R", out, "\n")
