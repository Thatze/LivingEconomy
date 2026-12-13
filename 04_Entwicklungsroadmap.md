# Entwicklungsroadmap

**FS25 Living Economy | Roadmap | v0.1.2-draft | 13.12.2026**

## 1. Vorgehensmodell

Meilensteine sind Ergebnis- und Qualitätsgates, keine versprochenen Termine. Jedes Ticket erhält Akzeptanzkriterien, Tests, Abhängigkeiten und Status. Startstatus aller Implementierungstickets: offen. Prioritäten P0 = Blocker, P1 = Releaseumfang, P2 = optional/später. Ein Release ist erst nach Gate-Abnahme freigegeben. Keine vollständige Wirtschaftssimulation auf einmal implementieren.

## 2. Releaseübersicht

| Version | Ziel | Freigabegate |
|---|---|---|
| 0.0 | Technischer Spike | Preis-, Zeit-, Save- und Mod-Erkennungspfade auf Zielpatch nachgewiesen |
| 0.1 | Market Core | Spielbare PC-Alpha: Preise, native Preisübersicht inkl. Basisdiagramm, Speicherung, Einstellungen, Status |
| 0.2 | Living Market | Angebot/Nachfrage, lokale Wirkung, Historie |
| 0.3 | World Economy | Konjunktur, Ereignisse, News, Rumors und Prognosen |
| 0.4 | Industrial Simulation | Produktionsgraph und virtuelle Kapazitäten |
| 0.5 | Contracts | Sichere optionale Verträge, keine Konkurrenz zu Milk Contract |
| 0.6 | Financial Economy | Optionale Inflation und Betriebsmittel, Finanzschnittstellen |
| 0.7 | Farm Intelligence | Vollständiges Marktzentrum, Ernteprognosen und Hofanalyse |
| 0.8 | Extended Markets | Optionale externe/gezielte interne Land- und Maschinenfunktionen |
| 0.9 | Release Candidate | MP, Langzeittests, geprüfte Kompatibilitätsmatrix |
| 1.0 | Veröffentlichung | Dokumentation, reproduzierbarer Build, Release-Gates erfüllt |

## 3. Backlog mit Abnahmekriterien

### 0.0 – Integration zuerst (P0)

| Ticket | Aufgabe | Akzeptanzkriterium |
|---|---|---|
| LE-001 | Zielpatch und Mod-Loader | Minimale Probe lädt auf 1.25.1.0; modDesc, Lua-Version und Lifecycle im Log belegt |
| LE-002 | Preis-/Verkaufs-Spike | Native Saison, Skalierung, Sättigung, Nachfrage, UI und Geldfluss dokumentiert; Referenzverkauf mit kontrollierter Menge reproduzierbar |
| LE-003 | Uhr, Save, FillTypes | Schlafen, Zeitraffer, Monatswechsel, 1/mehr Tage pro Monat, FillType-IDs, stabiler Save-Pfad nachgewiesen |
| LE-004 | Provider-/Mod-Erkennung | Milk Contract und mindestens eine Wirtschaftsmod erkannt; kein fremder Hook verändert; Versions- und Scope-Vertrag beschrieben |
| LE-005 | Native Preis-GUI-Spike | Preisframe, saisonaler Dialog, Datenquelle, Trend, Aktualisierung und mögliche fremde GUI-Hooks auf Zielpatch dokumentiert; sichere Erweiterung oder Fallback belegt |

Abhängigkeiten: LE-001 vor 002–005. Gate: zunächst Probe ohne aktive Preisänderung. Falls kein sicherer Preisweg existiert, nicht mit riskanten Hooks fortfahren; zunächst lesende Marktbeobachtung oder enger unterstützter Scope.

### 0.1 – Market Core

