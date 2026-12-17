# Changelog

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
