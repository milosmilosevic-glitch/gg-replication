/*******************************************************************************
This do-file further processes data mostly needed for the construction of 
cross-sectional variables.
*******************************************************************************/
 



********************************************************************************
*** Prepare call report data needed in cross-sectional tests
********************************************************************************

tempfile sbl_orig

*** Call Report Map
*** Import full WRDS Export (dta format) including RSSD9001 RSSD9050 RSSD9999)
use "0_Raw Data/Call Reports/ID Map/rcon_cert_rssdid.dta" , clear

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

save "1_Input Files/Bank Enforcement/Call_Rep_MAP.dta", replace
********************************************************************************

*** Prepare Call Report Data
import delimited "1_Input Files/Call Rep/bank_year_panel.csv", clear

destring total_assets total_loans ci_loans loans_re loans_cons loans_pd90  loans_nonacc npl tier1_cap total_rwa total_equity total_capital, replace force
replace tier1_cap_r = "" if tier1_cap_r =="NA"
replace tier1_cap_r = "" if tier1_cap_r =="0"
g contr_size = ln(total_assets)
g contr_leverage = total_equity/total_assets
g contr_tier1 = tier1_cap/total_rwa
g contr_capital = total_capital/total_rwa
g contr_npl = npl/total_loans
replace contr_npl = (loans_nonacc+loans_pd90)/total_loans if missing(npl) & year>=2017
winsor2 contr*, replace

save "1_Input Files/Call Rep/bank_level_controls.dta", replace
********************************************************************************

*** Prepare Bank Improvements based on operational dimensions
import delimited "0_Raw Data/Call Reports/WRDS_Export_OperationalVars.csv", clear
rename riad4150 n_employees
rename riad4107 interest_income
rename riad4093 noninterest_expenses

foreach var in n_employees interest_income noninterest_expenses{
	replace `var' = 0 if missing(`var')
}

g year = substr(rssd9999, 1, 4)
destring year, replace
g  month = substr(rssd9999, 6, 2)
destring month, replace
keep if month==12
label var rssd9001 bank_id
label var rssd9050 cert

duplicates drop
duplicates report rssd9050 year
* Some duplicates; slight differences on individual variables; keep larger values
bys rssd9050 year: g obs = _N
sort obs rssd9050 year
bys rssd9050 year: egen max_emp = max(n_employees)
drop if obs>1 & n_employees<max_emp
drop obs

bys rssd9050 year: g obs = _N
bys rssd9050 year: egen max_int = max(interest_income)
drop if obs>1 & interest_income<max_int
drop obs

bys rssd9050 year: g obs = _N
bys rssd9050 year: egen max_exp = max(noninterest_expenses)
drop if obs>1 & noninterest_expenses<max_exp
drop max_exp obs

keep rssd9001 rssd9050 year n_employees interest_income noninterest_expenses
duplicates drop
duplicates report rssd9050 year
* No duplicates remaining

rename rssd9050 cert
rename rssd9001 rssdid

save "1_Input Files/Call Rep/operationalVars.dta", replace
********************************************************************************

*** Calculate Improvements
use "1_Input Files/Call Rep/bank_level_controls.dta", clear

merge 1:1 rssdid year using "1_Input Files/Call Rep/operationalVars.dta"
keep if _merge==3
drop _merge

g nonint_exp2totalassets = noninterest_expenses/total_assets
g intinc2totalassets = interest_income/total_assets
g tier1_leverage = tier1_cap / total_assets
winsor2 nonint_exp2totalassets intinc2totalassets tier1_leverage, replace

*** Set the time-series and calculate leads, lags, and deltas of the relevant variables
*** Calculate main variables for a 3-year specification plus robustness specifications based on four and two year windows
tsset cert year

*** Non-interest Expenses
tssmooth ma lag_nonint_exp2totalassets=nonint_exp2totalassets, window(3 0 0)
tssmooth ma lead_nonint_exp2totalassets=nonint_exp2totalassets, window(0 0 3)
g delta_nonint_exp2totalassets = (lead_nonint_exp2totalassets-lag_nonint_exp2totalassets)/lag_nonint_exp2totalassets
drop lag_nonint_exp2totalassets lead_nonint_exp2totalassets

tssmooth ma lag_nonint_exp2totalassets=nonint_exp2totalassets, window(4 0 0)
tssmooth ma lead_nonint_exp2totalassets=nonint_exp2totalassets, window(0 0 4)
g delta_nonint_exp2totalassets_4 = (lead_nonint_exp2totalassets-lag_nonint_exp2totalassets)/lag_nonint_exp2totalassets
drop lag_nonint_exp2totalassets lead_nonint_exp2totalassets

tssmooth ma lag_nonint_exp2totalassets=nonint_exp2totalassets, window(2 0 0)
tssmooth ma lead_nonint_exp2totalassets=nonint_exp2totalassets, window(0 0 2)
g delta_nonint_exp2totalassets_2 = (lead_nonint_exp2totalassets-lag_nonint_exp2totalassets)/lag_nonint_exp2totalassets


*** Interest Income
tssmooth ma lag_intinc2totalassets=intinc2totalassets, window(3 0 0)
tssmooth ma lead_intinc2totalassets=intinc2totalassets, window(0 0 3)
g delta_intinc2totalassets = (lead_intinc2totalassets-lag_intinc2totalassets)/lag_intinc2totalassets
drop lag_intinc2totalassets lead_intinc2totalassets

tssmooth ma lag_intinc2totalassets=intinc2totalassets, window(4 0 0)
tssmooth ma lead_intinc2totalassets=intinc2totalassets, window(0 0 4)
g delta_intinc2totalassets_4 = (lead_intinc2totalassets-lag_intinc2totalassets)/lag_intinc2totalassets
drop lag_intinc2totalassets lead_intinc2totalassets

tssmooth ma lag_intinc2totalassets=intinc2totalassets, window(2 0 0)
tssmooth ma lead_intinc2totalassets=intinc2totalassets, window(0 0 2)
g delta_intinc2totalassets_2 = (lead_intinc2totalassets-lag_intinc2totalassets)/lag_intinc2totalassets

*** Employees
tssmooth ma lag_employees=n_employees, window(3 0 0)
tssmooth ma lead_employees=n_employees, window(0 0 3)
g delta_employees = (lead_employees-lag_employees)/lag_employees
drop lag_employees lead_employees

tssmooth ma lag_employees=n_employees, window(4 0 0)
tssmooth ma lead_employees=n_employees, window(0 0 4)
g delta_employees_4 = (lead_employees-lag_employees)/lag_employees
drop lag_employees lead_employees

tssmooth ma lag_employees=n_employees, window(2 0 0)
tssmooth ma lead_employees=n_employees, window(0 0 2)
g delta_employees_2 = (lead_employees-lag_employees)/lag_employees

*** Ex ante Tier 1
tssmooth ma lag_tier1=contr_tier1, window(3 0 0)
tssmooth ma lag_tier1_4=contr_tier1, window(4 0 0)
tssmooth ma lag_tier1_2=contr_tier1, window(2 0 0)


keep cert rssdid year delta_nonint_exp2totalassets delta_nonint_exp2totalassets_4 delta_nonint_exp2totalassets_2 delta_intinc2totalassets delta_intinc2totalassets_4 delta_intinc2totalassets_2 delta_employees delta_employees_4 delta_employees_2 lag_tier1 lag_tier1_4 lag_tier1_2
save "1_Input Files/Call Rep/improvements_prelim.dta", replace
********************************************************************************

