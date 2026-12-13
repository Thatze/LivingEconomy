# Kompatibilitätsstandard

**FS25 Living Economy | COMP | v0.1.2-draft | 13.12.2026**

## 1. Verbindlicher Grundsatz

Living Economy (LE) ergänzt das Basisspiel. Keine verpflichtenden Drittmods. Keine Deaktivierung fremder Mods, keine Änderung ihrer Dateien oder Einstellungen, keine Übernahme bestehender Verpflichtungen ohne ausdrückliche Migration. Pro veränderbarer Funktion und Geltungsbereich gibt es höchstens einen LE-seitig freigegebenen Writer. Unbekannte fremde Hooks können technisch nicht vollständig erkannt werden; eine Erkennung ist deshalb kein Kompatibilitätsbeweis.

## 2. Capability-Katalog

| ID | Capability | Scope | Default ohne Konflikt |
|---|---|---|---|
| COMP-01 | sale.price.global | Ware / Verkaufspfad | LE Overlay |
| COMP-02 | sale.price.local | Station / Ware | Vanilla bis getesteter Ersatz |
| COMP-03 | sale.season | Ware / Verkaufspfad | Vanilla, optional LE |
| COMP-04 | world.events | Effektfamilie / Ware | LE ab 0.3 |
| COMP-05 | contracts.delivery | Ware / Hof | Opt-in LE ab 0.5 |
| COMP-06 | contracts.futures | Ware / Hof | Opt-in LE ab 0.5 |
| COMP-07 | finance.inflation | Preisdomäne | Opt-in LE ab 0.6 |
| COMP-08 | finance.credit / leasing | Hof / Finanzprodukt | Extern/Vanilla bevorzugt |
| COMP-09 | inputs.price | Kaufpfad / Warengruppe | Opt-in LE ab 0.6 |
| COMP-10 | land.price / availability / lease | Grundstück / Hof | Extern/Vanilla bevorzugt |
| COMP-11 | equipment.price / used / lease | Fahrzeuggruppe / Hof | Extern/Vanilla bevorzugt |
| COMP-12 | analytics.read / news.read | Quelle / Hof / Ware | LE lesend; keine Schreibwirkung |
| COMP-13 | production.autoSale | Verkaufspfad / Ware | Vanilla bis verifiziert |
| COMP-14 | contracts.collection / settlement | Ware / Hof | Opt-in nach Transaktionsgate |

| COMP-15 | ui.prices.native | Preisframe / Diagramm | LE ab 0.1 bei sicherer Integration, sonst kompatibler Fallback |

Scopes müssen eindeutige Schlüssel und eine Überschneidungsprüfung besitzen. Wildcard-Ansprüche (z. B. alle Milcharten) kollidieren mit konkreten Teilansprüchen. Unbekannte Scopes werden konservativ als potenziell überschneidend bewertet. Mehrere Provider dürfen unterschiedliche Waren oder Pfade bedienen, nie dieselbe veränderbare Funktion unkoordiniert.

## 3. Modus und Zuständigkeit

| Modus | Bedeutung |
|---|---|
| Auto (Standard) | Externen Anspruch respektieren; intern nur bei verifiziertem freien Scope, sonst Pass-through |
| Intern | LE soll übernehmen; bei erkanntem Konflikt blockieren, bis dieser außerhalb von LE behoben ist |
| Extern | LE greift nicht schreibend ein; optional dokumentierter Adapter |
| Aus | Keine LE-Schreibwirkung; Vanilla oder fremde Mod arbeitet unverändert |

RequestedMode und EffectiveOwner werden getrennt gespeichert. Effektive Zustände: `internal`, `external`, `vanilla`, `off`, `blocked`, `unavailable`. `external` bedeutet nicht zwangsläufig eine integrierte API; auch bewusstes Zurücktreten ist ein gültiger Zustand. Read-only-Module melden fehlende Daten, statt sie zu erfinden. Neue Versionen oder entfernte Provider führen zur erneuten Aushandlung beim nächsten Laden, nicht zum unbemerkten Austausch bei aktiven Transaktionen.

## 4. Erkennung und Aushandlung

