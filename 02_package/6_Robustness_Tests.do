/*******************************************************************************
This do-file executes the robustness tests reported in the Online Appendix.

Specifically, this do-file produces the following outputs:

Tables:
- Table A.1: Bank regulatory oversight and environmental enforcement, other county characteristics 
- Table A.2: Bank regulatory oversight and environmental enforcement, alternative dependent variables
- Table A.3: Bank regulatory oversight and environmental enforcement, other robustness
- Table A.4: Bank regulatory oversight and emissions and lending, robustness to credit union presence 
- Table A.5: Association between county-level environmental enforcement and bank regulatory oversight
- Table A.6: SEA Characteristics and Ex-ante Capitalization
- Table A.7: Bank regulatory oversight, enforcement-level heterogeneity robustness
- Table A.8: Bank regulatory oversight and enforcement-induced operational improvements
- Table A.9: Banking sector heterogeneity, entropy-balancing
- Table A.10: Bank regulatory leniency and environmental enforcement, robustness
- Table A.11: Small business lending to NAS counties, role of pre-NAS emissions and post-NAS lending locations
- Table A.12: Bank regulatory oversight and small business lending to NAS counties, robustness
- Table A.13: SEA-induced lending changes and bank characteristics
- Table A.14: New business formation and environmental enforcement

Figures:
- Figure A.1: Emissions around switches from nonattainment to attainment status 
- Figure A.2: Bank regulatory oversight and emissions around switches from nonattainment to attainment status

*******************************************************************************/



******************************************************************************
*** Figures A.1 & A.2
******************************************************************************

*** Create Stacked Sample (Alt Event)
cd "$path"
use "2_dta Files/county_year_panel.dta",clear
tab year

bys county_fips (year): g panel_id = _n
bys county_fips (year): g ind_nas_shock = 1 if overall_nas==0 & overall_nas[_n-1]==1
replace ind_nas_shock= 0 if panel_id==1

replace ind_nas_shock = 0 if missing(ind_nas_shock)
g shock_year = year if ind_nas_shock==1
tab year if ind_nas_shock==1

bys county_fips (year): g ind_nas_shock_alt = 1 if overall_nas==1 & overall_nas[_n-1]==0
replace ind_nas_shock_alt= 0 if panel_id==1
replace ind_nas_shock_alt = 0 if missing(ind_nas_shock_alt)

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
foreach var of local slist  {
	display `var'
	append using "4_temp Files/3_stacking_`var'"
}
sort group_id never_treated county_fips year

save "4_temp Files/stacking_workingdata", replace

use "4_temp Files/stacking_workingdata", clear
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

*** Generate lending-weighted enforcement action variables
gen helper = sev_ea_lendw if overall_event_time <0
bys id_new: egen median_sev_ea_lendw= median(helper)
egen gr_median_pre_lendw_sev =median(median_sev_ea_lendw)
g split_lendw_ea_pre = (median_sev_ea_lendw> gr_median_pre_lendw_sev) if gr_median_pre_lendw_sev !=. & median_sev_ea_lendw !=.
bys id_new (split_lendw_ea_pre): replace split_lendw_ea_pre = split_lendw_ea_pre[1] if missing(split_lendw_ea_pre)


*** Bifurcate 
g post_treat_highov = post_treat*split_lendw_ea_pre
g post_highov = post*split_lendw_ea_pre
g treat_highov = max_treat*split_lendw_ea_pre


******************************************************************************
*** Figure A.1: Emissions around switches from nonattainment to attainment status
******************************************************************************
eventdd f_caarel2population $controls, timevar(time_to_treat) method(hdfe,absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )) lags(5) leads(5) inrange graph_op(graphregion(color(white)) ytitle("CAA Emissions") legend(pos(6)  order(2 "Point Estimate" 1 "95% CI") rows(1) region(lstyle(none))) ylabel(-20(5)5)  xtitle("Event Time")   yscale(range(-20(5)5)) xline(-0, lcolor(red) lpattern(dash))) coef_op(ms(Sh)) ci(rarea, color(gs12%60)) noline
graph save "Graph" "3_Output Files/Graphs/Fig_OA1_AltEvent_A.gph", replace


******************************************************************************
*** Figure A.2: Bank regulatory oversight and emissions around switches from nonattainment to attainment status
******************************************************************************
clear matrix
eventdd f_caarel2population $controls, timevar(time_to_treat) method(hdfe,absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )) lags(5) leads(5) inrange over(split_lendw_ea_pre) jitter(0.2) graph_op(graphregion(color(white)) ytitle("CAA Emissions") legend(pos(6)  order(2 "Low Bank Reg Oversight" - " " 4 "High Bank Reg Oversight" 1 "95% CI") rows(2) cols(2) region(lstyle(none))) ylabel(-20(10)10,)  xtitle("Event Time") yscale(range(-20(10)10)) xline(-0, lcolor(red) lpattern(dash))) coef_op(g1(ms(Sh)) g2(ms(Oh))) ci(rarea, g1(color(gs12%40)) g2(color(gs12%60))) noline
graph save "Graph" "3_Output Files/Graphs/Fig_OA1_AltEvent_B.gph", replace

save "2_dta Files/stacked_sample_alt_event.dta",replace
********************************************************************************




********************************************************************************
*** Generate appended regression sample for robustness tests:
********************************************************************************

clear
import delimited "1_Input Files/TRI/TRI_releases_county_final.csv"
capture drop helper v1
rename fips county_fips_str4_5
destring county_fips_int caa_releases_rsei caa_releases_molweight, replace force

*** Add data on nonattainment status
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
label var overall_nas "Ind(County in NAS)"
drop pw_PM pw_SD pw_OZ pw_LD pw_CM pw_ND nas_degree
********************************************************************************

*** Add county control data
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


*** Lending data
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
*** Additional DVs for Robustness Tests
********************************************************************************

*** Add County Size
merge m:1 county_fips using  "1_Input Files/County Controls/county_size_sqm.dta"
drop if _merge ==2
drop _merge

*** Add Census Data on # of estabs / sizes etc.
merge 1:1 county_fips year using  "1_Input Files/County Controls/county_level_sbes.dta"
drop if _merge ==2
drop _merge
g estabs_sb = estabs_small + estabs_medium

g COUNTY_FIPS_int = county_fips_int
g YEAR = year
merge 1:1 COUNTY_FIPS_int YEAR using "1_Input Files/TRI/TRI_n_facility.dta", keepusing(TOTAL_N_FAC)
drop if _merge ==2
drop _merge YEAR

merge m:1 county_fips year using "1_Input Files/TRI/abnormal_emissions.dta", keepusing(f_abn_caa_onsite2fac f_abn_caa_onsite2pop)
drop if _merge ==2
drop _merge
********************************************************************************

***************************************************************************
*** Add Entrepreneurship data
********************************************************************************

merge 1:1 county_fips year using "0_Raw Data/Startup Formation/Entrepreneurship_by_County_academic.dta", keepusing(SFR)
drop if _merge ==2
drop _merge
********************************************************************************


********************************************************************************
xtset county_fips_int year
g caarel2area = (caa_releases/2000)/LND110200D
g caarel2fac = (caa_releases/2000)/l.TOTAL_N_FAC
g caarel2sbfac = (caa_releases/2000)/l.estabs_sb
g caarel_rsei2population = caa_releases_rsei/l.population
g caarel_weighted2population = caa_releases_molweight/l.population
g ln_sfr = ln(SFR)

g f_caarel2area = f.caarel2area
g f_caarel2fac = f.caarel2fac
g f_caarel2sbfac = f.caarel2sbfac
g f_caarel2population_rsei = f.caarel_rsei2population
g f_caarel2population_molw = f.caarel_weighted2population
g f_ln_sfr = f.ln_sfr

label var f_caarel2area "CAA Emissions per sq. Mile (tons)"
label var f_caarel2fac "CAA Emissions per Facility (TRI, tons)"
label var f_caarel2sbfac "CAA Emissions per SME Facility (Census, tons)"
label var f_caarel2population_molw "CAA Emissions (weighted)"
label var f_caarel2population_rsei "CAA Emissions (RSEI toxicity)"
label var f_abn_caa_onsite2pop "Abnormal CAA Emissions"
label var f_abn_caa_onsite2fac "Abnormal CAA Emissions per Facility (TRI, tons)"
label var f_ln_sfr "Ln(New Business Formations)"

*** For lending tests:
g ln_total_loan_amt = ln(total_loan_amt_cty)
g ln_loan_growth = ln(total_loan_amt_cty/l.total_loan_amt_cty)
g ln_loan_growth_corr = ln(total_loan_amt_cty_corr/l.total_loan_amt_cty_corr)
g ln_total_loan_amt_corr = ln(total_loan_amt_cty_corr)

g f_ln_loan_growth_corr = f.ln_loan_growth_corr
g f_ln_loan_growth = f.ln_loan_growth
g f_ln_total_loan_amt = f.ln_total_loan_amt
g f_ln_total_loan_amt_corr = f.ln_total_loan_amt_corr

label var f_ln_loan_growth "LN(All SBL Gr)"
label var f_ln_loan_growth_corr "LN(SBL Large Rev Only Gr)"
label var f_ln_total_loan_amt "LN(All SBL)"
label var f_ln_total_loan_amt_corr "LN(SBL Large Rev Only)"

bys county_fips (year): g contr_lforce_gr = ((laborforce-laborforce[_n-1])/laborforce[_n-1])*100
winsor2 contr_lforce_gr, replace
********************************************************************************


********************************************************************************
*** Drop observations with missings
********************************************************************************
g no_miss = 1 if contr_gdpgr !=. & contr_laborforce !=. & contr_uemprate !=. & contr_population !=. & contr_pop_gr !=. & contr_percapita_income & f_caarel2population !=.
*** delete obsverations with missings and observations prior to 1999
drop if no_miss !=1
drop if year<1999

*** Winsorize leading dependent variables
winsor2 f_*, replace
*******************************************************************************

*** Add Bank Enforcement data
merge m:1 county_fips year using "1_Input Files/Bank Enforcement/EA_county_lendw.dta", keepusing(sev_ea_lendw ind_severe_enf imp_score_lendw pre_hight1_lendw)
drop if _merge ==2
drop _merge

foreach var in sev_ea_lendw ind_severe_enf imp_score_lendw pre_hight1_lendw{
	replace `var' = 0 if missing(`var')
}

save "2_dta Files/county_year_panel_rob.dta", replace
********************************************************************************



*****************************************************************
*** Create Stacked Sample
*****************************************************************

cd "$path"
use "2_dta Files/county_year_panel_rob.dta",clear
tab year

bys county_fips (year): g panel_id = _n
bys county_fips (year): g ind_nas_shock = 1 if overall_nas==1 & overall_nas[_n-1]==0
replace ind_nas_shock= 0 if panel_id==1

replace ind_nas_shock = 0 if missing(ind_nas_shock)
g shock_year = year if ind_nas_shock==1
tab year if ind_nas_shock==1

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

foreach var of local slist  {
	display `var'
	append using "4_temp Files/3_stacking_`var'"
}
sort group_id never_treated county_fips year

save "4_temp Files/stacking_workingdata", replace

use "4_temp Files/stacking_workingdata", clear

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

g ind_contaminated = 1 if ind_nas_shock==1 & overall_event_time<0
bys id_new (ind_contaminated): replace ind_contaminated = ind_contaminated[1] if missing(ind_contaminated)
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
gen helper = sev_ea_lendw if overall_event_time <0
bys id_new: egen median_sev_ea_lendw= median(helper)
egen gr_median_pre_lendw_sev =median(median_sev_ea_lendw)
g split_lendw_ea_pre = (median_sev_ea_lendw> gr_median_pre_lendw_sev) if gr_median_pre_lendw_sev !=. & median_sev_ea_lendw !=.
bys id_new (split_lendw_ea_pre): replace split_lendw_ea_pre = split_lendw_ea_pre[1] if missing(split_lendw_ea_pre)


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

merge m:1 county_fips year using "1_Input Files/Banking Environment/banks_percap.dta", keepusing(county_banks_per1kcap)
drop if _merge==2
drop _merge

merge m:1 county_fips using "1_Input Files/County Controls/county_level_gdp.dta", keepusing(mean_17_22_ctygdp)
drop if _merge==2
drop _merge

save "2_dta Files/stacked_sample_rob.dta",replace
********************************************************************************



********************************************************************************
*** Table A.1: Bank regulatory oversight and environmental enforcement, other county characteristics 
********************************************************************************

use "2_dta Files/stacked_sample_rob.dta",clear

keep if main_sample==1

global controls contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income
global triple_did post_treat_highov post_highov treat_highov post_treat treat post split_lendw_ea_pre

*** Calculate missing county characteristics
winsor2 totalloans2population totalmlloans2population contr_lforce_gr, replace
bys id_new (year): g lending_growth = totalloans2population/totalloans2population[_n-1]

capture{
	drop helper
	}

g helper = population if overall_event_time<0
bys id_new: egen mean_pop = mean(helper)
g county_gdp_pc = mean_17_22_ctygdp/mean_pop
bys id_new (county_gdp_pc): replace county_gdp_pc = county_gdp_pc[1] if missing(county_gdp_pc)
sum county_gdp_pc
drop helper mean_pop
********************************************************************************

