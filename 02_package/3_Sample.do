/*******************************************************************************
This do-file prepares the primary sample used in the manuscript and the Online 
Appendix.
*******************************************************************************/
 
*** Define Path*
cd "$path"
*** *


********************************************************************************
***Import TRI Data
********************************************************************************

clear
import delimited "1_Input Files/TRI/TRI_releases_county_final.csv"
capture drop helper v1
rename fips county_fips_str4_5

destring county_fips_int caa_releases_rsei caa_releases_molweight, replace force
sum caa_releases_molweight caa_releases_rsei caa_releases

********************************************************************************
*** Table 1: Descriptives
********************************************************************************
*** Statistics for Panel A:
*** Sample composition
unique county_fips_int
*** 2,718 unique / 56,972 county-years

********************************************************************************
*** Add data on nonattainment status
********************************************************************************
rename county_fips_int COUNTY_FIPS_int
rename year YEAR
merge 1:1 COUNTY_FIPS_int YEAR using "1_Input Files/EPA NAS/epa_nas.dta", keepusing(pw_PM pw_SD pw_OZ pw_LD pw_CM pw_ND)
drop if _merge==2
drop _merge
rename COUNTY_FIPS_int county_fips_int
rename  YEAR year

foreach var in pw_PM pw_SD pw_OZ pw_LD pw_CM pw_ND{
	replace `var' = 0 if missing(`var')
}
egen nas_degree = rowtotal(pw_PM-pw_ND)
g overall_nas = (nas_degree>0)
unique county_fips_int if overall_nas==1
*** 591 unique counties in NAS at some point

label var overall_nas "Ind(County in NAS)"
drop pw_PM pw_SD pw_OZ pw_LD pw_CM pw_ND nas_degree

********************************************************************************
*** Add county control data
********************************************************************************
g county = county_fips_int
merge 1:1 county year using "1_Input Files/County Controls/county_employment_controls.dta"
drop if _merge ==2
drop _merge

rename county county_fips
merge 1:1 county_fips year using "1_Input Files/County Controls/county_percapita_income_controls.dta"
drop if _merge ==2
drop _merge
g contr_percapita_income = ln(percapita_income)

merge 1:1 county_fips year using "1_Input Files/County Controls/county_population_controls.dta"
drop if _merge ==2
drop _merge
g contr_population = ln(population)

g count_digits = strlen(county_fips_str4_5)
tab count_digits
g state_fips = substr(county_fips_str4_5, 1,1) if count_digits==4
replace state_fips = substr(county_fips_str4_5, 1,2) if count_digits==5
tab state_fips
drop count_digits

merge m:1 state_fips year using "1_Input Files/County Controls/state_gdp_controls.dta"
drop if _merge ==2
drop _merge

order county_name county_fips_str4_5 county_fips_int county_fips name_state state state_fips year

*** Label controls
label var contr_gdpgr "GDP Growth"
label var contr_laborforce "Laborforce"
label var contr_uemprate "Unemployment"
label var contr_population "Population"
label var contr_pop_gr "Population Growth"
label var contr_percapita_income "Per Capita Income"

*** Winsorize controls
winsor2 contr_laborforce contr_uemprate contr_percapita_income contr_pop_gr contr_gdpgr contr_population, replace
********************************************************************************


********************************************************************************
*** Generate dependent variables of interest
********************************************************************************

*** Emissions
xtset county_fips_int year
g caarel2population = caa_releases/l.population
g noncaarel2population = noncaa_releases/l.population

*** Generate Lead Dependent Variables and label them
xtset county_fips_int year
g f_caarel2population = f.caarel2population
g f_noncaarel2population = f.noncaarel2population

label var f_caarel2population "CAA Emissions"
label var f_noncaarel2population "Non-CAA Emissions"

********************************************************************************
*** Lending data
********************************************************************************
merge 1:1 county_fips year using "1_Input Files/SBL Data/sbl_in_counties.dta"
drop if _merge==2

replace total_loan_amt_cty = 0 if _merge==1
replace total_loan_amt_cty_ml = 0 if _merge==1
replace total_loan_amt_cty_corr = 0 if _merge==1
drop _merge

xtset county_fips_int year
g totalloans2population = total_loan_amt_cty/l.population
g totalmlloans2population = total_loan_amt_cty_ml/l.population
g totalcorrloans2population = total_loan_amt_cty_corr/l.population

