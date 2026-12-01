'################################################################################
This script prepares data downloaded from multiple sources. Starting from raw 
data, the file constructs variables, merges datasets, and prepares the final 
sample construction.
################################################################################'
  



################################################################################
### Prepare data environment, install and load necessary packages
################################################################################

### Install pacman if needed
if (!requireNamespace("pacman", quietly = TRUE)) {
  install.packages("pacman")
}

### Install GitHub package if needed
if (!requireNamespace("noncensus", quietly = TRUE)) {
  install.packages("remotes")
  remotes::install_github("ramhiser/noncensus")
}

### Load required packages, installing missing CRAN packages automatically
pacman::p_load(
  data.table,
  tidyverse,
  readxl,
  haven,
  foreign,
  DescTools,
  lubridate,
  stringr,
  purrr,
  janitor,
  skimr,
  gtsummary,
  rstatix,
  corrr,
  flextable,
  plm,
  rio,
  here,
  vtable,
  noncensus
)


### Set Directory
setwd(normalizePath(".", winslash = "/", mustWork = TRUE))
################################################################################


################################################################################
### Prepare raw data on molecular weight of pollutants
################################################################################

input_file <- "0_Raw Data/Pollutant weights/chemical_data_rsei_v2312.csv"
output_file <- "1_Input Files/TRI/molecularweight.dta"


### Load and select variables
data <- read_csv(input_file)

### Keep only selected columns
data <- data %>%
  select(TRIChemID, Chemical, MolecularWeight) %>%
  rename_with(tolower)


### Manually add missing molecular weights
data <- data %>%
  mutate(molecularweight = case_when(
    trichemid == "0008001589" ~ 3213,
    trichemid == "N120" ~ 174.15,
    trichemid == "N511" ~ 62.0049,
    TRUE ~ molecularweight
  ))


### Save as Stata .dta
write_dta(data, output_file)
################################################################################


################################################################################
### Prepare raw data on toxicity of pollutants
################################################################################

### Input / Output paths
input_file <- "0_Raw Data/Pollutant weights/toxicity_data_rsei_v2312.xlsx"
output_file <- "1_Input Files/TRI/rsei_score.dta"

### Load and select variables
data <- read_excel(input_file, sheet = "Toxicity data") %>%
  select(TRIChemID, RfCToxWeight, RfDToxWeight, IURToxWeight, OSFToxWeight) %>%
  rename_with(tolower)

### Scores (Air & Water)
data <- data %>%
  mutate(
    air_score = rfctoxweight,
    air_score = ifelse(is.na(air_score) & !is.na(iurtoxweight), iurtoxweight, air_score),
    air_score = ifelse(!is.na(iurtoxweight) & !is.na(rfctoxweight) & iurtoxweight > rfctoxweight, iurtoxweight, air_score)
  )

data <- data %>%
  mutate(
    water_score = rfdtoxweight,
    water_score = ifelse(is.na(water_score) & !is.na(osftoxweight), osftoxweight, water_score),
    water_score = ifelse(!is.na(osftoxweight) & !is.na(rfdtoxweight) & osftoxweight > rfdtoxweight, osftoxweight, water_score)
  )

### Generate combined RSEI Score
data <- data %>%
  mutate(
    rsei_score = air_score,
    rsei_score = ifelse(is.na(rsei_score) & !is.na(water_score), water_score, rsei_score)
  ) %>%
  filter(!is.na(rsei_score)) %>%
  arrange(rsei_score) %>%
  select(trichemid, rsei_score)

### Create deciles
n <- nrow(data)
nq <- 10

cuts <- ceiling(seq(0, n, length.out = nq + 1))
cuts[1] <- 1  # ensure first index = 1

data$rsei_score_deciles <- NA_integer_

for (i in 1:nq) {
  if (i < nq) {
    cutoff_value <- data$rsei_score[cuts[i + 1]]
    upper_limit <- max(which(data$rsei_score <= cutoff_value))
  } else {
    upper_limit <- n
  }
  lower_limit <- if (i == 1) 1 else max(which(data$rsei_score <= data$rsei_score[cuts[i]])) + 1
  data$rsei_score_deciles[lower_limit:upper_limit] <- i
}

stopifnot(!any(is.na(data$rsei_score_deciles)))

### Reverse and invert
data <- data %>%
  mutate(
    rsei_score = 11 - rsei_score_deciles,
    rsei_score = 1 / rsei_score
  ) %>%
  select(trichemid, rsei_score) %>%
  arrange(rsei_score)

### Save as Stata .dta
write_dta(data, output_file)
################################################################################


################################################################################
### Prepare Map of Pollutants
################################################################################

### Read TRI files once, filter out government-owned and tribe-owned facilities
years <- 1998:2022
TRI_raw_all <- do.call(rbind, lapply(years, function(year) {
  file_name <- paste0("0_Raw Data/TRI/", year, "_us.csv")

  read.csv(file_name) %>%
    filter(X18..FEDERAL.FACILITY == "NO") %>%
    filter(X11..TRIBE == "") %>%
    select(X1..YEAR, X2..TRIFD, X7..COUNTY, X8..ST, X9..ZIP, X34..CHEMICAL, X36..TRI.CHEMICAL.COMPOUND.ID, X47..UNIT.OF.MEASURE, X39..CLEAN.AIR.ACT.CHEMICAL, X62..ON.SITE.RELEASE.TOTAL, X104..TOTAL.RELEASES)
}))

### Select relevant variables
MAP_Chemicals <- TRI_raw_all %>%
  select(X1..YEAR, X36..TRI.CHEMICAL.COMPOUND.ID)

MAP_Chemicals <-MAP_Chemicals %>%
  distinct(X1..YEAR, X36..TRI.CHEMICAL.COMPOUND.ID)

### Filter Map
MAP_Chemicals <-MAP_Chemicals %>%
  filter(X1..YEAR >= 1998 & X1..YEAR <= 2022) %>% # Filter for the years of interest
  group_by(X36..TRI.CHEMICAL.COMPOUND.ID) %>%   # Group by compound ID
  mutate(year_count = n())             # Count the number of years for each compound ID

MAP_Chemicals_f <-MAP_Chemicals %>%
    filter(year_count == 25) %>%                  # Filter for compound IDs observed in all 25 years
    select(-year_count)                           # Remove the year_count column

MAP_Chemicals_f <-MAP_Chemicals_f %>%
  arrange(X36..TRI.CHEMICAL.COMPOUND.ID, X1..YEAR) %>%
  select(-X1..YEAR) %>%
  distinct(X36..TRI.CHEMICAL.COMPOUND.ID)

### Expand Map with Molecular Weights + Toxicity
toxicity <- read_dta("1_Input Files/TRI/rsei_score.dta")
molecular_weight <- read_dta("1_Input Files/TRI/molecularweight.dta")

MAP_Chemicals_expanded <- left_join(MAP_Chemicals_f, toxicity,
                                    by = c("X36..TRI.CHEMICAL.COMPOUND.ID" = "trichemid"))

MAP_Chemicals_expanded <- left_join(MAP_Chemicals_expanded, molecular_weight,
                                    by = c("X36..TRI.CHEMICAL.COMPOUND.ID" = "trichemid"))

names(MAP_Chemicals_expanded)[names(MAP_Chemicals_expanded) == "X36..TRI.CHEMICAL.COMPOUND.ID"] <- "trichemid"

write_dta(MAP_Chemicals_expanded, "1_Input Files/TRI/pollutant_map_expanded.dta")
################################################################################


################################################################################
### County-level pollution
################################################################################

### Filter with pollutant map + add molecular weights & RSEI toxicity scores
TRI_all <- TRI_raw_all %>%
  inner_join(MAP_Chemicals_expanded, by = c("X36..TRI.CHEMICAL.COMPOUND.ID" = "trichemid"))

### Correct for different measurement units
TRI_all <- TRI_all %>%
  mutate(
    X62..ON.SITE.RELEASE.TOTAL = ifelse(X47..UNIT.OF.MEASURE == "Grams", X62..ON.SITE.RELEASE.TOTAL / 453.592, X62..ON.SITE.RELEASE.TOTAL),
    X104..TOTAL.RELEASES = ifelse(X47..UNIT.OF.MEASURE == "Grams", X104..TOTAL.RELEASES / 453.592, X104..TOTAL.RELEASES)
  )

### Calculate pollutant release variables + weighted versions at ZIP level
TRI_all <- TRI_all %>%
  dplyr::group_by(X8..ST, X9..ZIP, X1..YEAR, X36..TRI.CHEMICAL.COMPOUND.ID) %>%
  dplyr::mutate(CAA_RELEASES = sum(X62..ON.SITE.RELEASE.TOTAL[X39..CLEAN.AIR.ACT.CHEMICAL == "YES"])) %>%
  dplyr::mutate(CAA_RELEASES_rsei = rsei_score*sum(X62..ON.SITE.RELEASE.TOTAL[X39..CLEAN.AIR.ACT.CHEMICAL == "YES"])) %>%
  dplyr::mutate(CAA_RELEASES_molweight = sum(X62..ON.SITE.RELEASE.TOTAL[X39..CLEAN.AIR.ACT.CHEMICAL == "YES"])/molecularweight)

TRI_all <- TRI_all %>%
  dplyr::group_by(X8..ST, X9..ZIP, X1..YEAR, X36..TRI.CHEMICAL.COMPOUND.ID) %>%
  dplyr::mutate(nonCAA_RELEASES = sum(X62..ON.SITE.RELEASE.TOTAL[X39..CLEAN.AIR.ACT.CHEMICAL == "NO"]))

TRI_all <- TRI_all %>%
  dplyr::group_by(X8..ST, X9..ZIP, X1..YEAR, X36..TRI.CHEMICAL.COMPOUND.ID) %>%
  mutate(TOTAL_RELEASES = sum(X104..TOTAL.RELEASES)) %>%
  ungroup()

### Collapse to ZIP code level
TRI_all <- TRI_all %>%
  dplyr::group_by(X8..ST, X9..ZIP, X1..YEAR, X36..TRI.CHEMICAL.COMPOUND.ID) %>%
  dplyr::summarize(
    STATE_CODE = first(X8..ST),
    ZIP_CODE = first(X9..ZIP),
    COUNTY_NAME = first(X7..COUNTY),
    POLLUTANT_ID = first(X36..TRI.CHEMICAL.COMPOUND.ID),
    YEAR = first(X1..YEAR),
    CAA_RELEASES = first(CAA_RELEASES),
    CAA_RELEASES_molweight = first(CAA_RELEASES_molweight),
    CAA_RELEASES_rsei = first(CAA_RELEASES_rsei),
    nonCAA_RELEASES = first(nonCAA_RELEASES),
    TOTAL_RELEASES = first(TOTAL_RELEASES),
    .groups = "drop"
  )

TRI_all<-TRI_all %>%
  mutate(ZIP = substr(ZIP_CODE,1,5))

TRI_all <- TRI_all %>%
  select(
    YEAR, ZIP, STATE_CODE, COUNTY_NAME, POLLUTANT_ID,
    CAA_RELEASES, CAA_RELEASES_molweight, CAA_RELEASES_rsei,
    nonCAA_RELEASES, TOTAL_RELEASES
  )

TRI_all<-TRI_all %>%
  group_by(YEAR, POLLUTANT_ID) %>%   # Group by ZIP
  mutate(year_pol_sum = sum(TOTAL_RELEASES))             # Count the number of years for each ZIP

