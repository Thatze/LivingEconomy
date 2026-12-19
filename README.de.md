# Living Economy – v0.5.8.3 (öffentliche Alpha)

Wirtschaftserweiterung für den Landwirtschafts-Simulator 25. Ausgerichtet auf LS25 1.25.1.0 und 1.26.0.0 (modDesc 116), PC-Einzelspieler. Die bisherige Spielabnahme erfolgte mit älteren Entwicklungsständen unter 1.25.1.0; der Ingame-Test unter 1.26.0.0 steht noch aus. Die Währung folgt automatisch der Spieleinstellung (Euro, US-Dollar oder Pfund). Werte der Simulation und tatsächliche Buchungen bleiben unverändert. Öffentliche Alpha; ausschließlich auf gesicherten Testspielständen verwenden. Keine allgemeine ModHub-, Multiplayer- oder Modkompatibilitätsfreigabe. [English](README.md).

## Neu in 0.5.8.3 – Zuglieferungen, Unternehmensneugründungen und Prognosen

- Zugexporte werden beim bestätigten nativen Verkauf einem passenden Vertrag zugeordnet, z. B. auf Zielonka nach Erlengrat. Einlagerung im Bahnsilo oder Beladung des Zuges ist noch keine Lieferung. LS25-Lieferaufträge haben Vorrang. Die native Spielabnahme steht aus.
- Virtuelle Produktionssektoren können nach zwölf wirtschaftlich tragfähigen Monaten mit Absatzbedarf und ohne akute Rohstoffunterversorgung je einen weiteren Betrieb anziehen. Die Eröffnung erfolgt sechs Monate nach Ankündigung. Die zusätzlichen 20 % nominaler Sektorkapazität nutzen dieselben bilanzierten Warenströme und Beschaffungsbudgets. Eigener Auftraggeber, Vertrauen und Aufträge; unter Mein Hof / Unternehmen erscheinen Gründungs-/Eröffnungsdaten. Ankündigung und Eröffnung werden im Spiel gemeldet. Keine separate physische Anlage oder einzelbetriebliche Lager-/Kontensimulation.
- Menüprognosen und Rentabilität werden in kleinen fortsetzbaren Schritten berechnet; beim Wechsel von 6 auf 12 oder 24 Monate werden abgeschlossene Szenarien weitergeführt statt wiederholt. 31 Live-Szenarien bleiben erhalten. Monatliche Auftrags- bzw. Nachrichtenberechnungen können weiterhin kurz blockieren; native Performance noch nicht gemessen.
- Alle Änderungen aus 0.5.8.2 einschließlich vollständiger Mengenwirtschaft für erkannte handelbare Waren bleiben enthalten.

## Neu in 0.5.8.2 – Mengenwirtschaft für Mod-Waren

- Jede von Living Economy erkannte, verkäufliche und in der Preisliste sichtbare Ware erhält bei vollständig aktivierter Live-Wirtschaft eine regionale Literbilanz. Betriebsmittel, unsichtbare FillTypes und nicht handelbare Güter bleiben absichtlich ausgenommen.
- Native Erträge, Kalender und physisch modellierbare Rezepte haben Vorrang. Nicht angebundene Märkte erhalten gekennzeichnete Schätzwerte; die Summe der zusätzlichen Referenzen ist auf 30 % des regionalen Weizenumsatzes begrenzt (je Ware maximal 4 %). Solche Güter gelten nicht als exakt nachgebildete Kartenproduktionen.
- Silagearten mit SILAGE im internen FillType-Namen teilen sich einen gemeinsamen Futterpool. Das gilt auch für Karten ohne klassische SILAGE. Die geschätzte Milchwirtschaft kann zwischen mehreren Silagearten wechseln. Die tatsächlichen Fütterungsregeln und Rezepturen von LS25 werden nicht verändert.
- Bestehende Spielstände mit einem begonnenen Monat laufen zunächst im bisherigen Modell weiter. Ab dem nächsten Monatswechsel greift Profil 5. Der Diagnoseexport enthält MARKET_COVERAGE pro Ware mit Modell, Monatsreferenz, Bestand und Ziel.
- Sehr große Warenkataloge können längere Prognoseberechnungen verursachen. Die tatsächlichen Mengen sind regionale Modellwerte, keine Messung realer Kartenlager.

