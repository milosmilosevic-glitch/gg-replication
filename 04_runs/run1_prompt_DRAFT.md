# Prompt for Run 1

Status: DRAFT, not frozen. The text between the two rules is the prompt. It is sent as one single message, followed directly by the full text of the frozen specification sheet.

---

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

[Full text of the frozen specification sheet follows here.]
