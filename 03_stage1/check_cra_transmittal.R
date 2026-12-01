# Stage 1: does R read every record of the CRA transmittal files?
# Run by the user:
#   Rscript 03_stage1/check_cra_transmittal.R                (placed files)
#   Rscript 03_stage1/check_cra_transmittal.R ZIPDIR [BASE]  (also: what R would read from the
#                                                             unconverted files in the zips)
# Uses the authors' read.delim() call (1_Data_Import_Cleaning.R lines 1175 and 1199).
# Prints counts only. Changes nothing except files in R's temporary folder.
args <- commandArgs(trailingOnly = TRUE)
zips <- if (length(args) >= 1) path.expand(args[1]) else NULL
base <- if (length(args) >= 2) args[2] else path.expand("~/Documents/gg-data/stage1")
records <- function(f) {
  x <- readBin(f, "raw", file.size(f))
  lines <- strsplit(rawToChar(x), "\n", fixed = TRUE, useBytes = TRUE)[[1]]
  sum(nchar(gsub("[[:space:]]", "", lines, useBytes = TRUE), type = "bytes") > 0)
}
r_rows <- function(f, year) {
  w <- character()
  d <- withCallingHandlers(
    if (year == 1996) read.delim(f, header = FALSE) else read.delim(f, header = FALSE, fileEncoding = "UTF-8"),
    warning = function(e) { w <<- c(w, sub(" '.*'", "", conditionMessage(e))); invokeRestart("muffleWarning") })
  list(n = nrow(d), cols = ncol(d), warn = paste(unique(gsub("[^ ]*/[^ ]*", "<file>", w)), collapse = "; "))
}
bad <- 0
for (y in 1996:2021) {
  f <- file.path(base, "0_Raw Data/CRA/Transmittal files", paste0("CRA", y, ".dat"))
  if (!file.exists(f)) { cat(y, "missing\n"); bad <- bad + 1; next }
  n <- records(f); r <- r_rows(f, y)
  ok <- r$n == n && r$cols == 1
  bad <- bad + !ok
  cat(if (ok) "OK     " else "PROBLEM", y, " records", n, " rows in R", r$n, if (r$cols != 1) paste(" columns", r$cols), if (nzchar(r$warn)) paste(" warning:", r$warn), "\n")
  if (!is.null(zips)) {
    z <- list.files(zips, sprintf("^(%02d|%d).*trans.*\\.zip$", y %% 100, y), ignore.case = TRUE, full.names = TRUE)
    if (length(z) == 1) {
      td <- tempfile(); m <- unzip(z, exdir = td); m <- m[grepl("\\.dat$", m, ignore.case = TRUE)]
      if (length(m) == 1 && unname(tools::md5sum(m)) != unname(tools::md5sum(f))) {
        u <- r_rows(m, y)
        cat("        as served (not converted):", records(m), "records, rows in R", u$n, if (nzchar(u$warn)) paste(" warning:", u$warn), "\n")
      }
      unlink(td, recursive = TRUE)
    }
  }
}
cat("----\nProblems:", bad, "\n")