## Neu in 0.5.8.1 – Hofnavigation und Feldzuordnung

- Bestände öffnen standardmäßig mit tatsächlich erkanntem positivem Ist-Bestand. Suche nach lokalisiertem Warennamen oder ID, Filter für freie, gebundene, leere, unbekannte Vorräte und Erntepotenzial sowie Sortierung nach Name und Mengen.
- Eigene Felder und Anbauplanung erhalten separate Such-, Filter- und Sortierfunktionen. Über **Feld zuweisen** lässt sich ein eigenes Feld einer geplanten Frucht zuordnen. Mehrere Felder können nacheinander ausgewählt werden. Die erneute Auswahl entfernt das Feld; eine Zuweisung zu einer anderen Frucht ersetzt die bisherige Zuordnung. Flächen werden aus den erkannten Feldgrößen automatisch summiert.
- Zuordnungen werden gespeichert. Nur erkannte eigene Felder mit eindeutiger stabiler ID zählen. Nicht mehr erkannte oder verkaufte Felder werden nicht eingerechnet; die Zuordnung bleibt für eine mögliche Wiedererkennung gespeichert. Manuelle Altflächen bleiben bis zur ersten Feldzuweisung der betreffenden Frucht erhalten und werden dann ersetzt; sie sind auch separat löschbar.
- Rentabilität erhält Suche, Filter nach angebauten/geplanten Früchten, Vorräten, positivem Deckungsbeitrag oder verfügbaren Preisen sowie Sortierung nach Deckungsbeitrag, Erlös, Prognosepreis, Ertrag, direkten Kosten und Name. Ohne aktivierte Marktprognosen wird der aktuelle Marktpreis verwendet.
- Alarme erhalten eigene Suche, Statusfilter und Sortierung.
- Reine Planungs- und Navigationsänderungen: keine tatsächlichen Feldarbeiten, Lager-, Vertrags- oder Preisänderungen.

## Neu in 0.5.8.0 – Hofplanung und regionale Unternehmen

- **Mein Hof:** erkannte eigene Felder und Lager, nominales Erntepotenzial, offene Vertragsmengen, geschätzte freie Vorräte, manuelle Anbauplanung, Lieferkalender und Deckungsbeitragsschätzung. Die Planung verändert keine realen Felder.
- **Geschäftsbeziehungen:** erfolgreiche Vertragsabschlüsse erhöhen das Vertrauen virtueller Auftraggeber. Nach mindestens drei erfüllten Verträgen gibt positives Vertrauen bis zu 8 % Treuebonus auf neu veröffentlichte Festpreise. Bestehende Angebote und angenommene Verträge ändern ihren Preis nicht.
- **Raten- und Rahmenverträge:** vollständig erfüllte Monatsraten werden automatisch gebucht; die letzte Rate wird bei der manuellen Abrechnung berücksichtigt. Ausgewählte Ernte-Rahmenverträge haben eine Mindestmenge von 60 % der Höchstmenge. Nach Erreichen der Mindestmenge ist eine Abrechnung möglich; Vertragsstrafen beziehen sich auf die fehlende Mindestmenge.
- **Regionales Unternehmenswachstum:** virtuelle Produzenten verfolgen einen normierten operativen Ertrag, Auslastung und Kapital. Anhaltender Erfolg kann die Kapazität erhöhen, anhaltend schwache Auslastung und Erträge können sie reduzieren. Änderungen werden sechs Monate im Voraus angekündigt und können zukünftige Beschaffungsaufträge aus bereits vorhandenem Auftragsbudget erzeugen.
- **Überregionaler Handel:** begrenzte Importe bei Versorgungsengpässen, kontrollierte Exporte bei Überschuss. Warenströme bleiben bilanziert; die Monatsbilanz zeigt Importe und Exporte.
- **Alarme:** Nachrichten beobachteter Waren, Preisziele, Liefererinnerungen und Ratenauszahlungen als Spielbenachrichtigungen.
- **Virtuelle Anbauplanung:** längerfristiger geglätteter Preistrend zusätzlich zum aktuellen Preis.
- **Spielstände:** Planungen, Preisziele, Firmenzustände und ausgezahlte Raten werden gespeichert. Beim Update inmitten eines bereits begonnenen Altversionsmonats startet die neue physische Wirtschaftslogik automatisch zum nächsten Monatswechsel. Spielstand vorher sichern.