*** Split counties based on county characteristics
foreach var in contr_gdpgr county_gdp_pc contr_uemprate contr_laborforce contr_lforce_gr lending_growth county_banks_per1kcap {
	di `var'
	g helper = `var' if overall_event_time<0
	bys id_new: egen m_`var' = median(`var')
	bys group_id: egen median_`var' =median(m_`var')

	g split_`var' = 1 if m_`var'> median_`var' & m_`var' !=. & median_`var' !=.
	replace split_`var' = 0 if m_`var'<= median_`var' & m_`var' !=. & median_`var' !=.
	drop helper

	drop median_`var' m_`var'
	bys id_new (split_`var'): replace split_`var'  = split_`var'[1] if missing(split_`var' )
}

*** Define final splitting variables and bifurcate accordingly
g badc_gdp = (split_contr_gdp==0)
g badc_lforcegr = (split_contr_lforce_gr==0)
g badc_labor = (split_contr_laborforce==0)
g badc_gdp_cty = (split_county_gdp_pc==0)

g badc_bankspc = (split_county_banks_per1kcap==0)
g badc_lending_gr = (split_lending_growth==0)

g post_treat_lowgdpgr = post_treat*badc_gdp
g post_lowgdpgr = post*badc_gdp
g treat_lowgdpgr = treat*badc_gdp
global triple_gdp post_treat_lowgdpgr post_lowgdpgr treat_lowgdpgr badc_gdp

g post_treat_lowgdpcty = post_treat*badc_gdp_cty
g post_lowgdpcty = post*badc_gdp_cty
g treat_lowgdpcty = treat*badc_gdp_cty
global triple_gdp_cty post_treat_lowgdpcty post_lowgdpcty treat_lowgdpcty badc_gdp_cty

g post_treat_highunemp  = post_treat*split_contr_uemprate
g post_highunemp = post*split_contr_uemprate
g treat_highunemp = treat*split_contr_uemprate
global triple_uemp post_treat_highunemp post_highunemp treat_highunemp split_contr_uemprate

g post_treat_smalllforce= post_treat*badc_labor
g post_smalllforce= post*badc_labor
g treat_smalllforce = treat*badc_labor
global triple_lforce post_treat_smalllforce post_smalllforce treat_smalllforce badc_labor

g post_treat_lforcegr = post_treat*badc_lforcegr
g post_lforcegr= post*badc_lforcegr
g treat_lforcegr = treat*badc_lforcegr
global triple_lforcegr post_treat_lforcegr post_lforcegr treat_lforcegr badc_lforcegr

g post_treat_fewbanks  = post_treat*badc_bankspc
g post_fewbanks= post*badc_bankspc
g treat_fewbanks = treat*badc_bankspc
global triple_fewbanks post_treat_fewbanks post_fewbanks treat_fewbanks badc_bankspc

g post_treat_lowlendgr  = post_treat*badc_lending_gr
g post_lowlendgr= post*badc_lending_gr
g treat_lowlendgr = treat*badc_lending_gr
global triple_lendgr post_treat_lowlendgr post_lowlendgr treat_lowlendgr badc_lending_gr

label var post_treat_lowgdpgr "Nonattain x Low GDP Gr"
label var post_treat_lowgdpcty "Nonattain x Low GDP pc"
label var post_treat_highunemp "Nonattain x High Unemployment"
label var post_treat_smalllforce "Nonattain x Small Labor Force"
label var post_treat_lforcegr "Nonattain x Low Labor Force Gr"
label var post_treat_fewbanks "Nonattain x Few Percap Banks"
label var post_treat_lowlendgr "Nonattain x Low Lending pc Gr"
********************************************************************************


*** Tests
eststo clear
eststo m1: reghdfe f_caarel2population $triple_did $controls $triple_gdp, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id)
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "GDP Growth (State)", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m2: reghdfe f_caarel2population $triple_did $controls $triple_gdp_cty, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id)
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "County GDP pc (Mean 17-22)", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m3: reghdfe f_caarel2population $triple_did $controls $triple_uemp, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id)
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "Unemployment Rate", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m4: reghdfe f_caarel2population $triple_did $controls $triple_lforce, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id)
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "Size of Labor Force", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m5: reghdfe f_caarel2population $triple_did $controls $triple_lforcegr, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id)
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "Labor Force Growth", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m6: reghdfe f_caarel2population $triple_did $controls $triple_lendgr, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id)
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "Lending pc Growth", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m7: reghdfe f_caarel2population $triple_did $controls $triple_fewbanks, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id)
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "Banks pc", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

label var post_treat "(1) Nonattain"
label var post_treat_highov "(2) Nonattain x High Oversight"
label var post_treat_lowgdpgr "(3) Nonattain x Nonattain x County Characteristic"

esttab  m* , nonotes  b(3) title("Robustness: Sorting") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest  Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (1) + (2)" "F-Test: Sum = 0" "Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE"  "Clustering" "Observations" "R-squared") ) order(post_treat  post_treat_highov post_treat_lowgdpgr post_treat_lowgdpcty post_treat_highunemp post_treat_smalllforce post_treat_lforcegr post_treat_lowlendgr post_treat_fewbanks) keep(post_treat  post_treat_highov post_treat_lowgdpgr post_treat_lowgdpcty post_treat_highunemp post_treat_smalllforce post_treat_lforcegr post_treat_lowlendgr post_treat_fewbanks) noomitted

esttab  m* using "3_Output Files/TABLE_A1.csv", scsv replace  nonotes  b(3) title("Robustness: Sorting") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest  Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (1) + (2)" "F-Test: Sum = 0" "Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE"  "Clustering" "Observations" "R-squared") ) order(post_treat  post_treat_highov post_treat_lowgdpgr post_treat_lowgdpcty post_treat_highunemp post_treat_smalllforce post_treat_lforcegr post_treat_lowlendgr post_treat_fewbanks) keep(post_treat  post_treat_highov post_treat_lowgdpgr post_treat_lowgdpcty post_treat_highunemp post_treat_smalllforce post_treat_lforcegr post_treat_lowlendgr post_treat_fewbanks) noomitted
********************************************************************************


********************************************************************************
*** Table A.2: Bank regulatory oversight and environmental enforcement, alternative dependent variables
********************************************************************************

use "2_dta Files/stacked_sample_rob.dta",clear

keep if main_sample==1

global controls contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income
global triple_did post_treat_highov post_highov treat_highov post_treat treat post split_lendw_ea_pre

eststo clear
eststo m1: reghdfe f_caarel2area $triple_did $controls, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id)
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m2: reghdfe f_caarel2fac $triple_did $controls, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id)
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m3: reghdfe f_caarel2sbfac $triple_did $controls, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id)
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m4: reghdfe f_caarel2population_molw $triple_did $controls, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id)
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m5: reghdfe f_caarel2population_rsei $triple_did $controls, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id)
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m6: reghdfe f_abn_caa_onsite2pop $triple_did $controls, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id)
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m7: reghdfe f_abn_caa_onsite2fac $triple_did $controls, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id)
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

label var post_treat "(1) Nonattain"
label var post_treat_highov "(2) Nonattain x High Oversight"

esttab  m* , nonotes  b(3) title("Robustness - Alt. DV") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (1) + (2)" "F-Test: Sum = 0" "Control Variables" "Cohort x County FE" "Cohort x Year FE"  "Clustering" "Observations" "R-squared") ) order(post_treat  post_treat_highov) keep(post_treat  post_treat_highov) noomitted

esttab  m* using "3_Output Files/TABLE_A2.csv", scsv replace  nonotes  b(3) title("Robustness - Alt. DV") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (1) + (2)" "F-Test: Sum = 0" "Control Variables" "Cohort x County FE" "Cohort x Year FE"  "Clustering" "Observations" "R-squared") ) order(post_treat  post_treat_highov) keep(post_treat  post_treat_highov) noomitted
********************************************************************************


********************************************************************************
*** Table A.3: Bank regulatory oversight and environmental enforcement, other robustness
********************************************************************************


*** Clustering
*** Generate clusters (K-means)

use "2_dta Files/stacked_sample.dta",clear
drop helper
foreach var in contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income{
	g helper = `var' if overall_event_time< 0
	bys county_fips group_id: egen median_`var' = median(helper)
	drop helper `var'
	rename median_`var' `var'
}

keep county_fips group_id contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income

duplicates drop
duplicates report county_fips group_id

cluster kmeans contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income, k(200) name(cluster_kmeans_200) start(random(33576))

cluster kmeans contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income, k(100) name(cluster_kmeans_100) start(random(33576))

cluster kmeans contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income, k(50) name(cluster_kmeans_50) start(random(33576))

keep county_fips group_id cluster_kmeans_50 cluster_kmeans_100 cluster_kmeans_200
save "2_dta Files/cluster_kmeans.dta", replace
********************************************************************************

***Calculate variables needed for additional research design-related robustness tests
use "2_dta Files/stacked_sample_rob.dta",clear

global controls contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income
global triple_did post_treat_highov post_highov treat_highov post_treat treat post split_lendw_ea_pre
drop helper

gen helper = sev_ea_lendw if overall_event_time >= 0
bys id_new: egen mean_sev_ea_lendw= median(helper)
egen median_pre_lendw_sev =median(mean_sev_ea_lendw)
sum mean_sev_ea_lendw median_pre_lendw_sev

g split_lendw_ea_post =  1 if mean_sev_ea_lendw> median_pre_lendw_sev &  median_pre_lendw_sev !=. & mean_sev_ea_lendw !=.
replace split_lendw_ea_post =  0 if mean_sev_ea_lendw<= median_pre_lendw_sev &  median_pre_lendw_sev !=. & mean_sev_ea_lendw !=.
bys id_new (split_lendw_ea_post): replace split_lendw_ea_post = split_lendw_ea_post[1] if missing(split_lendw_ea_post)
drop helper mean_sev_ea_lendw  median_pre_lendw_sev

g post_treat_sea_post = post_treat*split_lendw_ea_post
g post_sea_post = post*split_lendw_ea_post
g treat_sea_post = treat*split_lendw_ea_post
global triple_did_post post_treat_sea_post post_sea_post treat_sea_post post_treat treat post split_lendw_ea_post

*** SEA in t-1
replace ind_sev_ea_county_t1 = 0 if missing(ind_sev_ea_county_t1)
g post_treat_sea_t1 = post_treat*ind_sev_ea_county_t1
g post_sea_t1 = post*ind_sev_ea_county_t1
g treat_sea_t1 = treat*ind_sev_ea_county_t1
global triple_did_t1 post_treat_sea_t1 post_sea_t1 treat_sea_t1 post_treat treat post ind_sev_ea_county_t1

*** Alt Threshold
sum median_sev_ea_lendw, d
g split_lendw_ea_pre_alt1 = (median_sev_ea_lendw> .2) if median_sev_ea_lendw !=.
bys id_new (split_lendw_ea_pre_alt1): replace split_lendw_ea_pre_alt1 = split_lendw_ea_pre_alt1[1] if missing(split_lendw_ea_pre_alt1)

tab split_lendw_ea_pre_alt1
g post_treat_highov_alt1 = post*treat*split_lendw_ea_pre_alt1
g treat_highov_alt1 = treat*split_lendw_ea_pre_alt1
g post_highov_alt1 = post*split_lendw_ea_pre_alt1
global triple_did_alt1 post_treat_highov_alt1 post_highov_alt1 treat_highov_alt1 post_treat treat post split_lendw_ea_pre_alt1

*** Crisis year indicator
g crisis = 1 if year >2007 & year <2010
replace crisis = 1 if year>2019

*** Single bank counties
merge m:1 county_fips year using "1_Input Files/Banking Environment/banks_percap.dta"
drop if _merge==2
drop _merge

unique county_fips if county_n_banks==1 & split_lendw_ea_pre==1
unique county_fips if split_lendw_ea_pre==1

merge m:1 county_fips group_id using "2_dta Files/cluster_kmeans.dta", keepusing(cluster_kmeans_50 cluster_kmeans_100 cluster_kmeans_200)
drop _merge

bys id_new (cluster_kmeans_50): replace cluster_kmeans_50 = cluster_kmeans_50[1] if missing(cluster_kmeans_50)
bys id_new (cluster_kmeans_100): replace cluster_kmeans_100 = cluster_kmeans_100[1] if missing(cluster_kmeans_100)
bys id_new (cluster_kmeans_200): replace cluster_kmeans_200 = cluster_kmeans_200[1] if missing(cluster_kmeans_200)

tab cluster_kmeans_50
destring state_fips, replace


*** Tests
eststo clear
eststo m1: reghdfe f_caarel2population $triple_did_t1  $controls if main_sample==1, absorb(county_fips#group_id year#group_id) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_sea_t1]
local sum = round(_b[post_treat] + _b[post_treat_sea_t1], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_sea_t1 + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "SEA in t-1", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m2: reghdfe f_caarel2population $triple_did_alt1 $controls if main_sample ==1, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'
test post_treat_highov+post_treat = 0
di r(p)
local p_val = round(r(p), .001)

quietly estadd local Specification "Alternative Threshold", replace
quietly estadd local ftest "`p_val'", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m3: reghdfe f_caarel2population $triple_did_post  $controls if main_sample==1, absorb(county_fips#group_id year#group_id) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_sea_post]
local sum = round(_b[post_treat] + _b[post_treat_sea_post], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_sea_post + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "SEA in Post Period", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m4: reghdfe f_caarel2population $triple_did  $controls if main_sample==1 & crisis !=1, absorb(county_fips#group_id year#group_id) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "Excl. Crisis Years", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m5: reghdfe f_caarel2population $triple_did  $controls, absorb(county_fips#group_id year#group_id) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "Incl. Not Yet Treated", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m6: reghdfe f_caarel2population $triple_did  $controls if main_sample==1 & population>20000, absorb(county_fips#group_id year#group_id) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "Excl. small Counties", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m7: reghdfe f_caarel2population $triple_did  $controls if main_sample==1 & population<200000, absorb(county_fips#group_id year#group_id) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "Excl. large Counties", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m8: reghdfe f_caarel2population $triple_did $controls if main_sample ==1 & county_n_banks>1, absorb(county_fips#group_id group_id#year) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification ">1 Bank in County", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m9: reghdfe f_caarel2population $triple_did  $controls if main_sample==1, absorb(county_fips#group_id year#group_id) vce(cluster state_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "Alternative Clustering", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m10: reghdfe f_caarel2population $triple_did  $controls  if main_sample==1, absorb(county_fips#group_id year#group_id) vce(cluster cluster_kmeans_200#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "Alternative Clustering", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

label var post_treat "(1) Nonattain"
label var post_treat_highov "(2) Nonattain x High Oversight"

esttab  m* , nonotes  b(3) title("Robustness - Alt. RD") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (1) + (2)" "F-Test: Sum = 0" "Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE"  "Clustering" "Observations" "R-squared") ) order(post_treat  post_treat_highov post_treat_sea_t1 post_treat_highov_alt1 post_treat_sea_post ) keep(post_treat    post_treat_highov post_treat_sea_t1 post_treat_highov_alt1 post_treat_sea_post) noomitted

esttab  m* using "3_Output Files/TABLE_A3.csv",  scsv replace  nonotes  b(3) title("Robustness - Alt. RD") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (1) + (2)" "F-Test: Sum = 0" "Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE"  "Clustering" "Observations" "R-squared") ) order(post_treat  post_treat_highov post_treat_sea_t1 post_treat_highov_alt1 post_treat_sea_post ) keep(post_treat    post_treat_highov post_treat_sea_t1 post_treat_highov_alt1 post_treat_sea_post) noomitted
********************************************************************************



********************************************************************************
*** Table A.4: Bank regulatory oversight and emissions and lending, robustness to credit union presence
********************************************************************************

use "1_Input Files/TRI/zip_code_map.dta", clear
destring zip, replace
save "1_Input Files/TRI/zip_code_map_destr.dta", replace

*** Prepare SBA Data
import delimited "0_Raw Data/SBA/foia-7a-fy2000-fy2009-asof-250630.csv", clear
g ind_cu = 1 if bankncuanumber !="None" & bankfdicnumber =="None"
replace ind_cu =0 if bankncuanumber =="None" & bankfdicnumber !="None"
drop if missing(ind_cu)
tab ind_cu
keep approvalfy  borrzip grossapproval ind_cu
rename borrzip zip
merge m:1 zip using "1_Input Files/TRI/zip_code_map_destr.dta"
keep if _merge ==3
drop _merge

bys fips approvalfy: egen sum_approved_loans = sum(grossapproval)
g helper = grossapproval if ind_cu ==1
replace helper = 0 if missing(helper)
bys fips approvalfy: egen sum_approved_loans_cu = sum(helper)
rename approvalfy year
keep fips year sum_approved_loans_cu sum_approved_loans
duplicates drop

duplicates report fips year
unique fips, by(year)
g cu_share = sum_approved_loans_cu/sum_approved_loans
sum cu_share, d

save "1_Input Files/SBA/cu_share_00_09.dta", replace


import delimited "0_Raw Data/SBA/foia-7a-fy2009-fy2019-asof-250630.csv", clear
g ind_cu = 1 if bankncuanumber !="None" & bankfdicnumber =="None"
replace ind_cu =0 if bankncuanumber =="None" & bankfdicnumber !="None"
drop if missing(ind_cu)
tab ind_cu
keep approvalfy  borrzip grossapproval ind_cu
rename borrzip zip
merge m:1 zip using "1_Input Files/TRI/zip_code_map_destr.dta"
keep if _merge ==3
drop _merge

bys fips approvalfy: egen sum_approved_loans = sum(grossapproval)
g helper = grossapproval if ind_cu ==1
replace helper = 0 if missing(helper)
bys fips approvalfy: egen sum_approved_loans_cu = sum(helper)
rename approvalfy year
keep fips year sum_approved_loans_cu sum_approved_loans
duplicates drop

duplicates report fips year
unique fips, by(year)
g cu_share = sum_approved_loans_cu/sum_approved_loans
sum cu_share, d

save "1_Input Files/SBA/cu_share_10_19.dta", replace

import delimited "0_Raw Data/SBA/foia-7a-fy2020-present-asof-250630.csv", clear
g ind_cu = 1 if bankncuanumber !="None" & bankfdicnumber =="None"
replace ind_cu =0 if bankncuanumber =="None" & bankfdicnumber !="None"
drop if missing(ind_cu)
tab ind_cu
keep approvalfy  borrzip grossapproval ind_cu
rename borrzip zip
merge m:1 zip using "1_Input Files/TRI/zip_code_map_destr.dta"
keep if _merge ==3
drop _merge

bys fips approvalfy: egen sum_approved_loans = sum(grossapproval)
g helper = grossapproval if ind_cu ==1
replace helper = 0 if missing(helper)
bys fips approvalfy: egen sum_approved_loans_cu = sum(helper)
rename approvalfy year
keep fips year sum_approved_loans_cu sum_approved_loans
duplicates drop

duplicates report fips year
unique fips, by(year)
g cu_share = sum_approved_loans_cu/sum_approved_loans
sum cu_share, d

save "1_Input Files/SBA/cu_share_20_25.dta", replace

use "1_Input Files/SBA/cu_share_00_09.dta", clear
append using "1_Input Files/SBA/cu_share_10_19.dta"
append using "1_Input Files/SBA/cu_share_20_25.dta"
keep if year >1998 & year <2022

sum cu_share, d
rename fips county_fips
duplicates report county_fips year
save "1_Input Files/SBA/cu_share_all.dta", replace
***************************************************************************

use "2_dta Files/stacked_sample.dta",clear
keep if main_sample==1

*** NCUA Data
forvalues i = 2010(1)2021 {
cd "$path/0_Raw Data/NCUA/"
import delimited `i'.txt, clear
g year = substr(cycle,7,4)
destring year, replace
g helper = 1
g zip = substr(physicaladdresspostalcode, 1,5)
destring zip, replace force
cd "$path/1_Input Files/TRI/"
merge m:1 zip using "zip_code_map_destr.dta"
keep if _merge ==3
drop _merge

bys fips year: egen n_cu_branches = sum(helper)

keep fips year n_cu_branches
duplicates drop

duplicates report fips year

rename fips county_fips
rename year year_foc
g year = year_foc-1

cd "$path/1_Input Files/County Controls/"
merge m:1 county_fips year using "county_population_controls.dta" , keepusing(population)
keep if _merge ==3
drop _merge

g cu_br_perkap = (n_cu_branches*1000)/population
drop year
rename year_foc year

sum cu_br_perkap
cd "$path/1_Input Files/NCUA/"
save `i'.dta, replace

}

cd "$path/1_Input Files/NCUA/"
use "2010.dta"
forvalues i = 2011(1)2021 {
append using `i'.dta
}

bys county_fips: egen mean_cu_percap = mean(cu_br_perkap)
keep county_fips mean_cu_percap
duplicates drop
sum mean_cu_percap, d

cd "$path"
save "1_Input Files/NCUA/cu_br_all.dta", replace


*** Unite data on bank branches and CU branches
import delimited "1_Input Files/SOD/SOD_NAS.csv", clear
keep year cert rssdid brnum stcntybr specgrp depsumbr charter
tab specgrp
rename stcntybr county_fips
g helper =1

bys county_fips year: egen n_cb_branches = sum(helper)

keep county_fips year n_cb_branches
duplicates drop

duplicates report county_fips year

drop if year<2010
drop if year>2021

tab year

rename year year_foc
g year = year_foc-1

cd "$path/1_Input Files/County Controls/"
merge m:1 county_fips year using "county_population_controls.dta" , keepusing(population)
keep if _merge ==3
drop _merge

g cb_br_perkap = (n_cb_branches*1000)/population
drop year
rename year_foc year

sum cb_br_perkap

bys county_fips: egen mean_cb_percap = mean(cb_br_perkap)
keep county_fips mean_cb_percap
duplicates drop
sum mean_cb_percap, d

cd "$path"
save "1_Input Files/NCUA/cb_br_all.dta", replace


*** Add CU data to main dataset
use "2_dta Files/stacked_sample.dta",clear
keep if main_sample==1

merge m:1 county_fips year using  "1_Input Files/SBA/cu_share_all.dta", keepusing(cu_share)
drop if _merge==2
drop _merge

merge m:1 county_fips   using  "1_Input Files/NCUA/cu_br_all.dta", keepusing(mean_cu_percap)
drop if _merge==2
drop _merge
replace mean_cu_percap = 0 if missing(mean_cu_percap)

merge m:1 county_fips   using  "1_Input Files/NCUA/cb_br_all.dta", keepusing(mean_cb_percap)
drop if _merge==2
drop _merge
replace mean_cb_percap = 0 if missing(mean_cb_percap)

g cu2cb_br = mean_cu_percap/(mean_cu_percap+mean_cb_percap)

global controls contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income
global triple_did post_treat_highov post_highov treat_highov post_treat treat post split_lendw_ea_pre

*** Panel A: Descriptives
g ind_CU = 1 if cu_share>0
replace ind_CU = 0 if missing(cu_share)
replace ind_CU = 0 if cu_share ==0

tabstat ind_CU cu_share mean_cu_percap mean_cb_percap cu2cb_br if main_sample==1, s(mean sd p10 p25 p50 p75 p90) col(s)


*** Add variable labels
label variable ind_CU           "CU 7(a) indicator"
label variable cu_share         "CU share (7a)"
label variable mean_cu_percap   "Mean CU per capita"
label variable mean_cb_percap   "Mean CB per capita"
label variable cu2cb_br         "Mean CU share"


*** Define variables
local varlist ///
    ind_CU ///
    cu_share ///
    mean_cu_percap ///
    mean_cb_percap ///
    cu2cb_br


*** Open Excel file
putexcel set "3_Output Files/TABLE_A4_PanelA.xlsx", replace

*** Write title and headers
putexcel A1 = "Credit union market characteristics"

putexcel A2 = "Variable" ///
         B2 = "Mean" ///
         C2 = "SD" ///
         D2 = "p10" ///
         E2 = "p25" ///
         F2 = "p50" ///
         G2 = "p75" ///
         H2 = "p90"


*** Export summary statistics
local row = 3

foreach v of local varlist {

    quietly summarize `v' if main_sample == 1, detail

    local mean = r(mean)
    local sd   = r(sd)
    local p10  = r(p10)
    local p25  = r(p25)
    local p50  = r(p50)
    local p75  = r(p75)
    local p90  = r(p90)

    local lab : variable label `v'
    if "`lab'" == "" local lab "`v'"

    putexcel A`row' = "`lab'" ///
             B`row' = `mean' ///
             C`row' = `sd' ///
             D`row' = `p10' ///
             E`row' = `p25' ///
             F`row' = `p50' ///
             G`row' = `p75' ///
             H`row' = `p90'

    local row = `row' + 1
}


*** Format the table
local lastrow = `row' - 1

putexcel A1:H1, bold
putexcel A2:H2, bold border(top)
putexcel A2:H2, border(bottom)
putexcel A`lastrow':H`lastrow', border(bottom)

putexcel B3:H`lastrow', nformat("0.000")

putexcel A3:A`lastrow', left italic
putexcel A1:H`lastrow', font("Times New Roman", 10)

putexcel B3:H`lastrow', hcenter
putexcel B2:H2, hcenter
********************************************************************************


*** Tests
eststo clear
eststo m1: reghdfe f_caarel2population $triple_did $controls if cu_share ==0 | cu_share==., absorb(county_fips#group_id group_id#year) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'
test post_treat_highov+post_treat = 0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local Specification "SBA 90", replace
quietly estadd local ftest "`p_val'", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

quietly summarize mean_cu_percap, detail
local p90 = r(p90)

eststo m2: reghdfe f_caarel2population $triple_did $controls if mean_cu_percap <= `p90' , absorb(county_fips#group_id group_id#year) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'
test post_treat_highov+post_treat = 0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local Specification "Branch 90", replace
quietly estadd local ftest "`p_val'", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

quietly summarize cu2cb_br, detail
local p90 = r(p90)

eststo m3: reghdfe f_caarel2population $triple_did $controls if cu2cb_br <= `p90' , absorb(county_fips#group_id group_id#year) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'
test post_treat_highov+post_treat = 0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local Specification "Rel 90 ", replace
quietly estadd local ftest "`p_val'", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m4: reghdfe f_caarel2population $triple_did $controls if mean_cb_percap>=mean_cu_percap , absorb(county_fips#group_id group_id#year) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'
test post_treat_highov+post_treat = 0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local Specification "CU>CB", replace
quietly estadd local ftest "`p_val'", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m5: reghdfe f_totalcorrloans2population $triple_did $controls if cu_share ==0 | cu_share==., absorb(county_fips#group_id group_id#year) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'
test post_treat_highov+post_treat = 0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local Specification "SBA 90", replace
quietly estadd local ftest "`p_val'", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

quietly summarize mean_cu_percap, detail
local p90 = r(p90)

eststo m6: reghdfe f_totalcorrloans2population $triple_did $controls if mean_cu_percap <= `p90' , absorb(county_fips#group_id group_id#year) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'
test post_treat_highov+post_treat = 0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local Specification "Branch 90", replace
quietly estadd local ftest "`p_val'", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

quietly summarize cu2cb_br, detail
local p90 = r(p90)

eststo m7: reghdfe f_totalcorrloans2population $triple_did $controls if cu2cb_br <= `p90' , absorb(county_fips#group_id group_id#year) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'
test post_treat_highov+post_treat = 0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local Specification "Rel 90 ", replace
quietly estadd local ftest "`p_val'", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m8: reghdfe f_totalcorrloans2population $triple_did $controls if mean_cb_percap>=mean_cu_percap , absorb(county_fips#group_id group_id#year) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'
test post_treat_highov+post_treat = 0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local Specification "CU>CB", replace
quietly estadd local ftest "`p_val'", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

label var post_treat "(1) Nonattain"
label var post_treat_highov  "(2) Nonattain x High Oversight"

esttab  m* , nonotes  b(3) title("Emissions per Capita - Bank Enforcement") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (1) + (2)" "F-Test: Sum = 0" "Specification" "Control Variabes" "Cohort x County FE" "Cohort x Year FE"  "Clustering" "Observations" "R-squared") ) order(post_treat post_treat_highov) keep(post_treat post_treat_highov) noomitted

esttab  m* using "3_Output Files/TABLE_A4.csv", scsv replace  nonotes  b(3) title("Emissions per Capita - Bank Enforcement") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (1) + (2)" "F-Test: Sum = 0" "Specification" "Control Variabes" "Cohort x County FE" "Cohort x Year FE"  "Clustering" "Observations" "R-squared") ) order(post_treat post_treat_highov) keep(post_treat post_treat_highov) noomitted
********************************************************************************



********************************************************************************
*** Table A.5: Association between county-level environmental enforcement and bank regulatory oversight
********************************************************************************
use "2_dta Files/stacked_sample.dta",clear

keep county_fips year sev_ea_lendw  overall_nas contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income
duplicates drop

*** Tests
eststo clear
pwcorr overall_nas sev_ea_lendw, sig

eststo m1: reghdfe overall_nas sev_ea_lendw contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income, noabsorb vce(cluster county_fips)
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "NO", replace
quietly estadd local gyearFE "NO", replace

eststo m2: reghdfe overall_nas sev_ea_lendw contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income, absorb(year) vce(cluster county_fips)
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "NO", replace
quietly estadd local gyearFE "YES", replace

eststo m3: reghdfe overall_nas sev_ea_lendw contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income, absorb(year county_fips) vce(cluster county_fips)
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace

label var overall_nas "NAS = 1"
label var sev_ea_lendw "Bank Regulatory Oversight"
esttab  m* , nonotes  b(3) title("Regulatory Overlap") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(gcountyFE gyearFE N r2, fmt(0 0  %12.0fc %12.3fc)  label("County FE" "Year FE"  "Observations" "R-squared") ) noomitted

esttab  m* using "3_Output Files/TABLE_A5.csv",  scsv replace nonotes  b(3) title("Regulatory Overlap") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(gcountyFE gyearFE N r2, fmt(0 0  %12.0fc %12.3fc)  label("County FE" "Year FE"  "Observations" "R-squared") ) noomitted
********************************************************************************



********************************************************************************
*** Table A.6: SEA Characteristics and Ex-ante Capitalization
********************************************************************************

*** Import Output from textual analysis of SEA content (see detailed description in OA.8.)
import excel "0_Raw Data/Bank Enforcement/SEAs_Regulators_v7.xlsx", firstrow clear

keep ea_id nm_lgl cert rssdid year enforcement_type  prim_fed_reg ///
api_topic_capitalization api_topic_loan_portfolio_quality api_topic_lending_practices api_topic_risk_management api_topic_internal_controls api_topic_bsa_aml_compliance api_topic_governance_management api_topic_liquidity_funding api_topic_other ///
api_fundamental_solvency_risk_sc api_nonfundamental_compliance_co api_issue_orientation api_lending_constraint_score
keep if api_issue_orientation !=""

tab api_fundamental_solvency_risk_sc

g ind_orient = 1 if api_issue_orientation != "nonfundamental"
g ind_fund = 1 if api_fundamental_solvency_risk_sc >3
g score_lend_cons4 = api_topic_capitalization + api_topic_loan_portfolio_quality+api_topic_lending_practices+api_topic_liquidity_funding
g score_chatgpt = api_lending_constraint_score
g sum_topics = api_topic_capitalization+api_topic_loan_portfolio_quality+ api_topic_lending_practices+ api_topic_risk_management +api_topic_internal_controls+ api_topic_bsa_aml_compliance+ api_topic_governance_management+ api_topic_liquidity_funding+ api_topic_other
sum sum_topics, d
g ind_broad = 1 if sum_topics>=6
g funda_share = score_lend_cons4/sum_topics
sum funda_share, d
g severity_score = 3 if enforcement_type =="prompt corrective action"
replace severity_score = 2 if enforcement_type =="cease and desist"
replace severity_score = 1 if enforcement_type =="formal agreement/consent order"

tab api_lending_constraint_score
g ind_lend_con = 1 if api_lending_constraint_score>3
g ind_lend_con_v2 = 1 if api_lending_constraint_score>4

foreach var in ind_orient ind_fund score_lend_cons4 score_chatgpt ind_broad severity_score ind_lend_con ind_lend_con_v2{
	replace `var' = 0 if missing(`var')
}

sum ind_orient ind_fund score_lend_cons4 score_chatgpt
tab score_lend_cons4 score_chatgpt

save  "1_Input Files/Bank Enforcement/SEAs_Regulators_addvars.dta", replace
********************************************************************************

********************************************************************************
use "1_Input Files/Bank Enforcement/EA_all.dta", clear

*** Add improvement data
merge 1:1 ea_id using "1_Input Files/Bank Enforcement/SEAs_Regulators_addvars.dta", keepusing(ind_orient ind_fund score_lend_cons4 score_chatgpt funda_share ind_broad severity_score ind_lend_con ind_lend_con_v2)
keep if _merge == 3
drop _merge

foreach var in ind_orient ind_fund score_lend_cons4 score_chatgpt funda_share ind_broad severity_score  ind_lend_con ind_lend_con_v2{
	replace `var' = 0 if missing(`var')
}

save "1_Input Files/Bank Enforcement/EA_all_addvars_SEAclass.dta", replace
********************************************************************************


********************************************************************************
use "1_Input Files/Bank Enforcement/EA_all.dta", clear

*** Add SEA classification data
merge 1:1 ea_id using "1_Input Files/Bank Enforcement/EA_all_addvars_SEAclass.dta", keepusing(ind_orient ind_fund score_lend_cons4 score_chatgpt funda_share ind_broad severity_score ind_lend_con ind_lend_con_v2)
drop if _merge==2
drop _merge

foreach var in ind_orient ind_fund score_lend_cons4 score_chatgpt funda_share ind_broad severity_score ind_lend_con ind_lend_con_v2{
	replace `var' = 0 if missing(`var')
}

********************************************************************************
drop year
expand end_year - start_year + 1
sort ea_id rssdid start_year end_year
bys ea_id (rssdid start_year end_year): g obs = (_n-1)
g year = start_year + obs

*** Keep only maximum of 10 years for a severe EA to remove rare outliers (47 bank-years eliminated)
keep if year <=start_year+9

foreach var in ind_orient ind_fund score_lend_cons4 score_chatgpt funda_share ind_broad severity_score ind_lend_con ind_lend_con_v2{
	rename `var' `var'_t
	bys rssdid year: egen `var' = max(`var'_t)
	drop `var'_t
}

keep rssdid year ind_orient ind_fund score_lend_cons4 score_chatgpt funda_share ind_broad severity_score ind_lend_con ind_lend_con_v2
duplicates drop
duplicates report rssdid year
*** No duplicates remaining
*** bank-year panel indicating bank-years subject to severe enforcement actions including SEA classification
save "1_Input Files/Bank Enforcement/EA_all_addvars_SEAclass_formerge.dta", replace
********************************************************************************

***Aggregation to County level
use "1_Input Files/SBL Data/bank_county_lendw_map.dta", clear

merge m:1 rssdid year using "1_Input Files/Bank Enforcement/EA_all_addvars_SEAclass_formerge.dta"
drop if _merge == 2
drop _merge

foreach var in ind_orient ind_fund score_lend_cons4 score_chatgpt funda_share ind_broad severity_score ind_lend_con ind_lend_con_v2{
	replace `var' = 0 if missing(`var')
}

foreach var in ind_orient ind_fund score_lend_cons4 score_chatgpt funda_share ind_broad severity_score ind_lend_con ind_lend_con_v2{

g `var'_t = `var'*l_lending_weight
bys county_fips year: egen `var'_lw = sum( `var'_t )
drop  `var'_t

}

keep county_fips year ind_orient_lw ind_fund_lw score_lend_cons4_lw score_chatgpt_lw funda_share_lw ind_broad_lw severity_score_lw ind_lend_con_lw ind_lend_con_v2_lw
duplicates drop
duplicates report county_fips year
g county_fips_int = county_fips

save "1_Input Files/Bank Enforcement/EA_county_addvars_SEAclass.dta", replace
********************************************************************************



********************************************************************************

*** Add to main dataset 
use "2_dta Files/stacked_sample.dta",clear
global controls contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income
global triple_did post_treat_highov post_highov treat_highov post_treat treat post split_lendw_ea_pre

keep if main_sample==1

merge m:1 county_fips year using "1_Input Files/Bank Enforcement/EA_county_addvars_SEAclass.dta", keepusing(ind_orient_lw ind_fund_lw score_lend_cons4_lw score_chatgpt_lw funda_share_lw ind_broad_lw severity_score_lw ind_lend_con_lw ind_lend_con_v2_lw)
drop if _merge ==2
drop _merge

g helper_lendw = sev_ea_lendw if overall_event_time< 0
bys id_new : egen m_helper_lendw = sum(helper_lendw)
sum m_helper_lendw, d
drop helper

foreach var in ind_fund_lw ind_orient_lw score_lend_cons4_lw score_chatgpt_lw funda_share_lw ind_broad_lw severity_score_lw ind_lend_con_lw ind_lend_con_v2_lw{
	g helper = `var' if overall_event_time<0
	bys id_new : egen m_`var' = sum(helper)
	g fraction = m_`var'/m_helper_lendw
	replace fraction = 0 if m_helper_lendw == 0
	bys group_id split_lendw_ea_pre: egen ventiles=xtile(fraction), n(20)
	g split_`var'_25 = 1 if ventiles>=16
	g split_`var'_50 = 1 if ventiles>=11
	replace split_`var'_25 = 0 if missing(split_`var'_25)
	replace split_`var'_25 = 0 if split_lendw_ea_pre ==0
	replace split_`var'_50 = 0 if missing(split_`var'_50)
	replace split_`var'_50 = 0 if split_lendw_ea_pre ==0
	drop fraction helper ventiles m_`var'

}

*** Tier1 splits
g helper = pre_hight1_lendw if overall_event_time< 0
bys id_new : egen m_pre_hight1_lendw = sum(helper)
g fraction = m_pre_hight1_lendw/m_helper_lendw
replace fraction = 0 if m_helper_lendw == 0

bys group_id split_lendw_ea_pre: egen ventiles=xtile(fraction), n(20)
g split_pre_hight1_lendw_25 = 1 if ventiles>=16
replace split_pre_hight1_lendw_25 = 0 if missing(split_pre_hight1_lendw_25)
replace split_pre_hight1_lendw_25 = 0 if split_lendw_ea_pre ==0
g split_pre_hight1_lendw_50 = 1 if ventiles>=11
replace split_pre_hight1_lendw_50 = 0 if missing(split_pre_hight1_lendw_50)
replace split_pre_hight1_lendw_50 = 0 if split_lendw_ea_pre ==0
drop fraction helper ventiles m_pre_hight1_lendw

*** Bifurcation using different combinations of cutoffs for the robustness table
g post_treat_highov_fund_t1_1 = post_treat_highov if    split_ind_fund_lw_25 ==1 & split_pre_hight1_lendw_25==1
replace  post_treat_highov_fund_t1_1 = 0 if missing(post_treat_highov_fund_t1_1)

g post_treat_highov_fund_nt1_1 = post_treat_highov if    split_ind_fund_lw_25 ==1 & split_pre_hight1_lendw_25 ==0
replace  post_treat_highov_fund_nt1_1 = 0 if missing(post_treat_highov_fund_nt1_1)

g post_treat_highov_nfund_t1_1 = post_treat_highov if    split_ind_fund_lw_25 ==0 & split_pre_hight1_lendw_25 ==1
replace  post_treat_highov_nfund_t1_1 = 0 if missing(post_treat_highov_nfund_t1_1)

g post_treat_highov_nfund_nt1_1 = post_treat_highov if    split_ind_fund_lw_25 ==0 & split_pre_hight1_lendw_25 ==0
replace  post_treat_highov_nfund_nt1_1 = 0 if missing(post_treat_highov_nfund_nt1_1)

g post_treat_highov_fund_t1_2 = post_treat_highov if    split_ind_fund_lw_50 ==1 & split_pre_hight1_lendw_25==1
replace  post_treat_highov_fund_t1_2 = 0 if missing(post_treat_highov_fund_t1_2)

g post_treat_highov_fund_nt1_2 = post_treat_highov if    split_ind_fund_lw_50 ==1 & split_pre_hight1_lendw_25 ==0
replace  post_treat_highov_fund_nt1_2 = 0 if missing(post_treat_highov_fund_nt1_2)

g post_treat_highov_nfund_t1_2 = post_treat_highov if    split_ind_fund_lw_50 ==0 & split_pre_hight1_lendw_25 ==1
replace  post_treat_highov_nfund_t1_2 = 0 if missing(post_treat_highov_nfund_t1_2)

g post_treat_highov_nfund_nt1_2 = post_treat_highov if    split_ind_fund_lw_50 ==0 & split_pre_hight1_lendw_25 ==0
replace  post_treat_highov_nfund_nt1_2 = 0 if missing(post_treat_highov_nfund_nt1_2)

g post_treat_highov_fund_t1_3 = post_treat_highov if    split_ind_fund_lw_25 ==1 & split_pre_hight1_lendw_50==1
replace  post_treat_highov_fund_t1_3 = 0 if missing(post_treat_highov_fund_t1_3)

g post_treat_highov_fund_nt1_3 = post_treat_highov if    split_ind_fund_lw_25 ==1 & split_pre_hight1_lendw_50 ==0
replace  post_treat_highov_fund_nt1_3 = 0 if missing(post_treat_highov_fund_nt1_3)

g post_treat_highov_nfund_t1_3 = post_treat_highov if    split_ind_fund_lw_25 ==0 & split_pre_hight1_lendw_50 ==1
replace  post_treat_highov_nfund_t1_3 = 0 if missing(post_treat_highov_nfund_t1_3)

g post_treat_highov_nfund_nt1_3 = post_treat_highov if    split_ind_fund_lw_25 ==0 & split_pre_hight1_lendw_50 ==0
replace  post_treat_highov_nfund_nt1_3 = 0 if missing(post_treat_highov_nfund_nt1_3)

g post_treat_highov_fund_t1_4 = post_treat_highov if    split_ind_fund_lw_50 ==1 & split_pre_hight1_lendw_50==1
replace  post_treat_highov_fund_t1_4 = 0 if missing(post_treat_highov_fund_t1_4)

g post_treat_highov_fund_nt1_4 = post_treat_highov if    split_ind_fund_lw_50 ==1 & split_pre_hight1_lendw_50 ==0
replace  post_treat_highov_fund_nt1_4 = 0 if missing(post_treat_highov_fund_nt1_4)

g post_treat_highov_nfund_t1_4 = post_treat_highov if    split_ind_fund_lw_50 ==0 & split_pre_hight1_lendw_50 ==1
replace  post_treat_highov_nfund_t1_4 = 0 if missing(post_treat_highov_nfund_t1_4)

g post_treat_highov_nfund_nt1_4 = post_treat_highov if    split_ind_fund_lw_50 ==0 & split_pre_hight1_lendw_50 ==0
replace  post_treat_highov_nfund_nt1_4 = 0 if missing(post_treat_highov_nfund_nt1_4)

*** Tests
eststo clear

*** 25/25
eststo m1: reghdfe f_caarel2population post_treat_highov_fund_t1_1 post_treat_highov_fund_nt1_1 post_treat_highov_nfund_t1_1 post_treat_highov_nfund_nt1_1       post_treat_highov post_treat  post_highov treat_highov treat post split_lendw_ea_pre $controls,  absorb(county_fips#group_id  year#group_id ) vce(cluster county_fips#group_id )

local sum = round( _b[post_treat_highov_fund_t1] - _b[post_treat_highov_fund_nt1], .001)
quietly estadd local coefsum1 "`sum'", replace
test post_treat_highov_fund_t1 = post_treat_highov_fund_nt1
local p_val = round(r(p), .001)
quietly estadd local ftest1 "`p_val'", replace

local sum = round( _b[post_treat_highov_nfund_t1] - _b[post_treat_highov_nfund_nt1], .001)
quietly estadd local coefsum2 "`sum'", replace
test post_treat_highov_nfund_t1 = post_treat_highov_nfund_nt1
local p_val = round(r(p), .001)
quietly estadd local ftest2 "`p_val'", replace

local sum = round( _b[post_treat_highov_fund_nt1] - _b[post_treat_highov_nfund_nt1], .001)
quietly estadd local coefsum3 "`sum'", replace
test post_treat_highov_fund_nt1 = post_treat_highov_nfund_nt1
local p_val = round(r(p), .001)
quietly estadd local ftest3 "`p_val'", replace

local sum = round( _b[post_treat_highov_fund_t1] - _b[post_treat_highov_nfund_t1], .001)
quietly estadd local coefsum4 "`sum'", replace
test post_treat_highov_fund_t1 = post_treat_highov_nfund_t1
local p_val = round(r(p), .001)
quietly estadd local ftest4 "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_fund_nt1], .001)
quietly estadd local coefsum5 "`sum'", replace
test post_treat_highov_fund_nt1+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest5 "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_fund_t1], .001)
quietly estadd local coefsum6 "`sum'", replace
test post_treat_highov_fund_t1+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest6 "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_nfund_nt1], .001)
quietly estadd local coefsum7 "`sum'", replace
test post_treat_highov_nfund_nt1+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest7 "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_nfund_t1], .001)
quietly estadd local coefsum8 "`sum'", replace
test post_treat_highov_nfund_t1+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest8 "`p_val'", replace

quietly estadd local Specification "25/25", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

*** 25/50
eststo m2: reghdfe f_caarel2population post_treat_highov_fund_t1_2 post_treat_highov_fund_nt1_2 post_treat_highov_nfund_t1_2 post_treat_highov_nfund_nt1_2        post_treat_highov post_treat  post_highov treat_highov treat post split_lendw_ea_pre $controls,  absorb(county_fips#group_id  year#group_id ) vce(cluster county_fips#group_id )

local sum = round( _b[post_treat_highov_fund_t1] - _b[post_treat_highov_fund_nt1], .001)
quietly estadd local coefsum1 "`sum'", replace
test post_treat_highov_fund_t1 = post_treat_highov_fund_nt1
local p_val = round(r(p), .001)
quietly estadd local ftest1 "`p_val'", replace

local sum = round( _b[post_treat_highov_nfund_t1] - _b[post_treat_highov_nfund_nt1], .001)
quietly estadd local coefsum2 "`sum'", replace
test post_treat_highov_nfund_t1 = post_treat_highov_nfund_nt1
local p_val = round(r(p), .001)
quietly estadd local ftest2 "`p_val'", replace

local sum = round( _b[post_treat_highov_fund_nt1] - _b[post_treat_highov_nfund_nt1], .001)
quietly estadd local coefsum3 "`sum'", replace
test post_treat_highov_fund_nt1 = post_treat_highov_nfund_nt1
local p_val = round(r(p), .001)
quietly estadd local ftest3 "`p_val'", replace

local sum = round( _b[post_treat_highov_fund_t1] - _b[post_treat_highov_nfund_t1], .001)
quietly estadd local coefsum4 "`sum'", replace
test post_treat_highov_fund_t1 = post_treat_highov_nfund_t1
local p_val = round(r(p), .001)
quietly estadd local ftest4 "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_fund_nt1], .001)
quietly estadd local coefsum5 "`sum'", replace
test post_treat_highov_fund_nt1+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest5 "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_fund_t1], .001)
quietly estadd local coefsum6 "`sum'", replace
test post_treat_highov_fund_t1+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest6 "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_nfund_nt1], .001)
quietly estadd local coefsum7 "`sum'", replace
test post_treat_highov_nfund_nt1+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest7 "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_nfund_t1], .001)
quietly estadd local coefsum8 "`sum'", replace
test post_treat_highov_nfund_t1+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest8 "`p_val'", replace

quietly estadd local Specification "50/25", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

*** 50/25
eststo m3: reghdfe f_caarel2population post_treat_highov_fund_t1_3 post_treat_highov_fund_nt1_3 post_treat_highov_nfund_t1_3 post_treat_highov_nfund_nt1_3        post_treat_highov post_treat  post_highov treat_highov treat post split_lendw_ea_pre $controls,  absorb(county_fips#group_id  year#group_id ) vce(cluster county_fips#group_id )

local sum = round( _b[post_treat_highov_fund_t1] - _b[post_treat_highov_fund_nt1], .001)
quietly estadd local coefsum1 "`sum'", replace
test post_treat_highov_fund_t1 = post_treat_highov_fund_nt1
local p_val = round(r(p), .001)
quietly estadd local ftest1 "`p_val'", replace

local sum = round( _b[post_treat_highov_nfund_t1] - _b[post_treat_highov_nfund_nt1], .001)
quietly estadd local coefsum2 "`sum'", replace
test post_treat_highov_nfund_t1 = post_treat_highov_nfund_nt1
local p_val = round(r(p), .001)
quietly estadd local ftest2 "`p_val'", replace

local sum = round( _b[post_treat_highov_fund_nt1] - _b[post_treat_highov_nfund_nt1], .001)
quietly estadd local coefsum3 "`sum'", replace
test post_treat_highov_fund_nt1 = post_treat_highov_nfund_nt1
local p_val = round(r(p), .001)
quietly estadd local ftest3 "`p_val'", replace

local sum = round( _b[post_treat_highov_fund_t1] - _b[post_treat_highov_nfund_t1], .001)
quietly estadd local coefsum4 "`sum'", replace
test post_treat_highov_fund_t1 = post_treat_highov_nfund_t1
local p_val = round(r(p), .001)
quietly estadd local ftest4 "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_fund_nt1], .001)
quietly estadd local coefsum5 "`sum'", replace
test post_treat_highov_fund_nt1+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest5 "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_fund_t1], .001)
quietly estadd local coefsum6 "`sum'", replace
test post_treat_highov_fund_t1+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest6 "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_nfund_nt1], .001)
quietly estadd local coefsum7 "`sum'", replace
test post_treat_highov_nfund_nt1+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest7 "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_nfund_t1], .001)
quietly estadd local coefsum8 "`sum'", replace
test post_treat_highov_nfund_t1+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest8 "`p_val'", replace

quietly estadd local Specification "25/50", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

*** 50/50
eststo m4: reghdfe f_caarel2population post_treat_highov_fund_t1_4 post_treat_highov_fund_nt1_4 post_treat_highov_nfund_t1_4 post_treat_highov_nfund_nt1_4        post_treat_highov post_treat  post_highov treat_highov treat post split_lendw_ea_pre $controls,  absorb(county_fips#group_id  year#group_id ) vce(cluster county_fips#group_id )

local sum = round( _b[post_treat_highov_fund_t1] - _b[post_treat_highov_fund_nt1], .001)
quietly estadd local coefsum1 "`sum'", replace
test post_treat_highov_fund_t1 = post_treat_highov_fund_nt1
local p_val = round(r(p), .001)
quietly estadd local ftest1 "`p_val'", replace

local sum = round( _b[post_treat_highov_nfund_t1] - _b[post_treat_highov_nfund_nt1], .001)
quietly estadd local coefsum2 "`sum'", replace
test post_treat_highov_nfund_t1 = post_treat_highov_nfund_nt1
local p_val = round(r(p), .001)
quietly estadd local ftest2 "`p_val'", replace

local sum = round( _b[post_treat_highov_fund_nt1] - _b[post_treat_highov_nfund_nt1], .001)
quietly estadd local coefsum3 "`sum'", replace
test post_treat_highov_fund_nt1 = post_treat_highov_nfund_nt1
local p_val = round(r(p), .001)
quietly estadd local ftest3 "`p_val'", replace

local sum = round( _b[post_treat_highov_fund_t1] - _b[post_treat_highov_nfund_t1], .001)
quietly estadd local coefsum4 "`sum'", replace
test post_treat_highov_fund_t1 = post_treat_highov_nfund_t1
local p_val = round(r(p), .001)
quietly estadd local ftest4 "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_fund_nt1], .001)
quietly estadd local coefsum5 "`sum'", replace
test post_treat_highov_fund_nt1+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest5 "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_fund_t1], .001)
quietly estadd local coefsum6 "`sum'", replace
test post_treat_highov_fund_t1+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest6 "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_nfund_nt1], .001)
quietly estadd local coefsum7 "`sum'", replace
test post_treat_highov_nfund_nt1+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest7 "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_nfund_t1], .001)
quietly estadd local coefsum8 "`sum'", replace
test post_treat_highov_nfund_t1+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest8 "`p_val'", replace


quietly estadd local Specification "50/50", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

label var post_treat "(1) Nonattain"
label var post_treat_highov_fund_nt1_1 "(2) Nonattain x High Oversight - Funda & Low T1"
label var post_treat_highov_fund_t1_1 "(3) Nonattain x High Oversight - Funda & High T1"

label var post_treat_highov_nfund_nt1_1 "(4) Nonattain x High Oversight - Non Funda & Low T1"
label var post_treat_highov_nfund_t1_1 "(5) Nonattain x High Oversight - Non Funda & High T1"

esttab  m* , nonotes  b(3) title("Bank Enforcement Heterogeneity") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum1 ftest1 coefsum2 ftest2 coefsum3 ftest3 coefsum4 ftest4 coefsum5 ftest5 coefsum6 ftest6 coefsum7 ftest7 coefsum8 ftest8 Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (3)-(2)" "F-Test: Diff. = 0" ///
 "Coefficients (5)-(4)" "F-Test: Diff. = 0"  ///
"Coefficients (2)-(4)" "F-Test: Diff. = 0" ///
"Coefficients (3)-(5)" "F-Test: Diff. = 0" ///
"Coefficients (1)+(2)" "F-Test: Sum = 0" ///
"Coefficients (1)+(3)" "F-Test: Sum = 0" ///
"Coefficients (1)+(4)" "F-Test: Sum = 0" ///
"Coefficients (1)+(5)" "F-Test: Sum = 0" ///
"Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE" "Clustering" "Observations" "R-squared") ) ///
order(post_treat post_treat_highov_fund_nt1_1 post_treat_highov_fund_t1_1 post_treat_highov_nfund_nt1_1 post_treat_highov_nfund_t1_1 ///
post_treat_highov_fund_nt1_2 post_treat_highov_fund_t1_2 post_treat_highov_nfund_nt1_2 post_treat_highov_nfund_t1_2 ///
post_treat_highov_fund_nt1_3 post_treat_highov_fund_t1_3 post_treat_highov_nfund_nt1_3 post_treat_highov_nfund_t1_3 ///
post_treat_highov_fund_nt1_4 post_treat_highov_fund_t1_4 post_treat_highov_nfund_nt1_4 post_treat_highov_nfund_t1_4) ///
keep(post_treat post_treat_highov_fund_nt1_1 post_treat_highov_fund_t1_1 post_treat_highov_nfund_nt1_1 post_treat_highov_nfund_t1_1 ///
post_treat_highov_fund_nt1_2 post_treat_highov_fund_t1_2 post_treat_highov_nfund_nt1_2 post_treat_highov_nfund_t1_2 ///
post_treat_highov_fund_nt1_3 post_treat_highov_fund_t1_3 post_treat_highov_nfund_nt1_3 post_treat_highov_nfund_t1_3 ///
post_treat_highov_fund_nt1_4 post_treat_highov_fund_t1_4 post_treat_highov_nfund_nt1_4 post_treat_highov_nfund_t1_4) noomitted

esttab  m* using "3_Output Files/TABLE_A6.csv", scsv replace  nonotes  b(3) title("Bank Enforcement Heterogeneity") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum1 ftest1 coefsum2 ftest2 coefsum3 ftest3 coefsum4 ftest4 coefsum5 ftest5 coefsum6 ftest6 coefsum7 ftest7 coefsum8 ftest8 Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (3)-(2)" "F-Test: Diff. = 0" ///
 "Coefficients (5)-(4)" "F-Test: Diff. = 0"  ///
"Coefficients (2)-(4)" "F-Test: Diff. = 0" ///
"Coefficients (3)-(5)" "F-Test: Diff. = 0" ///
"Coefficients (1)+(2)" "F-Test: Sum = 0" ///
"Coefficients (1)+(3)" "F-Test: Sum = 0" ///
"Coefficients (1)+(4)" "F-Test: Sum = 0" ///
"Coefficients (1)+(5)" "F-Test: Sum = 0" ///
"Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE" "Clustering" "Observations" "R-squared") ) ///
order(post_treat post_treat_highov_fund_nt1_1 post_treat_highov_fund_t1_1 post_treat_highov_nfund_nt1_1 post_treat_highov_nfund_t1_1 ///
post_treat_highov_fund_nt1_2 post_treat_highov_fund_t1_2 post_treat_highov_nfund_nt1_2 post_treat_highov_nfund_t1_2 ///
post_treat_highov_fund_nt1_3 post_treat_highov_fund_t1_3 post_treat_highov_nfund_nt1_3 post_treat_highov_nfund_t1_3 ///
post_treat_highov_fund_nt1_4 post_treat_highov_fund_t1_4 post_treat_highov_nfund_nt1_4 post_treat_highov_nfund_t1_4) ///
keep(post_treat post_treat_highov_fund_nt1_1 post_treat_highov_fund_t1_1 post_treat_highov_nfund_nt1_1 post_treat_highov_nfund_t1_1 ///
post_treat_highov_fund_nt1_2 post_treat_highov_fund_t1_2 post_treat_highov_nfund_nt1_2 post_treat_highov_nfund_t1_2 ///
post_treat_highov_fund_nt1_3 post_treat_highov_fund_t1_3 post_treat_highov_nfund_nt1_3 post_treat_highov_nfund_t1_3 ///
post_treat_highov_fund_nt1_4 post_treat_highov_fund_t1_4 post_treat_highov_nfund_nt1_4 post_treat_highov_nfund_t1_4) noomitted

********************************************************************************
*** Panel A: SEA-level Descriptives
********************************************************************************

use "1_Input Files/Bank Enforcement/EA_all_impr.dta" , clear
merge 1:1 ea_id using "1_Input Files/Bank Enforcement/SEAs_Regulators_addvars.dta", keepusing(api_topic_capitalization api_topic_loan_portfolio_quality api_topic_lending_practices api_topic_liquidity_funding api_topic_risk_management api_topic_internal_controls api_topic_bsa_aml_compliance api_topic_governance_management api_topic_other api_fundamental_solvency_risk_sc ind_lend_con  api_lending_constraint_score ind_fund)
drop if _merge !=3
drop _merge

sum lag_tier1
tabstat lag_tier1, s(mean p25 p50 p75)

tabstat lag_tier1 if ind_hight1_pre_med==1, s(mean min p25 p50 p75 max)
tabstat lag_tier1 if ind_hight1_pre_med==0, s(mean min p25 p50 p75 max)

count if lag_tier1 >0.142
count if lag_tier1 >0.166
di 100/732
di 163/732


*** Add variable labels
label variable api_lending_constraint_score           "Score Lending constraint"
label variable api_fundamental_solvency_risk_sc       "Score Fundamental solvency risk"
label variable api_topic_capitalization               "Ind Capitalization"
label variable api_topic_loan_portfolio_quality       "Ind Loan portfolio quality"
label variable api_topic_lending_practices            "Ind Lending practices"
label variable api_topic_risk_management              "Ind Risk management"
label variable api_topic_internal_controls            "Ind Internal controls"
label variable api_topic_bsa_aml_compliance           "Ind BSA/AML compliance"
label variable api_topic_governance_management        "Ind Governance and management"
label variable api_topic_liquidity_funding            "Ind Liquidity and funding"
label variable api_topic_other                        "Ind Other topics"
label variable ind_fund                       			"Ind Fundamentals"
label variable ind_lend_con                     	 "Ind High Lending Constraint"


*** Descriptive comparison by Tier 1 group
*** Define variables
local varlist ///
    api_topic_capitalization ///
    api_topic_loan_portfolio_quality ///
    api_topic_lending_practices ///
    api_topic_liquidity_funding ///
    api_topic_risk_management ///
    api_topic_internal_controls ///
    api_topic_bsa_aml_compliance ///
    api_topic_governance_management ///
    api_topic_other ///
    api_fundamental_solvency_risk_sc ///
    ind_fund ///

*** Open Excel file
putexcel set "3_Output Files/TABLE_A6_PanelA.xlsx", replace

*** Write title and headers
putexcel A1 = "Descriptive comparison by Tier 1 group"

putexcel A2 = "Variable" ///
		 B2 = "Overall" ///
		 C2 = "Low Tier 1" ///
         D2 = "High Tier 1" ///
         E2 = "Difference" ///
         F2 = "p-value"

*** Run t-tests and export results
local row = 3

foreach v of local varlist {

	*** Overall
    quietly summarize `v', detail
    local mean_all = r(mean)

    quietly ttest `v', by(ind_hight1_pre_med)

    local lab : variable label `v'
    if "`lab'" == "" local lab "`v'"

    *** By Stata convention:
    *** r(mu_1) = group with lower value of ind_hight1_pre_med = 0 (Low T1)
    *** r(mu_2) = group with higher value of ind_hight1_pre_med = 1 (High T1)

	local low  = r(mu_1)
    local high = r(mu_2)
    local diff = `high' - `low'
    local p    = r(p)

    putexcel A`row' = "`lab'" ///
             B`row' = `mean_all' ///
			 C`row' = `low' ///
             D`row' = `high' ///
             E`row' = `diff' ///
             F`row' = `p'

    local row = `row' + 1
}

*** Format the table
putexcel A1:F1, bold
putexcel A2:F2, bold border(top)
putexcel A2:F2, border(bottom)
putexcel A13:F13, border(bottom)
putexcel B3:F`=`row'-1', nformat("0.00")
putexcel A4:A`=`row'-1', left
putexcel A1:F`=`row'-1', font("Times New Roman", 10)
putexcel B3:F3, hcenter
putexcel B4:F`=`row'-1', hcenter
********************************************************************************



********************************************************************************
*** Table A.7: Bank regulatory oversight, enforcement-level heterogeneity robustness
********************************************************************************

********************************************************************************
*** Table A.8: Bank regulatory oversight and enforcement-induced operational improvements
********************************************************************************

use "2_dta Files/stacked_sample.dta",clear

global controls contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income
global triple_did post_treat_highov post_highov treat_highov post_treat treat post split_lendw_ea_pre

keep if main_sample==1

g helper_lendw = sev_ea_lendw if overall_event_time< 0
bys id_new : egen m_helper_lendw = sum(helper_lendw)

drop helper

foreach var in imp_score_lendw  pre_hight1_lendw {
	g helper = `var' if overall_event_time< 0
	bys id_new : egen m_`var' = sum(helper)
	g fraction = m_`var'/m_helper_lendw
	replace fraction = 0 if m_helper_lendw == 0
	bys group_id split_lendw_ea_pre: egen ventiles=xtile(fraction), n(20)
	g split_`var'_25 = 1 if ventiles>=16
	replace split_`var'_25 = 0 if missing(split_`var'_25)
	replace split_`var'_25 = 0 if split_lendw_ea_pre ==0
	drop fraction helper ventiles m_`var'
}

*** Bifurcate dependent variable
g post_treat_highov_imp_t1 = post_treat_highov if   split_pre_hight1_lendw_25 ==1
replace  post_treat_highov_imp_t1 = 0 if missing(post_treat_highov_imp_t1)

g post_treat_highov_nimp_t1 = post_treat_highov if  split_pre_hight1_lendw_25 ==0
replace  post_treat_highov_nimp_t1 = 0 if missing(post_treat_highov_nimp_t1)
********************************************************************************


*** Add Bank Enforcement data
merge m:1 county_fips year using "1_Input Files/Bank Enforcement/EA_county_lendw.dta", keepusing(imp_score_2_lendw imp_emp_nonin_lendw imp_score_lendw_4y imp_score_lendw_2y  pre_hight1_lendw_4y pre_hight1_lendw_2y)
drop if _merge ==2
drop _merge

foreach var in imp_score_2_lendw imp_emp_nonin_lendw imp_score_lendw_4y imp_score_lendw_2y  pre_hight1_lendw_4y pre_hight1_lendw_2y{
	replace `var' = 0 if missing(`var')
}

foreach var in imp_score_2_lendw imp_emp_nonin_lendw imp_score_lendw_4y imp_score_lendw_2y  pre_hight1_lendw_4y pre_hight1_lendw_2y{
	g helper = `var' if overall_event_time< 0
	bys id_new : egen m_`var' = sum(helper)
	g fraction = m_`var'/m_helper_lendw
	replace fraction = 0 if m_helper_lendw == 0
	bys group_id split_lendw_ea_pre: egen ventiles=xtile(fraction), n(20)
	g split_`var'_25 = 1 if ventiles>=16
	replace split_`var'_25 = 0 if missing(split_`var'_25)
	replace split_`var'_25 = 0 if split_lendw_ea_pre ==0
	drop fraction helper ventiles m_`var'
}

*** Score based on 2 Dimensions
g post_treat_highov_sc2 = post_treat_highov if   split_imp_score_2_lendw_25  ==1
replace  post_treat_highov_sc2 = 0 if missing(post_treat_highov_sc2)

g post_treat_highov_nsc2 = post_treat_highov if  split_imp_score_2_lendw_25 ==0
replace  post_treat_highov_nsc2 = 0 if missing(post_treat_highov_nsc2)

*** Indicator based on 2 Dimensions
g post_treat_highov_ind2 = post_treat_highov if   split_imp_emp_nonin_lendw_25  ==1
replace  post_treat_highov_ind2 = 0 if missing(post_treat_highov_ind2)

g post_treat_highov_nind2 = post_treat_highov if  split_imp_emp_nonin_lendw_25 ==0
replace  post_treat_highov_nind2 = 0 if missing(post_treat_highov_nind2)

*** Score based on 3 Dimensions
g post_treat_highov_imp = post_treat_highov if   split_imp_score_lendw_25 ==1
replace  post_treat_highov_imp = 0 if missing(post_treat_highov_imp)

g post_treat_highov_nimp = post_treat_highov if  split_imp_score_lendw_25 ==0
replace  post_treat_highov_nimp = 0 if missing(post_treat_highov_nimp)

*** Score; different measurement periods
*** 4 Year window
g post_treat_highov_imp_4y = post_treat_highov if   split_imp_score_lendw_4y_25 ==1
replace  post_treat_highov_imp_4y = 0 if missing(post_treat_highov_imp_4y)

g post_treat_highov_nimp_4y = post_treat_highov if  split_imp_score_lendw_4y_25 ==0
replace  post_treat_highov_nimp_4y = 0 if missing(post_treat_highov_nimp_4y)

*** 2 Year window
g post_treat_highov_imp_2y = post_treat_highov if   split_imp_score_lendw_2y_25 ==1
replace  post_treat_highov_imp_2y = 0 if missing(post_treat_highov_imp_2y)

g post_treat_highov_nimp_2y = post_treat_highov if  split_imp_score_lendw_2y_25 ==0
replace  post_treat_highov_nimp_2y = 0 if missing(post_treat_highov_nimp_2y)

*** Tier1; different measurement periods
*** 4 Year window
g post_treat_highov_imp_t1_4y = post_treat_highov if   split_pre_hight1_lendw_4y_25 ==1
replace  post_treat_highov_imp_t1_4y = 0 if missing(post_treat_highov_imp_t1_4y)

g post_treat_highov_nimp_t1_4y = post_treat_highov if  split_pre_hight1_lendw_4y_25 ==0
replace  post_treat_highov_nimp_t1_4y = 0 if missing(post_treat_highov_nimp_t1_4y)

*** 2 Year window
g post_treat_highov_imp_t1_2y = post_treat_highov if   split_pre_hight1_lendw_2y_25 ==1
replace  post_treat_highov_imp_t1_2y = 0 if missing(post_treat_highov_imp_t1_2y)

g post_treat_highov_nimp_t1_2y = post_treat_highov if  split_pre_hight1_lendw_2y_25 ==0
replace  post_treat_highov_nimp_t1_2y = 0 if missing(post_treat_highov_nimp_t1_2y)

*** Different cutoffs second stage
foreach var in imp_score_lendw pre_hight1_lendw{
	g helper = `var' if overall_event_time< 0
	bys id_new : egen m_`var' = sum(helper)
	g fraction = m_`var'/m_helper_lendw
	replace fraction = 0 if m_helper_lendw == 0
	bys group_id split_lendw_ea_pre: egen ventiles=xtile(fraction), n(20)
	g split_`var'_20c = 1 if ventiles>=17
	replace split_`var'_20c = 0 if missing(split_`var'_20c)
	replace split_`var'_20c = 0 if split_lendw_ea_pre ==0
	g split_`var'_30c = 1 if ventiles>=15
	replace split_`var'_30c = 0 if missing(split_`var'_30c)
	replace split_`var'_30c = 0 if split_lendw_ea_pre ==0
	drop fraction helper ventiles m_`var'
}

*** Improvement 20% cutoffs
g post_treat_highov_imp_20c = post_treat_highov if   split_imp_score_lendw_20c ==1
replace  post_treat_highov_imp_20c = 0 if missing(post_treat_highov_imp_20c)
g post_treat_highov_nimp_20c = post_treat_highov if  split_imp_score_lendw_20c ==0
replace  post_treat_highov_nimp_20c = 0 if missing(post_treat_highov_nimp_20c)

*** Improvement 30% cutoffs
g post_treat_highov_imp_30c = post_treat_highov if   split_imp_score_lendw_30c ==1
replace  post_treat_highov_imp_30c = 0 if missing(post_treat_highov_imp_30c)
g post_treat_highov_nimp_30c = post_treat_highov if  split_imp_score_lendw_30c ==0
replace  post_treat_highov_nimp_30c = 0 if missing(post_treat_highov_nimp_30c)

*** Tier1 20% cutoffs
g post_treat_highov_imp_t1_20c = post_treat_highov if   split_pre_hight1_lendw_20c ==1
replace  post_treat_highov_imp_t1_20c = 0 if missing(post_treat_highov_imp_t1_20c)
g post_treat_highov_nimp_t1_20c = post_treat_highov if  split_pre_hight1_lendw_20c ==0
replace  post_treat_highov_nimp_t1_20c = 0 if missing(post_treat_highov_nimp_t1_20c)

*** Tier1 30% cutoffs
g post_treat_highov_imp_t1_30c = post_treat_highov if   split_pre_hight1_lendw_30c ==1
replace  post_treat_highov_imp_t1_30c = 0 if missing(post_treat_highov_imp_t1_30c)
g post_treat_highov_nimp_t1_30c = post_treat_highov if  split_pre_hight1_lendw_30c ==0
replace  post_treat_highov_nimp_t1_30c = 0 if missing(post_treat_highov_nimp_t1_30c)
********************************************************************************

*** Tests
eststo clear
eststo m1: reghdfe f_caarel2population post_treat_highov_imp_t1_4y post_treat_highov_nimp_t1_4y post_treat_highov post_treat  post_highov treat_highov treat post split_lendw_ea_pre $controls,  absorb(county_fips#group_id  year#group_id ) vce(cluster county_fips#group_id )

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

quietly estadd local Specification "Tier1 (4Y)", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m2: reghdfe f_caarel2population post_treat_highov_imp_t1_2y post_treat_highov_nimp_t1_2y post_treat_highov post_treat  post_highov treat_highov treat post split_lendw_ea_pre $controls,  absorb(county_fips#group_id  year#group_id ) vce(cluster county_fips#group_id )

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

quietly estadd local Specification "Tier1 (2Y)", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m3: reghdfe f_caarel2population post_treat_highov_imp_t1_20c post_treat_highov_nimp_t1_20c post_treat_highov post_treat  post_highov treat_highov treat post split_lendw_ea_pre $controls  ,  absorb(county_fips#group_id  year#group_id ) vce(cluster county_fips#group_id )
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

quietly estadd local Specification "Tier1 (20% II)", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m4: reghdfe f_caarel2population post_treat_highov_imp_t1_30c post_treat_highov_nimp_t1_30c post_treat_highov post_treat  post_highov treat_highov treat post split_lendw_ea_pre $controls  ,  absorb(county_fips#group_id  year#group_id ) vce(cluster county_fips#group_id )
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

quietly estadd local Specification "Tier1 (30% II)", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m5: reghdfe f_caarel2population post_treat_highov_imp_t1 post_treat_highov_nimp_t1 post_treat_highov post_treat  post_highov treat_highov treat post split_lendw_ea_pre $controls  [aweight = ebw],  absorb(county_fips#group_id  year#group_id ) vce(cluster county_fips#group_id )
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

quietly estadd local Specification "EBW", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

********************************************************************************
*** Operational Improvements
eststo m6: reghdfe f_caarel2population post_treat_highov_imp post_treat_highov_nimp post_treat_highov post_treat  post_highov treat_highov treat post split_lendw_ea_pre $controls  ,  absorb(county_fips#group_id  year#group_id ) vce(cluster county_fips#group_id )

local sum = round( _b[post_treat_highov_nimp] - _b[post_treat_highov_imp], .001)
quietly estadd local coefsum "`sum'", replace
test post_treat_highov_imp = post_treat_highov_nimp
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_nimp], .001)
quietly estadd local coefsum3 "`sum'", replace
test post_treat_highov_nimp+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest3  "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_imp], .001)
quietly estadd local coefsum4 "`sum'", replace
test post_treat_highov_imp+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest4  "`p_val'", replace

quietly estadd local Specification "Score (3)", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m7: reghdfe f_caarel2population post_treat_highov_imp_4y post_treat_highov_nimp_4y post_treat_highov post_treat  post_highov treat_highov treat post split_lendw_ea_pre $controls,  absorb(county_fips#group_id  year#group_id ) vce(cluster county_fips#group_id )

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

quietly estadd local Specification "Score 4Y", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m8: reghdfe f_caarel2population post_treat_highov_imp_2y post_treat_highov_nimp_2y post_treat_highov post_treat  post_highov treat_highov treat post split_lendw_ea_pre $controls,  absorb(county_fips#group_id  year#group_id ) vce(cluster county_fips#group_id )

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

quietly estadd local Specification "Score 2Y", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m9: reghdfe f_caarel2population post_treat_highov_imp_20c post_treat_highov_nimp_20c post_treat_highov post_treat  post_highov treat_highov treat post split_lendw_ea_pre $controls  ,  absorb(county_fips#group_id  year#group_id ) vce(cluster county_fips#group_id )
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

quietly estadd local Specification "Score (20% II)", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m10: reghdfe f_caarel2population post_treat_highov_imp_30c post_treat_highov_nimp_30c post_treat_highov post_treat  post_highov treat_highov treat post split_lendw_ea_pre $controls  ,  absorb(county_fips#group_id  year#group_id ) vce(cluster county_fips#group_id )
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

quietly estadd local Specification "Score (30% II)", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m11: reghdfe f_caarel2population post_treat_highov_imp post_treat_highov_nimp post_treat_highov post_treat  post_highov treat_highov treat post split_lendw_ea_pre $controls  [aweight = ebw],  absorb(county_fips#group_id  year#group_id ) vce(cluster county_fips#group_id )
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

quietly estadd local Specification "EBW", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m12: reghdfe f_caarel2population post_treat_highov_sc2 post_treat_highov_nsc2 post_treat_highov post_treat  post_highov treat_highov treat post split_lendw_ea_pre $controls  ,  absorb(county_fips#group_id  year#group_id ) vce(cluster county_fips#group_id )

local sum = round( _b[post_treat_highov_nsc2] - _b[post_treat_highov_sc2], .001)
quietly estadd local coefsum "`sum'", replace
test post_treat_highov_sc2 = post_treat_highov_nsc2
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_nsc2], .001)
quietly estadd local coefsum3 "`sum'", replace
test post_treat_highov_nsc2+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest3  "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_sc2], .001)
quietly estadd local coefsum4 "`sum'", replace
test post_treat_highov_sc2+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest4  "`p_val'", replace

quietly estadd local Specification "Score (2)", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m13: reghdfe f_caarel2population post_treat_highov_ind2 post_treat_highov_nind2 post_treat_highov post_treat  post_highov treat_highov treat post split_lendw_ea_pre $controls  ,  absorb(county_fips#group_id  year#group_id ) vce(cluster county_fips#group_id )

local sum = round( _b[post_treat_highov_nind2] - _b[post_treat_highov_ind2], .001)
quietly estadd local coefsum "`sum'", replace
test post_treat_highov_ind2 = post_treat_highov_nind2
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_nind2], .001)
quietly estadd local coefsum3 "`sum'", replace
test post_treat_highov_nind2+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest3  "`p_val'", replace

local sum = round(_b[post_treat] + _b[post_treat_highov_ind2], .001)
quietly estadd local coefsum4 "`sum'", replace
test post_treat_highov_ind2+post_treat = 0
local p_val = round(r(p), .001)
quietly estadd local ftest4  "`p_val'", replace

quietly estadd local Specification "Non-Int Exp | Emp", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

label var post_treat "(1) Nonattain"
label var post_treat_highov_nimp_t1_4y "(2) Nonattain x High Oversight - Low Tier 1"
label var post_treat_highov_imp_t1_4y "(3) Nonattain x High Oversight - High Tier 1"

label var post_treat_highov_nimp "(2) Nonattain x High Oversight - Low Impr"
label var post_treat_highov_imp "(3) Nonattain x High Oversight -  High Impr"

esttab  m1 m2 m3 m4 m5 , nonotes  b(3) title("Bank Enforcement Heterogeneity - Tier 1") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest coefsum3 ftest3 coefsum4 ftest4  Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (2)-(3)" "F-Test: Diff. = 0" ///
"Coefficients (1)+(2)" "F-Test: Sum = 0" ///
"Coefficients (1)+(3)" "F-Test: Sum = 0" ///
"Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE" "Clustering" "Observations" "R-squared") ) ///
keep(post_treat ///
    post_treat_highov_nimp_t1_4y post_treat_highov_imp_t1_4y ///
 post_treat_highov_nimp_t1_2y post_treat_highov_imp_t1_2y ///
post_treat_highov_nimp_t1_20c post_treat_highov_imp_t1_20c ///
 post_treat_highov_nimp_t1_30c post_treat_highov_imp_t1_30c ///
     post_treat_highov_nimp_t1 post_treat_highov_imp_t1)  ///
order (post_treat ///
    post_treat_highov_nimp_t1_4y post_treat_highov_imp_t1_4y ///
 post_treat_highov_nimp_t1_2y post_treat_highov_imp_t1_2y ///
post_treat_highov_nimp_t1_20c post_treat_highov_imp_t1_20c ///
 post_treat_highov_nimp_t1_30c post_treat_highov_imp_t1_30c ///
     post_treat_highov_nimp_t1 post_treat_highov_imp_t1) ///
  noomitted

 esttab  m6 m7 m8 m9 m10 m11 m12 m13 , nonotes  b(3) title("Bank Enforcement Heterogeneity - Operational Improvement") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest coefsum3 ftest3 coefsum4 ftest4  Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (2)-(3)" "F-Test: Diff. = 0" ///
"Coefficients (1)+(2)" "F-Test: Sum = 0" ///
"Coefficients (1)+(3)" "F-Test: Sum = 0" ///
"Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE" "Clustering" "Observations" "R-squared") ) ///
keep(post_treat ///
post_treat_highov_nimp  post_treat_highov_imp ///
 post_treat_highov_nimp_4y post_treat_highov_imp_4y ///
 post_treat_highov_nimp_2y post_treat_highov_imp_2y ///
  post_treat_highov_nimp_20c post_treat_highov_imp_20c ///
 post_treat_highov_nimp_30c post_treat_highov_imp_30c ///
post_treat_highov_nsc2 post_treat_highov_sc2 ///
post_treat_highov_nind2  post_treat_highov_ind2) ///
  order(post_treat ///
post_treat_highov_nimp  post_treat_highov_imp ///
 post_treat_highov_nimp_4y post_treat_highov_imp_4y ///
 post_treat_highov_nimp_2y post_treat_highov_imp_2y ///
  post_treat_highov_nimp_20c post_treat_highov_imp_20c ///
 post_treat_highov_nimp_30c post_treat_highov_imp_30c ///
post_treat_highov_nsc2 post_treat_highov_sc2 ///
post_treat_highov_nind2  post_treat_highov_ind2) ///
  noomitted

di 5.182/7.298

esttab  m1 m2 m3 m4 m5 using "3_Output Files/TABLE_A7.csv", scsv replace nonotes  b(3) title("Bank Enforcement Heterogeneity - Tier 1") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest coefsum3 ftest3 coefsum4 ftest4  Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (2)-(3)" "F-Test: Diff. = 0" ///
"Coefficients (1)+(2)" "F-Test: Sum = 0" ///
"Coefficients (1)+(3)" "F-Test: Sum = 0" ///
"Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE" "Clustering" "Observations" "R-squared") ) ///
keep(post_treat ///
    post_treat_highov_nimp_t1_4y post_treat_highov_imp_t1_4y ///
 post_treat_highov_nimp_t1_2y post_treat_highov_imp_t1_2y ///
post_treat_highov_nimp_t1_20c post_treat_highov_imp_t1_20c ///
 post_treat_highov_nimp_t1_30c post_treat_highov_imp_t1_30c ///
     post_treat_highov_nimp_t1 post_treat_highov_imp_t1)  ///
order (post_treat ///
    post_treat_highov_nimp_t1_4y post_treat_highov_imp_t1_4y ///
 post_treat_highov_nimp_t1_2y post_treat_highov_imp_t1_2y ///
post_treat_highov_nimp_t1_20c post_treat_highov_imp_t1_20c ///
 post_treat_highov_nimp_t1_30c post_treat_highov_imp_t1_30c ///
     post_treat_highov_nimp_t1 post_treat_highov_imp_t1) ///
  noomitted

esttab  m6 m7 m8 m9 m10 m11 m12 m13 using "3_Output Files/TABLE_A8.csv", scsv replace nonotes  b(3) title("Bank Enforcement Heterogeneity - Operational Improvement") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest coefsum3 ftest3 coefsum4 ftest4  Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (2)-(3)" "F-Test: Diff. = 0" ///
"Coefficients (1)+(2)" "F-Test: Sum = 0" ///
"Coefficients (1)+(3)" "F-Test: Sum = 0" ///
"Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE" "Clustering" "Observations" "R-squared") ) ///
keep(post_treat ///
post_treat_highov_nimp  post_treat_highov_imp ///
 post_treat_highov_nimp_4y post_treat_highov_imp_4y ///
 post_treat_highov_nimp_2y post_treat_highov_imp_2y ///
  post_treat_highov_nimp_20c post_treat_highov_imp_20c ///
 post_treat_highov_nimp_30c post_treat_highov_imp_30c ///
post_treat_highov_nsc2 post_treat_highov_sc2 ///
post_treat_highov_nind2  post_treat_highov_ind2) ///
  order(post_treat ///
post_treat_highov_nimp  post_treat_highov_imp ///
 post_treat_highov_nimp_4y post_treat_highov_imp_4y ///
 post_treat_highov_nimp_2y post_treat_highov_imp_2y ///
  post_treat_highov_nimp_20c post_treat_highov_imp_20c ///
 post_treat_highov_nimp_30c post_treat_highov_imp_30c ///
post_treat_highov_nsc2 post_treat_highov_sc2 ///
post_treat_highov_nind2  post_treat_highov_ind2) ///
  noomitted
********************************************************************************



********************************************************************************
*** Table A.9: Banking sector heterogeneity, entropy-balancing
********************************************************************************

use "2_dta Files/stacked_sample.dta",clear

keep if main_sample==1

global controls contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income
global triple_did post_treat_highov post_highov treat_highov post_treat treat post split_lendw_ea_pre

*** Add additional cross-sectional proxies
merge m:1 county_fips year using "1_Input Files/Banking Environment/banks_percap.dta", keepusing(county_banks_per1kcap)
drop if _merge==2
drop _merge

merge m:1 county_fips year using  "1_Input Files/Banking Environment/county_summary_links_20m.dta", keepusing(sum_total_lending)
drop if _merge==2
drop _merge
g rel_br_lend = sum_total_lending/l_population

merge m:1 county_fips year using  "1_Input Files/Banking Environment/underreserved.dta", keepusing(lendw_underres lendw_low_t1)
drop if _merge==2
drop _merge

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

g post_treat_highov_br = post_treat_highov if split_rel_br_lend  ==1
replace  post_treat_highov_br = 0 if missing(post_treat_highov_br)

g post_treat_highov_nbr = post_treat_highov if split_rel_br_lend  ==0
replace  post_treat_highov_nbr = 0 if missing(post_treat_highov_nbr)

global triple_did_branch post_treat_highov_br post_treat_highov_nbr  post_highov treat_highov post_treat treat post split_lendw_ea_pre

********************************************************
g post_treat_highov_many = post_treat_highov if split_county_banks_per1kcap==1
replace  post_treat_highov_many = 0 if missing(post_treat_highov_many)

g post_treat_highov_few = post_treat_highov if split_county_banks_per1kcap==0
replace  post_treat_highov_few = 0 if missing(post_treat_highov_few)

global triple_did_access post_treat_highov_many post_treat_highov_few  post_highov treat_highov post_treat treat post split_lendw_ea_pre

********************************************************
g post_treat_highov_lowt1 = post_treat_highov if split_lendw_low_t1==1
replace  post_treat_highov_lowt1 = 0 if missing(post_treat_highov_lowt1)

g post_treat_highov_hight1 = post_treat_highov if split_lendw_low_t1==0
replace  post_treat_highov_hight1 = 0 if missing(post_treat_highov_hight1)

global triple_did_t1 post_treat_highov_lowt1 post_treat_highov_hight1  post_highov treat_highov post_treat treat post split_lendw_ea_pre

********************************************************
g post_treat_highov_und = post_treat_highov if split_lendw_underres==1
replace  post_treat_highov_und = 0 if missing(post_treat_highov_und)

g post_treat_highov_nund = post_treat_highov if split_lendw_underres==0
replace  post_treat_highov_nund = 0 if missing(post_treat_highov_nund)

global triple_did_und post_treat_highov_und post_treat_highov_nund  post_highov treat_highov post_treat treat post split_lendw_ea_pre
********************************************************************************

*** Tests
eststo clear
eststo m1: reghdfe f_caarel2population $triple_did_access $controls [aweight = ebw] if county_banks_per1kcap !=., absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )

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

eststo m2: reghdfe f_caarel2population $triple_did_branch $controls  [aweight = ebw] if rel_br_lend!=., absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )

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

eststo m3: reghdfe f_caarel2population $triple_did_t1 $controls [aweight = ebw]  if lendw_low_t1!=., absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )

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

eststo m4: reghdfe f_caarel2population $triple_did_und $controls [aweight = ebw] if lendw_underres !=., absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )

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
label var post_treat_highov_lowt1  "(2) Nonattain x High Oversight - Low"
label var post_treat_highov_hight1 "(3) Nonattain x High Oversight - High"
label var post_treat_highov_und  "(2) Nonattain x High Oversight - Low"
label var post_treat_highov_nund "(3) Nonattain x High Oversight - High"
label var post_treat_highov_few  "(2) Nonattain x High Oversight - Low"
label var post_treat_highov_many "(3) Nonattain x High Oversight - High"
label var post_treat_highov_nbr  "(2) Nonattain x High Oversight - Low"
label var post_treat_highov_br "(3) Nonattain x High Oversight - High"

esttab  m* , nonotes  b(3) title("Entropy Balancing") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest coefsum2 ftest2 coefsum3 ftest3 Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0 0 0 0 0 %12.0fc %12.3fc)  label("Coefficients (2)-(3)" "F-Test: Diff. = 0" ///
"Coefficients (1)+(2)" "F-Test: Sum = 0" ///
"Coefficients (1)+(3)" "F-Test: Sum = 0" ///
"Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE" "Clustering" "Observations" "R-squared") ) keep(post_treat  post_treat_highov_lowt1 post_treat_highov_hight1 post_treat_highov_und post_treat_highov_nund post_treat_highov_few post_treat_highov_many post_treat_highov_nbr post_treat_highov_br) order(post_treat post_treat_highov_few post_treat_highov_many post_treat_highov_nbr post_treat_highov_br  post_treat_highov_lowt1 post_treat_highov_hight1 post_treat_highov_und post_treat_highov_nund ) noomitted

