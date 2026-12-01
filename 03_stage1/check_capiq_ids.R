# Stage 1: does the bank ID export fit the enforcement export? Counts only, read-only, no names, no keys.
# Licensed data: run by the user only.
#   Rscript check_capiq_ids.R DIR DIR2 [--mdy|--dmy] [--write FILE] [--map DTA]   DIR = enforcement exports, DIR2 = ID export
# --write FILE writes the needed keys without ID, one per line (licensed: FILE must lie in gg-data); never overwrites.
# --map DTA counts how many severe actions match the Call Report map by RSSD ID and issue year
#   (DTA = Call Reports/ID Map/rcon_cert_rssdid.dta; same match as 2_Data_Processing.do line 367).
suppressMessages(library(readxl))
a <- commandArgs(trailingOnly = TRUE)
if (length(a) < 2) stop("usage: check_capiq_ids.R DIR DIR2 [--mdy|--dmy]")
dir <- a[1]; dir2 <- a[2]; o <- a[-(1:2)]
mp <- which(o == "--map"); mf <- NA
if (length(mp)) { if (length(mp) > 1 || mp == length(o)) stop("--map needs one file"); mf <- o[mp + 1]; o <- o[-c(mp, mp + 1)]; if (!file.exists(mf)) stop("map not found") }
w <- which(o == "--write"); wf <- NA
if (length(w)) { if (length(w) > 1 || w == length(o)) stop("--write needs one file"); wf <- o[w + 1]; o <- o[-c(w, w + 1)]; if (file.exists(wf)) stop("target exists, nothing written") }
here <- dirname(sub("^--file=", "", grep("^--file=", commandArgs(), value = TRUE)[1]))
e <- new.env(); e$commandArgs <- function(trailingOnly = TRUE) c(dir, o)
invisible(capture.output(sys.source(file.path(here, "check_capiq_export.R"), envir = e)))
x <- e$x[e$s, ]; x$key <- as.numeric(x$key)                       # severe actions 1999-2022
need <- unique(x$key[!is.na(x$key)])
cat("severe actions", nrow(x), " institution keys needed", length(need), "\n")
num <- function(v) ifelse(grepl("^[0-9]+(\\.0+)?$", v), suppressWarnings(as.numeric(v)), NA)
z <- list()
fs <- list.files(dir2, pattern = "\\.xlsx$", ignore.case = TRUE, full.names = TRUE); fs <- fs[!grepl("^~\\$", basename(fs))]
for (f in fs) for (s in excel_sheets(f)) {
  d <- suppressMessages(as.data.frame(read_excel(f, sheet = s, col_names = FALSE, col_types = "text")))
  if (!nrow(d)) next
  for (j in seq_along(d)) d[[j]] <- e$clean(d[[j]])
  h <- which(apply(head(d, 30), 1, function(r) any(tolower(r) %in% "mi key") && any(grepl("federal reserve id", tolower(r)))))
  if (!length(h)) { cat("no ID table:", basename(f), "/", s, "\n"); next }
  nm <- tolower(unname(unlist(d[h[1], ]))); g <- function(n) { j <- which(nm == n); if (!length(j)) stop("column missing: ", n); d[(h[1] + 1):nrow(d), j[1]] }
  z[[length(z) + 1]] <- data.frame(mi = num(g("mi key")), ent = num(g("entity id")), rssd = num(g("federal reserve id")),
                                   ename = g("entity name"), cname = g("company name"), stringsAsFactors = FALSE)
}
z <- do.call(rbind, z); z <- z[!is.na(z$mi), ]
cat("ID rows", nrow(z), " Entity ID = MI KEY", sum(z$ent == z$mi, na.rm = TRUE), " different", sum(z$ent != z$mi, na.rm = TRUE), " Entity ID empty or not a number", sum(is.na(z$ent)), "\n")
cat("Exact duplicate rows", sum(duplicated(z)), " repeated MI KEY", sum(duplicated(z$mi)), "\n")
short <- function(v) substr(gsub("[^a-z0-9]", "", sub("^the ", "", tolower(v))), 1, 5)
one <- unique(data.frame(key = x$key, company = x$company)); one <- one[!is.na(one$key) & !is.na(one$company), ]
look <- function(col, lab) {
  u <- unique(data.frame(key = z[[col]], rssd = z$rssd)); u <- u[!is.na(u$key) & !is.na(u$rssd), ]
  multi <- unique(u$key[duplicated(u$key)]); nm <- need %in% multi
  cat("\n--", lab, "as key\nneeded keys found", sum(need %in% u$key), "of", length(need), " not found", sum(!need %in% u$key), " actions of keys not found", sum(!x$key %in% u$key), "\n")
  cat("keys with more than one RSSD ID: all", length(multi), " needed", sum(nm), " actions affected", sum(x$key %in% multi), "\n")
  p <- one[one$key %in% z[[col]], ]
  agree <- function(n) { w <- split(short(z[[n]]), z[[col]])[as.character(p$key)]; sum(mapply(function(a, b) a %in% b, short(p$company), w)) }
  cat("name pairs compared", nrow(p), " agree with entity name", agree("ename"), " with company name", agree("cname"), "\n")
  if (any(nm)) {
    k <- need[nm]; w <- z[z[[col]] %in% k, ]
    w$hit <- short(w$ename) == short(one$company[match(w[[col]], one$key)])
    nr <- function(sel) { t <- unique(w[sel, c(col, "rssd")]); tab <- table(factor(t[[1]], levels = k)); c(none = sum(tab == 0), one = sum(tab == 1), more = sum(tab > 1)) }
    cat("needed keys with several IDs: number of IDs left if only rows with Entity ID = MI KEY are used:", paste(names(nr(w$ent == w$mi & !is.na(w$ent))), nr(w$ent == w$mi & !is.na(w$ent))), "\n")
    cat("needed keys with several IDs: number of IDs left if only rows with agreeing entity name are used:", paste(names(nr(w$hit)), nr(w$hit)), "\n")
  }
}
look("mi", "MI KEY")
if (any(!is.na(z$ent))) look("ent", "Entity ID")

