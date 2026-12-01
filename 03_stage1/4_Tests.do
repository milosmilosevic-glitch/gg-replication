/*******************************************************************************
This do-file uses the primary sample to compute descriptive statistics
and to execute the main empirical analyses reported in the
manuscript.

Specifically, this do-file produces the following outputs:

Tables:
- Table 1: Sample selection and descriptive statistics
- Table 2: Environmental enforcement and industrial emissions
- Table 3: Bank regulatory oversight and environmental enforcement
- Table 4: Bank regulatory oversight and environmental enforcement, heterogeneity in ex ante capitalization
- Table 5: Bank regulatory oversight and environmental enforcement, banking sector heterogeneity
- Table 6: Bank regulatory leniency and environmental enforcement
- Table 7: Bank regulatory oversight and small business lending to NAS counties

Figures:
- Figure 1: Environmental enforcement and industrial emissions 
- Figure 2: Bank regulatory oversight and environmental enforcement
- Figure 3: Bank regulatory oversight and small business lending to NAS counties

*******************************************************************************/


********************************************************************************
*** Define Path
cd "$path"
********************************************************************************

use "2_dta Files/stacked_sample.dta",clear

keep if main_sample==1

global controls contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income
global triple_did post_treat_highov post_highov treat_highov post_treat treat post split_lendw_ea_pre

***************************************************************************
*** Table 1: Sample selection and descriptive statistics
***************************************************************************
*** Statistics for Panel A:
*** Final stacked sample composition
unique county_fips_int
*** 2,389
*** # unique counties experiencing NAS Shock
unique county_fips_int if ind_nas_shock==1
*** 292

*** Panel B: County Overview
unique county_fips_int, by(year)
unique county_fips_int if overall_nas==1, by(year)
tabstat ind_nas_shock , by(year) s(sum)

*** Panel C: Descriptive Statistics for Main Variables
tabstat f_caarel2population f_noncaarel2population contr_gdpgr  contr_uemprate contr_pop_gr contr_laborforce contr_percapita_income ind_severe sev_ea_lendw, s(N mean sd p25 p75) columns(stat)


*** Label variables 
label variable f_caarel2population     "CAA Emissions per capita"
label variable f_noncaarel2population  "Non-CAA Emissions per capita"

label variable contr_gdpgr             "GDP Growth (St)"
label variable contr_uemprate          "Unemployment (Cty)"
label variable contr_pop_gr            "Population Growth (Cty)"
label variable contr_laborforce        "Labor Force (Cty)"
label variable contr_percapita_income  "Per Capita Income (Cty)"

label variable ind_severe              "Ind [Severe EA]"
label variable sev_ea_lendw            "Bank Regulatory Oversight"


*** Open Excel file
putexcel set "3_Output Files/TABLE_1_PanelC.xlsx", replace

*** Write headers
putexcel A2 = "Variable"
putexcel B2 = "Stacked Sample"
putexcel B2:F2, merge hcenter

putexcel B3 = "N" ///
         C3 = "Mean" ///
         D3 = "SD" ///
         E3 = "p25" ///
         F3 = "p75"


*** Export summary statistics
local row = 4


*** Emissions variables
local varlist ///
    f_caarel2population ///
    f_noncaarel2population

foreach v of local varlist {

    quietly summarize `v', detail

    local N    = r(N)
    local mean = r(mean)
    local sd   = r(sd)
    local p25  = r(p25)
    local p75  = r(p75)

    local lab : variable label `v'
    if "`lab'" == "" local lab "`v'"

    putexcel A`row' = "`lab'" ///
             B`row' = `N' ///
             C`row' = `mean' ///
             D`row' = `sd' ///
             E`row' = `p25' ///
             F`row' = `p75'

    putexcel A`row', italic

    local row = `row' + 1
}

local row = `row' + 1


*** Control variables header
putexcel A`row' = "Control variables"
putexcel A`row', bold

local row = `row' + 1

*** Control variables
local varlist ///
    contr_gdpgr ///
    contr_uemprate ///
    contr_pop_gr ///
    contr_laborforce ///
    contr_percapita_income

foreach v of local varlist {

    quietly summarize `v', detail

    local N    = r(N)
    local mean = r(mean)
    local sd   = r(sd)
    local p25  = r(p25)
    local p75  = r(p75)

    local lab : variable label `v'
    if "`lab'" == "" local lab "`v'"

    putexcel A`row' = "`lab'" ///
             B`row' = `N' ///
             C`row' = `mean' ///
             D`row' = `sd' ///
             E`row' = `p25' ///
             F`row' = `p75'

    putexcel A`row', italic

    local row = `row' + 1
}

local row = `row' + 1

*** Bank enforcement header
putexcel A`row' = "Bank Enforcement"
putexcel A`row', bold

local row = `row' + 1

*** Bank enforcement variables
local varlist ///
    ind_severe ///
    sev_ea_lendw

foreach v of local varlist {

    quietly summarize `v', detail

    local N    = r(N)
    local mean = r(mean)
    local sd   = r(sd)
    local p25  = r(p25)
    local p75  = r(p75)

    local lab : variable label `v'
    if "`lab'" == "" local lab "`v'"

    putexcel A`row' = "`lab'" ///
             B`row' = `N' ///
             C`row' = `mean' ///
             D`row' = `sd' ///
             E`row' = `p25' ///
             F`row' = `p75'

    putexcel A`row', italic

    local row = `row' + 1
}

