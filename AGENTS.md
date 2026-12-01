# AGENTS.md – Replikation Gallemore & Giese (2026)

Projektkontext für Codex und das Codex-Projekt „GG Replication – Doctoral Seminar“. Stand: 15.11.2026 (Setup-Interview, Sichtung von `4_Tests.do` und Abhängigkeitsprüfung zu Stufe 1 eingearbeitet; Details in `log/log.md`, `03_stage1/review_4_Tests_3_Sample.md` und `03_stage1/stage1_runbook.md`). Diese Datei fasst alle Entscheidungen aus der Planungsphase (claude.ai) zusammen. Bei Widerspruch zwischen dieser Datei und einer neuen Anweisung des Users gilt die Anweisung des Users; die Datei wird dann aktualisiert.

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

1. **Codex ist Werkzeug, nicht Untersuchungsobjekt.** Run 1 und Run 2 laufen ausschließlich in claude.ai: Inkognito-Chat, Websuche aus, keine Dateien außer den vorgesehenen, Modell Codex Opus 5.5. Niemals Runs in Codex durchführen. Eine Abweichung davon wäre eine Protokollabweichung.
2. **Lizenzierte Daten nicht lesen.** Alle Rohdaten und alle von der Pipeline erzeugten Datensätze liegen **außerhalb des Projektordners** unter `~/Documents/gg-data/` (siehe Abschnitt 6 und 8), auch abgeleitete Mikrodaten wie `EA_county_lendw.dta`, `county_year_panel.dta` und `stacked_sample.dta`. Dieser Ordner wird weder in Codex noch im Codex-Projekt verbunden oder geöffnet; so ist die Trennung technisch gesichert, nicht nur per Regel. Codex öffnet, gibt aus und fasst nichts aus `gg-data/` zusammen. Erlaubt: Variablennamen, Schemata und aggregierte Kennzahlen, die der User selbst bereitstellt. Bei Unklarheit nachfragen statt lesen.
3. **Ausführen und Verifizieren macht der User.** Codex darf Code schreiben und anpassen, führt aber nichts aus, was auf `gg-data/` zugreift. Hilfsskripte (z. B. für die Vergleichstabelle) arbeiten nur mit aggregierten Regressionsoutputs (Koeffizienten, SE, N, p-Werte), die der User in `07_comparison/` ablegt. Das Urteil „Reproduced / Partially / Diverged“ trifft der User. Jede Unterstützung durch Codex wird als Support-Nutzung im Log vermerkt.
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

**Stufe 2 – KI-Reimplementation (Originaldaten + neuer Code):** Der Stufe-2-Code stammt ausschließlich aus Run 1 bzw. Run 2 in claude.ai, nie aus Codex. Codex darf ihn nicht korrigieren; nötige Eingriffe macht der User und loggt sie als Intervention. Der User liefert das Schema. Die KI bekommt das Schema von `county_year_panel.dta` (geschrieben von `3_Sample.do` vor dem Stacking) und schreibt R-Code (`fixest`) für Schock-Definition, Kohorten-Stacking, Kontrollgruppe, Fenster, *High Oversight*-Split, Winsorizing, Schätzung und F-Test. Der User führt den Code lokal aus. Abweichungen von Stufe 2 gegenüber Stufe 1 (gleiche Daten) = KI-Fehler.

**Run 1 (blind):** neutrale Forschungsfrage („Does exposure to bank regulatory oversight moderate the effect of nonattainment designation on county-level industrial emissions?“), Variablendefinitionen (Appendix B), Design in Worten, Panel-Schema. Nicht enthalten: Titel, Hypothesenrichtung, Ergebnisse, Tabellen, Abbildungen, Interpretation der Autoren.
**Run 2:** volles Paper + eingefrorener Run-1-Code; KI prüft kritisch und revidiert begründet.
**Bekanntheitstest:** erledigt am 28.10.2026 (claude.ai, Inkognito, Opus 5.5): kein abrufbares Vorwissen. Gesichert als PDF, Screenshot, Text, SHA-256.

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