********************************************************************************
*** Generate lending weights
********************************************************************************
import delimited "1_Input Files/SBL DATA/SB_lending_origination_all_NAS_BANK_COUNTY.csv", clear
compress
save `sbl_orig', replace
destring rssdid, replace force
drop if missing(rssdid)
g total_loan_amt = amt_sbl_250_100k+amt_sbl_1m_250k+amt_sbl_l100k

g total_loans_n_ml = n_sbl_250_100k+n_sbl_1m_250k
* Require at least one loan >100k
keep if total_loans_n_ml>0 & total_loans_n_ml !=.

* Generate map of banks active in sbal lending in counties
preserve
keep rssdid county_fips year total_loan_amt
duplicates drop
g ind_bank_sbl_active = 1
save "1_Input Files/SBL Data/banks_active_in_counties.dta", replace
restore

bys rssdid county_fips year: egen sum_sbl_bank = sum(total_loan_amt)
bys county_fips year: egen sum_sbl_total = sum(total_loan_amt)
g lending_weight = sum_sbl_bank/sum_sbl_total

keep rssdid county_fips year lending_weight
duplicates drop
bys county_fips year: egen county_year_sum = sum(lending_weight)

egen id = group(rssdid county_fips)
xtset id year
g l_lending_weight = l.lending_weight

save "1_Input Files/SBL Data/bank_county_lendw_map.dta", replace
********************************************************************************

********************************************************************************
*** Process Bank Enforcement actions
********************************************************************************

*** Non-terminated Bank Enforcement actions
cd "$path"
import excel "0_Raw Data/Bank Enforcement/SPGlobal_EnforcementActions_01-Mar-2024_v2.xlsx", sheet("IMPORT") firstrow clear

g year = year(IssuedDate)
g month = month(IssuedDate)
destring cert rssdid, replace force
g ind_enforcement = 1

g enforcement_type = lower(Enforcement)
g ind_severe_enf = 1 if strpos(enforcement_type, "cease")>0 & strpos(enforcement_type, "person")==0
replace ind_severe_enf = 1 if strpos(enforcement_type, "formal agreement")>0 & strpos(enforcement_type, "person")==0
replace ind_severe_enf = 1 if strpos(enforcement_type, "prompt corrective")>0 & strpos(enforcement_type, "person")==0
replace ind_severe_enf = 0 if missing(ind_severe_enf)
keep if ind_severe_enf==1
keep if year>1998
keep if year<2023

count if missing(rssdid)
* 12 missing

*** Manually inspect & correct missing IDs if possible
list Company if missing(rssdid)
replace rssdid = 2380443 if Company =="The Goldman Sachs Group"
replace rssdid = 790105 if Company =="Bank Hapoalim BM"
replace rssdid = 1575569 if Company =="BNP Paribas USA Inc."
replace rssdid = 1141991 if Company =="Wells Fargo Financial LLC"
replace rssdid = 3219700 if Company =="MetLife Inc."
replace rssdid = 3063725 if Company =="Downey Financial Corp."
replace rssdid = 3851379 if Company =="Universal Savings Banc Hldg"

list Company if missing(rssdid)
* Federal One Holdings LLC
* National Bank of Pakistan
* AmFin Financial Corp.
* Seattle Financial Group Inc.
drop if missing(rssdid)

g start_year = year
g end_year = year(Terminated)
count if missing(end_year)
* Since non-terminated Bank Enforcement Actions:
replace end_year = start_year

keep rssdid start_year end_year year ind_severe_enf

*** Generate unique ID for Bank Enforcement Actions
g id = 1
g id_2 = _n
tostring id, replace
tostring id_2, replace
g ea_id = id+id_2
drop id id_2

save "1_Input Files/Bank Enforcement/EA_nonterm.dta", replace
********************************************************************************

*** Terminated Bank Enforcement Actions
import excel "0_Raw Data/Bank Enforcement/terminated_SPGlobal_EnforcementActions_01-Mar-2024_v2.xlsx", sheet("IMPORT") firstrow clear

g year = year(IssuedDate)
g month = month(IssuedDate)
destring cert rssdid, replace force

g enforcement_type = lower(Enforcement)
g ind_severe_enf = 1 if strpos(enforcement_type, "cease")>0 & strpos(enforcement_type, "person")==0
replace ind_severe_enf = 1 if strpos(enforcement_type, "formal agreement")>0 & strpos(enforcement_type, "person")==0
replace ind_severe_enf = 1 if strpos(enforcement_type, "prompt corrective")>0 & strpos(enforcement_type, "person")==0
replace ind_severe_enf = 0 if missing(ind_severe_enf)
keep if ind_severe_enf==1
keep if year>1998
keep if year<2023

count if missing(rssdid)
*** 54 missing

*** Manually inspect & correct missing IDs if possible
list Company if missing(rssdid)
replace rssdid = 2380443 if Company =="The Goldman Sachs Group"
replace rssdid = 3851379 if Company =="Universal Savings Banc Hldg"
replace rssdid = 2277860 if Company =="Capital One Financial Corp."
replace rssdid = 1064027 if Company =="First Bankshares Inc."
replace rssdid = 1391778 if Company =="Comenity Bank"
replace rssdid = 3224580 if Company =="Comenity Capital Bank"
replace rssdid = 1111435 if Company =="State Street Corp."
replace rssdid = 3925597 if Company =="Discover Financial Services"
replace rssdid = 5859511 if Company =="TIAA-CREF Trust Co. FSB"
replace rssdid = 1020201 if Company =="HSBC Holdings plc"
replace rssdid = 1275216 if Company =="American Express Co."
replace rssdid = 3793536 if Company =="American Express Travel"
replace rssdid = 671576	 if Company =="Doral Financial Corp."
replace rssdid = 750864	 if Company =="BUSA Servicing Inc."
replace rssdid = 709639	 if Company =="Macon Bancorp"
replace rssdid = 2162966 if Company =="Morgan Stanley"
replace rssdid = 1562859 if Company =="Ally Financial Inc."
replace rssdid = 1251881 if Company =="HSBC Finance Corp."
replace rssdid = 3848931 if Company =="Pedcor Financial LLC"
replace rssdid = 3308574 if Company =="Paramount Bank"
replace rssdid = 5596236 if Company =="Belvedere Capital Fund II L.P."
replace rssdid = 5596236 if Company =="Belvedere Capital Partners LLC"
replace rssdid = 827560 if Company =="Finance Factors Ltd."
replace rssdid = 4523431 if Company =="Waterstone Financial Inc."
replace rssdid = 3563739 if Company =="Capmark Bank"
replace rssdid = 2255288 if Company =="Davidson Trust Co."
replace rssdid = 3821916 if Company =="First Command Finl Svcs Inc"
replace rssdid = 1565485 if Company =="Southern Pacific Bank"
replace rssdid = 827560 if Company =="Finance Factors Ltd."

list Company if missing(rssdid)
*** Discover Financial Services
*** Argent Trust Co. NA
*** Patriot Holdings Nevada Inc.
*** BW Bancorp
*** American Bank of the North
*** TCV Trust & Wealth Mgmt
*** Currituck Resolution Ppts Inc
*** Pierce County Bancorp
*** CBR Holdings Inc.
*** Imperial Capital Bancorp Inc
*** IT&S of Iowa Inc.
*** Wilshire Acquisitions Corp
*** 60 MONROE CTR BR
*** Golden Prague FS&LA
*** Allfirst Financial Inc.
*** Public Finance Service Inc.
*** Providian National Bank
*** Bay View Bank NA
drop if missing(rssdid)

g start_year = year
g end_year = year(Terminated)
count if missing(end_year)
* No missings

keep rssdid ind_severe_enf start year end_year year

*** Generate unique ID for Bank Enforcement Actions
g id = 2
g id_2 = _n
tostring id, replace
tostring id_2, replace
g ea_id = id+id_2
drop id id_2


*** Append the terminated by the non-terminated set of Bank Enforcement Actions
append using "1_Input Files/Bank Enforcement/EA_nonterm.dta"

*** Require Call Reports
merge m:1 rssdid year using "1_Input Files/Bank Enforcement/Call_Rep_MAP"
keep if _merge==3
drop _merge
keep if ind_call==1

*** Require SBL Data
merge m:1 rssdid using "1_Input Files/SBL Data/sbl_MAP.dta"
* 837 SEAs matched to SBL Banks
keep if _merge==3
drop _merge

save "1_Input Files/Bank Enforcement/EA_all.dta", replace
*****************************************************************************


********************************************************************************
*** Merge Bank Enforcement actions with improvement data
********************************************************************************

cd "$path"
*** *
use "1_Input Files/Bank Enforcement/EA_all.dta", clear

*** Add improvement data
merge m:1 rssdid year using "1_Input Files/Call Rep/improvements_prelim.dta"
keep if _merge == 3
drop _merge

egen nonint_exp2totalassets_pct=xtile(delta_nonint_exp2totalassets), n(20)
egen intinc2totalassets_pct=xtile(delta_intinc2totalassets), n(20)
egen employees_pct=xtile(delta_employees), n(20)

replace nonint_exp2totalassets_pct = 0 if missing(nonint_exp2totalassets_pct)
replace intinc2totalassets_pct = 0 if missing(intinc2totalassets_pct)
replace employees_pct = 0 if missing(employees_pct)

*** cutoff value of 16 ->define top quartile
*** robustness tests: 15 or 17 as cutoffs (i.e., top 30 vs. top 20%)
foreach spec in base p20 p30 {
	if "`spec'"=="base" {
		local suffix ""
		local cutoff 16
	}
	if "`spec'"=="p20" {
		local suffix "_20"
		local cutoff 17
	}
	if "`spec'"=="p30" {
		local suffix "_30"
		local cutoff 15
	}

	g ind_impr_nonintexp`suffix' = 1 if nonint_exp2totalassets_pct>=`cutoff'
	g ind_impr_intinc`suffix' = 1 if intinc2totalassets_pct>=`cutoff'
	g ind_impr_emp`suffix' = 1 if employees_pct>=`cutoff'
}

drop nonint_exp2totalassets_pct intinc2totalassets_pct employees_pct

*** Alternative duration of measurement: 4y window
egen nonint_exp2totalassets_pct=xtile(delta_nonint_exp2totalassets_4), n(20)
egen intinc2totalassets_pct=xtile(delta_intinc2totalassets_4), n(20)
egen employees_pct=xtile(delta_employees_4), n(20)

replace nonint_exp2totalassets_pct = 0 if missing(nonint_exp2totalassets_pct)
replace intinc2totalassets_pct = 0 if missing(intinc2totalassets_pct)
replace employees_pct = 0 if missing(employees_pct)

foreach var in nonintexp intinc emp {
	if "`var'"=="nonintexp" local pct nonint_exp2totalassets_pct
	if "`var'"=="intinc" local pct intinc2totalassets_pct
	if "`var'"=="emp" local pct employees_pct
	g ind_impr_`var'_4y = 1 if `pct'>=16
}