| Ticket | Prio | Aufgabe / Akzeptanz |
|---|---|---|
| LE-010 | P0 | Repository, Packaging, Lint, Lua-Testharness; Build erstellt reproduzierbare ZIP ohne Test-/Entwicklungsdateien |
| LE-011 | P0 | Modulregistry und Capability-Arbitration; jeder Scope höchstens ein LE-Writer, Aus-Modus neutral |
| LE-012 | P0 | Deterministische Uhr, RNG und Tickloop; gleiche Zeit und Inputs ergeben gleichen Zustand |
| LE-013 | P0 | Warenregistry und Baseline; Standardwaren plus Test-Modfrucht, keine kumulative Preisänderung |
| LE-014 | P0 | Marktformel und Cache; finite Preise, Clamps und unterschiedliche Wirtschaftsjahre |
| LE-015 | P0 | Save-Schema, Migration, Fehlerfallback; Reload ohne Sprung, beschädigte Datei nicht überschrieben |
| LE-016 | P0 | Verifizierter Preis-Overlay; UI-Quote und Auszahlung korrekt, kein doppelter Faktor |
| LE-017 | P1 | Einstellungen/DE+EN/Status; externe Konflikte sichtbar, Reset kontrolliert |
| LE-018 | P1 | MP-Datenverträge und serverseitige Autorität; keine MP-Freigabe ohne späteres Gate |
| LE-019 | P0 | Alpha-Test auf Zielpatch, bestehendem Save und Modkarte; alle bekannten ungetesteten Pfade dokumentiert |
| LE-016A | P0 | Native Preisübersicht, Stationsquotes, Trend und Basisdiagramm; echte gespeicherte Historie ab Aktivierung, keine als Zukunft ausgegebene Saisonkurve; Aus-Modus und GUI-Konflikt geprüft. Bei nicht sicher korrigierbarer irreführender Anzeige keine Freigabe des betroffenen Preis-Scopes. |

Abhängigkeiten: 010→011–015; 002+011+013+014→016; 005+015+016→016A; 012+015+016+016A→019. Gate: Verkaufspreis und native Anzeige inkl. Diagramm korrekt oder sicher begrenzt, Reload konsistent, Vanilla-Fallback und keine Pflichtmods. Saisonabschwächung nur bei isoliertem Faktor; sonst offen ausweisen.

### 0.2 – Living Market

| Ticket | Prio | Aufgabe / Akzeptanz |
|---|---|---|
| LE-020 | P1 | Angebots-/Nachfragestände und Lagerquote; Knappheit erhöht Marktpreis innerhalb Grenzen |
| LE-021 | P1 | Lokale Nachfrage, Erholung, Native-Provider oder interner Ersatz; Stückelungstest |
| LE-022 | P1 | Basis-Historie aus 0.1 ausbauen: Zeiträume, Stationsvergleich, Trend, Favoriten; begrenzter Speicher und korrekte Einheiten |
| LE-023 | P1 | Verkaufswege (Ballen, Produktion, Züge, BGA) prüfen; jeweils ein Faktor oder Pass-through |
| LE-024 | P0 | 20 Seeds × 100 Jahre, mehrere Profile; keine NaN, negativen Bestände, dauerhaften numerischen Explosionen |

Gate: Versorgung, Sättigung und native Preiswirkung nachvollziehbar und messbar; getrennte Stationsprofile.

### 0.3 – World Economy und Information

| Ticket | Prio | Aufgabe / Akzeptanz |
|---|---|---|
| LE-030 | P1 | Konjunkturzustände, Übergänge und Branchensensitivität; begrenzte, nicht jedes Jahr identische Zyklen |
| LE-031 | P0 | Event-Scheduler, XML-Schema, Cooldown, Ausschlussgruppen, Ramp/Recovery; deterministische Tests |
| LE-032 | P1 | 24 initiale Ereignisdefinitionen; nur unterstützte Effekte aktiv, weitere klar als später markiert |
| LE-033 | P0 | Sichtbarkeitsklassen, öffentliche Signale, Gerücht/Kandidat/Auflösung; kein Leak versteckter Events |
| LE-034 | P1 | Prognose aus beobachtbaren Daten für 1/3/6/12 Monate; Szenarioband, Gründe, Qualitätsstatus; im Preisdiagramm klar getrennt von Ist-Historie, keine Leaks |
| LE-035 | P1 | News-Archiv, Revisionen, Eilmeldungen, Favoriten und monatlicher Bericht; keine Reload-Duplikate |
| LE-036 | P1 | Profile für Überraschungsanteil (15/30/50 % Ziel), Stärke und Themenfilter; Seed-Auswertung statt erzwungener Quoten |
| LE-037 | P0 | Forecast-Backtest, Gegenvergleich naive/saisonale Baseline, News an/aus State-Hash, überraschender Schock und falsches Gerücht getestet |
| LE-038 | P0 | Random World Events-/Preisprovider-Konflikttest; rein informative Events eindeutig gekennzeichnet |

Abhängigkeiten: 030+031→032+033; 020+022+033→034+035; 034+035→037. Gate: Information ermöglicht Fruchtwahl ohne garantierten Gewinn; Prognosen sehen keine verborgene Zukunft. News darf Markt-RNG nicht ändern.

