'################################################################################
This script prepares additional small business lending data (at the Census tract 
level) used for robustness tests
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
  noncensus,
  sf
)

### Set Directory
setwd(normalizePath(".", winslash = "/", mustWork = TRUE))
###################################################################################

### import 1997-2003
years <- 1997:2003

### Create separate data frames for each year

for (year in years) {
  ### Construct the file name for the current year
  file_name <- paste0("0_Raw Data/CRA/Aggregate files/", year,"exp_aggr.dat")

  ### Read the data for the current year
  data <- read.delim(file_name, header = FALSE)

  ### Extract columns from the original data
  data <- data %>%
    mutate(TABLE = substr(V1,1,5)) %>%
    mutate(YEAR = substr(V1,6,9)) %>%
    mutate(LOAN_TYPE = substr(V1,10,10)) %>%
    mutate(ACTION = substr(V1,11,11)) %>%
    mutate(STATE = substr(V1,12,13)) %>%
    mutate(COUNTY = substr(V1,14,16)) %>%
    mutate(MSA = substr(V1,17,20)) %>%
    mutate(TRACT = substr(V1,21,27)) %>%
    mutate(SPLIT_COUNTY = substr(V1,28,28)) %>%
    mutate(POP_CLASS = substr(V1,29,29)) %>%
    mutate(INCOME_GRP = substr(V1,30,32)) %>%
    mutate(REP_LEVEL = substr(V1,33,35)) %>%
    mutate(N_SBL_l100k = substr(V1,36,41)) %>%
    mutate(AMT_SBL_l100k = substr(V1,42,49)) %>%
    mutate(N_SBL_250_100k = substr(V1,50,55)) %>%
    mutate(AMT_SBL_250_100k = substr(V1,56,63)) %>%
    mutate(N_SBL_1m_250k = substr(V1,64,69)) %>%
    mutate(AMT_SBL_1m_250k = substr(V1,70,77)) %>%
    mutate(N_SBL_BUS_l1mrev = substr(V1,78,83)) %>%
    mutate(AMT_SBL_BUS_l1mrev = substr(V1,84,91))

  ### Keep only the loan origination table
  data <- data %>%
    filter(TABLE == "A1-1 ")

  ### Drop the totals in between
  data <- data %>%
    filter(REP_LEVEL != "100") %>%
    filter(REP_LEVEL != "200") %>%
    filter(REP_LEVEL != "210")

  ### Create COUNTY_FIPS
  data <- data %>%
    mutate(COUNTY_FIPS = paste0(STATE, COUNTY))

  ### Sort the data
  data <- data %>%
    arrange(COUNTY_FIPS, TRACT)

  ### Convert columns to integer data type
  data <- data %>%
    mutate(N_SBL_l100k = as.integer(N_SBL_l100k)) %>%
    mutate(N_SBL_250_100k = as.integer(N_SBL_250_100k)) %>%
    mutate(N_SBL_1m_250k = as.integer(N_SBL_1m_250k)) %>%
    mutate(N_SBL_BUS_l1mrev = as.integer(N_SBL_BUS_l1mrev)) %>%
    mutate(AMT_SBL_l100k = as.integer(AMT_SBL_l100k)) %>%
    mutate(AMT_SBL_250_100k = as.integer(AMT_SBL_250_100k)) %>%
    mutate(AMT_SBL_1m_250k = as.integer(AMT_SBL_1m_250k)) %>%
    mutate(AMT_SBL_BUS_l1mrev = as.integer(AMT_SBL_BUS_l1mrev))

  data <- data %>%
    select(COUNTY_FIPS, TRACT, YEAR, N_SBL_l100k, N_SBL_250_100k, N_SBL_1m_250k, N_SBL_BUS_l1mrev, AMT_SBL_l100k, AMT_SBL_250_100k, AMT_SBL_1m_250k, AMT_SBL_BUS_l1mrev)

  ### Assign the processed data to a data frame
  assign(paste0("SBL_Tract_", year), data)
}


### import 2004-2015
### New structure (one digit more for the MSA codes, also changes in length of loan-related strings in the end)

