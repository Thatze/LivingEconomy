# Game Design Document

**FS25 Living Economy | GDD | v0.1.2-draft | 13.12.2026**

## 1. Vision und Zielgruppe

Landwirtschaft bleibt der Mittelpunkt des Spiels. Living Economy macht daraus zusätzlich ein langfristiges Unternehmensspiel: Preise haben nachvollziehbare Ursachen, wirtschaftliche Entscheidungen tragen Risiken, und jede Spielwelt entwickelt sich unterschiedlich. Ein Hof, der in einem Jahr gut verdient, kann im nächsten Jahr unter Überangebot leiden. Die Mod soll nicht künstlich erschweren, sondern glaubwürdige Entscheidungen erzeugen.

Zielgruppen: Solo-Spieler mit langfristigem Hofaufbau, Realismus-Spieler mit Multifrüchten und Produktionen, Gelegenheitsspieler mit wenigen aktivierten Modulen und später Multiplayer-Gemeinschaften. Die Standardkarte ist kein Sonderfall; Karten- und Mod-Waren werden nach Fähigkeit erkannt.

**Designsäulen:** Ursache statt Zufall; Entscheidungen statt Zwang; verständliche Informationen statt exakter Zukunft; Stabilität statt unkontrollierter Preisexplosion; Zusammenarbeit statt Konkurrenz mit anderen Mods.

Nicht vorgesehen: physisch autonom fahrende NPC-Höfe, simulierte Weltpolitik realer Staaten, Echtgeldhandel, verpflichtende Steuererklärungen, Zwangsereignisse an Spielerfahrzeugen oder Pflanzen und ein vollständiger Ersatz des LS25-Spielablaufs. Diese Abgrenzung hält den Kern beherrschbar.

## 2. Spielschleife und Nutzererlebnis

1. Marktbericht, Lagerbestand und Auftragslage prüfen.
2. Fruchtwahl, Tierhaltung, Produktion, Investitionen und gegebenenfalls Verträge planen.
3. Landwirtschaft wie im Basisspiel betreiben.
4. Ware direkt verkaufen, lagern, verarbeiten oder vertraglich liefern.
5. Ergebnisse beobachten und auf Marktänderungen reagieren; Liquidität für die nächste Periode planen.

Die Mod darf keinen täglichen Menüzwang schaffen. Ein Monatsbericht und gezielte Warnungen reichen für Spieler, die keine Detailanalyse wünschen. Preisprognosen helfen bei der Aussaat und ersetzen nicht die Entscheidung des Spielers. Es gibt keine garantierten Gewinne, Mindestmargen oder Anpassung des Schwierigkeitsgrads an den Kontostand.

## 3. Funktionskatalog und Priorität

