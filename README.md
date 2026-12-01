# Replication pack – Gallemore & Giese (2026), Table 3, column 2

Doctoral Accounting Research Seminar, WU Vienna (Track A, empirical). Defence on 1 December 2026.

Gallemore, J., & Giese, V. (2026). Unintended Regulatory Spillovers: The Impact of Bank Regulatory Oversight on Environmental Enforcement. *Journal of Accounting Research*. DOI 10.1111/1475-679x.70088.

The project reproduces Table 3, column 2 with the authors' code (Stage 1). It lets an AI model (Claude Opus 5.5 in claude.ai) rebuild the specification from a written description (Stage 2: Run 1 blind, Run 2 with the paper), decomposes the deviations, and runs one pre-registered stress test. Main results: `08_report/report.pdf`. Sources, versions, interventions and AI use: `08_report/integrity_appendix.pdf`. Variable definitions across paper, authors' code and AI code: `08_report/variable_map.md`.

## Access

This repository is public. Questions and comments: please open an issue or contact the author (Milos Milosevic, WU Vienna; GitHub user milosmilosevic-glitch).

The authors' replication package in `02_package/` (including `ComprehensiveLogFile_GG.log`) and the datasheet in `01_paper/` are unchanged copies of the files the Journal of Accounting Research publishes for the paper ("datasheet, code, identifiers, and log files", [zip](https://www.chicagobooth.edu/-/media/research/arc/docs/journal/online-supplements/gg-datasheet-code-identifiers-and-log-files.zip); SHA-256 checked on 1 Dec 2026). The JAR zip also contains `primary_sample_County_FIPSs.csv`, which is not included here.

## What is not included

Licensed data (WRDS Bank Regulatory, S&P Capital IQ Pro) and every data file derived from them are not part of this pack. That covers raw data and all intermediate files, e.g. `county_year_panel.dta`, `stacked_sample.dta`. They lived outside the project folder (`~/Documents/gg-data/stage1/`) and were never given to an AI tool as files; licensed content visible in four screenshots is disclosed in the Integrity Appendix (A6, Disclosure 3). The pack contains scripts that rebuild the authors' input files from a user's own exports, and aggregate outputs only (coefficients, standard errors, N, p-values, counts).

Also not included are third-party documents that are not needed to reproduce the results: the paper itself (see the DOI above), the course slides of the seminar and the WU slide template. Without the template, `09_slides/build_slides.py` cannot rebuild the deck; the finished deck is included.

## Folders

| Folder | Content |
|---|---|
| `00_admin/` | Approved proposal, setup prompts, FFIEC download proof (course slides and WU slide template not included) |
| `01_paper/` | The authors' datasheet (the paper itself is not included; DOI above) |
| `02_package/` | The authors' replication package, unchanged, including their comprehensive log file (`ComprehensiveLogFile_GG.log`, run 24 Aug 2026) |
| `03_stage1/` | Runnable copy of the authors' pipeline (changes marked `STAGE1-…` in place), download and preparation scripts, checks, runbook (`stage1_runbook.md`), raw-file checklist, log extract of the Stage 1 run (`run_extracts/`), comparison with the authors' log (`authors_log_comparison.md`) |
| `04_runs/` | Knowledge test, Run 1 and Run 2: frozen specification sheet, prompts, model answers, settings screenshots, SHA-256 files; schema of the panel given to Run 1 (`schema/`) |
| `05_stage2/` | AI scripts as returned (`run1_script_original.R`, `run2_script_original.R`, with hashes), their console logs and results, comparison tables with verdicts, diagnosis script and results (`diagnosis/`) |
| `06_stresstest/` | Stress-test do-file and its aggregate results |
| `07_comparison/` | Comparison script, inputs and the Stage 1 comparison table with verdicts |
| `08_report/` | Main report and Integrity Appendix (Quarto sources, PDF, DOCX), variable map |
| `09_slides/` | Defence slides (PPTX with full speaker notes, PDF), the script that builds them from the WU template (template not included) and the speaker notes (`speaker_notes.py`, `speaker_notes.md`) |
| `log/log.md` | Time-stamped log of every human intervention, download, deviation and AI support step |
| `CLAUDE.md`, `AGENTS.md` | Project rules and decisions as given to the AI support tools (Claude Code; an earlier copy for Codex) |

## How to reproduce