Die Oberfläche bleibt im bisherigen 0.5.7.7-Design und besitzt nun acht Hauptbereiche; „Verträge“ und „Mein Hof“ stehen vor den Einstellungen. Beide Sprachen sind in derselben ZIP enthalten. Ertrags- und Kostenschätzungen sind indikativ: unbekannte Lager, lose Ballen und Fahrzeuge werden nicht vollständig erfasst; Pacht, Maschinen und Arbeitskosten sind nicht enthalten. Firmenausbau betrifft keine realen Kartenproduktionen.

Die synthetischen 100-Jahres-Tests und Renderer-Mocks liegen dem Quellcode bei; native Spielabnahme bleibt erforderlich. Multiplayer und andere Mod-Kompatibilitäten sind zurückgestellt.

## Was macht Living Economy?

- Dynamische Marktpreise mit Angebot, Nachfrage, Lagerbeständen, saisonalen Ernten und erfassten Spielerverkäufen.
- Regionale virtuelle Landwirtschaft, Hof- und Handelslager, KI-Angebot und Beschaffung, Verbrauch, dynamische Reserven und angepasste Anbauentscheidung.
- Unterstützte Produktionsketten mit modellierten physischen Warenströmen, Rohstoffkosten, Futterbedarf und Engpässen. Nicht vollständig modellierte Waren können weiterhin Preisindizes verwenden.
- Nachrichten, Marktanalysen und Gerüchte, Ereignisse und Prognosen mit Unsicherheitsband (6, 12, 24 Monate).
- Agrarmarkt mit Preisübersicht, Warenbilanzen, Landwirtschaft, Industrie, Planung, Verträgen und Einstellungen.
- Lieferverträge mit Festpreisen, Lieferfenstern, Mengenklassen, Teillieferungen, automatischer Zuordnung, Abschluss, Auszahlung, Vertragsstrafen und Geschäftsbeziehungen. Je nach Bedarf auch 6- oder 12-Monatsangebote für kontinuierlich erzeugbare Waren.
- Dynamische Erkennung geeigneter zusätzlicher handelbarer Fruchtsorten und nativer Rezepte; eigene Märkte für unterstützte Multifruits. Kartenkalibrierung anhand verfügbarer Feldflächen, Fruchtdaten und Ertragsreferenzen.
- Manuelle und automatische Zielmarkierung bei eindeutig erkennbarer Verkaufsstation.

Endprodukte unterstützter Warenketten werden im Modell tatsächlich von virtuellen Kunden gekauft und verbraucht. Die wirtschaftlichen Größen sind modelliert. Virtuelle Lager, Landwirte und Unternehmen sind keine einzelnen simulierten Fahrzeuge, echten Höfe oder realen Fabriklager. Die Mod verändert nicht eigenständig echte Felder, Tiere oder Fabrikrezepte.

## Installation und erste Aktivierung