drop nonint_exp2totalassets_pct intinc2totalassets_pct employees_pct

*** Alternative duration of measurement: 2y window
egen nonint_exp2totalassets_pct=xtile(delta_nonint_exp2totalassets_2), n(20)
egen intinc2totalassets_pct=xtile(delta_intinc2totalassets_2), n(20)
egen employees_pct=xtile(delta_employees_2), n(20)

replace nonint_exp2totalassets_pct = 0 if missing(nonint_exp2totalassets_pct)
replace intinc2totalassets_pct = 0 if missing(intinc2totalassets_pct)
replace employees_pct = 0 if missing(employees_pct)

foreach var in nonintexp intinc emp {
	if "`var'"=="nonintexp" local pct nonint_exp2totalassets_pct
	if "`var'"=="intinc" local pct intinc2totalassets_pct
	if "`var'"=="emp" local pct employees_pct
	g ind_impr_`var'_2y = 1 if `pct'>=16
}

*** Ex ante Tier 1 Capital
egen delta_pre_t1_pct=xtile(lag_tier1), n(20)
replace delta_pre_t1_pct = 0 if missing(delta_pre_t1_pct)
g ind_hight1_pre = 1 if delta_pre_t1_pct>=16
g ind_hight1_pre_med = 1 if delta_pre_t1_pct>=11
g ind_hight1_pre_20 = 1 if delta_pre_t1_pct>=17
g ind_hight1_pre_30 = 1 if delta_pre_t1_pct>=15

drop delta_pre_t1_pct

egen delta_pre_t1_pct=xtile(lag_tier1), n(3)
replace delta_pre_t1_pct = 0 if missing(delta_pre_t1_pct)
g ind_hight1_pre_terc = 1 if delta_pre_t1_pct==3
g ind_lowt1_pre_terc = 1 if delta_pre_t1_pct>=2

*** Alternative duration of measurement: 2y window
drop delta_pre_t1_pct
egen delta_pre_t1_pct=xtile(lag_tier1_4), n(20)
replace delta_pre_t1_pct = 0 if missing(delta_pre_t1_pct)
g ind_hight1_pre_med_4y = 1 if delta_pre_t1_pct>=11
drop delta_pre_t1_pct
egen delta_pre_t1_pct=xtile(lag_tier1_2), n(20)
replace delta_pre_t1_pct = 0 if missing(delta_pre_t1_pct)
g ind_hight1_pre_med_2y = 1 if delta_pre_t1_pct>=11


foreach var in ind_impr_nonintexp ind_impr_intinc ind_impr_emp ind_impr_nonintexp_20 ind_impr_intinc_20 ind_impr_emp_20 ind_impr_nonintexp_30 ind_impr_intinc_30 ind_impr_emp_30 ind_impr_nonintexp_4y ind_impr_intinc_4y ind_impr_emp_4y ind_impr_nonintexp_2y ind_impr_intinc_2y ind_impr_emp_2y ind_hight1_pre ind_hight1_pre_med ind_hight1_pre_20 ind_hight1_pre_30 ind_hight1_pre_terc ind_lowt1_pre_terc ind_hight1_pre_med_4y ind_hight1_pre_med_2y{
	replace `var' = 0 if missing(`var')
}

*** Generate aggregate improvement scores
g overall_impr = ind_impr_nonintexp + ind_impr_intinc + ind_impr_emp
g overall_impr_20 = ind_impr_nonintexp_20 + ind_impr_intinc_20 + ind_impr_emp_20
g overall_impr_30 = ind_impr_nonintexp_30 + ind_impr_intinc_30 + ind_impr_emp_30
g overall_impr_2 = ind_impr_nonintexp + ind_impr_emp
g ind_impr_emp_nonin = 1 if ind_impr_emp ==1 | ind_impr_nonintexp ==1
replace ind_impr_emp_nonin = 0 if missing(ind_impr_emp_nonin)
g overall_impr_4y = ind_impr_nonintexp_4y + ind_impr_intinc_4y + ind_impr_emp_4y
g overall_impr_2y = ind_impr_nonintexp_2y + ind_impr_intinc_2y + ind_impr_emp_2y

save "1_Input Files/Bank Enforcement/EA_all_impr.dta", replace
********************************************************************************



********************************************************************************
*** Construct county-level aggregate measures
********************************************************************************

use "1_Input Files/Bank Enforcement/EA_all.dta", clear

*** Add improvements
merge 1:1 ea_id using "1_Input Files/Bank Enforcement/EA_all_impr.dta", keepusing(overall_impr overall_impr_20 overall_impr_30 overall_impr_4y overall_impr_2y ind_impr_emp_nonin overall_impr_2 ind_hight1_pre ind_hight1_pre_med  ind_hight1_pre_20 ind_hight1_pre_30 ind_hight1_pre_terc ind_lowt1_pre_terc ind_hight1_pre_med_4y ind_hight1_pre_med_2y)
drop if _merge==2
drop _merge
save "1_Input Files/Bank Enforcement/EA_all_fordescr.dta", replace

foreach var in ind_severe_enf overall_impr overall_impr_20 overall_impr_30 overall_impr_4y overall_impr_2y ind_impr_emp_nonin overall_impr_2 ind_hight1_pre ind_hight1_pre_med  ind_hight1_pre_20 ind_hight1_pre_30 ind_hight1_pre_terc ind_lowt1_pre_terc ind_hight1_pre_med_4y ind_hight1_pre_med_2y{
	replace `var' = 0 if missing(`var')
}

*** Generate annual panel
drop year
expand end_year - start_year + 1
sort ea_id rssdid start_year end_year
bys ea_id (rssdid start_year end_year): g obs = (_n-1)
g year = start_year + obs

*Keep only maximum of 10 years for a severe EA to remove rare outliers (47 bank-years eliminated)
keep if year <=start_year+9

foreach var in ind_severe_enf overall_impr overall_impr_20 overall_impr_30 overall_impr_4y overall_impr_2y ind_impr_emp_nonin overall_impr_2 ind_hight1_pre ind_hight1_pre_med  ind_hight1_pre_20 ind_hight1_pre_30 ind_hight1_pre_terc ind_lowt1_pre_terc ind_hight1_pre_med_4y ind_hight1_pre_med_2y{
	rename `var' `var'_temp
	bys rssdid year: egen `var' = max(`var'_temp)
	drop `var'_temp
}

keep rssdid year ind_severe_enf overall_impr overall_impr_20 overall_impr_30 overall_impr_4y overall_impr_2y ind_impr_emp_nonin overall_impr_2 ind_hight1_pre ind_hight1_pre_med  ind_hight1_pre_20 ind_hight1_pre_30 ind_hight1_pre_terc ind_lowt1_pre_terc ind_hight1_pre_med_4y ind_hight1_pre_med_2y
duplicates drop
duplicates report rssdid year
* No duplicates remaining
* Restult: Bank-year panel indicating bank-years subject to severe enforcement actions

save "1_Input Files/Bank Enforcement/EA_formerge.dta", replace
********************************************************************************


*** Aggregate to the county level
use "1_Input Files/SBL Data/bank_county_lendw_map.dta", clear

merge m:1 rssdid year using "1_Input Files/Bank Enforcement/EA_formerge.dta"
drop if _merge == 2
drop _merge

foreach var in ind_severe_enf overall_impr overall_impr_20 overall_impr_30 overall_impr_4y overall_impr_2y ind_impr_emp_nonin overall_impr_2 ind_hight1_pre ind_hight1_pre_med  ind_hight1_pre_20 ind_hight1_pre_30 ind_hight1_pre_terc ind_lowt1_pre_terc ind_hight1_pre_med_4y ind_hight1_pre_med_2y{
	replace `var' = 0 if missing(`var')
}

g sev_enforcement_lendw = ind_severe_enf*l_lending_weight
bys county_fips year: egen sev_ea_lendw = sum(sev_enforcement_lendw)

rename ind_severe_enf ind_severe_enf_temp
bys county_fips year: egen ind_severe_enf = max(ind_severe_enf_temp)

foreach pair in ///
	"overall_impr imp_score_lendw" ///
	"overall_impr_20 imp_score_lendw_20" ///
	"overall_impr_30 imp_score_lendw_30" ///
	"overall_impr_4y imp_score_lendw_4y" ///
	"overall_impr_2y imp_score_lendw_2y" ///
	"ind_impr_emp_nonin imp_emp_nonin_lendw" ///
	"overall_impr_2 imp_score_2_lendw" ///
	"ind_hight1_pre pre_hight1_25_lendw" ///
	"ind_hight1_pre_20 pre_hight1_20_lendw" ///
	"ind_hight1_pre_30 pre_hight1_30_lendw" ///
	"ind_hight1_pre_med pre_hight1_lendw" ///
	"ind_hight1_pre_terc pre_hight1_terc_lendw" ///
	"ind_lowt1_pre_terc pre_lowt1_terc_lendw" ///
	"ind_hight1_pre_med_4y pre_hight1_lendw_4y" ///
	"ind_hight1_pre_med_2y pre_hight1_lendw_2y" {
	tokenize "`pair'"
	g `2'_temp = `1'*l_lending_weight
	bys county_fips year: egen `2' = sum(`2'_temp)
}

