# Stage 1: turn the user's own export(s) from S&P Capital IQ Pro (enforcement actions)
# into the two workbooks that 2_Data_Processing.do (lines 220 and 276) reads.
# Licensed data: run by the user only. Prints column names and counts, no data rows.
#
#   Rscript prepare_capiq.R plan  DIR [--header ROW]
#   Rscript prepare_capiq.R build DIR --asof none|YYYY-MM-DD [--mdy|--dmy] [--header ROW] [--skip-after N]
#           [--company COL] [--cert COL] [--rssdid COL] [--enforcement COL] [--issued COL] [--terminated COL]
#           [--skip-sheet NAME] [--out DIR] [--dofile FILE]
#           [--ids DIR2 [--key COL] [--idkey COL] [--idrssd COL] [--idcert COL] [--idheader ROW]]
#   Rscript prepare_capiq.R planids DIR2 [--idheader ROW]
#
# --ids DIR2         : the enforcement export has no bank IDs; take rssdid (and cert, if there) from a
#                      second export in DIR2 by the institution key (KeyInstn), never by name. Keys with
#                      two different IDs stop the script; keys without ID stay missing and are counted.
# DIR holds the raw export(s) as .xlsx only, one layout; all sheets and files are combined.
# COL is the exact column name or the column number; ROW is the row number shown in Excel.
# --skip-after N     : N lines below the header are not data (e.g. a line with field codes)
# --skip-sheet NAME  : ignore this sheet (e.g. a disclaimer); any other unreadable sheet stops the script
# --asof none        : split by the termination date as exported (later data vintage)
# --asof 2024-03-01  : termination dates after that day are treated as not yet known
#                      (state of the authors' files); the decision is the user's
# Dropped, each with a count: empty rows, repeated header lines, trailing lines with text in the
# company column only. Leading/trailing blanks in cells are removed (the authors' code matches
# company names exactly on the cell). Duplicates are kept and counted. Nothing is overwritten.
suppressMessages({library(readxl); library(writexl)})
args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 2 || !args[1] %in% c("plan", "planids", "build")) stop("usage: prepare_capiq.R plan|build DIR [options]")
mode <- args[1]; dir <- args[2]; rest <- args[-(1:2)]
valued <- c("--asof", "--header", "--skip-after", "--company", "--cert", "--rssdid", "--enforcement",
            "--issued", "--terminated", "--ids", "--key", "--idkey", "--idrssd", "--idcert", "--idheader", "--skip-sheet", "--out", "--dofile")
opts <- list(); i <- 1
while (i <= length(rest)) {
  k <- rest[i]
  if (k %in% c("--mdy", "--dmy")) { opts[[k]] <- TRUE; i <- i + 1
  } else if (k %in% valued) {
    if (i == length(rest)) stop(k, " needs a value")
    opts[[k]] <- c(opts[[k]], rest[i + 1]); i <- i + 2
  } else stop("unknown option: ", k)
}
for (k in setdiff(names(opts), "--skip-sheet")) if (length(opts[[k]]) > 1) stop(k, " given twice")
opt <- function(k, default = NA) if (is.null(opts[[k]])) default else opts[[k]]
posint <- function(k, min) {
  v <- opt(k); if (is.na(v)) return(NA_integer_)
  if (!grepl("^[0-9]+$", v) || as.integer(v) < min) stop(k, " must be a whole number >= ", min)
  as.integer(v)
}
hdr_opt <- posint("--header", 1); idhdr <- posint("--idheader", 1); skip_after <- posint("--skip-after", 0); if (is.na(skip_after)) skip_after <- 0L

xlsx_in <- function(dir) {
  a <- list.files(dir); a <- a[!grepl("^~\\$", a)]
  if (!length(a)) stop("no files in ", dir)
  no <- sum(!grepl("\\.xlsx$", a, ignore.case = TRUE))
  if (no) stop(no, " entries in the folder are not .xlsx; export as Excel (.xlsx) and keep nothing else in it")
  file.path(dir, a)
}
files <- xlsx_in(dir)
for (f in files) {
  con <- unz(f, "xl/workbook.xml"); wb <- paste(suppressWarnings(readLines(con, warn = FALSE)), collapse = ""); close(con)
  if (grepl("date1904=\"(1|true)\"", wb)) stop(basename(f), ": workbook uses the 1904 date system; save it again with the 1900 system")
}

