/*******************************************************************************
Stress test for Table 3, column 2 (preregistered, CLAUDE.md section 5)

Written with AI support (Claude, Claude project). NOT executed by the AI.
The user runs this file after Stage 1 has produced
    2_dta Files/county_year_panel.dta
    2_dta Files/stacked_sample.dta

What it does
  Part A  Re-estimates Table 3, column 2 on the Stage 1 data (baseline).
  Part B  Counts the precondition: unique control counties in the Table 3
          sample that were in nonattainment status (NAS) in at least one
          panel year from 1999 on.
  Part C  Runs exactly one stress test, chosen by the preregistered rule:
            count >= 50 : main variant  = drop these control counties
            count <  50 : substitute    = drop cohort 2004
          split_lendw_ea_pre is taken unchanged from stacked_sample.dta and
          is NOT recomputed.
  Part D  Writes aggregate results only (no individual rows) to
            3_Output Files/stresstest_results.csv
            3_Output Files/stresstest.log

Usage (Stata):
    global path "/Users/milos.milosevic/Documents/gg-data/stage1"
    do "<project folder>/06_stresstest/stresstest.do"
*******************************************************************************/

version 17
set more off
assert "$path" != ""
cd "$path"

cap log close stress
log using "3_Output Files/stresstest.log", replace text name(stress)

global controls   contr_gdpgr contr_uemprate contr_laborforce contr_pop_gr contr_percapita_income
global triple_did post_treat_highov post_highov treat_highov post_treat treat post split_lendw_ea_pre
local  threshold  50

********************************************************************************
*** County-level flag: ever in NAS in the county-year panel (1999 onward)
********************************************************************************
use "2_dta Files/county_year_panel.dta", clear
assert year >= 1999
bys county_fips: egen byte ever_nas = max(overall_nas)
keep county_fips ever_nas
duplicates drop
isid county_fips
tempfile evernas
save `evernas'

********************************************************************************
*** Table 3 sample
********************************************************************************
use "2_dta Files/stacked_sample.dta", clear
keep if main_sample == 1
merge m:1 county_fips using `evernas', keep(master match)
assert _merge == 3
drop _merge

gen byte ctrl_ever_nas = (never_treated == 1 & ever_nas == 1)

********************************************************************************
*** Results file (aggregates only)
********************************************************************************
tempname post
tempfile results
postfile `post' str20 model str40 quantity double value using `results', replace

