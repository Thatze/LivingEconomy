<div align="center">

# 🌾 FS25 Living Economy

### A living agricultural economy.

**Dein Hof. Deine Entscheidungen. Eine Wirtschaft, die niemals stillsteht.**

![Game](https://img.shields.io/badge/Game-Farming%20Simulator%2025-78A22F)
![Platform](https://img.shields.io/badge/Plattform-PC-555555)
![Development](https://img.shields.io/badge/Status-Technical%20Spike-D9A441)
![Version](https://img.shields.io/badge/DevProbe-0.0.1.0-555555)
![Languages](https://img.shields.io/badge/Sprachen%20%28geplant%29-DE%20%7C%20EN-555555)

[Vision](#vision) · [Features](#geplante-features) · [Kompatibilität](#kompatibilität) · [Roadmap](#roadmap) · [Mitwirken](#mitwirken)

</div>

> [!IMPORTANT]
> **Living Economy befindet sich in einer frühen Entwicklungsphase.** Die aktuelle DevProbe (0.0.1.0) dient ausschließlich der technischen Untersuchung des Spiels. Die nachfolgenden Wirtschaftsmechaniken beschreiben den geplanten Funktionsumfang und sind noch nicht implementiert. Es gibt noch keine spielbare Wirtschaftsversion.

## Vision

Im Landwirtschafts-Simulator ist die Ernte nur der erste Schritt. Doch was passiert, wenn der Markt zur Erntezeit einbricht? Wenn Milch plötzlich knapp wird, sich eine Energiekrise anbahnt oder eine neue Nachfrage nach Raps entsteht?

**Living Economy** erweitert LS25 um eine dynamische Wirtschaftssimulation, in der sich Angebot, Nachfrage, Preise und ganze Industriezweige über Jahre hinweg verändern. Statt Jahr für Jahr auf denselben besten Verkaufsmonat zu warten, beobachtest du Märkte, bewertest Risiken und entscheidest selbst, wie du deinen Betrieb ausrichtest.

Landwirtschaft bleibt Landwirtschaft. Die Mod soll die vorhandenen Spielmechaniken sinnvoll erweitern, nicht ersetzen. Jeder Spieler entscheidet, wie tief er in die Wirtschaftssimulation einsteigen möchte.

## Geplante Features

### 📈 Dynamische Warenmärkte

- Individuelle Preisverläufe für jedes Wirtschaftsjahr statt starrer, wiederkehrender Preisspitzen.
- Angebot, Nachfrage, Lagerbestände, Konjunktur und wirtschaftliche Ereignisse beeinflussen die Marktpreise.
- Einstellbare saisonale Einflüsse und kurzfristige Volatilität.
- Unterschiedliche Nachfrage und Aufnahmekapazität je Verkaufsstelle; Marktsättigung und anschließende Erholung.
- Berücksichtigung der bereits vorhandenen LS25-Preisdynamik, ohne denselben Effekt doppelt anzuwenden.
- Automatische Erkennung geeigneter Standardwaren, Multifrüchte, Mod-Waren und neuer Verkaufsstellen.
- Berücksichtigung der nativen Wirtschaftsschwierigkeit und hofbezogener Boni, sofern der jeweilige Verkaufspfad verifiziert ist.

### 🌍 Weltwirtschaft und Krisen

Eine virtuelle Agrarwirtschaft entwickelt sich unabhängig von deinem Hof. Aufschwünge, Rezessionen, Handelsveränderungen und branchenspezifische Krisen wirken auf die Märkte. Ereignisse können sich langsam aufbauen, überraschend eintreten oder weitere Entwicklungen auslösen. Nach einer Krise erholt sich die Wirtschaft schrittweise.

| Ereignis | Mögliche Auswirkungen |
| --- | --- |
| Milchüberproduktion | Sinkende Milchpreise, langfristiger Kapazitätsabbau |
| Dürre in anderen Anbaugebieten | Getreide- und Futtermittelknappheit |
| Rekordernte | Steigende Bestände, sinkende Getreidepreise |
| Energiekrise | Höhere Kosten für Diesel, Dünger und Verarbeitung |
| Exportboom | Steigende Nachfrage nach bestimmten Agrarprodukten |
| Molkerei-Insolvenz | Schwächere regionale Nachfrage nach Milch |
| Bioenergie-Förderung | Steigende Nachfrage nach Raps und Mais |
| Wirtschaftlicher Abschwung | Sinkende Investitionen und Nachfrage |

Der Startumfang sieht 24 Ereignisdefinitionen vor; langfristig sind 60–80 denkbar. Nicht unterstützte Effekte bleiben deaktiviert oder ausdrücklich informativ. Externe Krisen zerstören keine Spielerfelder, töten keine Spielertiere und entfernen keine Gebäude.

### 📰 News, Rumors und Marktprognosen

Wer heute sät, verkauft möglicherweise erst in einem Jahr. Damit wirtschaftliche Entscheidungen nicht zu einem reinen Glücksspiel werden, erhält der Spieler Informationen über mögliche zukünftige Entwicklungen.

| Informationsquelle | Bedeutung |
| --- | --- |
| Marktberichte | Beobachtungen zu Beständen, Nachfrage und Produktionskapazität |
| Expertenprognosen | Erwartete Entwicklung für die kommenden 1, 3, 6 oder 12 Monate |
| Gerüchte | Unbestätigte Hinweise, die sich als falsch erweisen können |
| Offizielle Ankündigungen | Geplante Maßnahmen, deren Umsetzung sich noch ändern kann |
| Eilmeldungen | Tatsächlich eingetretene Ereignisse und unerwartete Schocks |

**Prognosen sind keine Garantie.** Sie nutzen nur die zu diesem Zeitpunkt bekannten Marktinformationen. Neue Ereignisse können den erwarteten Verlauf jederzeit verändern. Ein Nachrichtenarchiv hält Prognosen, Korrekturen und Ereignisse nachvollziehbar fest. Relevanzfilter, Favoriten und Preisalarme sollen die Informationsflut begrenzen.

### 📊 Überarbeitete LS25-Preisübersicht

Die originale Preisübersicht bleibt der zentrale Einstieg in den Warenmarkt. Die bisherige saisonale Preiskurve darf nicht weiterhin eine falsche Verkaufsempfehlung vermitteln, wenn Living Economy die Preise verändert.

- Effektive Preise je Verkaufsstelle und tatsächlich gemessene Trends.
- Gespeicherte Preishistorie ab Aktivierung der Mod, ohne erfundene historische Werte.
- Zukunftsprognosen als separate gestrichelte Kurve mit Unsicherheitsband.
- Optionaler Vergleich mit der ausdrücklich gekennzeichneten ursprünglichen Saisonkurve.
- Klare Unterscheidung zwischen allgemeinem Marktpreis, hofbezogenen Boni, Vertragspreis und tatsächlicher Auszahlung.
- Einheitliche Preisquelle für Verkaufswege, Anzeige und Mod-API.

Die korrekte native Preisübersicht ist ein **verbindliches Freigabekriterium für die erste spielbare Version**. Wenn sich ein Diagramm nicht sicher anpassen lässt, ist ein klar gekennzeichneter, kompatibler Fallback erforderlich.

### 🏭 Produktionsketten und virtuelle Konkurrenz

Virtuelle landwirtschaftliche Betriebe und Industriezweige reagieren auf Marktbedingungen, ohne dass dafür zusätzliche NPC-Fahrzeuge auf der Karte simuliert werden müssen.

- Virtuelle Produktionskapazitäten, Lagerbestände, Importe und Exporte.
- Investitionen in profitable Branchen und Kapazitätsabbau bei niedrigen Margen – mit zeitlicher Verzögerung.
- Selbstständig entstehende Überproduktion, Knappheit und wirtschaftliche Erholung.
- Automatische Erkennung geeigneter Produktionsrezepte, einschließlich Mod-Produktionen und Rezepten mit mehreren Outputs.
- Zeitversetzte Preis- und Kosteneffekte entlang der Produktionsketten.
- Produktionsmargen unter Berücksichtigung des möglichen Direktverkaufs eigener Rohstoffe.

Die Weiterverarbeitung einer Ware ist nicht automatisch profitabler als ihr Direktverkauf. Dadurch werden Produktionsentscheidungen zu einer wirtschaftlichen Abwägung.

### 🤝 Optionale Lieferverträge

- Festpreisverträge, marktgebundene Preise und Terminlieferungen.
- Individuelle Abnehmer, Liefermengen, Laufzeiten, Zahlungsintervalle und transparente Vertragsbedingungen.
- Reputationssystem für zuverlässige Lieferanten.
- Optionale automatische Abholung und Abrechnung, erst nach Nachweis einer sicheren Waren- und Geldbuchung.
- Unterstützung externer Vertragsanbieter wie Milk Contract, ohne eigene konkurrierende Milchverträge zu erzwingen.

Lieferverträge sind unabhängig vom Warenmarkt abschaltbar. Kein Spieler muss einen Vertrag annehmen.

### 💶 Inflation, Betriebsmittel und Investitionen

Die Wirtschaftssimulation soll optional über den reinen Warenverkauf hinausreichen:

| Bereich | Geplanter Umfang |
| --- | --- |
| Inflation | Allgemeines Preisniveau, nominale und reale Werte |
| Betriebsmittel | Dynamische Kosten für Diesel, Saatgut, Dünger, Futter und Energie an unterstützten Kaufpfaden |
| Zinsen | Simulierter Leitzins; Anbindung an native oder externe Finanzierung, soweit möglich |
| Grundstücke | Marktindikatoren und optionale Integration dynamischer Grundstückspreise |
| Maschinen | Marktindikatoren und optionale Integration von Neu- und Gebrauchtmaschinenpreisen |
| Agrarpolitik | Wirtschaftliche Folgen von Förderprogrammen und politischen Maßnahmen |

Living Economy entwickelt **keine eigene vollständige Bank-, Leasing-, Grundbuch-, Steuer- oder Tiergesundheitsverwaltung** für Version 1.0. Diese Aufgaben bleiben LS25 oder spezialisierten Mods überlassen. Ohne sichere Anbindung dienen die entsprechenden Werte als Informationen, nicht als vorgetäuschte Änderungen bestehender Verträge.

### 🚜 Marktzentrum und Betriebsanalyse

Ein zusätzliches Wirtschaftszentrum soll Informationen für langfristige Entscheidungen zusammenführen:

- Marktübersicht, Favoriten, historische Preisverläufe und Preisalarme.
- Agrarkonjunktur, aktive Ereignisse und Branchenentwicklung.
- Marktberichte, Gerüchte und Prognosen.
- Lagerbestände und geschätzter Lagerwert.
- Produktionsmargen, Umsatz- und Kostenübersichten sowie Liquiditätsvorschau.
- Ernteplaner mit Best-, Normal- und Worst-Case-Szenario zum erwarteten Verkaufszeitpunkt.

Nicht verfügbare Kosten- oder Bestandsdaten werden gekennzeichnet. Die Mod ersetzt keine vollständige Buchhaltung.

## So könnte sich ein Spieljahr entwickeln

> **September:** Analysten warnen vor möglicher Weizenüberproduktion im kommenden Jahr. Du entscheidest dich trotzdem, Weizen anzubauen, und sicherst einen Teil der Ernte über einen optionalen Liefervertrag ab.
>
> **März:** Höhere erwartete Erntemengen drücken die Prognose weiter nach unten.
>
> **Juni:** Eine unerwartete Dürre in wichtigen ausländischen Anbaugebieten verändert die Marktlage. Die Preise steigen, obwohl die ursprüngliche Prognose fallende Preise erwartet hatte.
>
> **August:** Du kannst die Ernte direkt verkaufen, einlagern oder deine Lieferverpflichtung erfüllen. Welche Entscheidung am profitabelsten ist, hängt von der Entwicklung des Marktes ab.

Kein vorab festgeschriebener Ablauf – jede Spielwelt kann sich anders entwickeln.

## Anpassbare Spieltiefe

| Profil | Charakter | Überraschende externe Ereignisse* |
| --- | --- | ---: |
| Entspannt | Moderate Schwankungen, gut erkennbare Entwicklungen | ca. 15 % |
| Realistisch | Ausgewogene Marktdynamik und wirtschaftliches Risiko | ca. 30 % |
| Hardcore | Stärkere Schwankungen, schwerer planbare Krisen | ca. 50 % |

\* Vorläufige Balancing-Zielwerte, keine festen Ereignisquoten.

Marktvolatilität, Saisonstärke, Krisenintensität, Ereigniskategorien, Nachrichten und optionale Erweiterungen sollen separat konfigurierbar sein. Die Mod verändert nicht künstlich den Schwierigkeitsgrad anhand deines Kontostandes oder deiner gerade angebauten Frucht.

## Kompatibilität

**Keine Pflichtmods. Keine doppelten Preiseffekte. Keine Konkurrenz um dieselbe Funktion.**

Living Economy ist als modularer Wirtschafts-Overhaul konzipiert. Jedes optionale System kann intern betrieben, an einen externen Anbieter übergeben, deaktiviert oder automatisch ausgehandelt werden. Ein bekannter Konflikt führt dazu, dass Living Economy für den betroffenen Bereich zurücktritt – nicht dazu, dass eine fremde Mod ungefragt verändert wird.

### Vorgesehene Mod-Kompatibilität

| Mod / System | Geplantes Verhalten |
| --- | --- |
| [Milk Contract](https://github.com/Shin-Jin-Jin/MilkContract_FS25) | Externe Milchverträge, Abholung und Abrechnung bleiben führend; andere Waren unabhängig |
| [UsedPlus](https://github.com/Seamforge/FS25_UsedPlus), [Bank And Credit](https://github.com/Squallqt/FS25_BankCredit), Enhanced Loan System | Keine konkurrierenden Kredit- oder Leasingbuchungen; optionale Finanzschnittstellen |
| [Farmland Market](https://github.com/rittermod/FS25_FarmlandMarket) | Grundstückshandel und Preisberechnung des zuständigen Anbieters erhalten |
| [Dynamic Market](https://github.com/Nalathan01/FS_Dynamic_Market), [Market Dynamics](https://github.com/Realistic-Farming/FS25_MarketDynamics), [Global Market Forces](https://github.com/jason-code-repo/FS25_GlobalMarketForces) | Überschneidende Preisberechnung deaktivieren; lesende Integration soweit möglich |
| [Random World Events](https://github.com/Realistic-Farming/FS25_RandomWorldEvents) | Keine doppelten Ereigniseffekte; unabhängige Ereignisse weiterhin möglich |
| Economic Inflation System, [Economy Tuner](https://github.com/xtcg/FS25_EconomyTuner), Realistic Fuel Costs, Farm Economy, Realistic Market Demand | Externe Preis-, Kosten- und Basispreiszuständigkeiten berücksichtigen |
| Precision Farming | Umweltboni, Erträge und eigene Spielmechaniken erhalten |
| [Better Contracts](https://github.com/Mmtrx/FS25_BetterContracts) | Lohnaufträge, Vergütung, Missionsware und Strafzahlungen nicht ungefragt verändern |
| Red Tape, Government Subsidy | Keine doppelten Steuern oder Förderzahlungen |
| Realistic Livestock | Tierverwaltung und Gesundheit extern belassen |
| Market Price Helper, Price Alert | Externe Marktinformationen berücksichtigen; Konflikte mit Prognosen kennzeichnen |
| Courseplay, AutoDrive | Automatisierte Lieferungen sollen wie manuelle Verkäufe behandelt werden |
| Mod-Karten und Multifrüchte | Geeignete Waren und Stationen automatisch erkennen; unbekannte Pfade unverändert lassen |

> Die Tabelle beschreibt **geplante Kompatibilitätsregeln, keine bereits bestätigten Integrationen**. Ob eine Mod eine geeignete API besitzt und wie sie sich mit dem Zielpatch verhält, muss versionsbezogen getestet werden. Unbekannte Mod-Hooks können nicht vollständig automatisch erkannt werden.

## Technische Grundsätze

- Engine-unabhängiger, deterministisch testbarer Simulationskern und separate GIANTS-Adapter.
- Ein zuständiger Preis- oder Transaktionsanbieter pro Funktion und Geltungsbereich.
- Keine Veränderungen an Originaldateien oder fremden Spielstanddaten.
- Versionierte eigene Spielstanddaten, reproduzierbarer Zufallszustand und Schutz vor neuen Zufallsereignissen beim Reload.
- Normierte Wirtschaftsuhr, unabhängig von Tagen pro Monat, Schlafen und Zeitbeschleunigung.
- Konfiguration von Waren, Branchen und Ereignissen über XML; geplante öffentliche API für Modentwickler.
- Keine vollständige Neuberechnung pro Frame; gecachte Preisabfragen, begrenzte Historie und Performance-Tests.
- Unit-, Integrations-, Kompatibilitäts- und Langzeitsimulationstests über bis zu 100 Wirtschaftsjahre.
- Multiplayer als Ziel: serverautoritativ mit gemeinsamem Markt und hofbezogenen Daten; Freigabe erst nach Tests.
- Deutsch und Englisch als geplante Sprachen; keine externe Online-Verbindung erforderlich.

## Roadmap

| Version | Meilenstein | Status |
| --- | --- | --- |
| 0.0 | Technical Spike – lesende DevProbe, Preis-, Verkaufs-, Zeit- und GUI-Pfade untersuchen | In Entwicklung |
| 0.1 | Market Core – Preisberechnung, Speicherung, native Preisübersicht und Einstellungen | Geplant |
| 0.2 | Living Market – Angebot, Nachfrage, lokale Sättigung und erweiterte Historie | Geplant |
| 0.3 | World Economy – Konjunktur, Krisen, News, Rumors und Prognosen | Geplant |
| 0.4 | Industrial Simulation – Produktionsketten und virtuelle Konkurrenz | Geplant |
| 0.5 | Contracts – optionale Lieferverträge und sichere Abrechnung | Geplant |
| 0.6 | Financial Economy – Inflation, Betriebsmittel und Finanzschnittstellen | Geplant |
| 0.7 | Farm Intelligence – Wirtschaftszentrum, Betriebsanalyse und Ernteplaner | Geplant |
| 0.8 | Extended Markets – optionale Land- und Maschinenmarktintegration | Geplant |
| 0.9 | Release Candidate – Multiplayer, Balancing, Performance und Kompatibilität | Geplant |
| 1.0 | Living Economy – erste vollständige Veröffentlichung | Geplant |

Die Roadmap beschreibt Meilensteine, keine festen Veröffentlichungstermine. Optionale Funktionen können zurückgestellt werden, wenn sichere Integration oder ausreichendes Balancing noch nicht gewährleistet sind.

## Aktueller Entwicklungsstand

Die erste DevProbe **0.0.1.0** ist eine lesende Diagnosemod. Sie verändert weder Verkaufspreise noch Geld, Warenbestände oder Spielstände. Sie protokolliert verfügbare FillTypes, Verkaufsstellen, Preisfaktoren, Produktionsrezepte, Hofdaten, geladene Mods und GUI-/Zeitinformationen. Verkaufszähler und Kontostandsdifferenzen sind Beobachtungen, keine vollständigen Einzelbuchungen.

- [x] Game Design Document, Architektur, Kompatibilitätsstandard und Roadmap
- [x] Systemaudit vorhandener LS25-Funktionen
- [x] DevProbe implementiert und lokale Lua-Mocktests durchgeführt
- [ ] Zielpatch im tatsächlichen Spiel verifizieren
- [ ] Verkaufs- und Auszahlungspfade nachweisen
- [ ] Originales Preisdiagramm technisch untersuchen
- [ ] Market Core implementieren

**Technisches Ziel:** LS25 1.25.1.0, `modDesc 116`, PC. Kompatibilität im echten Spiel ist noch nicht bestätigt. Die DevProbe ist nur für Einzelspieler vorgesehen; Multiplayer ist noch nicht freigegeben.

### DevProbe testen

Falls dir die Entwickler-ZIP vorliegt, kopiere `FS25_LivingEconomy_DevProbe.zip` unverändert in:

```text
Dokumente\My Games\FarmingSimulator2025\mods
```

Aktiviere sie in einem neuen Testspielstand oder einer Kopie eines bestehenden Spielstands. Die Probe benötigt keine zusätzlichen Mods. In der Entwicklerkonsole stehen folgende lesende Befehle bereit:

```text
leProbeSnapshot
leProbeSnapshot WHEAT
leProbeMark VOR_VERKAUF
```

Diagnosemeldungen stehen mit dem Präfix `[LEProbe]` in `log.txt`. Sichere die Datei vor einem erneuten Spielstart. Die DevProbe ist ausdrücklich noch keine dynamische Wirtschaftsmod.

## Projektdokumentation

| Dokument | Inhalt |
| --- | --- |
| [Game Design Document](docs/01_Game_Design_Document.md) | Spielmechaniken, Ereignisse, Nutzererlebnis, Balancing |
| [Technische Architektur](docs/02_Technische_Architektur.md) | Module, Preisformeln, Datenmodell, API, Tests |
| [Kompatibilitätsstandard](docs/03_Kompatibilitaetsstandard.md) | Zuständigkeiten, Konfliktregeln, externe Anbieter |
| [Entwicklungsroadmap](docs/04_Entwicklungsroadmap.md) | Tickets, Abhängigkeiten und Abnahmekriterien |
| [LS25-Systemaudit](docs/05_Systemaudit.md) | Native Systeme, technische Risiken, Integrationsprüfungen |

Spezifikationsstand: **0.1.2-draft**. Die Dokumente verwenden stabile IDs (`GDD-*`, `ADR-*`, `COMP-*`, `LE-*`). Das GDD definiert die fachlichen Anforderungen, die Architektur technische Entscheidungen und der Kompatibilitätsstandard Mod-Zuständigkeiten. Das Systemaudit präzisiert die Systemgrenzen; die Roadmap legt die Lieferreihenfolge fest.

## Mitwirken

Hilfreich sind reproduzierbare Fehlerberichte, Testspielstände, Ideen für Markt- und Branchenereignisse sowie Hinweise auf mögliche Mod-Konflikte. Bei einem Fehlerbericht bitte LS25-Version, Modversion, Karte, relevante aktive Mods, Reproduktionsschritte und `log.txt` angeben. Persönliche Dateipfade oder Namen können vor dem Teilen geschwärzt werden.

## Referenzen und Lizenz

Die technische Grundlage ist das [GIANTS Developer Network](https://gdn.giants-software.com/documentation.php), insbesondere die [FS25 Lua-Dokumentation](https://gdn.giants-software.com/documentation_scripting_fs25.php). Die öffentlich dokumentierte Script-Version 1.20.0.0 ist kein Nachweis für das Verhalten von Patch 1.25.1.0. Die oben verlinkten Mods dienen als Inspiration und mögliche Integrationspartner, nicht als Pflichtabhängigkeiten. Die detaillierte Quellenliste und technische Prüfgrundlage finden sich im Systemaudit und in der Architekturspezifikation.

Eine Projektlizenz ist noch nicht festgelegt. Fremder Quellcode und fremde Assets werden nicht ohne Prüfung der jeweiligen Lizenz übernommen. Landwirtschafts-Simulator und Farming Simulator sind Marken ihrer jeweiligen Rechteinhaber. Living Economy ist ein eigenständiges Mod-Projekt, kein offizielles Produkt von GIANTS Software.

---

<div align="center">

**Living Economy** · A living agricultural economy.

*Nicht nur Landwirtschaft betreiben. Einen Betrieb durch eine lebendige Wirtschaft führen.*

</div>