Software: StataNow 19.5 SE with `reghdfe`, `ftools`, `winsor2`, `unique`, `estout`, `egenmore`, `ebalance`; R 4.6.2 with the packages of `1_Data_Import_Cleaning.R` (incl. `noncensus` from GitHub), and `fixest`, `haven`, `data.table` for Stage 2; Quarto for the report; Python 3 with `python-pptx` for the slides. Exact versions: Integrity Appendix, A3.

1. **Raw data.** Create the folder structure under a data folder outside the project (`bash 03_stage1/make_dirs.sh <data root>`; default `~/Documents/gg-data/stage1`). Download the public sources (`03_stage1/download_public_data.py`, `place_manual_downloads.py`; archived BLS files per `bls_archive_links.md`). Export WRDS (`download_wrds.R`) and Capital IQ Pro data with your own licence, and build the authors' SEA files (`Rscript 03_stage1/prepare_capiq.R build <export folder> --asof 2024-03-01`). Check completeness with `check_raw_files.sh` against `raw_files_checklist.md`. Data vintages and download dates: Integrity Appendix, A2.
2. **Stage 1.** In `03_stage1/_Masterfile.do`, set `$path` to the data folder and `$scripts` to `<project>/03_stage1`, and adjust the Rscript path (`/usr/local/bin/Rscript`) if yours differs. Then run in Stata:
   ```
   do "<project>/03_stage1/_Masterfile.do"
   ```
   It runs the R import and `2_Data_Processing.do`, `3_Sample.do` and `4_Tests.do`. The copies stop by a marked `exit` once Table 3 is written. Output: `3_Output Files/TABLE_3.csv` and a dated log in `_log/`. Details and checkpoints: `03_stage1/stage1_runbook.md`.
3. **Stress test.** In Stata, after Stage 1:
   ```
   global path "<data folder>"
   do "<project>/06_stresstest/stresstest.do"
   ```
4. **Stage 2.** Copy the AI scripts unchanged next to `county_year_panel.dta` (editing `panel_path` would change their SHA-256), then run there:
   ```
   Rscript --vanilla run1_script_original.R
   Rscript --vanilla run2_script_original.R
   ```
   Check the hashes in `05_stage2/*.sha256` first. `run2_script_original.sha256` names the file by an absolute path on the author's machine, so compare the value by hand (`shasum -a 256 05_stage2/run2_script_original.R`) rather than with `-c`. Likewise, `04_runs/run2_FROZEN.sha256` lists the paper PDF, which is not part of this repository; check that line against your own copy of the paper.
5. **Diagnosis.** From the folder of `county_year_panel.dta`:
   ```
   Rscript --vanilla <project>/05_stage2/diagnosis/diagnose_stage2.R
   ```
6. **Comparison tables.** From the project folder, after entering the aggregate results in the input files:
   ```
   Rscript 07_comparison/compare_results.R
   Rscript 07_comparison/compare_results.R 05_stage2/comparison_run1/results_input_run1.csv
   Rscript 07_comparison/compare_results.R 05_stage2/comparison_run2/results_input_run2.csv
   ```
7. **Report and slides.**
   ```
   cd 08_report && quarto render report.qmd && quarto render integrity_appendix.qmd
   python3 09_slides/build_slides.py
   ```

All scripts that touch data were run by the author. The AI tools wrote or adapted code but never executed anything on the data. The one exception on the data side: with the author's permission, Claude Code downloaded 31 archived public BLS files into the data folder. Two access attempts by Claude Code were blocked by its permission check (Integrity Appendix, A6, Disclosure 6).

## Key results

| | Published | Stage 1 | Run 1 (blind) | Run 2 (paper) |
|---|---|---|---|---|
| *Nonattain* | −7.299 | −7.416 | −8.046 | −8.606 |
| *Nonattain × High Oversight* | 6.231 (p ≈ .012) | 6.480 (p .0092) | 3.325 (p .413) | 7.667 (p .0105) |
| Sum, p | −1.068, .180 | −0.935, .229 | −4.721, .085 | −0.939, .405 |
| N | 251,008 | 251,051 | 209,223 | 234,508 |

Stress test (without control counties ever in NAS): interaction 6.572 (p .0085), *holds*. Verdicts per checkpoint: `07_comparison/comparison_table_stage1_verdicts.md`, `05_stage2/comparison_run1/` and `comparison_run2/`.