### Correct for not consistently covered pollutants
TRI_all_pollutants_annual <- TRI_all %>%
  group_by(YEAR, POLLUTANT_ID) %>%   # Group by ZIP
  dplyr::summarize(
    year_pol_sum = first(year_pol_sum),
    YEAR = first(YEAR),
    POLLUTANT_ID = first(POLLUTANT_ID),
    .groups = "drop"
  )

TRI_all_pollutants_annual <- TRI_all_pollutants_annual %>%
  group_by(POLLUTANT_ID) %>%
  dplyr::mutate(yoy_change_TRI = (year_pol_sum/dplyr::lag(year_pol_sum) - 1) * 100) %>%
  ungroup()

TRI_all_pollutants_annual <- TRI_all_pollutants_annual %>%
  mutate(yoy_change_TRI = as.numeric(yoy_change_TRI)) %>%
  group_by(POLLUTANT_ID) %>%
  mutate(max_change = max(yoy_change_TRI, na.rm = TRUE)) %>%
  mutate(min_change = min(yoy_change_TRI, na.rm = TRUE)) %>%
  mutate(total_sum = sum(year_pol_sum)) %>%
    ungroup()

TRI_all_pollutants_annual <- TRI_all_pollutants_annual %>%
  filter(!(total_sum == 0 )       )

TRI_all_pollutants_annual <- TRI_all_pollutants_annual %>%
  filter(!(min_change < -80 ))

TRI_all_pollutants_annual <- TRI_all_pollutants_annual %>%
  filter(!(max_change > 500 )       )

TRI_all_pollutants_annual <- TRI_all_pollutants_annual %>%
  arrange(total_sum, POLLUTANT_ID, YEAR)

TRI_all_pollutants_annual <- TRI_all_pollutants_annual %>%
  select(POLLUTANT_ID)

TRI_all_pollutants_annual <- TRI_all_pollutants_annual %>%
  group_by(POLLUTANT_ID) %>%   # Group by ZIP
  dplyr::summarize(
    POLLUTANT_ID = first(POLLUTANT_ID),
    .groups = "drop"
  )

MAP_Chemicals_f2 <- semi_join(MAP_Chemicals_f, TRI_all_pollutants_annual,
                              by = c("X36..TRI.CHEMICAL.COMPOUND.ID" = "POLLUTANT_ID"))

### Retain only consistently covered pollutants
TRI_all<-TRI_all %>%
  inner_join(MAP_Chemicals_f2, by =c("POLLUTANT_ID" = "X36..TRI.CHEMICAL.COMPOUND.ID" ))

### Load ZIP Code County FIPS MAP
### Aggregate to the County level
data(zip_codes)
data(counties)

write.dta(zip_codes, "1_Input Files/TRI/zip_code_map.dta")
################################################################################

TRI_all_fips<- left_join(TRI_all, zip_codes %>%
                           dplyr::select(zip, fips),
                                  by = c("ZIP" = "zip"),
                                  unmatched = "drop")

TRI_all_fips$CAA_RELEASES_molweight[is.na(TRI_all_fips$CAA_RELEASES_molweight)] <- 0

TRI_all_fips <- TRI_all_fips %>%
  dplyr::group_by(fips, YEAR) %>%
  dplyr::summarize(
    COUNTY_FIPS_int = first(fips),
    YEAR = first(YEAR),
    STATE = first(STATE_CODE),
    COUNTY_NAME = first(COUNTY_NAME),
    CAA_RELEASES = sum(CAA_RELEASES),
    CAA_RELEASES_molweight = sum(CAA_RELEASES_molweight),
    CAA_RELEASES_rsei = sum(CAA_RELEASES_rsei),
    nonCAA_RELEASES = sum(nonCAA_RELEASES),
    .groups = "drop"
  )

### Duplicates
TRI_all_fips <- TRI_all_fips %>%
  group_by(COUNTY_FIPS_int, YEAR) %>%
  mutate(dummy = as.integer(duplicated(COUNTY_FIPS_int, YEAR))) %>%
  ungroup()
###
TRI_all_fips <- TRI_all_fips %>%
  select(-dummy)

TRI_all_fips <- TRI_all_fips %>%
  select(-any_of("helper"))

### write final CSV file containing county-level emissions
write.csv(TRI_all_fips, "1_Input Files/TRI/TRI_releases_county_final.csv")
################################################################################


################################################################################
### Calculate number of TRI facilities by FIPS
################################################################################

### Use pre-join TRI rows so facility counts remain unrestricted by pollutant map
TRI_facility_count <- TRI_raw_all %>%
  select(X2..TRIFD, X9..ZIP, X1..YEAR) %>%
  unique()

TRI_facility_count <- TRI_facility_count %>%
  mutate(ZIP = substr(X9..ZIP, 1, 5))

TRI_facility_count_fips<- left_join(TRI_facility_count, zip_codes %>%
                           dplyr::select(zip, fips),
                         by = c("ZIP" = "zip"),
                         unmatched = "drop")

### Count number of unique Facility IDs per County-Year
TRI_facility_count_fips <- TRI_facility_count_fips %>%
  dplyr::group_by(fips, X1..YEAR) %>%
  mutate(TOTAL_N_FAC = n_distinct(X2..TRIFD)) %>%
  ungroup()

### Drop Duplicates
TRI_facility_count_fips <- TRI_facility_count_fips %>%
  dplyr::group_by(fips, X1..YEAR) %>%
  dplyr::summarize(
    COUNTY_FIPS_int = first(fips),
    YEAR = first(X1..YEAR),
    TOTAL_N_FAC = first(TOTAL_N_FAC),
    .groups = "drop"
  )

TRI_facility_count_fips <- TRI_facility_count_fips %>%
  select(- X1..YEAR, -fips)

### write dta file
write.dta(TRI_facility_count_fips, "1_Input Files/TRI/TRI_n_facility.dta")
################################################################################

################################################################################
### Get facility IDs
################################################################################

TRI_facility_ids <- TRI_raw_all %>%
  rename("trichemid" = "X36..TRI.CHEMICAL.COMPOUND.ID") %>%
  inner_join(MAP_Chemicals_expanded, by = "trichemid") %>%
  select(X2..TRIFD) %>%
  unique()

colnames(TRI_facility_ids)[colnames(TRI_facility_ids) == "X2..TRIFD"] <- "tri_id"
write_dta(TRI_facility_ids,  "1_Input Files/TRI/TRI_facility_ids.dta")
rm(TRI_all, TRI_all_fips, TRI_facility_count, TRI_facility_count_fips, TRI_facility_ids, TRI_raw_all)
################################################################################


#################################################################################
### Prepare County-level EPA NAS Data
#################################################################################

EPA_NAS <- read_excel("0_Raw Data/EPA NAS/phistory.xls")

reshaped_nas <- EPA_NAS %>%
  pivot_longer(cols = starts_with("pw_"),
               names_to = "year",
               values_to = "pw",
               names_transform = list(year = ~ substr(., 4, 7)))

reshaped_nas$COUNTY_FIPS_int <- as.integer(paste0(reshaped_nas$fips_state,reshaped_nas$fips_cnty))

nas_pollutant_map <- list(
  pw_PM = "PM-",
  pw_OZ = "Ozone",
  pw_SD = "Sulfur",
  pw_LD = "Lead",
  pw_CM = "Monoxide",
  pw_ND = "Nitrogen"
)

for (var in names(nas_pollutant_map)) {
  pattern <- nas_pollutant_map[[var]]
  reshaped_nas[[var]] <- ifelse(grepl(pattern, reshaped_nas$pollutant) & reshaped_nas$pw == "P", 1,
                                ifelse(grepl(pattern, reshaped_nas$pollutant) & reshaped_nas$pw == "W", 2, 0))
  reshaped_nas[[var]][is.na(reshaped_nas[[var]])] <- 0
}

variables_to_process <- c("pw_PM", "pw_SD", "pw_OZ", "pw_LD", "pw_CM", "pw_ND")
for (i in variables_to_process) {
  reshaped_nas <- reshaped_nas %>%
    group_by(COUNTY_FIPS_int, year) %>%
    mutate(!!paste0("max_", i) := max(!!sym(i))) %>%
    ungroup()
}

reshaped_nas = reshaped_nas %>%
  dplyr::select( year, COUNTY_FIPS_int, max_pw_PM, max_pw_SD, max_pw_OZ, max_pw_LD, max_pw_CM, max_pw_ND)

reshaped_nas <- reshaped_nas %>%
  rename_at(vars(starts_with("max_")), ~gsub("max_", "", .))

### Check Duplicates
reshaped_nas <- reshaped_nas %>%
  group_by(COUNTY_FIPS_int, year) %>%
  mutate(dummy = as.integer(duplicated(COUNTY_FIPS_int,year))) %>%
  ungroup()

### Reduce dataset and remove duplicates
reshaped_nas = reshaped_nas %>% dplyr::select( year, COUNTY_FIPS_int, pw_PM, pw_SD, pw_OZ, pw_LD, pw_CM, pw_ND)
reshaped_nas= unique(reshaped_nas)

reshaped_nas <- reshaped_nas %>%
  mutate(YEAR = as.numeric(year))

reshaped_nas <- reshaped_nas %>%
  arrange(COUNTY_FIPS_int, YEAR)

### Duplicates check
reshaped_nas <- reshaped_nas %>%
  group_by(COUNTY_FIPS_int, year) %>%
  mutate(dummy = as.integer(duplicated(COUNTY_FIPS_int,year))) %>%
  ungroup()
### No duplicates

### write dta file
write.dta(reshaped_nas, "1_Input Files/EPA NAS/epa_nas.dta")
################################################################################


################################################################################
### Process County Controls
################################################################################


################################################################################
### Employment Data
################################################################################

input_folder <- "0_Raw Data/County Controls/Employment/"
output_file  <- "0_Raw Data/County Controls/county_employment_controls.csv"

### Get all Excel files
file_list <- list.files(path = input_folder, pattern = "\\.xlsx$", full.names = TRUE)

### Define processing function
process_file <- function(file_path) {
  ### Read Excel file (skip first empty 4 rows)
  df <- read_excel(file_path, skip = 4)

  ### Rename columns (based on Stata script)
  colnames(df)[1:10] <- c("laus_code", "state_fips", "county_fips", "county_name_state",
                          "year", "F", "laborforce", "n_employed", "n_unemployed", "pc_unemployed")

  ### Keep relevant variables and clean
  df <- df %>%
    mutate(across(c(laborforce, n_employed, n_unemployed, year), as.numeric),
           contr_laborforce = log(1 + laborforce),
           contr_uemprate   = n_unemployed / laborforce,
           county = paste0(state_fips, county_fips)) %>%
    select(county, year, laborforce, contr_laborforce, contr_uemprate)

  return(df)
}

### Import and process all files
all_data <- map_dfr(file_list, process_file)

### Final clean-up
final_data <- all_data %>%
  mutate(contr_uemprate = contr_uemprate * 100) %>%
  arrange(county, year)

### Save final dataset
write_csv(final_data, output_file)
################################################################################

################################################################################
### GDP Data
################################################################################

### Paths
gdp_folder <- "0_Raw Data/County Controls/GDP/"
output_file <- "0_Raw Data/County Controls/state_gdp_controls.csv"

### Helper: standardize names
clean_names <- function(df) {
  names(df) <- tolower(as.character(names(df)))
  df
}