### 0.4 – Industrial Simulation

| Ticket | Prio | Aufgabe / Akzeptanz |
|---|---|---|
| LE-040 | P1 | Rezepterkennung, Graph und Einheiten; Modrezepte und Mehrfachoutputs korrekt |
| LE-041 | P1 | Branchenflüsse, Bestandsbilanzen, Im-/Exporte; keine negative Ware oder künstliche Rekursion |
| LE-042 | P1 | Virtuelle Kapazitäten und Investitionsverzögerung; organische Überproduktion und Erholung im Test reproduzierbar |
| LE-043 | P1 | Produktionsmargen inkl. Opportunitätskosten; Milch/Mozzarella-Test und unrentable Produktion möglich |
| LE-044 | P0 | Langzeitstabilität, Krisenketten, Profil-Balancing; keine Doppelzählung organischer/externer Schocks |

### 0.5 – Contracts (vollständig optional)

| Ticket | Prio | Aufgabe / Akzeptanz |
|---|---|---|
| LE-050 | P0 | Scope-Ownership je Ware/Hof; Milk Contract gewinnt im betroffenen Scope |
| LE-051 | P1 | Angebotsmodell, Fest-/Indexpreis, Laufzeit, Menge, Reputation; keine automatische Annahme |
| LE-052 | P0 | Manuelle Lieferung, Zahlungspfad und Journal; keine doppelte Ware oder Zahlung |
| LE-053 | P2 | Automatische Abholung und Abrechnung erst nach Crash-/Recovery-Nachweis; sonst deaktiviert |
| LE-054 | P1 | Terminlieferverträge ohne zwingendes Spekulationssystem; fällige Menge und Strafe vor Annahme sichtbar |
| LE-055 | P0 | Stilllegung, offene Verpflichtungen, Mod hinzufügen/entfernen; Fremdverträge unverändert |

### 0.6–0.8 – Erweiterungen

| Ticket | Ziel | Akzeptanz |
|---|---|---|
| LE-060 | 0.6 Inflation | Nominal-/Realindex getrennt, kein exponentieller Hook-Fehler, fremder Provider respektiert |
| LE-061 | 0.6 Betriebsmittel | Verifizierte Kaufpfade für Diesel/Dünger/Saatgut; fehlender Pfad bleibt Vanilla |
| LE-062 | 0.6 Finance API | Zins/Bonität nur über zuständigen Provider, bestehende Konditionen unverändert |
| LE-070 | 0.7 Marktzentrum | Markt, Wirtschaft, News, Verträge, Betrieb und Einstellungen; Module sichtbar nach Status |
| LE-071 | 0.7 Ernteplaner | Best/Normal/Worst inkl. Kosten und Datenqualität; kein garantierter Erntepreis |
| LE-072 | 0.7 Prognoseausbau | Unabhängige Szenariosimulation, Backtesting und dokumentierte Bandqualität |
| LE-073 | 0.7 Hofanalyse | Lager-/Margendaten ohne doppelte Mengen; fehlende Kosten markiert |
| LE-080 | 0.8 Land | Farmland-Market-Adapter oder begrenzte interne Funktion, Scope- und Eigentumstest |
| LE-081 | 0.8 Maschinen | UsedPlus-Adapter oder begrenzte interne Funktion, kein doppeltes Leasing |
| LE-082 | 0.8 optionale Pacht/Versicherung | Nur bei sicherer Persistenz und Zahlungsintegration; sonst nach 1.0 verschieben |

Erweiterungen mit Fremdprovider dürfen als bewusster Extern-Modus veröffentlicht werden, auch wenn keine native Alternative fertig ist. Kein Zwang, komplexe bestehende Mods zu duplizieren.

### 0.9–1.0 – Freigabe

| Ticket | Aufgabe / Akzeptanz |
|---|---|
| LE-090 | Multiplayer: Host, Dedicated Server, Join, Rejoin, Rechte und gleichzeitiger Verkauf bestanden |
| LE-091 | Kompatibilitätsmatrix COMP vollständig für beworbene Kombinationen; Versionen und Logs vorhanden |
| LE-092 | Performancebudgets gemessen, Regressionen gegen Vanilla dokumentiert |
| LE-093 | 100-Jahre-Simulationen und echte Langzeit-Spielstände geprüft, Krisen-/Prognose-Balancing |
| LE-094 | Barrierearme DE/EN-GUI, Einstellungen, Controller und Tastatur getestet |
| LE-095 | Installations-/Deinstallations-/Backup-Anleitung, API- und Modder-Doku, Lizenzprüfung |
| LE-100 | Reproduzierbare Release-ZIP, Changelog, bekannte Einschränkungen, keine P0/P1-Releaseblocker; ModHub-Vorgaben zum Freigabezeitpunkt prüfen |