1. Geladene Mods aus verifiziertem Engine-Mechanismus erfassen; technische ID und Version, keine bloßen Anzeigenamen. Erkennungstabellen sind versionsbezogen und erweiterbar.
2. Explizite externe Provider-Registrierungen, bekannte Konfliktprofile und aktivierte Nutzerwünsche normalisieren. Metadaten sind keine Autorisierung, fremde Daten zu ändern.
3. Capability-Ansprüche auf Überschneidungen prüfen. Explizit deaktivierte LE-Module installieren keine Hooks. Bei externen Ansprüchen LE-Writer auslassen. Bei unbekannter API oder zwei externen Writern warnen und eigene Schreibwirkung deaktivieren; fremde Konflikte nicht selbst reparieren.
4. Aktivierung erst nach Abschluss der Aushandlung. Kein dynamisches Umhängen fremder Wrapper während eines Verkaufs. Unklare Änderungen erfordern Save/Reload. Bei Laufzeitfehlern nur LE-Wirkung neutralisieren und eigene Handles kontrolliert abbauen; nicht blind Originalfunktion zurückschreiben.
5. Status im Menü und Log: Mod-ID, Version, Capability, Scope, Grund, effektiver Provider, mögliche Abhilfe. Keine wiederholten Popups pro Tick.

Alle Regeln sind für dedizierte Server autoritativ; Clients zeigen den erhaltenen Status. Ein externes Modul darf die Aktivierung einer anderen Funktion nicht erzwingen.

## 5. Zielmatrix bestehender Mods

Die folgenden Regeln sind geplante Konfliktprofile, keine bestätigten Integrationstests. Technische IDs, Versionen, Lizenz und konkrete Hooks sind vor Freigabe zu prüfen.

| Mod | Konfliktscope | Verhalten von LE |
|---|---|---|
| Milk Contract | Lieferverträge für unterstützte Milcharten, Abholung und Abrechnung | LE-Milchverträge samt Collection/Settlement aus; Weizenverträge unabhängig möglich. Spotmarkt bleibt LE, sofern kein Preis-Hook kollidiert. Festpreisverträge unverändert; Indexverträge nur über geprüfte API. |
| Dynamic Market | Globale und lokale Verkaufspreise, ggf. Produktionspreise | LE konkurrierende Preiswriter aus. Analytics nur beobachtete Werte; LE-Krisen nicht zusätzlich in externe Preise injizieren. |
| Market Dynamics | Verkaufspreise, Termingeschäfte, Ereignisbrücke | Betroffene Preis-/Futures-Capabilities extern; keine doppelten Ereigniseffekte. |
| Global Market Forces | Globale Preistrends | Globaler Preiswriter für beanspruchte Waren extern; übrige Waren nur nach gesicherter Scope-Prüfung. |
| Random World Events | Ereigniseffekte | Überlappende Effekte aus; unabhängige Ereignisse möglich. Externe Events nur bei dokumentierter Quelle im Nachrichtenarchiv. |
| Economic Inflation System | Inflation, ggf. Zins-/Kostenpfade | LE-Inflation und kollidierende Kostenwriter aus. Keine erneute Inflationsmultiplikation. |
| Economy Tuner | Referenzpreise, Saisonalität | Konfigurierte Baseline nur bei klarer Reihenfolge und unveränderter Quelle; andernfalls LE für betroffene Pfade zurücktreten. |
| Realistic Fuel Costs | Diesel-Kaufpreis | LE-Dieselpreis aus; Energiekostenindex intern weiterhin als separate Schätzung sichtbar. |
| UsedPlus | Kredit, Leasing, Bonität, Gebrauchtmarkt und ggf. Gerätepreise | Je Capability extern; API nur nach Versionsprüfung. Kein eigener Einzug von Raten, keine Fremdverträge. |
| Farmland Market | Feldpreise, Verfügbarkeit, Verhandlung, ggf. Pacht | Betroffene Land-Capabilities extern; keine eigenen Preis-/Besitzänderungen. |
| Courseplay / AutoDrive | Automatisierte Lieferungen | Kein eigener Fahrzeugsteuerungshook. Lieferungen wie manuelle Verkäufe erfassen; Test für gleiche Erlöse und keine doppelten Mengen. |
| Unbekannte Wirtschaftsmod | Nicht ausreichend bestimmbar | Warnung bei konkretem Indiz; betroffenen Pfad blockieren oder Nutzer zum sicheren Aus-Modus führen. Keine pauschale Garantie. |

### Beispiel Milk Contract

