# Living Economy for Farming Simulator 25

**Public alpha · v0.5.8.3 · PC singleplayer · GPL-3.0**

Living Economy adds a simulated agricultural economy to Farming Simulator 25. Rather than simply changing prices at random, it models regional agriculture, supply, industrial demand, final consumers, inventory and seasonal production. Sell now, store your harvest, plan a new crop or agree to a fixed-price delivery: your decisions interact with a changing market.

[Deutsch](README.de.md) · [Changelog](CHANGELOG.md) · Development and testing: see `docs/DEVELOPMENT.md` in the source package

> This is a public alpha, not a fully validated stable release. This build targets both FS25 1.25.1.0 and 1.26.0.0 (modDesc 116). Earlier development builds were tested on FS25 1.25.1.0 on Illschwang. Native testing on 1.26.0.0 and broader map/mod compatibility checks are still required. Currency follows the game setting (EUR, USD or GBP) using the native formatter; simulation values and payments are unchanged. The mod supports German and English; it follows the game language at startup (other languages use English). Multiplayer is deliberately disabled.

## New in 0.5.8.3 — Train exports, new businesses and forecasts

- Deliver contracts through the native train export confirmation, including train destinations such as Erlengrat on Zielonka. Loading a train or rail silo does not count as a delivery. Matching native FS25 delivery missions have priority. Native train gameplay acceptance is still pending.
- Virtual production sectors can attract one additional business after twelve consecutive viable months with output shortages and without a critical input shortage. Opening follows six months later. Its +20% nominal sector capacity uses the same physical supply chains and regional purchasing budget; it has its own buyer identity, trust and offers. The My Farm / Companies list shows the opening date; in-game notifications announce foundations and openings. Individual plant inventories and cash balances are not simulated separately.
- Market and profitability forecasts requested in the menu run in small resumable steps. 6/12/24-month horizons reuse identical earlier scenario paths when the economic state is unchanged. The model still uses 31 live scenarios. Monthly contract/news calculations may still briefly block; native menu performance needs testing.
- Full quantity coverage from 0.5.8.2 is retained, including all eligible commodities and silage variants.

## New in 0.5.8.2 — Quantity economy for modded commodities

- All eligible discovered selling-station goods visible in the price table now receive a regional litre balance when the live economy is enabled. Non-tradeable goods, hidden fill types and excluded supplies remain outside the simulation.
- Native yields, calendars and supported physical recipes take precedence. Unlinked markets receive labelled estimates; their combined extra reference volume is limited to 30% of regional wheat throughput, at most 4% per commodity. This is not a measured physical replica of an unsupported map production chain.
- Silage variants containing SILAGE in the internal fill-type identifier share one forage-equivalent budget, including maps replacing canonical SILAGE. Virtual milk production can substitute between variants. Native feeding and production recipes are not modified.
- Existing in-progress months replay using the saved model; profile 5 takes effect at the next monthly boundary. Diagnostic export includes per-good MARKET_COVERAGE entries with mode, monthly reference, stock and target.
- Large commodity catalogs can increase forecast processing time. Regional quantities are model estimates, not measured map inventories.

## New in 0.5.8.1 — My Farm navigation and field assignment

- Inventory opens with actual positive stock only. Search by localized commodity name or ID; filter available, reserved, harvest potential, detected empty, unknown or all goods; sort by name or descending quantity.
- Both the owned-field list and crop plan have independent searches, filters and sorting. Assign a real owned field directly to a planned crop via the paginated **Assign field** dropdown. Re-selecting removes an assignment; selecting another crop reassigns it. A field counts only once. The plan sum is calculated from detected field areas and updates immediately.
- Field assignments persist in the save. Only detected owned fields with an unambiguous stable ID contribute. A missing or no-longer-owned field contributes no area; its saved assignment is retained in case the field returns. Legacy manual acreage is retained until the first actual assignment of a given crop, which replaces that crop's manual acreage; it can also be explicitly cleared.
- Profitability has search, actual/planned crop, stock, positive margin and valid price filters, and sorting by margin, revenue, projected price, yield, direct costs or name. Batch harvest-price projections use the same forecast model; if forecasts are off, the current spot price is used.
- Alerts have independent search, filters by active/watch/target and target/name ordering.
- These are planning and navigation changes; no native planting, field ownership, real stock, prices, contract terms or simulation balancing are changed.