keep county_fips year sev_ea_lendw ind_severe_enf   imp_score_lendw   imp_score_lendw_20   imp_score_lendw_30 imp_score_lendw_4y imp_score_lendw_2y  pre_hight1_lendw pre_hight1_25_lendw pre_hight1_lendw_4y pre_hight1_lendw_2y imp_score_2_lendw imp_emp_nonin_lendw   pre_hight1_30_lendw pre_hight1_20_lendw pre_hight1_terc_lendw pre_lowt1_terc_lendw
duplicates drop
g county_fips_int = county_fips

save "1_Input Files/Bank Enforcement/EA_county_lendw.dta", replace
********************************************************************************
********************************************************************************

********************************************************************************
*** STAGE1-OFF: Calculate additional cross-sectional variables (rest of file)
*** Stage 1 of the replication (Table 3, column 2) stops here. All code below
*** this marker (lines 592-1801 of 02_package 2_Data_Processing.do) is switched
*** off by the exit command and is never executed: banks per capita, county
*** GDP, county size, small business establishments, loan loss reserves and
*** underreserved banks, branch and facility distances, regulatory leniency,
*** office distance, top lending, abnormal emissions. None of these blocks
*** writes a file that 3_Sample.do or the active part of 4_Tests.do reads.
*** Nothing was deleted and no line above this marker was changed.
********************************************************************************
exit
*** STAGE1-OFF: deactivated code starts below






********************************************************************************
*** Calculate additional cross-sectional variables
********************************************************************************






********************************************************************************
*** Banks per capita
********************************************************************************

use `sbl_orig', clear
g total_loans_n_ml = n_sbl_250_100k+n_sbl_1m_250k

keep if total_loans_n_ml>0 & total_loans_n_ml !=.

g ind_bank_sbl_active = 1
destring rssdid, replace force

merge m:1 county_fips year using "1_Input Files/County Controls/county_population_controls.dta" , keepusing(population)
drop if _merge ==2
drop _merge

bys county_fips year: egen county_n_banks = sum(ind_bank_sbl_active)

keep county_fips year county_n_banks population
duplicates drop

xtset county_fips year
g county_banks_per1kcap = (county_n_banks/l.population)*1000

save "1_Input Files/Banking Environment/banks_percap.dta", replace
********************************************************************************


********************************************************************************
*** County-level GDP
********************************************************************************

import delimited "0_Raw Data/County Controls/GDP/CAGDP1__ALL_AREAS_2017_2022.csv", clear
g county_fips = substr(geofips, 3, 5)
destring county_fips, replace force
keep if linecode ==1
destring v9, g(gdp_2017) force
destring v10, g(gdp_2018) force
destring v11, g(gdp_2019) force
destring v12, g(gdp_2020) force
destring v13, g(gdp_2021) force
destring v14, g(gdp_2022) force

g mean_17_22_ctygdp = (gdp_2017+gdp_2018+gdp_2019+gdp_2020+gdp_2021+gdp_2022)/6
keep county_fips mean_17_22_ctygdp
save "1_Input Files/County Controls/county_level_gdp.dta", replace
********************************************************************************


********************************************************************************
*** County size (sq miles)
*** https://www.census.gov/library/publications/2011/compendia/usa-counties-2011.html#LND
********************************************************************************

import excel "0_Raw Data/County Controls/LND01.xls", sheet("Sheet1") firstrow clear
* keep 2000 value for county size
sort LND110200D
count if  LND110200D==0
* Impute value from 2010 census if size = 0 in 2000
replace LND110200D = LND110210D if  LND110200D==0
count if  LND110200D==0
* Impute value from 1990 census if size still = 0
replace LND110200D = LND110190D if LND110200D==0
count if  LND110200D==0

keep STCOU LND110200D
rename STCOU county_fips
destring county_fips, replace
sort county_fips

save "1_Input Files/County Controls/county_size_sqm.dta", replace
********************************************************************************


********************************************************************************
*** County-level Small Business Establishments (SBEs)
********************************************************************************

import delimited "0_Raw Data/County Controls/bds2021_st_cty_fzc.csv", clear stringcols(_all)
destring year, replace
keep if year>1998
g county_fips = st+cty
destring county_fips, replace
g size_group = substr(fsize, 1,1)
replace size_group = "_small" if size_group =="a"
replace size_group = "_medium" if size_group =="b"
replace size_group = "_large" if size_group =="c"

keep county_fips year size_group estabs firmdeath_estabs

destring estabs firmdeath_estabs, replace force

egen id = group(county_fips year)

reshape wide firmdeath_estabs estabs, i(id) j(size_group) string
drop id

g total_estabs = estabs_small + estabs_medium + estabs_large
keep total_estabs estabs_small estabs_medium county_fips year

save "1_Input Files/County Controls/county_level_sbes.dta", replace
********************************************************************************


********************************************************************************
*** Underreseved banks
********************************************************************************

import delimited "0_Raw Data/Call Reports/riad_09112024.csv", clear
rename riad3123 lla
rename rssd9999 date
g year = substr(date, 1,4)
g month = substr(date, 6, 2)
destring year, replace
destring month, replace
keep if month ==12
keep if lla !=.
rename rssd9001 rssdid

keep rssdid year lla
duplicates drop
duplicates report rssdid year
bys rssdid year: egen count = count(rssdid)
sort count rssdid year

bys rssdid year: egen max_lla = max(lla)
g to_drop = 1 if count >1 & lla !=max_lla
drop if to_drop==1
keep rssdid year lla

save "1_Input Files/Banking Environment/llas.dta", replace
********************************************************************************


import delimited "1_Input Files/SOD/SOD_NAS.csv", clear
keep year cert rssdid brnum stcntybr specgrp depsumbr charter
rename stcntybr county_fips
save "1_Input Files/SOD/SOD_NAS.dta", replace

use "1_Input Files/Call Rep/bank_level_controls.dta", clear
merge 1:1 rssdid year using "1_Input Files/Banking Environment/llas.dta"
drop if _merge==2
drop _merge

g lla2npl = lla/npl
drop if  missing(lla2npl) | missing(contr_tier1)
winsor2 lla2npl, replace

*** Keep only variables needed for the splits
keep rssdid year specgrp lla2npl contr_tier1

*** Implement splits using different cutoffs (25% for main tests)
*** Split based on LLA reserve
* Split within bank type
egen median_lla2npl = median(lla2npl)
bys specgrp: egen lla2npl_p25 = pctile(lla2npl), p(25)
bys specgrp: egen lla2npl_p20 = pctile(lla2npl), p(20)
bys specgrp: egen lla2npl_p30 = pctile(lla2npl), p(30)

g split_low_reserve = 1 if lla2npl<lla2npl_p25
replace split_low_reserve = 0 if lla2npl>=lla2npl_p25

g split_low_reserve_20 = 1 if lla2npl<lla2npl_p20
replace split_low_reserve_20 = 0 if lla2npl>=lla2npl_p20

g split_low_reserve_30 = 1 if lla2npl<lla2npl_p30
replace split_low_reserve_30 = 0 if lla2npl>=lla2npl_p30

*** Split based on Tier1 Capital,
* Split within bank type
egen median_tier1 = median(contr_tier1)
bys specgrp: egen tier1_p25 = pctile(contr_tier1), p(25)
bys specgrp: egen tier1_p20 = pctile(contr_tier1), p(20)
bys specgrp: egen tier1_p30 = pctile(contr_tier1), p(30)

g split_low_t1 = 1 if contr_tier1<tier1_p25
replace split_low_t1 = 0 if contr_tier1>=tier1_p25

g split_low_t1_20 = 1 if contr_tier1<tier1_p20
replace split_low_t1_20 = 0 if contr_tier1>=tier1_p20

g split_low_t1_30 = 1 if contr_tier1<tier1_p30
replace split_low_t1_30 = 0 if contr_tier1>=tier1_p30

save "1_Input Files/Banking Environment/stock_measure_formerge.dta", replace
****************************************************************************

clear
use `sbl_orig', clear
g total_loans_n_ml = n_sbl_250_100k+n_sbl_1m_250k
g total_loans_n  = n_sbl_250_100k+n_sbl_1m_250k+n_sbl_l100k

keep if total_loans_n_ml>0 & total_loans_n_ml !=.
g total_loan_amt  = amt_sbl_250_100k+amt_sbl_1m_250k + amt_sbl_l100k
drop if total_loan_amt<0
bys county_fips year: egen county_total_lending = sum(total_loan_amt)
g lending_weight = total_loan_amt/county_total_lending

****************************************************************************
use "1_Input Files/SBL Data/bank_county_lendw_map.dta", clear
keep rssdid year county_fips l_lending_weight
destring rssdid, replace force

merge m:1  rssdid year using "1_Input Files/Call Rep/bank_level_controls.dta", keepusing(contr_tier1 contr_npl )
drop if _merge==2
drop _merge

