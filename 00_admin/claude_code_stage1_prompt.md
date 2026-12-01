# Übergabe-Prompt für Claude Code: Stufe 1 lauffähig machen

Lies zuerst `CLAUDE.md` vollständig, dann `03_stage1/review_4_Tests_3_Sample.md`. Halte dich strikt an Abschnitt 2 der CLAUDE.md: Du öffnest, listest und liest nichts unter `~/Documents/gg-data/`, führst nichts aus, was auf Daten zugreift, und änderst keine Spezifikation. Ausführen und Verifizieren mache ich.

## Ziel

Eine lauffähige Kopie der Autoren-Pipeline in `03_stage1/`, die genau das erzeugt, was für Tabelle 3, Spalte 2 nötig ist: `county_year_panel.dta`, `stacked_sample.dta`, Tabelle 1 bis 3 und das Log. `02_package/` bleibt unverändert.

## Aufgaben

1. **Kopieren.** Fehlt eine der Dateien in `02_package/`, halte an und melde es. Kopiere `_Masterfile.do`, `1_Data_Import_Cleaning.R`, `2_Data_Processing.do`, `3_Sample.do` und `4_Tests.do` unverändert aus `02_package/` nach `03_stage1/`. Alle Anpassungen erfolgen nur in diesen Kopien.

2. **Abhängigkeiten selbst prüfen.** Die folgenden Punkte sind Hypothesen aus einer Code-Sichtung. Bestätige oder widerlege jede durch Lesen des Codes, bevor du etwas änderst, und nenne mir Abweichungen:
   - `3_Sample.do` braucht nur Vorprodukte aus `1_Data_Import_Cleaning.R` (TRI-Datei, `epa_nas.dta`, die County-Kontrollen, `SBL Data/sbl_in_counties.dta`) und `EA_county_lendw.dta`, das `2_Data_Processing.do` in Zeile 589 speichert. Dann kann `3_Sample.do` unverändert bleiben.
   - In `2_Data_Processing.do` ist alles bis einschließlich Zeile 589 nötig, auch die Abschnitte zu Improvements und Tier 1, weil ihre Variablen in `EA_county_lendw.dta` stehen und `3_Sample.do` sie beim Merge verlangt. Alles ab „Calculate additional cross-sectional variables“ (ca. Zeile 599) ist für das Focal Target entbehrlich.
   - `2_Data_Processing.do` Zeile 41 liest `1_Input Files/Call Rep/bank_year_panel.csv`. Kläre, welches Skript diese Datei erzeugt.
   - In `1_Data_Import_Cleaning.R` sind die RSEI- und Molekulargewicht-Dateien für den Lauf nötig. Der Abschnitt zu Summary of Deposits wird nur von späteren, entbehrlichen Teilen gebraucht.
   - `4_Tests.do` läuft nach Tabelle 3 nicht durch (`eventdd` für die Abbildungen, `egenmore` für Tabelle 4, fehlende Dateien ab Tabelle 5).

3. **`2_Data_Processing.do` (Kopie).** Deaktiviere die entbehrlichen Abschnitte klar markiert (`STAGE1-OFF: <Abschnitt>`). Nichts löschen, keine Zeile im aktiven Teil ändern. Achtung: Stata liest `/*` auch innerhalb von Strings als Kommentarbeginn (z. B. Pfade wie `.../*.xlsx`). Prüfe jeden deaktivierten Bereich auf `/*` und `*/` oder nutze `if 0 { ... }`; liegt alles Entbehrliche am Dateiende, genügt ein `exit` an der Schnittstelle.

4. **`4_Tests.do` (Kopie).** Aktiv bleiben Tabelle 1, 2 und 3 samt dem Block „Economic Significance“. Abbildungen und Tabellen 4 bis 7 werden deaktiviert; hier genügt ein markiertes `exit` nach dem Block „Economic Significance“.

5. **`_Masterfile.do` (Kopie).** `$path` zeigt auf `/Users/milos.milosevic/Documents/gg-data/stage1`. Die Skripte liegen im Projektordner, die Daten nicht: Führe ein zweites Global für den Skriptordner ein und rufe die Skripte darüber auf. Prüfe, wie `1_Data_Import_Cleaning.R` sein Arbeitsverzeichnis setzt (ca. Zeile 50), und passe nur das an. Deaktiviere die Aufrufe von Skript 5 und 6 (`STAGE1-OFF`), nicht löschen. Das Log unter `_log/` bleibt in `gg-data`; es kann Einzelzeilen enthalten (`list id_new ...`) und kommt nicht in den Projektordner.

6. **Ordner.** Die Skripte schreiben in Unterordner, die existieren müssen. Ermittle aus dem aktiven Code alle Zielordner unter `1_Input Files/`, `2_dta Files/`, `3_Output Files/`, `4_temp Files/` und `_log/` und gib mir ein Shell-Skript mit `mkdir -p`, das ich selbst ausführe. Lege es unter `03_stage1/` ab.

7. **Software-Check ohne Datenzugriff.** Prüfe Stata-Version, R-Version und Pakete: Stata `reghdfe`, `ftools`, `winsor2`, `unique`, `ebalance`, `estout`, `carryforward`; R die Pakete aus dem `p_load`-Aufruf und `ramhiser/noncensus` (Version notieren). Installiere nichts ohne meine Freigabe, liste nur, was fehlt, mit Installationsbefehl.

8. **Erwartete Rohdateien.** Erstelle aus dem aktiven Code eine Liste aller Dateien, die unter `0_Raw Data/` erwartet werden (Pfad und Dateiname genau wie im Code), als Checkliste für meinen Download. Gleiche sie mit der Tabelle in CLAUDE.md Abschnitt 6 ab und nenne Abweichungen.

## Was du mir am Ende lieferst

- Je Datei eine Liste der Änderungen gegenüber `02_package/` (Zeilenbereich, was, warum). Ich logge jede Deaktivierung als Intervention.
- Die Reihenfolge, in der ich ausführe, und was ich nach jedem Schritt prüfe. Checkpoints stehen in CLAUDE.md Abschnitt 3 und in Abschnitt B der Sichtungsnotiz.
- Eine Liste dessen, was ich dir zurückmelden soll: nur aggregierte Zahlen und Fehlermeldungen, keine Datenzeilen.
- Einen Vorschlag für die Log-Einträge (Typ „AI support“ für deine Arbeit).

## Grenzen

- Kein Run 1 oder Run 2, kein Code für Stufe 2.
- `06_stresstest/` und `07_comparison/` sind schon vorbereitet; nicht ändern.
- Git nur nach meiner Freigabe initialisieren.
- Bei Unklarheit fragen statt lesen oder raten.
