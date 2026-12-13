# Technische Architekturspezifikation

**FS25 Living Economy | Architektur | v0.1.2-draft | 13.12.2026**

## 1. Rahmenbedingungen und Entscheidungen

Zielplattform PC, LS25 1.25.1.0, modDesc 116 als bisher vereinbarter Zielwert. Lua-Laufzeit und konkrete Engine-Funktionen werden im Technik-Spike geprüft. Die öffentliche GDN-Dokumentation zeigt derzeit Script v1.20.0.0 und ist kein Patch-Nachweis. Keine externen Dienste, keine DLL, keine Netzwerkverbindung außerhalb des LS25-Multiplayers, keine Änderungen an Originaldateien.

| ADR | Entscheidung | Begründung |
|---|---|---|
| ADR-01 | Modularer Monolith in einer Mod-ZIP | Einfacher Einbau; Module bleiben über Verträge austauschbar |
| ADR-02 | Engine-freier Simulationskern | Deterministische Tests, schnelle Langzeitsimulation |
| ADR-03 | Ein Writer pro Capability und Scope | Verhindert Mehrfachpreisbildung und doppelte Geldbuchungen |
| ADR-04 | Feste Wirtschaftsticks, logische Uhr | Unabhängig von Framerate, Schlafen, Zeitbeschleunigung |
| ADR-05 | Ereignisse wirken auf Zustände statt auf beliebige Endpreise | Nachvollziehbarkeit und stabilere Kettenreaktionen |
| ADR-06 | Eigene versionierte Savegame-Daten | Kein Eingriff in fremde Dateien, Migrationen möglich |
| ADR-07 | Server autoritativ; Clients lesen Snapshots | Konsistenter Markt, sichere Vertragsbuchungen |
| ADR-08 | Opt-in für neue finanzielle Verpflichtungen | Sichere Migration und Deinstallation |
| ADR-09 | Adapter vor Hook, Pass-through bei Unsicherheit | Geringere Patch- und Modkonflikte |
| ADR-10 | Konfiguration statt hardcodierter Inhalte | Neue Waren/Branchen/Ereignisse ohne Kernänderung |
| ADR-11 | Aggregierte virtuelle Branchen | Kein hoher Aufwand durch NPC-Pathfinding oder Fahrzeug-KI |
| ADR-13 | Marktinformation vom Weltzustand trennen | Kein Zukunftswissen, kein Einfluss des News-Moduls auf die RNG-Entwicklung des Marktes |
| ADR-12 | Eigenständige Implementierung | Fremdcode nur nach Lizenzprüfung und dokumentierter Freigabe |

| ADR-14 | Eine Preisquelle für Auszahlung und UI | Native Preisübersicht ist Release-Gate; Historie und Prognose getrennt, kein zweiter Preisrechner in der GUI |

## 2. Schichten und Modulstruktur

```text
FS25_LivingEconomy/
  modDesc.xml
  scripts/
    bootstrap/             Lebenszyklus, Composition Root, Modulregistrierung
    core/                  Uhr, RNG, Zustand, Scheduler, Validierung, Eventbus
    domain/
      market/              Preisbildung, Referenzen, Supply/Demand, Historie
      world/               Konjunktur, Ereignisse, Nachrichten
      industry/            Produktionsgraph, Bestände, virtuelle Kapazitäten
      contracts/           Angebote, Lieferungen, Buchungsjournal
      finance/             Inflation, Inputmärkte, Finanzdaten
      analytics/           Lager, Margen, Prognosen
    application/           Use Cases, Queries, Capability-Arbitration
    integration/
      giants/              FillTypes, Verkauf, Uhr, Geld, Rezepte, GUI
      external/            Adapter je Mod und geprüfter Version
    persistence/           Schema, Repository, Migrationen
    network/               Snapshot, Delta, Commands
    gui/                   ViewModels und LS25-Frames
    api/                   Versionierte öffentliche Fassade
  config/                  commodities, economy, events, industry, profiles
  gui/                     XML-Layouts
  l10n/                    de/en
  tests/                   unit, simulation, fixtures, integration, compat
  docs/                    Spezifikationen, ADRs, Testmatrix
```