| ID | Modul/Funktion | Anforderungen | Zielversion |
|---|---|---|---|
| GDD-01 | Warenmarkt | Saisonalität einstellbar; tägliche Trends, optionale stündliche Volatilität; korrekte Auszahlung | 0.1–0.2 |
| GDD-02 | Lokale Nachfrage | Eigenständige Abnehmer, Sättigung und Erholung; kein doppelter Vanilla-Verkaufsdruck | 0.2 |
| GDD-03 | Weltwirtschaft | Aufschwung, Boom, Abschwung, Rezession und Erholung | 0.3 |
| GDD-04 | Ereignisse | Zeitlich begrenzte Schocks, Erholung, Folgeeffekte, Nachrichten | 0.3 |
| GDD-05 | Industrie | Rezeptbasierte Warenverflechtungen und reale Opportunitätskosten | 0.4 |
| GDD-06 | Virtuelle Konkurrenz | Kapazitätsentscheidungen, Bestände, Marktaustritte, verzögerte Investitionen | 0.4 |
| GDD-07 | Verträge | Festpreis, Indexpreis, Lieferfenster, Quoten, Reputation; externe Anbieter | 0.5 |
| GDD-08 | Betriebsmittel | Separate Kostenmärkte für Diesel, Saatgut, Dünger, Futter und Energie soweit unterstützt | 0.6 |
| GDD-09 | Finanzierung | Inflation, Zinsen, Bonität, Leasing; bevorzugt externe Finanzierung | 0.6/0.8 |
| GDD-10 | Marktzentrum | Historie, Favoriten, Lagerwerte, Preisalarme, Prognoseintervalle | Basis 0.1, Ausbau 0.7 |
| GDD-11 | Hofanalyse | Umsatz, Kosten, Margen, Planungsrechner; keine falsche Buchhaltungspräzision | 0.7 |
| GDD-12 | Boden/Maschinen | Dynamische Land- und Gerätepreise, Pacht, Gebrauchtmarkt; externe Anbieter bevorzugt | 0.8 |
| GDD-13 | Kompatibilität | Automatische, manuelle und externe Zuständigkeit; sauberer Vanilla-Fallback | 0.1 fortlaufend |
| GDD-14 | Konfiguration | Presets, einzelne Module, DE/EN, Ereignisfilter, verständliche Warnungen | 0.1 fortlaufend |
| GDD-16 | Marktinformation | News, Rumors, Prognoseintervalle, Quellenqualität, überraschende Schocks | 0.3; Ausbau 0.7 |
| GDD-15 | Multiplayer | Gemeinsamer Markt, hofbezogene Verträge, Serverautorität, Rechte | Architektur ab 0.1; Freigabe 0.9 |

| GDD-17 | Native Preisübersicht | Tatsächliche Stationspreise, Trends, Historie statt irreführender Saisonprognose; später Prognoseband | 0.1 (P0), Ausbau 0.2/0.3 |

## 4. Warenmarkt und Preisbildung

Jede handelbare Ware besitzt einen Referenzpreis aus dem Spiel, eine Kategorie, Angebots- und Nachfrageindizes, Bestände und einen Trend. Eine übergeordnete Konjunktur beeinflusst einzelne Branchen unterschiedlich. Saisonale Effekte bleiben optional erhalten, sind aber nicht länger allein entscheidend. Im Standardprofil wird die saisonale Amplitude auf 35 % des ursprünglichen Effekts reduziert, sofern die technische Integration eine isolierte Ermittlung erlaubt. Die Spieler können 0–100 % einstellen.

Preisänderungen sind begrenzt und geglättet; kleine untertägige Bewegungen dürfen nicht zu häufigem Hin- und Herfahren zwingen. Die Spielschwierigkeit des Basisspiels wird nicht durch einen zusätzlichen versteckten Faktor ersetzt. Referenzpreise, effektive Preise und ihre Ursachen werden getrennt angezeigt. Ein unbekannter oder nicht handelbarer FillType bleibt im Basisspiel unangetastet.

Verkaufsstellen besitzen eine lokale Aufnahmefähigkeit. Kleine Abnehmer reagieren stärker auf Mengen; große Abnehmer puffern mehr. Der Preis erholt sich über Spielzeit. Die Wirkung darf nicht dadurch umgangen werden, dass ein Verkauf in viele kleine Transaktionen aufgeteilt wird. Existierende Preisreduktion der Station wird entweder bewusst verwendet oder gezielt ersetzt, nie doppelt angewandt. Große Nachfrage aus dem Basisspiel bleibt ein eigener, optionaler Mechanismus.

### Beispiel: Milch über mehrere Jahre

Ausgangspunkt 1.500 €/1.000 l (fiktiv). Ein Exportboom erhöht den Preis auf 1.800 €. Andere Betriebe bauen mit Verzögerung ihre Kapazitäten aus. Nach 12–24 Monaten entsteht Überangebot, der Preis sinkt beispielsweise auf 1.050 €. Einige Betriebe reduzieren die Produktion, Lagerbestände werden abgebaut, der Markt erholt sich. Ein Liefervertrag sichert einen Teil der Erlöse, kostet aber in der Boomphase entgangene Chancen. Weder diese Zeitpunkte noch Preise sind fest vorgegeben.

