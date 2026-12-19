# Living Economy 0.5.8.0 – Entwicklungs- und Langzeittest

## Versuchsaufbau

Zuerst wurde der unveränderte Quellstand 0.5.7.7 mit dem tatsächlichen Lua-Modell (LiveMarket, WorldMarket, MarketContracts) getestet. Anschließend wurden die neuen Funktionen eingebaut und die Modelltests wiederholt. Pro Versionsstand wurden 3 Regionen je 1.200 Monate (100 Jahre) mit 12 Modellintervallen pro Monat simuliert: 80 ha (Seed 921), 320 ha (Seed 119) und 1.280 ha plus Multifruit (Seed 2718). Das entspricht pro Versionsstand 43.200 Intervallen bzw. 300 simulierten Wirtschaftsjahren. Die Testregionen sind synthetisch und keine realen LS25-Karten. Die Verkaufsstation, Referenzpreise, Feldflächen und Spielerlieferungen sind simulierte Eingaben. Die Originaldaten, Skripte und Seeds liegen bei. Die große Baseline wurde nach Korrektur des Zeitpunkts der Schockinjektion erneut auf dem unveränderten Runtime-Quellstand ausgeführt; die korrigierte Baseline ist für den Vergleich der großen Region maßgeblich.

## Ergebnisse zu den acht Fragestellungen

1. **Preise:** 0.5.8.0: beobachtete Preisindizes zwischen 64,5 % und 147,8 % des synthetischen Referenzpreises; erste vs. letzte Dekade je Ware etwa -13,0 % bis +8,5 %. Keine unendliche Inflation, kein Preiszusammenbruch im getesteten Modell. Preisgrenzen sind allerdings Teil des Modells; nominale LS25-Preise und externe Wirtschaftsdaten wurden nicht kalibriert.

2. **Knappheit und Überschuss:** Knappheit ist hier ein Monat mit mehr als 5 % nicht gedeckter Nachfrage.
   
   | Region | Milch 0.5.7.7 | Milch 0.5.8.0 | Kuchen 0.5.7.7 | Kuchen 0.5.8.0 |
   |---|---:|---:|---:|---:|
   | 80 ha | 18,6 % | 8,8 % | 12,7 % | 0,0 % |
   | 320 ha | 18,0 % | 5,3 % | 10,7 % | 0,0 % |
   | 1.280 ha + Multifruit | 92,0 % | 13,6 % | 57,8 % | 0,0 % |
   
   In der großen Region sank der ungedeckte Milchbedarf von 17,3 % auf 3,5 % der Gesamtmenge; längste zusammenhängende Knappheit von 117 auf 6 Monate. Weiterhin reale Engpässe: Heu 15,9 % der Monate in der großen Region, Weizen 16,1 % in der kleinen Region. In keiner der gemessenen Regionen endeten Modellmonate bei mindestens 95 % des Handelslagermaximums. Das schließt Überschüsse nicht aus: massive Haferlieferungen verursachten in der großen Region Exporte von 39,6 % des modellierten Haferbedarfs. Die importierte Milch entsprach dort 2,9 % des Bedarfs. Importe pro Intervall sind grundsätzlich auf 28 % des geplanten Bedarfs begrenzt; gezielte Überschussexporte auf 10 %, zusätzlich zum bereits vorhandenen Überlauf.

3. **Vertragsmengen:** exemplarisch Hafer (monatliche Angebote, einmal je Jahr abgerufen):
   
   | Region | Durchschnitt 0.5.8.0 | Maximaler einzelner Auftrag |
   |---|---:|---:|
   | 80 ha | 16.928 l | 84.000 l |
   | 320 ha | 29.108 l | 144.000 l |
   | 1.280 ha + Multifruit | 25.649 l | 144.000 l |
   
   Die mittlere Karte bietet größere Lose als die kleine; die größte wächst nicht proportional, da unterschiedliche Fruchtanteile und kommerzielle Losobergrenzen greifen. Nicht bewiesen ist eine ideale Skalierung für jede Multifruit- oder XXL-Karte. Es gibt weiterhin kleinere und größere, über die Hofgröße hinausgehende Aufträge.

4. **Virtuelle Landwirtschaft:** Im isolierten Gegenversuch mit hohem Weizenpreis und niedrigem Gerstenpreis wurde die Modellfläche für Weizen um 14,5 % erhöht und die Gerstenfläche um 12,5 % reduziert. Die Gesamtfläche bleibt erhalten. Der neue geglättete Preistrend verhindert übermäßige Reaktionen auf einen einzelnen Monat. Im großen 100-Jahres-Lauf schwankte der Weizenflächenfaktor zwischen 0,976 und 1,051. Das Modell reagiert damit bewusst langsam; stärkere mehrjährige Anreize auf weiteren Multifruit-Karten sind noch zu testen.

5. **Krisen:** 20 kontrollierte Modellpaare mit identischem Seed, ohne bzw. mit einem zusätzlichen Weizen-Ernteschock. In 20/20 Fällen messbarer Produktionsrückgang. In 20/20 Fällen anschließend innerhalb von zwölf Monaten wieder Preisabweichung höchstens 10 % gegenüber Kontrolllauf und maximal 5 % ungedeckter Bedarf; längste gemessene Erholung neun Monate. Durchschnittliche maximale Preisabweichung während der beobachteten Phase: 28,6 %. Kein Nachweis für alle Krisentypen.

