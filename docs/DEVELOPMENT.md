# Development – 0.5.8.3

This GPL-3.0-only source package extends 0.5.6.4, previously reconstructed from the complete
Lua runtime and assets of the compatible 0.5.6.3 game release. The previous
standalone developer ZIP was inaccessible during this update; its extra
historical test fixtures and developer tooling are not included. The full
runtime sources, original license, both public READMEs and change history are
included, with new focused regression tests and a reproducible build.

## Run tests

From the repository root, run `bash tools/test.sh` (requires Lua 5.3+ or texlua).
The suite uses mocked game APIs and existing runtime audits. Its fake currency
conversion rates are deliberately different to detect duplicate conversions;
they are not actual game exchange rates. No tests run inside the GIANTS engine.

## Build

Run `python3 tools/build.py`. The output is `dist/FS25_LivingEconomy.zip`. Only
the runtime files and public documentation enter the playable archive.
Do not place the source archive in the mod folder.

## Currency architecture

`LEMarketLocale.money` delegates to `g_i18n:formatMoney` for amounts, precision,
grouping and selected currency. Unit and range labels are generated at draw time.
Raw state prices, contract amounts, accounting, trade volumes, logs and save
schema retain the same base units. No external exchange rates are introduced.
The native standard currency formatting call is documented on the GIANTS
Developer Network FS25 TextElement scripting page:
https://gdn.giants-software.com/documentation_scripting_fs25.php?category=43&class=497&version=script

## Manual acceptance

On backed-up saves in FS25 1.25.1.0 and 1.26.0.0, check that 0.5.8.3 loads; change
the currency in the game settings to USD, GBP and EUR and reopen the Agricultural
Market. Compare the same good's price with the native prices menu; inspect
forecasts, graph ticks, news, realized sales, offered and accepted contracts,
penalty confirmation and settlement. Check a completed contract's payout against
the base game's account change. Repeat with both German and English.
Multiplayer remains disabled. No native acceptance was performed in this build
environment.


## UI rework / native validation

`scripts/AgrarMarketDesign.lua` implements the approved 1600 × 900 dashboard
design using native drawing primitives across the entire free native menu canvas, reserving the tab rail and bottom controls. It is intentionally separate from economy/contract computation and
the legacy renderer. The latter is retained as a fallback; look for
`UI_DESIGN_FALLBACK` in log.txt if the older interface unexpectedly appears.
A new file is listed before MarketIntegration in modDesc.xml.

The HUD icon is obtained from the registered native fill type's
`hudOverlayFilename`; no game textures are bundled. Distinct overlay handles
are cached lazily and released through the frame detach path. Missing or
unreadable textures use a small neutral placeholder. The original white
menu icon is a transparent 64×64 ARGB8888 DDS.

The render harness in tests/ui_design.lua checks 26 states per language and per viewport (standard, ultrawide, compact, screenshot geometry and fallback) using
real simulation fixtures and mocked native primitives. It checks text bounds, pairwise label intersections, inherited renderer state, overview peas and regional supply captions,
no fallback, cache reuse and release, contract acceptance and map marking,
dropdown input and report export. This does not verify exact appearance or
texture availability in GIANTS. Native font metrics, resolution and game
UI scale may vary. Native validation: open each main section and subview on
1.25.1.0 and 1.26.0.0, including mod-map commodities. Test 1080p/1440p,
game UI scaling, mouse and keyboard, long product/buyer/station names,
currency, contract settlement, save/reload and screenshot/inspect log.txt.

The 0.5.7.6 viewport deliberately ignores padding in the native paging element.
Native paging/tab-list geometry determines the left edge; the native menu button
container is inferred from validated bottom-strip bounds and button ancestors.
When no such bounds are available, the fallback matches the 2048 × 1152
screenshot (134 px navigation rail, 42 px native bottom strip). The right and
top edges are flush, with no safety margin. Neutral canvas color is #222222.
The rail and native controls must be checked in-game at varied UI scales.

In 0.5.7.3, directional icons were native line primitives, including disabled
page controls, flow diagrams and footer key hints. Shared KPI cards reserve
at least 14 design units of bottom padding for measured secondary text.

