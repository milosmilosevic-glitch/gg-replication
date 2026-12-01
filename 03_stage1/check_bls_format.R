# Stage 1: check that the BLS LAUS county files have the layout that
# 1_Data_Import_Cleaning.R (lines 515-525) assumes: 4 lines skipped, then ten columns
# in fixed order. Run by the user:  Rscript 03_stage1/check_bls_format.R
# Prints one line per file (year, row count, OK/PROBLEM) and no data values.
suppressMessages(library(readxl))
args <- commandArgs(trailingOnly = TRUE)
base <- if (length(args)) args[1] else path.expand("~/Documents/gg-data/stage1")
files <- list.files(file.path(base, "0_Raw Data/County Controls/Employment"), "\\.xlsx$", full.names = TRUE)
if (!length(files)) stop("no .xlsx files found")
bad <- 0
num <- function(x) suppressWarnings(as.numeric(x))
seen <- integer()
for (f in files) {
  d <- suppressWarnings(suppressMessages(as.data.frame(read_excel(f, skip = 4))))
  full <- suppressMessages(as.data.frame(read_excel(f, col_names = FALSE, col_types = "text")))
  n_full <- sum(grepl("^CN", full[[1]]))   # county rows in the whole sheet
  msg <- character()
  note <- ""
  if (ncol(d) != 10) {
    msg <- paste(ncol(d), "columns, the code assumes 10")
  } else {
    # rows lost by skip = 4; "N.A." in the labor force column is not a lost row
    # (BLS publishes none for seven Louisiana parishes in 2005-2006 and Puerto Rico in 2020)
    n_read <- sum(grepl("^CN", d[[1]]))
    if (n_read != n_full) msg <- c(msg, paste("the sheet has", n_full, "county rows, but the code (skip = 4) would read", n_read))
    n_na <- sum(full[grepl("^CN", full[[1]]), 7] %in% "N.A.")
    if (sum(grepl("^CN", d[[1]]) & is.na(num(d[[7]]))) != n_na) msg <- c(msg, "missing labor force values other than N.A.")
    if (n_na) note <- paste0("(note: labor force N.A. in ", n_na, " county rows, as published)")
    d <- d[!is.na(num(d[[7]])), ]
    if (!any(d[[2]] == "01" & d[[3]] == "001", na.rm = TRUE)) msg <- c(msg, "county 01001 is missing")
    if (nrow(d) < 3000) msg <- c(msg, "fewer than 3000 rows with a numeric labor force in column 7")
    if (any(nchar(d[[2]]) != 2, na.rm = TRUE) || any(nchar(d[[3]]) != 3, na.rm = TRUE)) msg <- c(msg, "columns 2/3 are not state/county FIPS text")
    yr <- unique(num(d[[5]]))
    if (length(yr) != 1 || is.na(yr[1])) msg <- c(msg, "column 5 is not a single year")
    yy <- num(sub("^laucnty(\\d+)\\.xlsx$", "\\1", basename(f)))
    if (length(yr) == 1 && !is.na(yr) && (is.na(yy) || yr %% 100 != yy %% 100)) msg <- c(msg, paste("year in file is", yr))
    if (length(yr) == 1 && yr %in% seen) msg <- c(msg, "year already covered by another file")
    seen <- c(seen, yr)
    gap <- abs(num(d[[8]]) + num(d[[9]]) - num(d[[7]]))
    if (any(is.na(gap)) || mean(gap > 2, na.rm = TRUE) > 0.01) msg <- c(msg, "columns 8 + 9 do not add up to column 7")
  }
  # BLS now reports Connecticut by planning region (09110-09190) for all years; TRI, BEA and CRA
  # use the eight counties (09001-09015), which would lose their controls
  ct <- full[grepl("^CN09", full[[1]]), 3]
  if (!all(sprintf("%03d", seq(1, 15, 2)) %in% ct)) msg <- c(msg, "the eight Connecticut counties (09001-09015) are missing")
  bad <- bad + (length(msg) > 0)
  cat(if (length(msg)) "PROBLEM" else "OK     ", basename(f), nrow(d), "rows", paste(msg, collapse = "; "), note, "\n")
}
cat("----\nFiles:", length(files), " Problems:", bad, "\n")
quit(status = as.integer(bad > 0))