esttab  m* using  "3_Output Files/TABLE_A9.csv", scsv replace nonotes  b(3) title("Entropy Balancing") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest coefsum2 ftest2 coefsum3 ftest3 Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0 0 0 0 0 %12.0fc %12.3fc)  label("Coefficients (2)-(3)" "F-Test: Diff. = 0" ///
"Coefficients (1)+(2)" "F-Test: Sum = 0" ///
"Coefficients (1)+(3)" "F-Test: Sum = 0" ///
"Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE" "Clustering" "Observations" "R-squared") ) keep(post_treat  post_treat_highov_lowt1 post_treat_highov_hight1 post_treat_highov_und post_treat_highov_nund post_treat_highov_few post_treat_highov_many post_treat_highov_nbr post_treat_highov_br) order(post_treat post_treat_highov_few post_treat_highov_many post_treat_highov_nbr post_treat_highov_br  post_treat_highov_lowt1 post_treat_highov_hight1 post_treat_highov_und post_treat_highov_nund ) noomitted
********************************************************************************



********************************************************************************
*** Table A.10: Bank regulatory leniency and environmental enforcement, robustness
********************************************************************************

use "2_dta Files/stacked_sample.dta",clear

keep if main_sample==1

global controls contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income
global triple_did post_treat_highov post_highov treat_highov post_treat treat post split_lendw_ea_pre