## 5. Wirtschaft, Ereignisse und Branchen

Die virtuelle Wirtschaft besteht aus Branchen mit aggregierten Kapazitäten statt aus physisch simulierten NPCs. Erträge, Inputs, Nachfrage, Bestände und Investitionen wirken zeitversetzt aufeinander. Hohe Gewinne führen nach mehreren Monaten zu Ausbau; niedrige Gewinne zu Stilllegung. Externe Nachfrage und Importe/Exporte halten auch kleine Karten wirtschaftlich stabil. Spielertransaktionen beeinflussen regionale Nachfrage deutlich, den Weltmarkt nur begrenzt.

### Ereigniskatalog (Startumfang 24 Definitionen; Ausbau auf 60–80 optional)

Die folgenden Schocks sind initiale Zielwerte für Angebot/Nachfrage, keine garantierten Endpreisänderungen. Dauer in Spielmonaten; jede Definition hat Aufbau- und Erholungsphase. Mehrere Ereignisse dürfen überlappen, aber nicht denselben Effekt ungebremst stapeln.

| Ereignis | Primäre Wirkung | Dauer | Mögliche Folge |
|---|---|---|---|
| Milchüberproduktion | Milch-Angebot +25 % | 3–9 | Kapazitätsabbau |
| Milchknappheit | Milch-Angebot −20 % | 2–6 | höhere Molkereikosten |
| Exportboom Milch | Nachfrage +25 % | 3–8 | Investitionen |
| Molkerei-Ausfall | regionale Nachfrage −25 % | 2–6 | alternative Abnehmer |
| Tierseuche außerhalb der Karte | tierische Produktion −15 % | 2–6 | Futterbedarf sinkt |
| Futtermittelmangel | Futter-Angebot −25 % | 3–8 | Tierproduktion sinkt |
| Rekordernte | Getreide-Angebot +30 % | 3–6 | hohe Lagerbestände |
| Dürre außerhalb der Karte | Getreide/Futter-Angebot −25 % | 3–10 | höhere Inputkosten |
| Überschwemmung | regionale Ernten −15 % | 2–6 | Importbedarf |
| Schädlingsjahr | ausgewählte Feldfrucht −15 % Angebot | 3–6 | Ersatzprodukte |
| Ölschock | Energie-Angebot −25 % | 4–12 | Dünger-/Transportkosten |
| Gaspreis-Schock | Energiekosten +25 % | 3–9 | Düngerproduktion sinkt |
| Bioenergie-Förderung | Raps/Mais-Nachfrage +20 % | 6–18 | Flächenkonkurrenz |
| Exportöffnung | Getreide-Nachfrage +20 % | 3–9 | Lagerabbau |
| Importzoll | betroffene Importversorgung −15 % | 6–12 | regionale Knappheit |
| Hafenstreik | Exportkapazität −20 % | 1–3 | regionales Überangebot |
| Konsumflaute | veredelte Waren-Nachfrage −15 % | 4–12 | sinkende Margen |
| Pflanzenbasierter Konsumtrend | pflanzliche Nachfrage +15 % | 6–24 | Substitution |
| Bau-Boom | Holz-Nachfrage +25 % | 6–18 | Forstinvestitionen |
| Industrieller Ausbau | ausgewählte Rohstoffnachfrage +15 % | 6–18 | Rohstoffknappheit |
| Maschinen-Lieferengpass | Neuware-Angebot −20 % | 3–9 | Gebrauchtmarkt steigt |
| Investitionsflaute | Maschinen-Nachfrage −20 % | 6–12 | Rabattangebote |
| Zinswende | Leitzins +1,5 Prozentpunkte | 6–18 | Investitionen sinken |
| Agrar-Entlastung | bestimmte Inputkosten −10 % | 3–6 | Margen verbessern sich |