process_gdp_file <- function(file_name, year_min = -Inf, year_max = Inf) {
  gdp_data <- read_csv(
    file.path(gdp_folder, file_name),
    col_types = cols(.default = "c")
  ) %>%
    clean_names() %>%
    mutate(linecode = as.numeric(linecode)) %>%
    filter(linecode == 1) %>%
    mutate(
      state_fips = str_sub(geofips, 1, 2),
      name_state = geoname
    )

  year_cols <- grep("^[0-9]{4}$", names(gdp_data), value = TRUE)

  gdp_data %>%
    select(name_state, state_fips, all_of(year_cols)) %>%
    pivot_longer(
      cols = all_of(year_cols),
      names_to = "year",
      values_to = "gdp"
    ) %>%
    mutate(
      year = as.numeric(year),
      gdp = as.numeric(gdp)
    ) %>%
    filter(year >= year_min & year <= year_max)
}

### Import & process GDP files
gdp_97_22 <- process_gdp_file("SAGDP2N__ALL_AREAS_1997_2022.csv")
gdp_90_97 <- process_gdp_file("SAGDP2S__ALL_AREAS_1963_1997.csv", 1990, 1996)

### Combine both datasets
gdp_all <- bind_rows(gdp_90_97, gdp_97_22) %>%
  arrange(state_fips, year)

### Compute GDP growth (% change)
gdp_all <- gdp_all %>%
  group_by(state_fips) %>%
  arrange(year) %>%
  mutate(contr_gdpgr = (gdp - dplyr::lag(gdp)) / dplyr::lag(gdp) * 100) %>%
  ungroup()

gdp_all <- gdp_all %>%
  arrange(state_fips, year)

### Save final CSV
write_csv(gdp_all, output_file)
################################################################################


################################################################################
### Demographics Data
################################################################################

### Paths
input_file  <- "0_Raw Data/County Controls/Demographics/County_econ_profile_1969_2021.csv"
output_pop  <- "0_Raw Data/County Controls/county_population_controls.csv"
output_inc  <- "0_Raw Data/County Controls/county_percapita_income_controls.csv"

### Import CSV (all as text for safety)
df <- read_csv(input_file, col_types = cols(.default = "c"), show_col_types = FALSE) %>%
  rename_with(tolower)

### Keep only the desired variables and clean base fields
df <- df %>%
  mutate(linecode = as.numeric(linecode)) %>%
  mutate(county_fips = str_sub(geofips, 1, 5)) %>%
  select(-region, -tablename)

### Standardize year column names (remove "year_" prefix)
names(df) <- str_replace(names(df), "^year_", "")

### Drop unwanted FIPS (where last 3 digits == "000" or too short)
df <- df %>%
  mutate(
    fips_len = nchar(county_fips),
    county_fips3 = ifelse(fips_len == 4, substr(county_fips, 2, 4),
                          ifelse(fips_len == 5, substr(county_fips, 3, 5), NA))
  ) %>%
  filter(!county_fips3 %in% c("000"), fips_len >= 4) %>%
  select(-county_fips3, -fips_len)

################################################################################
### Population (linecode 100)
################################################################################

county_population <- df %>%
  filter(linecode == 100)

county_population_long <- county_population %>%
  pivot_longer(
    cols = matches("^[0-9]{4}$"),
    names_to = "year",
    values_to = "population"
  ) %>%
  mutate(
    year = as.integer(year),
    population = as.numeric(population)
  ) %>%
  select(county_fips, year, population) %>%
  filter(year >= 1990) %>%
  arrange(county_fips, year)

### Compute Population growth (% change)
county_population_long <- county_population_long %>%
  group_by(county_fips) %>%
  arrange(year) %>%
  mutate(contr_pop_gr = (population - dplyr::lag(population)) / dplyr::lag(population) * 100) %>%
  mutate(l_population = dplyr::lag(population)) %>%
  ungroup()

write_csv(county_population_long, output_pop)

################################################################################
### Per Capita Income (linecode 110)
################################################################################

percapita_income <- df %>%
  filter(linecode == 110)

percapita_income_long <- percapita_income %>%
  pivot_longer(
    cols = matches("^[0-9]{4}$"),
    names_to = "year",
    values_to = "percapita_income"
  ) %>%
  mutate(
    year = as.integer(year),
    percapita_income = as.numeric(percapita_income)
  ) %>%
  select(county_fips, year, percapita_income) %>%
  filter(year >= 1990) %>%
  arrange(county_fips, year)

write_csv(percapita_income_long, output_inc)
################################################################################

################################################################################
### Import economic controls
################################################################################
GDP_CON = read.csv("0_Raw Data/County Controls/state_gdp_controls.csv")
EMPL_CON = read.csv("0_Raw Data/County Controls/county_employment_controls.csv")
INCOME_CON = read.csv("0_Raw Data/County Controls/county_percapita_income_controls.csv")
POPULATION_CON = read.csv("0_Raw Data/County Controls/county_population_controls.csv")

GDP_CON <- GDP_CON %>%
  mutate(state_fips = as.character(state_fips))

EMPL_CON <- EMPL_CON %>%
  mutate(county = as.integer(county)) %>%
  filter(!is.na(county))

### write dta files
write_dta(GDP_CON, "1_Input Files/County Controls/state_gdp_controls.dta")
write_dta(EMPL_CON, "1_Input Files/County Controls/county_employment_controls.dta")
write_dta(INCOME_CON, "1_Input Files/County Controls/county_percapita_income_controls.dta")
write_dta(POPULATION_CON, "1_Input Files/County Controls/county_population_controls.dta")
###################################################################################


################################################################################
### Clean up environment
################################################################################

rm(list = setdiff(
  names(which(sapply(ls(), function(x) is.data.frame(get(x))))),
  c("GDP_CON", "INCOME_CON", "EMPL_CON", "POPULATION_CON")
))



################################################################################
### Small business lending
################################################################################

### import 1996
SB_1996 <- read.delim("0_Raw Data/CRA/1996exp_discl.dat", header = FALSE)
SB_1996 <- SB_1996 %>%
  mutate(TABLE = substr(V1,1,4)) %>%
  mutate(RESP_ID = substr(V1,5,14)) %>%
  mutate(AGENCY_CODE = substr(V1,15,15)) %>%
  mutate(YEAR = substr(V1,16,19)) %>%
  mutate(LOAN_TYPE = substr(V1,20,20)) %>%
  mutate(ACTION = substr(V1,21,21)) %>%
  mutate(STATE = substr(V1,22,23)) %>%
  mutate(COUNTY = substr(V1,24,26)) %>%
  mutate(MSA = substr(V1,27,30)) %>%
  mutate(ASS_AREA = substr(V1,31,34)) %>%
  mutate(PARRTIAL_COUNTY = substr(V1,35,35)) %>%
  mutate(SPLIT_COUNTY = substr(V1,36,36)) %>%
  mutate(POP_CLASS = substr(V1,37,37)) %>%
  mutate(INCOME_GRP = substr(V1,38,41)) %>%
  mutate(REP_LEVEL = substr(V1,42,43)) %>%
  mutate(N_SBL_l100k = substr(V1,44,49)) %>%
  mutate(AMT_SBL_l100k = substr(V1,50,57)) %>%
  mutate(N_SBL_250_100k = substr(V1,58,63)) %>%
  mutate(AMT_SBL_250_100k = substr(V1,64,71)) %>%
  mutate(N_SBL_1m_250k = substr(V1,72,77)) %>%
  mutate(AMT_SBL_1m_250k = substr(V1,78,85)) %>%
  mutate(N_SBL_BUS_l1mrev = substr(V1,86,91)) %>%
  mutate(AMT_SBL_BUS_l1mrev = substr(V1,92,99)) %>%
  mutate(N_SBL_repAFF = substr(V1,100,105)) %>%
  mutate(AMT_SBL_repAFF = substr(V1,106,113))

### ---- Keep only the loan origination table ----
SB_1996 <- SB_1996 %>%
  filter(TABLE == "D1-1")

### ---- Drop the totals in between ----
SB_1996 <- SB_1996 %>%
  filter(REP_LEVEL != "04") %>%
  filter(REP_LEVEL != "06") %>%
  filter(REP_LEVEL != "08") %>%
  filter(REP_LEVEL != "10") %>%
  filter(REP_LEVEL != "20") %>%
  filter(REP_LEVEL != "30") %>%
  filter(REP_LEVEL != "40") %>%
  filter(REP_LEVEL != "50") %>%
  filter(REP_LEVEL != "60")

SB_1996 <- SB_1996 %>%
  select(-V1, REP_LEVEL)

SB_1996 <- SB_1996 %>%
  mutate(COUNTY_FIPS = paste0(STATE, COUNTY))

SB_1996 <- SB_1996 %>%
  arrange(RESP_ID, COUNTY_FIPS)

SB_1996 <- SB_1996 %>%
  mutate(N_SBL_l100k = as.integer(N_SBL_l100k)) %>%
  mutate(N_SBL_250_100k = as.integer(N_SBL_250_100k)) %>%
  mutate(N_SBL_1m_250k = as.integer(N_SBL_1m_250k)) %>%
  mutate(N_SBL_BUS_l1mrev = as.integer(N_SBL_BUS_l1mrev)) %>%
  mutate(N_SBL_repAFF = as.integer(N_SBL_repAFF)) %>%
  mutate(AMT_SBL_l100k = as.integer(AMT_SBL_l100k)) %>%
  mutate(AMT_SBL_250_100k = as.integer(AMT_SBL_250_100k)) %>%
  mutate(AMT_SBL_1m_250k = as.integer(AMT_SBL_1m_250k)) %>%
  mutate(AMT_SBL_BUS_l1mrev = as.integer(AMT_SBL_BUS_l1mrev)) %>%
  mutate(AMT_SBL_repAFF = as.integer(AMT_SBL_repAFF))

SB_1996 <- SB_1996 %>%
  dplyr::group_by(RESP_ID, COUNTY_FIPS) %>%
  dplyr::summarize(
    RESP_ID = first(RESP_ID),
    COUNTY_FIPS = first(COUNTY_FIPS),
    YEAR = first(YEAR),
    STATE = first(STATE),
    COUNTY = first(COUNTY),
    POP_CLASS = first(POP_CLASS),
    SPLIT_COUNTY = first(SPLIT_COUNTY),
    MSA = first(MSA),
    N_SBL_l100k = sum(N_SBL_l100k),
    N_SBL_250_100k = sum(N_SBL_250_100k),
    N_SBL_1m_250k = sum(N_SBL_1m_250k),
    N_SBL_BUS_l1mrev = sum(N_SBL_BUS_l1mrev),
    N_SBL_repAFF = sum(N_SBL_repAFF),
    AMT_SBL_l100k = sum(AMT_SBL_l100k),
    AMT_SBL_250_100k = sum(AMT_SBL_250_100k),
    AMT_SBL_1m_250k = sum(AMT_SBL_1m_250k),
    AMT_SBL_BUS_l1mrev = sum(AMT_SBL_BUS_l1mrev),
    AMT_SBL_repAFF = sum(AMT_SBL_repAFF),
    .groups = "drop"
  )

### import 1997-2003
### New structure (one digit more for the TABLE)
years <- 1997:2003

### Create separate data frames for each year