## New in 0.5.8.0 — Farm planning and regional business
- **My Farm:** detected owned fields and storage, nominal harvest potential, outstanding contract quantities, free estimated stock, a manual crop plan, delivery calendar and direct-cost margin estimates. Planning never plants or changes the real fields.
- **Trade relationships:** completed orders build trust with persistent virtual buyers. After at least three completed contracts, positive trust adds up to 8% to newly published fixed prices. Existing offers and signed contracts retain their terms.
- **Recurring and framework contracts:** completed installments are booked automatically, with the final installment included in manual settlement. Selected harvest framework contracts require 60% of their maximum volume; the player may settle after reaching the minimum. Penalties apply to the missing minimum.
- **Regional industry:** virtual producers track a normalized operating margin, utilization and accumulated capital. Sustained success can increase capacity; persistent poor utilization/profitability can reduce it. Changes have a six-month advance notice and may generate future input-procurement offers funded by existing order budgets.
- **External trade:** limited imports address regional shortages, while controlled surplus exports remove real simulated stock. All flows remain conserved. The historical monthly commodity balance displays import/export volumes.
- **Alerts:** watch news, configure price targets and receive native delivery-window and installment notifications.
- **Crop response:** annual virtual acreage planning uses a smoothed long-term price signal in addition to current prices.
- **Persistence:** farm plans, price targets, company state and paid installments are saved. The new physical business model starts at the next monthly boundary if an in-progress legacy month has to be replayed. Back up your save before upgrading.

The dashboard retains the 0.5.7.7 native-rendered interface and now includes eight sections, with contracts and My Farm before Settings. English and German are supplied in the same game ZIP. The estimates use nominal yield and indicative direct costs, not the actual total cost of ownership or a guaranteed harvest. Detected storage excludes unrecognized storage, loose bales and vehicles; capacity expansion applies only to the virtual economy.

The 100-year synthetic model audits and native renderer mocks are included in the source package. Native game testing is still necessary; multiplayer and other-mod compatibility testing are deferred.

## What it adds

| Feature | Example |
| --- | --- |
| Dynamic prices and inventories | A shortage of wheat can raise its market price; incoming harvests and actual player sales can replenish supply and reduce pressure. |
| Virtual farming and seasonal harvests | Regional farms grow crops, store harvests, sell their produce and adapt their planting decisions over time. |
| Virtual industry and end customers | A virtual mill buys wheat, produces flour, and supplies a bakery. Final products are actually purchased and consumed by virtual customers in the simulation. Demand propagates back through supported production chains. |
| News, rumours and market forecasts | Anticipated poor harvests or rising industry demand can appear in news and influence the market. Forecasts include a range of possible outcomes rather than guaranteed prices. |
| Delivery contracts and wholesale orders | A mill may offer a guaranteed price for next year's oat harvest. The market may pay more or less when the delivery window arrives. Short-term purchases, private orders, emergency orders and recurring contracts create other opportunities. |
| Map and multifruit integration | Supported additional tradeable crops and native production recipes are discovered automatically where the map provides suitable metadata. Real selling stations act as contract delivery points. |
| Market overview | Prices, news, agricultural activity, industries, stock flows, contracts and forecasts are available through the Agricultural Market menu. |

The virtual economy is a model: it does not spawn autonomous tractors or physically alter real fields, animals or player-owned production recipes. Stock flows are modelled for supported commodities; other eligible commodities may use a price index instead.

## Install

1. Close FS25 and **back up the complete savegame**. Use a copy for alpha testing.
2. Download the release asset `FS25_LivingEconomy.zip`. Do not unzip or rename it.
3. Put it in `Documents/My Games/FarmingSimulator2025/mods`.
4. Enable Living Economy in the savegame's mod selection. Remove duplicate Living Economy ZIPs and disable any old Living Economy DevProbe.
5. Load your game and open **Agricultural Market** in the game menu, directly after Prices (or before Settings if Prices is unavailable). Contracts precedes Settings in the Agricultural Market. The economy activates automatically on first use; no console command or additional settings activation is required.

When updating, existing Living Economy settings, market history and accepted contracts are preserved. An economy deliberately disabled in an older save stays disabled. Supported additional commodities may first appear after the next in-game month change. Do not downgrade without restoring the pre-update savegame backup.

## Language

Use the same ZIP for both languages. Select German or English in FS25 and restart the game before loading the mod. German is displayed when the game language is German; English is used for other configured languages. All mod-owned player-facing menus, news articles, contracts, virtual buyer descriptions, settings feedback, console command responses, and date/number displays use the game language. Technical log identifiers and file names are unchanged. Map-supplied selling-station names and commodity names come from FS25 or the map; internal identifiers remain unchanged. When changing a game's language on an existing save, back it up and verify open contract destinations, because some maps may localise station names.

