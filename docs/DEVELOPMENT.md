# Development

## Layout

- `scripts/MarketLocale.lua`: German source text and English display translations; loaded before all UI modules. Do not translate canonical saved strings, station names or simulation keys.

- `modDesc.xml`: metadata and ordered Lua entry points.
- `scripts/MarketEngine.lua`, `WorldMarket.lua`, `LiveMarket.lua`: market and commodity-flow model.
- `scripts/MarketContracts.lua`: contract board, price rules, delivery and persistence model.
- `scripts/MarketIntegration.lua`: FS25 integration, save/load, sale handling and diagnostics.
- `scripts/MarketChart.lua`, `MarketUIData.lua`, `AgrarMarketUI.lua`, `gui/`: market UI and chart.
- `tests/`: local Lua model and mocked integration regression suites. The optional `longrun.lua` stress test is separate.
- `tools/`: local regression runner and deterministic release builder.

## Validate and build

From the repository root, with Python 3 and a Lua interpreter that provides `texlua`:

```sh
bash tools/test.sh
python3 tools/build.py
```

The regression runner checks each suite, writes transient logs to `test-output/`, and stops on failure. Set `LUA_BIN` to a compatible Lua interpreter if needed. Run `texlua tests/longrun.lua` separately for the optional stress model.

The builder produces `dist/FS25_LivingEconomy.zip`, with the mod descriptor at the ZIP root and an explicit allowlist of runtime files. It verifies packaging integrity, the referenced source paths and the multiplayer descriptor. It excludes tests, old development reports, local logs, saves and repository metadata from the playable mod.

The release targets FS25 1.26.0.0 (modDesc 117); [official game patch notes](https://www.farming-simulator.com/changelogs/fs25.php). The suite includes sparse fill type indices up to 1023, introduced by game patch 1.25.1.0.

The offline suites use mocked game APIs where needed. They do not replace testing inside FS25.

## Release procedure

1. Update `modDesc.xml` and the version constant in `MarketIntegration.lua`; update the version assertion in `tests/test.lua` and public documentation.
2. Run the full regression suite; build the mod.
3. Test on a backed-up singleplayer save: fresh activation, old-save update, contract delivery and settlement, regular sales, save/reload and logs. Verify native missions retain priority.
4. Create a Git tag for the matching source (e.g. `v0.5.6.3`); attach the unmodified `dist/FS25_LivingEconomy.zip` to the matching GitHub release. The source must correspond to the distributed ZIP.
5. Update the changelog and document limitations. Do not publish private diagnostics or player saves.

## Diagnostics

`leMarketExport` and the settings export provide useful diagnostic reports. Historical developer commands remain available to support advanced troubleshooting, but the normal game requires none. Commands that change market state or run activation/test modes should be used only on separate development saves.

## Contribution scope

Bug fixes and reproducible feedback are welcome. Multiplayer is not yet supported; synchronised state, per-farm ownership, server authority and delivery settlement require design and tests before enabling it.