for (year in years) {
  ### Construct the file name for the current year
  file_name <- paste0("0_Raw Data/CRA/", year, "exp_discl.dat")

  ### Read the data for the current year
  data <- read.delim(file_name, header = FALSE)

  ### Extract columns from the original data
  data <- data %>%
    mutate(TABLE = substr(V1,1,5)) %>%
    mutate(RESP_ID = substr(V1,6,15)) %>%
    mutate(AGENCY_CODE = substr(V1,16,16)) %>%
    mutate(YEAR = substr(V1,17,20)) %>%
    mutate(LOAN_TYPE = substr(V1,21,21)) %>%
    mutate(ACTION = substr(V1,22,22)) %>%
    mutate(STATE = substr(V1,23,24)) %>%
    mutate(COUNTY = substr(V1,25,27)) %>%
    mutate(MSA = substr(V1,28,31)) %>%
    mutate(ASS_AREA = substr(V1,32,35)) %>%
    mutate(PARRTIAL_COUNTY = substr(V1,36,36)) %>%
    mutate(SPLIT_COUNTY = substr(V1,37,37)) %>%
    mutate(POP_CLASS = substr(V1,38,38)) %>%
    mutate(INCOME_GRP = substr(V1,39,41)) %>%
    mutate(REP_LEVEL = substr(V1,42,44)) %>%
    mutate(N_SBL_l100k = substr(V1,45,50)) %>%
    mutate(AMT_SBL_l100k = substr(V1,51,58)) %>%
    mutate(N_SBL_250_100k = substr(V1,59,64)) %>%
    mutate(AMT_SBL_250_100k = substr(V1,65,72)) %>%
    mutate(N_SBL_1m_250k = substr(V1,73,78)) %>%
    mutate(AMT_SBL_1m_250k = substr(V1,79,86)) %>%
    mutate(N_SBL_BUS_l1mrev = substr(V1,87,92)) %>%
    mutate(AMT_SBL_BUS_l1mrev = substr(V1,93,100)) %>%
    mutate(N_SBL_repAFF = substr(V1,101,106)) %>%
    mutate(AMT_SBL_repAFF = substr(V1,107,114))

  ### Keep only the loan origination table
  data <- data %>%
    filter(TABLE == "D1-1 ")

  ### Drop the totals in between
  data <- data %>%
    filter(REP_LEVEL != "04") %>%
    filter(REP_LEVEL != "06") %>%
    filter(REP_LEVEL != "08") %>%
    filter(REP_LEVEL != "10") %>%
    filter(REP_LEVEL != "20") %>%
    filter(REP_LEVEL != "30") %>%
    filter(REP_LEVEL != "40") %>%
    filter(REP_LEVEL != "50") %>%
    filter(REP_LEVEL != "60")

  ### Create COUNTY_FIPS
  data <- data %>%
    mutate(COUNTY_FIPS = paste0(STATE, COUNTY))

  ### Sort the data
  data <- data %>%
    arrange(RESP_ID, COUNTY_FIPS)

  ### Convert columns to integer data type
  data <- data %>%
    mutate(N_SBL_l100k = as.integer(N_SBL_l100k)) %>%
    mutate(N_SBL_250_100k = as.integer(N_SBL_250_100k)) %>%
    mutate(N_SBL_1m_250k = as.integer(N_SBL_1m_250k)) %>%
    mutate(N_SBL_BUS_l1mrev = as.integer(N_SBL_BUS_l1mrev)) %>%
    mutate(N_SBL_repAFF = as.integer(N_SBL_repAFF)) %>%
    mutate(AMT_SBL_l100k = as.integer(AMT_SBL_l100k)) %>%
    mutate(AMT_SBL_250_100k = as.integer(AMT_SBL_250_100k)) %>%
    mutate(AMT_SBL_1m_250k = as.integer(AMT_SBL_1m_250k)) %>%
    mutate(AMT_SBL_BUS_l1mrev = as.integer(AMT_SBL_BUS_l1mrev)) %>%
    mutate(AMT_SBL_repAFF = as.integer(AMT_SBL_repAFF))

  ### Group and summarize the data
  data <- data %>%
    dplyr::group_by(RESP_ID, COUNTY_FIPS) %>%
    dplyr::summarize(
      RESP_ID = first(RESP_ID),
      COUNTY_FIPS = first(COUNTY_FIPS),
      YEAR = first(YEAR),
      STATE = first(STATE),
      COUNTY = first(COUNTY),
      POP_CLASS = first(POP_CLASS),
      SPLIT_COUNTY = first(SPLIT_COUNTY),
      MSA = first(MSA),
      N_SBL_l100k = sum(N_SBL_l100k),
      N_SBL_250_100k = sum(N_SBL_250_100k),
      N_SBL_1m_250k = sum(N_SBL_1m_250k),
      N_SBL_BUS_l1mrev = sum(N_SBL_BUS_l1mrev),
      N_SBL_repAFF = sum(N_SBL_repAFF),
      AMT_SBL_l100k = sum(AMT_SBL_l100k),
      AMT_SBL_250_100k = sum(AMT_SBL_250_100k),
      AMT_SBL_1m_250k = sum(AMT_SBL_1m_250k),
      AMT_SBL_BUS_l1mrev = sum(AMT_SBL_BUS_l1mrev),
      AMT_SBL_repAFF = sum(AMT_SBL_repAFF),
      .groups = "drop"
    )

  ### Assign the processed data to a data frame
  assign(paste0("SB_", year), data)
}


### import 2004-2015
### New structure (one digit more for the MSA codes, also changes in length of loan-related strings in the end)
years <- 2004:2015

### Create separate data frames for each year

for (year in years) {
  ### Construct the file name for the current year
  file_name <- paste0("0_Raw Data/CRA/", year, "exp_discl.dat")

  ### Read the data for the current year
  data <- read.delim(file_name, header = FALSE)

  ### Extract columns from the original data
  data <- data %>%
    mutate(TABLE = substr(V1,1,5)) %>%
    mutate(RESP_ID = substr(V1,6,15)) %>%
    mutate(AGENCY_CODE = substr(V1,16,16)) %>%
    mutate(YEAR = substr(V1,17,20)) %>%
    mutate(LOAN_TYPE = substr(V1,21,21)) %>%
    mutate(ACTION = substr(V1,22,22)) %>%
    mutate(STATE = substr(V1,23,24)) %>%
    mutate(COUNTY = substr(V1,25,27)) %>%
    mutate(MSA = substr(V1,28,32)) %>%
    mutate(ASS_AREA = substr(V1,33,36)) %>%
    mutate(PARRTIAL_COUNTY = substr(V1,37,37)) %>%
    mutate(SPLIT_COUNTY = substr(V1,38,38)) %>%
    mutate(POP_CLASS = substr(V1,39,39)) %>%
    mutate(INCOME_GRP = substr(V1,40,42)) %>%
    mutate(REP_LEVEL = substr(V1,43,45)) %>%
    mutate(N_SBL_l100k = substr(V1,46,55)) %>%
    mutate(AMT_SBL_l100k = substr(V1,56,65)) %>%
    mutate(N_SBL_250_100k = substr(V1,66,75)) %>%
    mutate(AMT_SBL_250_100k = substr(V1,76,85)) %>%
    mutate(N_SBL_1m_250k = substr(V1,86,95)) %>%
    mutate(AMT_SBL_1m_250k = substr(V1,96,105)) %>%
    mutate(N_SBL_BUS_l1mrev = substr(V1,106,115)) %>%
    mutate(AMT_SBL_BUS_l1mrev = substr(V1,116,125)) %>%
    mutate(N_SBL_repAFF = substr(V1,126,135)) %>%
    mutate(AMT_SBL_repAFF = substr(V1,136,145))

  ### Keep only the loan origination table
  data <- data %>%
    filter(TABLE == "D1-1 ")

  ### Drop the totals in between
  data <- data %>%
    filter(REP_LEVEL != "04") %>%
    filter(REP_LEVEL != "06") %>%
    filter(REP_LEVEL != "08") %>%
    filter(REP_LEVEL != "10") %>%
    filter(REP_LEVEL != "20") %>%
    filter(REP_LEVEL != "30") %>%
    filter(REP_LEVEL != "40") %>%
    filter(REP_LEVEL != "50") %>%
    filter(REP_LEVEL != "60")

  ### Create COUNTY_FIPS
  data <- data %>%
    mutate(COUNTY_FIPS = paste0(STATE, COUNTY))

  ### Sort the data
  data <- data %>%
    arrange(RESP_ID, COUNTY_FIPS)

  ### Convert columns to integer data type
  data <- data %>%
    mutate(N_SBL_l100k = as.integer(N_SBL_l100k)) %>%
    mutate(N_SBL_250_100k = as.integer(N_SBL_250_100k)) %>%
    mutate(N_SBL_1m_250k = as.integer(N_SBL_1m_250k)) %>%
    mutate(N_SBL_BUS_l1mrev = as.integer(N_SBL_BUS_l1mrev)) %>%
    mutate(N_SBL_repAFF = as.integer(N_SBL_repAFF)) %>%
    mutate(AMT_SBL_l100k = as.integer(AMT_SBL_l100k)) %>%
    mutate(AMT_SBL_250_100k = as.integer(AMT_SBL_250_100k)) %>%
    mutate(AMT_SBL_1m_250k = as.integer(AMT_SBL_1m_250k)) %>%
    mutate(AMT_SBL_BUS_l1mrev = as.integer(AMT_SBL_BUS_l1mrev)) %>%
    mutate(AMT_SBL_repAFF = as.integer(AMT_SBL_repAFF))

  ### Group and summarize the data
  data <- data %>%
    dplyr::group_by(RESP_ID, COUNTY_FIPS) %>%
    dplyr::summarize(
      RESP_ID = first(RESP_ID),
      COUNTY_FIPS = first(COUNTY_FIPS),
      YEAR = first(YEAR),
      STATE = first(STATE),
      COUNTY = first(COUNTY),
      POP_CLASS = first(POP_CLASS),
      SPLIT_COUNTY = first(SPLIT_COUNTY),
      MSA = first(MSA),
      N_SBL_l100k = sum(N_SBL_l100k),
      N_SBL_250_100k = sum(N_SBL_250_100k),
      N_SBL_1m_250k = sum(N_SBL_1m_250k),
      N_SBL_BUS_l1mrev = sum(N_SBL_BUS_l1mrev),
      N_SBL_repAFF = sum(N_SBL_repAFF),
      AMT_SBL_l100k = sum(AMT_SBL_l100k),
      AMT_SBL_250_100k = sum(AMT_SBL_250_100k),
      AMT_SBL_1m_250k = sum(AMT_SBL_1m_250k),
      AMT_SBL_BUS_l1mrev = sum(AMT_SBL_BUS_l1mrev),
      AMT_SBL_repAFF = sum(AMT_SBL_repAFF),
      .groups = "drop"
    )

  ### Assign the processed data to a data frame
  assign(paste0("SB_", year), data)
}

### import 2016-2021
### New structure (individual dat files per table)
years <- 2016:2021

### Create separate data frames for each year