*** Add additional proxies for regulatory leniency
merge m:1 county_fips year using "1_Input Files/Regulators/regulatory_leniency_splits.dta" ,  keepusing(aggregated_lend_lenient)
drop if _merge==2
drop _merge

merge m:1 county_fips year using "1_Input Files/Regulators/ex_ante_distance_splits.dta",  keepusing(aggregated_distance)
drop if _merge==2
drop _merge

merge m:1 county_fips year using "1_Input Files/Regulators/toplending_splits.dta",  keepusing(aggregated_toplending)
drop if _merge==2
drop _merge

*** Agarwal Measure:
drop helper
g helper = aggregated_lend_lenient if overall_event_time<0
bys id_new: egen median_pre = median(helper)
bys group_id: egen median_pre_overall = median(median_pre)
g split_pre_strict_ind = (median_pre< median_pre_overall)
tab split_pre_strict_ind

g post_treat_strict = post_treat*split_pre_strict_ind
g post_strict_ind = post*split_pre_strict_ind
g treat_strict_ind = treat*split_pre_strict_ind

label var post_treat_strict "Nonattain x Strict"

global triple_did_strict_ag post_treat_strict post_strict_ind treat_strict_ind post_treat treat post split_pre_strict_ind

g post_treat_highov_strict = post_treat_highov if split_pre_strict_ind  ==1
replace  post_treat_highov_strict = 0 if missing(post_treat_highov_strict)

