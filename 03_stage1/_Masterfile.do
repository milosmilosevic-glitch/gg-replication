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
*** STAGE1 COPY of 02_package _Masterfile.do (replication, Stage 1).
*** Changes against the authors' file are marked in place:
***   STAGE1-CHANGE  path or call adapted; the original line follows as a comment
***   STAGE1-ADD     line added (stop if the R script failed)
***   STAGE1-OFF     line deactivated (scripts 5 and 6 are not part of Stage 1)
*** No estimation command, sample rule or variable definition is touched here.
********************************************************************************


********************************************************************************
*** Setup
********************************************************************************

clear all
set more off

********************************************************************************
*** Specify project path and start dated execution log
********************************************************************************

* STAGE1-CHANGE: data root outside the project folder. Original line 42:
* global path "C:/Users/Administrator/Dropbox/Projekte/NF_enforcement_banking/Data/Gallemore-Giese_data/_GG2026_final"
global path "/Users/milos.milosevic/Documents/gg-data/stage1"
* STAGE1-CHANGE: second global for the folder that holds the scripts (new line)
global scripts "/Users/milos.milosevic/Documents/gg-replication/03_stage1"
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
* STAGE1-CHANGE: macOS, absolute path to Rscript, because the shell that Stata
* opens does not necessarily have the Terminal PATH (new lines)
if fileexists("/usr/local/bin/Rscript") {
	global rscript "/usr/local/bin/Rscript"
}

********************************************************************************
*** Execute scripts in numbered order
********************************************************************************

local rlog "_log/`logdate'_1_R.tmp"
* STAGE1-ADD: flag file, written only if Rscript ends without error
cap erase "_log/stage1_R_ok.flag"
* STAGE1-CHANGE: script called from $scripts, working directory stays $path;
* STAGE1-ADD: touch of the flag file appended. Original line 97:
* shell $rscript --vanilla "1_Data_Import_Cleaning.R" > "`rlog'" 2>&1
shell $rscript --vanilla "$scripts/1_Data_Import_Cleaning.R" > "`rlog'" 2>&1 && touch "_log/stage1_R_ok.flag"
type "`rlog'"
erase "`rlog'"
* STAGE1-ADD: stop here if the R script failed (the authors' file would continue)
confirm file "_log/stage1_R_ok.flag"

* STAGE1-CHANGE: script called from $scripts. Original line 101:
* do "2_Data_Processing.do"
do "$scripts/2_Data_Processing.do"

* Run do file that prepares the primary sample 
* STAGE1-CHANGE: script called from $scripts. Original line 104:
* do "3_Sample.do"
do "$scripts/3_Sample.do"

* Run do file that conducts the primary analysis 
* STAGE1-CHANGE: script called from $scripts. Original line 107:
* do "4_Tests.do"
do "$scripts/4_Tests.do"

* Run script to prepare additional data needed for robustness tests
* STAGE1-OFF: local rlog "_log/`logdate'_5_R.tmp"
* STAGE1-OFF: shell $rscript --vanilla "5_CRA_aggregate_Import_Cleaning.R" > "`rlog'" 2>&1
* STAGE1-OFF: type "`rlog'"
* STAGE1-OFF: erase "`rlog'"

* Run do file that conducts the robustness tests 
* STAGE1-OFF: do "6_Robustness_Tests.do"

********************************************************************************
*** End of masterfile
********************************************************************************

log close masterlog