clean <- function(x) trimws(gsub("[[:space:]  ]+", " ", enc2utf8(as.character(x)), perl = FALSE))
pat <- c(company = "^(company|institution|entity)( name)?$", cert = "cert", rssdid = "rssd|federal reserve id",
         enforcement = "^(enforcement|(type of )?(enforcement )?action|(enforcement )?action type|enforcement (action )?type|type of enforcement)$",
         issued = "(issue|initiat).*date|date.*(issue|initiat)|^issued$", terminated = "terminat",
         key = "keyinstn|institution key|^(s&p )?mi[ _]?key( |$)")
fields <- if (mode == "build" && is.na(opt("--ids"))) setdiff(names(pat), "key") else if (mode == "build") setdiff(names(pat), c("cert", "rssdid")) else names(pat)
if (mode == "build" && is.na(opt("--ids")) && any(c("--key", "--idkey", "--idrssd", "--idcert", "--idheader") %in% names(opts))) stop("ID options need --ids DIR2")
if (!is.na(opt("--ids")) && any(c("--cert", "--rssdid") %in% names(opts))) stop("--cert/--rssdid and --ids exclude each other")
match_col <- function(nm, k) which(!is.na(nm) & nchar(nm) < 60 & grepl(pat[[k]], tolower(nm)) & !grepl("parent", tolower(nm)))
read_raw <- function(f, s) {
  d <- suppressMessages(as.data.frame(read_excel(f, sheet = s, col_names = FALSE, col_types = "text",
                                                 range = cell_limits(c(1, 1), c(NA, NA)))))
  for (j in seq_along(d)) { d[[j]] <- clean(d[[j]]); d[[j]][d[[j]] %in% c("", "NA")] <- NA }
  d
}
row_of <- function(d, h) unname(unlist(d[h, ]))
valuelike <- function(v) any(grepl("[0-9]", v[!is.na(v)]))     # names of the fields needed carry no digits
n_rec <- function(v) sum(sapply(fields, function(k) length(match_col(v, k)) > 0))
find_header <- function(d) {
  n <- min(30, nrow(d)); if (n == 0) return(NA_integer_)
  hits <- sapply(seq_len(n), function(r) n_rec(row_of(d, r)))
  if (max(hits) < 4) NA_integer_ else which.max(hits)
}
sheets <- function(f) setdiff(excel_sheets(f), opts[["--skip-sheet"]])