Das ist eine geplante Struktur; es existiert noch keine Lua-Implementierung. Der Bootstrap verdrahtet konkrete Ports. `domain` importiert weder GIANTS-Globals noch GUI, Dateisystem oder Fremdmods. Anwendung orchestriert Domain und Ports, Adapter implementieren Ports. GUI fragt ViewModels ab, verändert keinen Domainzustand direkt. Der Eventbus transportiert unveränderliche Fakten nach einem abgeschlossenen Tick; er löst keine unkontrollierten rekursiven Preisupdates aus. Module dürfen andere Module nicht über globale Singleton-Zugriffe umgehen.

### Modulvertrag

Jedes Modul deklariert `id`, Version, bereitgestellte Capabilities, erforderliche Lesedaten, optionalen Provider und unterstützte Zustände. Lebenszyklus: `discover → configure → validate → load → activate → tick → suspend → flush → dispose`. Deaktivierte Module registrieren keine aktiven Writer; externe Module lesen nur die freigegebenen Schnittstellen. Nicht erfüllte optionale Abhängigkeiten ergeben neutrale Faktoren oder fehlende Werte, keine automatische Aktivierung. Beispiel: Ohne World Events funktioniert Market weiterhin, ohne Industry bleiben Rohstoffübertragungen aus.

## 3. Zeit und deterministische Ausführung

Ein Wirtschaftsjahr umfasst 12 Spielmonate, ein Wirtschaftsmonat 30 normierte Wirtschaftstage und 720 Wirtschaftsstunden. Die tatsächlich im Spiel eingestellte Anzahl Tage pro Monat wird auf diese Einheiten abgebildet. Formel für Monatsfortschritt: (Tagindex ab 0 + Tagesbruchteil) / TageImMonat. Ein sichtbarer Spielmonat bleibt für Verträge und Ereignisse ein Monat, unabhängig von der Anzahl gespielter Tage. Stündliche Marktticks beziehen sich auf die Wirtschaftsuhr, nicht zwingend auf eine angezeigte LS25-Stunde.

Der Adapter liefert monotone absolute logische Zeit und Monatsgrenzen. Änderungen der Tage-pro-Monat-Einstellung werden an einer getesteten Periodengrenze neu verankert; rückläufige Zeit wird nicht erneut verarbeitet. Pro verstrichenem Tick erfolgt genau eine Fortschreibung. Catch-up arbeitet in begrenzten Batches, ohne verlorene oder doppelte Ticks; während des Aufholens bleibt der letzte konsistente Snapshot gültig. Beim Speichern wird der konsistente Fortschrittsstand samt ausstehendem Ziel gesichert. Monatliche Schritte werden genau einmal beim Monatswechsel ausgeführt. Ereignisse und Vertragsfälligkeiten werden nicht aufgrund der realen Offline-Zeit fortgeschrieben.

Reihenfolge je logischer Stunde: fällige Eingaben ordnen → ggf. Monatskonjunktur und Kapazitätsentscheidungen → Ereignisse aktivieren/abklingen → ggf. Tagesbilanzen und Angebots-/Nachfragestände → Preisbildung → Historie/Prognosen → Snapshot veröffentlichen. Verkäufe werden serverseitig unmittelbar über den autoritativen Verkaufsweg verarbeitet; ihre Mengen beeinflussen den nächsten Snapshot bzw. den ausdrücklich vorgesehenen lokalen Updatepunkt, nicht rückwirkend die bereits bestätigte Zahlung.

Eigener PRNG mit dokumentiertem Algorithmus und getrennten Streams für Markt, Ereignisse, Branchen und Prognosen. Seed, Zustand, Tick und Sortierreihenfolge der IDs werden gespeichert. Keine Nutzung des globalen `math.random` für Simulation. Determinismus gilt für gleiche Version, Konfiguration, Startzustand, Tickfolge und Eingaben; kein Versprechen bitidentischer Ergebnisse über verschiedene Lua-Laufzeiten.

## 4. Domänenmodell und Preisformel

### Einheiten und Invarianten

Preise intern in Spielwährung je tatsächlicher Wareneinheit (bei Schütt-/Flüssigware pro Liter); UI meist €/1.000 l. Stückwaren und Vieh benötigen eigene Unit-Adapter, sonst bleiben sie Vanilla. Mengen nicht negativ; alle Preise endlich und positiv. FillType-Namen statt flüchtiger Indizes persistieren. Geldbuchungen folgen der Engine-Rundung. Unbekannte Werte werden als `unavailable` repräsentiert, nicht als 0.

### Globale Preisbildung

