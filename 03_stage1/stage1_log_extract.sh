#!/bin/bash
# Stage 1: extract the aggregate checkpoints from the Stata log of _Masterfile.do.
# Run by the user (the log lies in gg-data). Read-only on the log.
#
#   bash stage1_log_extract.sh [LOGFILE] [OUTFILE]
#
# LOGFILE  default: newest *.log in ~/Documents/gg-data/stage1/_log (the Stata text log)
# OUTFILE  default: 03_stage1/run_extracts/stage1_extract_<log name>.txt (never overwritten)
#
# What is printed: the echo of whitelisted commands (unique, count, merge, keep/drop if,
# tab, reghdfe, test, display, sum, esttab, winsor2) and their output, at most 60 lines
# each, plus every error code r(...) with the command that raised it.
# What is never printed: the output of list, describe or any other command. In the active
# code only "list Company" (2_Data_Processing.do lines 240, 249, 295, 326) and "list id_new"
# (3_Sample.do line 311) print rows; they are not whitelisted. As a second guard, output lines
# that look like rows of a list table ("|" followed by text and "|") are dropped everywhere.
set -euo pipefail

LOGDIR="$HOME/Documents/gg-data/stage1/_log"
LOG="${1:-}"
if [ -z "$LOG" ]; then
  LOG=$(ls -t "$LOGDIR"/*.log 2>/dev/null | grep -v "precheck" | head -n 1 || true)
fi
[ -n "$LOG" ] && [ -f "$LOG" ] || { echo "no Stata log found; pass the file as first argument"; exit 1; }

HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="${2:-$HERE/run_extracts/stage1_extract_$(basename "$LOG" .log).txt}"
mkdir -p "$(dirname "$OUT")"
[ -e "$OUT" ] && { echo "target exists, nothing written: $OUT"; exit 1; }
[ -n "${GG_TEST:-}" ] || case "$OUT" in "$HOME/Documents/gg-data"*) ;; *)
  case "$(cd "$(dirname "$OUT")" && pwd)" in "$HOME/Documents/gg-replication"*) ;; *) echo "OUTFILE must lie in the project folder or in gg-data"; exit 1;; esac;;
esac

awk -v logname="$(basename "$LOG")" '
BEGIN {
  ok = "^(unique|count|merge|keep if|drop if|tab|tabulate|reghdfe|test|di|display|sum|summarize|esttab|winsor2|tabstat)( |$|,)"
  print "Extract of " logname " (aggregates only; list output is never shown)"
}
# a command echo: ". cmd", "  2. cmd" (inside loops); continuation lines start with "> "
# A numbered line ("  6. ...") is a loop echo only if it follows another echo or a continuation;
# otherwise it is a row of a list table (also in the clean format) and is skipped.
/^(\. |[ ]*[0-9]+\. )/ {
  cmd = $0; sub(/^(\. |[ ]*[0-9]+\. )[ \t]*/, "", cmd)
  if ($0 !~ /^\. / && !prev_echo) next
  if (cmd ~ /^\|/) next                      # a numbered row of a list table, not a command
  prev_echo = 1
  last =sprintf("[line %d] %s", NR, substr($0, 1, 200))
  show = (cmd ~ ok) && (cmd !~ /^list/) && (tolower(cmd) !~ /^(tab|tabulate)[^,]*(company|name|bank|inst)/) ; n = 0
  if (show) { print ""; print last }
  next
}
/^> / { prev_echo = 1; if (show && n == 0) print substr($0, 1, 200); next }
{ prev_echo = 0 }
/^r\([0-9]+\);/ { print ""; print "ERROR " $0 " after " last; next }
/end of do-file/ { print "[line " NR "] " $0; next }
{
  if (!show) next
  if ($0 ~ /\|[^|]*[A-Za-z][^|]*\|/ && $0 !~ /(Coef|Std\.|err\.|P>|Interval|Number|Absorbed|Total|Freq|Percent|Cum|_merge|matched|Robust|Cluster|post|treat|split|contr_|_cons|county_fips|group_id|year)/) next
  if (++n <= 60) print substr($0, 1, 200)
  else if (n == 61) print "  ... (block cut after 60 lines)"
}
' "$LOG" > "$OUT"

echo "Log:     $LOG"
echo "Written: $OUT ($(wc -l < "$OUT" | tr -d ' ') lines)"
echo "Errors:  $(grep -c '^ERROR' "$OUT" || true)"
grep -E "end of do-file" "$OUT" | tail -n 3 || true