Spieler aktiviert LE-Markt, LE-Ereignisse und Milk Contract. Eine Milchüberproduktion senkt den freien Marktpreis. Milk Contract bleibt alleiniger Vertragspartner für seine Waren; der bestehende Festpreis bleibt unverändert. LE darf den Erlös nicht durch einen zweiten Multiplikator oder eine zusätzliche Buchung verändern. Eigene Getreideverträge bleiben optional verfügbar. Ohne Milk Contract kann LE später eigene Milchverträge anbieten, aber nicht automatisch abschließen.

### Beispiel Nachrichten mit externem Preisprovider

Wenn Market Dynamics Preise verwaltet und LE News aktiv ist, muss klar erkennbar sein, welche LE-Simulation nur hypothetisch ist. Keine Meldung „Milchpreis durch LE-Krise gefallen“, wenn keine solche Wirkung nachweisbar ist. Fremde Preisverläufe dürfen als beobachtete Daten dargestellt werden. Fremde Ereignisse nur über dokumentierte Daten oder ausdrücklich als nicht erfasste Ursache. Prognosen mit unzureichender Datengrundlage entfallen; News und Rumors bleiben separat abschaltbar.

### Native Preisübersicht und fremde GUI-Mods

Preis-Writer und UI-Writer sind getrennte Zuständigkeiten. Wenn eine andere Mod die Preisübersicht oder das Diagramm verändert, übernimmt LE diese GUI nicht ungefragt. Effektive externe Quotes nur anzeigen/aufzeichnen, sofern verlässlich lesbar; Prognose bei fehlendem Modell als nicht verfügbar markieren. Keine zweite Preisberechnung. Bei Konflikten GUI-Adapter zurückziehen, eigenen Status/alternative Ansicht anbieten und Grenzen der nativen Anzeige offen kennzeichnen. Externe Mods und Originaldateien bleiben unverändert. Kann eine irreführende Standardgrafik für intern veränderte Preise nicht sicher gekennzeichnet oder unterdrückt werden, gilt der Scope nicht als freigegeben.

## 6. Adapterstandard

Ein Adapter deklariert Anbieter-ID, unterstützte Versionsspanne, Capabilities/Scopes, Leser und optionale Schreibports, Einheiten, Frische, Fehlerverhalten und Testreferenz. Kein Zugriff auf undokumentierte fremde Interna als allgemeiner Vertrag. Unbekannte Versionen fallen auf Erkennung ohne Integration zurück. Adapterfehler werden isoliert; keine Zahlung oder Preisänderung bei fehlenden Daten. Callbacks dürfen nicht im Preis-Hotpath unkontrolliert ausgeführt werden. Fremde Events brauchen namespaced IDs und Ursprungskennzeichnung.

Externe Integration optional: eine kompatible API wird nicht vorausgesetzt. Vor jeder Codeübernahme Lizenz und Namensnennung überprüfen; eigene Implementierung auf Basis öffentlich beschriebener Mechaniken bevorzugen. Kein Kopieren fremder Mod-Assets.

## 7. Deaktivierung, Installation und Entfernen

Vor Aktivierung auf bestehendem Spielstand Backup empfehlen. Initialisierung verändert keine vorhandenen Waren, Maschinen oder Verträge; Baseline erfassen ohne rückwirkende Geldkorrektur. Ausgeschaltete Module frieren ihren Zustand ein; Wiedereinschalten nach ausdrücklicher Fortsetzung/Reset-Regel. Verträge mit offenen Verpflichtungen: keine neuen Angebote, bestehende Verpflichtungen kontrolliert erfüllen oder ausdrücklich mit dokumentierten Konsequenzen auflösen. Fremde Verträge bleiben unangetastet. Vor Deinstallation internen Stilllegungsstatus anzeigen; direkte Entfernung kann offene LE-Verträge verwaisen lassen, darf aber keine absichtlichen Folgeschäden an Vanilla-Daten verursachen. Vollständige Löschbarkeit muss praktisch getestet werden.

## 8. Freigabematrix und Nachweis

