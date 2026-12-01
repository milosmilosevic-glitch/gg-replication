# CLAUDE.md – Replikation Gallemore & Giese (2026)

Projektkontext für Claude Code und das Claude-Projekt „GG Replication – Doctoral Seminar“. Stand: 29.11.2026 (Report, Integrity Appendix und Folien fertig; Setup-Interview, Sichtung von `4_Tests.do`, Abhängigkeitsprüfung, Datenbeschaffung, Stufe-1-Lauf und Stresstest eingearbeitet; Details in `log/log.md`, `03_stage1/review_4_Tests_3_Sample.md` und `03_stage1/stage1_runbook.md`). Diese Datei fasst alle Entscheidungen aus der Planungsphase (claude.ai) zusammen. Bei Widerspruch zwischen dieser Datei und einer neuen Anweisung des Users gilt die Anweisung des Users; die Datei wird dann aktualisiert.

**Sprache:** Mit dem User Deutsch. Code, Code-Kommentare, Report und Folien auf Englisch.

---

## 1. Worum es geht

- **Kurs:** Doctoral Accounting Research Seminar, WU Wien (Abteilung Unternehmensrechnung und Revision). Assignment: „AI-Assisted Reproduction and Verification of Accounting Research“.
- **Paper:** Gallemore, J., & Giese, V. (2026). Unintended Regulatory Spillovers: The Impact of Bank Regulatory Oversight on Environmental Enforcement. *Journal of Accounting Research*. DOI 10.1111/1475-679x.70088.
- **Track:** A (empirisch).
- **Proposal:** genehmigt (liegt als Dokument in claude.ai; PDF unter `00_admin/`).
- **Präsentation:** 01.12.2026 – 12 min Vortrag + 8 min Diskussion.
- **Abgaben:** Main Report (3,500–5,000 Wörter), Replication Pack (Skripte, Variable Map, Outputs), Integrity Appendix (Quellen, Versionen, Limitationen, KI-/Tool-Nutzung, Zugangsbeschränkungen, KI-Dokumentationsschema), Seminar Defence.
- **Pflicht-Herzstück:** Gegenüberstellung „original result vs. independently reconstructed result“.
- **Bewertung (100 Punkte):** Choice & RQ 10 · Faithful reconstruction 25 · Independent verification inkl. KI-Fehleranalyse 25 · Stress test & inference 20 · Transparency & integrity 10 · Communication 10. Eine nur teilweise oder gescheiterte Replikation kann volle Punkte erreichen, wenn sie sauber dokumentiert ist.

---

## 2. Harte Regeln (nicht verhandelbar)

1. **Claude Code ist Werkzeug, nicht Untersuchungsobjekt.** Run 1 und Run 2 laufen ausschließlich in claude.ai: Inkognito-Chat, Websuche aus, keine Dateien außer den vorgesehenen, Modell Claude Opus 5.5. Niemals Runs in Claude Code durchführen. Eine Abweichung davon wäre eine Protokollabweichung.
2. **Lizenzierte Daten nicht lesen.** Alle Rohdaten und alle von der Pipeline erzeugten Datensätze liegen **außerhalb des Projektordners** unter `~/Documents/gg-data/` (siehe Abschnitt 6 und 8), auch abgeleitete Mikrodaten wie `EA_county_lendw.dta`, `county_year_panel.dta` und `stacked_sample.dta`. Dieser Ordner wird weder in Claude Code noch im Claude-Projekt verbunden oder geöffnet; so ist die Trennung technisch gesichert, nicht nur per Regel. Claude öffnet, gibt aus und fasst nichts aus `gg-data/` zusammen. Erlaubt: Variablennamen, Schemata und aggregierte Kennzahlen, die der User selbst bereitstellt. Bei Unklarheit nachfragen statt lesen.
3. **Ausführen und Verifizieren macht der User.** Claude Code darf Code schreiben und anpassen, führt aber nichts aus, was auf `gg-data/` zugreift. Hilfsskripte (z. B. für die Vergleichstabelle) arbeiten nur mit aggregierten Regressionsoutputs (Koeffizienten, SE, N, p-Werte), die der User in `07_comparison/` ablegt. Das Urteil „Reproduced / Partially / Diverged“ trifft der User. Jede Unterstützung durch Claude Code wird als Support-Nutzung im Log vermerkt.
4. **Nie die Spezifikation ändern, um ein publiziertes Ergebnis zu erzwingen.** Abweichungen sind Befunde.
5. **Vorab festgelegt:** Schwellenwerte (Abschnitt 4) und Stresstest (Abschnitt 5) sind präregistriert. Änderungen nur als dokumentierte Abweichung mit Begründung.
6. **Alles loggen.** Jede menschliche Intervention (was, warum, Dauer) und jede KI-Unterstützung kommt in `log/log.md`. Run-Outputs werden eingefroren: PDF + Text + SHA-256-Hash, mit Modell, Datum/Uhrzeit, Settings, Prompt.
7. **Git:** Die Daten liegen ohnehin außerhalb des Repos; `.gitignore` schließt zusätzlich alle `.dta`-, `.xlsx`- und `.csv`-Dateien aus. Keine lizenzierten Daten in Git, GitHub oder den Obsidian-Vault.

---

## 3. Design (genehmigtes Proposal)

**Focal Target:** Tabelle 3, Spalte 2 (bevorzugte Spezifikation der Autoren).

| Größe | Publiziert |
|---|---|
| *Nonattain* | −7.299 (SE 2.351) |
| *Nonattain × High Oversight* | 6.231 (SE 2.475) |
| Summe (1)+(2), F-Test | −1.068, p = .180 |
| N (stacked) | 251,008 |
| R² | 0.915 |