id_pat <- c("company", "cert", "rssdid", "key")
id_rec <- function(v) sum(sapply(id_pat, function(k) length(match_col(v, k)) > 0))
id_header <- function(d) {
  if (!is.na(idhdr)) return(idhdr)
  n <- min(30, nrow(d)); if (n == 0) return(NA_integer_)
  hits <- sapply(seq_len(n), function(r) { v <- row_of(d, r); if (length(match_col(v, "key")) && length(match_col(v, "rssdid"))) id_rec(v) else 0 })
  if (max(hits) < 2) NA_integer_ else which.max(hits)
}
if (mode == "planids") {
  for (f in files) for (s in sheets(f)) {
    d <- read_raw(f, s); h <- id_header(d)
    cat("\nFILE", basename(f), " SHEET", s, " rows", nrow(d), " columns", ncol(d), "\n")
    if (is.na(h) || h > nrow(d) || id_rec(row_of(d, h)) < 2) {
      cat("  no header row with an institution key and a Federal Reserve ID/RSSD column found.\n  Look in Excel and pass --idheader ROW, --idkey and --idrssd to build.\n"); next }
    v <- row_of(d, h); cat("  header row (as in Excel):", h, "\n")
    for (j in seq_along(v)) {
      m <- id_pat[sapply(id_pat, function(k) j %in% match_col(v, k))]
      show <- if (is.na(v[j])) "(empty)" else if (grepl("[0-9]", v[j]) && !length(m)) "(hidden: contains digits)" else substr(v[j], 1, 50)
      cat(sprintf("  %2d  %-50s %s\n", j, show, if (length(m)) paste("->", paste(m, collapse = ", ")) else ""))
    }
    for (k in c("key", "rssdid", "cert")) for (j in match_col(v, k)) {
      z <- d[[j]][seq_len(nrow(d)) > h]
      cat("  column", j, ": plain numbers", sum(grepl("^[0-9]+(\\.0+)?$", z)), " other non-empty", sum(!is.na(z) & !grepl("^[0-9]+(\\.0+)?$", z)), " empty", sum(is.na(z)), "\n")
    }
    jr <- match_col(v, "rssdid"); jk <- match_col(v, "key"); body <- seq_len(nrow(d)) > h
    if (length(jr) > 1) for (p in combn(jr, 2, simplify = FALSE)) {
      a <- d[[p[1]]][body]; b <- d[[p[2]]][body]; n <- grepl("^[0-9]+(\\.0+)?$", a) & grepl("^[0-9]+(\\.0+)?$", b)
      cat("  columns", p[1], "and", p[2], ": both numbers", sum(n), " different", sum(as.numeric(a[n]) != as.numeric(b[n])), " value 0 in", p[1], ":", sum(as.numeric(a[n]) == 0), " in", p[2], ":", sum(as.numeric(b[n]) == 0), "\n")
    }
    if (length(jk) == 1) { k <- d[[jk]][body]; k <- k[grepl("^[0-9]+(\\.0+)?$", k)]; cat("  repeated keys in column", jk, ":", sum(duplicated(as.numeric(k))), "\n") }
  }
  quit(status = 0)
}

if (mode == "plan") {
  for (f in files) for (s in sheets(f)) {
    d <- read_raw(f, s)
    h <- if (is.na(hdr_opt)) find_header(d) else hdr_opt
    cat("\nFILE", basename(f), " SHEET", s, " rows", nrow(d), " columns", ncol(d), "\n")
    if (is.na(h) || h > nrow(d)) {
      cat("  no header row with at least 4 known names in the first 30 rows.\n  Look in Excel and pass --header ROW and the columns by number to build.\n"); next }
    v <- row_of(d, h)
    if (n_rec(v) < 4) { cat("  row", h, "has fewer than 4 known names and is not shown (it could be data).\n  Pass the columns to build by number.\n"); next }
    cat("  header row (as in Excel):", h, "\n")
    for (j in seq_along(v)) {
      m <- fields[sapply(fields, function(k) j %in% match_col(v, k))]
      show <- if (is.na(v[j])) "(empty)" else if (grepl("[0-9]", v[j]) && !length(m)) "(hidden: contains digits)" else substr(v[j], 1, 50)
      cat(sprintf("  %2d  %-50s %s\n", j, show, if (length(m)) paste("->", paste(m, collapse = ", ")) else ""))
    }
  }
  quit(status = 0)
}

# ---- build -------------------------------------------------------------------
asof <- opt("--asof")
if (is.na(asof)) stop("--asof none or --asof YYYY-MM-DD is required (the user's decision)")
if (asof != "none" && (!grepl("^\\d{4}-\\d{2}-\\d{2}$", asof) || is.na(as.Date(asof, optional = TRUE)))) stop("--asof must be none or YYYY-MM-DD")
mdy <- !is.null(opts[["--mdy"]]); dmy <- !is.null(opts[["--dmy"]])
if (mdy && dmy) stop("choose --mdy or --dmy")
out <- opt("--out", path.expand("~/Documents/gg-data/stage1/0_Raw Data/Bank Enforcement"))
dofile <- opt("--dofile", path.expand("~/Documents/gg-replication/03_stage1/2_Data_Processing.do"))
if (!dir.exists(out)) stop("output folder does not exist: ", out)
if (normalizePath(out) == normalizePath(dir)) stop("raw exports and output must be in different folders")
target <- file.path(out, c("SPGlobal_EnforcementActions_01-Mar-2024_v2.xlsx", "terminated_SPGlobal_EnforcementActions_01-Mar-2024_v2.xlsx"))
if (any(file.exists(target))) stop("target exists, nothing written: ", paste(basename(target[file.exists(target)]), collapse = ", "))