| Test | Pflichtkriterium |
|---|---|
| Vanilla allein / LE allein | Referenzwerte dokumentiert; Auszahlung stimmt mit Preisweg überein |
| Native Preisseite / fremde GUI-Mod / deaktivierte LE-Preise | Effektive Preise, Trend und Diagramm konsistent oder klar begrenzter Fallback; keine fremden Hooks entfernt; Vanilla-Rückkehr getestet |
| LE + jede relevante Mod einzeln | Keine konkurrierenden Writer in bekannten Scopes; Status korrekt |
| LE + Milk Contract + UsedPlus + Farmland Market | Externe Verpflichtungen unverändert, interne unabhängige Funktionen aktiv |
| LE + andere Preis-/Eventmods, zwei Ladeordnungen soweit steuerbar | LE zieht sich zurück; kein doppelter LE-Effekt |
| Unbekannte Modversion / fehlende API | Kein Crash, kein unerlaubter Schreibzugriff, Hinweis |
| Provider hinzufügen/entfernen und Save laden | Keine stille Vertragsmigration, keine verwaisten aktiven Hooks |
| Courseplay/AutoDrive, Direktverkauf, mehrere Verkaufswege | Menge/Erlös genau einmal erfasst, ansonsten dokumentierter Pass-through |
| MP Host / Dedicated Server | Gleicher Providerstatus und Preis auf allen Clients; keine Clientbuchungen |
| News an/aus und externe Preise | Kein Einfluss auf Markt-RNG; korrekte Quellenkennzeichnung |

Testprotokoll: Spielpatch, Karte, alle Mod-IDs/Versionen, Aktivierungsreihenfolge, Scope, Eingaben, erwartetes/tatsächliches Ergebnis, Logs, Status `untested`, `pass`, `fail`, `limited`, Datum. Nur `pass` oder klar beschränktes `limited` darf als getestet beworben werden. Derzeit sind alle Kombinationen ungetestet.

## 9. Audit-Erweiterung: Native und externe Zuständigkeiten

Zusätzliche Capabilities: COMP-16 `sale.bonus` (Hof/Pfad, Vanilla/extern), COMP-17 `sale.baseline` (Ware/Pfad, Map/konfigurierter Provider), COMP-18 `mission.reward/penalty` (Auftrag, Vanilla/extern), COMP-19 `policy.tax/subsidy` (Hof/Programm, Vanilla/extern), COMP-20 `livestock.price/health` (Tier/Pfad, Vanilla/extern), COMP-21 `sale.settlement` (Pfad/Hof, Vanilla/extern), COMP-22 `ui.advice/alerts` (Ansicht/Prognosequelle, opt-in/read-only). LE prüft neben direkten Überschneidungen auch indirekte Konflikte auf derselben Aufrufkette. Kein Zwang, externe Module zu installieren.

| Kandidat | Regel (noch nicht getestet) |
|---|---|
| Bank And Credit / Enhanced Loan System / Agricultural Financial System / Farm Bank | Kredite, Tilgung, Zahlungsziele und Bonität extern lassen; keine LE-Buchungen; Zinsindex nur über freigegebenen Adapter |
| Precision Farming | Umweltbonus, Ertragsmodell und Förderungen unverändert; Auszahlung nach Hofkontext prüfen |
| Better Contracts / Contracts Plus | Auftragsbelohnung, Strafzahlung, Feldrabatt, Auftragsware unverändert; keine pauschalen Liefervertrags-Hooks |
| Red Tape / Government Subsidy | Steuern, Förderungen und Richtlinien extern belassen; keine doppelten Zahlungen |
| Realistic Livestock und Varianten | Tierpreis/Alter/Genetik/Gesundheit extern; Milch-Spotmarkt als eigener Scope |
| Farm Economy / Economy Tuner / Realistic Economy / Admin Shop Prices | Baseline, laufende Preiswriter und Kostenpfade differenzieren; ohne verifizierten Vertrag LE-Writer zurückziehen |
| Realistic Market Demand | Lokale und ggf. globale Verkaufspreise auf Hook-Überschneidung prüfen |
| Market Price Helper / Price Alert | Beobachtung erlauben, keine widersprüchlichen Saisonempfehlungen durch LE aktiv bewerben; dokumentierte Integration oder Kompatibilitätswarnung |
| Realistic Operating Costs / Fuel-Mods / Helfer-Mods | Betriebskosten und Kaufpfade überlassen, nur gemessene Kosten analysieren |

Der Modname allein belegt weder technische ID noch Versionskompatibilität. Insbesondere externe Prognosen können nicht durch LE korrigiert werden, wenn keine Schnittstelle existiert; Status und bekannte Einschränkung dokumentieren. Unbekannte Mod-Hooks bleiben ein Restrisiko.