g post_treat_highov_lenient = post_treat_highov if split_pre_strict_ind  ==0
replace  post_treat_highov_lenient = 0 if missing(post_treat_highov_lenient)

g post_treat_lowov_strict = post_treat if split_pre_strict_ind  ==1
replace  post_treat_lowov_strict = 0 if missing(post_treat_lowov_strict)

g post_treat_lowov_lenient = post_treat if split_pre_strict_ind  ==0
replace  post_treat_lowov_lenient = 0 if missing(post_treat_lowov_lenient)

drop helper median_pre median_pre_overall
********************************************************************************

*** Gopalan Measure: Office Distance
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

drop helper median_pre median_pre_overall
********************************************************************************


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

drop helper median_pre median_pre_overall


*** Tests
eststo clear
eststo m1: reghdfe f_caarel2population $triple_did_strict_ag $controls, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_strict]
local sum = round(_b[post_treat] + _b[post_treat_strict], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'
test post_treat_strict + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "CAMELS", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m2: reghdfe f_caarel2population post_treat_highov_strict post_treat_highov_lenient post_treat_lowov_strict post_treat_lowov_lenient post_highov treat_highov post_treat treat post split_lendw_ea_pre $controls if split_pre_strict_ind!=., absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )

test post_treat_highov_strict = post_treat_highov_lenient
test post_treat_lowov_strict = post_treat_lowov_lenient
local sum = round(_b[post_treat_highov_lenient] - _b[post_treat_highov_strict], .001)
quietly estadd local coefsum2 "`sum'", replace
di `sum'
test _b[post_treat_highov_strict] = _b[post_treat_highov_lenient]
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest2 "`p_val'", replace
local sum = round(_b[post_treat_lowov_strict] - _b[post_treat_lowov_lenient], .001)
quietly estadd local coefsum3 "`sum'", replace
di `sum'
test _b[post_treat_lowov_strict] = _b[post_treat_lowov_lenient]
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest3 "`p_val'", replace
quietly estadd local Specification "CAMELS", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m3: reghdfe f_caarel2population $triple_did_strict_ag $controls [aweight = ebw], absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_strict]
local sum = round(_b[post_treat] + _b[post_treat_strict], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'
test post_treat_strict + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "CAMELS", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m4: reghdfe f_caarel2population $triple_did_strict_dist $controls [aweight = ebw], absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )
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