years <- 2004:2015

### Create separate data frames for each year

for (year in years) {
  ### Construct the file name for the current year
  file_name <- paste0("0_Raw Data/CRA/Aggregate files/", year,"exp_aggr.dat")

  ### Read the data for the current year
  data <- read.delim(file_name, header = FALSE)

  ### Extract columns from the original data
  data <- data %>%
    mutate(TABLE = substr(V1,1,5)) %>%
    mutate(YEAR = substr(V1,6,9)) %>%
    mutate(LOAN_TYPE = substr(V1,10,10)) %>%
    mutate(ACTION = substr(V1,11,11)) %>%
    mutate(STATE = substr(V1,12,13)) %>%
    mutate(COUNTY = substr(V1,14,16)) %>%
    mutate(MSA = substr(V1,17,21)) %>%
    mutate(TRACT = substr(V1,22,28)) %>%
    mutate(SPLIT_COUNTY = substr(V1,29,29)) %>%
    mutate(POP_CLASS = substr(V1,30,30)) %>%
    mutate(INCOME_GRP = substr(V1,31,33)) %>%
    mutate(REP_LEVEL = substr(V1,34,36)) %>%
    mutate(N_SBL_l100k = substr(V1,37,46)) %>%
    mutate(AMT_SBL_l100k = substr(V1,47,56)) %>%
    mutate(N_SBL_250_100k = substr(V1,57,66)) %>%
    mutate(AMT_SBL_250_100k = substr(V1,67,76)) %>%
    mutate(N_SBL_1m_250k = substr(V1,77,86)) %>%
    mutate(AMT_SBL_1m_250k = substr(V1,87,96)) %>%
    mutate(N_SBL_BUS_l1mrev = substr(V1,97,106)) %>%
    mutate(AMT_SBL_BUS_l1mrev = substr(V1,107,116))

  ### Keep only the loan origination table
  data <- data %>%
    filter(TABLE == "A1-1 ")

  ### Drop the totals in between
  data <- data %>%
    filter(REP_LEVEL != "100") %>%
    filter(REP_LEVEL != "200") %>%
    filter(REP_LEVEL != "210")

  ### Create COUNTY_FIPS
  data <- data %>%
    mutate(COUNTY_FIPS = paste0(STATE, COUNTY))

  ### Sort the data
  data <- data %>%
    arrange(COUNTY_FIPS, TRACT)

  ### Convert columns to integer data type
  data <- data %>%
    mutate(N_SBL_l100k = as.integer(N_SBL_l100k)) %>%
    mutate(N_SBL_250_100k = as.integer(N_SBL_250_100k)) %>%
    mutate(N_SBL_1m_250k = as.integer(N_SBL_1m_250k)) %>%
    mutate(N_SBL_BUS_l1mrev = as.integer(N_SBL_BUS_l1mrev)) %>%
    mutate(AMT_SBL_l100k = as.integer(AMT_SBL_l100k)) %>%
    mutate(AMT_SBL_250_100k = as.integer(AMT_SBL_250_100k)) %>%
    mutate(AMT_SBL_1m_250k = as.integer(AMT_SBL_1m_250k)) %>%
    mutate(AMT_SBL_BUS_l1mrev = as.integer(AMT_SBL_BUS_l1mrev))

  data <- data %>%
    select(COUNTY_FIPS, TRACT, YEAR, N_SBL_l100k, N_SBL_250_100k, N_SBL_1m_250k, N_SBL_BUS_l1mrev, AMT_SBL_l100k, AMT_SBL_250_100k, AMT_SBL_1m_250k, AMT_SBL_BUS_l1mrev)

  ### Assign the processed data to a data frame
  assign(paste0("SBL_Tract_", year), data)
}

### import 2016-2021
### New structure (individual dat files per table)

years <- 2016:2022

### Create separate data frames for each year