for (year in years) {
  ### Construct the file name for the current year
  file_name <- paste0("0_Raw Data/CRA/", year, "exp_discl.dat")

  ### Read the data for the current year
  data <- read.delim(file_name, header = FALSE)

  ### Extract columns from the original data
  data <- data %>%
    mutate(TABLE = substr(V1,1,5)) %>%
    mutate(RESP_ID = substr(V1,6,15)) %>%
    mutate(AGENCY_CODE = substr(V1,16,16)) %>%
    mutate(YEAR = substr(V1,17,20)) %>%
    mutate(LOAN_TYPE = substr(V1,21,21)) %>%
    mutate(ACTION = substr(V1,22,22)) %>%
    mutate(STATE = substr(V1,23,24)) %>%
    mutate(COUNTY = substr(V1,25,27)) %>%
    mutate(MSA = substr(V1,28,32)) %>%
    mutate(ASS_AREA = substr(V1,33,36)) %>%
    mutate(PARRTIAL_COUNTY = substr(V1,37,37)) %>%
    mutate(SPLIT_COUNTY = substr(V1,38,38)) %>%
    mutate(POP_CLASS = substr(V1,39,39)) %>%
    mutate(INCOME_GRP = substr(V1,40,42)) %>%
    mutate(REP_LEVEL = substr(V1,43,45)) %>%
    mutate(N_SBL_l100k = substr(V1,46,55)) %>%
    mutate(AMT_SBL_l100k = substr(V1,56,65)) %>%
    mutate(N_SBL_250_100k = substr(V1,66,75)) %>%
    mutate(AMT_SBL_250_100k = substr(V1,76,85)) %>%
    mutate(N_SBL_1m_250k = substr(V1,86,95)) %>%
    mutate(AMT_SBL_1m_250k = substr(V1,96,105)) %>%
    mutate(N_SBL_BUS_l1mrev = substr(V1,106,115)) %>%
    mutate(AMT_SBL_BUS_l1mrev = substr(V1,116,125)) %>%
    mutate(N_SBL_repAFF = substr(V1,126,135)) %>%
    mutate(AMT_SBL_repAFF = substr(V1,136,145))

  ### Keep only the loan origination table
  data <- data %>%
    filter(TABLE == "D1-1 ")

  ### Drop the totals in between
  data <- data %>%
    filter(REP_LEVEL != "04") %>%
    filter(REP_LEVEL != "06") %>%
    filter(REP_LEVEL != "08") %>%
    filter(REP_LEVEL != "10") %>%
    filter(REP_LEVEL != "20") %>%
    filter(REP_LEVEL != "30") %>%
    filter(REP_LEVEL != "40") %>%
    filter(REP_LEVEL != "50") %>%
    filter(REP_LEVEL != "60")

  ### Create COUNTY_FIPS
  data <- data %>%
    mutate(COUNTY_FIPS = paste0(STATE, COUNTY))

  ### Sort the data
  data <- data %>%
    arrange(RESP_ID, COUNTY_FIPS)

  ### Convert columns to integer data type
  data <- data %>%
    mutate(N_SBL_l100k = as.integer(N_SBL_l100k)) %>%
    mutate(N_SBL_250_100k = as.integer(N_SBL_250_100k)) %>%
    mutate(N_SBL_1m_250k = as.integer(N_SBL_1m_250k)) %>%
    mutate(N_SBL_BUS_l1mrev = as.integer(N_SBL_BUS_l1mrev)) %>%
    mutate(N_SBL_repAFF = as.integer(N_SBL_repAFF)) %>%
    mutate(AMT_SBL_l100k = as.integer(AMT_SBL_l100k)) %>%
    mutate(AMT_SBL_250_100k = as.integer(AMT_SBL_250_100k)) %>%
    mutate(AMT_SBL_1m_250k = as.integer(AMT_SBL_1m_250k)) %>%
    mutate(AMT_SBL_BUS_l1mrev = as.integer(AMT_SBL_BUS_l1mrev)) %>%
    mutate(AMT_SBL_repAFF = as.integer(AMT_SBL_repAFF))

  ### Group and summarize the data
  data <- data %>%
    dplyr::group_by(RESP_ID, COUNTY_FIPS) %>%
    dplyr::summarize(
      RESP_ID = first(RESP_ID),
      COUNTY_FIPS = first(COUNTY_FIPS),
      YEAR = first(YEAR),
      STATE = first(STATE),
      COUNTY = first(COUNTY),
      POP_CLASS = first(POP_CLASS),
      SPLIT_COUNTY = first(SPLIT_COUNTY),
      MSA = first(MSA),
      N_SBL_l100k = sum(N_SBL_l100k),
      N_SBL_250_100k = sum(N_SBL_250_100k),
      N_SBL_1m_250k = sum(N_SBL_1m_250k),
      N_SBL_BUS_l1mrev = sum(N_SBL_BUS_l1mrev),
      N_SBL_repAFF = sum(N_SBL_repAFF),
      AMT_SBL_l100k = sum(AMT_SBL_l100k),
      AMT_SBL_250_100k = sum(AMT_SBL_250_100k),
      AMT_SBL_1m_250k = sum(AMT_SBL_1m_250k),
      AMT_SBL_BUS_l1mrev = sum(AMT_SBL_BUS_l1mrev),
      AMT_SBL_repAFF = sum(AMT_SBL_repAFF),
      .groups = "drop"
    )

  ### Assign the processed data to a data frame
  assign(paste0("SB_", year), data)
}


### Unite annual data frames
SB_lending_origination_all <- rbind(SB_1996, SB_1997, SB_1998, SB_1999, SB_2000, SB_2001, SB_2002, SB_2003, SB_2004, SB_2005, SB_2006, SB_2007, SB_2008, SB_2009, SB_2010, SB_2011, SB_2012, SB_2013, SB_2014, SB_2015, SB_2016, SB_2017, SB_2018, SB_2019, SB_2020, SB_2021)

SB_lending_origination_all <- SB_lending_origination_all %>%
  arrange(RESP_ID, YEAR, COUNTY_FIPS)

SB_lending_origination_all <- SB_lending_origination_all %>%
  mutate(COUNTY_FIPS_int= as.integer(COUNTY_FIPS))

SB_lending_origination_all <- SB_lending_origination_all %>%
  mutate(total_loan_n = N_SBL_l100k+ N_SBL_1m_250k+ N_SBL_250_100k) %>%
  mutate(total_loan_amt = AMT_SBL_l100k+ AMT_SBL_1m_250k+ AMT_SBL_250_100k) %>%
  mutate(mean_loan_amt = total_loan_amt/total_loan_n)

rm(SB_1996, SB_1997, SB_1998, SB_1999, SB_2000, SB_2001, SB_2002, SB_2003, SB_2004, SB_2005, SB_2006, SB_2007, SB_2008, SB_2009, SB_2010, SB_2011, SB_2012, SB_2013, SB_2014, SB_2015, SB_2016, SB_2017, SB_2018, SB_2019, SB_2020, SB_2021, data)
################################################################################


################################################################################
### Bank identifier (RSSD_ID)
################################################################################

SB_1996 <- read.delim("0_Raw Data/CRA/Transmittal files/CRA1996.dat", header = FALSE)
SB_1996 <- SB_1996 %>%
  mutate(RESP_ID = substr(V1,1,10)) %>%
  mutate(AGENCY_CODE = substr(V1,11,11)) %>%
  mutate(YEAR = substr(V1,12,15)) %>%
  mutate(BANK_NAME = substr(V1,16,45)) %>%
  mutate(BANK_ZIP = substr(V1,113,122)) %>%
  mutate(TAX_ID = substr(V1,123,132)) %>%
  mutate(ASSETS = 0) %>%
  mutate(RSSDID = 0)

SB_1996 <- SB_1996 %>%
  select(-V1) %>%
  arrange(RESP_ID)

years <- 1997:2021

### Create separate data frames for each year

for (year in years) {
  ### Construct the file name for the current year
  file_name <- paste0("0_Raw Data/CRA/Transmittal files/CRA", year, ".dat")

  ### Read the data for the current year
  data <- read.delim(file_name, header = FALSE, fileEncoding = "UTF-8")

  data <- data %>%
    mutate(RESP_ID = substr(V1,1,10)) %>%
    mutate(AGENCY_CODE = substr(V1,11,11)) %>%
    mutate(YEAR = substr(V1,12,15)) %>%
    mutate(BANK_NAME = substr(V1,16,45)) %>%
    mutate(BANK_ZIP = substr(V1,113,122)) %>%
    mutate(TAX_ID = substr(V1,123,132)) %>%
    mutate(RSSDID = substr(V1,133,142)) %>%
    mutate(ASSETS = substr(V1,143,152)) %>%
    mutate(RSSDID = as.integer(RSSDID)) %>%
    mutate(ASSETS = as.integer(ASSETS))

  data <- data %>%
    select(-V1) %>%
    arrange(RESP_ID)

  assign(paste0("SB_", year), data)

}

### Unite annual data frames

SB_ID_all <- rbind(SB_1996, SB_1997, SB_1998, SB_1999, SB_2000, SB_2001, SB_2002, SB_2003, SB_2004, SB_2005, SB_2006, SB_2007, SB_2008, SB_2009, SB_2010, SB_2011, SB_2012, SB_2013, SB_2014, SB_2015, SB_2016, SB_2017, SB_2018, SB_2019, SB_2020, SB_2021)

rm(SB_1996, SB_1997, SB_1998, SB_1999, SB_2000, SB_2001, SB_2002, SB_2003, SB_2004, SB_2005, SB_2006, SB_2007, SB_2008, SB_2009, SB_2010, SB_2011, SB_2012, SB_2013, SB_2014, SB_2015, SB_2016, SB_2017, SB_2018, SB_2019, SB_2020, SB_2021, data)

SB_ID_all <-SB_ID_all %>%
  arrange(RESP_ID, BANK_NAME, YEAR)

SB_ID_all <- SB_ID_all %>%
  group_by(RESP_ID) %>%
  mutate(YEAR = as.integer(YEAR),  # Convert YEAR to integer
         RSSDID = ifelse(YEAR == 1996, dplyr::lead(RSSDID), RSSDID)) %>%
  ungroup()

### Merge lending data with IDs
SB_lending_origination_all <- SB_lending_origination_all %>%
  mutate(YEAR = as.integer(YEAR))

SB_lending_origination_all_ID <- left_join(SB_lending_origination_all, SB_ID_all,
                                           by = c("YEAR" = "YEAR", "RESP_ID" = "RESP_ID"),
                                           unmatched = "drop")

### Check Duplicates
SB_lending_origination_all_ID <- SB_lending_origination_all_ID %>%
  group_by(RESP_ID, COUNTY_FIPS, YEAR) %>%
  mutate(dummy = as.integer(duplicated(RESP_ID, COUNTY_FIPS, YEAR))) %>%
  ungroup()
SB_lending_origination_all_ID <- SB_lending_origination_all_ID %>%
  group_by(RESP_ID, COUNTY_FIPS, YEAR) %>%
  mutate(max_dummy = sum(dummy))

SB_lending_origination_all_ID <- SB_lending_origination_all_ID %>%
  filter(max_dummy ==0)

SB_lending_origination_all_ID <- SB_lending_origination_all_ID %>%
  select(-dummy, -max_dummy, -AGENCY_CODE, -ASSETS)

rm(SB_ID_all, SB_lending_origination_all)

### Clean + collapse dataset
SB_lending_origination_all_ID <-SB_lending_origination_all_ID %>%
  mutate(COUNTY_FIPS_int = as.integer(COUNTY_FIPS))

SB_lending_origination_all_ID <- SB_lending_origination_all_ID %>%
  filter(!is.na(COUNTY_FIPS_int))