Modell: Stacked DiD (Cengiz et al. 2019), ±5-Jahres-Fenster je Kohorte, Cohort×County- und Cohort×Year-FE, fünf verzögerte Kontrollen (GDP Growth, Unemployment, Labor Force, Population Growth, Per Capita Income), SE geclustert auf Cohort-County, Winsorizing 1/99 % auf dem ungestapelten County-Jahr-Panel (Kontrollen vor dem Missing-Filter, Lead-Variablen nach dem Filter ab 1999). AV: CAA-Emissionen (TRI) pro Kopf, Lead t+1. Regression im Code: `reghdfe f_caarel2population $triple_did $controls, absorb(county_fips#group_id group_id#year) vce(cluster county_fips#group_id)`.

**Checkpoints Sample (Tabelle 1, Panel A):** 56,972 County-Jahre / 2,718 Counties (TRI-Rohpanel) → 52,571 / 2,557 (nach fehlenden Kontrollen) → 50,358 / 2,551 (ab 1999) · Counties je in NAS: 591 im Rohpanel, 565 nach dem Filter ab 1999 (Tabelle 1 nennt 565) · 292 mit NAS-Wechsel · gestapelt 251,008 / 2,389. NAS-Schocks pro Jahr in Panel B (2004: 173 von 332).

**Stufe 1 – Referenzlauf (Originaldaten + Originalcode):** User zieht die Daten selbst und führt die Pipeline der Autoren in Stata/R aus. Abgleich der Fallzahlen mit dem Comprehensive Log File der Autoren. Abweichungen hier = Datenjahrgang oder Pipeline.

**Stufe 2 – KI-Reimplementation (Originaldaten + neuer Code):** Der Stufe-2-Code stammt ausschließlich aus Run 1 bzw. Run 2 in claude.ai, nie aus Claude Code. Claude Code darf ihn nicht korrigieren; nötige Eingriffe macht der User und loggt sie als Intervention. Der User liefert das Schema. Die KI bekommt das Schema von `county_year_panel.dta` (geschrieben von `3_Sample.do` vor dem Stacking) und schreibt R-Code (`fixest`) für Schock-Definition, Kohorten-Stacking, Kontrollgruppe, Fenster, *High Oversight*-Split, Winsorizing, Schätzung und F-Test. Der User führt den Code lokal aus. Abweichungen von Stufe 2 gegenüber Stufe 1 (gleiche Daten) = KI-Fehler.

**Run 1 (blind):** neutrale Forschungsfrage („Does exposure to bank regulatory oversight moderate the effect of nonattainment designation on county-level industrial emissions?“), Variablendefinitionen (Appendix B), Design in Worten, Panel-Schema. Nicht enthalten: Titel, Hypothesenrichtung, Ergebnisse, Tabellen, Abbildungen, Interpretation der Autoren.
**Run 2:** volles Paper + eingefrorener Run-1-Code; KI prüft kritisch und revidiert begründet.
**Bekanntheitstest:** erledigt am 28.10.2026 (claude.ai, Inkognito, Opus 5.5): kein abrufbares Vorwissen. Gesichert als PDF, Screenshot, Text, SHA-256.

**Stufe 1, Ergebnis (Lauf 25./26.11.2026, ohne Fehler; Zahlen aus `03_stage1/run_extracts/stage1_extract_20261126.txt` und `07_comparison/comparison_table.md`; Urteil des Users am 26.11.2026 in `07_comparison/comparison_table_stage1_verdicts.md`: alles *Reproduced*, Sterne der Interaktion nach Regel *Partially*, nach Ermessen des Users inhaltlich reproduziert):** Tabelle 3, Spalte 2: *Nonattain* −7.416 (SE 2.371, p .0018), Interaktion 6.480 (SE 2.488, p .0092, also `***` statt publiziert `**`), Summe −0.935 (p .229), N 251,051 / 2,388 Counties, R² 0.915. Fallzahlen: 56,977 / 2,718 → 52,580 / 2,557 → 50,368 / 2,551 (publiziert 56,972 → 52,571 → 50,358, Counties gleich); je in NAS 591 und 565, 292 Counties mit Wechsel, 332 Schocks (2004: 173) exakt wie publiziert. Mittelwert der AV für `treat==1 & post==0` 23.48014. Voller Stack vor `main_sample`: 258,359 Zeilen (davon `alt_control` 7,308). 3,204 SEAs treffen die Call-Report-Map (Paper 3,201).

**Stresstest, Ergebnis (26.11.2026; `06_stresstest/stresstest_results_stage1.csv`; Einstufung des Users am 26.11.2026: *holds*):** 211 von 2,096 Kontroll-Counties waren je in NAS (≥ 50) → Hauptvariante. Die betroffenen Kontrolleinheiten liegen zu 75 % auf High Oversight (übrige Kontrollen 41 %). Ohne sie: Interaktion 6.572 (SE 2.497, p .0085, 101 % des Stufe-1-Werts), *Nonattain* −7.401 (p .0019), Summe −0.830 (p .288), N 223,989 / 2,177 Counties (−10.8 %). Zahlenmäßig in der Zone *holds*.

**Run 1, Ergebnis (26.11.2026; gesendet 17:15, Antwort bis 17:19, Skript unverändert ausgeführt; `05_stage2/run1_results.txt`; Urteil des Users in `05_stage2/comparison_run1/comparison_table_run1_verdicts.md`, Referenz Stufe 1):** N 209,223 (−16.7 %, *Diverged*), 2,216 Counties (235 behandelt / 1,981 Kontrolle), 12 Kohorten ab 2004. *Nonattain* −8.046 (SE 3.062, p .0086; *Reproduced*, Sterne *Reproduced*). Interaktion 3.325 (SE 4.062, p .413; Koeffizient *Partially reproduced*, Inferenz *Diverged*). Summe −4.721 (p .085; *Diverged*, andere Seite von .10). R² 0.913. Eigene Wahl der KI laut ihrer Liste: fünf beobachtete saubere Vor-Jahre (Lücke 6), Kontrollen nie in NAS, Oversight winsorisiert und über die Vor-Jahre gemittelt, ein Median (0.021) über Kohorten-County-Einheiten (Lücken 1 und 4), Post × High aufgenommen (Lücke 5). Ursachen noch nicht zerlegt.