1. LS25 beenden. Den vollständigen Spielstand sichern und auf einer separaten Kopie testen.
2. Die Datei `FS25_LivingEconomy.zip` unverändert in `Dokumente/My Games/FarmingSimulator2025/mods` legen (nicht entpacken). Doppelte bzw. umbenannte Living-Economy-ZIP-Dateien entfernen; alte ZIP bei Bedarf außerhalb des Mods-Ordners sichern.
3. Mod bei der Auswahl der Testspielstand-Mods aktivieren; eine vorhandene Living-Economy-DevProbe deaktiviert lassen.
4. Spielstand laden. Beim erstmaligen Einsatz ohne vorhandene Living-Economy-Speicherdatei startet die vollständige Wirtschaft automatisch, sobald Spielstandpfad, Marktmenü und Verkaufsstellen bereitstehen. Kein Konsolenbefehl, keine Entwicklerkonsole und keine Aktivierung einzelner Wirtschaftsoptionen notwendig. Bei Updates werden gespeicherte Einstellungen (auch bewusst deaktivierte Module), Marktverläufe und laufende Verträge beibehalten, nicht neu initialisiert. Ein alter deaktivierter Living-Economy-Zustand bleibt ebenfalls deaktiviert.
5. Den Agrarmarkt im Spielmenü öffnen. Neue Warenmärkte auf einem bereits laufenden Spielstand erscheinen gegebenenfalls erst beim nächsten Monatswechsel.
6. Bei einer Aktivierungssperre oder einem Abrechnungsfehler keine weiteren Lieferungen erzwingen. `log.txt` und den Diagnoseexport sichern und den Zustand prüfen lassen.

## Sprache

Dieselbe Mod-ZIP enthält Deutsch und Englisch. Die Mod verwendet beim Spielstart die LS25-Sprache; bei anderen eingestellten Sprachen wird Englisch verwendet. Nach einer Änderung der Spielsprache das Spiel neu starten. Menüs, Nachrichtenartikel, Vertragsbezeichnungen, fiktive Auftraggeber, Bedienmeldungen und Zahlen-/Datumsformate sind lokalisiert. Kartenabhängige Verkaufsstellennamen und Warenbezeichnungen liefert weiterhin LS25 bzw. die Karte. Interne Käufer- und Vertrags-IDs werden nicht übersetzt. Beim Wechsel der Spielsprache eines bestehenden Spielstands vorher sichern und offene Lieferziele prüfen, weil manche Karten Verkaufsstellen sprachabhängig benennen.

## Lieferverträge und persistenter Auftragsmarkt

Im Agrarmarkt unter Verträge erscheint ein regionales Angebotssystem. Die Angebote existieren unabhängig von eigenen Feldern, laufenden Produktionen und erkannten Lagerständen. Jedes Angebot erhält eine feste ID, einen fiktiven Auftraggeber, eine echte Abgabestelle, Festpreis, Menge, Annahmefrist und Lieferfenster. Neue reguläre Angebote werden beim Monatswechsel veröffentlicht und gültige ältere bleiben erhalten. Nach Verkauf, Annahme oder Laden werden sie nicht neu ausgewürfelt. Ein Teil der offenen Angebote wird durch virtuelle Mitbewerber übernommen (deterministisch; keine zusätzliche physische Warenbuchung). Annahmefrist und Lieferfrist sind getrennt. Preis und Menge ändern sich nach Annahme nicht.

| Typ | Zweck und Lieferzeit | Warenweg |
| --- | --- | --- |
| Erntevorkontrakt | Nächste getrennte Erntesaison der Ware, 2–3 Monate Annahmefrist; bei ganzjähriger Ernte ab Folgemonat | Handel oder Industrie |
| Lager-/Beschaffungsauftrag | Regulärer Bedarf, aktueller und nächster Monat | Handelslager |
| Privat-/Gewerbeauftrag | Unregelmäßiger Kleinbedarf auch bei gesunden Lagerbeständen, aktueller und nächster Monat | Direktverbrauch |
| Eilauftrag | Akute, tatsächliche Knappheit, sofort; bei spätem Auftreten auch Folgemonat | Handelslager |
| Liefervereinbarung | 6 oder 12 Monate bei kontinuierlichen Waren, gleiche Monatsraten | Industrie oder Direktverbrauch |