*** Format the table
local lastrow = `row' - 1

putexcel A2:F2, bold
putexcel A3:F3, bold

putexcel A2:F2, border(top)
putexcel A3:F3, border(bottom)
putexcel A`lastrow':F`lastrow', border(bottom)

putexcel A2:F`lastrow', font("Times New Roman", 10)

putexcel A2:A`lastrow', left
putexcel B2:F`lastrow', hcenter

putexcel B4:B`lastrow', nformat("#,##0")
putexcel C4:F`lastrow', nformat("0.000")



***************************************************************************
*** Table 2: Environmental enforcement and industrial emissions
***************************************************************************

eststo clear
eststo m1: reghdfe f_caarel2population post_treat post treat, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )
quietly estadd local Specification "Stacked", replace
quietly estadd local countycon "NO", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m2: reghdfe f_caarel2population post_treat post treat $controls, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )
quietly estadd local Specification "Stacked", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m3: reghdfe f_caarel2population post_treat post treat  $controls [aweight = ebw], absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )
quietly estadd local Specification "Stacked + EB", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m4: reghdfe f_noncaarel2population  post_treat post treat  $controls, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )
quietly estadd local Specification "Stacked", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m5: reghdfe f_noncaarel2population  post_treat post treat  $controls [aweight = ebw] , absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )
quietly estadd local Specification "Stacked + EB", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

label variable f_caarel2population     "CAA Emissions"
label variable f_noncaarel2population  "Non-CAA Emissions"
label variable contr_gdpgr             "GDP Growth"
label variable contr_uemprate          "Unemployment"
label variable contr_laborforce        "Laborforce"
label variable contr_pop_gr            "Population Growth"
label variable contr_percapita_income  "Per Capita Income"

esttab  m* , nonotes  b(3) title("Emissions per Capita - Baseline") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(  Specification countycon   gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0  %12.0fc %12.3fc)  label("Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE"  "Clustering" "Observations" "R-squared") ) order(post_treat) noomitted

esttab  m* using "3_Output Files/TABLE_2.csv", scsv replace  nonotes  b(3) title("Emissions per Capita - Baseline") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(  Specification countycon   gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0  %12.0fc %12.3fc)  label("Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE"  "Clustering" "Observations" "R-squared") ) order(post_treat) noomitted

********************************************************************************
*** Economic Significance
sum f_caarel2population if treat ==1 & post ==0
di  5.252/23.53634
*** = 22.3%
sum caa_releases  if treat ==1 & post ==0
di 1614013 * (5.252/23.53634)
di 1614013 * (5.252/23.53634) * 5

sum population  if treat ==1
di 23.53634*211671*(5.252/23.53634)
*** = 1111696.1 pounds
********************************************************************************



********************************************************************************
*** Table 3: Bank regulatory oversight and environmental enforcement
********************************************************************************

use "2_dta Files/stacked_sample.dta",clear

keep if main_sample==1

global controls contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income
global triple_did post_treat_highov post_highov treat_highov post_treat treat post split_lendw_ea_pre

eststo clear
eststo m1: reghdfe f_caarel2population $triple_did , absorb(county_fips#group_id group_id#year) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'
test post_treat_highov+post_treat = 0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local Specification "Stacked", replace
quietly estadd local ftest "`p_val'", replace
quietly estadd local countycon "NO", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m2: reghdfe f_caarel2population $triple_did $controls, absorb(county_fips#group_id group_id#year) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'
test post_treat_highov+post_treat = 0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local Specification "Stacked", replace
quietly estadd local ftest "`p_val'", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m3: reghdfe f_caarel2population  $triple_did $controls [aweight = ebw], absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'
test post_treat_highov+post_treat = 0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local Specification "Stacked + EB", replace
quietly estadd local ftest "`p_val'", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

label var post_treat "(1) Nonattain"
label var post_treat_highov"(2) Nonattain x High Oversight"
esttab  m* , nonotes  b(3) title("Emissions per Capita - Bank Enforcement") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest  Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (1) + (2)" "F-Test: Sum = 0" "Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE"  "Clustering" "Observations" "R-squared") ) keep(post_treat post_treat_highov)order(post_treat post_treat_highov) noomitted

esttab  m* using "3_Output Files/TABLE_3.csv", scsv replace  nonotes  b(3) title("Emissions per Capita - Bank Enforcement") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest  Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (1) + (2)" "F-Test: Sum = 0" "Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE"  "Clustering" "Observations" "R-squared") ) keep(post_treat post_treat_highov)order(post_treat post_treat_highov) noomitted

********************************************************************************
*** Economic Significance
sum f_caarel2population if treat ==1 & post ==0
di  7.299/23.53634
*** = 31.01%
di  1.068/23.53634
*** = 4.54%
********************************************************************************

********************************************************************************
*** STAGE1-OFF: Figures 1 to 3 and Tables 4 to 7 (rest of file)
*** Stage 1 of the replication stops after Table 3 and its Economic
*** Significance block. All code below this marker (lines 359-1048 of
*** 02_package 4_Tests.do) is switched off by the exit command and is never
*** executed. It needs eventdd (figures) and input files that the deactivated
*** part of 2_Data_Processing.do would have written (Tables 5 and 6).
*** Nothing was deleted and no line above this marker was changed.
********************************************************************************
exit
*** STAGE1-OFF: deactivated code starts below

********************************************************************************
*** Figures 1 & 2
********************************************************************************
use "2_dta Files/stacked_sample.dta",clear

keep if main_sample==1

global controls contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income

********************************************************************************
*** Figure 1: Environmental Enforcement and industrial emissions
********************************************************************************
eventdd f_caarel2population $controls, timevar(time_to_treat) method(hdfe,absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )) lags(5) leads(5) inrange graph_op(graphregion(color(white)) ytitle("CAA Emissions") legend(pos(6)  order(2 "Point Estimate" 1 "95% CI") rows(1) region(lstyle(none))) ylabel(-20(5)5)  xtitle("Event Time")   yscale(range(-20(5)5)) xline(-0, lcolor(red) lpattern(dash))) coef_op(ms(Sh)) ci(rarea, color(gs12%60)) noline
graph save "Graph" "3_Output Files/Graphs/Fig_2_baseline.gph", replace

