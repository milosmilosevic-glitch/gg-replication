# Stage 1: completeness check of the raw S&P Capital IQ Pro export (enforcement actions).
# Licensed data: run by the user only. Read-only; prints counts and year ranges, no names, no rows.
#   Rscript check_capiq_export.R DIR [--mdy|--dmy]
# DIR holds the raw .xlsx exports; every sheet with the columns KeyInstn, Issued, Terminated Date
# and Enforcement Action Type is read, all others are named as skipped.
suppressMessages(library(readxl))
a <- commandArgs(trailingOnly = TRUE)
if (!length(a)) stop("usage: check_capiq_export.R DIR [--mdy|--dmy]")
dir <- a[1]; mdy <- "--mdy" %in% a; dmy <- "--dmy" %in% a
if (length(setdiff(a[-1], c("--mdy", "--dmy"))) || (mdy && dmy)) stop("only --mdy or --dmy are allowed as options")
fs <- list.files(dir, pattern = "\\.xlsx$", ignore.case = TRUE, full.names = TRUE)
fs <- fs[!grepl("^~\\$", basename(fs))]
if (!length(fs)) stop("no .xlsx in ", dir)
other <- length(list.files(dir)) - length(fs)
if (other) cat("Note:", other, "entries in the folder are not .xlsx and are ignored here (prepare_capiq.R will stop on them)\n")
clean <- function(x) { x <- trimws(gsub("[[:space:] ]+", " ", enc2utf8(as.character(x)))); x[x %in% c("", "NA", "N/A", "n/a", "NM", "-", "--")] <- NA; x }
want <- c(key = "keyinstn|institution key", issued = "^issued( date)?$|issue.*date", term = "terminat", type = "^(enforcement )?action type$|^enforcement( type)?$", company = "^(company|institution)( name)?$")
date_of <- function(x) {
  r <- rep(as.Date(NA), length(x)); d <- sub("[ T].*$", "", x)
  g <- grepl("^[0-9]{4,5}(\\.[0-9]+)?$", x); r[g] <- as.Date(floor(as.numeric(x[g])), origin = "1899-12-30")
  g <- grepl("^\\d{4}-\\d{2}-\\d{2}", x); r[g] <- as.Date(d[g], "%Y-%m-%d")
  g <- grepl("^\\d{1,2}/\\d{1,2}/\\d{4}", x)
  if (any(g) && !mdy && !dmy) stop("dates are text like 1/2/2003; run again with --mdy (US) or --dmy")
  r[g] <- as.Date(d[g], if (mdy) "%m/%d/%Y" else "%d/%m/%Y")
  g <- grepl("^\\d{1,2}\\.\\d{1,2}\\.\\d{4}", x); r[g] <- as.Date(d[g], "%d.%m.%Y")
  r
}
rng <- function(v) if (all(is.na(v))) "none" else paste(format(min(v, na.rm = TRUE)), "to", format(max(v, na.rm = TRUE)))
all_x <- list()
for (f in fs) for (s in excel_sheets(f)) {
  d <- suppressMessages(as.data.frame(read_excel(f, sheet = s, col_names = FALSE, col_types = "text")))
  for (j in seq_along(d)) d[[j]] <- clean(d[[j]])
  hit <- if (nrow(d)) sapply(seq_len(min(30, nrow(d))), function(r) sum(sapply(want, function(p) any(grepl(p, tolower(unlist(d[r, ]))))))) else 0
  if (max(hit) < 4) { cat("\nSKIPPED (no header found):", basename(f), "/", s, " rows", nrow(d), "\n"); next }
  h <- which.max(hit); nm <- tolower(unname(unlist(d[h, ])))
  col <- sapply(want, function(p) { j <- which(grepl(p, nm)); if (length(j)) j[1] else NA })
  amb <- names(want)[sapply(want, function(p) sum(grepl(p, nm)) > 1)]
  cat("\nFILE", basename(f), " SHEET", s, "\n  rows on the sheet", nrow(d), " header row", h, "\n")
  if (anyNA(col)) { cat("  PROBLEM: no column for", names(col)[is.na(col)], "\n"); next }
  if (length(amb)) cat("  Note: more than one column matches", amb, "(first one used)\n")
  if (h == nrow(d)) { cat("  PROBLEM: header only, no rows\n"); next }
  x <- d[(h + 1):nrow(d), col]; names(x) <- names(want)
  num <- grepl("^[0-9]+(\\.0+)?$", x$key)
  blank <- rowSums(!is.na(x)) == 0
  txt <- !blank & rowSums(!is.na(x)) == 1
  cat("  empty rows", sum(blank), " single-cell lines (title/footer)", sum(txt), " rows with KeyInstn", sum(num), " data rows without KeyInstn", sum(!num & !blank & !txt), "\n")
  x <- x[!blank & !txt, ]
  if (!nrow(x)) { cat("  PROBLEM: no data rows\n"); next }
  x$i <- date_of(x$issued); x$t <- date_of(x$term)
  e <- tolower(x$type); e[is.na(e)] <- ""
  x$sev <- (grepl("cease", e) | grepl("formal agreement", e) | grepl("prompt corrective", e)) & !grepl("person", e)
  y <- as.integer(format(x$i, "%Y")); x$win <- !is.na(y) & y > 1998 & y < 2023
  x$src <- basename(f)
  cat("  data rows", nrow(x), " distinct institutions", length(unique(x$key[!is.na(x$key)])), " distinct action types", length(unique(e)), "\n")
  cat("  missing: issued", sum(is.na(x$issued)), " type", sum(is.na(x$type)), " company", sum(is.na(x$company)), "\n")
  cat("  unreadable: issued", sum(!is.na(x$issued) & is.na(x$i)), " terminated", sum(!is.na(x$term) & is.na(x$t)), "\n")
  cat("  issued", rng(x$i), " | terminated", rng(x$t), " | with termination date", sum(!is.na(x$t)), "\n")
  cat("  terminated after 2024-03-01:", sum(x$t > as.Date("2024-03-01"), na.rm = TRUE), "\n")
  cat("  severe (authors' rule), issued 1999-2022:", sum(x$sev & x$win), " | cease", sum(grepl("cease", e) & x$sev & x$win), " formal agreement", sum(grepl("formal agreement", e) & x$sev & x$win), " prompt corrective", sum(grepl("prompt corrective", e) & x$sev & x$win), "\n")
  cat("  excluded as personal:", sum(grepl("person", e) & x$win), "\n")
  all_x[[length(all_x) + 1]] <- x
}
if (!length(all_x)) stop("no usable sheet")
x <- do.call(rbind, all_x); id <- paste(x$key, x$i, tolower(x$type), tolower(x$company))
s <- x$sev & x$win; term <- !is.na(x$t)
term_asof <- term & x$t <= as.Date("2024-03-01")
cat("\n---- ALL FILES\ndata rows", nrow(x), " repeated key+date+type+company", sum(duplicated(id)), "\n")
if (length(unique(x$src)) > 1) for (p in combn(unique(x$src), 2, simplify = FALSE))
  cat("same action in", p[1], "and", p[2], ":", length(intersect(id[x$src == p[1]], id[x$src == p[2]])), "\n")
cat("severe 1999-2022:", sum(s), "(paper: 4,651 with bank ID; a little more is expected before IDs are joined)\n")
if (sum(s)) {
  cat("  terminated, all dates  :", sum(s & term), sprintf("(%.1f %%)", 100 * sum(s & term) / sum(s)), "\n")
  cat("  terminated to 2024-03-01:", sum(s & term_asof), sprintf("(%.1f %%; paper: more than 87 %%)", 100 * sum(s & term_asof) / sum(s)), "\n")
  cat("  institutions", length(unique(x$key[s])), " rows without KeyInstn", sum(s & is.na(x$key)), "\n")
  cat("Severe actions by issue year (rows: not terminated / terminated as of 2024-03-01)\n")
  print(table(ifelse(term_asof[s], "terminated", "not terminated"), factor(format(x$i[s], "%Y"), levels = 1999:2022)))
}