# ---- actions without an ID row (MI KEY), what do they look like ----
has <- unique(z$mi[!is.na(z$rssd)])                         # keys with an RSSD ID
m <- !is.na(x$key) & !x$key %in% has
cat("\n-- severe actions without key (not counted below):", sum(is.na(x$key)), "\n")
cat("-- severe actions of keys not found:", sum(m), " (terminated", sum(m & !is.na(x$t)), " not terminated", sum(m & is.na(x$t)), ")\n")
print(rbind(all = table(factor(format(x$i, "%Y"), levels = 1999:2022)), missing = table(factor(format(x$i[m], "%Y"), levels = 1999:2022))))
u <- unique(x[, c("key", "company")]); u <- u[!is.na(u$key) & !duplicated(u$key), ]; nf <- !u$key %in% has; l <- tolower(u$company); l[is.na(l)] <- ""
hold <- grepl("bancorp|bancshares|bankshares|bancorporation|holding|financial|bancgroup|capital|corp|inc\\.?$|group", l); bank <- grepl("bank|bk|savings|thrift|fsb|ssb|trust|s&l|national association| na$", l) & !hold
cat("institutions by name words (rough): all / not found\n")
for (k in c("holding-like", "bank-like", "other")) { q <- switch(k, `holding-like` = hold, `bank-like` = bank, other = !hold & !bank); cat("  ", k, sum(q), "/", sum(q & nf), "\n") }
cat("median key: found", median(u$key[!nf]), " not found", if (any(nf)) median(u$key[nf]) else NA, "\n")
if (!is.na(wf)) { writeLines(format(sort(u$key[nf]), scientific = FALSE, trim = TRUE), wf); cat("written keys without ID:", sum(nf), "\n") }

w1 <- grepl("\\bbank\\b|\\bbk\\b|savings|thrift|\\bfsb\\b|\\bssb\\b|s&l|\\bna$|national association", l) & !grepl("bancorp|bancshares|bankshares|bancorporation|holding|\\bcorp|\\binc\\b|bancgroup", l)
cat("not found, name looks like a bank itself (word bank, savings, FSB, NA; no corp/inc/holding/bancorp):", sum(w1 & nf), " of", sum(w1), " | actions", sum(x$key %in% u$key[w1 & nf]), "\n")
if (!is.na(mf)) {
  md <- as.data.frame(haven::read_dta(mf)); names(md) <- tolower(names(md))
  if (!inherits(md$rssd9999, "Date")) stop("rssd9999 is not read as a date (no %td format); year cannot be derived safely")
  if (!all(c("rssd9001", "rssd9999") %in% names(md))) stop("map lacks rssd9001/rssd9999")
  my <- as.integer(format(as.Date(md$rssd9999), "%Y")); ok <- unique(paste(as.numeric(md$rssd9001), my))
  zz <- z[!is.na(z$rssd), ]; x$rssd <- zz$rssd[match(x$key, zz$mi)]
  amb <- unique(zz$mi[duplicated(zz$mi) & duplicated(zz[, c("mi", "rssd")]) == FALSE])
  cat("actions whose key has more than one RSSD ID (first one used):", sum(x$key %in% amb), "\n"); yy <- as.integer(format(x$i, "%Y"))
  hit <- !is.na(x$rssd) & paste(x$rssd, yy) %in% ok; fl <- !x$key %in% z$mi
  cat("\n-- match with the Call Report map (rssdid and issue year); map years", min(my, na.rm = TRUE), "to", max(my, na.rm = TRUE), "\n")
  cat("actions with RSSD ID", sum(!is.na(x$rssd)), " matched", sum(hit), "(paper: 3,201 matched to Call Reports of 4,651)\n")
  cat("  of these issued 1999-2000:", sum(hit & yy < 2001), " | actions issued 1999-2000 with RSSD ID", sum(!is.na(x$rssd) & yy < 2001), "\n")
  print(rbind(with_id = table(factor(yy[!is.na(x$rssd)], levels = 1999:2022)), matched = table(factor(yy[hit], levels = 1999:2022))))
  cat("holding-like names with RSSD ID:", sum(x$key %in% u$key[hold & !nf]), " actions, matched", sum(hit & x$key %in% u$key[hold]), "\n")
}