SB_lending_origination_all_ID <- SB_lending_origination_all_ID %>%
  dplyr::group_by(RSSDID, COUNTY_FIPS, YEAR) %>%
  dplyr::summarize(
    RSSDID = first(RSSDID),
    COUNTY_FIPS = first(COUNTY_FIPS),
    YEAR = first(YEAR),
    STATE = first(STATE),
    COUNTY = first(COUNTY),
    POP_CLASS = first(POP_CLASS),
    SPLIT_COUNTY = first(SPLIT_COUNTY),
    MSA = first(MSA),
    N_SBL_l100k = sum(N_SBL_l100k),
    N_SBL_250_100k = sum(N_SBL_250_100k),
    N_SBL_1m_250k = sum(N_SBL_1m_250k),
    N_SBL_BUS_l1mrev = sum(N_SBL_BUS_l1mrev),
    N_SBL_repAFF = sum(N_SBL_repAFF),
    AMT_SBL_l100k = sum(AMT_SBL_l100k),
    AMT_SBL_250_100k = sum(AMT_SBL_250_100k),
    AMT_SBL_1m_250k = sum(AMT_SBL_1m_250k),
    AMT_SBL_BUS_l1mrev = sum(AMT_SBL_BUS_l1mrev),
    AMT_SBL_repAFF = sum(AMT_SBL_repAFF),
    .groups = "drop"
  )

SB_lending_origination_all_ID <-SB_lending_origination_all_ID %>%
  mutate(COUNTY_FIPS_int = as.integer(COUNTY_FIPS))

### Unite the datasets
### Remove observations with missing county controls DATA
SB_lending_origination_all_ID <-left_join(SB_lending_origination_all_ID, EMPL_CON %>%
                                                dplyr::select(year, county, contr_laborforce, contr_uemprate, laborforce), by = join_by(YEAR == year, COUNTY_FIPS_int==county), unmatched = "drop")

SB_lending_origination_all_ID <-left_join(SB_lending_origination_all_ID, INCOME_CON %>%
                                                dplyr::select(year, county_fips, percapita_income), by = join_by(YEAR == year, COUNTY_FIPS_int==county_fips), unmatched = "drop")

SB_lending_origination_all_ID <-left_join(SB_lending_origination_all_ID, POPULATION_CON %>%
                                                dplyr::select(year, county_fips, population), by = join_by(YEAR == year, COUNTY_FIPS_int==county_fips), unmatched = "drop")

SB_lending_origination_all_ID <- SB_lending_origination_all_ID %>%
  mutate(state_fips = as.integer(STATE) ) %>%
  mutate(state_fips = as.character(state_fips))

SB_lending_origination_all_ID <-left_join(SB_lending_origination_all_ID, GDP_CON %>%
                                                dplyr::select(year, state_fips, contr_gdpgr), by = join_by(YEAR == year, state_fips==state_fips), unmatched = "drop")

### Delete rows with missing controls
SB_lending_origination_all_ID <- SB_lending_origination_all_ID %>%
  filter(complete.cases(contr_laborforce, contr_uemprate, contr_gdpgr, population, percapita_income))

SB_lending_origination_all_ID <- SB_lending_origination_all_ID %>%
  select(-contr_laborforce, -contr_uemprate, -contr_gdpgr, -population, -percapita_income, -laborforce)

### Create Output file (Bank County Year Panel)
write.csv(SB_lending_origination_all_ID, "1_Input Files/SBL Data/SB_lending_origination_all_NAS_BANK_COUNTY.csv")

################################################################################
### Create Output file (County Year Panel)
SB_lending_origination_all_ID <- read.csv("1_Input Files/SBL Data/SB_lending_origination_all_NAS_BANK_COUNTY.csv")
names(SB_lending_origination_all_ID) <- tolower(names(SB_lending_origination_all_ID))

### Prepare and clean variable names
df <- SB_lending_origination_all_ID %>%
  mutate(across(c(amt_sbl_250_100k, amt_sbl_1m_250k, amt_sbl_l100k,
                  n_sbl_250_100k, n_sbl_1m_250k, n_sbl_l100k),
                ~ as.numeric(as.character(.))))

### Compute loan amount totals and filter (>0 loans with principal >100k + Lending to businesses with >1m in Revenues)
df <- df %>%
  mutate(
    total_loans_n_ml = n_sbl_250_100k + n_sbl_1m_250k,
    total_loans_n    = n_sbl_250_100k + n_sbl_1m_250k + n_sbl_l100k
  ) %>%
  filter(total_loans_n_ml > 0, !is.na(total_loans_n_ml))

df <- df %>%
  mutate(
    total_loan_amt      = amt_sbl_250_100k + amt_sbl_1m_250k + amt_sbl_l100k,
    total_loan_amt_ml   = amt_sbl_250_100k + amt_sbl_1m_250k,
    total_loan_amt_corr = (amt_sbl_250_100k + amt_sbl_1m_250k + amt_sbl_l100k) - amt_sbl_bus_l1mrev
  )

df <- df %>%
  filter(total_loan_amt_corr >= 0 | is.na(total_loan_amt_corr))

### Export SBL Bank ID MAP
unique_bank_ids <- df %>%
  select(rssdid) %>%
  distinct() %>%
  arrange(rssdid)

write_dta(unique_bank_ids, "1_Input Files/SBL Data/sbl_MAP.dta")

### Aggregate by county_fips and year
df_summary <- df %>%
  group_by(county_fips, year) %>%
  dplyr::summarise(
    total_loan_amt_cty      = sum(total_loan_amt, na.rm = TRUE),
    total_loan_amt_cty_ml   = sum(total_loan_amt_ml, na.rm = TRUE),
    total_loan_amt_cty_corr = sum(total_loan_amt_corr, na.rm = TRUE),
    .groups = "drop"
  )

### Compute year-to-year change
df_summary <- df_summary %>%
  arrange(county_fips, year) %>%
  group_by(county_fips) %>%
  mutate(change = (total_loan_amt_cty / dplyr::lag(total_loan_amt_cty)) - 1)

df_summary <- df_summary %>% select(-change)

### Correct outliers
vars_to_winsor <- c("total_loan_amt_cty", "total_loan_amt_cty_ml", "total_loan_amt_cty_corr")

for (v in vars_to_winsor) {
  df_summary[[v]] <- DescTools::Winsorize(
    df_summary[[v]],
    val = quantile(df_summary[[v]], probs = c(0.01, 0.99), na.rm = TRUE, type = 2)
  )
}

### Export final county-year data set
write_dta(df_summary, "1_Input Files/SBL Data/sbl_in_counties.dta")
################################################################################


################################################################################
### Prepare Summary of deposits Data
################################################################################

### Import of SOD Data
data_files <- list.files("0_Raw Data/SOD/")  # Identify file names

data_list <- lapply(data_files, function(file_name) {
  read_csv(paste0("0_Raw Data/SOD/", file_name))
})

names(data_list[[23]]) <- toupper(names(data_list[[23]]))

data_all<- do.call(rbind, data_list)

write.csv(data_all, "1_Input Files/SOD/all_years.csv")
rm(data_all, data_list)
################################################################################

all_years = read.csv("1_Input Files/SOD/all_years.csv")

all_years = all_years %>%
  select(YEAR,CERT,BRNUM, BKMO, HCTMULT, UNIT, UNINUMBR, RSSDID, RSSDHCR, NAMEBR, NAMEFULL, NAMEHCR,STALPBR, STCNTY, STCNTYBR, ZIPBR, CNTRYNAB, CNTRYNA, USA, CHARTER, SPECDESC, SPECGRP, CALL, BKCLASS, INSURED, REGAGNT, ASSET, DEPDOM, DEPSUMBR)
all_years <- all_years %>% arrange(CERT, YEAR, BRNUM)
all_years$DEPBR2DEPDOM <- (all_years$DEPSUMBR / all_years$DEPDOM)*100

### drop from the dataset if !=USA
filtered_data <- all_years %>%
  filter(USA == 1)

### Filter out branches without deposits
filtered_data <- filtered_data %>%
  filter(DEPSUMBR>0)

### Drop observations with missing Domestic deposits, Branch deposits, or if domestic deposits = 0

filtered_data <- filtered_data %>%
  filter(!is.na(DEPDOM))

filtered_data <- filtered_data %>%
  filter(!is.na(DEPSUMBR))

filtered_data <- filtered_data %>%
  filter(DEPDOM!=0)

filtered_data <- filtered_data %>%
  filter(DEPBR2DEPDOM <=100)

write.csv(filtered_data, "1_Input Files/SOD/SOD_NAS.csv")
################################################################################


################################################################################
###Before parent-level aggregation, ensure availability of control variables
################################################################################
GDP_CON = read.csv("0_Raw Data/County Controls/state_gdp_controls.csv")
EMPL_CON = read.csv("0_Raw Data/County Controls/county_employment_controls.csv")
INCOME_CON = read.csv("0_Raw Data/County Controls/county_percapita_income_controls.csv")
POPULATION_CON = read.csv("0_Raw Data/County Controls/county_population_controls.csv")
filtered_data = read.csv("1_Input Files/SOD/SOD_NAS.csv")

GDP_CON <- GDP_CON %>%
  mutate(state_fips = as.character(state_fips))

EMPL_CON <- EMPL_CON %>%
  mutate(county = as.integer(county)) %>%
  filter(!is.na(county))

SOD_NAS <- filtered_data %>%
  group_by(CERT, YEAR) %>%
  mutate(sum_branch_deposits = sum(DEPSUMBR),
         n_branches = n_distinct(BRNUM)) %>%
  ungroup()

SOD_NAS <-left_join(SOD_NAS, EMPL_CON %>%
                      dplyr::select(year, county, contr_laborforce, contr_uemprate, laborforce), by = join_by(YEAR == year, STCNTYBR==county), unmatched = "drop")

SOD_NAS <-left_join(SOD_NAS, INCOME_CON %>%
                      dplyr::select(year, county_fips, percapita_income), by = join_by(YEAR == year, STCNTYBR==county_fips), unmatched = "drop")

SOD_NAS <-left_join(SOD_NAS, POPULATION_CON %>%
                      dplyr::select(year, county_fips, population), by = join_by(YEAR == year, STCNTYBR==county_fips), unmatched = "drop")

SOD_NAS <- SOD_NAS %>%
  mutate(state_fips =  ifelse(nchar(SOD_NAS$STCNTYBR) == 5, substr(SOD_NAS$STCNTYBR, 1, 2), substr(SOD_NAS$STCNTYBR, 1, 1)))

SOD_NAS <-left_join(SOD_NAS, GDP_CON %>%
                      dplyr::select(year, state_fips, contr_gdpgr), by = join_by(YEAR == year, state_fips==state_fips), unmatched = "drop")

### Delete rows with missing controls
SOD_NAS <- SOD_NAS %>%
  filter(complete.cases(contr_laborforce, contr_uemprate, contr_gdpgr, population, percapita_income))

### Generate Indicator for state-chartered banks
SOD_NAS <- SOD_NAS %>%
  mutate(STATE_CHARTERED = ifelse(CHARTER =="STATE", 1, 0))

SOD_NAS_parent <- SOD_NAS %>%
  dplyr::group_by(CERT, YEAR) %>%
  dplyr::summarize(
    RSSDID = first(RSSDID),
    BKMO = first(BKMO),
    HCTMULT = first(HCTMULT),
    RSSDHCR = first(RSSDHCR),
    NAMEHCR = first(NAMEHCR),
    STCNTY = first(STCNTY),
    SPECDESC = first(SPECDESC),
    SPECGRP = first(SPECGRP),
    SPECDESC = first(SPECDESC),
    BKCLASS = first(BKCLASS),
    REGAGNT = first(REGAGNT),
    n_branches = first(n_branches),
    STATE_CHARTERED = first(STATE_CHARTERED),
    .groups = "drop"
  )
