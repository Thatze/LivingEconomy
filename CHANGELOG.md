# Changelog

## v0.5.8.3 — Train deliveries, new businesses and responsive forecasts

- Integrated the native train export confirmation path (including Zielonka → Erlengrat) into automatic contract matching. Validate the rented train, delivery farm, actual station and loaded fill types; only confirmed station receipts count.
- Reuse the same native mission protection, fixed-price settlement, surplus payout, direct-delivery accounting and hook cleanup as road deliveries; ordinary train exports remain normal sales.
- Added economically conditional virtual business foundations: twelve viable months, six-month commissioning lead time, one additional site per physical production sector, bounded regional announcement cadence and +20% nominal sector capacity. Separate stable buyer identities, shared procurement budgets, announcements, company list and saved commissioning dates. No new physical buildings or recipes.
- Continue 6/12/24-month forecast ensembles from identical completed scenario checkpoints instead of replaying the earlier months. Ignore purely UI and contract bookkeeping in the forecast cache key.
- Calculate requested in-game forecasts in small resumable work units, including while the menu is open; reject outdated results and preserve the original scenario count and model band. Month-opening contract/news calculation remains synchronous.
- Retain 0.5.8.2 full eligible commodity quantity coverage, multifruit and common silage pools. Extend automated train transaction, foundation, async forecast, bilingual UI and long-run conservation tests.

## v0.5.8.2 — Full quantity coverage for tradeable mod commodities

- Added litre-based regional inventories, consumption, procurement, price pressure and player sales for all discovered eligible goods while the live economy is enabled.
- Native harvest data and physically supported recipes take precedence; unlinked markets use an explicitly labelled, bounded regional throughput estimate. Cyclic, incomplete or multi-output recipes are not simulated as exact physical production.
- All detected silage variants share one forage-equivalent supply and demand budget. Supports maps without canonical SILAGE; virtual milk production can use alternative silage fill types. No changes to native feed or factory recipes.
- Preserved open profile-4 monthly checkpoints; new model takes effect at the next monthly boundary. New markets discovered during an open month enter the next monthly plan.
- Added per-commodity simulation mode, monthly reference, stock and target to the exported diagnostics; classify silage variants as feed/flexible contracts.
- Fixed import accounting in the in-game diagnostic conservation check. Added full catalog, recipe precedence, migration and 100-year regional tests.

## v0.5.8.1 — My Farm filters and field assignment

- Added inventory search, actual-stock default, status filters and descending quantity sorts.
- Added separate owned-field and crop-plan searches and contextual filters/sorts.
- Replaced manual crop acreage steppers with a paginated owned-field assignment dropdown; automatic hectare totals, per-field exclusive assignments, reassignment, removal, and optional legacy manual-area clearing.
- Saved field assignment metadata with backward-compatible existing save loading; missing/unowned or ambiguous fields are excluded from totals.
- Added profitability search, crop/status filters, sorting by displayed values, and shared batch forecast projection.
- Added searchable/filterable alerts and status/target sorting.
- Expanded bilingual renderer/interaction and XML persistence tests; no economy or payout balancing changes.

## v0.5.8.0 — Farm planning and business economy

- New bilingual My Farm dashboard: detected inventory/fields, crop plan, delivery calendar, illustrative margins, companies, and price alerts.
- Up to 8% fixed loyalty premium on newly generated offers; existing signed prices remain immutable.
- Automatic payment of fulfilled recurring installments; final settlement deducts prior payments.
- Harvest framework orders with minimum and maximum quantities, and penalties on the missing minimum.
- Persistent virtual producer accounts and delayed bounded capacity expansion/contraction; anticipated input demand may generate procurement offers.
- Physically conserved, bounded external imports and surplus exports.
- Smoothed price signals for simulated annual crop allocation.
- Save metadata and native notification integration; compatibility migration at next monthly boundary for in-progress older saves.
- 3 × 100-year model regression scenarios, 20 paired crisis scenarios and expanded UI/persistence/contract tests. Native gameplay acceptance pending; singleplayer alpha.

## v0.5.7.7 — Dropdown foreground isolation (2026-12-18)

- Prevent covered labels and item icons from being submitted to the native renderer while a dropdown is open.
- Correct layering for contract category, order type, own-contract status and sorting menus.
- Fit menu width to localized option labels; keep popup bounds inside the contract list; preserve modal focus, selection and outside-click dismissal.
- Add dropdown regression tests in both languages and five viewport configurations.
- No economy, contract, payment or save-format changes.

## v0.5.7.6 — Center the Enter key legend (2026-12-18)

- Center Enter horizontally and vertically within its footer keycap using native text alignment; retain measured fallback.
- No other layout or simulation changes.

## v0.5.7.5 — Pixel-aligned direction icons (2026-12-18)

- Replace directional icon textures and diagonal-line fallbacks with cached, supersampled native pixel masks.
- Larger, separated footer chevrons; crisp and aspect-correct at different resolutions.
- Chart markers use the same pixel renderer, preserving shared live-price origin.
- Log the active glyph drawing mode once per cache lifetime. Remove unused directional DDS assets.
- No changes to economic simulation, forecast calculations, contracts or save data.

## v0.5.7.4 — Chart and icon polish (2026-12-18)

- Replace line-drawn navigation arrows and chart markers with original antialiased DDS glyphs and safe primitive fallback.
- Anchor the final displayed historical segment and forecast at the same live quote; retain stored monthly observations and missing-month gaps.
- Draw a warmer, more restrained model band with subtle contours and finer bounded interpolation.
- Use consistent forecast dashes across month boundaries and a more subdued grid.
- No changes to economic simulation, forecast calculations, contracts, payments or save data.

## v0.5.7.3 — Visible navigation arrows and KPI spacing (2026-12-18)

