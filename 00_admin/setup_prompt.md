# Setup-Prompt für Claude Code (erste Session)

Lies zuerst die CLAUDE.md vollständig. Sie enthält alle Entscheidungen aus der Planungsphase und die harten Regeln. Halte dich strikt daran, besonders an Abschnitt 2: Nichts unter data/ lesen oder ausführen, keine Runs in Claude Code, Verifikation macht ich.

Ziel dieser Session ist nur das Setup, noch keine inhaltliche Arbeit. Bitte:

1. **Regelverständnis bestätigen:** Fass in fünf Sätzen zusammen, was du in diesem Projekt darfst und was nicht.
2. **Datensperre prüfen:** Prüfe, ob .claude/settings.json die Lese- und Schreibsperre für data/ korrekt setzt und ob .gitignore data/ ausschließt. Öffne dafür nichts unter data/.
3. **Bestandsaufnahme:** Liste auf, was in 00_admin/, 01_paper/, 02_package/ und 04_runs/ liegt, und gleiche das mit der Datei-Inventur im README des Replication Package (02_package/README.txt) ab. Nenne, was fehlt.
4. **Software-Check:** Prüfe ohne Datenzugriff, ob Stata (Version), R (Version) und die in CLAUDE.md Abschnitt 6 genannten Pakete verfügbar sind. Installiere nichts ohne meine Freigabe, liste nur auf, was fehlt, und schlag die Installationsbefehle vor.
5. **Git:** Prüfe, ob der Ordner schon ein Git-Repo ist. Wenn nicht, schlag die Initialisierung vor, aber führ sie erst nach meiner Freigabe aus.
6. **Blindspot-Pass:** Interview mich danach per AskUserQuestion, eine Frage nach der anderen, jeweils mit deiner Hypothese. Themen: offene Punkte aus Abschnitt 11, insbesondere die Bestätigung der Stresstest-Operationalisierung in Abschnitt 5.
7. **Log:** Trag das Setup als Eintrag in log/log.md ein (Datum, Typ „AI support“, was gemacht wurde).

Am Ende: eine kurze Statusübersicht und ein Vorschlag für die nächsten drei Schritte laut Zeitplan in Abschnitt 9.
