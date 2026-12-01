# Stage 1: export the ten WRDS Bank Regulatory files that the authors' code expects.
#
# Run by the user with the user's own WRDS login:
#   Rscript 03_stage1/download_wrds.R plan       # table and column names only, no data rows
#   Rscript 03_stage1/download_wrds.R download   # writes the files
# Options: --base=DIR  --schema=NAME  --from=YYYY-MM-DD  --to=YYYY-MM-DD
#
# The WRDS password is typed in the Terminal (not echoed) and is neither stored nor printed.
# Run it in the Terminal, not in RStudio or the R console.
# Approve the Duo request while the script waits. The table names are looked up in
# the catalog of the user's account because they are not publicly documented.
# Existing files are never overwritten. Prints names, counts and messages only.
#
# Sources of the requirements: 1_Data_Import_Cleaning.R lines 1586-1685,
# 2_Data_Processing.do lines 16-20 and 57-73.
# --from/--to limit the eight Call Report files and the operational variables
# (default 1990-2023): the R code joins them onto Summary of Deposits years, kept from 2001 on (line 1510).
# The ID map is not limited. Values are exported unchanged.

ids <- c("rssd9001", "rssd9050", "rssd9999")

vars <- local({
  sum_vars <- c(
    "F174", "F175", "3494", "5399", "C237", "C239", "3500", "F180", "F181", "5378",
    "5381", "1597", "1252", "1255", "B576", "K214", "K217", "5390", "5460",
    "F176", "F177", "3495", "5400", "C229", "C230", "3501", "F182", "F183", "5379",
    "5382", "1583", "1253", "1256", "B577", "K215", "K218", "5391", "5461",
    "2769", "5402", "3503", "B579", "3492", "5403", "3504", "B580",
    "F158", "F159", "1420", "1797", "5367", "5368", "1460", "F160", "F161",
    "1415", "1480", "B538", "B539", "K137", "K207", "2011")
  p <- function(prefix, x) tolower(paste0(prefix, x))
  # core = renamed by the R code, so a missing one stops it; optional = summed if present
  list(
    rcon = list(core = p("rcon", c("2170", "2192", "2122", "1766", "1407", "1403", "8274", "7274", "7206",
                                   "G641", "A223", "3210", "3792", "7205", "7275")), optional = p("rcon", sum_vars)),
    rcfd = list(core = p("rcfd", c("2170", "2122", "1763", "1764", "1407", "1403", "8274", "7274", "7206",
                                   "G641", "A223", "3210", "3792", "7205", "7275")), optional = p("rcfd", sum_vars)),
    rcfa = list(core = p("rcfa", c("A223", "8274", "7206", "3792", "7205")), optional = character()),
    rcoa = list(core = p("rcoa", c("A223", "8274", "7206", "3792", "7205")), optional = character()),
    rcow = list(core = p("rcow", c("A223", "7206", "3792", "7205")), optional = character()),
    rcfw = list(core = p("rcfw", c("A223", "7206", "3792", "7205")), optional = character()),
    riad = list(core = p("riad", c("4150", "4107", "4093")), optional = character()))
})

qi <- function(x) paste0('"', x, '"')

# ---- database access (replaced by stubs in tests) ---------------------------
ask <- function(con, prompt, hidden = FALSE) {
  cat(prompt)
  if (hidden) {
    if (system("stty -echo") != 0) stop("cannot hide the input; run the script in the Terminal")
    on.exit({ system("stty echo"); cat("\n") })
  }
  x <- readLines(con, n = 1)
  if (!length(x) || x == "") stop("no input")
  x
}

db_connect <- function() {
  con <- file("stdin", "r")
  on.exit(close(con))
  user <- Sys.getenv("WRDS_USER")
  if (user == "") user <- trimws(ask(con, "WRDS user name: "))
  pw <- ask(con, "WRDS password (not shown): ", hidden = TRUE)
  cat("Connecting; approve the Duo request if one arrives ...\n")
  tryCatch(
    DBI::dbConnect(RPostgres::Postgres(), host = "wrds-pgdata.wharton.upenn.edu", port = 9737,
                   dbname = "wrds", sslmode = "require", gssencmode = "disable", user = user, password = pw, bigint = "numeric"),
    error = function(e) stop("connection failed: ", gsub(user, "<user>", conditionMessage(e), fixed = TRUE), call. = FALSE))
}