eststo m5: reghdfe f_caarel2population $triple_did_strict_topl $controls [aweight = ebw], absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id )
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

label var post_treat "(1) Nonattain"
label var post_treat_strict "(2) Nonattain x Strict"

label var post_treat_highov_strict "(5) Nonattain x High Oversight - Strict"
label var post_treat_highov_lenient "(6) Nonattain x High Oversight - Lenient"

label var post_treat_lowov_strict "(3) Nonattain x Low Oversight - Strict"
label var post_treat_lowov_lenient "(4) Nonattain x Low Oversight - Lenient"


esttab  m* , nonotes  b(3) title("Emissions per Capita - Regulatory Leniency") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest coefsum2 ftest2  coefsum3 ftest3 Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (1) + (2)" "F-Test: Sum = 0" "Coefficients (3) - (4)"  "F-Test: Diff. = 0" "Coefficients (5) - (6)" "F-Test: Diff. = 0" "Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE"  "Clustering" "Observations" "R-squared") ) order(post_treat ///
post_treat_strict  ///
post_treat_lowov_strict post_treat_lowov_lenient   post_treat_highov_strict post_treat_highov_lenient ///
post_treat_strict_dist post_treat_strict_topl) ///
keep(post_treat ///
post_treat_strict  ///
post_treat_lowov_strict post_treat_lowov_lenient   post_treat_highov_strict post_treat_highov_lenient ///
post_treat_strict_dist post_treat_strict_topl) noomitted