********************************************************************************
*** Figure 2: Bank regulatory oversight and environmental enforcement
********************************************************************************

*** Panel A: Unweighted
clear matrix
eventdd f_caarel2population $controls, timevar(time_to_treat) method(hdfe,absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )) lags(5) leads(5) inrange over(split_lendw_ea_pre) jitter(0.2) graph_op(graphregion(color(white)) ytitle("CAA Emissions") legend(pos(6)  order(2 "Low Bank Reg Oversight" - " " 4 "High Bank Reg Oversight" 1 "95% CI") rows(2) cols(2) region(lstyle(none))) ylabel(-20(10)10,)  xtitle("Event Time") yscale(range(-20(10)10)) xline(-0, lcolor(red) lpattern(dash))) coef_op(g1(ms(Sh)) g2(ms(Oh))) ci(rarea, g1(color(gs12%40)) g2(color(gs12%60))) noline
graph save "Graph" "3_Output Files/Graphs/Fig_3a_Oversight.gph", replace
********************************************************************************

*** Panel B: Weighted [EBW]
clear matrix
eventdd f_caarel2population $controls [aweight = ebw], timevar(time_to_treat) method(hdfe,absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )) lags(5) leads(5) inrange over(split_lendw_ea_pre) jitter(0.2) graph_op(graphregion(color(white)) ytitle("CAA Emissions") legend(pos(6)  order(2 "Low Bank Reg Oversight" - " " 4 "High Bank Reg Oversight" 1 "95% CI") rows(2) cols(2) region(lstyle(none))) ylabel(-20(10)10)  xtitle("Event Time") yscale(range(-20(10)10)) xline(-0, lcolor(red) lpattern(dash))) coef_op(g1(ms(Sh)) g2(ms(Oh))) ci(rarea, g1(color(gs12%40)) g2(color(gs12%60))) noline
graph save "Graph" "3_Output Files/Graphs/Fig_3b_Oversight_EB.gph", replace
********************************************************************************


********************************************************************************
*** Table 4: Bank regulatory oversight and environmental enforcement, heterogeneity in ex ante capitalization
********************************************************************************

use "2_dta Files/stacked_sample.dta",clear
global controls contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income
global triple_did post_treat_highov post_highov treat_highov post_treat treat post split_lendw_ea_pre

keep if main_sample==1

g helper_lendw = sev_ea_lendw if overall_event_time< 0
bys id_new : egen m_helper_lendw = sum(helper_lendw)

drop helper

g helper = pre_hight1_lendw if overall_event_time< 0
bys id_new : egen m_pre_hight1_lendw = sum(helper)
g fraction = m_pre_hight1_lendw/m_helper_lendw
replace fraction = 0 if m_helper_lendw == 0
bys group_id split_lendw_ea_pre: egen ventiles=xtile(fraction), n(20)
g split_pre_hight1_lendw_25 = 1 if ventiles>=16
replace split_pre_hight1_lendw_25 = 0 if missing(split_pre_hight1_lendw_25)
replace split_pre_hight1_lendw_25 = 0 if split_lendw_ea_pre ==0
drop fraction helper ventiles m_pre_hight1_lendw

*** Bifurcate dependent variable
g post_treat_highov_imp_t1 = post_treat_highov if   split_pre_hight1_lendw_25 ==1
replace  post_treat_highov_imp_t1 = 0 if missing(post_treat_highov_imp_t1)

g post_treat_highov_nimp_t1 = post_treat_highov if  split_pre_hight1_lendw_25 ==0
replace  post_treat_highov_nimp_t1 = 0 if missing(post_treat_highov_nimp_t1)
***************************************************************************

***************************************************************************
eststo clear
eststo m1: reghdfe f_caarel2population post_treat_highov_imp_t1 post_treat_highov_nimp_t1 post_treat_highov post_treat  post_highov treat_highov treat post split_lendw_ea_pre $controls,  absorb(county_fips#group_id  year#group_id ) vce(cluster county_fips#group_id )

local sum = round( _b[post_treat_highov_nimp] - _b[post_treat_highov_imp], .001)
quietly estadd local coefsum "`sum'", replace
test post_treat_highov_imp = post_treat_highov_nimp
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_nimp], .001)
quietly estadd local coefsum3 "`sum'", replace
test post_treat_highov_nimp+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest3 "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_imp], .001)
quietly estadd local coefsum4 "`sum'", replace
test post_treat_highov_imp+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest4 "`p_val'", replace

quietly estadd local Specification "T1 ex ante", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