**Run 2, Ergebnis (26.11.2026; gesendet 18:13, Antwort bis 18:25, Skript unverändert ausgeführt; `05_stage2/run2_results.txt`; Urteil des Users in `05_stage2/comparison_run2/comparison_table_run2_verdicts.md`, Referenz Stufe 1):** N 234,508 (−6.6 %, *Diverged*), 2,489 Counties (235 behandelt / 2,254 Kontrolle), 12 Kohorten ab 2004, 249 Singletons entfernt. *Nonattain* −8.606 (SE 2.780, p .0020; Koeffizient *Partially reproduced*, −16.1 %; Sterne *Reproduced*). Interaktion 7.667 (SE 2.994, p .0105; Koeffizient *Partially reproduced*, +18.3 %; Sterne nach Regel *Partially*, nach Ermessen des Users inhaltlich reproduziert). Summe −0.939 (p .405; *Reproduced*, gleiche Seite von .10). R² 0.914. Änderungen der KI gegenüber Run 1: CHANGE 1 Zeitraum, CHANGE 2 Kontrollen = kein Wechsel nach NAS, CHANGE 3 Median statt Mittelwert der Vor-Periode (Fn. 13; Median jetzt 0, Anteil High 0.41), CHANGE 4 Sample auf klassifizierbare Einheiten. Unverändert: fünf beobachtete saubere Vor-Jahre (Lücke 6), daher weiter 235 statt 292 behandelte Counties.

**Diagnose, Ergebnis (26.11.2026; `05_stage2/diagnosis/diagnose_stage2.R`, Ergebnisse in `diagnosis_results.csv`; Analysewerkzeug von Claude Code, keine Korrektur der Stufe-2-Skripte):** 15 Varianten mit acht Schaltern (KI-Wahl vs. Code der Autoren). Gegenproben exakt: R1 = Run 1, R2 = Run 2, AU (alles wie die Autoren) = Stufe 1 (N 251,051, Interaktion 6.4805, SE 2.4875). Zerlegung: Run 1 verliert die Interaktion allein durch Mittelwert statt Median der Vor-Periode (R1+Median: 7.85, p .009; Lücke 1). Run 2s Restabweichung kommt fast ganz von der Schockdefinition (R2+Schock der Autoren: 292 behandelt, 13 Kohorten, Interaktion 6.51, *Nonattain* −7.45; Lücke 6); Kontrollen nur bei Beobachtung im Kohortenjahr erklären den Rest bei N und Kontrollen (Lücke 7). Ohne Wirkung: winsorisiert vs. roh, Basis der Schwelle, Sample über `e(sample)`, Zeitraum. Beide Hauptursachen sind vorab eingestufte Dokumentationslücken des Papers; in Run 2 hat die KI Lücke 1 über Fn. 13 selbst geschlossen, Lücke 6 blieb offen.

---

## 4. Verifikationsschwellen (präregistriert)

| Checkpoint | Reproduced | Partially reproduced | Diverged |
|---|---|---|---|
| Sample (N) | innerhalb ±1 % | 1–5 % daneben | >5 % daneben |
| Koeffizienten | gleiches Vorzeichen, innerhalb ±10 % | gleiches Vorzeichen, >10 % daneben | Vorzeichenwechsel |
| Inferenz | gleiches Signifikanzniveau | eine Stufe daneben | Interaktion bei 10 % insignifikant |

Signifikanzstufen: p < 0.01 / < 0.05 / < 0.10 / ≥ 0.10. Die Inferenzzeile gilt getrennt für *Nonattain* und *Nonattain × High Oversight*. Für die Summe (F-Test) wird nur geprüft, ob p auf derselben Seite von 0.10 liegt (publiziert: p = .180, also insignifikant).

---

## 5. Stresstest (präregistriert)

**Test:** Tabelle 3, Spalte 2 neu schätzen ohne Kontroll-Counties, die in irgendeinem Sample-Jahr in NAS waren.
**Begründung:** Laut `3_Sample.do` ist `never_treated` = kein *Wechsel* in NAS. Counties durchgehend in NAS (oder mit Austritt) landen in der Kontrollgruppe (bis zu 273 = 565 − 292). Sie stehen unter laufender CAA-Aufsicht, sind also keine sauberen Kontrollen, und verteilen sich womöglich ungleich auf den *High Oversight*-Split.
**Vorbedingung:** In Stufe 1 zuerst auszählen, wie viele Kontroll-Counties betroffen sind. **Zählregel (festgelegt 15.11.2026):** eindeutige Counties (nicht Kohorten-County-Einheiten) mit `never_treated==1` im Sample von Tabelle 3, Spalte 2 (`stacked_sample.dta`, `main_sample==1`), die in mindestens einem Panel-Jahr ab 1999 in NAS waren. „Je in NAS“ wird auf `county_year_panel.dta` gebildet (Maximum von `overall_nas` je County), weil das gestapelte Sample nur ±5 Jahre zeigt. **Weniger als 50** → stattdessen Ausschluss der Kohorte 2004 (52 % aller Schocks); sonst wird die Kohorte 2004 nur im Report diskutiert.
**Lesart (Proposal):** *holds*, wenn die Interaktion Vorzeichen und Größenordnung behält; *limited*, wenn sie deutlich schrumpft oder das Vorzeichen dreht. Steigt nur *Nonattain* bei stabiler Interaktion, betrifft das den Umweltaufsichts-Effekt, nicht den Befund zur Bankenaufsicht. Gilt für beide Varianten (Hauptvariante und Ersatztest Kohorte 2004), Vergleichsbasis ist jeweils das Stufe-1-Ergebnis.
**Operationalisierung (vom User am 15.11.2026 vor jeder Schätzung bestätigt, geloggt):** *holds* = Interaktion gleiches Vorzeichen, mindestens 50 % des Stufe-1-Werts und bei 10 % signifikant. *limited* = gleiches Vorzeichen, aber unter 50 % oder insignifikant. *overturned* = Vorzeichenwechsel.
**Präzisierungen (15.11.2026):** *overturned* ist gegenüber dem Proposal ein Unterfall von *limited*. Ist die Einstufung nur wegen Insignifikanz *limited*, werden SE, Konfidenzintervall und N-Verlust mitberichtet; die Einstufung ändert sich dadurch nicht. Das Signifikanzkriterium ist strenger als der Wortlaut des Proposals (Vorzeichen und Größenordnung).
**Split bleibt fix (15.11.2026):** `split_lendw_ea_pre` wird aus `stacked_sample.dta` unverändert übernommen und nach dem Ausschluss der Kontroll-Counties nicht neu berechnet.

