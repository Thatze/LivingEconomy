# Living Economy 0.5.8.3 – Zuglieferungen, Unternehmensneugründungen, Prognoseperformance
19. Dezember 2026

## Änderungen

### Zuglieferungen
- Die Ursache im bisherigen Quellcode: Der normale Zugverkauf ruft `SellingStation:addFillLevelFromTool` direkt mit `ToolType.UNDEFINED` auf, ohne einen `dischargeToObject`-Aufruf des ausgewählten Fahrzeugs. Die bisherige Lieferquellenprüfung hat ihn deshalb nicht als Vertragslieferung anerkannt.
- Neue instanzspezifische Integration von `PlaceableTrainSystem:sellGoods()`: Nur der tatsächliche native Verkauf aus einem gemieteten Zug wird als mögliche Vertragslieferung zugelassen. Abgabestation, aktiver Hof, geladene FillTypes und Mengen werden geprüft; die ursprüngliche Verkaufsfunktion bleibt verantwortlich für Entnahme und Bezahlung. Die Vertragszuordnung verwendet bestätigte native Liter-/Geldzähler, Fristen, Prioritäten und native LS25-Aufträge. Kein Abzug bei Beladung oder Einlagerung im Bahnsilo, keine pauschale Freigabe sämtlicher UNDEFINED-Transaktionen.
- Vertragsanteil wird zurückgehalten, freier Überschuss zum Marktpreis ausgezahlt, direkter Warenfluss nur einmal gebucht. Native Missionen werden konservativ priorisiert. Hook und Kontext werden beim Verlassen des Spielstandes oder Deaktivieren zurückgesetzt.
- Referenz: GIANTS LUADOC FS25 Script 1.20.0.0, `PlaceableTrainSystem:sellGoods`, https://gdn.giants-software.com/documentation_scripting_fs25.php?category=78&class=765&version=engine . Keine native Spielabnahme unter 1.25/1.26 möglich.

### Virtuelle Neugründungen
- Pro unterstützter physischer Produktionssparte höchstens ein zusätzlicher Betrieb. Voraussetzungen: zwölf aufeinanderfolgende wirtschaftlich tragfähige Monate mit Absatzknappheit, profitabler/ausgelasteter Produktion, hinreichender Rohstoffversorgung und ohne akute Rohstoffversorgungskrise. Höchstens eine Ankündigung pro Region innerhalb sechs Monaten. Sechs Monate Anlaufzeit; kein sofortiger Bau.
- Der neue Betrieb erhöht die nominale Ausgangskapazität der Sparte um 20 Prozentpunkte; vorhandene Betriebe bleiben auf 75–145 % begrenzt, gemeinsame Kapazität maximal 165 %. Zusätzliche reale Modell-Rohstoffbedarfe und Produktionsmengen verwenden existierende Rezeptketten und mengenmäßig begrenzte Beschaffungsbudgets. Keine zusätzlichen Rezepturen oder Gebäude, keine separate Buchhaltung pro Werk. Unternehmensname, Gründungsdatum und Treuebeziehungen sind dauerhaft; die Ingame-Hofübersicht zeigt geplante und eröffnete Betriebe separat. Eröffnung/Bekanntgabe als Ingame-Hinweis und Log.
- Neue Beschaffungsangebote für Inbetriebnahme und laufende Produktion konkurrieren mit anderen Angeboten um dasselbe regionale freie Budget. Frühere Angebote/Verträge werden nicht verändert. Maximal ein Betrieb je Sparte und keine neue Gründung ohne vorhandene physisch modellierte Industrie.