Saisonale Erntevorkontrakte nutzen Kartenerntekalender, soweit verfügbar, sonst den Modellkalender. Für Heu, Silage, Tierprodukte und Verarbeitungsprodukte gelten flexible Zeitfenster. Reguläre Beschaffungsaufträge und private Aufträge dürfen auch außerhalb der Erntesaison aus Vorräten erfüllt werden. Ein Festpreis kann später über **oder unter** dem Marktpreis liegen. Jedes regionale und überregionale Angebot erhält einen eigenen, einmaligen Preis-Roll auf den effektiven Preis der Abgabestelle bei Veröffentlichung:

| Vertragsart | Korridor gegenüber dem damaligen Marktpreis |
| --- | --- |
| Erntevorkontrakt | −10 % bis +20 %; Prognose beeinflusst die Verteilung, sofern verfügbar |
| Lager-/Beschaffung | 0 % bis +20 %; Gleichstand ist möglich, hohe Aufschläge sind seltener |
| Privat/Gewerbe | +2 % bis +20 % |
| Eilauftrag | +10 % bis +20 %; tatsächliche Engpassstärke beeinflusst den Aufschlag |
| Liefervereinbarung | −5 % bis +15 %; Preisstabilität über 6 oder 12 Monate |

Die Preisbereiche überschneiden sich bewusst: Ein guter Vorkontrakt kann im Einzelfall mehr als ein gewöhnlicher Beschaffungsauftrag bieten. Ein Festpreis bleibt nach Veröffentlichung eingefroren; der spätere Marktpreis kann ihn überholen oder unterschreiten. Beim Upgrade werden ausschließlich alte, noch offene Angebote einmalig neu bepreist, sobald ihr Stationspreis verfügbar ist. Mengen, IDs, Käufer und Zeitfenster bleiben erhalten. Angenommene Verträge, Abrechnung und Lieferungen werden nicht verändert. Der neue Preis-Roll wird gespeichert; Neuladen erzeugt keinen weiteren Roll.

### Angebotsansicht

Die Zeile unter Festpreis und Liefermenge zeigt den **aktuellen Marktpreis an der tatsächlichen Abgabestelle** in derselben Einheit wie der Festpreis (€/1.000 l), ergänzt um den prozentualen Abstand zwischen Festpreis und aktuellem Marktpreis. Abgesehen von der einmaligen Migration alter offener Angebote bleiben Angebotsfestpreis, Menge und historischer Referenzpreis unverändert; die Aufschlag-Sortierung offener Aufträge nutzt den aktuellen Vergleich. Die Hofpotenzial-/Vorratseinschätzung bleibt in der zweispaltigen Detailansicht und als Filter erhalten. Die Gültigkeit des Angebots (bindende Annahme bis einschließlich des angegebenen Spielmonats, solange nicht anderweitig übernommen) ist von der tatsächlichen Lieferfrist getrennt. Beispiel: Zusage bis Oktober Jahr 2, Lieferung erst August–September Jahr 3 zur nächsten Kartoffelernte. Das ist ein Erntevorkontrakt für die künftige Saison. Die über Monate bindende Planung ist bewusst beibehalten; keine Anpassung der Spielkalender oder Vertragsbedingungen.

### Mengen und Erfüllbarkeit

Auftragsmengen sind aus dem simulierten regionalen Monatsbedarf und den noch freien Beschaffungsbudgets abgeleitet, nicht an die aktuelle Hofgröße gebunden. Unabhängige kleine, mittlere und große Ernteaufträge mit gelegentlichem Wachstumsauftrag (Obergrenzen 15.000, 80.000, 350.000 bzw. 650.000 l) lassen Erweiterungen zu, müssen aber durch das regionale Budget gedeckt sein. Beschaffung bis 80.000 l, private Kunden bis 25.000 l, laufende Vereinbarungen bis 25.000 l pro Monat / 300.000 l insgesamt. Für Waren ohne physisches Modell, aber mit gültiger Verkaufsstelle, werden kleinere indexbasierte Bedarfslots verwendet. Die konkreten Werte sind Balancing-Annahmen und können sich in späteren Versionen ändern.