---

## 6. Daten und Beschaffung

Die Pipeline arbeitet mit `cd "$path"` und den Unterordnern `0_Raw Data/`, `1_Input Files/`, `2_dta Files/` und `4_temp Files/`; `4_Tests.do` schreibt zusätzlich nach `3_Output Files/` (mit `Graphs/`), die Masterfile legt `_log/` an. Diese Ordner liegen alle unter `~/Documents/gg-data/stage1/`, also außerhalb des Projektordners; `$path` zeigt dorthin. Die Skripte selbst liegen in `03_stage1/` im Projektordner. So landen Roh- und abgeleitete Daten nie im Projektordner. Aggregierte Outputs wie `3_Output Files/TABLE_3.csv` kopiert der User nach `07_comparison/` (dafür Ausnahme in `.gitignore` nötig). Download-Datum je Quelle in `log/log.md` festhalten.

| Quelle | Erwartete Dateien (laut Code) | Zugang |
|---|---|---|
| EPA TRI 1998–2022 | `TRI/{Jahr}_us.csv` | öffentlich |
| EPA Nonattainment (Green Book) | `EPA NAS/phistory.xls` | öffentlich |
| EPA RSEI (Werte nur für Robustheit, Dateien aber für den Lauf von `1_Data_Import_Cleaning.R` nötig) | `Pollutant weights/chemical_data_rsei_v2312.csv`, `toxicity_data_rsei_v2312.xlsx` | öffentlich |
| FFIEC CRA 1996–2021 | `CRA/{Jahr}exp_discl.dat`, `CRA/Transmittal files/CRA{Jahr}.dat` | öffentlich |
| FDIC Summary of Deposits (für den Lauf von `1_Data_Import_Cleaning.R` nötig: Basis von `bank_year_panel.csv`; inhaltlich nur für `imp_score_lendw` und `pre_hight1_lendw`, nicht für `sev_ea_lendw`) | `SOD/`: nur die Jahres-CSV, mindestens 23 Dateien, sonst nichts im Ordner (Jahre im Code nicht festgelegt) | öffentlich |
| Call Reports | `Call Reports/RCON_1.csv`, `RCON_2.csv`, `RCFD_1.csv`, `RCFD_2.csv`, `RCFA.csv`, `RCOW.csv`, `RCOA.csv`, `RCFW.csv`, `ID Map/rcon_cert_rssdid.dta`, `WRDS_Export_OperationalVars.csv`. Für Stufe 1 nicht nötig: `riad_09112024.csv` (nur im deaktivierten Teil von `2_Data_Processing.do`, Z. 715) | WRDS Bank Regulatory (lizenziert) |
| Severe Enforcement Actions | `Bank Enforcement/SPGlobal_EnforcementActions_01-Mar-2024_v2.xlsx` und `terminated_SPGlobal_EnforcementActions_01-Mar-2024_v2.xlsx`, Blatt „IMPORT“; Spalten `Company`, `cert`, `rssdid`, `Enforcement`, `IssuedDate`, `Terminated` | S&P Capital IQ Pro (lizenziert) |
| BLS, BEA, Census | `County Controls/Employment/*.xlsx`, `GDP/SAGDP2N__ALL_AREAS_1997_2022.csv`, `GDP/SAGDP2S__ALL_AREAS_1963_1997.csv`, `Demographics/County_econ_profile_1969_2021.csv` | öffentlich |

**Rohdaten-Checkliste (15.11.2026):** Die vollständige Liste aus dem aktiven Code steht in `03_stage1/raw_files_checklist.md` (95 Dateien mit festem Namen, dazu zwei Ordner ohne feste Dateinamen: aus `County Controls/Employment/` liest der Code jede `.xlsx`, aus `SOD/` jeden Eintrag); `03_stage1/check_raw_files.sh` prüft nur Existenz und Anzahl. Aus dem Code nicht erkennbar und vor dem Lauf zu klären: die SOD-Jahre der Autoren, der Zusammenbau der CRA-Dateien 2016–2021 zu je einer `{Jahr}exp_discl.dat`, der Jahresbereich der Employment-Dateien. Die BEA-Dateinamen sind Jahrgänge und fest verdrahtet; ein späterer Jahrgang muss umbenannt werden und verschiebt die Winsorizing-Grenzen leicht (als Datenjahrgang loggen). Das R-Skript schreibt vier Zwischen-CSV nach `0_Raw Data/County Controls/`.