xtset county_fips_int year
g f_totalloans2population = f.totalloans2population
g f_totalmlloans2population = f.totalmlloans2population
g f_totalcorrloans2population = f.totalcorrloans2population

label var f_totalmlloans2population "SBL >100k per capita"
label var f_totalloans2population "All SBL per capita"
label var f_totalcorrloans2population "SBL Large Rev Only"

********************************************************************************
*** Drop observations with missings
********************************************************************************
g no_miss = 1 if contr_gdpgr !=. & contr_laborforce !=. & contr_uemprate !=. & contr_population !=. & contr_pop_gr !=. & contr_percapita_income & f_caarel2population !=.
drop if no_miss !=1

********************************************************************************
*** Table 1: Descriptives
********************************************************************************
*** Statistics for Panel A:
*** Sample composition
unique county_fips_int
*** 2,557 unique / 52,571 county-years

drop if year<1999

*** Winsorize leading dependent variables
winsor2 f_*, replace

********************************************************************************
*** Table 1: Descriptives
********************************************************************************
*** Statistics for Panel A:
*** Sample composition
unique county_fips_int
*** 2,551 unique / 50,358 county-years
*** # unique counties in NAS at some point
unique county_fips_int if overall_nas==1
*** 565

********************************************************************************
*** Add Bank Enforcement data
********************************************************************************
merge m:1 county_fips year using "1_Input Files/Bank Enforcement/EA_county_lendw.dta", keepusing(sev_ea_lendw ind_severe_enf imp_score_lendw pre_hight1_lendw)
drop if _merge ==2
drop _merge

foreach var in sev_ea_lendw ind_severe_enf imp_score_lendw pre_hight1_lendw{
	replace `var' = 0 if missing(`var')
}

save "2_dta Files/county_year_panel.dta", replace
********************************************************************************




********************************************************************************
*** Create Stacked Sample
********************************************************************************

*** Create working dataset -  stacked data
cd "$path"
use "2_dta Files/county_year_panel.dta",clear
tab year

bys county_fips (year): g panel_id = _n
bys county_fips (year): g ind_nas_shock = 1 if overall_nas==1 & overall_nas[_n-1]==0
replace ind_nas_shock= 0 if panel_id==1

replace ind_nas_shock = 0 if missing(ind_nas_shock)
g shock_year = year if ind_nas_shock==1
tab year if ind_nas_shock==1

*** Generate a dummy for never treated and treatment groups
egen max_treat= max(ind_nas_shock), by(county_fips)
gen never_treated = (max_treat == 0)
tab max_treat
tab never_treated

bys county_fips (year): egen min_shock_year = min(shock_year)
tab min_shock_year

g not_yet = 1 if year < min_shock_year & never_treated !=1
tab not_yet
replace not_yet = 0 if year >= min_shock_year & never_treated !=1
tab not_yet

levelsof shock_year if never_treated == 0 ,local(slist)

save "4_temp Files/3_stacking_raw", replace

*** Create the various sub samples
use  "4_temp Files/3_stacking_raw", clear

levelsof shock_year if never_treated == 0 ,local(slist)

*** Loop over each treated cohort and keep clean controls to create
*** separate datasets for each cohort of treated firms
foreach var of local slist  {
	display `var'
	use  "4_temp Files/3_stacking_raw", clear
	keep if (ind_nas_shock==1 & year ==`var') | (max_treat==0 & year ==`var') | (not_yet==1 & year ==`var')
	g _weight=1
	local save_rc = .
	forvalues save_try = 1/3 {
		capture save "4_temp Files/nomatching_temp_stacking.dta", replace
		local save_rc = _rc
		if `save_rc' == 0 {
			continue, break
		}
		if `save_try' < 3 {
			display as text "save failed with r(`save_rc'); waiting 2 seconds and retrying..."
			sleep 2000
		}
	}
	if `save_rc' != 0 {
		error `save_rc'
	}

	use  "4_temp Files/3_stacking_raw", clear
	gen group_id = `var'
	merge 1:1 county_fips year using "4_temp Files/nomatching_temp_stacking.dta", keepusing(_weight)
	bys county_fips (_weight): replace _weight = _weight[1] if missing(_weight)

	keep if _weight==1

	local save_rc = .
	forvalues save_try = 1/3 {
		capture save "4_temp Files/3_stacking_`var'", replace
		local save_rc = _rc
		if `save_rc' == 0 {
			continue, break
		}
		if `save_try' < 3 {
			display as text "save failed with r(`save_rc'); waiting 2 seconds and retrying..."
			sleep 2000
		}
	}
	if `save_rc' != 0 {
		error `save_rc'
	}
}
*** Append all the datasets into master dataset to run analysis
clear
*** levelsof shock_year if never_treated == 0 ,local(slist)