SOD_NAS_parent<-SOD_NAS_parent %>%
  filter(YEAR>=2001)

SOD_NAS_parent<-SOD_NAS_parent %>%
  filter(!(BKCLASS == "SA" & REGAGNT == "OTS"))

################################################################################
### Clean up environment
################################################################################

rm(all_years, filtered_data, SOD_NAS)



################################################################################
### Prepare Call Report Data
################################################################################

### Helper functions
read_keep <- function(path, keep) {
  header <- names(data.table::fread(path, nrows = 0))
  keep_existing <- header[tolower(header) %in% tolower(keep)]

  data.table::fread(
    path,
    select = keep_existing,
    integer64 = "double"
  ) %>%
    as_tibble()
}

keep_december <- function(df) {
  df %>%
    mutate(
      month = lubridate::month(RSSD9999),
      year  = lubridate::year(RSSD9999)
    ) %>%
    filter(month == 12)
}

sum_matching_cols <- function(df, pattern) {
  cols <- df %>%
    select(matches(pattern)) %>%
    select(where(is.numeric))

  out <- rowSums(cols, na.rm = TRUE)
  ifelse(out == 0, NA, out)
}

keep_one_rssd9001 <- function(df) {
  if ("RSSD9001.x" %in% names(df) | "RSSD9001.y" %in% names(df)) {
    df <- df %>%
      mutate(
        RSSD9001 = coalesce(
          !!!rlang::syms(intersect(
            c("RSSD9001", "RSSD9001.x", "RSSD9001.y"),
            names(df)
          ))
        )
      ) %>%
      select(-any_of(c("RSSD9001.x", "RSSD9001.y")))
  }

  df
}

coalesce_existing_numeric <- function(df, cols) {
  cols <- cols[cols %in% names(df)]

  if (length(cols) == 0) {
    return(rep(NA_real_, nrow(df)))
  }

  vals <- lapply(cols, function(x) as.numeric(df[[x]]))
  do.call(dplyr::coalesce, vals)
}

### Define columns needed
id_cols <- c("RSSD9999", "RSSD9050")

variables_to_sum <- c(
  "F174", "F175", "3494", "5399", "C237", "C239", "3500", "F180", "F181", "5378",
  "5381", "1597", "1252", "1255", "B576", "K214", "K217", "5390", "5460",
  "F176", "F177", "3495", "5400", "C229", "C230", "3501", "F182", "F183", "5379",
  "5382", "1583", "1253", "1256", "B577", "K215", "K218", "5391", "5461",
  "2769", "5402", "3503", "B579", "3492", "5403", "3504", "B580"
)

variables_to_sum_real_est <- c(
  "F158", "F159", "1420", "1797", "5367", "5368", "1460", "F160", "F161",
  "1415", "1480"
)

variables_to_sum_cons <- c(
  "B538", "B539", "K137", "K207", "2011"
)

all_sum_vars <- unique(c(
  variables_to_sum,
  variables_to_sum_real_est,
  variables_to_sum_cons
))

rcon_sum_cols <- paste0("RCON", all_sum_vars)
rcfd_sum_cols <- paste0("RCFD", all_sum_vars)

rcon_core_cols <- c(
  "RSSD9001",
  "RCON2170", "RCON2192",
  "RCON2122", "RCON1766",
  "RCON1407", "RCON1403",
  "RCON8274", "RCON7274", "RCON7206",
  "RCONG641", "RCONA223",
  "RCON3210", "RCON3792",
  "RCON7205", "RCON7275"
)

rcfd_core_cols <- c(
  "RSSD9001",
  "RCFD2170",
  "RCFD2122",
  "RCFD1763", "RCFD1764",
  "RCFD1407", "RCFD1403",
  "RCFD8274", "RCFD7274", "RCFD7206",
  "RCFDG641", "RCFDA223",
  "RCFD3210", "RCFD3792",
  "RCFD7205", "RCFD7275"
)

rcfa_cols <- c(
  id_cols,
  "RSSD9001",
  "RCFAA223", "RCFA8274", "RCFA7206", "RCFA3792", "RCFA7205"
)

rcoa_cols <- c(
  id_cols,
  "RSSD9001",
  "RCOAA223", "RCOA8274", "RCOA7206", "RCOA3792", "RCOA7205"
)

rcow_cols <- c(
  id_cols,
  "RSSD9001",
  "RCOWA223", "RCOW7206", "RCOW3792", "RCOW7205"
)

rcfw_cols <- c(
  id_cols,
  "RSSD9001",
  "RCFWA223", "RCFW7206", "RCFW3792", "RCFW7205"
)

### Import only required columns
RCON_1 <- read_keep(
  "0_Raw Data/Call Reports/RCON_1.csv",
  c(id_cols, rcon_core_cols, rcon_sum_cols)
)

RCON_2 <- read_keep(
  "0_Raw Data/Call Reports/RCON_2.csv",
  c(id_cols, rcon_core_cols, rcon_sum_cols)
)

RCFD_1 <- read_keep(
  "0_Raw Data/Call Reports/RCFD_1.csv",
  c(id_cols, rcfd_core_cols, rcfd_sum_cols)
)

RCFD_2 <- read_keep(
  "0_Raw Data/Call Reports/RCFD_2.csv",
  c(id_cols, rcfd_core_cols, rcfd_sum_cols)
)

rcfa <- read_keep("0_Raw Data/Call Reports/RCFA.csv", rcfa_cols)
rcow <- read_keep("0_Raw Data/Call Reports/RCOW.csv", rcow_cols)
rcoa <- read_keep("0_Raw Data/Call Reports/RCOA.csv", rcoa_cols)
rcfw <- read_keep("0_Raw Data/Call Reports/RCFW.csv", rcfw_cols)

### Filter to year-end before joins
RCON_1 <- keep_december(RCON_1)
RCON_2 <- keep_december(RCON_2)
RCFD_1 <- keep_december(RCFD_1)
RCFD_2 <- keep_december(RCFD_2)
RCFA   <- keep_december(rcfa)
RCOW   <- keep_december(rcow)
RCOA   <- keep_december(rcoa)
RCFW   <- keep_december(rcfw)

### Unite if two datasets per series
### RSSD9001 is kept, but NOT used as a join key
RCON <- left_join(
  RCON_1,
  RCON_2,
  by = join_by(
    RSSD9999 == RSSD9999,
    RSSD9050 == RSSD9050,
    month == month,
    year == year
  )
) %>%
  keep_one_rssd9001()

RCFD <- left_join(
  RCFD_1,
  RCFD_2,
  by = join_by(
    RSSD9999 == RSSD9999,
    RSSD9050 == RSSD9050,
    month == month,
    year == year
  )
) %>%
  keep_one_rssd9001()

### Rename variables of interest
RCON <- RCON %>%
  dplyr::rename(
    "rcon_total_assets_1"    = "RCON2170",
    "rcon_total_assets_2"    = "RCON2192",
    "rcon_total_loans"       = "RCON2122",
    "rcon_ci_loans"          = "RCON1766",
    "rcon_loans_pd90"        = "RCON1407",
    "rcon_loans_nonacc"      = "RCON1403",
    "rcon_tier1_cap"         = "RCON8274",
    "rcon_tier1_cap_r_1"     = "RCON7274",
    "rcon_tier1_cap_r_2"     = "RCON7206",
    "rcon_total_rwa_1"       = "RCONG641",
    "rcon_total_rwa_2"       = "RCONA223",
    "rcon_total_equity"      = "RCON3210",
    "rcon_total_capital"     = "RCON3792",
    "rcon_total_capital_r_1" = "RCON7205",
    "rcon_total_capital_r_2" = "RCON7275"
  )

RCFD <- RCFD %>%
  dplyr::rename(
    "rcfd_total_assets"      = "RCFD2170",
    "rcfd_total_loans"       = "RCFD2122",
    "rcfd_ci_loans_1"        = "RCFD1763",
    "rcfd_ci_loans_2"        = "RCFD1764",
    "rcfd_loans_pd90"        = "RCFD1407",
    "rcfd_loans_nonacc"      = "RCFD1403",
    "rcfd_tier1_cap"         = "RCFD8274",
    "rcfd_tier1_cap_r_1"     = "RCFD7274",
    "rcfd_tier1_cap_r_2"     = "RCFD7206",
    "rcfd_total_rwa_1"       = "RCFDG641",
    "rcfd_total_rwa_2"       = "RCFDA223",
    "rcfd_total_equity"      = "RCFD3210",
    "rcfd_total_capital"     = "RCFD3792",
    "rcfd_total_capital_r_1" = "RCFD7205",
    "rcfd_total_capital_r_2" = "RCFD7275"
  )

RCFA <- RCFA %>%
  dplyr::rename(
    "rcfa_total_rwa"       = "RCFAA223",
    "rcfa_tier1_cap"       = "RCFA8274",
    "rcfa_tier1_cap_r"     = "RCFA7206",
    "rcfa_total_capital"   = "RCFA3792",
    "rcfa_total_capital_r" = "RCFA7205"
  )

RCOA <- RCOA %>%
  dplyr::rename(
    "rcoa_total_rwa"       = "RCOAA223",
    "rcoa_tier1_cap"       = "RCOA8274",
    "rcoa_tier1_cap_r"     = "RCOA7206",
    "rcoa_total_capital"   = "RCOA3792",
    "rcoa_total_capital_r" = "RCOA7205"
  )

RCOW <- RCOW %>%
  dplyr::rename(
    "rcow_total_rwa"       = "RCOWA223",
    "rcow_tier1_cap_r"     = "RCOW7206",
    "rcow_total_capital"   = "RCOW3792",
    "rcow_total_capital_r" = "RCOW7205"
  )

RCFW <- RCFW %>%
  dplyr::rename(
    "rcfw_total_rwa"       = "RCFWA223",
    "rcfw_tier1_cap_r"     = "RCFW7206",
    "rcfw_total_capital"   = "RCFW3792",
    "rcfw_total_capital_r" = "RCFW7205"
  )

### Combine replacement variables
RCON <- RCON %>%
  mutate(
    rcon_total_assets = coalesce_existing_numeric(
      .,
      c("rcon_total_assets_1", "rcon_total_assets_2")
    )
  ) %>%
  select(-rcon_total_assets_1, -rcon_total_assets_2)

RCON <- RCON %>%
  mutate(
    rcon_total_rwa = coalesce_existing_numeric(
      .,
      c("rcon_total_rwa_1", "rcon_total_rwa_2")
    )
  ) %>%
  select(-rcon_total_rwa_1, -rcon_total_rwa_2)

RCON <- RCON %>%
  mutate(
    rcon_tier1_cap_r = coalesce_existing_numeric(
      .,
      c("rcon_tier1_cap_r_1", "rcon_tier1_cap_r_2")
    )
  ) %>%
  select(-rcon_tier1_cap_r_1, -rcon_tier1_cap_r_2)

RCON <- RCON %>%
  mutate(
    rcon_total_capital_r = coalesce_existing_numeric(
      .,
      c("rcon_total_capital_r_1", "rcon_total_capital_r_2")
    )
  ) %>%
  select(-rcon_total_capital_r_1, -rcon_total_capital_r_2)

