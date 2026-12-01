# Stage 1: does the user's WRDS account offer a table that links the S&P/SNL institution key (KeyInstn)
# to the RSSD ID? Catalog only (schema, table and column names), no data rows, nothing is written.
# Run by the user in the Terminal:  Rscript 03_stage1/wrds_find_keyinstn.R
# Login code (password hidden, not stored) is taken unchanged from download_wrds.R.
here <- dirname(sub("^--file=", "", grep("^--file=", commandArgs(), value = TRUE)[1]))
for (p in parse(file.path(here, "download_wrds.R")))
  if (is.call(p) && identical(p[[1]], as.name("<-")) && deparse(p[[2]]) %in% c("ask", "db_connect")) eval(p)
report <- function(x) {
  is_key <- grepl("key_?instn|snl_?inst|snl_?key|institution_?key", x$col)
  is_id <- grepl("rssd|fed_?reserve|federal_?reserve|fed_?id$", x$col)
  is_cert <- grepl("fdic.*cert|cert.*fdic|^cert$", x$col)
  t <- paste(x$schema, x$tbl, sep = ".")
  cat("Schemas readable:", length(unique(x$schema)), " tables:", length(unique(t)), "\n")
  both <- sort(intersect(unique(t[is_key]), unique(t[is_id | is_cert])))
  cat("\nTables with institution key AND bank ID:", length(both), "\n")
  for (b in both) cat("  ", b, ":", unique(x$col[t == b & (is_key | is_id | is_cert)]), "\n")
  k <- setdiff(sort(unique(t[is_key])), both)
  cat("\nTables with institution key only:", length(k), "\n")
  for (b in head(k, 40)) cat("  ", b, ":", unique(x$col[t == b & is_key]), "\n")
  s <- sort(unique(x$schema[grepl("snl|ciq|spgl|sp_?global", x$schema)]))
  cat("\nSchemas of S&P/SNL/Capital IQ:", if (length(s)) s else "none", "\n")
}
main <- function() {
  con <- db_connect(); on.exit(DBI::dbDisconnect(con))
  report(DBI::dbGetQuery(con, "
    SELECT n.nspname AS schema, c.relname AS tbl, lower(a.attname) AS col
    FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
    JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
    WHERE c.relkind IN ('r','v','m','f','p') AND n.nspname NOT IN ('pg_catalog','information_schema')
      AND has_schema_privilege(n.oid, 'USAGE') AND has_table_privilege(c.oid, 'SELECT')
      AND (n.nspname ~ 'snl|ciq|spgl' OR a.attname ~* 'instn|snl|rssd|cert|fed')"))
}
if (Sys.getenv("GG_TEST") == "") main()