db_catalog <- function(con) {
  DBI::dbGetQuery(con, "
    SELECT n.nspname AS schema, c.relname AS tbl, a.attname AS col,
           format_type(a.atttypid, a.atttypmod) AS type
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
    WHERE c.relkind IN ('r', 'v', 'm', 'f', 'p')
      AND n.nspname ~ 'bank'
      AND has_schema_privilege(n.oid, 'USAGE')
      AND has_table_privilege(c.oid, 'SELECT')")
}

db_stream <- function(con, sql, f, n = 100000) {
  res <- DBI::dbSendQuery(con, sql)
  on.exit(DBI::dbClearResult(res))
  while (!DBI::dbHasCompleted(res)) f(DBI::dbFetch(res, n = n))
}

# ---- plan -------------------------------------------------------------------
# Tables of one series in one schema: [wrds_][call_]<series>[_]<number>, and the
# table carries the three identifiers. Anything else is reported, not used.
series_tables <- function(cat_, schema, series) {
  x <- cat_[cat_$schema == schema, ]
  t <- unique(x$tbl[grepl(paste0("^(wrds_)?(call_)?", series, "(_?[0-9]+)?$"), x$tbl)])
  t <- t[vapply(t, function(i) all(ids %in% x$col[x$tbl == i]), logical(1))]
  num <- suppressWarnings(as.integer(sub(".*?([0-9]+)$", "\\1", t)))
  t[order(ifelse(is.na(num), 0L, num), t)]
}

plan_series <- function(cat_, schema, series) {
  want <- unique(c(vars[[series]]$core, vars[[series]]$optional))
  tabs <- series_tables(cat_, schema, series)
  cols <- list()
  left <- want
  shared <- character()
  for (t in tabs) {
    here <- cat_$col[cat_$schema == schema & cat_$tbl == t]
    cols[[t]] <- intersect(left, here)
    shared <- union(shared, intersect(setdiff(want, left), here))
    left <- setdiff(left, here)
  }
  # needed columns that exist in the schema, but only in tables that are not used
  x <- cat_[cat_$schema == schema & cat_$col %in% left, ]
  list(series = series, schema = schema, cols = cols, shared = shared,
       elsewhere = unique(x$col), elsewhere_tables = unique(x$tbl),
       missing_core = intersect(vars[[series]]$core, left),
       missing_optional = setdiff(left, vars[[series]]$core))
}

problems_of <- function(p) {
  m <- character()
  if (!length(p$cols)) return(paste("no table found;", if (length(p$elsewhere_tables)) paste("needed columns exist in:", paste(head(p$elsewhere_tables, 10), collapse = ", ")) else "needed columns exist in no table of this schema"))
  if (length(p$missing_core)) m <- c(m, paste("required columns missing:", paste(toupper(p$missing_core), collapse = " ")))
  if (length(p$shared)) m <- c(m, paste(length(p$shared), "needed columns exist in several tables (split by period, or overlap):", paste(names(p$cols), collapse = ", ")))
  if (length(p$elsewhere)) m <- c(m, paste(length(p$elsewhere), "needed columns exist only in tables that are not used:", paste(head(p$elsewhere_tables, 10), collapse = ", ")))
  stem <- sub("_?[0-9]+$", "", names(p$cols))
  if (length(unique(stem)) > 1) m <- c(m, paste("several table families:", paste(names(p$cols), collapse = ", ")))
  if (p$series %in% c("rcon", "rcfd") && sum(lengths(p$cols[-1]) > 0) > 1) m <- c(m, "needed columns are spread over more than two tables, the R code reads two")
  m
}

make_plan <- function(cat_, schema = NULL) {
  all_schemas <- unique(cat_$schema)
  found <- all_schemas[vapply(all_schemas, function(s) any(lengths(lapply(names(vars), function(v) series_tables(cat_, s, v))) > 0), logical(1))]
  if (!is.null(schema)) found <- intersect(schema, found)
  if (!length(found)) stop("no Call Report tables found. Schemas with 'bank' you can read: ",
                           if (length(all_schemas)) paste(all_schemas, collapse = ", ") else "none (check the WRDS subscription)")
  plans <- lapply(setNames(found, found), function(s) lapply(setNames(names(vars), names(vars)), function(v) plan_series(cat_, s, v)))
  n_bad <- vapply(plans, function(p) sum(vapply(p, function(x) length(problems_of(x)) > 0, logical(1))), integer(1))
  pref <- match(found, c("bank_all", "bank"), nomatch = 9L)
  best <- found[order(grepl("samp|trial", found), n_bad, pref, found)][1]   # never prefer a sample library
  cat("Schemas with Call Report tables (problems):", paste0(found, " (", n_bad, ")", collapse = ", "), "\nUsed:", best, "\n\n")
  plans[[best]]
}

print_plan <- function(plan) {
  for (p in plan) {
    cat(toupper(p$series), "\n")
    for (t in names(p$cols)) cat("  ", p$schema, ".", t, ": ", length(p$cols[[t]]), " needed columns\n", sep = "")
    if (length(p$missing_optional)) cat("   not available (optional, summed only if present):", toupper(p$missing_optional), "\n")
    for (m in problems_of(p)) cat("   PROBLEM:", m, "\n")
  }
}

# ---- export -----------------------------------------------------------------
to_iso <- function(x) {
  if (inherits(x, "Date") || inherits(x, "POSIXt")) return(format(x, "%Y-%m-%d"))
  x <- as.numeric(x)
  ifelse(is.na(x), NA_character_, format(as.Date(sprintf("%08.0f", x), "%Y%m%d"), "%Y-%m-%d"))
}

export_sql <- function(cat_, schema, cols, from = NULL, to = NULL) {
  base <- names(cols)[1]
  type <- cat_$type[cat_$schema == schema & cat_$tbl == base & cat_$col == "rssd9999"]
  lim <- ""
  if (!grepl("^(date|timestamp|integer|bigint|numeric|double|real|smallint)", type))
    stop("rssd9999 has type ", type, " in ", base, "; send this message to Claude Code")
  if (!is.null(from)) {
    q <- if (grepl("^(date|timestamp)", type)) function(d) paste0("DATE '", d, "'")
         else function(d) gsub("-", "", d)
    lim <- paste0(" WHERE a.", qi("rssd9999"), " >= ", q(from), " AND a.", qi("rssd9999"), " <= ", q(to))
  }
  sel <- paste0("a.", qi(c(ids, cols[[1]])))
  join <- ""
  for (k in seq_along(cols)[-1]) {
    if (!length(cols[[k]])) next
    al <- paste0("t", k)
    sel <- c(sel, paste0(al, ".", qi(cols[[k]])))
    join <- paste0(join, " LEFT JOIN ", qi(schema), ".", qi(names(cols)[k]), " ", al, " ON ",
                   paste0(al, ".", qi(c("rssd9001", "rssd9999")), " = a.", qi(c("rssd9001", "rssd9999")), collapse = " AND "))
  }
  list(sql = paste0("SELECT ", paste(sel, collapse = ", "), " FROM ", qi(schema), ".", qi(base), " a", join, lim,
                    " ORDER BY a.", qi("rssd9999"), ", a.", qi("rssd9001"), ", a.", qi("rssd9050")),
       count = paste0("SELECT count(*) AS n FROM ", qi(schema), ".", qi(base), " a", lim))
}

record <- function(base, part, target, source, note) {
  path <- file.path(base, "_log", "download_manifest.tsv")
  if (!file.exists(path)) cat("time\ttarget\tsource\tbytes\tsha256_target\tsha256_as_served\tnote\n", file = path)
  h <- system2("/usr/bin/shasum", c("-a", "256", shQuote(part)), stdout = TRUE)
  cat(paste(format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"), sub(paste0(base, "/"), "", target, fixed = TRUE), source,
            file.size(part), sub(" .*", "", h), "-", note, sep = "\t"), "\n", sep = "", file = path, append = TRUE)
}

export <- function(con, cat_, base, schema, cols, file, from, to, upper = TRUE, dta = FALSE) {
  target <- file.path(base, "0_Raw Data/Call Reports", file)
  if (file.exists(target)) { cat("SKIP ", file, "(already there)\n"); return(TRUE) }
  tryCatch({
    part <- file.path(base, "_download_originals/_tmp", basename(file))
    if (file.exists(part)) file.remove(part)           # unfinished file of an earlier run
    q <- export_sql(cat_, schema, cols, from, to)
    expected <- as.numeric(db_count(con, q$count))
    rows <- 0; kept <- list(); dec <- list()
    db_stream(con, q$sql, function(d) {
      if (!nrow(d)) return(invisible())
      d$rssd9999 <- to_iso(d$rssd9999)
      if (upper) names(d) <- toupper(names(d))
      rows <<- rows + nrow(d)
      i <- which(substr(d[[grep("^rssd9999$", names(d), ignore.case = TRUE)]], 6, 7) == "12")
      dec[[length(dec) + 1]] <<- paste(d[i, grep("^rssd9050$", names(d), ignore.case = TRUE)],
                                       d[i, grep("^rssd9999$", names(d), ignore.case = TRUE)])
      if (dta) kept[[length(kept) + 1]] <<- d
      else data.table::fwrite(d, part, append = file.exists(part), scipen = 999)
    })
    if (rows != expected || rows == 0) stop("rows fetched ", rows, ", expected ", expected, " (duplicates in a joined table?)")
    if (dta) {
      d <- do.call(rbind, kept)
      d$RSSD9999 <- as.Date(d$RSSD9999)
      for (v in c("RSSD9001", "RSSD9050")) d[[v]] <- as.numeric(d[[v]])
      haven::write_dta(d, part, version = 14)
    }
    note <- paste0(rows, " rows; ", paste0(schema, ".", names(cols)[lengths(cols) > 0 | seq_along(cols) == 1], collapse = " + "),
                   if (is.null(from)) "; all dates" else paste0("; ", from, " to ", to))
    record(base, part, target, "WRDS PostgreSQL", note)
    if (file.exists(target)) stop("target appeared during the run")
    if (!file.rename(part, target)) stop("could not move the finished file")
    cat("OK   ", file, " ", note, "\n")
    # The R code joins the eight Call Report files on RSSD9050 and year (many-to-many)
    n <- table(unlist(dec))
    if (!dta && upper && length(n) && max(n) > 1)
      cat("WARN ", file, ": ", sum(n > 1), " December date/certificate combinations occur more than once, the largest ",
          max(n), " times (typically certificate 0 or missing). The joins in the R code multiply these rows.\n", sep = "")
    TRUE
  }, error = function(e) { cat("FAIL ", file, ": ", conditionMessage(e), "\n", sep = ""); FALSE })
}

db_count <- function(con, sql) DBI::dbGetQuery(con, sql)$n

run <- function(con, mode, base, schema = NULL, from = "1990-01-01", to = "2023-12-31") {
  cat_ <- db_catalog(con)
  plan <- make_plan(cat_, schema)
  print_plan(plan)
  bad <- names(plan)[vapply(plan, function(p) length(problems_of(p)) > 0, logical(1))]
  if (mode == "plan") { cat("\nNo data rows were read. Problems:", if (length(bad)) toupper(bad) else "none", "\n"); return(length(bad)) }
  if (dir.exists(base) && dir.exists(file.path(dirname(normalizePath(base)), "02_package")) ||
      grepl("/gg-replication(/|$)", normalizePath(base, mustWork = FALSE))) stop("licensed data must not be written into the project folder")
  if (!dir.exists(file.path(base, "0_Raw Data/Call Reports/ID Map"))) stop("run make_dirs.sh first: ", base)
  for (d in c("_log", "_download_originals/_tmp")) dir.create(file.path(base, d), recursive = TRUE, showWarnings = FALSE)
  cat("\n")
  ok <- logical()
  for (s in setdiff(names(plan), bad)) {
    p <- plan[[s]]; sc <- p$schema
    if (s %in% c("rcon", "rcfd")) {
      t1 <- p$cols[1]                                   # file 1 is the left side of the join in the R code
      rest <- p$cols[-1][lengths(p$cols[-1]) > 0]
      t2 <- if (length(rest)) rest[1] else setNames(list(character()), names(t1))
      if (length(rest) > 1) { cat("FAIL ", toupper(s), ": more than two tables\n"); ok <- c(ok, FALSE); next }
      ok <- c(ok, export(con, cat_, base, sc, t1, paste0(toupper(s), "_1.csv"), from, to),
                  export(con, cat_, base, sc, t2, paste0(toupper(s), "_2.csv"), from, to))
      if (s == "rcon")
        ok <- c(ok, export(con, cat_, base, sc, setNames(list(character()), names(t1)),
                           "ID Map/rcon_cert_rssdid.dta", NULL, NULL, dta = TRUE))
    } else {
      cols <- p$cols[order(-lengths(p$cols))]           # table with most needed columns first
      file <- if (s == "riad") "WRDS_Export_OperationalVars.csv" else paste0(toupper(s), ".csv")
      ok <- c(ok, export(con, cat_, base, sc, cols, file, from, to, upper = s != "riad"))
    }
  }
  if (length(bad)) cat("Not exported because of the problems above:", toupper(bad), "\n")
  cat("----\nFailed:", sum(!ok) + length(bad), "\n")
  sum(!ok) + length(bad)
}

if (sys.nframe() == 0) {
  args <- commandArgs(trailingOnly = TRUE)
  mode <- if (length(args) && args[1] %in% c("plan", "download")) args[1] else {
    cat("Usage: Rscript download_wrds.R plan|download [--base=DIR] [--schema=NAME] [--from=YYYY-MM-DD] [--to=YYYY-MM-DD]\n"); quit(status = 2) }
  opt <- function(n, default) { x <- grep(paste0("^--", n, "="), args, value = TRUE); if (length(x)) sub("^[^=]*=", "", x[1]) else default }
  dates <- c(opt("from", "1990-01-01"), opt("to", "2023-12-31"))
  if (any(is.na(as.Date(dates, "%Y-%m-%d"))) || !all(grepl("^\\d{4}-\\d{2}-\\d{2}$", dates))) stop("dates must be YYYY-MM-DD")
  con <- db_connect()
  status <- tryCatch(run(con, mode, path.expand(opt("base", "~/Documents/gg-data/stage1")), opt("schema", NULL), dates[1], dates[2]),
                     error = function(e) { cat("STOP: ", conditionMessage(e), "\n", sep = ""); 1 },
                     finally = DBI::dbDisconnect(con))
  quit(status = as.integer(status > 0))
}