**Capital IQ Pro (erledigt 25.11.2026):** Zwei Exporte der Seite „Enforcement Actions“, einer mit beendeten Aktionen (`A_terminated.xlsx`), einer mit „exclude terminations“ (`B_active.xlsx`), Ausstellungsdatum 1999–2022. Sie enthalten keine Bank-ID. Die RSSD-ID kommt aus einem Screener-Export: Kriterium Federal Reserve ID (Keyfield 275898), 49,856 Institute, Schlüssel MI KEY = `KeyInstn` (98.2 % Namensübereinstimmung). `prepare_capiq.R build --asof 2024-03-01` baut die zwei Dateien der Autoren; Terminierungen nach dem 01.03.2024 gelten als laufend (Entscheidung des Users). Ergebnis: 4,677 SEAs, davon 88.8 % beendet. 754 Institute ohne ID (800 SEAs), fast nur Holdings (Entscheidung des Users: trotzdem bauen). Gegenprobe: 3,203 SEAs treffen die Call-Report-Map (im Lauf 3,204), im Paper sind es 3,201. Die Zwischenzahlen 4,651 und 12/54 sind deshalb nicht vergleichbar. Die manuellen ID-Korrekturen im Code greifen nur bei identischen Firmennamen.

**Datenjahrgänge (25./26.11.2026):**
- **WRDS:** Die ID-Map beginnt 2001; SEAs aus 1999–2000 finden keinen Call Report. Die Übereinstimmung bei 3,201 spricht dafür, dass es bei den Autoren genauso war.
- **BLS LAUS:** Archivfassungen (Internet Archive), weil die aktuellen Dateien Connecticut nach Planungsregionen ausweisen und ein anderes Layout haben. Jahrgangsbruch: 1990–2009 Stand 19.03.2021, 2010–2022 Stand 19.04.2024.
- **CRA:** Fassung „Zip Original“. Die Transmittal-Dateien 1997, 1999, 2002 und 2003 sind von Latin-1 nach UTF-8 umkodiert, sonst liest R sie nur zum Teil.
- **TRI:** Die EPA hat die Spalten 18–20 eingefügt; die Kopfzeile ist umnummeriert, die Datenzeilen sind unverändert. Das Rohpanel hat 5 County-Jahre mehr als publiziert (56,977 statt 56,972).
- **SOD:** FDIC-API 1994–2022 statt Bulk-CSV.

**Nicht für das Focal Target nötig, aber in `2_Data_Processing.do` enthalten:** Distanz-Berechnung (Shapefiles, `geoinpoly`, `geodist`), Regulator-Leniency (Agarwal et al.), Office Distance (OCC-Daten von Gopalan et al., proprietär), Top Lending (BHC-Daten), Underreserved, außerdem Banks per capita, County-GDP, County size, SBEs und Abnormal Emissions. Die Do-File läuft ohne diese Dateien nicht komplett durch. **Umgesetzt (15.11.2026):** Die Kopie unter `03_stage1/` endet per markiertem `exit` (`STAGE1-OFF`) nach Original Z. 591, direkt nach dem Speichern von `EA_county_lendw.dta`; der Rest steht unverändert dahinter und läuft nie. Improvements und Tier 1 liegen davor und bleiben aktiv. Der User führt aus. Jedes Überspringen wird als Intervention geloggt.

**Abhängigkeiten, per Code-Lektüre geprüft am 15.11.2026 (im Lauf zu bestätigen; Details in `03_stage1/stage1_runbook.md`):** (a) `4_Tests.do` läuft nach Tabelle 3 nicht durch: die Abbildungen 1 bis 3 brauchen `eventdd`, die Tabellen 4 und 7 `egenmore` (Z. 411, 914), die Tabellen 5 und 6 laden Dateien aus den deaktivierten Abschnitten. Die Kopie endet deshalb per markiertem `exit` nach Original Z. 358 (nach Tabelle 3 und ihrem Block „Economic Significance“). (b) `3_Sample.do` bleibt unverändert. Sie verlangt in `EA_county_lendw.dta` auch `imp_score_lendw` und `pre_hight1_lendw` (Improvements, Tier 1), außerdem `SBL Data/sbl_in_counties.dta` sowie `caa_releases_rsei` und `caa_releases_molweight` im TRI-Output; all das entsteht im aktiven Code. (c) `1_Data_Import_Cleaning.R` bleibt unverändert und läuft komplett; es arbeitet im Verzeichnis des Aufrufers, also in `$path`. Es schreibt `bank_year_panel.csv` (Z. 2015) als Left Join auf dem SOD-Panel, deshalb ist SOD für den Lauf nötig. (d) In der Kopie von `_Masterfile.do` sind geändert: `$path`, ein neues `$scripts` für `03_stage1/` mit Aufruf aller Skripte darüber, Rscript mit absolutem Pfad, die Aufrufe der Skripte 5 und 6 auskommentiert. Zusätzlich stoppt die Kopie, wenn das R-Skript scheitert (`STAGE1-ADD`, nicht im Original). Sie schreibt ein datiertes Log nach `_log/`. (e) Das Log enthält Einzelzeilen: `list Company` (`2_Data_Processing.do` Z. 240, 249, 295, 326) gibt Firmennamen aus Capital IQ Pro aus, also lizenzierten Inhalt; `list id_new` (`3_Sample.do` Z. 311) gibt nur laufende Nummern von Kohorten-County-Einheiten aus. Das Log bleibt in `gg-data/stage1/_log/`; an Claude gehen nur Aggregate und Fehlermeldungen (Abschnitt 2).