### Überregionaler Großhandel

Auf Multifruit-Karten können einzelne Kulturarten bei der modellierten örtlichen Nachfrage sehr klein ausfallen. Dadurch wurden beispielsweise 800 l Hafer als großer Erntevorkontrakt angeboten. Der lokale Endverbrauch wird nicht künstlich hochgerechnet. Zusätzlich gibt es für saisonale Feldfrüchte, Stroh sowie Heu/Silage einen eigenen begrenzten Großhandelsrahmen: virtuelle Handelsunternehmen konsolidieren Waren zur regionalen und überregionalen Weitervermarktung. Die tatsächliche Lieferung läuft weiterhin einmal durch die vorhandene native Verkaufs- und Handelslagerabrechnung; Überschuss über die simulierte Lagerkapazität verlässt die Region über den bestehenden Exportmechanismus. Es wird kein zusätzlicher fiktiver Endverbrauch gebucht.

Die Referenzcharge basiert auf nominalem Kartenertrag je Hektar und einer begrenzten Skalierung der gesamten regionalen Feldfläche. Sie liegt zwischen 7.000 und 25.000 l. Je nächster Erntesaison werden bei Bedarf Klein-, Mittel- und Großlose ergänzt (1, 3 und 8 Referenzchargen, Großlos maximal 200.000 l); gelegentlich ein Wachstumslos (12 Chargen, maximal 300.000 l). Für sofortige Beschaffung gibt es zwei Größen (1 und 4 Chargen, Einzelobergrenze 80.000 l). Bereits veröffentlichte und angenommene passende Aufträge sowie erfüllte Mengen in überlappenden Lieferfenstern reduzieren den jeweiligen Rahmen. Große lokale Aufträge benötigen keine automatische zusätzliche Großhandelsalternative. Für regionale und überregionale Angebote gilt derselbe nach Vertragsart differenzierte Preis-Roll (siehe oben). Die Beträge sind Balancing-Ansätze. Angebotsmenge hängt ausdrücklich **nicht von der eigenen Hofgröße, einem bestimmten Lagerfüllstand oder den bisherigen Spielerverkäufen** ab. Tierprodukte und verarbeitete Waren behalten ihr eigenes Bedarfssystem.

Im bestehenden Spielstand werden die zusätzlichen Angebote einmalig auch im bereits angebrochenen Monat veröffentlicht; vorhandene Angebote behalten IDs, Mengen und Fristen; angenommene Aufträge behalten sämtliche Konditionen. Offene Altangebote erhalten beim Wechsel auf 0.5.5.10 einmalig die neue Preislogik. Danach erfolgt die Ergänzung regulär einmal je Monat, ohne Neu-Auswürfeln durch Annahme, Verkauf oder Reload. Kleinere Privat- und Beschaffungsaufträge sind weiterhin möglich. Die Preis- und Lagerwirkung tritt erst bei physischer Lieferung ein. Schema 7 bleibt; optionale neue Metadaten kennzeichnen Großhandelsangebote, daher Rückwechsel nur über eine vorherige Spielstandsicherung.

Die Anzeige schätzt die benötigte Anbaufläche aus Kartenfruchtdaten und verfügbaren Vorräten. Basis: 80 % des nominalen Karten-/Modellertrags; Intensiv: zusätzlich Faktor 1,75 (Stroh 1,20). Das sind keine Messungen von Düngung, Precision Farming, Feldzustand oder Resternte. Bestehende Verpflichtungen gehen in die Schätzung ein; Flächenkäufe passen die Einschätzung, nicht die Aufträge an. Die Verfügbarkeit von eigenem Feld, Bestand oder Produktion ist **keine Annahmesperre**. So sind auch Aufträge für Waren sichtbar, die bisher nicht erzeugt werden.