label var post_treat "(1) Nonattain"
label var post_treat_highov_nimp_t1  "(2) Nonattain x High Oversight - Low Tier 1"
label var post_treat_highov_imp_t1 "(3) Nonattain x High Oversight - High Tier 1"


esttab  m* , nonotes  b(3) title("Bank Enforcement Heterogeneity") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest coefsum3 ftest3 coefsum4 ftest4      Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (2)-(3)" "F-Test: Diff. = 0" ///
"Coefficients (1)+(2)" "F-Test: Sum = 0" ///
"Coefficients (1)+(3)" "F-Test: Sum = 0" ///
"Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE" "Clustering" "Observations" "R-squared") ) keep(post_treat post_treat_highov_imp_t1 post_treat_highov_nimp_t1) order(post_treat post_treat_highov_nimp_t1  post_treat_highov_imp_t1 ) noomitted

esttab  m* using "3_Output Files/TABLE_4.csv", scsv replace  nonotes  b(3) title("Bank Enforcement Heterogeneity") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest coefsum3 ftest3 coefsum4 ftest4      Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (2)-(3)" "F-Test: Diff. = 0" ///
"Coefficients (1)+(2)" "F-Test: Sum = 0" ///
"Coefficients (1)+(3)" "F-Test: Sum = 0" ///
"Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE" "Clustering" "Observations" "R-squared") ) keep(post_treat   post_treat_highov_imp_t1 post_treat_highov_nimp_t1  ) order(post_treat  post_treat_highov_nimp_t1  post_treat_highov_imp_t1  ) noomitted
********************************************************************************



********************************************************************************
*** Table 5: Bank regulatory oversight and environmental enforcement, banking sector heterogeneity
********************************************************************************

use "2_dta Files/stacked_sample.dta",clear

keep if main_sample==1

global controls contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income
global triple_did post_treat_highov post_highov treat_highov post_treat treat post split_lendw_ea_pre

*** Add additional cross-sectional variables
merge m:1 county_fips year using "1_Input Files/Banking Environment/banks_percap.dta", keepusing(county_banks_per1kcap)
drop if _merge==2
drop _merge

merge m:1 county_fips year using  "1_Input Files/Banking Environment/underreserved.dta", keepusing(lendw_underres lendw_low_t1)
drop if _merge==2
drop _merge

merge m:1 county_fips year using  "1_Input Files/Banking Environment/county_summary_links_20m.dta", keepusing(sum_total_lending)
drop if _merge==2
drop _merge
g rel_br_lend = sum_total_lending/l_population