none <- c("N/A", "n/a", "NM", "-", "--")
time <- "( \\d{1,2}:\\d{2}(:\\d{2})?( ?[AaPp][Mm])?)?$"
fmt <- c(serial = "^[0-9]{4,5}(\\.[0-9]+)?$", iso = paste0("^\\d{4}-\\d{2}-\\d{2}", sub("^\\( ", "([ T]", time)),
         slash = paste0("^\\d{1,2}/\\d{1,2}/\\d{4}", time), dot = paste0("^\\d{1,2}\\.\\d{1,2}\\.\\d{4}", time))
to_date <- function(x, what) {
  x[x %in% none] <- NA
  is_f <- sapply(fmt, function(p) grepl(p, x) & !is.na(x)); if (is.null(dim(is_f))) is_f <- t(is_f)
  cnt <- colSums(is_f)
  cat(what, "cells by format:", paste(names(cnt), cnt, collapse = ", "), " empty", sum(is.na(x)), "\n")
  un <- sum(!is.na(x)) - sum(cnt)
  if (un) stop(what, ": ", un, " non-empty cells are not a date I can read (wrong column, field-code line, or unknown format)")
  if (sum(cnt > 0) > 1) stop(what, ": mixed date formats; day and month may have been swapped (file opened in Excel with another locale?). Use the export as downloaded")
  if (cnt[["slash"]] && !mdy && !dmy) stop(what, ": dates are text like 1/2/2003; pass --mdy (US) or --dmy")
  day <- sub("[ T].*$", "", x); res <- rep(as.Date(NA), length(x))
  g <- is_f[, "serial"]; res[g] <- as.Date(floor(as.numeric(x[g])), origin = "1899-12-30")
  g <- is_f[, "iso"];    res[g] <- as.Date(day[g], format = "%Y-%m-%d")
  g <- is_f[, "slash"];  res[g] <- as.Date(day[g], format = if (mdy) "%m/%d/%Y" else "%d/%m/%Y")
  g <- is_f[, "dot"];    res[g] <- as.Date(day[g], format = "%d.%m.%Y")
  if (sum(is.na(res)) != sum(is.na(x))) stop(what, ": ", sum(is.na(res)) - sum(is.na(x)), " impossible dates (wrong --mdy/--dmy?)")
  yr <- as.integer(format(res, "%Y"))
  if (any(yr < 1950 | yr > 2030, na.rm = TRUE)) stop(what, ": ", sum(yr < 1950 | yr > 2030, na.rm = TRUE), " dates outside 1950-2030")
  res
}
to_id <- function(x, what) {
  x[x %in% none] <- NA
  bad <- !is.na(x) & !grepl("^[0-9]+(\\.0+)?$", x)
  if (any(bad)) stop(what, ": ", sum(bad), " non-empty cells are not plain numbers (e.g. commas, several IDs); the authors' destring would set them to missing. Check in Excel")
  as.numeric(x)
}

