# Stage 1: diagnose duplicate bank-years in the WRDS Call Report files.
# Run by the user:  Rscript 03_stage1/check_wrds_files.R
# Reads the files, changes nothing, prints counts only (no identifiers, no values).
# Background: 1_Data_Import_Cleaning.R (lines 1700-2012) joins the eight files on
# certificate and year, and 2_Data_Processing.do line 108 merges 1:1 on rssdid and year.
suppressMessages(library(data.table))
args <- commandArgs(trailingOnly = TRUE)
base <- if (length(args)) args[1] else path.expand("~/Documents/gg-data/stage1")
files <- c("RCON_1", "RCON_2", "RCFD_1", "RCFD_2", "RCFA", "RCOA", "RCOW", "RCFW")
key <- c("year", "RSSD9050")
load <- function(f, ids_only) {
  d <- fread(file.path(base, "0_Raw Data/Call Reports", paste0(f, ".csv")), integer64 = "double",
             select = if (ids_only) c("RSSD9001", "RSSD9050", "RSSD9999") else NULL)
  d[month(RSSD9999) == 12][, year := year(RSSD9999)][]
}
d <- load("RCON_1", FALSE)
d[, n := .N, by = key]
d[, kind := fifelse(is.na(RSSD9050), "certificate missing", fifelse(RSSD9050 == 0, "certificate 0", "certificate > 0"))]
cat("RCON_1 December rows:", nrow(d), " years:", min(d$year), "-", max(d$year), "\n")
cat("Rows per certificate kind:\n"); print(d[, .(rows = .N, in_duplicate_groups = sum(n > 1)), by = kind])
dup <- d[n > 1]
g <- dup[, .(rows = .N, banks = uniqueN(RSSD9001)), by = c(key, "kind")]
cat("\nDuplicate groups (same certificate and year):", nrow(g), "\n")
print(g[, .(groups = .N, same_rssd9001 = sum(banks == 1), several_rssd9001 = sum(banks > 1), largest = max(rows)), by = kind])
cat("\nDuplicate groups by year and group size:\n"); print(dcast(g, year ~ rows, value.var = "kind", fun.aggregate = length))
cols <- setdiff(names(d), c("n", "kind", "month"))
cat("\nRows that are exact copies of another row, per file (all downloaded columns):\n")
pred <- NULL
for (f in files) {
  x <- load(f, FALSE)
  x[, n := .N, by = key]
  ex <- sum(duplicated(x[, setdiff(names(x), "n"), with = FALSE]))
  bank <- sum(duplicated(x[, .(year, RSSD9001)]))
  cat(sprintf("  %-7s December rows %d, rows beyond the first per certificate-year %d, per rssd9001-year %d, exact copies %d\n",
              f, nrow(x), sum(duplicated(x[, ..key])), bank, ex))
  cnt <- x[, .(n = .N), by = key]
  setnames(cnt, "n", f)
  pred <- if (is.null(pred)) cnt else merge(pred, cnt, by = key, all = TRUE)
  rm(x)
}
for (f in files) pred[is.na(get(f)), (f) := 0L]
# df_financials starts from RCFD_1; a missing right-hand side keeps one row
m <- function(f) pmax(as.numeric(pred[[f]]), 1)
rows <- ifelse(pred$RCFD_1 == 0, 0, pred$RCFD_1 * m("RCFD_2") *
                 ifelse(pred$RCON_1 == 0, 1, m("RCON_1") * m("RCON_2")) * m("RCFA") * m("RCOA") * m("RCOW") * m("RCFW"))
cat(sprintf("\nPredicted rows of df_financials after all joins: %s (certificate-years: %s)\n",
            format(sum(rows), big.mark = ",", scientific = FALSE), format(sum(pred$RCFD_1 > 0), big.mark = ",")))
cat("Of these from certificate missing or 0:", format(sum(rows[is.na(pred$RSSD9050) | pred$RSSD9050 == 0]), big.mark = ",", scientific = FALSE), "\n")