## Delivery contracts

Contracts are published independently of your farm size and inventory. Their sizes range from small orders to wholesale lots and expansion opportunities. Realistic yield estimates and recognised free stock help assess feasibility, but do not prevent acceptance.

| Contract type | Delivery period | Price at offer creation |
| --- | --- | ---: |
| Harvest forward | Next relevant harvest season | −10% to +20% |
| Procurement | Current or next month | 0% to +20% |
| Private / commercial | Current or next month | +2% to +20% |
| Emergency | Immediate; next month only if necessary | +10% to +20% |
| Recurring supply | Monthly instalments over 6 or 12 months | −5% to +15% |

The percentage refers to the effective price at the designated station when the offer is created. Each offer has its own persistent price roll; reloading the save does not reroll it. A later market price can be higher or lower. An acceptance deadline is separate from the delivery window. New regular offers are generated on the month change; still-valid offers remain available unless taken by virtual competitors.

To deliver:

1. Select an offer under **Contracts**, check the amount, fixed price, delivery window and destination, then accept it.
2. Use the map marker to locate the real selling station. With **Auto allocation: On**, unload the correct commodity normally during the allowed delivery window. For a train export destination, load the rented train and confirm the native sale at the map boundary.
3. The matching farm, commodity and station determine which contract receives the delivery; among matching orders the earliest deadline or a manually selected priority is used. Native delivery missions are conservatively prioritised.
4. Goods assigned to the contract are paid at settlement, rather than immediately at the market rate. Any unrestricted surplus is sold normally. After delivering the quantity, open **My contracts** and settle the contract (**Settle contract**).
5. Switch to **Free sales** for unrestricted sales. Recurring deliveries are limited to the cumulative amount currently due; default or cancellation can generate a penalty.

Virtual buyers are separate from physical delivery locations. Trading orders enter the modelled trading stock. Private and industrial direct deliveries use separate virtual stock pools to satisfy existing final-consumer or production demand, rather than also counting as a trading-stock sale. This avoids counting the same goods twice.

Urgent orders require an actual supply gap. They are capped by the remaining shortage, demand and regional procurement budget, with cooldowns. They are not generated solely because a forecast predicts higher prices.

## Compatibility and known limitations

- PC singleplayer only. Multiplayer is disabled in the mod descriptor and guarded at runtime; **do not use this build in multiplayer or on dedicated servers**.
- Targets FS25 1.25.1.0 and 1.26.0.0 using modDesc 116. Native verification of this build on 1.26.0.0 is still outstanding. Older development tests on Illschwang are not a general compatibility guarantee.
- Automated adapter tests cover sparse fill type indices up to 1023; this is not a guarantee of compatibility with every multifruit map.
- Additional crops and recipe chains rely on supported native metadata. Some special conversion systems and modded selling routes are not fully supported.
- Recognised silo/production stocks exclude some loose bales, pallets, vehicle loads and custom storage. Yield and stock estimates are approximate, not measured output guarantees.
- Contract delivery and payout edge cases (especially bales, pallets, native missions and other contract mods), map-specific calibration and long-term balancing need more real game testing.
- Forecasts are estimates. Modelled regional markets and virtual consumers are not real AI farms on the map.

## Feedback wanted

I am looking for gameplay feedback, bug reports and balancing suggestions, especially for different maps and multifruit setups. **I am explicitly interested in multiplayer feedback**: how your farms share the market, contracts, ownership and money, and what you expect from dedicated-server support. Please report multiplayer requirements or compatibility observations, not live multiplayer tests with this unsupported build.

When reporting a problem, include the mod and FS25 versions, map, relevant mods, steps to reproduce, expected/actual behaviour and screenshots if useful. In the Agricultural Market settings, use the diagnostic export (or console command `leMarketExport`) to create `LivingEconomy_Testbericht.xml` in your FS25 profile folder. Include relevant `log.txt` entries for game/Lua errors. Review diagnostic files for private information before publishing them.

## Roadmap

- **0.5.8.x:** public alpha gameplay acceptance, train export validation, balancing and performance refinements.
- **0.6.0:** planned agricultural futures and expanded market planning.
- **Later:** multiplayer synchronisation and dedicated-server support, expanded business relationships and supply chains.

These are plans, not shipped features or fixed release dates.

## License

Living Economy is distributed under the **GNU General Public License, version 3 only (GPL-3.0-only)**. See [LICENSE](LICENSE). The corresponding mod source is provided with the public release. Farming Simulator 25 and its game assets are not included; it is an independent community mod, not an official GIANTS Software product.
