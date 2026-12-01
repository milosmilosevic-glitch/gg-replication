# Stage 1: second catalog search in the user's WRDS account, in the full Capital IQ schemas (no samples).
# Prints table/column names and, from lookup tables of identifier types, only type names that look like a
# bank or SNL identifier. No company rows, nothing is written. Run by the user in the Terminal.
here <- dirname(sub("^--file=", "", grep("^--file=", commandArgs(), value = TRUE)[1]))
for (p in parse(file.path(here, "download_wrds.R")))
  if (is.call(p) && identical(p[[1]], as.name("<-")) && deparse(p[[2]]) %in% c("ask", "db_connect")) eval(p)
pick <- "rssd|federal reserve|fdic|cert|snl|s&p global|mi ?key|keyinstn|institution"
main <- function() {
  con <- db_connect(); on.exit(DBI::dbDisconnect(con))
  x <- DBI::dbGetQuery(con, "
    SELECT n.nspname AS schema, c.relname AS tbl, a.attname AS col
    FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
    JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
    WHERE c.relkind IN ('r','v','m','f','p') AND n.nspname ~ '^(ciq|snl)'
      AND has_schema_privilege(n.oid, 'USAGE') AND has_table_privilege(c.oid, 'SELECT')")
  report(x, function(sql) DBI::dbGetQuery(con, sql))
}
report <- function(x, query) {
  t <- paste(x$schema, x$tbl, sep = "."); samp <- grepl("samp", x$schema)
  cat("Tables in ciq*/snl* schemas:", length(unique(t)), "\n\nSNL tables with ID-like columns (sample schemas, column names only):\n")
  hit <- grepl("rssd|fed|cert|inst|mi_?key|entity", tolower(x$col)) & grepl("snl", x$schema)
  for (b in head(sort(unique(t[hit])), 25)) cat("  ", b, ":", x$col[t == b & hit], "\n")
  cat("\nIdentifier tables in the full ciq schemas:\n")
  tab <- sort(unique(t[!samp & grepl("symbol|ident|cross|gvkey", x$tbl)]))
  for (b in head(tab, 30)) cat("  ", b, ":", x$col[t == b], "\n")
  cat("\nIdentifier types that look like a bank or SNL ID:\n")
  ty <- unique(data.frame(t = t, col = x$col)[!samp & grepl("symbol_?type|identifier_?type|id_?type", tolower(x$tbl)) & grepl("name|desc", tolower(x$col)), ])
  if (!nrow(ty)) cat("  no lookup table of identifier types found\n")
  for (i in seq_len(nrow(ty))) {
    q <- strsplit(ty$t[i], ".", fixed = TRUE)[[1]]
    v <- tryCatch(query(sprintf('SELECT DISTINCT "%s" AS v FROM "%s"."%s" LIMIT 2000', ty$col[i], q[1], q[2]))$v, error = function(e) NULL)
    m <- v[!is.na(v) & grepl(pick, tolower(v))]
    cat("  ", ty$t[i], ty$col[i], ": types", length(v), " matching:", if (length(m)) paste(m, collapse = " | ") else "none", "\n")
  }
}
if (Sys.getenv("GG_TEST") == "") main()
