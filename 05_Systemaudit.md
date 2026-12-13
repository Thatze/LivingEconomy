# LS25-Systemaudit – vor Implementierung

**Version 0.1.2-draft · 13.12.2026 · Desktop-Recherche und Spezifikationsprüfung, kein Spieltest**

## Befunde und Prüfmatrix

| Risiko | Befund / Prüfauftrag | Entscheidung |
|---|---|---|
| P0 Preisfaktoren | GIANTS dokumentiert PricingDynamics, priceScale, litersForFullPriceDrop und fullPriceRecoverHours. Saison, Schwierigkeit, Nachfrage und native Sättigung isolieren. | Native lokale Dynamik behalten; nur getestete Komponenten ersetzen. |
| P0 Direktverkauf | ProductionPoint kennt DIRECT_SELL und AUTO_DELIVER. Exakte Preisquelle und Gebühren im Zielpatch unbekannt. | Verkauf einmal, Verteilung kein Verkauf; keine pauschale Zusatzbuchung. |
| P0 Preis-Cache | Stationspreise können getrennt von EconomyManager liegen; Community-Hinweise sind keine Patch-Garantie. | Kontrollierter Aufrufgraph, Cache-Invalidierung und Baseline ohne LE-Rückkopplung. |
| P0 Bonus | Precision Farming nutzt hofbezogene Umweltwertung; genaue Auszahlungsreihenfolge testen. | Marktquote und Hofquote trennen. |
| P0 Missionen | Better Contracts liest Stationspreise; Änderungen können indirekt Vertragswerte beeinflussen. | Belohnung, Strafzahlung, Überschuss, Feldrabatt und Eigentum separat testen. |
| P0 Bank | Native Kredite und externe Kreditersatzsysteme existieren. | Keine eigene Bank in 1.0; Zinsdaten optional. |
| P0 Mengen/Einheiten | Ballen, Paletten, Tierstücke, Holz, Energie und Liter sind nicht austauschbar. | Positivliste verifizierter Pfade; übrige unverändert. |
| P0 Kauf-/Verkauf-Arbitrage | Paletten, Bigbags, Flüssigkeiten und Spezialprodukte können kauf- und verkaufbar sein. | Kauf-/Verkaufspreis und Transaktionskosten prüfen; keine neu erzeugte triviale unbeschränkte Arbitrage durch LE. |
| P0 Weltzustand | Wetter, Erträge, Tiergesundheit und Produktion haben eigene Spielsysteme. | Ereignisse betreffen zunächst virtuelle Branchen; keine physischen Eingriffe. |
| P0 Zeit | Schlafen, Zeitraffer, Tage/Monat, saisonales Wachstum aus/ein, feste Saisonansicht. | Normierte Wirtschaftsuhr unabhängig von Grafikmonat; keine Tickverluste oder kostenlose Reload-Resets. |
| P0 Spielstand | IDs, Mod-Reihenfolge, mehrfaches Laden, entfernte Stationen und Provider. | Eigener Save, Migrations- und Fallbacktests; kein blindes Zurückschreiben fremder Hooks. |
| P0 Karten | Mod-FillTypes, ausgeblendete/nicht handelbare Waren, Sonderpreise, kostenlose Waren und Stationen. | Nur tatsächlich handelbare Ware mit gültigem Basispreis; keine erfundenen Preise; stationsbezogene IDs. |
| P0 Multiplayer | Gemeinschaftlicher Markt, private Hofboni/Verträge, gleichzeitige Verkäufe. | Serverautorität, Rechte, Join/Rejoin; keine MP-Freigabe ohne Test. |
| P1 Statistik | Engine-Finanzen und weitere Analysemods können verschiedene Zeitfenster/Kostenarten nutzen. | Read-only, Umsätze vs. Gewinne vs. geschätzte Opportunitätswerte klar unterscheiden. |
| P1 Shop | Gebrauchtmarkt, Leasing, Kaufpreise, Helfer-Autokauf, Betriebskosten und Reparatur existieren. | Native Funktionen erhalten; optionale Adapter je Kaufpfad. |
| P1 Nachrichten | Externe Preis- und Ereignisprovider können eigene Ursachen/Prognosen haben. | News nur bestätigte Wirkung zuschreiben; Gerücht/Prognose klar trennen. |
| P1 Endlosspiel | Inflationsdrift, hohe Korrelation, Krisenketten, langanhaltende Unrentabilität. | 100-Jahre-Harness, Preis-/Bestandsinvarianten und Kalibrierung pro Profil. |