`B(c)` = Referenzpreis der Ware auf Basis der freigegebenen Baseline. Nicht den schon von Living Economy modifizierten Preis zurücklesen. Schwierigkeit, Stationsskalierung, große Nachfrage und native Preisreduktion müssen eindeutig je einmal zugeordnet sein. Zwei zulässige Integrationsarten:

- **Overlay (MVP):** wirksamer, nachweislich noch nicht von LE beeinflusster Engine-Preis × LE-Marktfaktor. Native Saisonalität und lokaler Druck bleiben erhalten; Abschwächung der Saisonalität nur, wenn isolierbar.
- **Owned component (später):** nachgewiesene Baseline × rekonstruierte/erhaltene native Komponenten × LE-Marktfaktor. Native Saison oder lokaler Druck nur dann ersetzen, wenn der konkrete Pfad sicher kontrolliert wird. Kein simples Überschreiben des Endpreises mit einem pauschalen globalen Preis.

Für jeden Tag und jede Ware (alle Indizes zunächst normiert auf 1):

```text
imbalance = ln(max(D, eps) / max(S, eps))
stockPressure = ln(max(stockRatio, eps) / targetStockRatio)
raw = elasticity * imbalance - stockWeight * stockPressure
      + cycleExposure * cycle + costPassThrough * delayedCostShock
x(t+1) = clamp(x(t) + alpha * (raw - x(t)), ln(minBand), ln(maxBand))
vol(t+1) = clamp(rho * vol(t) + sigma * randomCentered, -volCap, volCap)
marketFactor = clamp(exp(x + vol), minBand, maxBand)
```

`D` und `S` sind Tages-Nachfrage bzw. -Angebotsindizes; die stockRatio ist ein dimensionsloser Bestandsindikator. `eps` verhindert Division durch null. Startparameter: elasticity 0,6; stockWeight 0,2; alpha 0,12 pro Wirtschaftstag; rho 0,85; volCap 0,025 (Realistisch); sigma nach Profil. Kosteneffekte ausschließlich für betroffene Waren, nicht doppelt als externer Preisaufschlag. Der Parameterraum wird im Simulations-Harness geprüft, nicht blind festgeschrieben. Konjunktur beeinflusst in einem Modell entweder direkte Exposition oder bereits Angebots-/Nachfrageindizes; derselbe Schock erhält keine zwei unabhängigen Pfade ohne explizite Begründung.

Native Saisonabschwächung: wenn Saisonfaktor separat bekannt ist, `S_le = 1 + strength*(S_vanilla - 1)`. Bei fehlender Nachweisbarkeit bleibt der native Faktor aktiv und die UI kennzeichnet die Einschränkung. Inflation ist ein separater nominaler Index und wird erst ab 0.6 auf freigegebene Preise angewandt; niemals jedes Update mit bereits inflationsbereinigter Baseline multiplizieren.

### Lokale Sättigung

Je Station und Ware `load >= 0`. Verkauf erhöht load um tatsächliche gelieferte Menge; Erholung `load *= exp(-dt / tau)`. Interner Faktor `1 - maxDrop*(1 - exp(-load / capacity))`, mit Kapazität > 0. Native Sättigung und interne Sättigung sind alternative Provider desselben Scopes. Wenn interne Sättigung tatsächlich den Auszahlungsverlauf innerhalb einer größeren Lieferung steuert, Erlös als Integral des marginalen Preises über die gelieferte Menge berechnen, damit Stückelung kein Vorteil ist. Wenn das der Engine-Pfad nicht zulässt, bleibt native Sättigung aktiv oder es gilt eine ausdrücklich getestete Tick-Quote für alle Lieferungen im selben Tick. Keine zweite Auszahlung zur bloßen Korrektur des Preises.

Sicherheitskorridor für kombinierte **LE-Markt- und lokale Faktoren** relativ zur nicht von LE veränderten Referenz: 0,40–1,50 (Entspannt), 0,30–1,80 (Realistisch), 0,20–2,30 (Hardcore). Native Effekte und nominale Inflation liegen außerhalb dieses Korridors; sie werden separat begrenzt und angezeigt. Invalidität führt zum letzten gültigen Snapshot oder Vanilla-Pass-through. Preisabfragen lesen Cache in O(1), sind seiteneffektfrei und ziehen keine Zufallszahlen.

## 5. Branchenmodell und Ereignisse