for (year in years) {
  ### Construct the file name for the current year
  file_name <- paste0("0_Raw Data/CRA/Aggregate files/", year,"exp_aggr.dat")

  ### Read the data for the current year
  data <- read.delim(file_name, header = FALSE)

  ### Extract columns from the original data
  data <- data %>%
    mutate(TABLE = substr(V1,1,5)) %>%
    mutate(YEAR = substr(V1,6,9)) %>%
    mutate(LOAN_TYPE = substr(V1,10,10)) %>%
    mutate(ACTION = substr(V1,11,11)) %>%
    mutate(STATE = substr(V1,12,13)) %>%
    mutate(COUNTY = substr(V1,14,16)) %>%
    mutate(MSA = substr(V1,17,21)) %>%
    mutate(TRACT = substr(V1,22,28)) %>%
    mutate(SPLIT_COUNTY = substr(V1,29,29)) %>%
    mutate(POP_CLASS = substr(V1,30,30)) %>%
    mutate(INCOME_GRP = substr(V1,31,33)) %>%
    mutate(REP_LEVEL = substr(V1,34,36)) %>%
    mutate(N_SBL_l100k = substr(V1,37,46)) %>%
    mutate(AMT_SBL_l100k = substr(V1,47,56)) %>%
    mutate(N_SBL_250_100k = substr(V1,57,66)) %>%
    mutate(AMT_SBL_250_100k = substr(V1,67,76)) %>%
    mutate(N_SBL_1m_250k = substr(V1,77,86)) %>%
    mutate(AMT_SBL_1m_250k = substr(V1,87,96)) %>%
    mutate(N_SBL_BUS_l1mrev = substr(V1,97,106)) %>%
    mutate(AMT_SBL_BUS_l1mrev = substr(V1,107,116))

  ### Keep only the loan origination table
  data <- data %>%
    filter(TABLE == "A1-1 ")

  ### Drop the totals in between
  data <- data %>%
    filter(REP_LEVEL != "100") %>%
    filter(REP_LEVEL != "200") %>%
    filter(REP_LEVEL != "210")

  ### Create COUNTY_FIPS
  data <- data %>%
    mutate(COUNTY_FIPS = paste0(STATE, COUNTY))

  ### Sort the data
  data <- data %>%
    arrange(COUNTY_FIPS, TRACT)

  ### Convert columns to integer data type
  data <- data %>%
    mutate(N_SBL_l100k = as.integer(N_SBL_l100k)) %>%
    mutate(N_SBL_250_100k = as.integer(N_SBL_250_100k)) %>%
    mutate(N_SBL_1m_250k = as.integer(N_SBL_1m_250k)) %>%
    mutate(N_SBL_BUS_l1mrev = as.integer(N_SBL_BUS_l1mrev)) %>%
    mutate(AMT_SBL_l100k = as.integer(AMT_SBL_l100k)) %>%
    mutate(AMT_SBL_250_100k = as.integer(AMT_SBL_250_100k)) %>%
    mutate(AMT_SBL_1m_250k = as.integer(AMT_SBL_1m_250k)) %>%
    mutate(AMT_SBL_BUS_l1mrev = as.integer(AMT_SBL_BUS_l1mrev))

  data <- data %>%
    select(COUNTY_FIPS, TRACT, YEAR, N_SBL_l100k, N_SBL_250_100k, N_SBL_1m_250k, N_SBL_BUS_l1mrev, AMT_SBL_l100k, AMT_SBL_250_100k, AMT_SBL_1m_250k, AMT_SBL_BUS_l1mrev)

  ### Assign the processed data to a data frame
  assign(paste0("SBL_Tract_", year), data)
}
################################################################################


### Unite annual data frames
SB_lending_origination_all <- rbind(SBL_Tract_1997, SBL_Tract_1998, SBL_Tract_1999, SBL_Tract_2000, SBL_Tract_2001, SBL_Tract_2002, SBL_Tract_2003, SBL_Tract_2004, SBL_Tract_2005, SBL_Tract_2006, SBL_Tract_2007, SBL_Tract_2008, SBL_Tract_2009, SBL_Tract_2010, SBL_Tract_2011, SBL_Tract_2012, SBL_Tract_2013, SBL_Tract_2014, SBL_Tract_2015, SBL_Tract_2016, SBL_Tract_2017, SBL_Tract_2018, SBL_Tract_2019, SBL_Tract_2020, SBL_Tract_2021, SBL_Tract_2022)

