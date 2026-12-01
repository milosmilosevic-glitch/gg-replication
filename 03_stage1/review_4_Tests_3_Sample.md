# Sichtung `4_Tests.do`, `_Masterfile.do`, `3_Sample.do` (Stand 15.11.2026)

Nur Code gelesen, nichts ausgeführt, keine Daten geöffnet. Alle Aussagen sind Code-Lektüre und in Stufe 1 zu bestätigen. Zeilennummern beziehen sich auf die unveränderten Dateien in `02_package/`.

## A. Exaktes Sample für Tabelle 3, Spalte 2

1. **Datei und Filter:** `4_Tests.do` Z. 292–294 lädt `2_dta Files/stacked_sample.dta` und behält `main_sample==1`. Spalte 2 ist `m2` (Z. 315): `reghdfe f_caarel2population $triple_did $controls, absorb(county_fips#group_id group_id#year) vce(cluster county_fips#group_id)`.
2. **`main_sample`** (`3_Sample.do` Z. 376): `treat==1 | never_treated==1`. Not-yet-treated Kontrollen (`alt_control`) sind ausgeschlossen. Damit ist Code-Review-Befund 6 geklärt: Tabelle 3 nutzt nur behandelte und never-treated Counties.
3. **Sample wird durch eine Schätzung definiert:** `3_Sample.do` Z. 373–374 schätzt die Spalte-2-Spezifikation auf dem vollen Stack (inkl. not-yet-treated) und macht `keep if e(sample)`. Dadurch fallen vor dem Speichern weg: Zeilen mit fehlenden Kontrollen (auch fehlendes Pro-Kopf-Einkommen, vgl. Befund 5), Zeilen mit fehlendem `split_lendw_ea_pre` und die von `reghdfe` entfernten Singletons. Spalte 1 (ohne Kontrollen) läuft deshalb auf denselben Zeilen.
4. **Undokumentierter Filter:** `split_lendw_ea_pre` ist fehlend, wenn eine Kohorten-County-Einheit im Fenster keine Beobachtung vor dem Ereignisjahr hat (Z. 352–356). Solche Einheiten fallen über Punkt 3 heraus.
5. **Weitere Schritte der Sample-Bildung** (Z. 229–313): Eine County gehört nur zu einer Kohorte, wenn sie im Kohortenjahr beobachtet ist. Behandelt ist jede County mit Schock im Kohortenjahr, nicht nur beim ersten Schock; eine County kann also in mehreren Kohorten behandelt sein. Fenster ±5 Jahre. Kohorten-County-Einheiten mit einem Schock im Vor-Fenster werden komplett entfernt (`ind_contaminated`).
6. **Kontrollgruppe:** `never_treated` = kein 0→1-Wechsel im Panel ab 1999 (Z. 197–206). Durchgehend in NAS befindliche Counties und Counties mit reinem Austritt sind Kontrollen. Befund 1 bestätigt. Die erste Beobachtung einer County ist nie ein Schock, Schocks gibt es also frühestens 2000.

## B. Zwischen-N und Checkpoints im Code

Die Autoren haben die Soll-Werte als Kommentare hinterlegt:

| Stelle | Wert | Basis |
|---|---|---|
| `3_Sample.do` Z. 29 | 2,718 Counties / 56,972 County-Jahre | TRI-Rohpanel |
| Z. 48 | 591 Counties je in NAS | Rohpanel |
| Z. 152 | 2,557 / 52,571 | nach Missing-Filter |
| Z. 165 | 2,551 / 50,358 | ab 1999 |
| Z. 168 | 565 Counties je in NAS | ungestapeltes Panel ab 1999 |
| `4_Tests.do` Z. 43 | 2,389 Counties | gestapelt, `main_sample==1` |
| Z. 46 | 292 Counties mit Schock | gestapelt, `main_sample==1` |
| Z. 353–356 | Mittelwert AV 23.53634 für `treat==1 & post==0` (nicht als Kommentar, sondern fest in der `di`-Rechnung verdrahtet) | gestapelt, `main_sample==1` |

- **565 und 292 haben verschiedene Basen** (Panel vs. gestapeltes Hauptsample). „Bis zu 273“ bleibt eine Obergrenze; darin stecken auch behandelte Counties, die durch die Filter in A herausfallen.
- Aus 2,389 − 292 folgt: **höchstens 2,097 eindeutige Kontroll-Counties** im Tabelle-3-Sample. Die 292 zählen Counties mit einer Schock-Zeile im Sample, nicht Counties mit `treat==1`; fällt die Ereignisjahr-Zeile einer behandelten County über `e(sample)` weg, wird sie nicht mitgezählt. In Stufe 1 deshalb `treat==1` und `never_treated==1` direkt auszählen. Die Kontroll-Counties sind die Grundgesamtheit für die Zählregel der Stresstest-Vorbedingung.
- Panel B summiert `ind_nas_shock` im gestapelten Sample (Z. 51). 332 Schock-Zeilen bei 292 Counties bedeutet: Counties mit mehreren Schocks. Dieselbe Schock-Zeile kann im Hauptsample nicht in zwei Kohorten stehen (spätere Kohorte wäre kontaminiert, not-yet-treated Kopien sind ausgeschlossen).
- Ohne Kommentar, nur im Log sichtbar: N des vollen Stacks vor `main_sample`, Kreuztabelle `main_sample × alt_control` (Z. 380), Schocks je Jahr (Z. 202), Zahl der Schock-Zeilen im Vor-Fenster (Z. 309, gezählt vor dem Auffüllen auf die Einheit).
- **Log File:** `_Masterfile.do` schreibt selbst ein datiertes Log nach `_log/JJJJMMTT.log` unter `$path`. Das „Comprehensive Log File“ der Autoren ist vermutlich genau diese Datei aus ihrem Lauf. Der eigene Stufe-1-Lauf über die Masterfile erzeugt automatisch das Gegenstück.