6. **Prognosen:** In der mittleren Region wurden 20 Stichtage für Weizen mit Horizonten 1/3/6 Monate geprüft (60 Vorhersagen). Baseline: 83,3 % im Modellband, mittlerer absoluter prozentualer Fehler 3,3 %, naive Preisfortschreibung 4,8 %. Neue Version: 80,0 % im Band, Fehler 3,1 %, naive Fortschreibung 5,5 %. Prognosen waren in dieser Stichprobe besser als der unveränderte Preis. Kein Nachweis einer allgemeinen Trefferquote für jede Ware und jedes Ereignis.

7. **Geschäftsmodelle:** Die 320-ha-Simulation ergab verschiedene positive illustrative direkte Deckungsbeiträge. Mit nominalen Modell-Erträgen und provisorischen direkten Kosten je ha: Weizen ungefähr 6.708, Hafer 4.529, Raps 8.340, Kartoffeln 15.784 Geldeinheiten/ha zum mittleren Modellpreis. Nicht enthalten: Pacht, Maschinen, Arbeit, Lagerkosten, Nebenprodukte, Produktionsketten-Risiko. Daher keine Aussage über den tatsächlichen Nettogewinn oder perfekte Spielbalance. Kartoffeln haben weiterhin einen höheren simulierten Roherlös; Auslastung und Kosten realer Spezialtechnik müssen im Spiel geprüft werden. Unternehmensmargen sind normalisierte Simulationsgrößen, keine echte Euro-Buchhaltung.

8. **Ausnutzung:** Im großen Stresstest wurden über die 100 Jahre 80.312.558 l zusätzliche Hafer-Spielerverkäufe verbucht (synthetische Eingabe). Wiederholte Annahme desselben Angebots und doppelte Abrechnung wurden in 100 Fällen jeweils blockiert. Alle geprüften Handels-, Produktions-, Direktverbrauchs- und Rezeptbilanzen sind aufgegangen. Preisrückgang und Abfluss zeigen die Reaktion des simulierten Marktes. Neue Tests bestätigen außerdem, dass Raten nicht doppelt gebucht werden, bereits veröffentlichte Preise fest bleiben, Rahmenverträge nur nach Mindestmenge straffrei abgerechnet werden können und der Treuebonus begrenzt bleibt. Native Verkaufs-/Abwicklungsschnittstellen und sehr hohe Volumina auf echter Karte müssen zusätzlich geprüft werden.

## Neue Version – technische Abnahme

- 12 bestehende Runtime-Auditgruppen; 7 Währungs-Testgruppen je Sprache.
- Neuer gezielter Farm-/Vertrags-/Speicher-/Prognose-/Kapazitätstest PASS.
- 39 UI-Szenarien in je 5 Viewportvarianten und 2 Sprachen = 390 Renderer-Mock-Prüfungen. Einschließlich der neuen sechs Hof-Unterbereiche und zusätzlicher Anbauplanung. Alle ohne nachgewiesene Überlappungen/Clipping im Mock. Keine echte GIANTS-Engine.
- Alle Lua-Quelldateien syntaktisch überprüft, ZIP-Struktur und CRC überprüft.
- Unternehmen können wachsen und schrumpfen, aber das saisonale Kapazitätsmodell ist weiterhin ein Balancing-Thema. Im großen Endzustand lag das Milchunternehmen bei 130 % Kapazität und aktuell 19 % Auslastung (ein einzelner Monat; nicht annualisierte Auslastung). Die Durchschnittsauslastung und der Kapazitätspfad sollen unter weiteren Seeds geprüft werden.
- Alte bereits begonnene Live-Monate werden mit der bisherigen Berechnung rekonstruiert; Geschäftsmodell aktiviert sich automatisch zum nächsten Monat. Ein neues Spiel startet automatisch.
- Multiplayer und andere Mod-Kompatibilitäten vertagt.

## Native Abnahme (ausstehend)

1. Spielstand sichern, alte ZIP aus Mods entfernen, neue FS25_LivingEconomy.zip unverändert ablegen.
2. Bestehenden Illschwang-Spielstand laden; Wirtschaft muss ohne Konsolenbefehl aktiv sein. Hof-Menü öffnen; Feldfläche, Frucht, Erntepotenzial, erkannte Lager und reservierte Bestände vergleichen.
3. Anbauplan setzen, Zielpreis sowie beobachtete Ware aktivieren. Speichern und neu laden; Werte dürfen nicht verloren gehen.
4. Ratenvertrag wählen, erste vollständige Rate abladen, Geldbetrag prüfen. Erneut Menü öffnen, speichern und reloaden: keine zweite Auszahlung. Abschluss nach letzter Lieferung manuell abrechnen.
5. Rahmenvertrag wählen, Mindestmenge abladen und trotz offener optionaler Menge abrechnen. Kein Strafabzug und keine nochmalige Auszahlung. Bei Unterschreiten der Mindestmenge ist normale Kündigungs-/Ausfallstrafe möglich.
6. Mehrere Aufträge desselben Unternehmens erfüllen und neue Angebote beobachten. Ab drei Abschlüssen kann ein positiver Bonus erscheinen. Alte Festpreise müssen gleich bleiben.
7. Einige Monate weiterspielen: Unternehmen, angekündigte Kapazitäten, zukünftige Beschaffung, Import-/Exportmenge der Monatsbilanz, Preisbenachrichtigungen und Lieferfenster beobachten.
8. Deutsch und Englisch prüfen. Native Versionen, insbesondere 1.26, sind nicht erneut im Spiel geprüft; bei Fehlern Export des Testberichts und log.txt sichern.
