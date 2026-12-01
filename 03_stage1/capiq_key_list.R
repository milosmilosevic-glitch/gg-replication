# Stage 1: list of institution keys (KeyInstn) for which bank IDs are needed.
# Licensed data: run by the user only. Reads the raw exports, writes one .xlsx/.txt with distinct keys
# of severe actions (authors' rule) issued 1999-2022, prints counts only. Nothing is overwritten.
#   Rscript capiq_key_list.R DIR OUTDIR [--mdy|--dmy]      OUTDIR must differ from DIR
a <- commandArgs(trailingOnly = TRUE)
if (length(a) < 2) stop("usage: capiq_key_list.R DIR OUTDIR [--mdy|--dmy]")
dir <- a[1]; out <- a[2]; o <- a[-(1:2)]
if (!dir.exists(dir) || !dir.exists(out)) stop("both folders must exist")
if (normalizePath(dir) == normalizePath(out)) stop("OUTDIR must differ from DIR")
tgt <- file.path(out, c("keyinstn_list.xlsx", "keyinstn_list.txt"))
if (any(file.exists(tgt))) stop("target exists, nothing written")
# reuse the reading code of the check script, its output is suppressed
here <- dirname(sub("^--file=", "", grep("^--file=", commandArgs(), value = TRUE)[1]))
e <- new.env(); commandArgs <- function(trailingOnly = TRUE) c(dir, o)
assign("commandArgs", commandArgs, envir = e)
invisible(capture.output(sys.source(file.path(here, "check_capiq_export.R"), envir = e)))
x <- e$x; s <- e$s
k <- sort(unique(as.numeric(x$key[s & !is.na(x$key)])))
k <- k[k > 0]
if (!length(k)) stop("no keys")
writexl::write_xlsx(data.frame(KeyInstn = k), tgt[1]); writeLines(format(k, scientific = FALSE, trim = TRUE), tgt[2])
cat("severe actions 1999-2022:", sum(s), " without key:", sum(s & is.na(x$key)), " distinct keys written:", length(k), "\n")