Ereignisse mit noch nicht implementierter oder externer Wirkung sind deaktiviert oder rein informativ und ausdrücklich so gekennzeichnet. Keine Auszahlung, kein Geldabzug und keine Veränderung der Pflanzenphysik ohne ein zuständiges Modul. Ereignisse können organisch ausgelöst werden (z. B. Bestandsquote über Grenzwert) oder stochastisch als externer Schock. Eine organische Krise berichtet vorhandene Ursachen und multipliziert nicht ein zweites Mal denselben Preisfaktor. Nachrichten werden aus dem tatsächlich wirksamen Zustand erzeugt.

### Marktinformationen, Gerüchte und Überraschungen (GDD-16)

Wirtschaftliches Risiko soll informierte Entscheidungen ermöglichen, ohne den Spieler mit exakten Vorhersagen zu versorgen. Alle Nachrichten sind fiktive Meldungen innerhalb der Spielwelt. Kein Abruf echter Nachrichten und keine Anpassung der Krise an die vom Spieler bestellte Frucht.

| Typ | Typischer Vorlauf | Informationsgrundlage |
|---|---|---|
| Marktanalyse | 3–12 Monate | Beobachtbare Lagerbestände, Anbauabsichten, Kapazitätstrends und Nachfrage |
| Gerücht | 1–9 Monate | Unbestätigte, verrauschte Hinweise auf mögliche politische oder industrielle Entwicklungen |
| Offizielle Ankündigung | 1–12 Monate | Öffentlich angekündigte Maßnahme, deren Umsetzung auch verschoben/abgesagt werden kann |
| Eilmeldung | 0 Monate | Tatsächlich eingetretener Schock oder bestätigter Zustandswechsel |

Als anfängliches Balancing-Ziel erhalten 85 % (Entspannt), 70 % (Realistisch) bzw. 50 % (Hardcore) der externen Ereignisse einen vorherigen Hinweis. Restliche Ereignisse können ohne Warnung eintreten. Diese Quoten sind statistische Ziele, keine erzwungene Ziehung und keine feste Eventrate. Plötzlichkeit und Intensität bleiben getrennte Einstellungen. Organische Krisen melden messbare Vorzeichen, auch wenn ihre genaue Dauer und Stärke unklar sind. Reine Überraschungsschocks dürfen nicht durch einen versteckten Informationskanal vorab verraten werden.

Prognosen für 1, 3, 6 und 12 Monate liefern erwarteten Preis, plausiblen Bereich, Trend, Datenqualität und kurze Gründe. Der Blick bis zur nächsten Ernte ist wichtiger als der aktuelle Spotpreis. Mit wachsendem Horizont wächst im Regelfall die Unsicherheit. Prognosen verwenden nur zum Veröffentlichungszeitpunkt bekannte Daten, nie den tatsächlichen künftigen Zufallszustand. Gerüchte können falsch sein, werden später bestätigt, revidiert oder als nicht eingetreten gekennzeichnet. Die Meldung selbst verändert den Preis nicht erneut. Ein tatsächlicher Erwartungseffekt (z. B. vorgezogene Käufe) ist eine getrennte, dokumentierte Branchenreaktion und für 0.3 nicht erforderlich.

Beispiel: Im September melden Analysten eine mögliche Weizenüberproduktion zur nächsten Ernte; im März wird der Ausblick aufgrund größerer Anbauflächen gesenkt. Im Juni tritt unerwartet eine Dürre außerhalb der Karte ein. Die Weizenprognose wird nach oben revidiert. Auch sorgfältige Planung bleibt riskant. Das bereits angebaute Feld wird nicht verändert; nur der wirtschaftliche Kontext ändert sich.