Erkannte eigene Silos und Produktionslager werden read-only abgefragt, nach Besitz gefiltert und dedupliziert. Bereits offene Verpflichtungen werden bei der Schätzung freier Vorräte berücksichtigt. Erfasste Werte sind Untergrenzen, nicht der garantierte gesamte Hofbestand; fehlende Werte werden als unbekannt angezeigt. Lose Ballen, Paletten, Fahrzeuge und nicht erkannte Mod-Lager sind nicht enthalten. Die Anzeige lässt sich nach Typ, Größe und Erfüllbarkeit filtern.

### Eilaufträge

Die Schwelle ist das Minimum aus 50 % der Sicherheitsreserve, 25 % des Ziellagers und 25 % des monatlichen Bedarfs. Bereits ausstehende/angerechnete Verkäufe, plausible normale KI-Lieferungen, Direktvorräte und kurzfristig lieferbare Verträge reduzieren die Lücke. Reine prognostizierte Knappheit reicht nicht. Preisaufschlag 10–20 %, maximal 50.000 l, 15 % des Monatsbedarfs, verbleibende Lücke und freies regionales Budget. Höchstens ein veröffentlichtes Angebot pro Ware und Monat, drei Monate Sperre nach Annahme (auch nach Kündigung/Abschluss). Bei Erholung verschwindet das offene Angebot; angenommene Verträge bleiben bindend. Auch hier ist die Hofgröße keine Mengengrenze.

### Abgabestelle, Abrechnung und Warenströme

Die Abgabestellen sind tatsächliche Verkaufsstationen der Karte, die die Ware akzeptieren; der fiktive Auftraggeber ist davon unabhängig. Beispiel: Ein Pferdehof bestellt Heu, der Vertrag nennt den lokalen Landhandel als Übergabepunkt. Die Mod erzeugt weder neue reale Firmen noch zusätzliche Abladetrigger. Bei eindeutiger Verkaufsstation wird das Ziel markiert.

- Bei aktiviertem Vertragsmodus passende Ware im Fenster normal abladen. Zugexporte erst durch den bestätigten Verkauf an der Kartengrenze erfüllen. Abgleich per Betrieb, Ware und echter Abgabestelle; unterschiedliche Waren kollidieren nicht. Gleichartige Verträge werden nach frühester Lieferfrist und anschließend ID bedient; optional kann ein eigener Vertrag priorisiert werden.
- Die zugehörige Vertragsmenge wird nicht sofort zum Marktpreis ausgezahlt; der Überschuss wird normal vergütet. Nach 100 % Lieferung in Meine Verträge „Vertrag abrechnen“. Freier Verkauf ist jederzeit ausdrücklich umschaltbar.
- Liefervereinbarungen erlauben nur die bis zum jeweiligen Monat fällige kumulierte Menge. Fehlende Monatsraten können bis zur Schlussfrist nachgeholt, zukünftige Raten nicht im Voraus geliefert werden. Vollständig erfüllte Monatsraten werden automatisch ausgezahlt; die letzte Rate wird bei Abschluss berücksichtigt.
- Ein Handelsauftrag geht in das zentrale regionale Handelslager, Direktverbrauch bzw. Industrie in getrennte regionale virtuelle Vorratspools. Diese decken bestehenden simulierten Verbrauch bzw. bestehenden Rezeptbedarf zuerst und beeinflussen dadurch indirekt Handelsnachfrage. Die direkte Menge wird **nicht auch** als Handelszufluss verbucht. Unverbrauchte Direktvorräte bleiben erhalten. Verbraucher- und Industriepools sind nach Ware aggregiert, nicht einzelne reale oder individuell simulierte Unternehmen. Bei deaktivierter Live-Mengenwirtschaft oder noch nicht aufgenommenen Waren gibt es keine aktuelle Literbilanz.
- Bei Kündigung oder Fristablauf: Vergütung gelieferter Menge abzüglich 10 % des Festwerts der Restmenge (Straffreiheit bei bestätigten technischen Abweichungen). Native LS25-Verträge werden bei möglicher Konkurrenz konservativ priorisiert. Eine Überschussmenge aus derselben konkurrierenden Missionstransaktion wird nicht automatisch umgelegt.

