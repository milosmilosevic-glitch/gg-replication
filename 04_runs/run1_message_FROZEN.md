You are asked to implement an empirical research design in R. The specification sheet below contains the research question, the variable definitions, the research design in words and the schema of the data file. It is the only source you may use for this task. Do not use web search or other tools.

**Task**

Write one self-contained R script that takes the county-year panel described in the specification sheet, constructs the estimation sample and estimates the model, exactly as the design is described. Use `haven` to read the Stata file and `fixest` for the estimation; other common packages (for example `dplyr` or `data.table`) are allowed.

**Requirements for the script**

1. A single variable `panel_path` at the top holds the path to `county_year_panel.dta`. No other input files.
2. The script runs from top to bottom without manual steps and without interaction.
3. It prints, and writes to a plain text file `run1_results.txt` in the same directory as `panel_path`, the following aggregate quantities only:
   - number of observations in the stacked estimation sample, number of unique counties, number of cohorts;
   - for each cohort: treatment year, number of treated counties, number of control counties;
   - number of unique treated counties and unique control counties overall;
   - the value of the median used for High Oversight and the share of cohort-counties with High Oversight equal to one;
   - for the model: coefficients, standard errors and p-values of Nonattain and of Nonattain × High Oversight, the number of observations used, and R-squared (overall, not within);
   - the implied coefficient of Nonattain for High Oversight equal to one (the sum of the two coefficients) with its standard error and p-value.
4. The script must not print or save individual rows of the data.
5. Comment the code in English so that each design step of the specification sheet can be located.

**Requirements for your answer**

1. You cannot run the code. Do not report or guess any numerical results.
2. Do not ask clarifying questions. Where the specification sheet leaves a choice open or is ambiguous, make the choice you consider most faithful to the described design.
3. After the script, give a numbered list "Assumptions and interpretation choices". For each item state the passage of the specification sheet concerned, the choice you made, the alternative you rejected and your reason.
4. Then give a short list "Points I could not resolve from the specification sheet", if any.

**Specification sheet**

---

# Specification sheet (Run 1)

## 1. Research question

Does exposure to bank regulatory oversight moderate the effect of nonattainment designation on county-level industrial emissions?

## 2. Setting and variable definitions

The unit of observation is the U.S. county-year. Under the Clean Air Act (CAA), the Environmental Protection Agency designates counties that fail federal air quality standards as being in nonattainment status (NAS). Banks can be subject to severe enforcement actions (SEAs) by their regulators: cease-and-desist orders, formal written agreements and prompt corrective actions.

| Variable | Definition |
|---|---|
| CAA Emissions | Total pounds of CAA-covered pollutants reported in the EPA Toxic Release Inventory, summed over all facilities in a county-year and divided by the county's population of the previous year. |
| Nonattainment status | Indicator equal to one if the county is in nonattainment status in the year. |
| Nonattain | Indicator equal to one for a treated county of a cohort in the year in which it is assigned nonattainment status and in the five following years. Zero for that county in the five years before the assignment, and zero for the control counties of the cohort. |
| Bank Regulatory Oversight | Share of a county's small business lending that comes from banks facing an SEA. Each bank's share of the small business loans originated in the county in year t−1 is multiplied by an indicator equal to one if the bank faces an SEA in year t; the products are summed over banks within the county-year. |
| High Oversight | Indicator equal to one if the county's Bank Regulatory Oversight is above the sample median in the period before the nonattainment designation, zero otherwise. |
| GDP Growth | Growth of gross domestic product of the state in which the county is located (%). |
| Labor Force | Natural logarithm of the county's labor force. |
| Unemployment | County unemployment rate (%). |
| Per Capita Income | Natural logarithm of the county's per capita income. |
| Population Growth | Year-over-year growth of the county's population (%). |

## 3. Research design in words

1. **Treatment events.** A county is treated in a given year if it is designated as being in nonattainment status in that year and was not in nonattainment status in the five years before. The design targets the initial switch into nonattainment status.
2. **Cohorts.** All counties treated in the same calendar year form a cohort. For each cohort, build a separate data set containing the treated counties of that cohort and, as controls, all counties that never switch into nonattainment status during the sample period.
3. **Event window.** Within each cohort data set, keep the 11 years centered on the cohort's treatment year: the treatment year, the five years before and the five years after.
4. **Stacking.** Append all cohort data sets into one stacked sample. The unit of observation is the cohort-county-year.
5. **High Oversight.** Classify each county within a cohort by its Bank Regulatory Oversight during the five years before the cohort's treatment year (for control counties: the same calendar years). High Oversight equals one if this pre-period exposure is above the sample median.
6. **Model.** Estimate by OLS on the stacked sample:
   CAA Emissions in year t+1 on Nonattain in year t, the interaction Nonattain × High Oversight, all lower-level interactions and main effects that this interaction requires, and the five control variables measured in year t. Include cohort-by-county fixed effects and cohort-by-year fixed effects; the main effect of High Oversight is absorbed by the cohort-by-county fixed effects. Cluster standard errors at the cohort-county level.