read_ids <- function(dir2) {
  res <- list(); isnum <- function(z) !is.na(z) & grepl("^[0-9]+(\\.0+)?$", z)
  for (f in xlsx_in(dir2)) for (s in sheets(f)) {
    lab <- paste("IDs", basename(f), s, sep = " / "); d <- read_raw(f, s)
    if (nrow(d) == 0 || all(is.na(d))) next
    h <- id_header(d)
    if (is.na(h) || h >= nrow(d)) stop(lab, ": no header row; pass --idheader ROW, or --skip-sheet")
    nm <- row_of(d, h)
    pick <- function(k, o, need) {
      v <- opt(o)
      j <- if (is.na(v)) match_col(nm, k) else if (grepl("^[0-9]+$", v)) as.integer(v) else which(!is.na(nm) & nm == clean(v))
      if (!need && is.na(v) && !length(j)) return(NA_integer_)
      if (length(j) != 1 || j < 1 || j > ncol(d)) stop(lab, ": ", length(j), " columns match; pass ", o)
      j
    }
    jk <- pick("key", "--idkey", TRUE); jr <- pick("rssdid", "--idrssd", TRUE); jc <- pick("cert", "--idcert", FALSE)
    if (anyDuplicated(na.omit(c(jk, jr, jc)))) stop(lab, ": one column is used twice")
    z <- d[(h + 1):nrow(d), , drop = FALSE]
    jn <- match_col(nm, "company"); jn <- if (length(jn)) jn[1] else NA_integer_   # first name column: counted below, never used to join
    z <- data.frame(key = z[[jk]], rssdid = z[[jr]], cert = if (is.na(jc)) NA_character_ else z[[jc]], company = if (is.na(jn)) NA_character_ else z[[jn]], stringsAsFactors = FALSE)
    num <- isnum(z$key); pos <- seq_len(nrow(z))
    if (!any(num)) stop(lab, ": no numeric institution key")
    edge <- pos < min(which(num)) | pos > max(which(num))
    if (any(!num & !edge)) stop(lab, ": ", sum(!num & !edge), " rows between data rows have no numeric institution key")
    cat("read", lab, " header row", h, " rows with key", sum(num), " lines before/after without numeric key (dropped)", sum(!num), "\n")
    if (length(match_col(nm, "key"))) for (j in na.omit(c(jk, jr, jc))) cat("    column", j, if (grepl("[0-9]", nm[j])) "" else nm[j], "\n")
    res[[length(res) + 1]] <- z[num, ]
  }
  if (!length(res)) stop("no IDs read")
  z <- do.call(rbind, res)
  z$key <- as.numeric(z$key); z$key[z$key %in% 0] <- NA; z$rssdid <- to_id(z$rssdid, "IDs rssdid"); z$cert <- to_id(z$cert, "IDs cert")
  z$rssdid[z$rssdid %in% 0] <- NA; z$cert[z$cert %in% 0] <- NA
  one <- function(v, what) {
    u <- unique(data.frame(key = z$key, v = v)[!is.na(v) & !is.na(z$key), ])
    b <- unique(u$key[duplicated(u$key)])
    if (length(b)) stop("IDs: ", length(b), " institution keys have more than one ", what, "; not resolved automatically")
    u
  }
  list(keys = unique(z$key), names = z[!is.na(z$key) & !is.na(z$company), c("key", "company")], rssdid = one(z$rssdid, "rssdid"), cert = one(z$cert, "cert"))
}

