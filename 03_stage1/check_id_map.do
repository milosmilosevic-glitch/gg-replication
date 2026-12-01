* Stage 1: would "merge m:1 rssdid year using Call_Rep_MAP" (2_Data_Processing.do, line 367) run?
* Run by the user in Stata. Reads the ID map, saves nothing, prints counts only.
* The block between the bars is copied from 2_Data_Processing.do, lines 17-35.
args base
if "`base'" == "" local base "/Users/milos.milosevic/Documents/gg-data/stage1"
********************************************************************************
use "`base'/0_Raw Data/Call Reports/ID Map/rcon_cert_rssdid.dta" , clear

g year = year(RSSD9999)
rename RSSD9050 cert
rename RSSD9001 rssdid
sort cert RSSD9999

egen tag = tag(cert rssdid year)
egen ndistinct = total(tag), by(rssdid year)
bys rssdid year: egen max_date = max(RSSD9999)
format max_date %td
g to_drop = 1 if ndistinct>1 & RSSD9999<max_date
sort ndistinct rssdid year
drop if to_drop==1

drop RSSD9999 to_drop max_date tag ndistinct
duplicates drop

g ind_call = 1
********************************************************************************
duplicates tag rssdid year, gen(extra)
g miss_year = missing(year)
g miss_cert = missing(cert)
display "Rows in the map and rows in non-unique rssdid-years (extra > 0):"
tab extra
display "... of which with missing year:"
count if extra > 0 & miss_year
display "... of which with missing certificate:"
count if extra > 0 & miss_cert
display "... of which with missing rssdid:"
count if extra > 0 & missing(rssdid)
display "Rows with missing year in the map:"
count if miss_year
capture isid rssdid year, missok
display "isid return code (0 = unique, merge m:1 runs): " _rc