**Software:** Stata 17+ (WU-Lizenz; installiert ist StataNow 19.5, lizenziert als SE) mit `reghdfe`, `ftools`, `winsor2`, `unique`, `estout` (für `eststo`/`esttab` in den Tabellen 2 und 3), `egenmore` (für `egen … xtile()` in `2_Data_Processing.do` Z. 395–481, also schon für `EA_county_lendw.dta`) und `ebalance` (nötig, um Tabelle 3 zu erreichen: `3_Sample.do` kapselt den Aufruf in `capture`, ohne das Paket bricht `4_Tests.do` bei Tabelle 2, Spalte 3 ab). `eventdd` nur, falls die Abbildungen mitlaufen sollen; `carryforward` ruft der aktive Code nicht auf. R (installiert: 4.6.2) mit `pacman`, den Paketen aus `p_load` und dem GitHub-Paket `ramhiser/noncensus` (ZIP-County-Crosswalk; Version loggen). **Achtung, Selbstinstallation beim Lauf:** Der unveränderte Installationsblock der Masterfile (Z. 57–85) holt jedes fehlende Paket per `ssc install`, auch vier, die der aktive Code nicht braucht (`carryforward`, `geoinpoly`, `geodist`, `shp2dta`), aber weder `egenmore` noch `eventdd`. Das R-Skript versucht dasselbe (Z. 15–26). Deshalb alle nötigen Pakete vor dem Lauf von Hand installieren und die Versionen loggen. **Erledigt (15.11.2026, 22:06):** Auf Anweisung des Users hat Claude Code die fehlenden Stata-Pakete (`winsor2`, `estout`, `ebalance`, `egenmore`) und R-Pakete (inkl. `noncensus` 0.1.1) installiert; Versionen in `log/log.md`. Die vier unnötigen SSC-Pakete holt die Masterfile beim ersten Lauf weiterhin selbst. Claude Code installiert nichts ohne Freigabe des Users. Stufe 2 in R mit `fixest`.

---

## 7. Befunde aus dem Code-Review (Paper vs. Code)

Nach Lesen des Codes, noch nicht durch Ausführen bestätigt. In Stufe 1 verifizieren. Im Fehlerprotokoll getrennt führen: *Dokumentationslücken des Papers* vs. *KI-Fehler*.

1. **Kontrollgruppe:** `never_treated` = kein NAS-Wechsel; durchgehend in NAS befindliche Counties sind Kontrollen (Basis des Stresstests).
2. **Nicht beendete SEAs** zählen nur im Ausstellungsjahr (Fn. 5 dokumentiert, inhaltlich fragwürdig).
3. **Winsorizing** erfolgt auf dem *ungestapelten* County-Jahr-Panel.
4. **Schock-Definition** vergleicht mit der vorherigen *Beobachtung*, nicht dem Vorjahr; Panellücken können Schocks falsch datieren.
5. **`no_miss`** in `3_Sample.do`: bei `contr_percapita_income` fehlt `!=.` → fehlende Werte bleiben drin (für die Schätzung irrelevant, Tabelle-1-Zahlen evtl. betroffen).
6. **Stacking** zunächst inkl. not-yet-treated; `main_sample` wird danach gebildet. **Geklärt (15.11.2026):** Tabelle 3 nutzt `stacked_sample.dta` mit `main_sample==1`, also nur behandelte und never-treated Counties.
7. **High Oversight:** Median der Pre-Period-Exposition ist 0 (Fn. 13). **Präzisiert (15.11.2026):** Je Kohorten-County-Einheit wird der Median der Vor-Ereignis-Jahre im Fenster gebildet und strikt mit dem Median über alle Zeilen des vollen Stacks (inkl. not-yet-treated) verglichen. Bei Schwelle 0 heißt *High Oversight* also positive Exposition in mindestens etwa der Hälfte der Vor-Jahre, nicht „irgendeine SEA-Exposition“.
8. **Undokumentierte Filter:** nur Schadstoffe in allen 25 Jahren, zusätzlich Ausschluss bei Jahresveränderung < −80 % oder > +500 %; CRA-Gewichte nur aus Bank-County-Jahren mit mind. einem Kredit > 100k $.
9. **SEA-Exporte „v2“ mit Blatt „IMPORT“** deuten auf manuelle Bearbeitung vor dem Einlesen, entgegen der Aussage im Datasheet.
10. **Inferenz-Diskussionspunkt:** Die Autoren deuten p = .180 der Summe als „Effekt verschwindet“; nicht signifikant ≠ null.
11. Die Autoren haben laut Paper ChatGPT für Code und die SEA-Klassifikation genutzt.
12. **Sample per Schätzung definiert:** `3_Sample.do` schätzt die Spalte-2-Spezifikation auf dem vollen Stack und behält `e(sample)`. Dabei fallen Zeilen mit fehlenden Kontrollen, Einheiten ohne Split-Wert und `reghdfe`-Singletons weg.
13. **Undokumentierter Filter:** Kohorten-County-Einheiten ohne Beobachtung vor dem Ereignisjahr haben keinen Split-Wert und fallen heraus.
14. **Mehrfach behandelt:** Behandelt ist jede County mit Schock im Kohortenjahr, nicht nur beim ersten Schock; Einheiten mit Schock im Vor-Fenster werden entfernt. Schocks gibt es frühestens 2000 (erste Beobachtung ist nie ein Schock).
15. **Verschiedene Basen:** 565 (je in NAS) stammt aus dem ungestapelten Panel, 292 (Counties mit Schock-Zeile) aus dem gestapelten Hauptsample. Kontroll-Counties im Tabelle-3-Sample: höchstens 2,097 (2,389 − 292); in Stufe 1 direkt auszählen. Zusätzlicher Checkpoint: Mittelwert der AV für `treat==1 & post==0` = 23.53634.
16. **Uneinheitliche Lags:** Pro-Kopf-Größen und Lead nutzen Kalender-Lags (`l.`, `f.`), die Schock-Definition die vorherige Beobachtung.
17. **Weiterer Filter im Code (15.11.2026):** Die CRA-Kreditdaten, aus denen die Gewichte entstehen, behalten nur Zeilen mit vollständigen Kontrollen (Labor Force, Unemployment, GDP Growth, Population, Per Capita Income; `1_Data_Import_Cleaning.R` Z. 1313–1315). Ob das Paper ihn nennt, ist noch nicht geprüft.
18. **Paket, R-Fehler bleibt unbemerkt (15.11.2026):** Die Masterfile der Autoren prüft den Rückgabewert des R-Skripts nicht (Z. 97–99). Scheitert R, läuft Stata weiter und nutzt bei einem Wiederholungslauf alte Zwischendateien. Die Kopie in `03_stage1/` stoppt in diesem Fall.
19. **Paket, stiller Fehler bei `ebalance` (15.11.2026; im Lauf bestätigt 29.11.2026, siehe `03_stage1/authors_log_comparison.md`):** `3_Sample.do` Z. 334–338 kapselt `ebalance` in `capture`. Fehlt das Paket oder scheitert der Aufruf, bleibt das Gewicht `ebw` ohne Meldung fehlend. Spalte 2 von Tabelle 3 ist ungewichtet und davon nicht betroffen.
20. **Paket, Rohdaten nicht vollständig spezifiziert (15.11.2026):** Aus dem Code nicht erkennbar sind die SOD-Jahre (`1_Data_Import_Cleaning.R` Z. 1404 behandelt die 23. Datei in alphabetischer Reihenfolge gesondert), der Zusammenbau der CRA-Dateien 2016–2021 und der Jahresbereich der Employment-Dateien. `Call Reports/riad_09112024.csv` wird nur im deaktivierten Teil gelesen.
21. **Paket, CRA-Verknüpfung ohne Agency-Code (26.11.2026):** `1_Data_Import_Cleaning.R` Z. 1240 verknüpft Kredit- und Transmittal-Daten nur über Jahr und Respondent-ID (Warnung many-to-many). Z. 1246–1257 entfernen danach jede Bank-County-Jahr-Kombination mit mehr als einer Zeile vollständig; betroffene Kreditgeber fehlen in den Gewichten. Größe nicht gezählt.
22. **Paket, Duplikate im Code nicht entfernt (25.11.2026):** `1_Data_Import_Cleaning.R` Z. 2002 markiert doppelte Zertifikat-Jahre, entfernt sie aber nicht. In den WRDS-Daten 2022/23 betrifft das 1,420 Fälle; sie fallen durch den Filter auf vollständige Kontrollen heraus.
23. **Inferenz-Schwelle (26.11.2026):** Die Interaktion springt von `**` (publiziert, p ≈ .012) auf `***` (Stufe 1, p .0092), obwohl Koeffizient und SE nur um 4.0 % bzw. 0.5 % abweichen. Die präregistrierte Inferenzzeile reagiert hier auf eine p-Differenz von etwa 0.003; Diskussionspunkt für den Report. **Urteil des Users (26.11.2026, als Abweichung geloggt):** Regel ergibt *Partially reproduced*; der User wertet es inhaltlich als reproduziert. Beide Einstufungen werden berichtet, die Schwelle bleibt unverändert.