Jede Branche speichert Kapazität, Auslastung, Zielbestand, Bestände, Inputbedarf, Kostenindex und Investitionspipeline. Flüsse werden in normierten Mengeneinheiten oder nach verifizierter Konversion gespeichert. Tagesbilanzen: Anfangsbestand + tatsächliche Produktion/Importe − Verbrauch/Exporte = Endbestand, nie negativ; Fehlmengen wirken als unerfüllte Nachfrage. Bei Knappheit werden Inputs proportional und deterministisch zugeteilt; Output ist durch tatsächlich verfügbare Inputs begrenzt. Alle Branchen lesen denselben Startzustand und schreiben in einen Folgezustand, damit die Iterationsreihenfolge keine künstlichen Sofortketten produziert. Graphzyklen und Multioutput-Rezepte werden akzeptiert, aber keine rekursive Endpreisberechnung. Investitionsentscheidungen nutzen geglättete Margen und eine Verzögerung von 3–24 Monaten, Kapazitätsänderungen initial höchstens ±5 %/Monat. Grenzen, Im-/Exporte und Nachfrageelastizität verhindern tote Märkte. Externe Welt und regionale Marktanteile skalieren nach Karte/Profil, nicht durch automatische Bestrafung eines großen Spielerhofs.

Ereignisdefinition: stabile ID, Kategorie, betroffene Capabilities/Waren, Prädikat, Gewicht, Cooldown, Ausschlussgruppe, Start-/Plateau-/Recovery-Dauer, Intensität, Effekte, Nachrichtenschlüssel. Monatliche Ziehung über einen dokumentierten Poisson-/Hazard-Prozess mit profilabhängiger Rate (Jahreserwartung, keine garantierte Anzahl). Die Zahl gleichzeitig wirksamer externer Ereignisse wird begrenzt (Default 3). Verwandte Ereignisse teilen einen kumulativen Shock-Budget-Korridor. Aufbau und Recovery verändern die Intensität stetig. Organische Ereignisse melden bereits existierende Ungleichgewichte; sie wenden nicht erneut einen Schock an. Alle Wirkungen und Nachrichten führen eine Ursprungs-ID, um Dopplungen zu erkennen.

### Informations- und Prognosemodell

Separate Komponenten `ObservableMarketSnapshot`, `SignalGenerator`, `ForecastEngine`, `NewsRepository` und `NewsPresenter` innerhalb `domain/world` bzw. `domain/analytics` und GUI. Der autoritative Scheduler kennt geplante Ereignisse, aber das Prognosemodul bekommt nur freigegebene Beobachtungen. Ein `PublicSignal` enthält eine veröffentlichbare Aussage über eine Möglichkeit, keine verdeckte Ereignis-ID, keinen geheimen Starttick und keine exakte künftige Intensität. Eine explizite offizielle Ankündigung darf bereits beschlossene Details enthalten. Verborgene Ereignisplanung wird nicht an Clients übertragen.