- Render page navigation chevrons, directional key hints, flow arrows and button arrows with native line primitives rather than potentially unsupported font glyphs.
- Clearly distinguish usable and disabled pagination buttons.
- Increase bottom spacing on all KPI captions while preserving the approved dashboard and full-screen canvas.
- No changes to economic logic, contracts, payments or save data.

## v0.5.7.2 — Edge-to-edge canvas and native-style gray (2026-12-18)

- Remove the outer top/right/bottom margins; fill the available screen between native navigation and native bottom controls.
- Derive the native footer from validated button-container geometry, with a fallback matching the reported screen.
- Use LS25-style neutral charcoal (#222222), gray cards, borders and neutral text while retaining green selection and status accents.
- Test edge coverage, neutral canvas color, transformed input and text collision across all seven sections and both languages.
- No changes to the economy, contracts, save data or game version targets. Native playtesting remains required.

## v0.5.7.1 — Full-page layout and text collision hotfix (2026-12-18)

- Size the dashboard to the native menu paging viewport, retaining the native tab rail and footer.
- Normalize native font state, measure real text height and width, and clip to individual label cells.
- Separate the overview sector captions from their status values and the commodity names, mini-charts and percentages into distinct columns.
- Reserve gutters in contract, agriculture, industry and market tables.
- Regression checks include the peas −3.1% row and all four regional supply captions, wider/taller fonts, multiple viewport shapes, both languages and transformed click targets.
- No changes to the economy, contract logic or save format. Native game validation remains outstanding.

## v0.5.7.0 — Agricultural Market UI rework (2026-12-18)

- New dark green native dashboard across all seven sections and their detail views, based on the approved UI mockups.
- Native registered commodity icons in lists, commodity details, contracts, farming and chain diagrams; neutral fallback when a map provides no icon. Lazy texture handles are released on map unload.
- Original white three-bar Agricultural Market menu icon (transparent 64×64 DDS).
- Search, filters, pagination, forecast chart, stock levels, delivery windows, price comparisons, contract acceptance/settlement, map marking and diagnostic export use the new layout.
- Both German and English, native currency formatting and existing native input retained; Contracts precede Settings.
- Existing economy, price rolls, contract settlement, save schema and compatibility target unchanged. Native renderer falls back to the previous UI on unexpected errors.
- Automated UI checks use simulated native drawing and actual simulation fixtures; 26 UI states per language (52), 14 currency groups and 12 runtime audit groups passed. Native game validation remains outstanding.

## v0.5.6.4 — Currency display hotfix (2026-12-17)

- Respect the game currency in market prices, charts, forecasts, contracts, settlement and penalties using the GIANTS money formatter.
- Currency changes take effect when the interface redraws; no save migration or monetary simulation changes.
- Preserve modDesc 116 for the intended FS25 1.25.1.0 / 1.26.0.0 compatibility. Native game verification remains outstanding.

## v0.5.6.3 — Language and menu polish (2026-12-16)

- Complete the English instructions using the actual in-game captions; localise remaining player-facing settings responses and console messages.
- Localised fallback commodity names and virtual production buyer labels; preserve real map names and internal identifiers.
- Place Agricultural Market after Prices (fallback before Settings/Help); Contracts before Settings within our menu.
- No economy, balancing, or save schema changes. Native engine confirmation pending.

## v0.5.6.2 — FS25 1.26 compatibility update (2026-12-16)

- Target FS25 1.26.0.0 (modDesc 117). The official patch notes list no changes to the relevant market/contract scripting APIs; native game verification remains outstanding.
- Extended mock integration regression coverage for sparse fill type IDs up to 1023, name-based save/reload, native mission priority and settlement.
- Update both languages of the public documentation. No economy, localisation, contract rules, or save schema changes.

## v0.5.6.1 — Bilingual public alpha (2026-12-16)

- German and English localisation in one mod, selected from the FS25 game language at startup. English fallback for other configured languages.
- Translated menus, dynamic market articles, forecasts, contract terminology, virtual buyer display names, delivery/settlement messages, dates and number formatting.
- Fit longer English captions to menu and metric widths.
- Read-only presentation translation; the economy, canonical news topics, stable buyer IDs, native destination names, price rolls and save schema remain unchanged.
- Added German/English mock-render and localisation tests. Native game verification remains outstanding.


## v0.5.6.0 — First public alpha (2026-12-16)

First public release of Living Economy. It consolidates the 0.5.5.10 development build, including the latest contract price and quantity fixes. No new economic model changes or save schema changes have been introduced for this release.

- Dynamic regional commodity markets, stock and price history, virtual seasonal agriculture, consumer demand, supported industry chains and intra-month market activity.
- News, rumours, market analysis and forecasts with uncertainty estimates.
- Persistent, independently priced harvest forwards, procurement, private/business, emergency and recurring contracts.
- Map-aware wholesale lot sizing, stock/land estimates, actual selling-station delivery, automatic contract allocation, surplus payment, settlement, penalties and map marking.
- Separation of regional trading inventory and direct virtual stock pools.
- Automatic first activation, persistent market and contract data, and supported multifruit discovery.
- First public documentation (English and German), GPL-3.0-only source distribution, regression runner and reproducible ZIP build.
- Updated release version and public mod metadata. Multiplayer intentionally remains disabled.

Known limitations: see the README. This build is a public PC singleplayer alpha; the in-game interface is primarily German. No general map/mod compatibility guarantee.

### Update from development builds

Keep a full pre-update savegame backup. Existing accepted contracts, market history and settings are preserved. Open pre-0.5.5.10 offers that have not yet migrated receive one price recalculation when their station quote is available; migrated offers are not rolled again. Schema 7 stays unchanged.