### Prognoseperformance
- Fortsetzbare 6/12/24-Monats-Szenarien; bereits simulierte Präfixe werden nicht erneut gerechnet. Unveränderte 31 Live-Szenarien (61 im Altmodell), gleicher unabhängiger Zufallsstrom und unveränderte Berechnung des Modellbands. Eine Prognose wird erst nach Abschluss aller Szenarien veröffentlicht; überholte Ergebnisse werden verworfen. Rein planungsbezogene UI-/Vertragsdaten invalidieren die Wirtschaftssimulation nicht.
- Menüprognosen und Rentabilität nutzen kleine Coroutine-Arbeitseinheiten pro Frame; Anzeige während Berechnung. Auch die native Preismarktansicht und das Agrarmarktmenü treiben die Berechnung, damit eine pausierte Spielsitzung nicht auf ein Simulations-Update angewiesen ist. Abgeschlossene Vorhersagen aktualisieren die UI. Bei großen Katalogen ist die Aufbewahrung der Zwischenzustände begrenzt; monatliche Auftrags-/Nachrichtenberechnung bleibt synchron.
- 113-Waren-CPU-Test (synthetische Umgebung, kein FS25): initial 6 Monate 3,239 s; Erweiterung 6 → 12 Monate weitere 3,006 s; 12 → 24 Monate weitere 6,087 s in 486 Arbeitseinheiten (durchschnittlich 12,5 ms, maximal 71,2 ms, Vorbereitung 33 ms); unveränderter 24-Monats-Cacheabruf 0,061 s; kalter 24-Monats-Lauf 12,032 s. Unterschiedliche Kataloge/PCs liefern andere Zeiten. Kein Versprechen konstanter Framerate oder sofortiger Prognosen.

### Vollständige Mengenwirtschaft (aus 0.5.8.2 unverändert)
- Vor 0.5.8.2 erhielten nur Waren mit fester Referenz, erkanntem nativen Rohstoff/MultiFruit-Modell oder unterstütztem physischem Rezept eine Literbilanz. Mod-Silagevarianten, manche Multifruits und nicht unterstützte Spezial-/Produktionsware waren daher häufig nur indexbasiert. Die exakten internen IDs jeder Modkarte sind aus dem Projekt allein nicht feststellbar.
- Alle erkannten, handelbaren Waren mit sichtbarem Preis und aktivierter Live-Wirtschaft erhalten eine Literbilanz; neue Waren beim nächsten Monatswechsel. Native Ertrags-/Rezeptdaten haben Vorrang. Unverbundene Märkte besitzen gekennzeichnete, begrenzte Schätzreferenzen: max. 4 % des Weizen-Referenzumsatzes je Ware, max. 30 % gemeinsam. Versteckte, nicht handelbare oder explizit ausgeschlossene Betriebsmittel (z. B. Diesel, Wasser, Dünger) bleiben außen vor. Mehrere SILAGE-FillTypes teilen einen gemeinsamen Futterpool. `MARKET_COVERAGE` dokumentiert pro Ware den konkreten Modelltyp, Referenz, Bestand und Ziel; `MARKET_COVERAGE_TOTAL` dokumentiert die Abdeckung.

## Automatisierte Tests
- 620 UI-Render-/Interaktionsfälle (62 Zustände × zwei Sprachen × fünf Viewports), 14 Währungsgruppen und 12 Modellregressionsgruppen bestanden. Lua-Syntax aller 21 Runtime- und Testdateien geprüft.
- Native Zugverkaufsintegration mit gemockter GIANTS-API: 1.300 l Weizen + 900 l Gerste in mehreren Waggons; 1.000 l Weizen und 600 l Gerste im passenden Vertrag, 600 l Gesamtüberschuss normal ausgezahlt. Kein Treffer für anderen Hof/Station oder zukünftiges Lieferfenster; Direkt- und Handelszufluss bilanziert, Abrechnung idempotent. Freier Verkauf, native Erntemission, normale UNDEFINED-Verkäufe, nicht gemieteter Zug, Fehler und Hook-Cleanup bestanden.
- Unternehmensgründung: zwölf Monate Qualifikation, Eröffnungsfrist, separate Käuferidentität, Kapazitätsgrenze, Rezeptbilanz und Speicherung, reale Einkaufsangebote und Schutz gegen doppelte Annahme. Prognose: gleiche Ergebnisse bei kaltem Lauf und 6→12→24-Fortsetzung, Hintergrundberechnung identisch, überholte Ergebnisse verworfen, UI-Planung/Vertrauen invalidieren den Cache nicht, keine Veränderung lebender Wirtschaftsmodelldaten.
- 53 aktive Waren im erweiterten Testkatalog vollständig mit Literbilanz. Profil-4-/5-Wiedereinlesen, Multifruits, Silagevarianten, Produktionsketten, Käufe/Verkäufe, ausgeschlossene Ware und spätere Warenerkennung erneut geprüft.