SB_lending_origination_all <- SB_lending_origination_all %>%
  arrange(COUNTY_FIPS, TRACT, YEAR)

SB_lending_origination_all <- SB_lending_origination_all %>%
  mutate(COUNTY_FIPS_int= as.integer(COUNTY_FIPS))

SB_lending_origination_all <- SB_lending_origination_all %>%
  mutate(total_loan_n = N_SBL_l100k+ N_SBL_1m_250k+ N_SBL_250_100k) %>%
  mutate(total_loan_amt = AMT_SBL_l100k+ AMT_SBL_1m_250k+ AMT_SBL_250_100k)

rm(SBL_Tract_1997, SBL_Tract_1998, SBL_Tract_1999, SBL_Tract_2000, SBL_Tract_2001, SBL_Tract_2002, SBL_Tract_2003, SBL_Tract_2004, SBL_Tract_2005, SBL_Tract_2006, SBL_Tract_2007, SBL_Tract_2008, SBL_Tract_2009, SBL_Tract_2010, SBL_Tract_2011, SBL_Tract_2012, SBL_Tract_2013, SBL_Tract_2014, SBL_Tract_2015, SBL_Tract_2016, SBL_Tract_2017, SBL_Tract_2018, SBL_Tract_2019, SBL_Tract_2020, SBL_Tract_2021, SBL_Tract_2022, data)

### Save as Stata .dta
write_dta(SB_lending_origination_all, "1_Input Files/SBL Data/tract_level_lending.dta")


################################################################################
### Prepare tract level facility location data
################################################################################

data <- read_dta("1_Input Files/Distance/facility_loc_ann.dta")
pts_sf <- st_as_sf(data, coords = c("longitude", "latitude"), crs = 4326, remove = FALSE)

cache_dir   <- "0_Raw Data/Geo Shapefiles/"
extract_dir <- "4_temp Files/nhgis_tracts_2010_extract"

dir.create(cache_dir, showWarnings = FALSE, recursive = TRUE)
dir.create(extract_dir, showWarnings = FALSE, recursive = TRUE)

nhgis_zip <- file.path(cache_dir, "nhgis0001_shape.zip")
stopifnot(file.exists(nhgis_zip))

### Robust NHGIS shapefile locator/extractor
get_nhgis_shp <- function(nhgis_zip, extract_dir, tag = "nhgis0001_shape") {
  out_dir <- file.path(extract_dir, tag)
  dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

  ### helper: find shp recursively
  find_shp <- function(path) {
    list.files(path, pattern = "\\.shp$", full.names = TRUE, ignore.case = TRUE, recursive = TRUE)
  }

  ### If already extracted, reuse
  shp_files <- find_shp(out_dir)
  if (length(shp_files) > 0) return(shp_files[1])

  ### Inspect zip content
  z <- unzip(nhgis_zip, list = TRUE)
  names_in_zip <- z$Name

  shp_in_zip <- grep("\\.shp$", names_in_zip, ignore.case = TRUE, value = TRUE)
  inner_zip  <- grep("\\.zip$", names_in_zip, ignore.case = TRUE, value = TRUE)

  ### Case A: ZIP contains shapefile directly (maybe nested in folders)
  if (length(shp_in_zip) > 0) {
    unzip(nhgis_zip, exdir = out_dir, overwrite = TRUE)

    shp_files <- find_shp(out_dir)
    if (length(shp_files) == 0) {
      stop("Unzipped NHGIS archive but still no .shp found under: ", out_dir)
    }
    return(shp_files[1])
  }

  ### Case B: ZIP contains another ZIP (common for NHGIS extracts)
  if (length(inner_zip) > 0) {
    ### Extract all inner zips (some extracts contain multiple)
    unzip(nhgis_zip, files = inner_zip, exdir = out_dir, overwrite = TRUE)

    ### For each inner zip, extract into its own folder
    for (inner in inner_zip) {
      inner_path <- file.path(out_dir, inner)
      if (!file.exists(inner_path)) next

      inner_tag <- tools::file_path_sans_ext(basename(inner))
      inner_out <- file.path(out_dir, paste0("inner_", inner_tag))
      dir.create(inner_out, showWarnings = FALSE, recursive = TRUE)

      unzip(inner_path, exdir = inner_out, overwrite = TRUE)

      shp_files <- find_shp(inner_out)
      if (length(shp_files) > 0) return(shp_files[1])
    }

    stop("Found inner .zip(s) in NHGIS archive, but none contained a .shp after extraction.")
  }

  ### Case C: neither shp nor inner zip present
  stop(
    "NHGIS zip contains no .shp and no nested .zip. ",
    "First entries: ", paste(head(names_in_zip, 30), collapse = ", ")
  )
}