merge m:1 rssdid year using "1_Input Files/Banking Environment/stock_measure_formerge.dta", keepusing(lla2npl split_low_reserve split_low_reserve_20 split_low_reserve_30 split_low_t1 split_low_t1_20 split_low_t1_30 )
drop if _merge==2
drop _merge

foreach var in l_lending_weight split_low_reserve split_low_reserve_20 split_low_reserve_30 split_low_t1 split_low_t1_20 split_low_t1_30  {
	replace `var' = 0 if missing(`var')
}

g lendw_lla2npl = l_lending_weight*lla2npl
g lendw_underres = l_lending_weight*split_low_reserve
g lendw_underres_20 = l_lending_weight*split_low_reserve_20
g lendw_underres_30 = l_lending_weight*split_low_reserve_30
g lendw_low_t1 = l_lending_weight*split_low_t1
g lendw_low_t1_20 = l_lending_weight*split_low_t1_20
g lendw_low_t1_30 = l_lending_weight*split_low_t1_30
g lendw_npl = l_lending_weight*contr_npl
g lendw_tier1 = l_lending_weight*contr_tier1

bys county_fips year: egen lendw_lla2npl_t = sum(lendw_lla2npl)
bys county_fips year: egen lendw_underres_t = sum(lendw_underres)
bys county_fips year: egen lendw_underres_20_t = sum(lendw_underres_20)
bys county_fips year: egen lendw_underres_30_t = sum(lendw_underres_30)
bys county_fips year: egen lendw_low_t1_t = sum(lendw_low_t1)
bys county_fips year: egen lendw_low_t1_20_t = sum(lendw_low_t1_20)
bys county_fips year: egen lendw_low_t1_30_t = sum(lendw_low_t1_30)

bys county_fips year: egen lendw_npl_t = sum(lendw_npl)
bys county_fips year: egen lendw_tier1_t = sum(lendw_tier1)

keep county_fips year lendw_lla2npl_t lendw_underres_t lendw_underres_20_t lendw_underres_30_t lendw_npl_t lendw_tier1_t lendw_low_t1_t lendw_low_t1_20_t lendw_low_t1_30_t
duplicates drop

rename lendw_lla2npl_t lendw_lla2npl
rename lendw_underres_t lendw_underres
rename lendw_underres_20_t lendw_underres_20
rename lendw_underres_30_t lendw_underres_30
rename lendw_low_t1_t lendw_low_t1
rename lendw_low_t1_20_t lendw_low_t1_20
rename lendw_low_t1_30_t lendw_low_t1_30
rename lendw_npl_t lendw_npl
rename lendw_tier1_t lendw_tier1

save "1_Input Files/Banking Environment/underreserved.dta", replace



********************************************************************************
*** Distance
********************************************************************************

use "1_Input Files/SOD/SOD_NAS.dta", clear

*** Add indicator for Banks active in SBL
merge m:1 rssdid year county_fips using "1_Input Files/SBL Data/banks_active_in_counties.dta", keepusing(ind_bank_sbl_active)
replace ind_bank_sbl_active = 0 if missing(ind_bank_sbl_active)
keep if _merge == 3
drop _merge
keep if ind_bank_sbl_active == 1

save "1_Input Files/SBL Data/branches_active_in_counties_all.dta", replace
*******************************************************************************

*** Branch Location File
import delimited "1_Input Files/SOD/all_years.csv", clear
keep if specgrp == "00004" | specgrp == "4"
drop if sims_lat == "NA" | sims_lon == "NA"
drop if year < 2000
destring sims_lat, replace
destring sims_lon, replace
drop specgrp

*** Restrict to banks active in SBL
merge 1:m brnum rssdid year using "1_Input Files/SBL Data/branches_active_in_counties_all.dta"
keep if _merge == 3
drop _merge

keep if depsumbr > 0

save "1_Input Files/Distance/geo_branch.dta", replace
*******************************************************************************

use "1_Input Files/Distance/geo_branch.dta", clear
keep brnum rssdid year county_fips sims_lon sims_lat
rename county_fips county_fips_branch
duplicates drop
save "1_Input Files/Distance/branch_loc.dta", replace
*******************************************************************************


*** Static Facility Location File
clear
forvalues i = 2000/2022 {
    import delimited "0_Raw Data/TRI/`i'_us.csv", clear
    rename trifd tri_id
    keep tri_id zip latitude longitude
    tostring zip, replace
    gen length = strlen(zip)
    gen zip5 = substr(zip, 1, 5) if length >= 5
    replace zip5 = substr(zip, 1, 4) if length == 4
    drop zip
    rename zip5 zip
    destring zip, replace
    keep if zip != .
    duplicates drop
    keep if latitude != . & longitude != .
    merge 1:1 tri_id using "1_Input Files/TRI/TRI_facility_ids.dta"
    keep if _merge == 3
    drop _merge
    save "1_Input Files/Distance/facilities/data_`i'.dta", replace
}

use "1_Input Files/Distance/facilities/data_2000.dta", clear
forval i = 2001/2022 {
    append using "1_Input Files/Distance/facilities/data_`i'.dta"
}

duplicates drop
keep tri_id latitude longitude zip
save "1_Input Files/Distance/facility_loc.dta", replace
*******************************************************************************

*** Annual Facility Location File
forvalues i = 2000/2022 {
    import delimited "0_Raw Data/TRI/`i'_us.csv", clear
    rename trifd tri_id
    keep tri_id year zip latitude longitude
    tostring zip, replace
    gen length = strlen(zip)
    gen zip5 = substr(zip, 1, 5) if length >= 5
    replace zip5 = substr(zip, 1, 4) if length == 4
    replace zip5 = substr(zip, 1, 2) if length == 3
    drop zip
    rename zip5 zip
    destring zip, replace
    keep if zip != .
    duplicates drop
    keep if latitude != . & longitude != .
    merge 1:1 tri_id using "1_Input Files/TRI/TRI_facility_ids.dta"
    keep if _merge == 3
    drop _merge
    save "1_Input Files/Distance/facilities/ann_data_`i'.dta", replace
}

use "1_Input Files/Distance/facilities/ann_data_2000.dta", clear
forval i = 2001/2022 {
    append using "1_Input Files/Distance/facilities/ann_data_`i'.dta"
}

duplicates drop
keep tri_id year latitude longitude zip
duplicates drop
save "1_Input Files/Distance/facility_loc_ann.dta", replace
*******************************************************************************


*** Static Branch Location File
use "1_Input Files/Distance/geo_branch.dta", clear
keep rssdid sims_lon sims_lat
duplicates drop
sort rssdid sims_lon sims_lat
gen branch_id = _n
save "1_Input Files/Distance/branch_loc_noyear.dta", replace
*******************************************************************************


*** Prepare start and end dates for facilities and branches
use "1_Input Files/Distance/branch_loc.dta", clear
merge m:1 rssdid sims_lat sims_lon using "1_Input Files/Distance/branch_loc_noyear.dta", keepusing(branch_id)
bys branch_id: egen start_year = min(year)
bys branch_id: egen end_year = max(year)
keep branch_id start_year end_year
duplicates drop
save "1_Input Files/Distance/branch_loc_start_end.dta", replace

use "1_Input Files/Distance/facility_loc_ann.dta", clear
bys tri_id: egen start_year = min(year)
bys tri_id: egen end_year = max(year)
keep tri_id zip start_year end_year
duplicates drop

bys tri_id: gen obs = _N
bys tri_id: egen max_zip = max(zip) if obs == 2
gen to_drop = 1 if zip != max_zip & obs == 2
drop if to_drop == 1
keep tri_id zip start_year end_year
save "1_Input Files/Distance/fac_loc_start_end.dta", replace

shp2dta using "0_Raw Data/Geo Shapefiles/cb_2016_us_county_500k/cb_2016_us_county_500k.shp", ///
    data("1_Input Files/Distance/cb_data.dta") coor("1_Input Files/Distance/cb_coor.dta") genid(cid) gencentroids(cent) replace

set more off
set rmsg on


*** Helper files to cross
use "1_Input Files/Distance/branch_loc_start_end.dta", clear
merge 1:1 branch_id using "1_Input Files/Distance/branch_loc_noyear.dta", keepusing(rssdid)
keep if _merge == 3
drop _merge
keep branch_id rssdid start_year end_year
compress
save "1_Input Files/Distance/branch_helper.dta", replace

***Facility county-year is invariant to branches, so compute geoinpoly only once
use "1_Input Files/Distance/facility_loc_ann.dta", clear
keep tri_id year latitude longitude
duplicates drop

geoinpoly latitude longitude using "1_Input Files/Distance/cb_coor.dta"
drop if missing(_ID)
rename _ID cid

merge m:1 cid using "1_Input Files/Distance/cb_data.dta", keepusing(STATEFP COUNTYFP)
keep if _merge == 3
drop _merge cid latitude longitude

gen county_fips = STATEFP + COUNTYFP
destring county_fips, replace
drop STATEFP COUNTYFP

keep tri_id year county_fips
duplicates drop
compress
save "1_Input Files/Distance/facility_county_year.dta", replace

*******************************************************************************
*** Cross locations and apply 20-mile threshold
*** Apply bounding-box prefilter
*******************************************************************************