- Ereignisse erhalten eine Sichtbarkeitsklasse (`anticipated`, `announced`, `surprise`, `organic`) und optional einen Vorlauf. Für angekündigte Risiken darf der Scheduler einen noch nicht finalen Kandidaten mit möglicher Absage erzeugen. Hinweise bleiben nicht deterministisch an einen späteren Eintritt gekoppelt. Organische Signale werden anhand beobachtbarer Schwellen und Persistenz gebildet. Keine rückdatierten Warnungen.
- Forecast v0.3: einmal pro Monat und bei materieller Zustandsänderung deterministische Trend-/Szenariorechnung für 1/3/6/12 Monate. Ausgangspunkt sind nur veröffentlichte Beobachtungen, aktuelle bekannte Schocks und geschätzte Übergänge. Szenariovarianten variieren Nachfrage, Angebot, Recovery und Kosten; vereinfachtes Modell dokumentieren. Ergebnis als Szenarioband, nicht als statistisches Konfidenzintervall ausgeben, bis Kalibrierung vorliegt. Ausbau 0.7: unabhängige Monte-Carlo-Szenarien auf kopierten Beobachtungsdaten und eigener RNG; nie den realen zukünftigen Markt-RNG kopieren oder fortschreiben.
- Datensätze: `forecastId`, `commodityId`, `asOfTick`, `targetTick`, `expected`, `low`, `high`, `quality`, `reasonCodes`, `modelVersion`, `provider`. `newsId`, `publishedTick`, `type`, `sourceKey`, `confidenceClass`, `scope`, `textKey`, Parameter, `relatedPublicSignalId`, `supersedesId`, `resolutionStatus`. Archiv unveränderlich; Korrektur neuer Datensatz. Warnungs-Cooldown pro Thema/Ware; relevante Eilmeldungen dürfen unter definierter Schwelle Vorrang erhalten.
- Gerüchte und Prognosen haben einen eigenen PRNG-Stream. Aktivieren/Deaktivieren von Nachrichten ändert weder Ereignisauswahl noch Markt-RNG. Geplante öffentliche Signale und Meldungs-IDs werden persistiert; Archiv darf begrenzt werden, aber offene Auflösungen bleiben referenzierbar. Reload erzeugt keine neuen Gerüchte. Ereignissichtbarkeit ist Teil der Ereignisplanung, nicht Nebenwirkung eines UI-Aufrufs.
- Forecast-Backtesting: archivierte Prognose mit tatsächlichem Preis am Zielhorizont vergleichen; MAE relativ zur Baseline, Richtungsgenauigkeit, Bandabdeckung und Breite je Horizont/Profil. Vergleich gegen naive Prognose (aktueller Preis) und saisonale Baseline; bei unzureichender Qualität keine vorgetäuschte Sicherheit. Test auf identische öffentliche Beobachtungen bei unterschiedlichen verborgenen Ereignissen: bis zur Freigabe müssen Prognosen identisch sein. News an/aus: identischer wirtschaftlicher State-Hash. Tests für Revisionen, Zeitraffer, Wiederholung, falsche Gerüchte und Surprise-Anteil über viele Seeds.

## 6. Engine-Integration und Spike-Anforderungen