In 0.5.7.6, original vector direction/point masks are area-sampled at four
subpixels per dimension, grouped into horizontal runs and cached by physical
pixel size. The native filled rectangle renderer draws the masks on whole
screen pixels. The font/texture/diagonal-line rendering dependencies for these
icons are gone. The active renderer reports `UI_GLYPH_RENDERER` once per cache
lifetime. The market chart still uses a shared live-price endpoint; model
band interpolation and forecast calculations are unchanged.

In 0.5.7.6, the Enter keycap uses native center/middle alignment and restores
the normal left/top text state after rendering. A measured fallback is used if
the native alignment constants are unavailable.

### Dropdown foreground isolation (0.5.7.7)

When a dropdown is requested, underlying text and native commodity icons are queued until its popup geometry is known. Elements intersecting the popup are not submitted; uncovered elements and the popup options are then drawn normally. This avoids dependence on cross-batch ordering between native font/image/rectangle drawing. An intersecting label is temporarily hidden as a whole; the next closed frame restores it. Modal hit zones and the rendered popup use the same bounds. Tests exercise all six popup variants (offers and own contracts) at five viewport configurations in both languages, validating submitted foreground, option labels, selection, dismissal and restoration. Native engine verification is still required.


## Farm and business model (0.5.8.0)

`scripts/FarmEconomy.lua` implements persistent virtual business state, bounded external trade,
smoothed crop price signals, read-only farm planning and persistent alerts. It is intentionally
not a real-world accounting or regional input-output model. Financial flows into the player's
farm remain handled by the existing guarded native settlement hook. Company capital/margin
are normalized virtual variables, not player cash. The local industry and consumer reserves
remain pooled at regional level; no native placeable capacity changes.

`texlua tests/farm_economy.lua` tests installment idempotence, framework minimums, loyalty,
immutable offers, target alerts, forecast isolation, delayed expansion and mid-month replay.
`texlua tests/longrun.lua all` runs the model audit (three scenarios of 1,200 months).
`texlua tests/crisis_audit.lua` runs controlled paired crash-recovery tests. The baseline
audit was run on version 0.5.7.7 before development. See the accompanying logs and report.
The 100-year tests use synthetic station and field-area inputs, not actual maps or the GIANTS engine.

Native acceptance: test a backed-up save with outstanding recurring contracts and a saved
mid-month checkpoint; inspect My Farm/alerts, accept a framework lot and settle its minimum,
deliver a full recurring installment, reload and verify that cash is unchanged after reloading,
and verify future orders from an expanding company. Try English and German game languages.

## My Farm navigation (0.5.8.1)

Field assignments are stored as optional `livingEconomy.business.fieldPlan(i)` records with farm, stable ID and crop. The computed acreage uses only unambiguous currently owned field IDs from the survey; assignment changes never mutate native objects. Older manual acreage is replaced only upon assigning that crop or explicitly clearing it. The batch harvest-price lookup uses the existing ensemble and current-quote adjustment; no changed market dynamics. Tests exercise search/filter/sort, modal popup paging and exclusive allocation.

## 0.5.8.2 – Profile 5 quantity coverage

Current price-table catalog is frozen when the live month opens; the saved rows identify the profile-5 replay catalog. Existing profile 1–4 checkpoints retain their calculation paths until the next closing. Known crop references and native single-output acyclic recipes have precedence. Niche roots use a shared wheat-throughput fallback budget; supported recipes consume real input quantities. Unresolved outputs receive estimated standalone market balance only. Silage variants use a single grass-equivalent pool with shared feed-route capacity. Native multi-output/cyclic/incomplete recipes do not become exact production chains. New market source metadata is recomputed from the save/map when opening the model. The same-map/recipe compatibility requirement for replay remains. See tests/market_coverage.lua and docs/TEST_REPORT_0.5.8.2.md.

## Train export and forecast checks (0.5.8.3)

`tests/train_contracts.lua` invokes the real integration against a mocked native train, station, money API and mission manager. The train calls the station as documented for `PlaceableTrainSystem:sellGoods` (GIANTS LUADOC FS25 script 1.20): https://gdn.giants-software.com/documentation_scripting_fs25.php?category=78&class=765&version=engine . Actual game versions/maps need manual acceptance. No native game files are included. `tests/foundations_forecast.lua` covers commissioning, persistence, real procurement budgets, forecast continuation, invalidation and async parity. Run `texlua tests/forecast_performance.lua` for a 113-market synthetic CPU benchmark. `texlua tests/market_coverage.lua long` runs three 100-year model regressions.