pieces <- list()
for (f in files) for (s in sheets(f)) {
  lab <- paste(basename(f), s, sep = " / ")
  d <- read_raw(f, s)
  if (nrow(d) == 0 || all(is.na(d))) { cat("empty sheet:", lab, "\n"); next }
  h <- if (is.na(hdr_opt)) find_header(d) else hdr_opt
  if (is.na(h) || h + skip_after >= nrow(d)) stop(lab, ": no header row or no rows below it; pass --header ROW, or --skip-sheet \"", s, "\" if it holds no data")
  nm <- row_of(d, h)
  col <- sapply(fields, function(k) {
    o <- opt(paste0("--", k))
    j <- if (is.na(o)) match_col(nm, k) else if (grepl("^[0-9]+$", o)) as.integer(o) else which(!is.na(nm) & nm == clean(o))
    if (length(j) != 1 || j < 1 || j > ncol(d)) stop(lab, ": ", length(j), " columns match '", k, "'; pass --", k, " with the exact name or the column number")
    j
  })
  if (anyDuplicated(col)) stop(lab, ": one column is used twice; pass the columns explicitly")
  # rows above the header must not be data
  if (h > 1) {
    up <- d[seq_len(h - 1), , drop = FALSE]
    if (any(rowSums(!is.na(up[, col])) >= 4)) stop(lab, ": a row above the header has 4 or more of the needed fields filled; wrong header row?")
  }
  cat("read", lab, " header row", h, "\n")
  if (n_rec(nm) >= 4) for (k in fields) cat("   ", k, "<- column", col[[k]], if (is.na(nm[col[[k]]])) "(no name)" else nm[col[[k]]], "\n")
  x <- d[(h + 1 + skip_after):nrow(d), col]; names(x) <- fields
  rep_hdr <- Reduce(`+`, lapply(fields, function(k) as.integer(!is.na(x[[k]]) & !is.na(nm[col[[k]]]) & x[[k]] == nm[col[[k]]]))) >= 4
  empty <- rowSums(!is.na(x)) == 0
  only_co <- !is.na(x$company) & rowSums(!is.na(x)) == 1
  lastdata <- max(c(0, which(!empty & !only_co & !rep_hdr)))
  foot <- only_co & seq_len(nrow(x)) > lastdata
  cat("    rows", nrow(x), " empty", sum(empty), " repeated header", sum(rep_hdr), " trailing text lines", sum(foot), " skipped below header", skip_after, "\n")
  pieces[[length(pieces) + 1]] <- x[!empty & !rep_hdr & !foot, ]
}
if (!length(pieces)) stop("no rows read")
x <- do.call(rbind, pieces)
x$issued <- to_date(x$issued, "IssuedDate")
x$terminated <- to_date(x$terminated, "Terminated")
if (!is.na(opt("--ids"))) {
  if (normalizePath(opt("--ids")) %in% normalizePath(c(dir, out))) stop("--ids needs its own folder")
  x$key <- to_id(x$key, "institution key"); x$key[x$key %in% 0] <- NA
  id <- read_ids(opt("--ids"))
  x$rssdid <- id$rssdid$v[match(x$key, id$rssdid$key, incomparables = NA)]
  x$cert <- id$cert$v[match(x$key, id$cert$key, incomparables = NA)]
  k <- unique(x$key[!is.na(x$key)])
  cat("ID join: rows without key", sum(is.na(x$key)), " keys", length(k), " keys not in the ID export", sum(!k %in% id$keys),
      " keys found but without rssdid", sum(k %in% id$keys & !k %in% id$rssdid$key), " rows without rssdid", sum(is.na(x$rssdid)), "\n")
  if (nrow(id$names)) {
    short <- function(v) substr(gsub("[^a-z0-9]", "", sub("^the ", "", tolower(v))), 1, 5)
    u <- unique(data.frame(key = x$key, company = x$company)[!is.na(x$key) & !is.na(x$company), ]); u <- u[u$key %in% id$names$key, ]
    same <- short(u$company) == short(id$names$company[match(u$key, id$names$key)])
    cat("Name check (count only, not used to join): key+name pairs compared", length(same), " first five letters agree", sum(same), "\n")
    if (length(same) && mean(same) < 0.5) stop("names agree for less than half of the keys: the two exports probably use different key systems, nothing written")
  } else cat("Name check: no company column in the ID export, not done\n")
  if (all(is.na(x$rssdid))) stop("no row received an rssdid; is the key the same in both exports?")
} else {
  x$cert <- to_id(x$cert, "cert"); x$rssdid <- to_id(x$rssdid, "rssdid")
}
cat("----\nRows kept:", nrow(x), " without issue date:", sum(is.na(x$issued)), " without company:", sum(is.na(x$company)), " without enforcement type:", sum(is.na(x$enforcement)), "\n")
cat("Exact duplicate rows (kept):", sum(duplicated(x)), "\n")
cat("Terminated before issued (kept):", sum(x$terminated < x$issued, na.rm = TRUE), "\n")
if (any(!is.na(x$issued))) cat("Issue dates", format(min(x$issued, na.rm = TRUE)), "to", format(max(x$issued, na.rm = TRUE)), "\n")
if (any(!is.na(x$terminated))) cat("Latest termination date:", format(max(x$terminated, na.rm = TRUE)), "\n")
cat("Rows per issue year 1999-2022 (a screen may cap its rows, look for gaps):\n")
print(table(factor(format(x$issued, "%Y"), levels = 1999:2022)))
if (asof != "none") {
  late <- !is.na(x$terminated) & x$terminated > as.Date(asof)
  cat("Terminated after", asof, "and set to not terminated:", sum(late), "\n")
  x$terminated[late] <- NA
}
term <- !is.na(x$terminated)
fin <- data.frame(Company = x$company, cert = x$cert, rssdid = x$rssdid, Enforcement = x$enforcement,
                  IssuedDate = x$issued, Terminated = x$terminated, stringsAsFactors = FALSE)