## 4. Definition of Done

Ein Ticket ist fertig, wenn Akzeptanzkriterien und Tests nachgewiesen, Fehlerpfade berücksichtigt, relevante Architekturentscheidungen aktualisiert, DE/EN-Texte für sichtbare Funktionen enthalten und Kompatibilitätsauswirkungen dokumentiert sind. Eine reine Demo oder erfolgreiches Laden der Mod genügt nicht. P0-Fehler blockieren jede Freigabe. Unverifizierte Integrationen bleiben deaktiviert oder ausdrücklich eingeschränkt.

## 5. Arbeitsorganisation

Je Feature ein kleiner Branch/Merge-Request. Domainänderungen zuerst mit Tests, dann Engineadapter. Architekturentscheidungen in ADR-Liste ergänzen, nicht stillschweigend brechen. Testfixtures und Logbeispiele ohne Nutzerdaten. Vor jedem Release: Backup-Test, Vergleich gegen Vanilla, Regressionssuite, Testmatrix, Changelog.

## 6. Offene Entscheidungen vor Implementierung

- Exakte Engine-Signaturen und modDesc auf dem Zielpatch; welche Preiswege sicher abgedeckt sind (LE-001–004).
- Ob native Saisonalität isoliert und ersetzt werden kann, ohne große Nachfrage oder Schwierigkeit zu verändern.
- Welche externen Mods verlässliche APIs und stabile Mod-IDs bereitstellen; Lizenzstatus je Version.
- Parameterkalibrierung, Preisgrenzen, Prognosequalität und Eventfrequenzen anhand des Simulationsharness; keine endgültigen Balancingwerte vor Tests.
- Automatische Abholung/Abrechnung nur nach Recovery-Nachweis; Finanzierung, Pacht und Versicherung bleiben optional bzw. externe Integration.

Nächster konkreter Schritt nach Designabnahme: LE-001 bis LE-004. Kein Produktionscode wurde mit diesem Dokumentpaket erstellt.

## 7. P0-Audit-Gates vor dem ersten Preiswriter

| Ticket | Akzeptanz |
|---|---|
| LE-006 | Native Baseline, Schwierigkeit, Saison, Stationsscale, große Nachfrage, Sättigung und Bonus je einmal; Referenzmessungen auf Zielpatch |
| LE-007 | Verkaufspfad-Inventar: Anhänger, Flüssigkeit, Ballen, Paletten, Direktverkauf, Zug, Tiere, Holz, BGA, Missionen; je Pfad Nachweis oder ausdrücklich begrenzter Pass-through |
| LE-008 | Precision Farming, Missionsware, Direktverkauf und Mod-Basispreis mit Kontrollmessung; kein doppelter Bonus, keine Missionsstrafen-/Kaufpreis-Nebenwirkung |
| LE-009 | Save/Reload, Schlafen, Days-per-month, Station hinzufügen/entfernen, Providerwechsel, Load-order und Wiederöffnung eines Saves ohne doppelte Hook-Registrierung prüfen |
| LE-016B | Preis-UI nach Quote-Kontext; Volumen, Hofbonus, Rundung und Historienquelle sichtbar, unbekannte Preise nicht als garantierter Nettoerlös |
| LE-019A | Neue/alte Savegames auf Zielpatch; pro freigegebenem Pfad Vergleich Vanilla/LE/LE-Aus, mindestens ein AutoDrive/Courseplay-Lieferfall falls verfügbar; kein produktiver Patch ohne dokumentierte Logs |

LE-006–009 sind zusätzliche Gates des Technical Spike; reine lesende Probe und Testsave zuerst. LE-023 vertieft später weitere Spezialpfade, ersetzt aber nicht die P0-Scope-Prüfung. LE-062 liefert nur Zins-/Finanz-Adapter bzw. informative Indizes; LE-080–082 sind Integrationen oder optionale Preis-/Informationsadapter ohne neue Bank-, Leasing-, Eigentums-, Steuer- oder Versicherungsvertragsverwaltung in 1.0. Nicht sichere Erweiterung bleibt deaktiviert. Kein Versprechen vollständiger Unterstützung jeder Map/Mod.