UX: Nachrichtenarchiv mit Datum, Warengruppe, Typ, Quelle, Vertrauensstufe und Bezug zu älteren Meldungen; explizite Korrekturen statt stiller Änderung der Historie. Favoriten, Bestands-/Anbau-Bezug soweit nachweisbar, optionale Preisalarme und monatliche Zusammenfassung. Kritische neue Ereignisse können sofort gemeldet werden; keine Wiederholung derselben Nachricht beim Reload. Vorschau für Anbauentscheidungen mit drei Szenarien und Opportunitätskosten ab 0.7. News, Rumors und Benachrichtigungen getrennt abschaltbar; die Simulation bleibt davon unabhängig. Ohne belastbare Daten wird keine präzise Prognose angezeigt.

## 6. Produktionsketten und Betriebsanalyse

Rezepte verknüpfen Inputs und Outputs anhand tatsächlicher Mengen. Für eine Produktionscharge gilt: Erlös aller Outputs minus Markt-/Opportunitätswert der Inputs minus Prozesskosten. Eigene Rohstoffe sind nicht kostenlos; sie könnten alternativ verkauft werden. Produktionsmargen werden pro Charge und pro Zeit ausgewiesen; unbekannte Energie-/Betriebskosten werden als nicht erfasst gekennzeichnet. Ein Produkt darf zeitweise weniger wert sein als seine Inputs. Preisübertragung erfolgt verzögert über Kosten und Angebotsreaktion, nicht als garantierter Aufschlag.

Beispiel Büffelmilch/Mozzarella: Wenn Milch teurer wird, steigt der Opportunitätswert des Inputs. Eine Mozzarella-Produktion kann daher trotz höherem Verkaufspreis weniger rentabel werden. Der Spieler entscheidet, ob er Milch direkt verkauft oder verarbeitet. Multioutput-Rezepte werden als gemeinsame Marge bewertet; eine Aufteilung der Kosten ist nur als explizite Schätzung zulässig.

## 7. Verträge und Finanzierung (optional)

Verträge können Festpreise, indexgebundene Preise oder Mindestabnahmen enthalten. Sie besitzen einen Abnehmer, eine Ware, eine Liefermenge, ein Lieferfenster, eine Laufzeit, ein Zahlungsintervall, transparente Strafen und Kündigungsregeln. Vertragspreise gelten nur für akzeptierte Vertragsmengen, Überschüsse können frei verkauft werden. Jede Lieferung erhält eine eindeutige ID, damit sie nicht gleichzeitig als freier Verkauf bezahlt wird. Autoabholung ist eine spätere Erweiterung und muss tatsächliche Bestände abbuchen; keine virtuellen Waren aus dem Nichts.

Bonität beeinflusst später optionale Finanzierung und Vertragsangebote; bestehende Festzinsverträge werden nicht nachträglich umgeschrieben. Kredit, Leasing, Pacht und Gebrauchtmarkt sind keine Voraussetzung für das Preismodul. Externe Anbieter haben standardmäßig Vorrang (siehe COMP-Standard). Nicht jedes externe Finanzsystem muss die Living-Economy-Werte konsumieren können.

## 8. Einstellungen, Schwierigkeitsprofile und Fairness

| Einstellung | Entspannt | Realistisch (Default) | Hardcore |
|---|---:|---:|---:|
| Normaler Marktfaktor-Korridor | 0,85–1,15 | 0,75–1,25 | 0,60–1,40 |
| Krisenfaktor-Korridor | 0,70–1,30 | 0,50–1,60 | 0,35–1,90 |
| Externe Schocks/Jahr (Erwartungswert) | 1–3 | 3–6 | 5–10 |
| Saisonamplitude relativ zu Vanilla | 50 % | 35 % | 20 % |
| Volatilität pro Wirtschaftsstunde (Standardabweichung) | 0,1 % | 0,25 % | 0,5 % |
| Lokale zusätzliche Sättigung (falls intern) | max. 15 % | max. 30 % | max. 40 % |
| Prognoseunsicherheit | niedrig | mittel | hoch |
| Inflations-/Finanzmodule | aus | optional | optional |

