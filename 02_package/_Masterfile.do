/********************************************************************************
********************************************************************************
*** GG2026 Masterfile

This master do-file executes all code used in the manuscript:

	Gallemore and Giese (2026)

The scripts listed below are executed sequentially: 
	1_Data_Import_Cleaning.R
		Conducts the initial data import.

	2_Data_Processing.do
		Processes the datasets for final sample. 

	3_Sample.do
		Prepares the primary sample.
		
	4_Tests.do
		Conducts the primary analyses reported in the manuscript.
		
	5_CRA_aggregate_Import_Cleaning.R
		Conducts the import of additional data used in robustness analyses.

	6_Robustness_Tests.do
		Conducts the robustness analyses reported in the Online Appendix.
*******************************************************************************/



********************************************************************************
*** Setup
********************************************************************************

clear all
set more off

********************************************************************************
*** Specify project path and start dated execution log
********************************************************************************

global path "C:/Users/Administrator/Dropbox/Projekte/NF_enforcement_banking/Data/Gallemore-Giese_data/_GG2026_final"
cd "$path"

cap mkdir "_log"
local today = c(current_date)
local logdate : display %tdCCYYNNDD date("`today'", "DMY")
local logfile "_log/`logdate'.log"

cap log close _all
log using "`logfile'", replace text name(masterlog)

********************************************************************************
*** Install necessary Stata packages if not already installed
********************************************************************************

cap which carryforward
if _rc ssc install carryforward

cap which geoinpoly
if _rc ssc install geoinpoly

cap which geodist
if _rc ssc install geodist

cap which winsor2
if _rc ssc install winsor2

cap which ftools
if _rc ssc install ftools

cap which reghdfe
if _rc ssc install reghdfe

cap which esttab
if _rc ssc install estout

cap which ebalance
if _rc ssc install ebalance

cap which unique
if _rc ssc install unique

cap which shp2dta
if _rc ssc install shp2dta

global rscript "Rscript"
if fileexists("C:/Program Files/R/R-4.3.1/bin/x64/Rscript.exe") {
	global rscript "C:/Progra~1/R/R-4.3.1/bin/x64/Rscript.exe"
}

********************************************************************************
*** Execute scripts in numbered order
********************************************************************************

local rlog "_log/`logdate'_1_R.tmp"
shell $rscript --vanilla "1_Data_Import_Cleaning.R" > "`rlog'" 2>&1
type "`rlog'"
erase "`rlog'"

do "2_Data_Processing.do"

* Run do file that prepares the primary sample 
do "3_Sample.do"

* Run do file that conducts the primary analysis 
do "4_Tests.do"

* Run script to prepare additional data needed for robustness tests
local rlog "_log/`logdate'_5_R.tmp"
shell $rscript --vanilla "5_CRA_aggregate_Import_Cleaning.R" > "`rlog'" 2>&1
type "`rlog'"
erase "`rlog'"

* Run do file that conducts the robustness tests 
do "6_Robustness_Tests.do"

********************************************************************************
*** End of masterfile
********************************************************************************

log close masterlog