foreach var of local slist  {
	display `var'
	append using "4_temp Files/3_stacking_`var'"
}
sort group_id never_treated county_fips year

save "4_temp Files/stacking_workingdata", replace


use "4_temp Files/stacking_workingdata", clear

tab ind_nas_shock

*** generate standarized event-time variable
gen time_to_treat = year - group_id
gen overall_event_time = time_to_treat
replace time_to_treat=. if never_treated==1

g alt_control = 1 if year == group_id & not_yet==1
bys group_id county_fips (alt_control): replace alt_control = alt_control[1] if missing(alt_control)

replace time_to_treat=. if alt_control ==1

egen id_new = group(group_id county_fips)

*** keep only the event window
	keep if year <= (group_id+ 5)
	keep if year >= (group_id- 5)

tab ind_nas_shock
tab ind_nas_shock if overall_event_time<0
g ind_contaminated = 1 if ind_nas_shock==1 & overall_event_time<0
tab ind_contaminated
bys id_new (ind_contaminated): replace ind_contaminated = ind_contaminated[1] if missing(ind_contaminated)
list id_new if ind_contaminated==1
drop if ind_contaminated ==1
drop ind_contaminated

g treat = 1 if time_to_treat !=.
replace treat = 0 if missing(treat)
g post = 1 if overall_event_time>=0
replace post = 0 if missing(post)
g post_treat = post*treat

label var f_caarel2population "CAA Emissions"
label var f_noncaarel2population "Non-CAA Emissions"

global controls contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income
set seed 123

g ebw = .
levelsof group_id, local(slist)

***Calculate group-specific entropy weights
foreach var of local slist  {
	display `var'
	set seed 123
	capture{
	ebalance treat $controls if group_id==`var', g(ebw_t) tar(2)
	replace ebw = ebw_t if group_id == `var'
	drop ebw_t
}
}

sum ebw

capture{
	drop _merge

}

********************************************************************************
*** Generate lending-weighted enforcement action variables
********************************************************************************

gen helper = sev_ea_lendw if overall_event_time <0
bys id_new: egen median_sev_ea_lendw= median(helper)
egen gr_median_pre_lendw_sev =median(median_sev_ea_lendw)
g split_lendw_ea_pre = (median_sev_ea_lendw> gr_median_pre_lendw_sev) if gr_median_pre_lendw_sev !=. & median_sev_ea_lendw !=.
bys id_new (split_lendw_ea_pre): replace split_lendw_ea_pre = split_lendw_ea_pre[1] if missing(split_lendw_ea_pre)

***Alternative: t-1 SEA
g ind_sev_ea_county_t1 = ind_severe_enf if overall_event_time ==-1
bys id_new (ind_sev_ea_county_t1): replace ind_sev_ea_county_t1 = ind_sev_ea_county_t1[1] if missing(ind_sev_ea_county_t1)

g post_treat_highov = post_treat*split_lendw_ea_pre
g post_highov = post*split_lendw_ea_pre
g treat_highov = max_treat*split_lendw_ea_pre

label var post_treat "Nonattain"
label var post_treat_highov "Nonattain x High Oversight"
label var post_highov "Post x High Oversight"
label var post "Post"

global triple_did post_treat_highov post_highov treat_highov post_treat treat post split_lendw_ea_pre

reghdfe f_caarel2population  $triple_did $controls , absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )
keep if e(sample)

g main_sample = 1 if treat==1 | never_treated==1
replace main_sample = 0 if missing(main_sample)
replace alt_control = 0 if missing(alt_control)

tabulate main_sample alt_control
reghdfe f_caarel2population  $triple_did $controls if main_sample ==1, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )

save "2_dta Files/stacked_sample.dta",replace
********************************************************************************
********************************************************************************