esttab  m* using "3_Output Files/TABLE_A10.csv", scsv replace  nonotes  b(3) title("Emissions per Capita - Regulatory Leniency") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest coefsum2 ftest2  coefsum3 ftest3 Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (1) + (2)" "F-Test: Sum = 0" "Coefficients (3) - (4)"  "F-Test: Diff. = 0" "Coefficients (5) - (6)" "F-Test: Diff. = 0" "Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE"  "Clustering" "Observations" "R-squared") ) order(post_treat ///
post_treat_strict  ///
post_treat_lowov_strict post_treat_lowov_lenient   post_treat_highov_strict post_treat_highov_lenient ///
post_treat_strict_dist post_treat_strict_topl) ///
keep(post_treat ///
post_treat_strict  ///
post_treat_lowov_strict post_treat_lowov_lenient   post_treat_highov_strict post_treat_highov_lenient ///
post_treat_strict_dist post_treat_strict_topl) noomitted
********************************************************************************


********************************************************************************
*** Table A.11: Small business lending to NAS counties, role of pre-NAS emissions and post-NAS lending locations
********************************************************************************

use "1_Input Files/TRI/tract_level_fac_loc.dta" , clear
keep if tract2010 !=""
g helper =1
bys year tract2010: egen n_tri_fac = sum(helper)
keep tract2010 year n_tri_fac
duplicates drop
duplicates report tract2010 year
save "1_Input Files/SBL Data/tract_level_fac_totals.dta" , replace

import excel "0_Raw Data/County Controls/censustract-00-10.xlsx", firstrow clear
rename GEOID tract2010
keep tract2010 AREAL10 POP00 POP10
rename AREAL10 area_sqm
rename POP00 population_2000
rename POP10 population_2010
duplicates report tract2010
save "1_Input Files/County Controls/tract_level_pop.dta" , replace

use "1_Input Files/SBL Data/tract_level_lending.dta" , clear
duplicates drop
keep if TRACT!=""

g tract2010 = COUNTY_FIPS + TRACT
replace tract2010 = subinstr(tract2010, ".", "", .)
order tract2010 YEAR COUNTY_FIPS TRACT
rename *, lower

duplicates report tract2010 year

foreach var in n_sbl_l100k n_sbl_250_100k n_sbl_1m_250k n_sbl_bus_l1mrev amt_sbl_l100k amt_sbl_250_100k amt_sbl_1m_250k amt_sbl_bus_l1mrev total_loan_n total_loan_amt{
	bys year tract2010: egen `var'_temp = sum(`var')
	drop `var'
	rename `var'_temp `var'
	}
duplicates drop
duplicates report tract2010 year
*** No duplicates remaining

destring year, replace
drop if year<1998

merge 1:1 tract2010 year using "1_Input Files/SBL Data/tract_level_fac_totals.dta"
drop if _merge ==2
replace n_tri_fac = 0 if _merge==1
drop _merge

sum n_tri_fac

*** Retain only tracts for which there is population data
merge m:1 tract2010 using "1_Input Files/County Controls/tract_level_pop.dta" ,  keepusing(population_2000 population_2010)
drop if _merge !=3
drop _merge
*** *
destring county_fips, replace
g total_loan_amt_corr = total_loan_amt - amt_sbl_bus_l1mrev

egen tract_id = group(tract2010)

save "1_Input Files/SBL Data/tract_year_panel.dta", replace
********************************************************************************

use "1_Input Files/SBL Data/tract_year_panel.dta", clear

bys county_fips year: egen sum_fac = sum(n_tri_fac)
bys county_fips year: egen total_loan_amt_corr_cty = sum(total_loan_amt_corr)

g helper = total_loan_amt_corr if n_tri_fac ==0
bys county_fips year: egen total_loan_amt_corr_ntri = sum(helper)
drop helper
g helper = total_loan_amt_corr if n_tri_fac >0
bys county_fips year: egen total_loan_amt_corr_tri = sum(helper)
drop helper

g tri_lend_share = total_loan_amt_corr_tri/total_loan_amt_corr_cty
sum tri_lend_share

keep county_fips year sum_fac tri_lend_share

duplicates drop
duplicates report county_fips year

sum  tri_lend_share , d

save "1_Input Files/SBL Data/tri_exposure.dta", replace
********************************************************************************

use "2_dta Files/stacked_sample.dta",clear

keep if main_sample==1

global controls contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income
global triple_did post_treat_highov post_highov treat_highov post_treat treat post split_lendw_ea_pre

merge m:1 county_fips year using "1_Input Files/SBL Data/tri_exposure.dta", keepusing(sum_fac tri_lend_share)
keep if _merge!=2
drop _merge

sum sum_fac, d
g caarel2trifac = caa_releases / sum_fac
sum caarel2trifac, d

drop helper
g helper = caarel2trifac if overall_event_time<0
sum helper
bys id_new : egen m_pre = median(helper)
sum m_pre, d
bys group_id: egen ventiles=xtile(m_pre), n(20)

g split_pre_caa2fac = 1 if ventiles>=11
replace split_pre_caa2fac = 0 if missing(split_pre_caa2fac)
tab split_pre_caa2fac

g post_treat_tricaa = post*treat*split_pre_caa2fac
g post_tricaa  = post*split_pre_caa2fac
g treat_tricaa = treat*split_pre_caa2fac