*** Split counties based on bank_exposure variables
capture{
	drop helper
}
foreach var in lendw_low_t1 lendw_underres county_banks_per1kcap rel_br_lend{
	di `var'
	g helper = `var' if overall_event_time<0
	bys id_new: egen m_`var' = median(helper)
	bys group_id : egen median_`var' =median(m_`var')

	g split_`var' = 1 if m_`var'> median_`var' & m_`var' !=. & median_`var' !=.
	replace split_`var' = 0 if m_`var'<= median_`var' & m_`var' !=. & median_`var' !=.
	drop helper

	drop median_`var' m_`var'
	bys id_new (split_`var'): replace split_`var'  = split_`var'[1] if missing(split_`var' )
}
********************************************************************************

*** Bifurcate based on branch lending within 20m radius 
g post_treat_highov_br = post_treat_highov if split_rel_br_lend  ==1
replace  post_treat_highov_br = 0 if missing(post_treat_highov_br)

g post_treat_highov_nbr = post_treat_highov if split_rel_br_lend  ==0
replace  post_treat_highov_nbr = 0 if missing(post_treat_highov_nbr)

global triple_did_branch post_treat_highov_br post_treat_highov_nbr  post_highov treat_highov post_treat treat post split_lendw_ea_pre

*** Bifurcate based on banks per capita
g post_treat_highov_many = post_treat_highov if split_county_banks_per1kcap==1
replace  post_treat_highov_many = 0 if missing(post_treat_highov_many)

g post_treat_highov_few = post_treat_highov if split_county_banks_per1kcap==0
replace  post_treat_highov_few = 0 if missing(post_treat_highov_few)

global triple_did_access post_treat_highov_many post_treat_highov_few  post_highov treat_highov post_treat treat post split_lendw_ea_pre

*** Bifurcate based on Tier 1 capitalization 
g post_treat_highov_lowt1 = post_treat_highov if split_lendw_low_t1==1
replace  post_treat_highov_lowt1 = 0 if missing(post_treat_highov_lowt1)

g post_treat_highov_hight1 = post_treat_highov if split_lendw_low_t1==0
replace  post_treat_highov_hight1 = 0 if missing(post_treat_highov_hight1)

global triple_did_t1 post_treat_highov_lowt1 post_treat_highov_hight1  post_highov treat_highov post_treat treat post split_lendw_ea_pre

*** Bifurcate based on loan loss reserves 
g post_treat_highov_und = post_treat_highov if split_lendw_underres==1
replace  post_treat_highov_und = 0 if missing(post_treat_highov_und)

g post_treat_highov_nund = post_treat_highov if split_lendw_underres==0
replace  post_treat_highov_nund = 0 if missing(post_treat_highov_nund)

global triple_did_und post_treat_highov_und post_treat_highov_nund  post_highov treat_highov post_treat treat post split_lendw_ea_pre
********************************************************************************


*** Tests
eststo clear
eststo m1: reghdfe f_caarel2population $triple_did_access $controls if county_banks_per1kcap !=., absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )

local sum = round(_b[post_treat_highov_few] - _b[post_treat_highov_many], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov_few  = post_treat_highov_many
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace

di _b[post_treat] + _b[post_treat_highov_few]
local sum = round(_b[post_treat] + _b[post_treat_highov_few], .001)
quietly estadd local coefsum2 "`sum'", replace
di `sum'
test post_treat_highov_few+post_treat = 0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest2 "`p_val'", replace

di _b[post_treat] + _b[post_treat_highov_many]
local sum = round(_b[post_treat] + _b[post_treat_highov_many], .001)
quietly estadd local coefsum3 "`sum'", replace
di `sum'
test post_treat_highov_many+post_treat = 0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest3 "`p_val'", replace

quietly estadd local Specification "Access", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m2: reghdfe f_caarel2population $triple_did_branch $controls if rel_br_lend!=., absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )

local sum = round(_b[post_treat_highov_nbr] - _b[post_treat_highov_br], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'
test post_treat_highov_nbr  = post_treat_highov_br
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace

di _b[post_treat] + _b[post_treat_highov_nbr]
local sum = round(_b[post_treat] + _b[post_treat_highov_nbr], .001)
quietly estadd local coefsum2 "`sum'", replace
di `sum'
test post_treat_highov_nbr+post_treat = 0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest2 "`p_val'", replace

di _b[post_treat] + _b[post_treat_highov_br]
local sum = round(_b[post_treat] + _b[post_treat_highov_br], .001)
quietly estadd local coefsum3 "`sum'", replace
di `sum'
test post_treat_highov_br+post_treat = 0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest3 "`p_val'", replace

quietly estadd local Specification "Branch", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m3: reghdfe f_caarel2population $triple_did_t1 $controls if lendw_low_t1!=., absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )

local sum = round(_b[post_treat_highov_lowt1] - _b[post_treat_highov_hight1], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'
test post_treat_highov_lowt1  = post_treat_highov_hight1
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace

di _b[post_treat] + _b[post_treat_highov_lowt1]
local sum = round(_b[post_treat] + _b[post_treat_highov_lowt1], .001)
quietly estadd local coefsum2 "`sum'", replace
di `sum'
test post_treat_highov_lowt1+post_treat = 0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest2 "`p_val'", replace

di _b[post_treat] + _b[post_treat_highov_hight1]
local sum = round(_b[post_treat] + _b[post_treat_highov_hight1], .001)
quietly estadd local coefsum3 "`sum'", replace
di `sum'
test post_treat_highov_hight1+post_treat = 0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest3 "`p_val'", replace

quietly estadd local Specification "Tier 1", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m4: reghdfe f_caarel2population $triple_did_und $controls if lendw_underres !=., absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )

local sum = round(_b[post_treat_highov_und] - _b[post_treat_highov_nund], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'
test post_treat_highov_und  = post_treat_highov_nund
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace

di _b[post_treat] + _b[post_treat_highov_und]
local sum = round(_b[post_treat] + _b[post_treat_highov_und], .001)
quietly estadd local coefsum2 "`sum'", replace
di `sum'
test post_treat_highov_und+post_treat = 0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest2 "`p_val'", replace

di _b[post_treat] + _b[post_treat_highov_nund]
local sum = round(_b[post_treat] + _b[post_treat_highov_nund], .001)
quietly estadd local coefsum3 "`sum'", replace
di `sum'
test post_treat_highov_nund+post_treat = 0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest3 "`p_val'", replace

quietly estadd local Specification "Underreserved", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

label var post_treat "(1) Nonattain"
label var post_treat_highov_few "(2) Nonattain x High Oversight - Low"
label var post_treat_highov_many "(3) Nonattain x High Oversight - High"

esttab  m* , nonotes  b(3) title("Emissions per Capita - Bank Environment") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest coefsum2 ftest2 coefsum3 ftest3  Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (2) - (3)" "F-Test: Diff. = 0" "Coefficients (1) + (2)" "F-Test: Sum = 0" "Coefficients (1) + (3)" "F-Test: Sum = 0" "Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE"  "Clustering" "Observations" "R-squared") ) order(post_treat post_treat_highov_few post_treat_highov_many post_treat_highov_nbr post_treat_highov_br post_treat_highov_lowt1 post_treat_highov_hight1 post_treat_highov_und post_treat_highov_nund ) keep(post_treat post_treat_highov_few post_treat_highov_many post_treat_highov_nbr post_treat_highov_br post_treat_highov_lowt1 post_treat_highov_hight1 post_treat_highov_und post_treat_highov_nund ) noomitted

esttab  m* using "3_Output Files/TABLE_5.csv", scsv replace  nonotes  b(3) title("Emissions per Capita - Bank Environment") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest coefsum2 ftest2 coefsum3 ftest3  Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (2) - (3)" "F-Test: Diff. = 0" "Coefficients (1) + (2)" "F-Test: Sum = 0" "Coefficients (1) + (3)" "F-Test: Sum = 0" "Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE"  "Clustering" "Observations" "R-squared") ) order(post_treat post_treat_highov_few post_treat_highov_many post_treat_highov_nbr post_treat_highov_br post_treat_highov_lowt1 post_treat_highov_hight1 post_treat_highov_und post_treat_highov_nund ) keep(post_treat post_treat_highov_few post_treat_highov_many post_treat_highov_nbr post_treat_highov_br post_treat_highov_lowt1 post_treat_highov_hight1 post_treat_highov_und post_treat_highov_nund ) noomitted
********************************************************************************



********************************************************************************
*** Table 6: Leniency
********************************************************************************

use "2_dta Files/stacked_sample.dta",clear

keep if main_sample==1

global controls contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income
global triple_did post_treat_highov post_highov treat_highov post_treat treat post split_lendw_ea_pre

*** Add additional proxies for regulatory leniency
merge m:1 county_fips year using "1_Input Files/Regulators/ex_ante_distance_splits.dta",  keepusing(aggregated_distance)
drop if _merge==2
drop _merge

merge m:1 county_fips year using "1_Input Files/Regulators/toplending_splits.dta",  keepusing(aggregated_toplending)
drop if _merge==2
drop _merge

*** Gopalan Measure: Office Distance
drop helper
g helper = aggregated_distance if overall_event_time<0
bys id_new: egen median_pre = median(helper)
bys group_id: egen median_pre_overall = median(median_pre)
g split_pre_strict_dist = (median_pre>= median_pre_overall)
tab split_pre_strict_dist

g post_treat_strict_dist = post_treat*split_pre_strict_dist
g post_strict_dist = post*split_pre_strict_dist
g treat_strict_dist = treat*split_pre_strict_dist

label var post_treat_strict_dist "Nonattain x Strict"

global triple_did_strict_dist post_treat_strict_dist post_strict_dist treat_strict_dist post_treat treat post split_pre_strict_dist

g post_treat_highov_strict_dist = post_treat_highov if split_pre_strict_dist  ==1
replace  post_treat_highov_strict_dist = 0 if missing(post_treat_highov_strict_dist)

g post_treat_highov_len_dist = post_treat_highov if split_pre_strict_dist  ==0
replace  post_treat_highov_len_dist = 0 if missing(post_treat_highov_len_dist)

g post_treat_lowov_strict_dist = post_treat if split_pre_strict_dist  ==1
replace  post_treat_lowov_strict_dist = 0 if missing(post_treat_lowov_strict_dist)

g post_treat_lowov_len_dist = post_treat if split_pre_strict_dist  ==0
replace  post_treat_lowov_len_dist = 0 if missing(post_treat_lowov_len_dist)

drop helper median_pre median_pre_overall


*** Hirtle Measure: District Toplending
g helper = aggregated_toplending if overall_event_time<0
bys id_new: egen median_pre = median(helper)
bys group_id: egen median_pre_overall = median(median_pre)
g split_pre_strict_topl = (median_pre>= median_pre_overall)
tab split_pre_strict_topl

g post_treat_strict_topl = post_treat*split_pre_strict_topl
g post_strict_topl = post*split_pre_strict_topl
g treat_strict_topl = treat*split_pre_strict_topl

label var post_treat_strict_topl "Nonattain x Strict"

global triple_did_strict_topl post_treat_strict_topl post_strict_topl treat_strict_topl post_treat treat post split_pre_strict_topl

g post_treat_highov_strict_topl = post_treat_highov if split_pre_strict_topl  ==1
replace  post_treat_highov_strict_topl = 0 if missing(post_treat_highov_strict_topl)

g post_treat_highov_len_topl = post_treat_highov if split_pre_strict_topl  ==0
replace  post_treat_highov_len_topl = 0 if missing(post_treat_highov_len_topl)

g post_treat_lowov_strict_topl = post_treat if split_pre_strict_topl  ==1
replace  post_treat_lowov_strict_topl = 0 if missing(post_treat_lowov_strict_topl)

g post_treat_lowov_len_topl = post_treat if split_pre_strict_topl  ==0
replace  post_treat_lowov_len_topl = 0 if missing(post_treat_lowov_len_topl)

drop helper median_pre median_pre_overall
********************************************************************************

*** Tests
eststo clear
eststo m1: reghdfe f_caarel2population $triple_did_strict_dist $controls, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_strict]
local sum = round(_b[post_treat] + _b[post_treat_strict], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'
test post_treat_strict + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "Distance", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m2: reghdfe f_caarel2population post_treat_highov_strict_dist post_treat_highov_len_dist post_treat_lowov_strict_dist post_treat_lowov_len_dist post_highov treat_highov post_treat treat post split_lendw_ea_pre $controls if split_pre_strict_dist!=., absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )

test post_treat_highov_strict = post_treat_highov_len_dist
test post_treat_lowov_strict_dist = post_treat_lowov_len_dist
local sum = round(_b[post_treat_highov_len_dist] - _b[post_treat_highov_strict_dist], .001)
quietly estadd local coefsum2 "`sum'", replace
di `sum'
test _b[post_treat_highov_strict] = _b[post_treat_highov_len_dist]
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest2 "`p_val'", replace
local sum = round(_b[post_treat_lowov_strict] - _b[post_treat_lowov_len_dist], .001)
quietly estadd local coefsum3 "`sum'", replace
di `sum'
test _b[post_treat_lowov_strict] = _b[post_treat_lowov_len_dist]
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest3 "`p_val'", replace
quietly estadd local Specification "Distance", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m3: reghdfe f_caarel2population $triple_did_strict_topl $controls, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_strict]
local sum = round(_b[post_treat] + _b[post_treat_strict], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'
test post_treat_strict + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "Top Banks", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m4: reghdfe f_caarel2population post_treat_highov_strict_topl post_treat_highov_len_topl post_treat_lowov_strict_topl post_treat_lowov_len_topl post_highov treat_highov post_treat treat post split_lendw_ea_pre $controls if split_pre_strict_topl!=., absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )

test post_treat_highov_strict = post_treat_highov_len_topl
test post_treat_lowov_strict_topl = post_treat_lowov_len_topl
local sum = round(_b[post_treat_highov_len_topl] - _b[post_treat_highov_strict_topl], .001)
quietly estadd local coefsum2 "`sum'", replace
di `sum'
test _b[post_treat_highov_strict] = _b[post_treat_highov_len_topl]
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest2 "`p_val'", replace
local sum = round(_b[post_treat_lowov_strict] - _b[post_treat_lowov_len_topl], .001)
quietly estadd local coefsum3 "`sum'", replace
di `sum'
test _b[post_treat_lowov_strict] = _b[post_treat_lowov_len_topl]
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest3 "`p_val'", replace
quietly estadd local Specification "Top Banks", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

label var post_treat "(1) Nonattain"
label var post_treat_strict_dist "(2) Nonattain x Strict"
label var post_treat_strict_topl "(2) Nonattain x Strict"

label var post_treat_highov_strict_dist "(5) Nonattain x High Oversight - Strict"
label var post_treat_highov_len_dist "(6) Nonattain x High Oversight - Lenient"

label var post_treat_lowov_strict_dist "(3) Nonattain x Low Oversight - Strict"
label var post_treat_lowov_len_dist "(4) Nonattain x Low Oversight - Lenient"