Das sind Zielwerte für den relativen simulierten Anteil, nicht absolute Grenzen für jede Vanilla-Station und nicht garantierte Endpreisbereiche. Normale Schwankungen und Krisenband sind alternative Schranken, keine aufeinander multiplizierten Korridore. Der finale Sicherheitskorridor für interne Markt-/Lokalfaktoren ist im Architekturpapier definiert. Module mit eigenständigen Geldflüssen bleiben zunächst explizit opt-in. Presets verändern keine externen Mod-Einstellungen. Der Spieler kann jedes Ereignisthema abwählen. Kein Ereignis darf allein durch Kontostand oder Reload gezielt bestrafen oder belohnen.

## 9. Benutzeroberfläche und UX

- Basis (GDD-17, P0): Die originale LS25-Preisübersicht bleibt der zentrale Einstieg. Verkaufspreise je Abnehmer, bester Preis und Trend beziehen sich auf die effektiven, unterstützten Verkaufspreise. Die saisonale Schwankungsgrafik darf nicht als gültige Prognose erscheinen, wenn LE die Preise verändert. Schon in 0.1 wird sie durch eine echte, ab Mod-Aktivierung aufgezeichnete Basishistorie ersetzt oder, falls die sichere Integration nicht gelingt, mit klarer Kennzeichnung ausgeblendet und eine alternative Ansicht bereitgestellt. Keine erfundenen historischen Preise.
- Diagramm: Ist-Historie (durchgezogen), ab 0.3 veröffentlichte Prognose (gestrichelt mit Unsicherheitsband); optionale ursprüngliche Saisonkurve nur als ausdrücklich beschriftete Referenz. Zeitraum, Bezugsgröße (gewählte Station oder definierter regionaler Index), Einheit, Datenstand und Anbieter anzeigen. Stationen vergleichbar halten; bei Wechsel der Bezugsgröße keine künstlichen Trends. Detailausbau 0.2/0.3. Bei deaktivierter LE-Preisfunktion Vanilla-Anzeige wiederherstellen, sofern keine fremde Mod die Ansicht besitzt.
- Markt: Produkt, Einheit, Referenz, effektiver bester bekannter Stationspreis, 7/30/365 Wirtschaftstage Trend, Favoriten, Lagerwert, Filter und Detailansicht.
- Wirtschaft: Konjunktur, Ereignisse mit Ursachen, Beginn und ungefährer Dauer, Branchenindizes, Erholung.
- Nachrichten: monatliche Zusammenfassung, relevante Sofortwarnungen; konfigurierbare Schwelle, Deduplizierung und Ruhemodus.
- Verträge: Angebote, verpflichtende Restmenge, Preisformel, Lieferfenster, Abrechnung und Historie. Ausblenden, wenn extern oder deaktiviert; Status und externer Anbieter bleiben sichtbar.
- Betrieb: Lagerwerte, Umsatz-/Kostenschätzung, Produktionsmargen, Anbauszenarien und Liquiditätsvorschau. Prognosen als Band mit Datenqualität statt garantierter Spitzenpreise.
- Einstellungen: Presets, Modulmodus, effektiver Status, externe Konflikte, Hilfetexte und Restart-Hinweise. Nur Administratoren dürfen serverweite Regeln verändern.

DE/EN ab der ersten Version; Formatierung nach Spiel-Locale, Farbsignale zusätzlich als Text/Symbol, Tastatur-/Controller-Navigation testen. Keine externen Online-Daten nötig.

## 10. Beispiele für Abnahmeszenarien

