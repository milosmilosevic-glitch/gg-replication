# Vorschlag: Nachträge für CLAUDE.md (Stand 26.11.2026, noch nicht eingetragen)

Entwurf von Claude Code (Opus 5.5) aus den Log-Einträgen vom 24. bis 26.11.2026. CLAUDE.md wird erst nach Freigabe des Users geändert.

## §6 Daten und Beschaffung: Ersatz für den Absatz „Capital IQ Pro“

**Capital IQ Pro (erledigt 25.11.2026):** Zwei Exporte der Seite „Enforcement Actions“, einer mit beendeten Aktionen (`A_terminated.xlsx`), einer mit „exclude terminations“ (`B_active.xlsx`), Ausstellungsdatum 1999–2022. Sie enthalten keine Bank-ID. Die RSSD-ID kommt aus einem Screener-Export: Kriterium Federal Reserve ID (Keyfield 275898), 49,856 Institute, Schlüssel MI KEY = `KeyInstn` (98.2 % Namensübereinstimmung). `prepare_capiq.R build --asof 2024-03-01` baut die zwei Dateien der Autoren; Terminierungen nach dem 01.03.2024 gelten als laufend (Entscheidung des Users). Ergebnis: 4,677 SEAs, davon 88.8 % beendet. 754 Institute ohne ID (800 SEAs), fast nur Holdings (Entscheidung des Users: trotzdem bauen). Gegenprobe: 3,203 SEAs treffen die Call-Report-Map, im Paper sind es 3,201. Die Zwischenzahlen 4,651 und 12/54 sind deshalb nicht vergleichbar.

## §6: Neue Stichpunkte zu den Datenjahrgängen

- **WRDS:** Die ID-Map beginnt 2001; SEAs aus 1999–2000 finden keinen Call Report. Die Übereinstimmung bei 3,201 spricht dafür, dass es bei den Autoren genauso war.
- **BLS LAUS:** Archivfassungen (Internet Archive), weil die aktuellen Dateien Connecticut nach Planungsregionen ausweisen und ein anderes Layout haben. Jahrgangsbruch: 1990–2009 Stand 19.03.2021, 2010–2022 Stand 19.04.2024.
- **CRA:** Fassung „Zip Original“. Die Transmittal-Dateien 1997, 1999, 2002 und 2003 sind von Latin-1 nach UTF-8 umkodiert, sonst liest R sie nur zum Teil.
- **TRI:** Die EPA hat die Spalten 18–20 eingefügt; die Kopfzeile ist umnummeriert, die Datenzeilen sind unverändert.
- **SOD:** FDIC-API 1994–2022 statt Bulk-CSV.

## §7 Befunde: neue Nummern

21. **Paket, CRA-Verknüpfung ohne Agency-Code (26.11.2026):** `1_Data_Import_Cleaning.R` Z. 1240 verknüpft Kredit- und Transmittal-Daten nur über Jahr und Respondent-ID (Warnung many-to-many). Z. 1246–1257 entfernen danach jede Bank-County-Jahr-Kombination mit mehr als einer Zeile vollständig; betroffene Kreditgeber fehlen in den Gewichten. Größe nicht gezählt.
22. **Paket, Duplikate im Code nicht entfernt (25.11.2026):** `1_Data_Import_Cleaning.R` Z. 2002 markiert doppelte Zertifikat-Jahre, entfernt sie aber nicht. In den WRDS-Daten 2022/23 betrifft das 1,420 Fälle; sie fallen durch den Filter auf vollständige Kontrollen heraus.

## §11 Offene Punkte: Häkchen

- [x] Capital-IQ-Pro-Export gezogen und geprüft (25.11.2026)
- [x] Rohdaten vollständig, `check_raw_files.sh` meldet 0 fehlende Dateien (25.11.2026)
- [x] R-Vorlauf mit Exit-Code 0 (26.11.2026)