## 3 × 100 Jahre
38 Märkte pro Region, 1.200 Monate, identischer Seed und proportionale regionale Kalibrierung, Wirtschaftsereignisse aktiv, jährliche Grassilage-Spielerverkäufe. Historische teure Ereignis-Attributionsrechnungen sind deaktiviert, nicht die wirtschaftlichen Ereignisse. 136.800 Warenmonate bestehen Mengen-, Bestands- und Rezeptprüfungen. Import/Export findet statt.

| Region | Neugründungen / modellierte Sparten | Grassilage: Fehlmenge | Schlechteste volumengewichtete Fehlmenge | Max. Monate nahe Kapazitätsgrenze |
|---|---:|---:|---:|---:|
| 80 ha | 2 / 5 | 3,5 % | 12,1 % (GPS_SILAGE_LEGACY) | 0 / 1200 |
| 320 ha | 2 / 5 | 3,5 % | 12,1 % (GPS_SILAGE_LEGACY) | 0 / 1200 |
| 1280 ha | 2 / 5 | 3,5 % | 12,1 % (GPS_SILAGE_LEGACY) | 0 / 1200 |

Die vorherigen 0.5.8.2-Referenzwerte waren 2,4 % und 9,4 %. Höhere Nachfrage durch neue Betriebe erhöht somit die Fehlmengen im Modell; Grassilage-Druckfaktor weiterhin 0,72–1,33 (nicht der gesamte Spielpreis). Das ist ein beobachteter Balancing-Effekt, kein Beleg dafür, dass jeder einzelne Ingame-Markt wirtschaftlich optimal eingestellt ist. Gleicher Seed/Proportionen ergeben ähnliche relative Regionen, keine unabhängigen Kartenmessungen. Vollprotokolle: docs/audit-0.5.8.3-coverage.txt und docs/performance-0.5.8.3.txt.

## Gebündelte Spielabnahme
1. Spielstand sichern, alte Mod ersetzen (nur die Spiel-ZIP in den mods-Ordner), bestehende Einstellungen/Verträge prüfen. Auf Zielonka einen offenen Erlengrat-Vertrag während des gültigen Lieferfensters annehmen.
2. Zug mieten, passende Ware laden. Vertragsfortschritt muss unverändert sein, solange kein Verkauf bestätigt ist. Zugexport bestätigen. Vertragsfortschritt/Überschuss/Abrechnung prüfen; mit zwei Waren und mindestens zwei Waggons wiederholen. Optional freien Verkauf aktivieren und passende Vanilla-Erntemission gegenprüfen.
3. Auf Illschwang Grassilage, GPS-, Mais-, Klee-/Luzernesilage und Multifruits öffnen. Nach Monatswechsel Bestand, Ziel, Verbrauch und Warenzufluss in Litern vergleichen. Einen kleinen Verkauf durchführen; Diagnosebericht exportieren.
4. 6/12/24-Monats-Prognosen und Rentabilität öffnen. Während der langen Berechnung andere Reiter anklicken; Berechnung muss nach Abschluss die Prognosewerte anzeigen. Erneut zurückschalten: bereits berechneter Horizont sollte deutlich schneller angezeigt werden, sofern Markt unverändert. Bei Fehlern oder merklichem Ruckeln Diagnosebericht und Log sichern.
5. Unter Mein Hof / Unternehmen geplante Neugründungen und Eröffnungen verfolgen. Eine Gründung ist abhängig von der Wirtschaft, nicht garantiert beim ersten Laden. Nach Monaten/mehreren Jahren nach zusätzlichen Beschaffungsangeboten suchen. Speichern/neu laden, Termine, Beziehungspunkte und offene Vertragswerte prüfen.
6. Keine Multiplayer-Freigabe. Autostart und bestehende Spielstandmigration bleiben erhalten. Native Zielonka-/Illschwang-Spielabnahme und andere Mods bleiben offen.