---

## 8. Vorgeschlagene Ordnerstruktur

```
gg-replication/
├── CLAUDE.md
├── .gitignore              # .dta/.xlsx/.csv ausschließen
├── 00_admin/               # Proposal-PDF, Foliensatz, Assignment
├── 01_paper/               # Paper, Online Appendix, Datasheet
├── 02_package/             # Replication Package der Autoren (unverändert)
├── 03_stage1/              # Skripte: lauffähige Kopie der Autoren-Pipeline + Anpassungen (keine Daten)
├── 04_runs/                # Knowledge Test, Run 1, Run 2: PDF, Text, Hash, Prompts
├── 05_stage2/              # KI-Code aus den Runs (unverändert) + Ausführungs-Outputs
├── 06_stresstest/
├── 07_comparison/          # Vergleichstabellen Original vs. Stufe 1 vs. Stufe 2
├── 08_report/              # Quarto-Report + Integrity Appendix
├── 09_slides/
└── log/log.md              # Interventionen, Downloads, Abweichungen

~/Documents/gg-data/        # AUSSERHALB des Projekts, NIE verbinden oder lesen (lizenziert)
└── stage1/                 # $path der Pipeline: 0_Raw Data, 1_Input Files, 2_dta Files, 3_Output Files, 4_temp Files, _log
```

---

## 9. Zeitplan bis 01.12.2026

Ursprünglich liefen zwei Stränge parallel. **Abweichung vom 15.11.2026 (geloggt):** Run 1 läuft erst nach Stufe 1, damit das Schema aus dem echten `county_year_panel.dta` (describe-Output des Users) stammt. Spezifikationsblatt und Prompts werden weiterhin vorab geschrieben und eingefroren. Neue Termine für Run 1 und Run 2 legt der User fest; bis dahin gelten die Daten unten für die Runs als frühestmöglich.

| Bis | Strang Daten / Stufe 1 | Strang KI-Runs |
|---|---|---|
| 17.11. | Ordner, Downloads starten (öffentliche Quellen, WRDS, Capital IQ Pro), `4_Tests.do` + Log der Autoren sichten | Spezifikationsblatt + Prompts schreiben und einfrieren |
| 19.11. | Stufe 1 lauffähig | Run 1 frühestens jetzt (nach Stufe 1, Termin offen) |
| 22.11. | Stufe 1 abgeglichen, Vorbedingung Stresstest ausgezählt | Run 2 durchführen und einfrieren (hängt an Run 1, Termin offen) |
| 25.11. | Stufe 2 ausgeführt, Vergleichstabelle, Stresstest | – |
| 28.11. | Diagnose der Abweichungen, Report-Entwurf | – |
| 30.11. | Report final, Integrity Appendix, Folien, Probedurchlauf | – |

