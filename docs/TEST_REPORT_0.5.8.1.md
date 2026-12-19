# Living Economy 0.5.8.1 – Testbericht
19. Dezember 2026

## Änderungen
- Mein Hof / Bestände: Suche, Ist-Bestand als Standardfilter, weitere Bestandszustände und Mengensortierungen.
- Felder & Anbau: Suche und Filter für eigene Felder und die Kulturplanung, Sortierung, Feldzuordnungen mit erkannten Hektarangaben und automatischer Gesamtfläche. Je Feld genau eine geplante Kultur; wiederholte Auswahl entfernt die Zuordnung.
- Rentabilität: Suche, Filter und Sortierung nach den angezeigten Kennzahlen. Gemeinsame Prognoseberechnung mit unverändertem Modell.
- Alarme: Suche, Status-/Zielfilter und Sortierung.
- Paginierte Feld-Dropdowns, unabhängige Suchzustände je Ansicht, Deutsch und Englisch.

## Ergebnisse
| Prüfung | Resultat |
|---|---|
| UI-Ansichten und Interaktionen (58 Fälle × 2 Sprachen × 5 Anzeigevarianten) | 580 bestanden |
| Währungsregressionen | 7 Gruppen je Sprache bestanden |
| Bestehende Wirtschaftssimulation und Vertrags-Audits | 12 Gruppen bestanden |
| Diagrammregression | Bestanden |
| Hofwirtschaft, Verträge, Alarme, Unternehmenswachstum, Prognoseisolierung | Bestanden |
| Feld-ID/Zuordnung, Besitzprüfung, doppelte IDs, alte manuelle Planung, Neuzuordnung, Entfernen, Flächenänderungen, XML-Roundtrip und Prognoseparität | Bestanden |

Testumgebung: Lua/texlua, simulierte GIANTS-Schnittstellen und native Draw-Aufrufprüfungen. Vollständiges Ausführungsprotokoll in tests/TEST_RESULTS.txt. Die UI-Tests prüfen die Layoutgrenzen, Interaktionsflächen, Suche, Filter, Dropdown-Verdeckung und konkrete Zuordnungsvorgänge; sie ersetzen nicht die Sichtprüfung im Spiel.

## Verhalten und Grenzen
- Alte Spielstände bleiben lesbar. Neue Zuordnungen werden optional neben vorhandener Planung gespeichert.
- Manuelle Altflächen werden bei der ersten Feldzuweisung zur betreffenden Kultur ersetzt; sie sind separat löschbar.
- Nur erkannte eigene Felder mit eindeutiger stabiler ID zählen. Nicht erkannte oder verkaufte Felder bleiben gespeichert, werden aber bis zur Wiedererkennung des eigenen Feldes nicht eingerechnet.
- Lagerbestände bilden nur erkannte Spiel-Speicher ab. Lose Ballen, Ladung und unbekannte Modlager können fehlen.
- Reine Planung, keine automatische Aussaat und keine Änderung realer Feldzustände.
- Keine neuen 100-Jahres-Läufe für dieses UI-Update; Wirtschaftsmodell, Preis-/Auszahlungsbalancing unverändert. Die Prognose-Batchberechnung wurde gegen die vorherige Einzelberechnung geprüft. Historische 0.5.8.0-Auditprotokolle verbleiben unter docs/.
- Spielabnahme unter LS25 auf Illschwang und Multiplayer nicht durchgeführt.

## Spieltest
1. Auf einer Sicherung des bisherigen Einzelspielerstands starten; ZIP im Mods-Ordner ersetzen.
2. Unter Mein Hof / Bestände Ist-Bestand, Alle, Gebunden, Frei, Leer und Suche testen; Mengen absteigend sortieren.
3. Felder & Anbau: Eigene Felder öffnen, Feldnummer suchen; in Anbauplanung eine Frucht suchen, Feld zuweisen anklicken, mehrere Felder derselben Frucht zuweisen, Flächensumme vergleichen. Ein Feld einer anderen Frucht zuweisen, wieder entfernen.
4. Rentabilität: nach Frucht suchen, angebaut/geplant auswählen und nach Deckungsbeitrag sortieren.
5. Alarme: nach Ware suchen, Alarm ändern und Statusfilter verwenden.
6. Speichern, neu laden und Zuordnungen prüfen. Auf tatsächliche Feldnummern und UI-Überlappungen achten.