nhgis_shp <- get_nhgis_shp(nhgis_zip, extract_dir, tag = "nhgis0001_shape")
cat("Using NHGIS shapefile:\n", nhgis_shp, "\n")

### Read tracts + build 11-digit 2010 tract GEOID robustly
tracts_raw <- st_read(nhgis_shp, quiet = TRUE) %>%
  st_make_valid()

### Normalize column names
names(tracts_raw) <- toupper(names(tracts_raw))

make_tract_geoid11 <- function(df) {
  nms <- names(df)

  ### Case A: already has an 11-digit GEOID field
  if ("GEOID" %in% nms)   return(df %>% mutate(TRACT2010 = str_extract(GEOID, "\\d{11}$")))
  if ("GEOID10" %in% nms) return(df %>% mutate(TRACT2010 = str_extract(GEOID10, "\\d{11}$")))

  ### Case B: TIGER-style components exist
  if (all(c("STATEFP", "COUNTYFP", "TRACTCE") %in% nms)) {
    return(df %>% mutate(TRACT2010 = paste0(STATEFP, COUNTYFP, TRACTCE)))
  }
  if (all(c("STATEFP10", "COUNTYFP10", "TRACTCE10") %in% nms)) {
    return(df %>% mutate(TRACT2010 = paste0(STATEFP10, COUNTYFP10, TRACTCE10)))
  }

  ### Case C: NHGIS GISJOIN exists (may contain digits; try extracting 11-digit run)
  if ("GISJOIN" %in% nms) {
    out <- df %>% mutate(TRACT2010 = str_extract(GISJOIN, "\\d{11}$"))
    if (all(is.na(out$TRACT2010))) out <- df %>% mutate(TRACT2010 = str_extract(GISJOIN, "\\d{11}"))
    return(out)
  }

  stop(
    "Could not construct a tract GEOID. Available columns include: ",
    paste(head(nms, 60), collapse = ", "),
    if (length(nms) > 60) " ..." else ""
  )
}

tracts_raw <- st_read(nhgis_shp, quiet = TRUE)

geom_col <- attr(tracts_raw, "sf_column")

names(tracts_raw) <- ifelse(
  names(tracts_raw) == geom_col,
  geom_col,
  toupper(names(tracts_raw))
)

attr(tracts_raw, "sf_column") <- geom_col

tracts_tmp <- make_tract_geoid11(tracts_raw)
tracts_tmp$TRACT2010 <- stringr::str_pad(tracts_tmp$TRACT2010, 11, side = "left", pad = "0")

tracts_2010 <- tracts_tmp[!is.na(tracts_tmp$TRACT2010), c("TRACT2010", geom_col)]
sf::st_geometry(tracts_2010) <- geom_col

tracts_2010 <- sf::st_transform(tracts_2010, 5070)

### Spatial join: points -> 2010 tracts
pts_sf_5070 <- st_transform(pts_sf, 5070)

pts_with_tract <- st_join(
  pts_sf_5070,
  tracts_2010,
  join = st_within,
  left = TRUE
)

### Output
final <- pts_with_tract %>%
  st_transform(4326) %>%
  st_drop_geometry() %>%
  rename(tract2010 = TRACT2010)

write_dta(final, "1_Input Files/TRI/tract_level_fac_loc.dta")
################################################################################
################################################################################