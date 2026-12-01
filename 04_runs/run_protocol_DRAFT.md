# Run protocol (Run 1 and Run 2)

Status: DRAFT. Restates CLAUDE.md section 2, rules 1 and 6, and section 3 for use at the keyboard. Two points go beyond CLAUDE.md; the user confirmed both on 2026-11-26 (extended thinking on; section 4 of the sheet kept).

**Settings for both runs**
- claude.ai, incognito chat, web search off, no other tools or connectors.
- Model: Claude Opus 5.5. Extended thinking on in both runs (user decision 2026-11-26). Precision before Run 1 (2026-11-26): the claude.ai interface has no separate extended-thinking switch; thinking is set by "Aufwand" (effort), fixed at "Hoch" (high). Permission mode "Manuell" (Claude asks before using tools or opening websites; any such request is declined and logged). Plugins alphaXiv, Consensus and Claude in Chrome off; web search and all skills (own skills incl. paper-replikation, AI Skills) switched off in the account settings for Run 1 and Run 2, to be switched on again afterwards. Tool loading "Tools bei Bedarf laden" (default). Record every other setting as it is at the time of the run and keep it identical in Run 2.
- One message per run, no follow-up messages. Only the files and texts listed below.

**Run 1 (blind).** Input: `run1_prompt` followed by the full text of the frozen specification sheet. No paper, no title, no results.

**Run 2.** Input: `run2_prompt` with three attachments: the published paper (PDF), the frozen specification sheet, the frozen Run 1 script.

**Before each run.** Remove status lines and placeholders, then freeze the prompt and the specification sheet: final text file plus SHA-256, entry in `log/log.md`.

**After each run.** Save the complete output as PDF and as text, compute SHA-256 for both, and record model, date and time, settings and prompt in `log/log.md`. Copy the script unchanged to `05_stage2/`.

**Executing the code.** The user runs the script locally. Any change needed to make it run is made by the user and logged as an intervention (what, why, duration). The original script stays untouched next to the changed copy.

## Design notes on the Run 1 materials (not part of any prompt)

**What the specification sheet deliberately leaves open.** The paper's text is equally silent on these points, so Run 1 tests what the model makes of the published description. Choices the model makes here are classified as documentation gaps of the paper, not as AI errors:
1. How the pre-period exposure of a county is aggregated over the five years, and over which sample the median for High Oversight is taken.
2. How the five-year look-back for treatment events is handled when earlier years are missing, and how repeated switches of the same county are treated.
3. Whether the estimation sample is restricted beyond the described steps (for example units without pre-period observations, singletons).
4. Whether Bank Regulatory Oversight is winsorized, and whether winsorizing is repeated on the stacked sample.
5. Which lower-level terms of the interaction enter the model, in particular Post × High Oversight. The authors' code includes it (3_Sample.do line 371); it is not absorbed by the fixed effects and changes the estimates. The sheet repeats the paper's phrase "all lower-level interactions and main effects".
6. Whether a treatment event is a switch against the previous observation (authors' code: cohorts from 2000 on, first observation never an event, only units with another event in the pre-window dropped) or requires five observed years without nonattainment status (literal reading: cohorts from 2004 on).
7. Whether a control county enters a cohort only if it is observed in the cohort's treatment year (authors' code, 3_Sample.do lines 232 and 252-255).

Added 2026-11-26 before Run 1, after the independent review of the Run 1 materials (log 17:25), on the user's decision. Differences that trace back to points 1 to 7 are reported as documentation gaps of the paper. Choices that contradict an explicit statement of the sheet or the prompt remain AI errors.

**What the sheet discloses although it is not in the paper.** Section 4 states the state of the data file (lead already built, filters applied, winsorizing already done on the county-year panel). Kept (user decision 2026-11-26); disclosed in the integrity appendix. Without it, differences caused by the file's preprocessing would be wrongly attributed to the model.

**Wording.** "Bank Regulatory Oversight" also appears in the paper's subtitle. It is part of the approved neutral research question and cannot be avoided.