# ---- counts for the checkpoints, same definition as 2_Data_Processing.do ------
e <- tolower(fin$Enforcement); e[is.na(e)] <- ""
sev <- (grepl("cease", e, fixed = TRUE) | grepl("formal agreement", e, fixed = TRUE) | grepl("prompt corrective", e, fixed = TRUE)) & !grepl("person", e, fixed = TRUE)
y <- as.integer(format(fin$IssuedDate, "%Y"))
sev <- sev & !is.na(y) & y > 1998 & y < 2023
do <- readLines(dofile, warn = FALSE)
i1 <- grep("^import excel .*SPGlobal", do)
if (length(i1) != 2) stop("cannot find the two import lines in ", dofile)
names_in <- function(z) sub('.*Company ==\\s*"([^"]*)".*', "\\1", grep('^replace rssdid = .*Company ==', z, value = TRUE))
fix <- list(names_in(do[i1[1]:(i1[2] - 1)]), names_in(do[i1[2]:(i1[2] + 80)]))
if (length(fix[[1]]) != 7 || length(fix[[2]]) != 29) stop("expected 7 and 29 name corrections in ", dofile)
auth_missing <- c(12, 54); tot <- 0
for (g in 1:2) {
  grp <- if (g == 1) !term else term
  r <- sev & grp; miss <- r & is.na(fin$rssdid); fixed <- miss & fin$Company %in% fix[[g]]
  cat(c("Not terminated", "Terminated")[g], ": rows", sum(grp), " SEAs 1999-2022", sum(r),
      " without rssdid", sum(miss), "(authors:", auth_missing[g], ")  repaired by the authors' name corrections", sum(fixed),
      " names found", sum(unique(fix[[g]]) %in% fin$Company[miss]), "of", length(unique(fix[[g]])), "\n")
  tot <- tot + sum(r) - sum(miss) + sum(fixed)
}
if (!any(sev)) stop("no severe enforcement action found, nothing written")
if (!any(term) || all(term)) stop("all rows are ", if (any(term)) "terminated" else "not terminated", "; both workbooks must have rows, nothing written")
cat("SEAs 1999-2022 with bank ID:", tot, "(paper: 4,651)  share with termination date:", sprintf("%.1f %%", 100 * sum(sev & term) / sum(sev)), "(paper: more than 87 %)\n")

tmp <- file.path(tempdir(), c("a.xlsx", "b.xlsx"))
write_xlsx(list(IMPORT = fin[!term, ]), tmp[1]); write_xlsx(list(IMPORT = fin[term, ]), tmp[2])
n <- sapply(tmp, function(t) nrow(read_excel(t, sheet = "IMPORT")))
if (any(n != c(sum(!term), sum(term)))) stop("row counts of the written workbooks differ, nothing copied")
ok <- file.copy(tmp, target, overwrite = FALSE); invisible(file.remove(tmp))
if (!all(ok)) stop("copying failed; check the output folder before running again")
cat("written", basename(target[1]), n[1], "rows\nwritten", basename(target[2]), n[2], "rows\n")
