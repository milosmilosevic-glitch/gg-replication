#!/bin/bash
# Stage 1: check that every raw file the active pipeline code expects is in place.
# Run by the user:  bash 03_stage1/check_raw_files.sh
# Tests file EXISTENCE only and prints OK / MISSING per expected path plus file
# counts for the two folders that the code reads wholesale. Opens no file.
# Optional argument: another data root (default: ~/Documents/gg-data/stage1).
set -uo pipefail

BASE="${1:-$HOME/Documents/gg-data/stage1}"
RAW="$BASE/0_Raw Data"
missing=0

chk() {
  if [ -f "$RAW/$1" ]; then
    echo "OK       $1"
  else
    echo "MISSING  $1"
    missing=$((missing + 1))
  fi
}

# 1_Data_Import_Cleaning.R
chk "Pollutant weights/chemical_data_rsei_v2312.csv"
chk "Pollutant weights/toxicity_data_rsei_v2312.xlsx"
for y in $(seq 1998 2022); do chk "TRI/${y}_us.csv"; done
chk "EPA NAS/phistory.xls"
chk "County Controls/GDP/SAGDP2N__ALL_AREAS_1997_2022.csv"
chk "County Controls/GDP/SAGDP2S__ALL_AREAS_1963_1997.csv"
chk "County Controls/Demographics/County_econ_profile_1969_2021.csv"
for y in $(seq 1996 2021); do chk "CRA/${y}exp_discl.dat"; done
for y in $(seq 1996 2021); do chk "CRA/Transmittal files/CRA${y}.dat"; done
for f in RCON_1 RCON_2 RCFD_1 RCFD_2 RCFA RCOW RCOA RCFW; do chk "Call Reports/${f}.csv"; done

# 2_Data_Processing.do, lines 1-591
chk "Call Reports/ID Map/rcon_cert_rssdid.dta"
chk "Call Reports/WRDS_Export_OperationalVars.csv"
chk "Bank Enforcement/SPGlobal_EnforcementActions_01-Mar-2024_v2.xlsx"
chk "Bank Enforcement/terminated_SPGlobal_EnforcementActions_01-Mar-2024_v2.xlsx"

# Folders read wholesale (file names are not fixed in the code)
n_emp=$(find "$RAW/County Controls/Employment" -maxdepth 1 -type f -name "*.xlsx" 2>/dev/null | wc -l | tr -d ' ')
# list.files() in the R script returns files AND subfolders, so both are counted
n_sod=$(find "$RAW/SOD" -mindepth 1 -maxdepth 1 ! -name ".*" 2>/dev/null | wc -l | tr -d ' ')
n_sod_other=$(find "$RAW/SOD" -mindepth 1 -maxdepth 1 ! -name ".*" ! \( -type f -name "*.csv" \) 2>/dev/null | wc -l | tr -d ' ')
echo "COUNT    County Controls/Employment/*.xlsx : $n_emp  (code reads every .xlsx in the folder)"
echo "COUNT    SOD/ visible entries              : $n_sod  (code reads every entry; needs at least 23)"
echo "COUNT    SOD/ entries that are not .csv    : $n_sod_other  (must be 0; subfolders count)"

echo "----"
echo "Missing fixed-name files: $missing"
if [ "$missing" -gt 0 ] || [ "$n_sod" -lt 23 ] || [ "$n_sod_other" -gt 0 ] || [ "$n_emp" -eq 0 ]; then
  exit 1
fi