| Szenario | Erwartung |
|---|---|
| Native Preisübersicht bei LE-Markt | Effektive Stationspreise stimmen bei gleichem Zeitpunkt und gleicher Verkaufssituation mit Quote/Auszahlung überein; keine irreführende Saisonprognose; fehlende Historie und Prognose als solche markiert |
| Fünf Jahre Milchproduktion | Keine deterministisch wiederkehrenden jährlichen Preisspitzen; nachvollziehbare Ursachen und begrenzte Schwankungen |
| Dieselkrise | Nur aktivierte/unterstützte Kostenpfade ändern sich; indirekte Branchenwirkung ist sichtbar |
| 100.000 l Weizen in zehn statt einer Lieferung | Gleicher wirtschaftlicher Druck bei gleichem Zeitpunkt und gleicher Station, bis auf unvermeidbare Spielrundung |
| Milk Contract installiert | Keine Living-Economy-Milchverträge oder doppelte Abholung; freie Marktpreise weiterhin intern sofern konfliktfrei |
| Unbekannte Mod-Frucht | Handelbare Ware wird erkannt oder als unverändert ausgewiesen, keine Crashs |
| Ereignis während Schlafen/Zeitraffer | Markt entwickelt sich wie bei regulärem Zeitablauf |
| Prognose vor unerwarteter Dürre | Vorher veröffentlichte Analyse kennt den Schock nicht; nach Eintritt wird eine datierte Revision erzeugt |
| Gerücht trifft nicht ein | Keine Preiswirkung allein durch Meldung; Auflösung im Archiv und kein erneutes Würfeln beim Laden |
| News deaktiviert | Gleicher Wirtschaftszustand bei identischem Seed und Eingaben |
| Deaktivierte Mod | Keine neuen Marktänderungen, laufende externe Verträge unverändert; eigene offene Verträge nach definierter Stilllegung |

Vollständigkeit bedeutet hier spezifizierter Zielumfang, nicht dass alle Funktionen in V1 zwingend nativ implementiert werden. Roadmap und Kompatibilitätsstandard entscheiden über konkrete Freigaben.

## 11. Systemgrenzen nach Audit (GDD-18–22)

- GDD-18: Kein eigener Bank-, Leasing-, Grundbuch-, Steuer- oder Tiergesundheits-Overhaul in der geplanten 1.0. Native und externe Systeme bleiben führend. Leitzins und andere Indizes können rein informativ sein; nur explizit integrierte Werte wirken tatsächlich. Keine Änderung bestehender Kreditkonditionen durch LE.
- GDD-19: LS25-Wirtschaftsschwierigkeit und LE-Volatilität sind getrennt. Map-Baselines und explizite Preis-Konfigurationen anderer Mods respektieren. Saisonabschwächung ist Kernziel; falls im MVP nicht isolierbar, als Einschränkung kennzeichnen, keine Behauptung vollständiger Ablösung.
- GDD-20: Marktpreis, hofbezogener Auszahlungswert, Vertragspreis und Nettoumsatz sind getrennte Größen. Boni, Gebühren, Rundung und tatsächlich akzeptierte Menge können eine Abweichung erklären; fehlende Daten transparent markieren. Preisdiagramme dürfen nicht Bonusänderungen als allgemeine Marktbewegung interpretieren.
- GDD-21: Ereignisse in 1.0 simulieren zunächst externe Regionen bzw. virtuelle Branchen. Kein tatsächlicher Verlust von Spielertieren, Fruchtflächen, Waren, Gebäuden oder Besitz, keine automatische Fabrikschließung. News muss zwischen externen Marktfolgen und realen lokalen Effekten unterscheiden. Förderprogramme nur informativ, sofern kein geprüfter Zahlungsanbieter integriert ist.
- GDD-22: Auftragsbelohnungen, Kautions-/Mietkosten, Strafzahlungen, Überschuss und Missionsware unterscheiden. Spieler darf Lieferverträge nicht unbeabsichtigt durch Auftragsware erfüllen. Bei fehlender Herkunftsprüfung keine automatische Vertragszuordnung. Automatische Produktion, Verteilung und Verkauf bleiben voneinander getrennt.

Die Entwicklungsziele im Audit und die obigen Systemgrenzen präzisieren die ursprünglichen optionalen Finanz-/Land-/Maschinenideen; ein eigener Ersatz dieser Systeme ist aus 1.0 herausgenommen.
