# Development – 0.5.6.4

This is a GPL-3.0-only hotfix source package reconstructed from the complete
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
the original runtime files and public documentation enter the playable archive.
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

On backed-up saves in FS25 1.25.1.0 and 1.26.0.0, check that 0.5.6.4 loads; change
the currency in the game settings to USD, GBP and EUR and reopen the Agricultural
Market. Compare the same good's price with the native prices menu; inspect
forecasts, graph ticks, news, realized sales, offered and accepted contracts,
penalty confirmation and settlement. Check a completed contract's payout against
the base game's account change. Repeat with both German and English.
Multiplayer remains disabled. No native acceptance was performed in this build
environment.