RCFD <- RCFD %>%
  mutate(
    rcfd_total_rwa = coalesce_existing_numeric(
      .,
      c("rcfd_total_rwa_1", "rcfd_total_rwa_2")
    )
  ) %>%
  select(-rcfd_total_rwa_1, -rcfd_total_rwa_2)

RCFD <- RCFD %>%
  mutate(
    rcfd_tier1_cap_r = coalesce_existing_numeric(
      .,
      c("rcfd_tier1_cap_r_1", "rcfd_tier1_cap_r_2")
    )
  ) %>%
  select(-rcfd_tier1_cap_r_1, -rcfd_tier1_cap_r_2)

RCFD <- RCFD %>%
  mutate(
    rcfd_total_capital_r = coalesce_existing_numeric(
      .,
      c("rcfd_total_capital_r_1", "rcfd_total_capital_r_2")
    )
  ) %>%
  select(-rcfd_total_capital_r_1, -rcfd_total_capital_r_2)

RCFD <- RCFD %>%
  mutate(
    rcfd_ci_loans = coalesce_existing_numeric(
      .,
      c("rcfd_ci_loans_1", "rcfd_ci_loans_2")
    )
  ) %>%
  select(-rcfd_ci_loans_1, -rcfd_ci_loans_2)

### Composite variables
pattern_npl <- paste0("^(RCON|RCFD).*", paste(variables_to_sum, collapse = "|"))
pattern_re  <- paste0("^(RCON|RCFD).*", paste(variables_to_sum_real_est, collapse = "|"))
pattern_con <- paste0("^(RCON|RCFD).*", paste(variables_to_sum_cons, collapse = "|"))

RCON <- RCON %>%
  mutate(rcon_npl = sum_matching_cols(., pattern_npl))

RCFD <- RCFD %>%
  mutate(rcfd_npl = sum_matching_cols(., pattern_npl))

RCON <- RCON %>%
  mutate(rcon_loans_re = sum_matching_cols(., pattern_re))

RCFD <- RCFD %>%
  mutate(rcfd_loans_re = sum_matching_cols(., pattern_re))

RCON <- RCON %>%
  mutate(rcon_loans_cons = sum_matching_cols(., pattern_con))

RCFD <- RCFD %>%
  mutate(rcfd_loans_cons = sum_matching_cols(., pattern_con))

### Build financials panel
RCFD <- RCFD %>%
  select(
    year, RSSD9050, RSSD9001,
    rcfd_total_assets, rcfd_total_loans, rcfd_ci_loans,
    rcfd_loans_re, rcfd_loans_cons,
    rcfd_loans_pd90, rcfd_npl, rcfd_loans_nonacc,
    rcfd_tier1_cap, rcfd_tier1_cap_r, rcfd_total_rwa,
    rcfd_total_equity, rcfd_total_capital, rcfd_total_capital_r
  )

df_financials <- left_join(
  RCFD,
  RCON %>%
    select(
      year, RSSD9050,
      rcon_total_loans, rcon_total_assets, rcon_ci_loans,
      rcon_loans_re, rcon_loans_cons,
      rcon_loans_pd90, rcon_loans_nonacc, rcon_npl,
      rcon_tier1_cap, rcon_tier1_cap_r, rcon_total_rwa,
      rcon_total_equity, rcon_total_capital, rcon_total_capital_r
    ),
  by = join_by(year == year, RSSD9050 == RSSD9050)
)

df_financials <- left_join(
  df_financials,
  RCFA %>%
    select(
      year, RSSD9050,
      rcfa_tier1_cap, rcfa_tier1_cap_r,
      rcfa_total_rwa, rcfa_total_capital, rcfa_total_capital_r
    ),
  by = join_by(year == year, RSSD9050 == RSSD9050)
)

df_financials <- left_join(
  df_financials,
  RCOA %>%
    select(
      year, RSSD9050,
      rcoa_tier1_cap, rcoa_tier1_cap_r,
      rcoa_total_rwa, rcoa_total_capital, rcoa_total_capital_r
    ),
  by = join_by(year == year, RSSD9050 == RSSD9050)
)

df_financials <- left_join(
  df_financials,
  RCOW %>%
    select(
      year, RSSD9050,
      rcow_tier1_cap_r,
      rcow_total_rwa, rcow_total_capital, rcow_total_capital_r
    ),
  by = join_by(year == year, RSSD9050 == RSSD9050)
)

df_financials <- left_join(
  df_financials,
  RCFW %>%
    select(
      year, RSSD9050,
      rcfw_tier1_cap_r,
      rcfw_total_rwa, rcfw_total_capital, rcfw_total_capital_r
    ),
  by = join_by(year == year, RSSD9050 == RSSD9050)
)

### Final variables
variables_of_interest <- c(
  "total_assets", "total_loans", "ci_loans",
  "loans_re", "loans_cons", "loans_pd90",
  "npl", "loans_nonacc",
  "tier1_cap", "tier1_cap_r",
  "total_rwa", "total_equity",
  "total_capital", "total_capital_r"
)

source_prefixes <- c("rcon", "rcfd", "rcfa", "rcoa", "rcow", "rcfw")

for (var in variables_of_interest) {
  cols <- paste0(source_prefixes, "_", var)
  df_financials[[var]] <- coalesce_existing_numeric(df_financials, cols)
}

df_financials <- df_financials %>%
  arrange(desc(tier1_cap_r))

df_financials <- df_financials %>%
  select(
    -starts_with("rcon_"),
    -starts_with("rcfd_"),
    -starts_with("riad_"),
    -starts_with("rcfa_"),
    -starts_with("rcow_"),
    -starts_with("rcoa_"),
    -starts_with("rcfw_")
  )

### Rename identifiers at the end
df_financials <- df_financials %>%
  rename(
    CERT   = RSSD9050,
    RSSDID = RSSD9001
  )

### Duplicate check
df_financials <- df_financials %>%
  group_by(CERT, year) %>%
  mutate(dummy = as.integer(duplicated(CERT, year))) %>%
  ungroup()

### Include SOD data
bank_level_fin <- left_join(SOD_NAS_parent, df_financials %>%
                                  select(year, CERT, total_assets, total_loans, ci_loans, loans_re, loans_cons, loans_pd90, npl, loans_nonacc, tier1_cap, tier1_cap_r, total_rwa, total_equity, total_capital, total_capital_r),
                                by = c("YEAR" = "year", "CERT" = "CERT"),
                                unmatched = "drop")
bank_level_fin <- bank_level_fin %>%
  filter(total_loans != 0 | is.na(total_loans))

### Save panel

write.csv(bank_level_fin, "1_Input Files/Call Rep/bank_year_panel.csv")
################################################################################


################################################################################
### Abormal emissions
### Correct for increased production // needed to generate abnormal emissions variables
################################################################################

### LOAD CSV files and aggregate ZIP level releases
MAP_Chemicals_expanded <- read_dta("1_Input Files/TRI/pollutant_map_expanded.dta")

years <- 1998:2022

TRI_all_fac <- do.call(rbind, lapply(years, function(year) {
  ### Construct the file name for the current year
  file_name <- paste0("0_Raw Data/TRI/", year, "_us.csv")

  ### Read the data for the current year
  data <- read.csv(file_name)

  data <- data %>%
    filter(X18..FEDERAL.FACILITY=="NO") %>%
    filter(X11..TRIBE == "") %>%
    filter(X39..CLEAN.AIR.ACT.CHEMICAL == "YES") %>%
    filter(X104..TOTAL.RELEASES != 0) %>%
    filter(!is.na(X104..TOTAL.RELEASES))

  data <- data %>%
    mutate(
      X62..ON.SITE.RELEASE.TOTAL = ifelse(X47..UNIT.OF.MEASURE == "Grams", X62..ON.SITE.RELEASE.TOTAL / 453.592, X62..ON.SITE.RELEASE.TOTAL),
      X104..TOTAL.RELEASES = ifelse(X47..UNIT.OF.MEASURE == "Grams", X104..TOTAL.RELEASES / 453.592, X104..TOTAL.RELEASES),
      X117..8.8...ONE.TIME.RELEASE = ifelse(X47..UNIT.OF.MEASURE == "Grams", X117..8.8...ONE.TIME.RELEASE / 453.592, X117..8.8...ONE.TIME.RELEASE)
    )

  data <- data %>%
    mutate(
      X62..ON.SITE.RELEASE.TOTAL = ifelse(!is.na(X117..8.8...ONE.TIME.RELEASE), X62..ON.SITE.RELEASE.TOTAL - X117..8.8...ONE.TIME.RELEASE, X62..ON.SITE.RELEASE.TOTAL),
      X104..TOTAL.RELEASES = ifelse(!is.na(X117..8.8...ONE.TIME.RELEASE), X104..TOTAL.RELEASES - X117..8.8...ONE.TIME.RELEASE, X104..TOTAL.RELEASES)
    )

  data<-data %>%
    select(X1..YEAR, X2..TRIFD, X7..COUNTY, X8..ST, X9..ZIP, X36..TRI.CHEMICAL.COMPOUND.ID, X62..ON.SITE.RELEASE.TOTAL, X104..TOTAL.RELEASES, X119..8.9...PRODUCTION.RATIO)

  data <- data %>%
    inner_join(MAP_Chemicals_expanded, by = c("X36..TRI.CHEMICAL.COMPOUND.ID" = "trichemid"))

  data
}))

TRI_all_fac <- TRI_all_fac %>%
  filter(X119..8.9...PRODUCTION.RATIO<=5) %>%
  filter(X119..8.9...PRODUCTION.RATIO>=0)

TRI_all_fac <- TRI_all_fac %>%
  mutate(ZIP = substr(X9..ZIP,1,5))

data(zip_codes)
TRI_all_fac_fips<- left_join(TRI_all_fac, zip_codes %>%
                               dplyr::select(zip, fips),
                             by = c("ZIP" = "zip"),
                             unmatched = "drop")

TRI_all_fac_fips<-TRI_all_fac_fips %>%
  select(X36..TRI.CHEMICAL.COMPOUND.ID, X1..YEAR, X2..TRIFD, fips, X119..8.9...PRODUCTION.RATIO, X62..ON.SITE.RELEASE.TOTAL, X104..TOTAL.RELEASES )

names(TRI_all_fac_fips)[names(TRI_all_fac_fips) == "X36..TRI.CHEMICAL.COMPOUND.ID"] <- "trichemid"
names(TRI_all_fac_fips)[names(TRI_all_fac_fips) == "X1..YEAR"] <- "year"
names(TRI_all_fac_fips)[names(TRI_all_fac_fips) == "X2..TRIFD"] <- "fac_id"
names(TRI_all_fac_fips)[names(TRI_all_fac_fips) == "fips"] <- "county_fips"
names(TRI_all_fac_fips)[names(TRI_all_fac_fips) == "X119..8.9...PRODUCTION.RATIO"] <- "ratio_production"
names(TRI_all_fac_fips)[names(TRI_all_fac_fips) == "X62..ON.SITE.RELEASE.TOTAL"] <- "TOTAL_ONSITE_RELEASES_CAA"
names(TRI_all_fac_fips)[names(TRI_all_fac_fips) == "X104..TOTAL.RELEASES"] <- "TOTAL_RELEASES_CAA"

TRI_all_fac_fips <- TRI_all_fac_fips %>%
  arrange(fac_id, trichemid, year)

write_dta(TRI_all_fac_fips, "1_Input Files/TRI/TRI_releases_prodrat.dta")
################################################################################


################################################################################
################################################################################
################################################################################