esttab  m* , nonotes  b(3) title("Emissions per Capita - Regulator Leniency") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest coefsum3 ftest3  coefsum2 ftest2 Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (1) + (2)" "F-Test: Sum = 0" "Coefficients (3) - (4)"  "F-Test: Diff. = 0" "Coefficients (5) - (6)" "F-Test: Diff. = 0" "Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE"  "Clustering" "Observations" "R-squared") ) order(post_treat ///
 post_treat_strict_dist post_treat_strict_topl ///
post_treat_lowov_strict_dist post_treat_lowov_len_dist  post_treat_highov_strict_dist post_treat_highov_len_dist ///
post_treat_lowov_strict_topl post_treat_lowov_len_topl  post_treat_highov_strict_topl post_treat_highov_len_topl) keep(post_treat ///
 post_treat_strict_dist post_treat_strict_topl ///
post_treat_lowov_strict_dist post_treat_lowov_len_dist  post_treat_highov_strict_dist post_treat_highov_len_dist ///
post_treat_lowov_strict_topl post_treat_lowov_len_topl  post_treat_highov_strict_topl post_treat_highov_len_topl) noomitted

esttab  m* using "3_Output Files/TABLE_6.csv", scsv replace  nonotes  b(3) title("Emissions per Capita - Regulator Leniency") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest coefsum3 ftest3  coefsum2 ftest2 Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (1) + (2)" "F-Test: Sum = 0" "Coefficients (3) - (4)"  "F-Test: Diff. = 0" "Coefficients (5) - (6)" "F-Test: Diff. = 0" "Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE"  "Clustering" "Observations" "R-squared") ) order(post_treat ///
 post_treat_strict_dist post_treat_strict_topl ///
post_treat_lowov_strict_dist post_treat_lowov_len_dist  post_treat_highov_strict_dist post_treat_highov_len_dist ///
post_treat_lowov_strict_topl post_treat_lowov_len_topl  post_treat_highov_strict_topl post_treat_highov_len_topl) keep(post_treat ///
 post_treat_strict_dist post_treat_strict_topl ///
post_treat_lowov_strict_dist post_treat_lowov_len_dist  post_treat_highov_strict_dist post_treat_highov_len_dist ///
post_treat_lowov_strict_topl post_treat_lowov_len_topl  post_treat_highov_strict_topl post_treat_highov_len_topl) noomitted



********************************************************************************
*** Table 7: Bank regulatory oversight and small business lending to NAS counties
********************************************************************************

use "2_dta Files/stacked_sample.dta",clear

keep if main_sample==1

global controls contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income
global triple_did post_treat_highov post_highov treat_highov post_treat treat post split_lendw_ea_pre

g helper_lendw = sev_ea_lendw if overall_event_time< 0
bys id_new : egen m_helper_lendw = sum(helper_lendw)

drop helper

foreach var in pre_hight1_lendw{
	g helper = `var' if overall_event_time< 0
	bys id_new : egen m_`var' = sum(helper)
	g fraction = m_`var'/m_helper_lendw
	replace fraction = 0 if m_helper_lendw == 0
	bys group_id split_lendw_ea_pre: egen median_`var' =median(fraction)
	bys group_id split_lendw_ea_pre: egen ventiles=xtile(fraction), n(20)
	g split_`var'= 1 if fraction> median_`var' & fraction !=. & median_`var'!=.
	replace split_`var'= 0 if fraction<= median_`var' & fraction !=. & median_`var'!=.
	bys id_new (split_`var'): replace split_`var' = split_`var'[1] if missing(split_`var')
	replace split_`var' = 0 if split_lendw_ea_pre ==0
	g split_`var'_25 = 1 if ventiles>=16
	replace split_`var'_25 = 0 if missing(split_`var'_25)
	replace split_`var'_25 = 0 if split_lendw_ea_pre ==0
	drop fraction helper ventiles m_`var' median_`var'
}

g post_treat_highov_imp_t1 = post_treat_highov if   split_pre_hight1_lendw_25 ==1
replace  post_treat_highov_imp_t1 = 0 if missing(post_treat_highov_imp_t1)
g post_treat_highov_nimp_t1 = post_treat_highov if  split_pre_hight1_lendw_25 ==0
replace  post_treat_highov_nimp_t1 = 0 if missing(post_treat_highov_nimp_t1)

eststo clear
eststo m1: reghdfe f_totalloans2population $triple_did $controls, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id)