**Fallback:** Verzögert sich der Zugang zu Capital IQ Pro oder WRDS über den 19.11. hinaus, wird Stufe 1 auf das reduziert, was mit den verfügbaren Daten läuft. Die fehlenden Teile werden im Report als Zugangsbeschränkung dokumentiert. Stufe 2 läuft dann gegen die publizierten Werte statt gegen Stufe 1; das wird als Einschränkung der Fehlerzuordnung offengelegt.

---

## 10. Arbeitsregeln des Users

- Vor Lieferung eines fertigen Ergebnisses prüft ein separater Agent ohne Vorwissen das Ergebnis gegen die Anforderungen und diese Regeln; geliefert wird erst, wenn alles erfüllt ist.
- Bei größeren Arbeitspaketen zuerst ein Blindspot-Pass: den User per AskUserQuestion interviewen, eine Frage nach der anderen, jeweils mit eigener Hypothese.
- Korrekturen des Users als dauerhafte Regel in dieser Datei festhalten.
- **Nächste Schritte immer direkt ausführbar auflisten (Korrektur vom 15.11.2026):** Am Ende jeder Antwort stehen die nächsten Schritte des Users als nummerierte Liste mit dem exakten Befehl je Schritt (eigener Codeblock, absolute Pfade, Angabe ob Terminal oder Stata), nicht nur als Beschreibung oder Verweis auf ein Dokument.
- Große Recherchejobs auf Subagenten verteilen: Fleißarbeit auf Haiku, Texte auf Sonnet, Zusammenführen auf Opus. Planung, Grundsatzentscheidungen und Endfassungen auf dem stärksten verfügbaren Modell.
- **Ausnahme:** Das Untersuchungsobjekt (Run 1, Run 2) bleibt fix Opus 5.5 in claude.ai.
- Bevorzugt peer-reviewte Literatur; Evidenz, Annahmen, Designentscheidungen und offene Fragen klar trennen.

---

## 11. Offene Punkte

- [x] Operationalisierung der Stresstest-Lesart (Abschnitt 5) bestätigt am 15.11.2026, inkl. Zählregel und fixem Split
- [x] `4_Tests.do` gesichtet am 15.11.2026 (`03_stage1/review_4_Tests_3_Sample.md`)
- [x] Comprehensive Log File der Autoren beschaffen und sichten (29.11.2026 in `02_package/`; Abgleich in `03_stage1/authors_log_comparison.md`: Schocks, behandelte Zeilen und 7,308 `alt_control` exakt, +43 aus +10 County-Jahren 2019–2021; `ebalance` in Stufe 1 still gescheitert, 11,221 statt 238,459 Gewichte)
- [x] Neue Termine für Run 1 und Run 2 festlegen (Run 1 nach Stufe 1; beide am 26.11.2026 durchgeführt)
- [x] Festlegen, woher das Schema für Run 1 kommt, falls der Fallback greift und `county_year_panel.dta` nicht entsteht (entfällt: Stufe 1 lief, Fallback griff nicht)
- [ ] Online Appendix nach `01_paper/` und Assignment-Text nach `00_admin/` legen
- [x] SHA-256 des Bekanntheitstests in `04_runs/` verifizieren (User, 29.11.2026: stimmt mit dem Wert vom 28.10. überein)
- [x] Capital-IQ-Pro-Export gezogen und geprüft (25.11.2026)
- [x] Rohdaten vollständig, `check_raw_files.sh` meldet 0 fehlende Dateien (25.11.2026)
- [x] R-Vorlauf mit Exit-Code 0 (26.11.2026)
- [x] Stufe 1 gelaufen, Fallzahlen gegen Abschnitt 3 abgeglichen (26.11.2026)
- [x] Vorbedingung Stresstest ausgezählt (211 ≥ 50) und Hauptvariante geschätzt (26.11.2026)
- [x] Urteil je Zeile eingetragen (26.11.2026, `comparison_table_stage1_verdicts.md`)
- [x] Einstufung des Stresstests: *holds* (User, 26.11.2026)
- [x] Schema von `county_year_panel.dta` (describe) für Run 1 bereitstellen (User; in Run 1 verwendet)
- [x] Spezifikationsblatt und Prompt für Run 1 eingefroren (26.11.2026, `04_runs/run1_FROZEN.sha256`; Einzelnachricht `run1_message_FROZEN.md`; Extended Thinking an)
- [x] Run 1 durchgeführt, eingefroren, ausgeführt und beurteilt (26.11.2026)
- [x] Entscheidung: Run 2 vor der Diagnose (User, 26.11.2026)
- [x] Run-2-Prompt zweimal unabhängig geprüft und eingefroren (26.11.2026, `04_runs/run2_FROZEN.sha256`)
- [x] Run 2 durchgeführt, ausgeführt und beurteilt (26.11.2026)
- [x] Diagnose: Abweichungen von Run 1 und Run 2 gegenüber Stufe 1 zerlegt (26.11.2026; Gegenproben exakt)
- [x] Report-Entwurf, Integrity Appendix und Folien (29.11.2026; `08_report/report.qmd`, `08_report/integrity_appendix.qmd`, `09_slides/GG_replication_defence.pptx`, je unabhängig geprüft; Probelauf macht der User selbst)
- [ ] Integrity Appendix laufend führen (inkl. Support-Nutzung von Claude in claude.ai und Claude Code)