*** Program: estimate column 2 and post the aggregate results
cap program drop run_col2
program define run_col2
	args label post
	reghdfe f_caarel2population $triple_did $controls, ///
		absorb(county_fips#group_id group_id#year) vce(cluster county_fips#group_id)
	post `post' ("`label'") ("n_obs")          (e(N))
	post `post' ("`label'") ("n_clusters")     (e(N_clust))
	post `post' ("`label'") ("r2")             (e(r2))
	post `post' ("`label'") ("b_nonattain")    (_b[post_treat])
	post `post' ("`label'") ("se_nonattain")   (_se[post_treat])
	post `post' ("`label'") ("b_interaction")  (_b[post_treat_highov])
	post `post' ("`label'") ("se_interaction") (_se[post_treat_highov])
	post `post' ("`label'") ("ci90_lo_interaction") (_b[post_treat_highov] - invttail(e(df_r), 0.05) * _se[post_treat_highov])
	post `post' ("`label'") ("ci90_hi_interaction") (_b[post_treat_highov] + invttail(e(df_r), 0.05) * _se[post_treat_highov])
	post `post' ("`label'") ("ci95_lo_interaction") (_b[post_treat_highov] - invttail(e(df_r), 0.025) * _se[post_treat_highov])
	post `post' ("`label'") ("ci95_hi_interaction") (_b[post_treat_highov] + invttail(e(df_r), 0.025) * _se[post_treat_highov])
	test post_treat = 0
	post `post' ("`label'") ("p_nonattain")    (r(p))
	test post_treat_highov = 0
	post `post' ("`label'") ("p_interaction")  (r(p))
	post `post' ("`label'") ("sum")            (_b[post_treat] + _b[post_treat_highov])
	test post_treat_highov + post_treat = 0
	post `post' ("`label'") ("p_sum")          (r(p))
	tempvar t
	quietly egen byte `t' = tag(county_fips) if e(sample)
	quietly count if `t' == 1
	post `post' ("`label'") ("n_counties")     (r(N))
end

********************************************************************************
*** Part A: baseline (Table 3, column 2 on Stage 1 data)
********************************************************************************
run_col2 baseline `post'
scalar s_b_base = _b[post_treat_highov]

*** Counting is restricted to the estimation sample of column 2
gen byte in_t3 = e(sample)
egen byte tag_county = tag(county_fips) if in_t3 == 1
egen byte tag_unit   = tag(id_new)      if in_t3 == 1

********************************************************************************
*** Part B: precondition count
********************************************************************************
quietly count if tag_county == 1 & treat == 1
local n_treated = r(N)
quietly count if tag_county == 1 & never_treated == 1
local n_control = r(N)
quietly count if tag_county == 1 & ctrl_ever_nas == 1
local n_affected = r(N)

di as text "Unique treated counties:                      " as result `n_treated'
di as text "Unique control counties:                      " as result `n_control'
di as text "Unique control counties ever in NAS (>=1999): " as result `n_affected'

post `post' ("precondition") ("n_treated_counties")       (`n_treated')
post `post' ("precondition") ("n_control_counties")       (`n_control')
post `post' ("precondition") ("n_control_ever_nas")       (`n_affected')
post `post' ("precondition") ("threshold")                (`threshold')

*** Distribution over the High Oversight split (cohort-county units, controls only)
di as text "Control units by ever-NAS status and High Oversight split:"
tab ctrl_ever_nas split_lendw_ea_pre if tag_unit == 1 & never_treated == 1, row
forvalues e = 0/1 {
	forvalues s = 0/1 {
		quietly count if tag_unit == 1 & never_treated == 1 & ctrl_ever_nas == `e' & split_lendw_ea_pre == `s'
		post `post' ("precondition") ("ctrl_units_evernas`e'_highov`s'") (r(N))
	}
}

********************************************************************************
*** Part C: exactly one stress test, chosen by the preregistered rule
********************************************************************************
if `n_affected' >= `threshold' {
	local variant "main"
	di as text "Rule: count >= `threshold' -> main variant (drop control counties ever in NAS)"
	drop if ctrl_ever_nas == 1
}
else {
	local variant "substitute2004"
	di as text "Rule: count < `threshold' -> substitute test (drop cohort 2004)"
	drop if group_id == 2004
}
post `post' ("precondition") ("variant_main_1_substitute_0") (cond("`variant'" == "main", 1, 0))

run_col2 stresstest `post'
scalar s_b_stress = _b[post_treat_highov]
quietly test post_treat_highov = 0
scalar s_p_stress = r(p)

*** Ingredients of the preregistered reading (the user confirms the reading)
scalar s_ratio     = scalar(s_b_stress) / scalar(s_b_base)
scalar s_same_sign = (sign(scalar(s_b_stress)) == sign(scalar(s_b_base)))
post `post' ("reading") ("same_sign_1_yes")              (scalar(s_same_sign))
post `post' ("reading") ("ratio_stress_to_baseline")     (scalar(s_ratio))
post `post' ("reading") ("p_interaction_stress")         (scalar(s_p_stress))

di as text _n "Ingredients of the reading (interaction Nonattain x High Oversight)"
di as text "  variant:                  `variant'"
di as text "  baseline coefficient:     " as result %9.3f scalar(s_b_base)
di as text "  stress-test coefficient:  " as result %9.3f scalar(s_b_stress)
di as text "  same sign:                " as result scalar(s_same_sign)
di as text "  ratio stress / baseline:  " as result %9.3f scalar(s_ratio)
di as text "  p-value in stress test:   " as result %9.3f scalar(s_p_stress)
di as text "Rule (CLAUDE.md section 5): holds = same sign, ratio >= 0.50 and p < 0.10;"
di as text "limited = same sign but ratio < 0.50 or p >= 0.10; overturned (sub-case of limited) = sign change."

********************************************************************************
*** Part D: save aggregates
********************************************************************************
postclose `post'
use `results', clear
format value %15.6f
list, noobs sep(0)
export delimited using "3_Output Files/stresstest_results.csv", replace

log close stress