## C. Präzisierungen zu den Code-Review-Befunden (CLAUDE.md §7)

- **Zu Befund 7 (High Oversight):** Je Kohorten-County-Einheit wird der Median von `sev_ea_lendw` über die Vor-Ereignis-Jahre im Fenster gebildet; Schwelle ist der Median dieser Werte über alle Zeilen des vollen Stacks (inkl. not-yet-treated, vor `e(sample)`), Vergleich mit strikt „größer“. Ist die Schwelle 0, heißt *High Oversight*: positive Exposition in mindestens etwa der Hälfte der Vor-Jahre, nicht „irgendeine Exposition“.
- **Zu Befund 4 (Schock-Definition):** bestätigt (`overall_nas[_n-1]`, Z. 197). Zusätzlich inkonsistent: Pro-Kopf-Größen und Lead nutzen echte Kalender-Lags (`l.`, `f.` nach `xtset`), die Schock-Definition die vorherige Beobachtung.
- **Zu Befund 3 (Winsorizing):** bestätigt. Kontrollen werden auf dem Rohpanel inkl. Jahren vor 1999 winsorisiert (Z. 94), alle `f_*`-Variablen nach dem 1999-Filter (Z. 157). Der Nenner `l.population` ist die rohe Bevölkerung.
- **`treat_highov`** ist `max_treat*split` (Z. 364), im Hauptsample identisch mit `treat*split`. `treat`, `treat_highov`, `split` und `post` werden von den Fixed Effects absorbiert.
- **F-Test** (`4_Tests.do` Z. 320–322): `test post_treat_highov+post_treat = 0`, p auf drei Stellen gerundet.

## D. Folgen für Stufe 1 (Übergabe an Claude Code)

1. **`4_Tests.do` läuft nach Tabelle 3 nicht durch.** Ohne `eventdd` bricht es schon bei Abbildung 1 ab (Z. 372); Tabelle 4 braucht `egen ... xtile()` aus `egenmore` (Z. 411); ab Tabelle 5 fehlen Dateien, wenn die für das Focal Target unnötigen Abschnitte von `2_Data_Processing.do` deaktiviert sind (Z. 483–492 und 715–720 laden `banks_percap.dta`, `underreserved.dta`, `county_summary_links_20m.dta`, `ex_ante_distance_splits.dta`, `toplending_splits.dta`). Die Kopie in `03_stage1/` muss nach Tabelle 3 enden oder die Tabellen 4–7 auskommentieren. CLAUDE.md §6 nennt bisher nur `2_Data_Processing.do`.
2. **`3_Sample.do` hängt an mehr Vorprodukten als gedacht:** Z. 173 verlangt in `EA_county_lendw.dta` auch `imp_score_lendw` und `pre_hight1_lendw` (Improvements, Tier 1); Z. 118 verlangt `SBL Data/sbl_in_counties.dta`; Z. 20 verlangt `caa_releases_rsei` und `caa_releases_molweight` im TRI-Output. Entweder bleiben diese Abschnitte aktiv oder `3_Sample.do` wird in der Kopie angepasst (als Intervention loggen).
3. **RSEI-Dateien sind für den Lauf nötig, nicht nur für Robustheit:** `1_Data_Import_Cleaning.R` liest `rsei_score.dta` und `molecularweight.dta` im Hauptpfad der TRI-Aufbereitung (Z. 199–234). Auf `CAA_RELEASES` wirken sie nicht (Left Join), aber ohne sie läuft das Skript nicht.
4. **Ordner:** `4_Tests.do` schreibt nach `3_Output Files/` und `3_Output Files/Graphs/`; die Masterfile legt `_log/` an. Beide fehlen in der Ordnerliste von CLAUDE.md §6. `TABLE_3.csv` landet damit unter `gg-data/stage1/` und muss vom User nach `07_comparison/` kopiert werden (`.gitignore` schließt `.csv` aus, Ausnahme nötig).
5. **Software:** Für Tabelle 3 wird `estout` (`eststo`, `esttab`) gebraucht; für die Abbildungen `eventdd` und für Tabelle 4 `egenmore`, die die Masterfile beide nicht installiert. Alle drei fehlen in CLAUDE.md §6.
6. **Pfad:** `$path` ist in der Masterfile fest auf ein Windows-Dropbox-Verzeichnis gesetzt (Z. 42) und muss auf `~/Documents/gg-data/stage1` zeigen. Rscript fällt ohne den Windows-Pfad auf den Standardaufruf `Rscript` zurück und braucht keine Änderung.

## E. Folgen für Stresstest und Stufe 2

- **Zählung der Vorbedingung:** „Je in NAS“ muss auf `county_year_panel.dta` gebildet werden (Maximum von `overall_nas` je County), weil das gestapelte Sample nur ±5 Jahre zeigt. Danach im Tabelle-3-Sample die eindeutigen Counties mit `never_treated==1` und diesem Merkmal zählen.
- **Offene Festlegung:** Beim Stresstest sollte `split_lendw_ea_pre` aus `stacked_sample.dta` unverändert bleiben und nicht nach dem Ausschluss neu berechnet werden. Vor der Schätzung bestätigen und loggen.
- **Diagnosehilfe für Stufe 2:** Die Punkte A3, A4, A5 und die Schwellenbildung in C stehen so nicht im Paper-Text. Weicht N in Stufe 2 ab, sind sie die ersten Kandidaten. Zu prüfen ist außerdem, ob die verwendete `fixest`-Version Singletons wie `reghdfe` entfernt.
