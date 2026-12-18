# Living Economy for Farming Simulator 25

**First public alpha · v0.5.7.5 · PC singleplayer · GPL-3.0**

Living Economy adds a simulated agricultural economy to Farming Simulator 25. Rather than simply changing prices at random, it models regional agriculture, supply, industrial demand, final consumers, inventory and seasonal production. Sell now, store your harvest, plan a new crop or agree to a fixed-price delivery: your decisions interact with a changing market.

[Deutsch](README.de.md) · [Changelog](CHANGELOG.md) · Development and testing: see `docs/DEVELOPMENT.md` in the source package

> This is the first public alpha, not a fully validated stable release. This build targets both FS25 1.25.1.0 and 1.26.0.0 (modDesc 116). Earlier development builds were tested on FS25 1.25.1.0 on Illschwang. Native testing on 1.26.0.0 and broader map/mod compatibility checks are still required. Currency follows the game setting (EUR, USD or GBP) using the native formatter; simulation values and payments are unchanged. The mod supports German and English; it follows the game language at startup (other languages use English). Multiplayer is deliberately disabled.

## New in 0.5.7.5 — pixel-aligned icons

Pagination, navigation controls and flow arrows now use resolution-aware, supersampled pixel masks drawn with native filled rectangles, independent of texture loading and font support. Footer direction hints use larger separated chevrons. The market chart has one live-price origin for history and forecast, a warmer subdued model band, and consistently spaced forecast dashes. Stored monthly observations and forecast calculations are unchanged. All KPI cards retain their previous bottom padding.

The dashboard fills the entire available menu canvas from the native tab rail to the right screen edge, from the top to the native bottom controls. The background and neutral cards now use LS25-style charcoal gray; green accents and the separated text/value cells of the redesign are retained.

All seven sections use the charcoal-gray dashboard layout: overview, commodity markets (including balance, stock planning and forecasts), news, agriculture, industry, contracts and settings. Commodity lists and details resolve icons from the game's registered fill types (including supported multifruits); unavailable icons use a neutral placeholder. The native menu has a new white three-bar icon. Contracts are before Settings in the mod.

The renderer uses native menu input and the existing simulation data. No changes were made to contract pricing, payouts, economic calculations, save format or multiplayer support. Existing saves do not require migration. The old renderer remains an automatic fallback if the redesigned renderer encounters an unexpected engine error. Native-engine acceptance on both game versions is still outstanding.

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
2. Use the map marker to locate the real selling station. With **Auto allocation: On**, unload the correct commodity normally during the allowed delivery window.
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

- **0.5.6.x:** public alpha feedback, balancing, localisation refinements and compatibility fixes.
- **0.6.0:** planned agricultural futures and expanded market planning.
- **Later:** multiplayer synchronisation and dedicated-server support, expanded business relationships and supply chains.

These are plans, not shipped features or fixed release dates.

## License

Living Economy is distributed under the **GNU General Public License, version 3 only (GPL-3.0-only)**. See [LICENSE](LICENSE). The corresponding mod source is provided with the public release. Farming Simulator 25 and its game assets are not included; it is an independent community mod, not an official GIANTS Software product.
