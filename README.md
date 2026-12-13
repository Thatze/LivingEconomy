# FS25 Living Economy

Projektgrundlage · Version 0.1.2-draft · 13.12.2026

Eine eigenständige, modulare Agrarwirtschaft für den Landwirtschafts-Simulator 25. Dieses Paket enthält ausschließlich Spezifikationen, keine installierbare Mod und keinen Lua-Code.

## Lesereihenfolge

1. [Game Design Document](docs/01_Game_Design_Document.md) – Spielmechanik, Nutzererlebnis, Balancing und Funktionsumfang.
2. [Technische Architekturspezifikation](docs/02_Technische_Architektur.md) – Simulationsmodell, Systemgrenzen, Daten, API und Tests.
3. [Kompatibilitätsstandard](docs/03_Kompatibilitaetsstandard.md) – Zuständigkeiten, Konfliktregeln, externe Mods und Deinstallation.
4. [Entwicklungsroadmap](docs/04_Entwicklungsroadmap.md) – Meilensteine, priorisierte Tickets und Abnahmekriterien.

## Status und verbindliche Leitplanken

- Native Preisübersicht inkl. Diagramm ist ein Pflicht-Gate der ersten spielbaren Version (GDD-17, ADR-14, COMP-15, LE-005/016A); keine irreführende saisonale Prognose bei aktiven LE-Preisen.
- Eigenständige Mod ohne Pflichtabhängigkeiten; andere Mods dürfen die jeweiligen Funktionen vollständig übernehmen.
- Ein zuständiger Anbieter pro veränderbarer Funktion; kein doppelter Preiseffekt und keine fremden Savegame-Mutationen.
- PC, LS25 1.25.1.0 / modDesc 116 als Ziel gemäß bisheriger Projektabsprache, noch nicht praktisch verifiziert.
- Deutsch und Englisch; Multiplayer-Architektur von Anfang an, Multiplayer-Freigabe erst nach Tests.
- Werte und Zielbudgets sind initiale Designparameter, keine gemessenen Spielwerte. Externe Schnittstellen und Lizenzen müssen versionsbezogen überprüft werden.

Die Dokumente verwenden stabile IDs: GDD-* für Spielanforderungen, ADR-* für Architekturentscheidungen, COMP-* für Kompatibilität, LE-* für Umsetzungstickets. Änderungen an Grundentscheidungen werden dokumentiert, bevor sie umgesetzt werden. Bei Widersprüchen entscheidet für Spielmechanik das GDD, für technische Details die Architektur, für Mod-Überschneidungen der Kompatibilitätsstandard. Die Roadmap bestimmt den Lieferumfang, nicht die fachliche Semantik.

## Referenzen (abgerufen 13.12.2026)

- GIANTS Developer Network, [FS25 Lua-Dokumentation](https://gdn.giants-software.com/documentation.php), [SellingStation, Script v1.20.0.0](https://gdn.giants-software.com/documentation_scripting_fs25.php?category=1&class=109&version=script). Enthält native Preis-Dynamik und Persistenz; kein Nachweis für Patch 1.25.1.0.
- GIANTS Developer Network, [InGameMenuPricesFrame](https://gdn.giants-software.com/documentation_print.php?category=70&class=3416&version=engine) (GUI-Integrationskandidat; genaue Methoden auf Zielpatch unbestätigt).
- [Dynamic Market – ModHub](https://www.farming-simulator.com/mod.php?mod_id=366174&title=fs2025), [Repository](https://github.com/Nalathan01/FS_Dynamic_Market).
- [Market Dynamics](https://github.com/Realistic-Farming/FS25_MarketDynamics).
- [Global Market Forces](https://github.com/jason-code-repo/FS25_GlobalMarketForces).
- [Random World Events](https://github.com/Realistic-Farming/FS25_RandomWorldEvents).
- [Milk Contract](https://github.com/Shin-Jin-Jin/MilkContract_FS25).
- [Farmland Market](https://github.com/rittermod/FS25_FarmlandMarket).
- [UsedPlus](https://github.com/Seamforge/FS25_UsedPlus).
- [Economic Inflation System](https://www.kingmods.net/en/fs25/mods/79324/economic-inflation-system).
- [Economy Tuner](https://github.com/xtcg/FS25_EconomyTuner) (Kandidat für Integrationsprüfung).
- [Realistic Fuel Costs](https://www.kingmods.net/en/fs25/mods/77178/realistic-fuel-costs).

Die Referenzen beschreiben Vorbilder und Prüfkandidaten, keine bestätigte gegenseitige Kompatibilität. Kein fremder Code oder Asset wurde in dieses Paket übernommen.

## Systemaudit 0.1.2

[05 – LS25-Systemaudit und Integrationsrisiken](docs/05_Systemaudit.md) ergänzt die vier Spezifikationen. Er enthält dokumentierte Engine-Hinweise, Konfliktprofile und P0-Prüfungen. Kein Code und keine Laufzeittests; Zielpatch weiterhin unbestätigt. Bank, Leasing, Besitz, Tiergesundheit und Förderverwaltung werden nicht neu implementiert, sondern bleiben native oder externe Zuständigkeiten. Das Audit präzisiert ältere, weiter gefasste Erweiterungsoptionen.