drop helper m_pre ventiles
g helper = tri_lend_share if overall_event_time>0
sum helper
bys id_new : egen m_post = median(helper)
sum m_post, d
bys group_id: egen ventiles=xtile(m_post), n(20)

g split_post_lend = 1 if ventiles>=11
replace split_post_lend = 0 if missing(split_post_lend)
tab split_post_lend split_pre_caa2fac

g ind_caa_lend_post= 1 if split_post_lend ==1 &  split_pre_caa2fac ==1
replace ind_caa_lend_post = 0 if missing(ind_caa_lend_post)

g post_treat_caa_lend_post = post*treat*ind_caa_lend_post
g post_caa_lend_post  = post*ind_caa_lend_post
g treat_caa_lend_post = treat*ind_caa_lend_post

g post_treat_lend_post = post*treat*split_post_lend
g post_lend_post  = post*split_post_lend
g treat_lend_post = treat*split_post_lend

*** Tests 
eststo clear
eststo m1: reghdfe f_totalcorrloans2population post_treat_tricaa post_treat post_tricaa treat_tricaa  post treat split_pre_caa2fac $controls ,  absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id)

local sum = round(_b[post_treat] + _b[post_treat_tricaa], .001)
quietly estadd local coefsum "`sum'", replace
test post_treat_tricaa + post_treat =0
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace

quietly estadd local Specification "CAA Emissions/TRI Fac", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m2: reghdfe f_totalcorrloans2population post_treat_lend_post post_lend_post treat_lend_post  post_treat  post treat split_post_lend $controls ,  absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id)

local sum = round(_b[post_treat] + _b[post_treat_lend_post], .001)
quietly estadd local coefsum "`sum'", replace
test post_treat_lend_post + post_treat =0
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace

quietly estadd local Specification "High Lending (Post)", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m3: reghdfe f_totalcorrloans2population post_treat_caa_lend_post post_treat post_caa_lend_post treat_caa_lend_post  post treat ind_caa_lend_post $controls ,  absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id)

local sum = round(_b[post_treat] + _b[post_treat_caa_lend_post], .001)
quietly estadd local coefsum "`sum'", replace
test post_treat_caa_lend_post + post_treat =0
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace

quietly estadd local Specification "High Emissions & High Lending (Post)", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

label var post_treat "(1) Nonattain"
label var post_treat_tricaa "(2) Nonattain x High TRI Exposure"
label var post_treat_caa_lend "(2) Nonattain x High TRI Exposure"
label var post_treat_lend_post "(2) Nonattain x High TRI Exposure"
label var post_treat_caa_lend_post "(2) Nonattain x High TRI Exposure"

esttab  m* , nonotes  b(3) title("Bank Enforcement Heterogeneity") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0 %12.0fc %12.3fc)  label("Coefficients (1)+(2)" "F-Test: Sum = 0" ///
"Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE" "Clustering" "Observations" "R-squared") ) keep(post_treat post_treat_tricaa post_treat_lend_post post_treat_caa_lend_post) order(post_treat post_treat_tricaa post_treat_lend_post post_treat_caa_lend_post) noomitted

esttab  m* using "3_Output Files/TABLE_A11.csv", scsv replace  nonotes  b(3) title("Bank Enforcement Heterogeneity") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0 %12.0fc %12.3fc)  label("Coefficients (1)+(2)" "F-Test: Sum = 0" ///
"Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE" "Clustering" "Observations" "R-squared") ) keep(post_treat post_treat_tricaa post_treat_lend_post post_treat_caa_lend_post) order(post_treat post_treat_tricaa post_treat_lend_post post_treat_caa_lend_post) noomitted
********************************************************************************


********************************************************************************
*** Table A.12: Bank regulatory oversight and small business lending to NAS counties, robustness
********************************************************************************

use "2_dta Files/stacked_sample_rob.dta",clear

global controls contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income
global triple_did post_treat_highov post_highov treat_highov post_treat treat post split_lendw_ea_pre
drop helper

g crisis = 1 if year >2007 & year <2010
replace crisis = 1 if year>2019

*** Identify Single bank counties
merge m:1 county_fips year using "1_Input Files/Banking Environment/banks_percap.dta"
drop if _merge==2
drop _merge

sum county_n_banks
unique county_fips
unique county_fips if county_n_banks==1 & split_lendw_ea_pre==1
unique county_fips if split_lendw_ea_pre==1

*** Tests
eststo clear
eststo m1: reghdfe f_ln_total_loan_amt $triple_did $controls if main_sample==1, absorb(county_fips#group_id year#group_id) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "Alternative Dependent Variable", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m2: reghdfe f_ln_loan_growth $triple_did $controls if main_sample==1, absorb(county_fips#group_id year#group_id) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "Alternative Dependent Variable", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m3: reghdfe f_ln_total_loan_amt_corr $triple_did $controls if main_sample==1, absorb(county_fips#group_id year#group_id) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "Alternative Dependent Variable", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m4: reghdfe f_ln_loan_growth_corr $triple_did $controls if main_sample==1, absorb(county_fips#group_id year#group_id) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "Alternative Dependent Variable", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m5: reghdfe f_totalcorrloans2population $triple_did $controls if main_sample==1 & crisis !=1, absorb(county_fips#group_id year#group_id) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "Excl. Crisis Years", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m6: reghdfe f_totalcorrloans2population $triple_did $controls if main_sample==1 & population>20000, absorb(county_fips#group_id year#group_id) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "Excl. Small Counties", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m7: reghdfe f_totalcorrloans2population $triple_did $controls if main_sample==1 & population<200000, absorb(county_fips#group_id year#group_id) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "Excl. Large Counties", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m8: reghdfe f_totalcorrloans2population $triple_did $controls if main_sample ==1 & county_n_banks>1, absorb(county_fips#group_id group_id#year) vce(cluster county_fips#group_id )
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification ">1 Bank in County", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

label var post_treat "(1) Nonattain"
label var post_treat_highov "(2) Nonattain x High Oversight"
esttab  m* , nonotes  b(3) title("Robustness - Lending") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (1) + (2)" "F-Test: Sum = 0" "Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE"  "Clustering" "Observations" "R-squared") ) order(post_treat  post_treat_highov) keep(post_treat    post_treat_highov) noomitted

esttab  m* using "3_Output Files/TABLE_A12.csv", scsv replace  nonotes  b(3) title("Robustness - Lending") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (1) + (2)" "F-Test: Sum = 0" "Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE"  "Clustering" "Observations" "R-squared") ) order(post_treat  post_treat_highov) keep(post_treat    post_treat_highov) noomitted
********************************************************************************



********************************************************************************
*** Table A.13: SEA-induced lending changes and bank characteristics
********************************************************************************


*** Prepare necessary additional data
import delimited  "1_Input Files/SBL Data/SB_lending_origination_all_NAS_BANK_COUNTY.csv", clear
g total_loans = amt_sbl_l100k + amt_sbl_250 + amt_sbl_1m
sum total_loans
destring rssdid, replace force
drop if missing(rssdid)

preserve
bys rssdid year: egen bank_sum_loans = sum(total_loans)
keep rssdid year bank_sum_loans
duplicates drop
tsset rssdid year

tssmooth ma lag_loans=bank_sum_loans, window(3 0 0)
tssmooth ma lead_loans=bank_sum_loans, window(0 0 3)

g delta_loans = (lead_loans-lag_loans)/lag_loans
sum lead_loans lag_loans delta_loans, d
winsor2 delta_loans, replace
save  "1_Input Files/SBL Data/lend_incr_bank.dta", replace
restore

drop if total_loans==0
keep rssdid year county_fips
duplicates drop
g helper =1
bys rssdid year: egen n_counties = sum(helper)
keep rssdid year n_counties
duplicates drop
sum n_counties
save  "1_Input Files/SBL Data/bank_unique_counties.dta", replace

use  "1_Input Files/Call Rep/bank_level_controls.dta", clear
tsset rssdid year
g pctg_incr_ci_loans = (ci_loans/l.ci_loans)-1
sum pctg_incr_ci_loans
winsor2 pctg_incr_ci_loans, replace
tsset rssdid year
tssmooth ma pctg_incr_ci_loans_3=pctg_incr_ci_loans, window(2 1 0)
sum pctg_incr_ci_loans pctg_incr_ci_loans_3

g pctg_incr_nplr = (contr_npl/l.contr_npl)-1
winsor2 pctg_incr_nplr, replace
sum pctg_incr_nplr, d
tssmooth ma pctg_incr_nplr_3=pctg_incr_nplr, window(2 1 0)
sum pctg_incr_nplr pctg_incr_nplr_3

g pctg_incr_t1r = (contr_tier1/l.contr_tier1)-1
winsor2 pctg_incr_t1r, replace
sum pctg_incr_t1r, d

save  "1_Input Files/Call Rep/bank_level_controls_changes.dta", replace

import delimited "1_Input Files/SOD/SOD_NAS.csv", clear
drop if depsumbr<=0
bys rssdid year: g n_branches = _N
sum n_branches
keep rssdid stcntybr year n_branches
duplicates drop
g helper =1
bys rssdid year: egen n_br_counties = sum(helper)
keep rssdid year n_br_counties
duplicates drop
duplicates report rssdid year
save "1_Input Files/SOD/bank_unique_br_counties.dta", replace

use "1_Input Files/Bank Enforcement/EA_all_fordescr.dta", clear
merge m:1 rssdid year using "1_Input Files/SBL Data/lend_incr_bank.dta", keepusing(delta_loans)
drop if _merge ==2
drop _merge

merge m:1 rssdid year using "1_Input Files/SBL Data/bank_unique_counties.dta", keepusing(n_counties)
drop if _merge ==2
drop _merge

merge m:1 rssdid year using "1_Input Files/Call Rep/bank_level_controls_changes.dta", keepusing(pctg_incr_ci_loans pctg_incr_nplr)
drop if _merge ==2
drop _merge

merge m:1 rssdid year using "1_Input Files/SOD/bank_unique_br_counties.dta", keepusing(n_br_counties)
drop if _merge ==2
drop _merge
g pctg_br_counties = n_br_counties/n_counties

g sea_year = year
replace year = year-1

merge m:1 rssdid year using "1_Input Files/Call Rep/bank_level_controls.dta", keepusing( n_branches state_chartered total_assets total_loans ci_loans npl contr_tier1 contr_npl)
keep if _merge ==3
drop _merge

g ci2totalloans = ci_loans/total_loans
g totalloans2totalassets = ci_loans/total_assets

sum delta_loans, d
local top25 = r(p75)
local bot25 = r(p25)
g ind_sbl_gr = 1 if delta_loans>=`top25'
replace ind_sbl_gr = 0 if delta_loans<=`bot25'
replace ind_sbl_gr = . if delta_loans==.

g total_assets_bn = total_assets/1000000

tabstat state_chartered n_branches n_counties pctg_br_counties total_assets_bn totalloans2totalassets ci2totalloans pctg_incr_ci_loans  contr_tier1 contr_npl pctg_incr_nplr, by(ind_sbl_gr)   col(s)

foreach var in state_chartered n_branches n_counties pctg_br_counties total_assets_bn totalloans2totalassets ci2totalloans pctg_incr_ci_loans contr_tier1 contr_npl pctg_incr_nplr{
	ttest `var', by(ind_sbl_gr)
}

********************************************************************************

*** Add variable labels
label variable state_chartered          "State Chartered"
label variable n_branches              "# Branches"
label variable n_counties              "# Counties"
label variable pctg_br_counties        "% Counties with Branch"
label variable total_assets_bn         "Total Assets (USD, bn)"
label variable totalloans2totalassets  "Total Loans / Total Assets"
label variable ci2totalloans           "CI Loans / Total Loans"
label variable pctg_incr_ci_loans      "Delta CI Loans"
label variable contr_tier1             "Tier 1 Ratio"
label variable contr_npl               "NPL / Total Loans"
label variable pctg_incr_nplr          "Delta NPL"


*** Define variables
local varlist ///
    state_chartered ///
    n_branches ///
    n_counties ///
    pctg_br_counties ///
    total_assets_bn ///
    totalloans2totalassets ///
    ci2totalloans ///
    pctg_incr_ci_loans ///
    contr_tier1 ///
    contr_npl ///
    pctg_incr_nplr


*** Open Excel file
putexcel set "3_Output Files/TABLE_A13.xlsx", replace


*** Write title and headers
putexcel A1 = "Descriptive comparison by lending increase group"

putexcel A2 = "Characteristic in t-1" ///
         B2 = "Low lending increase" ///
         C2 = "High lending increase" ///
         D2 = "Difference" ///
         E2 = "p-value"


*** Run t-tests and export results
local row = 3

foreach v of local varlist {

    quietly ttest `v' if inlist(ind_sbl_gr, 0, 1), by(ind_sbl_gr)

    local lab : variable label `v'
    if "`lab'" == "" local lab "`v'"

    *** Stata convention:
    *** r(mu_1) = group with lower value of ind_sbl_gr = 0 = Bottom lending increase
    *** r(mu_2) = group with higher value of ind_sbl_gr = 1 = Top lending increase

    local bottom = r(mu_1)
    local top    = r(mu_2)
    local diff   = `top' - `bottom'
    local p      = r(p)

    putexcel A`row' = "`lab'" ///
             B`row' = `bottom' ///
             C`row' = `top' ///
             D`row' = `diff' ///
             E`row' = `p'

    local row = `row' + 1
}


*** Format the table
local lastrow = `row' - 1

putexcel A1:E1, bold
putexcel A2:E2, bold border(top)
putexcel A2:E2, border(bottom)
putexcel A`lastrow':E`lastrow', border(bottom)

putexcel B3:D`lastrow', nformat("0.000")
putexcel E3:E`lastrow', nformat("0.000")

putexcel A3:A`lastrow', left italic
putexcel A1:E`lastrow', font("Times New Roman", 10)

putexcel B3:E`lastrow', hcenter
putexcel B2:E2, hcenter
********************************************************************************



********************************************************************************
*** Table A.14: New business formation and environmental enforcement
********************************************************************************

use "2_dta Files/stacked_sample_rob.dta",clear

keep if main_sample==1

global controls contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income
global triple_did post_treat_highov post_highov treat_highov post_treat treat post split_lendw_ea_pre

reghdfe f_ln_sfr post_treat post treat $controls, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id)
keep if e(sample)

eststo clear
eststo m1: reghdfe f_ln_sfr post_treat post treat $controls, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id)
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m2: reghdfe f_ln_sfr $triple_did $controls, absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id)
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

eststo m3: reghdfe f_ln_sfr $triple_did $controls [aweight = ebw], absorb(county_fips#group_id  group_id#year ) vce(cluster county_fips#group_id)
di _b[post_treat] + _b[post_treat_highov]
local sum = round(_b[post_treat] + _b[post_treat_highov], .001)
quietly estadd local coefsum "`sum'", replace
di `sum'

test post_treat_highov + post_treat =0
di r(p)
local p_val = round(r(p), .001)
quietly estadd local ftest "`p_val'", replace
quietly estadd local Specification "", replace
quietly estadd local countycon "YES", replace
quietly estadd local gcountyFE "YES", replace
quietly estadd local gyearFE "YES", replace
quietly estadd local cluster "County", replace

label var f_ln_sfr "Ln(New Business Formations)"
label var post_treat "(1) Nonattain"
label var post_treat_highov "(2) Nonattain x High Oversight"

esttab  m* , nonotes  b(3) title("New business formation") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest  Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (1) + (2)" "F-Test: Sum = 0" "Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE"  "Clustering" "Observations" "R-squared") ) order(post_treat  post_treat_highov) keep(post_treat  post_treat_highov) noomitted

esttab  m* using "3_Output Files/TABLE_A14.csv", scsv replace  nonotes  b(3) title("New business formation") star(* 0.10 ** 0.05 *** 0.01) se label compress nogaps nocon s(coefsum ftest  Specification countycon gcountyFE gyearFE  cluster N r2, fmt(0 0 0 0 0 0 0  %12.0fc %12.3fc)  label("Coefficients (1) + (2)" "F-Test: Sum = 0" "Specification" "Control Variables" "Cohort x County FE" "Cohort x Year FE"  "Clustering" "Observations" "R-squared") ) order(post_treat  post_treat_highov) keep(post_treat  post_treat_highov) noomitted
********************************************************************************
********************************************************************************