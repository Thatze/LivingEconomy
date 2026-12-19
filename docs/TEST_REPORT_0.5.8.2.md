# Living Economy 0.5.8.2 – Warenerkennung und Mengenwirtschaft
19. Dezember 2026

## Ursache in 0.5.8.1
WorldMarket.ledgerApplies verlangte einen Eintrag in E.virtualReference (neun Pilotwaren), LiveMarket.rawSources (feste weitere Grundwaren und erkannte Multifruits) oder in quantityRefs (unterstützte, azyklische physische Einzeloutput-Rezepte mit bekannten Rohstoffquellen). Alles übrige erhielt Preis-/Bestandsindizes ohne konkrete Literbilanz. Eine native Preistabellen-Ware allein genügte nicht. Daher konnten Gras-, Mais-, Klee-, Luzerne- und GPS-Silagevarianten als Sonstige/indexbasiert erscheinen. Welche genauen internen FillTypes die installierte Illschwang-Version bereitstellt, lässt sich ohne aktuellen Ingame-Katalog nicht vollständig auflisten.

## Änderung
- Profil 5: alle entdeckten verkäuflichen, sichtbaren Preistabellen-Waren erhalten bei aktivierter Live-Wirtschaft eine positive regionale Mengenreferenz.
- Native Erträge, Kalender, Flächenmodelle und physisch unterstützte Rezepte haben Vorrang. Nicht angebundene Märkte erhalten gekennzeichnete Schätzungen: maximal 4 % des Weizen-Referenzumsatzes je Ware, maximal 30 % gemeinsam. Kein Anspruch auf exakte Nachbildung nicht erkannter Produktionen.
- SILAGE-FillType-Varianten teilen sich einen Futterpool, einschließlich Karten ohne kanonisches SILAGE. Varianten bleiben separat lagerbar und vertraglich handelbar. Erkannt alte Varianten haben kleinere Referenzanteile. Die virtuelle Milchproduktion nutzt mehrere Varianten, begrenzt durch gemeinsame Kapazität und verfügbare Inputs.
- Reale Abgaben fließen in die Warenbilanz ein. Importe, Exporte, Verbrauch und Lager sind bilanziert. Native Feldarbeit, Tierfütterung, Fabriken, Spielerlager und bestehende Vertragsfestpreise werden nicht umgeschrieben.
- Profil-4-Checkpoint läuft deterministisch bis Monatsende weiter; Profil 5 ab nächstem Monat. Gleiche Karte und Produktionskonfiguration für Checkpoint-Replay erforderlich. Neu erkannte Waren gelangen zum nächsten Monatswechsel in die Simulation. Diagnoseexport: MARKET_COVERAGE und MARKET_COVERAGE_TOTAL.

## Automatisierte Ergebnisse
- 580 UI-Fälle bestanden (58 × zwei Sprachen × fünf Viewports).
- 14 Währungs-Testgruppen und 12 bestehende Modell-Regressionsgruppen bestanden.
- Hofplanung, Verträge, Business-Logik, Diagramm und Speicherung bestanden.
- 53 aktive Waren im erweiterten Testkatalog vollständig mit Literbilanz; nicht aktive Ware ausgeschlossen.
- Gemeinsames Futteräquivalent, Verkauf von 27.000 l, Verbrauch, Rezeptmengen, gekappte Fallback-Referenz, keine zyklische Produktion, Karte ohne Standard-Silage, deaktivierte Produktionsketten, Profil-4- und Profil-5-Replay, neu erkannte Ware und Prognoseisolierung bestanden.
- Lua-Syntax aller Runtime-Skripte geprüft.

## 3 × 100 Jahre
38 Märkte, jeweils 1.200 Monate, gleicher Seed und proportionale regionale Kalibrierung, Wirtschaftsereignisse aktiv, jährliche simulierte Grassilageverkäufe. Historische teure Ereignis-Attributionsrechnungen sind in diesem Langzeittest deaktiviert; die wirtschaftlichen Effekte selbst laufen weiter. Vollprotokoll: docs/audit-0.5.8.2-coverage.txt.

| Region | Grassilage: unbedienter Bedarf (Volumen) | Grassilage: Lager-Preisdruck | Höchste unbediente Bedarfsquote einer Ware |
|---|---:|---:|---:|
| 80 ha | 2,4 % | 0,72–1,31 | 9,4 % (GPS_SILAGE_LEGACY) |
| 320 ha | 2,4 % | 0,72–1,31 | 9,4 % (GPS_SILAGE_LEGACY) |
| 1.280 ha | 2,4 % | 0,72–1,31 | 9,4 % (GPS_SILAGE_LEGACY) |

Über alle 136.800 Warenmonate hinweg bestanden die Bestands-, Mengen- und Rezeptprüfungen. Kein Markt lag in diesem Szenario am Monatsende bei mindestens 95 % Lagerkapazität; Importe und Exporte fanden statt. Die gleichen relativen Ergebnisse sind erwartbar, da die Regionen proportional und mit identischem Seed modelliert werden; keine unabhängigen Kartenmessungen. Die Druckfaktoren sind nicht der gesamte tatsächliche Spielpreis.

## Grenzen / bekannte Performance-Einschränkung
- Keine native Spielabnahme unter LS25 auf Illschwang; keine Multiplayer-Freigabe.
- Wirtschaftliche Spezialwaren ohne nutzbare native Metadaten erhalten bewusst Schätzwerte. Multioutput-/zyklische/unvollständige Rezepte werden nicht als exakte Produktion ausgegeben. SILAGE-Erkennung über FillType-ID; davon abweichende Bezeichnungen erhalten allgemeine Marktdeckung, aber möglicherweise nicht die gemeinsame Futtergruppe.
- Größerer Warengesamtkatalog steigert die Rechenzeit der unveränderten 31-Szenarien-Prognose. Im synthetischen Test mit 113 Waren: ca. 3,35 CPU-Sekunden für sechs Monate und 14,23 CPU-Sekunden für 24 Monate, einmalige Neuberechnung ohne Cache; keine Ingame-Messung. UI kann auf großen Karten merklich warten. Prognoseoptimierung ist offen.

## Spieltest
1. Sicherung des bestehenden Spielstandes anlegen, Mod-ZIP ersetzen.
2. Bestehenden April im alten Modell beenden und in Mai wechseln, falls ein Monatscheckpoint vorhanden ist.
3. Grassilage, Maissilage, Klee-/Luzernesilage und weitere Mod-Güter im Warenmarkt öffnen. Bestand, Zielbestand, Verbrauch, KI-Lieferungen und Warenbilanz sollten in Litern erscheinen.
4. Eine kleine Menge verkaufen und nächsten Spielzeitabschnitt abwarten. Spielerzufluss, Bestand und Preise prüfen.
5. Spielstand speichern und neu laden; Bestände/Verträge vergleichen.
6. Unter Einstellungen den Testbericht exportieren. Bei fehlenden Mengen oder merklichen Ladezeiten die XML-Datei und log.txt sichern; MARKET_COVERAGE_TOTAL zeigt die Abdeckung.
