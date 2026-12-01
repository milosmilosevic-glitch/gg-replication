#!/bin/bash
# Stage 1: create the folder tree that the active pipeline code expects under $path.
# Run by the user:  bash 03_stage1/make_dirs.sh
# Creates empty folders only. Reads, lists and deletes nothing.
# Optional argument: another data root (default: ~/Documents/gg-data/stage1).
set -euo pipefail

BASE="${1:-$HOME/Documents/gg-data/stage1}"

# --- Output folders written by the active code -------------------------------
# 1_Data_Import_Cleaning.R (all sections run)
mkdir -p "$BASE/1_Input Files/TRI"
mkdir -p "$BASE/1_Input Files/EPA NAS"
mkdir -p "$BASE/1_Input Files/County Controls"
mkdir -p "$BASE/1_Input Files/SBL Data"
mkdir -p "$BASE/1_Input Files/SOD"
mkdir -p "$BASE/1_Input Files/Call Rep"
# 2_Data_Processing.do, lines 1-591 (also writes to "Call Rep" and "SBL Data")
mkdir -p "$BASE/1_Input Files/Bank Enforcement"
# 3_Sample.do
mkdir -p "$BASE/2_dta Files"
mkdir -p "$BASE/4_temp Files"
# 4_Tests.do up to Table 3 (TABLE_1_PanelC.xlsx, TABLE_2.csv, TABLE_3.csv)
mkdir -p "$BASE/3_Output Files"
# _Masterfile.do (also created by the masterfile itself)
mkdir -p "$BASE/_log"

# --- Raw data folders read by the active code (names exactly as in the code) --
# 1_Data_Import_Cleaning.R also WRITES four intermediate CSV files into
# "0_Raw Data/County Controls" (lines 546, 611, 676, 699).
mkdir -p "$BASE/0_Raw Data/Pollutant weights"
mkdir -p "$BASE/0_Raw Data/TRI"
mkdir -p "$BASE/0_Raw Data/EPA NAS"
mkdir -p "$BASE/0_Raw Data/County Controls/Employment"
mkdir -p "$BASE/0_Raw Data/County Controls/GDP"
mkdir -p "$BASE/0_Raw Data/County Controls/Demographics"
mkdir -p "$BASE/0_Raw Data/CRA/Transmittal files"
mkdir -p "$BASE/0_Raw Data/SOD"
mkdir -p "$BASE/0_Raw Data/Call Reports/ID Map"
mkdir -p "$BASE/0_Raw Data/Bank Enforcement"

echo "Folders created under: $BASE"