clear
forval i = 1/213 {
    tempfile result

    clear
    set obs 0
    gen int facility_order = .
    gen double branch_id = .
    gen str15 tri_id = ""
    save `result', replace

    local i2_N = 46804
    local i2 = min(220 * `i', `i2_N')
    local i1 = `i2' - 219

    forval j = `i1'/`i2' {
        use "1_Input Files/Distance/facility_loc.dta" in `j', clear
        local tri = tri_id[1]
        local lat = latitude[1]
        local lon = longitude[1]

        *** 20 miles is safely inside this lat/lon box. Final inclusion still uses geodist <= 20.
        local lat_delta = 20 / 69 + 0.01
        local coslat = abs(cos(`lat' * _pi / 180))
        local lon_delta = cond(`coslat' < 0.01, 180, 20 / (69 * `coslat') + 0.01)

        use "1_Input Files/Distance/branch_loc_noyear.dta", clear
        keep if inrange(sims_lat, `lat' - `lat_delta', `lat' + `lat_delta')
        keep if inrange(sims_lon, `lon' - `lon_delta', `lon' + `lon_delta')

        gen latitude = `lat'
        gen longitude = `lon'
        gen str15 tri_id = "`tri'"
        gen int facility_order = `j'

        geodist sims_lat sims_lon latitude longitude, g(distance) miles
        keep if distance <= 20
        keep facility_order branch_id tri_id

        append using `result'
        save `result', replace
    }

    use `result', clear
    sort facility_order branch_id
    keep branch_id tri_id
    duplicates drop
    compress
    save "1_Input Files/Distance/temp_dist/dataset_fac_`i'.dta", replace

    display as text "DISTANCE_CHUNK_DONE = `i'"
}

use "1_Input Files/Distance/temp_dist/dataset_fac_1.dta", clear
forval i = 2/213 {
    append using "1_Input Files/Distance/temp_dist/dataset_fac_`i'.dta"
}

gen link_20m = 1
duplicates drop
compress
save "1_Input Files/Distance/temp_dist/facility_branch_links_20m.dta", replace
*******************************************************************************


*** Aggregate links to facility and county-year lending exposure
forval i = 1/38 {
    local i2_N = 37514705
    local i2 = min(1000000 * `i', `i2_N')
    local i1 = `i2' - 999999

    use "1_Input Files/Distance/temp_dist/facility_branch_links_20m.dta" in `i1'/`i2', clear
    gen long link_row = _n

    merge m:1 tri_id using "1_Input Files/Distance/fac_loc_start_end.dta", keepusing(zip start_year end_year)
    keep if _merge == 3
    drop _merge
    rename start_year fac_start_year
    rename end_year fac_end_year

    merge m:1 branch_id using "1_Input Files/Distance/branch_helper.dta", keepusing(rssdid start_year end_year)
    keep if _merge == 3
    drop _merge
    rename start_year branch_start_year
    rename end_year branch_end_year

    egen start_year = rowmax(fac_start_year branch_start_year)
    egen end_year = rowmin(fac_end_year branch_end_year)
    replace start_year = max(start_year, 2000)
    replace end_year = min(end_year, 2022)
    drop if start_year > end_year

    if _N == 0 {
        clear
        set obs 0
        gen str15 tri_id = ""
        gen year = .
        gen county_fips = .
        gen amt_20m_unique_banks = .
        save "1_Input Files/Distance/final_count/count_`i'.dta", replace
        display as text "COUNT_CHUNK_DONE = `i'"
        continue
    }

    gen years_to_expand = end_year - start_year + 1
    expand years_to_expand
    bys link_row: gen year = start_year + _n - 1

    merge m:1 tri_id year using "1_Input Files/Distance/facility_county_year.dta", keepusing(county_fips)
    keep if _merge == 3
    drop _merge

    merge m:1 rssdid year county_fips using "1_Input Files/SBL Data/banks_active_in_counties.dta", keepusing(total_loan_amt)
    keep if _merge == 3
    drop _merge

    keep if total_loan_amt > 0

    bys tri_id year rssdid: gen counter = _n
    gen helper_counter_amt = total_loan_amt if counter == 1
    replace helper_counter_amt = 0 if missing(helper_counter_amt)
    bys tri_id year: egen amt_20m_unique_banks = sum(helper_counter_amt)

    keep tri_id year county_fips amt_20m_unique_banks
    duplicates drop
    compress
    save "1_Input Files/Distance/final_count/count_`i'.dta", replace

    display as text "COUNT_CHUNK_DONE = `i'"
}

use "1_Input Files/Distance/final_count/count_1.dta", clear
forval i = 2/38 {
    append using "1_Input Files/Distance/final_count/count_`i'.dta"
}

duplicates drop
bys tri_id year: egen total_lending_20_uniqB = sum(amt_20m_unique_banks)

keep tri_id year county_fips total_lending_20_uniqB
duplicates drop
compress
save "1_Input Files/Distance/facility_summary_links_20m.dta", replace

use "1_Input Files/Distance/facility_summary_links_20m.dta", clear
bys county_fips year: egen sum_total_lending = sum(total_lending_20_uniqB)

keep county_fips year sum_total_lending
duplicates drop
compress
save "1_Input Files/Banking Environment/county_summary_links_20m.dta", replace
********************************************************************************



********************************************************************************
*** Regulator Leniency
********************************************************************************



********************************************************************************
*** CAMELS Ratings Leniency Index (following Agarwal et al. 2014)
********************************************************************************

*** Import 
import excel "0_Raw Data/Regulators/alst_cross_states.xlsx", firstrow sheet("import") clear
save "1_Input Files/Regulators/CAMELS Ratings/leniency_index.dta", replace
********************************************************************************

*** Regulatory characteristics
clear
import delimited "1_Input Files/SOD/SOD_NAS.csv"
keep year cert rssdid bkmo stalpbr brnum charter
keep if bkmo==1
drop if rssdid==0
duplicates report year rssdid
* no duplicates
rename stalpbr state_code
merge m:1 state_code using "0_Raw Data/State FIPS/State_fips.dta"
drop if _merge==2
drop _merge

g state_chartered = 1 if charter =="STATE"
replace state_chartered = 0 if charter =="FED"
save "1_Input Files/Regulators/CAMELS Ratings/bank_hq.dta", replace
********************************************************************************

use "1_Input Files/SBL Data/bank_county_lendw_map.dta", clear
drop if missing(rssdid)
keep rssdid county_fips year len

merge m:1 rssdid year using "1_Input Files/Regulators/CAMELS Ratings/bank_hq.dta", keepusing(state_code state_fips state_chartered)
drop if _merge ==2
drop _merge

bys county_fips rssdid (year): replace state_chartered = state_chartered[_n+1] if missing(state_chartered)
drop if missing(state_chartered)

rename state_code bank_hq_state
rename state_fips bank_hq_state_fips

tostring county_fips, g(state_temp)
g count_digits = strlen(state_temp)
g state_fips = substr(state_temp, 1,1) if count_digits==4
replace state_fips = substr(state_temp,1,2) if count_digits==5
destring state_fips, replace

count if state_fips != bank_hq_state_fips & state_chartered==1
*** still in relevant share of our bank-county-year obs state-chartered banks lend out of state

rename state_fips lending_state_fips
g state_fips =  bank_hq_state_fips
merge m:1 state_fips using "1_Input Files/Regulators/CAMELS Ratings/leniency_index.dta", keepusing(state_leniency)
drop if _merge==2
drop _merge count_digits state_temp state_fips

g regulatory_leniency = state_leniency
replace regulatory_leniency = 0 if state_chartered==0
drop if missing(regulatory_leniency)

g ind_lenient = 0 if regulatory_leniency<=0
replace ind_lenient = 1 if regulatory_leniency>0
* Index is based on the coefficient on a state dummy in a regression on the CAMELS Rating
* Captures the federalâ€“state spread (->degree to which state regulators are more lenient than federal regulators)
* Almost all >0, hence federal regulators systematically assign higher CAMELS (i.e., assess banks to be weaker) across states
* In this design, federal is the benchmark (=0); more lenient regulators are assigned higher values, less lenient regulators lower values

g weighted_leniency_ind= ind_lenient*lending_weight
bys county_fips year: egen aggregated_lend_lenient = sum(weighted_leniency_ind)
keep county_fips year aggregated_lend_lenient
duplicates drop
save "1_Input Files/Regulators/regulatory_leniency_splits.dta", replace
********************************************************************************


********************************************************************************
*** Office Distance Measure (following Gopalan et al 2021)
********************************************************************************

import excel "0_Raw Data/Regulators/regulator_map.xlsx", firstrow clear
rename id_fdic cert
rename id_rssd rssdid

duplicates drop

save  "1_Input Files/Regulators/Office Distance/regulator_map.dta", replace

use "1_Input Files/Distance/geo_branch.dta", clear

bys rssdid year: egen min_brnum = min(brnum)
keep if min_brnum<2
keep if brnum == min_brnum

keep rssdid year sims_lon sims_lat
duplicates drop

sort rssdid year sims_lon sims_lat
save "1_Input Files/Regulators/Office Distance/hq_loc_annual.dta", replace
********************************************************************************

*** OCC
import excel "0_Raw Data/Regulators/FDIC and FED Offices 2000 to 2024.xlsx", sheet("OCC") firstrow clear
drop O fdic_occ_rms_only  occ_field_other_detail
rename id_occ id_cert
drop if occ_region == "Large Bank Examiners"

keep occ_field_office_name Year occ_field_lat occ_field_long
duplicates drop

sort occ_field_office_name Year occ_field_lat occ_field_long
rename Year year

save  "1_Input Files/Regulators/Office Distance/office_loc_annual.dta", replace

forvalues i = 2000(1)2021{
	use "1_Input Files/Regulators/Office Distance/office_loc_annual.dta", clear
	keep if year == `i'
	save "1_Input Files/Regulators/Office Distance/temp/office_loc_`i'", replace
	clear

	use "1_Input Files/Regulators/Office Distance/hq_loc_annual.dta" , clear
	keep if year == `i'
	cross using "1_Input Files/Regulators/Office Distance/temp/office_loc_`i'"

	geodist sims_lat sims_lon occ_field_lat occ_field_long, g(distance) miles

	bys rssdid: egen min_dist = min(distance)
	g delta = round(distance-min_dist, 6)
	keep if delta==0
	duplicates drop
	keep rssdid year min_dist
	duplicates drop

	save "1_Input Files/Regulators/Office Distance/temp/dataset_occ_`i'.dta", replace
}

import excel "0_Raw Data/Regulators/regulator_map.xlsx", firstrow clear
keep if prim =="OCC"
keep id_rssd id_fdic_cert nm
rename id_fdic_cert id_cert
save "1_Input Files/Regulators/Office Distance/occ_banks.dta", replace

import excel "0_Raw Data/Regulators/FDIC and FED Offices 2000 to 2024.xlsx", sheet("OCC") firstrow clear
drop O fdic_occ_rms_only  occ_field_other_detail
rename id_occ id_cert

destring id_rssd, replace force
destring id_cert, replace force

merge m:1 id_rssd using "1_Input Files/Regulators/Office Distance/occ_banks.dta", keepusing(nm_lgl)
g dist_office = 0 if _merge==3
drop if _merge ==2
drop _merge nm_lgl

merge m:1 id_cert using "1_Input Files/Regulators/Office Distance/occ_banks.dta", keepusing(nm_lgl)
drop if _merge ==2
replace dist_office = 0 if _merge==3
drop _merge nm_lgl

keep id_rssd id_cert Year MatchingName dist_office
keep if dist_office==0

rename id_rssd rssdid
rename Year year
rename dist_office min_dist
keep rssdid year min_dist
save "1_Input Files/Regulators/Office Distance/occ_large_banks.dta", replace

use "1_Input Files/Regulators/Office Distance/temp/dataset_occ_2000.dta", clear
forvalues i = 2001(1)2021{
append using "1_Input Files/Regulators/Office Distance/temp/dataset_occ_`i'.dta"
}
append using "1_Input Files/Regulators/Office Distance/occ_large_banks.dta"


merge m:1 rssdid using "1_Input Files/Regulators/Office Distance/regulator_map.dta", keepusing(prim)
keep if _merge==3
drop _merge
keep if prim =="OCC"
save "1_Input Files/Regulators/Office Distance/occ_banks_all.dta", replace
********************************************************************************

*** FED
import excel "0_Raw Data/Regulators/FED Offices 2000 to 2024.xlsx", sheet("FED") firstrow clear
keep year fed_distr_n fed_reg fed_office_lat fed_office_long

duplicates drop

sort fed_distr_n fed_reg year fed_office_lat fed_office_long

save  "1_Input Files/Regulators/Office Distance/office_loc_annual_fed.dta", replace

use "1_Input Files/Distance/geo_branch.dta", clear

bys rssdid year: egen min_brnum = min(brnum)
keep if min_brnum<2
keep if brnum == min_brnum

keep rssdid year sims_lon sims_lat
duplicates drop

sort rssdid year sims_lon sims_lat

merge m:1 rssdid using "1_Input Files/Regulators/Office Distance/regulator_map.dta", keepusing(prim dist_frs)
keep if _merge==3
drop _merge
keep if prim =="FRS"

save  "1_Input Files/Regulators/Office Distance/hq_loc_annual_fed.dta", replace

forvalues i = 2000(1)2021{
	use "1_Input Files/Regulators/Office Distance/office_loc_annual_fed.dta", clear
	keep if year == `i'
	save "1_Input Files/Regulators/Office Distance/temp/office_loc_`i'", replace
	clear

	use "1_Input Files/Regulators/Office Distance/hq_loc_annual_fed.dta" , clear
	keep if year == `i'
	cross using "1_Input Files/Regulators/Office Distance/temp/office_loc_`i'"
	keep if dist_frs == fed_distr_n

	geodist sims_lat sims_lon fed_office_lat fed_office_long, g(distance) miles

	bys rssdid: egen min_dist = min(distance)
	g delta = round(distance-min_dist, 6)
	keep if delta==0
	duplicates drop
	keep rssdid year min_dist
	duplicates drop
	save "1_Input Files/Regulators/Office Distance/temp/dataset_fed_`i'.dta", replace
}

use "1_Input Files/Regulators/Office Distance/temp/dataset_fed_2000.dta", clear
forvalues i = 2001(1)2021{
append using "1_Input Files/Regulators/Office Distance/temp/dataset_fed_`i'.dta"
}

save "1_Input Files/Regulators/Office Distance/fed_banks_all.dta", replace
********************************************************************************

*** FDIC
import excel "0_Raw Data/Regulators/FDIC and FED Offices 2000 to 2024.xlsx", sheet("FDIC_Field") firstrow clear
keep year fdic_field_office_name fdic_field_lat fdic_field_long

duplicates drop
sort year fdic_field_office_name fdic_field_lat fdic_field_long
save  "1_Input Files/Regulators/Office Distance/office_loc_annual_fdic.dta", replace


use "1_Input Files/Distance/geo_branch.dta", clear

bys rssdid year: egen min_brnum = min(brnum)
keep if min_brnum<2
keep if brnum == min_brnum

keep rssdid year sims_lon sims_lat
duplicates drop

sort rssdid year sims_lon sims_lat

merge m:1 rssdid using "1_Input Files/Regulators/Office Distance/regulator_map.dta", keepusing(prim)
keep if _merge==3
drop _merge
keep if prim =="FDIC"

save  "1_Input Files/Regulators/Office Distance/hq_loc_annual_fdic.dta", replace

forvalues i = 2000(1)2021{
	use "1_Input Files/Regulators/Office Distance/office_loc_annual_fdic.dta", clear
	keep if year == `i'
	save "1_Input Files/Regulators/Office Distance/temp/office_loc_`i'", replace
	clear

	use "1_Input Files/Regulators/Office Distance/hq_loc_annual_fdic.dta" , clear
	keep if year == `i'
	cross using "1_Input Files/Regulators/Office Distance/temp/office_loc_`i'"

	geodist sims_lat sims_lon fdic_field_lat fdic_field_long, g(distance) miles

	bys rssdid: egen min_dist = min(distance)
	g delta = round(distance-min_dist, 6)
	keep if delta==0
	duplicates drop

	keep rssdid year min_dist
	duplicates drop

	save "1_Input Files/Regulators/Office Distance/temp/dataset_fdic_`i'.dta", replace
}

use "1_Input Files/Regulators/Office Distance/temp/dataset_fdic_2000.dta", clear
forvalues i = 2001(1)2021{
append using "1_Input Files/Regulators/Office Distance/temp/dataset_fdic_`i'.dta"
}

save "1_Input Files/Regulators/Office Distance/fdic_banks_all.dta", replace
********************************************************************************

*** Unite Datasets
use "1_Input Files/Regulators/Office Distance/fdic_banks_all.dta", clear
append using "1_Input Files/Regulators/Office Distance/fed_banks_all"
append using "1_Input Files/Regulators/Office Distance/occ_banks_all"

bys rssdid year: egen min_dist_2 = min(min_dist)
keep if min_dist ==min_dist_2

keep year rssdid min_dist_2
duplicates drop
rename min_dist_2 min_dist
merge m:1 rssdid using "1_Input Files/Regulators/Office Distance/regulator_map.dta", keepusing(prim)
keep if _merge==3
drop _merge
bys prim year: egen median_dist = median(min_dist)

g split_strict = 1 if min_dist< median_dist
replace split_strict = 0 if missing(split_strict)

save "1_Input Files/Regulators/Office Distance/ex_ante_leniency_distance_all.dta", replace
********************************************************************************


********************************************************************************
***Aggregate to the county level
********************************************************************************
use "1_Input Files/SBL Data/bank_county_lendw_map.dta", clear
drop if missing(rssdid)
keep rssdid county_fips year len

merge m:1 rssdid year using "1_Input Files/Regulators/Office Distance/ex_ante_leniency_distance_all.dta" , keepusing(split_strict)
keep if _merge==3
drop _merge
replace split_strict = 0 if missing(split_strict)

g weighted_leniency= split_strict*lending_weight

bys county_fips year: egen aggregated_distance = sum(weighted_leniency)
keep county_fips year aggregated_distance

duplicates drop

*** Diagnostic removed: sum aggregated_distance, d
save "1_Input Files/Regulators/ex_ante_distance_splits.dta",  replace


********************************************************************************
*** Toplending in District Measure (following Hirtle et al. 2020)
********************************************************************************

*** Import data on bank holding company assets
import delimited "0_Raw Data/Regulators/20250703_BHC_assets.csv", clear
rename rssd9001 rssdid
g year = substr(rssd9999, 1,4)
g month = substr(rssd9999,6,2)
destring year month, replace
keep if month==12
sort rssdid year
rename bhck2170 total_assets
keep if total_assets !=.
rename rssd9017 legal_name
order rssdid legal_name year total_assets

keep rssdid legal_name year total_assets
duplicates drop rssdid year total_assets, force
bys rssdid year: egen max_assets = max(total_assets)
bys  rssdid year: g obs = _N
g to_drop = 1 if obs>1 & total_assets<max_assets
drop if to_drop==1
drop obs max_assets to_drop
save "1_Input Files/Regulators/Top Lending/BHC_assets.dta", replace
********************************************************************************

*** Import data on regulatory districts
import delimited "0_Raw Data/Regulators/20250703_BHC_distr.csv", clear
rename rssd9001 rssdid
g year = substr(rssd9999, 1,4)
g month = substr(rssd9999,6,2)
destring year month, replace
keep if month==12
sort rssdid year
rename rssd9032 frs_distr
keep if frs_distr !=.
order rssdid year frs_distr

keep rssdid year frs_distr
duplicates drop

save "1_Input Files/Regulators/Top Lending/BHC_frs_distr.dta", replace
********************************************************************************

*** Unite datasets to rank BHCs in districts by size
use "1_Input Files/Regulators/Top Lending/BHC_assets.dta", clear
merge 1:1 rssdid year using "1_Input Files/Regulators/Top Lending/BHC_frs_distr.dta", keepusing(frs_distr)
keep if _merge ==3
drop _merge

*** Rank
gsort year +frs_distr -total_assets
by year frs_distr: gen rank_assets = _n

g cutoff = total_assets if rank_assets==5
g lower_bound = 0.75*cutoff

bys frs_distr year (lower_bound): replace lower_bound = lower_bound[1] if missing(lower_bound)
g top_bank = 1 if rank_assets<=5
replace top_bank = 1 if missing(top_bank) & total_assets>=lower_bound
replace top_bank = 0 if missing(top_bank)

keep rssdid year top_bank
duplicates drop
keep if top_bank ==1

save "1_Input Files/Regulators/Top Lending/top_bhcs_frs.dta", replace
********************************************************************************

*** Import data on relationships between banks and BHCs
import delimited "0_Raw Data/Regulators/20250704_Relationships.csv", clear
qui duplicates drop

rename id_rssd_offspring sub_id
rename id_rssd_parent entity
rename date_start d_dt_start
rename date_end d_dt_end

sort sub_id entity d_dt_start d_dt_end
order entity sub_id d_dt_start d_dt_end pct_equity

g end_year = substr(d_dt_end, 1, 4)
destring end_year, replace
keep if end_year>1999
g start_year  = substr(d_dt_start, 1, 4)
destring start_year, replace
keep if start_year<2023
replace end_year = 2022 if end_year==9999
replace start_year = 2000 if start_year<2000
expand (end_year-start_year)+1
sort sub_id entity d_dt_start d_dt_end
bys sub_id entity start_year end_year: g helper = _n
g year = start_year if helper==1
replace year = start_year + helper -1 if missing(year)
drop if year>end_year
drop if year<start_year

keep entity sub_id year pct_equity
sort entity sub_id year pct_equity

sort  sub_id year entity pct_equity

save "1_Input Files/Regulators/Top Lending/relationships_map_bhc.dta", replace

use "1_Input Files/Regulators/Top Lending/relationships_map_bhc.dta", clear

rename entity rssdid
merge m:1 rssdid year using "1_Input Files/Regulators/Top Lending/top_bhcs_frs.dta", keepusing(top_bank)
keep if _merge ==3
drop _merge

keep sub_id year top_bank
duplicates drop
rename sub_id entity
g level = 1
save "1_Input Files/Regulators/Top Lending/sub mapping/subsidiaries_level_1.dta", replace
********************************************************************************

*** Execute for lower level subsidiaries
forvalues i = 1/200{
	use "1_Input Files/Regulators/Top Lending/relationships_map_bhc.dta", clear
	merge m:1 entity year using "1_Input Files/Regulators/Top Lending/sub mapping/subsidiaries_level_`i'.dta"
	keep if _merge==3
	drop _merge
	keep sub_id year top_bank
	rename sub_id entity
	duplicates drop
	local j = `i'+1
	di `j'
	g level = `j'
	save "1_Input Files/Regulators/Top Lending/sub mapping/subsidiaries_level_`j'.dta", replace

}

use  "1_Input Files/Regulators/Top Lending/sub mapping/subsidiaries_level_1.dta", clear
forvalues i = 2/201{
	append using  "1_Input Files/Regulators/Top Lending/sub mapping/subsidiaries_level_`i'.dta"
}
sort entity year top_bank level
bys entity year top_bank: egen min_level = min(level)
bys entity year: g obs = _N
g to_drop = 1 if obs>1 & level>min_level
drop if to_drop ==1

rename entity rssdid
keep rssdid year top_bank
duplicates drop
sort rssdid year

g fed_ind = 1
append using "1_Input Files/Regulators/Office Distance/occ_large_banks.dta"
drop min_dist
replace top_bank = 1 if missing(top_bank)
replace fed_ind = 0 if missing(fed_ind)
sort rssdid year
bys rssdid year: g obs =_N
g to_drop = 1 if obs>1 & fed_ind==0
drop if to_drop==1
drop if year>2021
drop if year<1999

drop to_drop obs
sort rssdid year
keep rssdid year top_bank
duplicates drop
save "1_Input Files/Regulators/Top Lending/top_bank_subs.dta", replace
********************************************************************************

********************************************************************************
*** Aggregate to the county level
********************************************************************************

use "1_Input Files/SBL Data/bank_county_lendw_map.dta", clear
drop if missing(rssdid)
keep rssdid county_fips year len
duplicates drop

merge m:1 rssdid year using "1_Input Files/Regulators/Top Lending/top_bank_subs.dta"
drop if _merge==2
drop _merge

replace top_bank = 0 if missing(top_bank)

g weighted_leniency= top_bank*lending_weight

bys county_fips year: egen aggregated_toplending = sum(weighted_leniency)
keep county_fips year aggregated_toplending

duplicates drop

keep county_fips year  aggregated_toplending

save "1_Input Files/Regulators/toplending_splits.dta",  replace
********************************************************************************





********************************************************************************
*** Generate abnormal_emissions variables
********************************************************************************

use "1_Input Files/TRI/TRI_releases_prodrat.dta", clear

bys fac_id trichemid year: egen total_onsite_caa= sum(TOTAL_ONSITE_RELEASES_CAA)
bys fac_id trichemid year: egen total_caa= sum(TOTAL_RELEASES_CAA)
bys fac_id trichemid year: egen mean_act_rat= mean(ratio_production)

keep fac_id trichemid year total_onsite_caa total_caa mean_act_rat county_fips
duplicates drop

bys year fac_id: gen count_caa_chem = _N
egen fac_chem_id = group(fac_id trichemid)

xtset fac_chem_id year

g l_total_onsite_caa = l.total_onsite_caa
g l_total_caa = l.total_caa

g exp_onsite_emissions = mean_act_rat*l_total_onsite_caa
g abnormal_emissions_onsite = total_onsite_caa-exp_onsite_emissions
g exp_total_emissions = mean_act_rat*l_total_caa
g abnormal_emissions_total = total_caa-exp_total_emissions

bys county_fips year: egen total_abnormal_caa_emissions = sum(abnormal_emissions_total)
bys county_fips year: egen onsite_abnormal_caa_emissions = sum(abnormal_emissions_onsite)
bys county_fips year: egen total_caa_emissions = sum(total_caa)
bys county_fips year: egen onsite_caa_emissions = sum(total_onsite_caa)
bys county_fips year: egen n_fac = count(fac_id)

keep county_fips year total_abnormal_caa_emissions onsite_abnormal_caa_emissions total_caa_emissions onsite_caa_emissions n_fac
duplicates drop
drop if missing(onsite_abnormal_caa_emissions)

* Get population scalar
merge 1:1 county_fips year using "1_Input Files/County Controls/county_population_controls.dta", keepusing(population)
drop if _merge ==2
drop _merge

xtset county_fips year
g abn_caa_onsite2fac = (onsite_abnormal_caa_emissions/2000)/l.n_fac
g abn_caa_onsite2pop = (onsite_abnormal_caa_emissions)/l.population

g f_abn_caa_onsite2fac = f.abn_caa_onsite2fac
g f_abn_caa_onsite2pop = f.abn_caa_onsite2pop

winsor2 f*, replace
keep county_fips year f_abn_caa_onsite2fac f_abn_caa_onsite2pop

save "1_Input Files/TRI/abnormal_emissions.dta", replace
********************************************************************************
********************************************************************************