**Capital IQ Pro:** Eigener Export hat einen späteren Stichtag als der der Autoren (01.03.2024) → Datenjahrgangs-Effekt, dokumentieren. Prüfen: ~4,651 SEAs 1999–2022 mit Bank-ID; fehlende RSSD-IDs nach Einlesen ≈ 12 (laufend) bzw. 54 (beendet). Die manuellen ID-Korrekturen im Code greifen nur bei identischen Firmennamen.

**Nicht für das Focal Target nötig, aber in `2_Data_Processing.do` enthalten:** Distanz-Berechnung (Shapefiles, `geoinpoly`, `geodist`), Regulator-Leniency (Agarwal et al.), Office Distance (OCC-Daten von Gopalan et al., proprietär), Top Lending (BHC-Daten), Underreserved, außerdem Banks per capita, County-GDP, County size, SBEs und Abnormal Emissions. Die Do-File läuft ohne diese Dateien nicht komplett durch. **Umgesetzt (15.11.2026):** Die Kopie unter `03_stage1/` endet per markiertem `exit` (`STAGE1-OFF`) nach Original Z. 591, direkt nach dem Speichern von `EA_county_lendw.dta`; der Rest steht unverändert dahinter und läuft nie. Improvements und Tier 1 liegen davor und bleiben aktiv. Der User führt aus. Jedes Überspringen wird als Intervention geloggt.

**Abhängigkeiten, per Code-Lektüre geprüft am 15.11.2026 (im Lauf zu bestätigen; Details in `03_stage1/stage1_runbook.md`):** (a) `4_Tests.do` läuft nach Tabelle 3 nicht durch: die Abbildungen 1 bis 3 brauchen `eventdd`, die Tabellen 4 und 7 `egenmore` (Z. 411, 914), die Tabellen 5 und 6 laden Dateien aus den deaktivierten Abschnitten. Die Kopie endet deshalb per markiertem `exit` nach Original Z. 358 (nach Tabelle 3 und ihrem Block „Economic Significance“). (b) `3_Sample.do` bleibt unverändert. Sie verlangt in `EA_county_lendw.dta` auch `imp_score_lendw` und `pre_hight1_lendw` (Improvements, Tier 1), außerdem `SBL Data/sbl_in_counties.dta` sowie `caa_releases_rsei` und `caa_releases_molweight` im TRI-Output; all das entsteht im aktiven Code. (c) `1_Data_Import_Cleaning.R` bleibt unverändert und läuft komplett; es arbeitet im Verzeichnis des Aufrufers, also in `$path`. Es schreibt `bank_year_panel.csv` (Z. 2015) als Left Join auf dem SOD-Panel, deshalb ist SOD für den Lauf nötig. (d) In der Kopie von `_Masterfile.do` sind geändert: `$path`, ein neues `$scripts` für `03_stage1/` mit Aufruf aller Skripte darüber, Rscript mit absolutem Pfad, die Aufrufe der Skripte 5 und 6 auskommentiert. Zusätzlich stoppt die Kopie, wenn das R-Skript scheitert (`STAGE1-ADD`, nicht im Original). Sie schreibt ein datiertes Log nach `_log/`. (e) Das Log enthält Einzelzeilen: `list Company` (`2_Data_Processing.do` Z. 240, 249, 295, 326) gibt Firmennamen aus Capital IQ Pro aus, also lizenzierten Inhalt; `list id_new` (`3_Sample.do` Z. 311) gibt nur laufende Nummern von Kohorten-County-Einheiten aus. Das Log bleibt in `gg-data/stage1/_log/`; an Codex gehen nur Aggregate und Fehlermeldungen (Abschnitt 2).