## Minimaler Testplan auf LS25 1.25.1.0

1. Kopierter Testspielstand ohne Fremdmods, identische Mengen/Stationen/Wirtschaftsschwierigkeit; native Preise, Erlöse, Gebühren und zeitliche Erholung aufzeichnen. Preisabfragen dürfen keinen Zustand verändern.
2. Dieselben Daten mit rein lesender Probe, danach erst mit LE-Overlay. Mengen 1/1000/10000 l, Teilannahme, verschiedene Stationen und Preiswechsel während Entladung. Keine zweite Auszahlung. Vergleich mit deaktiviertem LE.
3. Native Preis-UI, Saisonfenster, HUD/Tooltip und Produktionsdirektverkauf kontrollieren; Nicht-Liter-Einheiten und unbekannte Werte getrennt kennzeichnen.
4. Zwei Höfe mit verschiedenen Umweltboni; Precision Farming an/aus. Mission aktiv/abgeschlossen, gekaufte Ware, Eigenware, Produktionsverteilung. Bei nicht auflösbarer Herkunft kein Vertragswriter.
5. Modkarte mit Multifrüchten, versteckten FillTypes, neue/abgerissene Station; 1/3/28 Tage pro Monat soweit unterstützt, Schlafen, schnelles Vorspulen, Save/Reload, deaktivierte Saison, zweiter Save in derselben Spielsitzung.
6. Paarweise Konflikttests der COMP-Matrix und repräsentative Kombination (Preis + Bank + Tier + Aufträge + GUI). Technische IDs, Modversionen, Ladefolge, Log und Pass-through je Scope dokumentieren. Dedicated Server separat.

## Referenzen

- [GIANTS FS25 LuaDoc, Script v1.20.0.0](https://gdn.giants-software.com/documentation_scripting_fs25.php) – älter als Zielpatch; [SellingStation](https://gdn.giants-software.com/documentation_scripting_fs25.php?category=1&class=109&version=script), [ProductionPoint](https://gdn.giants-software.com/documentation_scripting_fs25.php?category=1&class=102&version=script), [Preisabfrage-Beispiel](https://gdn.giants-software.com/documentation_scripting_fs25.php?category=78&class=762&version=engine).
- [Bank And Credit](https://github.com/Squallqt/FS25_BankCredit), [Enhanced Loan System](https://www.farming-simulator.com/mod.php?mod_id=314906), [UsedPlus](https://github.com/Seamforge/FS25_UsedPlus).
- [Precision Farming](https://www.farming-simulator.com/mod.php?mod_id=318936&title=fs2025), [Umweltwert (Community-Wiki)](https://farmingsimulator.wiki.gg/wiki/Precision_Farming/Environmental_Score).
- [Better Contracts](https://github.com/Mmtrx/FS25_BetterContracts), [Red Tape](https://github.com/sprkem/FS25_RedTape), [Government Subsidy](https://www.farming-simulator.com/mod.php?mod_id=301283), [Realistic Livestock](https://github.com/Arrow-kb/FS25_RealisticLivestock).
- [Farm Economy](https://www.farming-simulator.com/mod.php?mod_id=373552), [Economy Tuner](https://github.com/xtcg/FS25_EconomyTuner), [Realistic Market Demand](https://github.com/HLLMR-VENTURES/FS25_RealisticMarketDemand), [Market Price Helper](https://www.farming-simulator.com/mod.php?mod_id=362332&title=fs2025), [Price Alert](https://www.farming-simulator.com/mod.php?mod_id=361618&title=fs2025), [Market Dynamics Releases](https://github.com/Realistic-Farming/FS25_MarketDynamics/releases).

Keine Quelle ersetzt Tests am tatsächlichen Zielpatch. Externe Mods sind Prüfkandidaten, keine bestätigten Integrationen. Keine Fremdcode-Übernahme. Das Audit ergänzt die bisherigen Spezifikationen und die dortigen IDs; es ist keine Implementierungsfreigabe.