local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
test post_treat_highov + post_treat =0
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace

quietly estadd local Specification "", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m2: reghdfe f_totalloans2population $triple_did $controls [aweight = ebw], absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id)

local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
test post_treat_highov + post_treat =0
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace

quietly estadd local Specification "EBW", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m3: reghdfe f_totalcorrloans2population $triple_did $controls, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id)

local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
test post_treat_highov + post_treat =0
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace

quietly estadd local Specification "", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m4: reghdfe f_totalcorrloans2population $triple_did $controls  [aweight = ebw], absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id)

local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
test post_treat_highov + post_treat =0
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace

quietly estadd local Specification "EBW", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m5: reghdfe f_totalcorrloans2population post_treat_highov_imp_t1 post_treat_highov_nimp_t1 post_treat_highov post_treat  post_highov treat_highov treat post split_lendw_ea_pre $controls  ,  absorb(county_fips#group_id  year#group_id ) vce(cluster county_fips#group_id )

local sum = round( _b[post_treat_highov_nimp] - _b[post_treat_highov_imp], .001)
quietly estadd local coefsum2 "`sum'", replace
test post_treat_highov_imp = post_treat_highov_nimp
local p_val = round(r(p), .001)
quietly estadd local ftest2 "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_nimp], .001)
quietly estadd local coefsum4 "`sum'", replace
test post_treat_highov_nimp+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest4 "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_imp], .001)
quietly estadd local coefsum5 "`sum'", replace
test post_treat_highov_imp+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest5 "`p_val'", replace

quietly estadd local Specification "Score", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

label var post_treat "(1) Nonattain"
label var post_treat_highov "(2) Nonattain x High Oversight"
label var post_treat_highov_nimp_t1  "(3) Nonattain x High Oversight - Low"
label var post_treat_highov_imp_t1  "(4) Nonattain x High Oversight - High"

label var f_totalloans2population "All SBL"
esttab  m* , nonotes  b(3) title("Small Business Lending") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest coefsum2 ftest2 coefsum4 ftest4 coefsum5 ftest5 Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0 0 0 0 0 0 0 %12.0fc %12.3fc)  label("Coefficients (1)+(2)" "F-Test: Sum = 0"  "Coefficients (3)-(4)" "F-Test: Diff. = 0" ///
"Coefficients (1)+(3)" "F-Test: Sum = 0" ///
"Coefficients (1)+(4)" "F-Test: Sum = 0" ///
"Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE" "Clustering" "Observations" "R-squared") ) keep(post_treat post_treat_highov   post_treat_highov_nimp_t1 post_treat_highov_imp_t1) order(post_treat post_treat_highov post_treat_highov_nimp_t1 post_treat_highov_imp_t1) noomitted

esttab  m* using "3_Output Files/TABLE_7.csv", scsv replace  nonotes  b(3) title("Small Business Lending") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest coefsum2 ftest2 coefsum4 ftest4 coefsum5 ftest5 Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0 0 0 0 0 0 0 %12.0fc %12.3fc)  label("Coefficients (1)+(2)" "F-Test: Sum = 0"  "Coefficients (3)-(4)" "F-Test: Diff. = 0" ///
"Coefficients (1)+(3)" "F-Test: Sum = 0" ///
"Coefficients (1)+(4)" "F-Test: Sum = 0" ///
"Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE" "Clustering" "Observations" "R-squared") ) keep(post_treat post_treat_highov   post_treat_highov_nimp_t1 post_treat_highov_imp_t1) order(post_treat post_treat_highov post_treat_highov_nimp_t1 post_treat_highov_imp_t1) noomitted

********************************************************************************
*** Economic Significance:
sum population if treat==1 & post ==0
di .047*210313.9*1000
*** 9.9m
sum f_totalloans2population if treat==1 & post ==0
di .047/1.52
*** .031

di 9.9*292
di 9884753.3*292
*** 2.9
********************************************************************************

********************************************************************************
*** Figure 3: Bank regulatory oversight and small business lending to NAS counties
********************************************************************************
eventdd f_totalloans2population contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income [aweight = ebw], timevar(time_to_treat) method(hdfe,absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )) lags(5) leads(5) inrange over(split_lendw_ea_pre) jitter(0.2) graph_op(graphregion(color(white)) ytitle("All SBL") legend(pos(6)  order(2 "Low Bank Reg Oversight" - " " 4 "High Bank Reg Oversight" 1 "95% CI") rows(2) cols(2) region(lstyle(none)))  xtitle("Event Time") xline(-0, lcolor(red) lpattern(dash)))  coef_op(g1(ms(Sh)) g2(ms(Oh))) ci(rarea, g1(color(gs12%40)) g2(color(gs12%60))) noline
graph save "Graph" "3_Output Files/Graphs/Fig_4_lending.gph", replace
********************************************************************************
********************************************************************************