7. **Outliers.** All continuous variables are winsorized at the 1st and 99th percentiles.
8. **Quantities of interest.** The coefficient on Nonattain, the coefficient on Nonattain × High Oversight, and the implied coefficient of Nonattain for counties with High Oversight equal to one (the sum of the two), each with standard error and p-value.

## 4. Data file and panel schema

One Stata file, `county_year_panel.dta`, with one row per county-year. You do not have access to the file; the user runs your code locally.

**State of the file (description of the data, not of the design):**
- Unbalanced panel of county-years from 1999 onward. Not every county is observed in every year.
- County-years with missing control variables or a missing dependent variable have already been removed.
- The dependent variable is already stored as a lead: the row for year t holds CAA emissions of year t+1 divided by the population of year t.
- The control variables are stored at their year-t values.
- The control variables have already been winsorized at the 1st and 99th percentiles, on the county-year panel before county-years with missing values and years before 1999 were removed.
- The dependent variable has already been winsorized at the 1st and 99th percentiles, after these two steps, on the panel as stored in this file.
- Bank Regulatory Oversight is zero for county-years without exposure. It has not been winsorized in the file.

**Variables needed:**

| Concept | Column |
|---|---|
| County identifier (FIPS, numeric) | `county_fips` |
| Year | `year` |
| CAA Emissions, lead (t+1) | `f_caarel2population` |
| Nonattainment status in year t | `overall_nas` |
| Bank Regulatory Oversight in year t | `sev_ea_lendw` |
| GDP Growth | `contr_gdpgr` |
| Unemployment | `contr_uemprate` |
| Labor Force | `contr_laborforce` |
| Population Growth | `contr_pop_gr` |
| Per Capita Income | `contr_percapita_income` |

**Full schema (variable name, storage type, display format, variable label):**

```
name                           type     format   label
county_name                    str28    %28s     COUNTY_NAME
county_fips_str4_5             str5     %9s      
county_fips_int                long     %10.0g   COUNTY_FIPS_int
county_fips                    double   %9.0g    
name_state                     str20    %-9s     
state                          str2     %9s      STATE
state_fips                     str2     %9s      
year                           double   %8.0g    YEAR
v1                             long     %12.0g   
caa_releases                   float    %9.0g    CAA_RELEASES
caa_releases_molweight         float    %9.0g    CAA_RELEASES_molweight
caa_releases_rsei              double   %10.0g   CAA_RELEASES_rsei
noncaa_releases                float    %9.0g    nonCAA_RELEASES
overall_nas                    float    %9.0g    Ind(County in NAS)
laborforce                     long     %12.0g   
contr_laborforce               double   %10.0g   Laborforce
contr_uemprate                 double   %10.0g   Unemployment
percapita_income               long     %12.0g   
contr_percapita_income         float    %9.0g    Per Capita Income
population                     long     %12.0g   
contr_pop_gr                   double   %10.0g   Population Growth
l_population                   long     %12.0g   
contr_population               float    %9.0g    Population
gdp                            double   %10.0g   
contr_gdpgr                    double   %10.0g   GDP Growth
caarel2population              float    %9.0g    
noncaarel2population           float    %9.0g    
f_caarel2population            float    %9.0g    CAA Emissions
f_noncaarel2population         float    %9.0g    Non-CAA Emissions
total_loan_amt_cty             double   %10.0g   
total_loan_amt_cty_ml          double   %10.0g   
total_loan_amt_cty_corr        double   %10.0g   
totalloans2population          float    %9.0g    
totalmlloans2population        float    %9.0g    
totalcorrloans2population      float    %9.0g    
f_totalloans2population        float    %9.0g    All SBL per capita
f_totalmlloans2population      float    %9.0g    SBL >100k per capita
f_totalcorrloans2population    float    %9.0g    SBL Large Rev Only
no_miss                        float    %9.0g    
sev_ea_lendw                   float    %9.0g    
ind_severe_enf                 float    %9.0g    
imp_score_lendw                float    %9.0g    
pre_hight1_lendw               float    %9.0g    
```