**Software:** Stata 17+ (WU-Lizenz; installiert ist StataNow 19.5, lizenziert als SE) mit `reghdfe`, `ftools`, `winsor2`, `unique`, `estout` (für `eststo`/`esttab` in den Tabellen 2 und 3), `egenmore` (für `egen … xtile()` in `2_Data_Processing.do` Z. 395–481, also schon für `EA_county_lendw.dta`) und `ebalance` (nötig, um Tabelle 3 zu erreichen: `3_Sample.do` kapselt den Aufruf in `capture`, ohne das Paket bricht `4_Tests.do` bei Tabelle 2, Spalte 3 ab). `eventdd` nur, falls die Abbildungen mitlaufen sollen; `carryforward` ruft der aktive Code nicht auf. R (installiert: 4.6.2) mit `pacman`, den Paketen aus `p_load` und dem GitHub-Paket `ramhiser/noncensus` (ZIP-County-Crosswalk; Version loggen). **Achtung, Selbstinstallation beim Lauf:** Der unveränderte Installationsblock der Masterfile (Z. 57–85) holt jedes fehlende Paket per `ssc install`, auch vier, die der aktive Code nicht braucht (`carryforward`, `geoinpoly`, `geodist`, `shp2dta`), aber weder `egenmore` noch `eventdd`. Das R-Skript versucht dasselbe (Z. 15–26). Deshalb alle nötigen Pakete vor dem Lauf von Hand installieren und die Versionen loggen. **Erledigt (15.11.2026, 22:06):** Auf Anweisung des Users hat Codex die fehlenden Stata-Pakete (`winsor2`, `estout`, `ebalance`, `egenmore`) und R-Pakete (inkl. `noncensus` 0.1.1) installiert; Versionen in `log/log.md`. Die vier unnötigen SSC-Pakete holt die Masterfile beim ersten Lauf weiterhin selbst. Codex installiert nichts ohne Freigabe des Users. Stufe 2 in R mit `fixest`.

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
19. **Paket, stiller Fehler bei `ebalance` (15.11.2026):** `3_Sample.do` Z. 334–338 kapselt `ebalance` in `capture`. Fehlt das Paket oder scheitert der Aufruf, bleibt das Gewicht `ebw` ohne Meldung fehlend. Spalte 2 von Tabelle 3 ist ungewichtet und davon nicht betroffen.
20. **Paket, Rohdaten nicht vollständig spezifiziert (15.11.2026):** Aus dem Code nicht erkennbar sind die SOD-Jahre (`1_Data_Import_Cleaning.R` Z. 1404 behandelt die 23. Datei in alphabetischer Reihenfolge gesondert), der Zusammenbau der CRA-Dateien 2016–2021 und der Jahresbereich der Employment-Dateien. `Call Reports/riad_09112024.csv` wird nur im deaktivierten Teil gelesen.

---

## 8. Vorgeschlagene Ordnerstruktur

```
gg-replication/
├── AGENTS.md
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
- [ ] Comprehensive Log File der Autoren beschaffen und sichten (fehlt im Projektordner; Zwischen-N des vollen Stacks, `main_sample × alt_control`)
- [ ] Neue Termine für Run 1 und Run 2 festlegen (Run 1 nach Stufe 1)
- [ ] Festlegen, woher das Schema für Run 1 kommt, falls der Fallback greift und `county_year_panel.dta` nicht entsteht
- [ ] Online Appendix nach `01_paper/` und Assignment-Text nach `00_admin/` legen
- [ ] SHA-256 des Bekanntheitstests in `04_runs/` verifizieren (User)
- [ ] Capital-IQ-Pro-Export ziehen und gegen die Erwartungen in Abschnitt 6 prüfen
- [ ] Stufe 1 lauffähig machen; Fallzahlen gegen Abschnitt 3 abgleichen
- [ ] Vorbedingung Stresstest auszählen (Kontroll-Counties je in NAS)
- [ ] Spezifikationsblatt und Prompts für Run 1 schreiben und einfrieren
- [ ] Integrity Appendix laufend führen (inkl. Support-Nutzung von Codex in claude.ai und Codex)