## Menü und Sprache

Der Agrarmarkt steht direkt nach der Preisübersicht (alternativ vor den Einstellungen). Im Agrarmarkt stehen Verträge vor Einstellungen. Alle mod-eigenen Spielertexte folgen beim Spielstart der gewählten Sprache Deutsch oder Englisch; technische Log-Kennungen, Dateinamen und echte Kartennamen bleiben unverändert.

## Bekannte Einschränkungen

- Ausgerichtet auf LS25 1.25.1.0 und 1.26.0.0 (modDesc 116). Hohe FillType-Indizes bis 1023 wurden in Lua-Integrationstests mit nachgebildeten Spiel-APIs geprüft, nicht in der aktuellen GIANTS-Engine.

- Neue native Verkaufs-, Vertrags-, Geld- und Kartenmarkierungspfade sind nicht vollständig in der GIANTS-Engine abgenommen. Insbesondere HUD-Auszahlung, Ballen, Paletten, Spezialverkaufswege und zusätzliche Vertragsmods benötigen reale Spieltests.
- Illschwang und eine umfangreiche Modliste waren Teil der bisherigen Entwicklung; das ist keine pauschale Kompatibilitätsfreigabe für diese Kombination oder andere Karten.
- Multifruit-Waren benötigen geeignete native Metadaten, Ertragsinformationen, Verkaufsstationen und Nachfrage. Nicht jede Ware erhält jederzeit ein Vertragsangebot. Spezialkonverter (beispielsweise GPS, CCM oder zusätzliche Silage-/Futterrezepte) sind noch nicht vollständig unterstützt.
- Prognosen sind Schätzungen, keine garantierten zukünftigen Preise. Regionale Modellkoeffizienten und Balancing sind vorläufig.
- Keine Multiplayer-Unterstützung (modDesc weiterhin deaktiviert; zusätzliche Laufzeit-Sperre). Gesucht wird Feedback zu künftiger Multiplayer-Synchronisierung und Serveranforderungen, keine Multiplayer-Spieltests dieser Version. Keine Freigabe für produktive Hauptspielstände. Beim Downgrade den vollständigen Spielstand von vor der Aktualisierung wiederherstellen.

## Feedback und Fehlerberichte

Optimal: Spielversion, Living-Economy-Version, Karte, relevante weitere Mods, erwartetes und tatsächliches Verhalten, Schritte zur Reproduktion. Mit `leMarketExport` oder der Exportfunktion in den Einstellungen einen XML-Bericht erstellen. Die Datei `LivingEconomy_Testbericht.xml` befindet sich im LS25-Profilordner. Bei Lua- oder Spielfehlern ergänzend `log.txt` beilegen. Vor dem Teilen Logs auf persönliche Pfade oder sonstige private Daten prüfen.

## Roadmap

- 0.5.8.x: öffentliche Alpha, Spielabnahme der Zugexporte, Feedback, Balancing und Performance.
- 0.6.0: Agrarbörse und Warentermingeschäfte (geplant).
- Später: Multiplayer-Synchronisierung, Unternehmensplanung und erweiterte Versorgungsketten.

## Lizenz

GNU General Public License Version 3 (GPL-3.0-only). Siehe [LICENSE](LICENSE).

Die Spielversion startet bei erstmaliger Installation automatisch und bewahrt gespeicherte Einstellungen. Speicher-Schema 7 bleibt erhalten. Bereits angenommene Altverträge behalten ihre Preise, Mengen und Fristen. Bei einem Rollback auf eine ältere Version die vollständige Spielstand-Sicherung vor dem Update wiederherstellen. Die öffentliche Alpha ist keine vollständige Engine- oder Multiplayer-Abnahme.