Offizielle Referenz: [GDN SellingStation](https://gdn.giants-software.com/documentation_scripting_fs25.php?category=1&class=109&version=script) dokumentiert u. a. native `PricingDynamics`, `priceScale`, Mengen- und Erholungsparameter. Ein Produktionspunkt kann direkt verkaufen ([ProductionPoint](https://gdn.giants-software.com/documentation_scripting_fs25.php?category=1&class=102&version=script)). Preisabfragen finden sich u. a. in [dieser GDN-Stelle](https://gdn.giants-software.com/documentation_scripting_fs25.php?category=78&class=762&version=engine). Das dokumentierte Vorhandensein eines Namens garantiert nicht dessen Signatur, Verfügbarkeit oder Eignung im Zielpatch.

| Port | Zu untersuchende Engine-Pfade | Gate |
|---|---|---|
| CommodityPort | FillTypeManager, verkaufbare Stations-FillTypes, Mod-Produktionen | IDs, Preise und Einheiten reproduzierbar |
| PricePort | getEffectiveFillTypePrice, EconomyManager.getPricePerLiter, sellFillType, PricingDynamics | Aufrufkette, tatsächlicher Zahlungspfad und Anzeige stimmen überein |
| DirectSalePort | Produktions-Direktverkauf, Ballen, Züge, BGA, Spezialtrigger | je Pfad nachweislich ein Faktor oder sauberer Pass-through |
| TimePort | Environment, Monats-/Zeitereignisse, Schlafen | keine Tickverluste bei Beschleunigung |
| StationPort | Laden, Bauen, Verkauf/Abriss, stationäre ID | keine Zuordnung über übersetzte Namen |
| InventoryPort | Lager, Produktionsausgänge, Fahrzeuge, Ballen | keine doppelten Mengen, Berechtigungen |
| FinancePort | tatsächliche Kauf-/Geldpfade | Buchung genau einmal, keine globalen Preis-Hacks |
| GuiPort / NetworkPort | Frame-Lebenszyklus, Events, Sync | keine UI- oder Client-Autorität |

Hook-Inventar dokumentiert Klasse, Methode, Eigentümer, Original/Wrapper, Aufrufer, Server/Client, Rückgabewert, Fehlerverhalten und Testfall. Funktionen nicht aufgrund eines Namens blind patchen. Falls ein Verkaufspfad unbestätigt ist, unverändert lassen und entsprechend im UI kennzeichnen. Keine zusätzliche `addMoney`-Gutschrift für gewöhnliche Verkäufe. Reine Logging-/Probe-Mod nur auf Testspielstand vor der ersten echten Preisänderung.

### Native Preisübersicht (GDD-17 / ADR-14)

GDN beschreibt [InGameMenuPricesFrame](https://gdn.giants-software.com/documentation_print.php?category=70&class=3416&version=engine) als Preisübersicht; der konkrete Dialog für saisonale Schwankungen, dessen Datenquellen und Trendanzeige sind im Zielpatch per Spike zu identifizieren. Nicht davon ausgehen, dass allein ein SellingStation-Hook alle Anzeigen aktualisiert. Der GUI-Adapter liest dieselbe effektive Quote wie der verifizierte Verkaufsweg (Ware, Station, Einheit, Tick, Provider, Status), ohne zusätzliche Multiplikatoren. Bei volumensensitiven Verkäufen ist die Quote indikativ für die nächste Einheit; der Erlös folgt den tatsächlich angewandten Teilpreisen und Engine-Rundung.

0.1: Mindesthistorie mit Zeitstempel und stabiler Waren-/Stations-ID ab Aktivierung; begrenzter Ringpuffer, periodische Aufzeichnung aus effektiven Quotes, Persistenz mit Save. Regionale Referenz separat kennzeichnen und nicht als Stationspreis ausgeben. Trend aus vergleichbaren Messpunkten; bei zu wenig Daten neutral/unbekannt. Aktualisierung beim Öffnen, bei neuem Quote-Snapshot und relevanten Auswahlwechseln; kein Vollscan pro Frame. 0.2: längere Zeiträume, Aggregation und Vergleich. 0.3: ausschließlich publizierte Prognose-Snapshots mit Erstellungszeit, Horizont, Szenarioband und Qualität, ohne verborgene Ereignisse. Ist- und Prognosedaten nicht vermischen. Bei Anbieter-/Moduswechsel sichtbare Historiengrenze; keine rückwirkende Neuberechnung.

GUI-Veränderungen über separaten Adapter und ausgehandelte Capability `ui.prices.native`; fremde GUI-Hooks nicht entfernen. Falls sich das Originaldiagramm nicht sicher anpassen lässt, irreführende LE-Saisonprognose nicht anbieten: im eigenen UI klar warnen und korrekte alternative Ansicht bereitstellen; wenn auch eine sichere Kennzeichnung/Deaktivierung der irreführenden Standardgrafik unmöglich ist, aktive Preisänderung für den betreffenden Scope nicht als freigegeben behandeln. Keine Modifikation von LS25-Originaldateien.

## 7. Persistenz und Transaktionen

Eigene Datei `livingEconomy.xml` im Savegame (genauer Pfad und Save-Lifecycle im Spike verifizieren). Enthält schemaVersion, modVersion, worldSeed, Tick/Restfortschritt, RNG-Streams, Baseline-Metadaten, CommodityStates, StationStates, Moduleinstellungen, Capabilities, Events, BranchStates, begrenzte Historien, öffentliche Signale, Prognosen, News-IDs und Auflösungsstatus, Verträge und Transaktionsjournal. Stabile Namen/IDs; stationsbezogene Schlüssel aus verifiziert stabilen Engine-IDs, andernfalls pro Session neu initialisieren statt falsch zuordnen.

Schreiben nur durch autoritativen Server, in temporäre Datei und validierter Austausch/Backup soweit Dateisystem-API unterstützt; sonst versionierte Generationen mit letzter konsistenter Kopie. Ladefehler: nicht stillschweigend neu würfeln oder überschreiben; Backup anbieten, Modul schreibgeschützt oder Pass-through. Schema-Migrationen N→N+1 mit Fixtures; unbekannte neuere Version wird nicht überschrieben. Fehlende Waren/Mods werden als verwaist markiert und aus aktiven Berechnungen entfernt. Reaktivierung hat expliziten Modus (Fortsetzung eingefrorenen Zustands oder bewusster Reset). Historie ringgepuffert: 168 Stunden, 365 Tage, 120 Monate pro Ware; ältere Daten aggregieren.

Vertragszahlung nur bei verifizierter Bestandsänderung; Journalzustände `planned`, `goodsCommitted`, `paymentCommitted`, `closed` mit eindeutiger ID. Crash zwischen Warenabbuchung und Geldbuchung ist ohne engineübergreifende atomare Transaktion nicht zuverlässig lösbar. Integration muss entweder eine nachweislich sichere Wiederherstellung/Reconciliation ermöglichen oder automatische Abholung/Abrechnung bleibt deaktiviert. Kein Versprechen von Exactly-once über zwei getrennte Speichersysteme ohne Nachweis. Manuelle Konfliktauflösung mit klarer Buchungsübersicht statt blindem Replay.

## 8. Öffentliche API (Entwurf v1)

| Signatur (konzeptionell) | Ergebnis/Vertrag |
|---|---|
| getApiVersion() | major, minor, patch |
| getCapabilityStatus(capability, scope) | requestedMode, effectiveOwner, state, reason |
| getMarketQuote(fillTypeName, stationId?) | Wert, Einheit, Tick, Provider, Status, bekannte Komponenten |
| getMarketTrend(fillTypeName, horizon) | Trend, Quelle, Datenqualität |
| getPriceHistory(fillTypeName, stationId, range) | Messpunkte, Einheit, Bezugsgröße, Providergrenzen, Abdeckung; keine erfundenen Daten |
| getEconomicIndicators() | Konjunktur, Inflation, Zins oder unavailable |
| getActiveEvents() | schreibgeschützte DTO-Kopien tatsächlich aktiver Ereignisse, Intensität, Scope |
| getForecast(fillTypeName, horizon) | publizierter Ausblick mit Band, Frische und Qualität oder unavailable |
| getNews(filter, cursor) | paginierte öffentliche Meldungen, keine versteckten Event-Kandidaten |
| getProductionMargin(recipeId) | Wert, Einheit, fehlende Kosten |
| registerCommodity(definition) | validated / rejected; namespaced ID |
| registerIndustry(definition) | validated / rejected |
| registerWorldEvent(definition) | validated / rejected; nur deklarative Effekte |
| registerExternalProvider(descriptor) | Prüfung und Capability-Entscheidung, keine automatische Schreibfreigabe |
| subscribe(topic, listener) / unsubscribe(token) | nach Commit; Fehler isolieren |

API unter einem eindeutigen Mod-Namespace, exakter Zugriff erst nach GIANTS-Integrationsprüfung. DTO-Kopien statt interner Tabellen. Lesedaten enthalten Frische und Provider. Registrierung in definierter Phase vor Aktivierung oder explizit geplanter Neuaushandlung; keine Fremdcallbacks in der Hot-Path-Preisformel. SemVer: Major bricht API, Minor ergänzt kompatibel, Patch korrigiert. Öffentliche API ist noch nicht implementiert.

## 9. Multiplayer, Performance und Beobachtbarkeit

Server besitzt Zustand, Uhr, RNG, Settings und Geld-/Warenbuchungen. Client sendet validierte Befehle mit farmId aus Serverkontext, Berechtigung und Request-ID; nie akzeptiert der Server vom Client vorgegebene Preise. Snapshot bei Join/Rejoin, versionierte Deltas mit Sequenz und Tick, Vollsync bei Lücke. Kein clientseitiges Neuwürfeln. Verkaufsanzeige muss zum serverseitigen Quote-Tick passen, bei Verzögerung Zeitstempel zeigen. Verträge und Lager nur für berechtigte Höfe; globaler Markt für alle. Unbekannte Protokollversion: Feature deaktivieren oder Verbindung nachvollziehbar ablehnen.

Zielbudgets (zu messen, keine Benchmarks): 300 Waren, 100 Stationen, 500 Rezepte, 100 Branchen; Preisabfrage p95 <0,1 ms im Testaufbau; üblicher Simulationsbatch p95 <5 ms, Catch-up in begrenzten Paketen; Historie/Savegame-Zusatz <10 MB; kein Vollscan jedes Frame, keine Netzwerkübertragung pro Preisabfrage. Profiler-Messung mit Hardware, Karte und Modset dokumentieren. Debug-Logs mit Modul, Provider, Tick, Waren-ID, Ursache; Rate-Limit, keine Spam-Logs. Diagnosebericht enthält Versionen, erkannte Konflikte, deaktivierte Pfade, Performance und letzte Migration, keine personenbezogenen Daten.

## 10. Teststrategie und Release-Gates

- Unit: Preisformel, Clamp, RNG, Zeitgrenzen, Ereignis-Hüllkurven, Buchungsstatus, Capability-Arbitration, XML-Validierung.
- Property: keine NaN/Inf, keine negativen Bestände, Idempotenz, gleiche Inputs → gleicher Zustand, kein doppelter Provider, Teilmengeninvarianz beim Verkauf.
- Simulation: mindestens 20 Seeds × 100 Jahre, mehrere Profile, Krisenfolgen, kleine/große Karten; Ziel: keine numerische Explosion, langfristige Stabilisierung nach Schocks, nachvollziehbare Preisverteilungen. Inflation nominal und real getrennt bewerten.
- Engine: Originalspiel vs. Mod; kontrollierte Verkaufsmengen, Auszahlung vs. Preis, Schlafen, Zeitraffer, Tage-pro-Monat-Änderung, Reload, bestehende Saves, Kartenwechsel, Mod-Früchte, Direktverkauf, große Nachfrage.
- Multiplayer: Host, Dedicated Server, 2+ Clients, Join-in-progress, Reconnect, Rechte, gleichzeitiger Verkauf, Save/Reload, Paketverlust soweit testbar.
- Kompatibilität: nach Dokument 03. Jede Freigabe braucht Versionen, Logs und Reproduktionsschritte. Fehler in optionalen Modulen dürfen den Markt nicht beschädigen.

Implementierung beginnt erst nach Abnahme der Spezifikationen und LE-001 bis LE-004 (Spike). Ein kleiner Debug-/Probe-Build ist der erste technische Schritt, nicht ein fertiger Preis-Hook.

## 11. Audit-Entscheidungen (normativ)

| ADR | Entscheidung | Konsequenz |
|---|---|---|
| ADR-15 | Native Transaktionen bleiben autoritativ | Kein eigener Kredit-/Leasing-/Besitz- oder allgemeiner Geld-Writer; LE-Preisoverlay am verifizierten Pfad, keine nachträgliche Zweitbuchung |
| ADR-16 | Quote-Kontext | Marktquote (Ware/Station/Pfad/Tick), hofbezogene Quote (zusätzlich farmId/Bonus/Vertrag/Einheit) und Settlement (akzeptierte Menge, Rundung, Gebühren) getrennt; unbekannte Größen nicht als netto ausgeben |
| ADR-17 | Basispreis-Provider und Dynamik-Provider getrennt | Map/Preis-Tuner als Basis nur mit nachgewiesener Reihenfolge und Cache-Invalidierung; native Schwierigkeit und sonstige Faktoren genau einmal; kein rückgekoppelter Baseline-Read |
| ADR-18 | Transaktionsklassifikation | Eigenware, Missionsware, interner Transfer, Direktverkauf, Vertrag, Tier/Stückware und Spezialpfad unterscheiden; nur verifizierte Verkäufe belasten Markt; unklare Herkunft nie automatisch als Vertrag zählen |
| ADR-19 | Markt-Simulation verändert keine physische Welt | Externe Krisen ändern virtuelle Bestände und Nachfrage; lokale Witterung/Ertrag/gesundheitliche Effekte bleiben Engine oder externen Mods überlassen |
| ADR-20 | Abhängigkeiten über Wirkungsgraph | Price-, GUI-, Bonus-, Buy-, Settlement- und Contract-Hooks können dieselbe Auszahlung beeinflussen; Capability-Prüfung muss deshalb auch pfadübergreifende Konflikte erkennen |
| ADR-21 | Lebenszyklus und sichere Deaktivierung | Nach Registrierung aller relevanten Provider initialisieren, neue Stationen/Produktionen beobachten; pro Session eindeutige Hooks, neutrale LE-Wrapper bei Konflikt, nie fremde Wrapper blind zurücksetzen |

Preise für Nicht-Liter-Waren (Tiere, Fahrzeuge, Grundstücke, Holz je nach Pfad, Energie) nur mit eigenem nachgewiesenen Einheiten-/Quote-Vertrag ändern; bis dahin unverändert. Verkaufspreise nicht global am FillType verändern, wenn dadurch Missionsstrafen, Kaufkosten oder Spezialpfade unbeabsichtigt beeinflusst werden. Shop-Paletten, Tankstellen und Helfer-Autokauf getrennt prüfen. UI kann bei mengenabhängigen Preisen nur eine indikative Quote anzeigen; reale Auszahlung anhand akzeptierter Mengen und Engine-Rundung verifizieren. Multiplayer: globaler Markt für alle, private Hofdaten nur an berechtigte Clients, keine Client-Preis-/Geldautorität. Technische Details und Prüfpfade: Systemaudit 05.
