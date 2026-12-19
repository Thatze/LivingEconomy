#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if command -v texlua >/dev/null; then lua=texlua; else lua=lua; fi
"$lua" tests/currency.lua en
"$lua" tests/currency.lua de
"$lua" tests/regression.lua
"$lua" tests/farm_economy.lua
"$lua" tests/market_coverage.lua
"$lua" tests/train_contracts.lua
"$lua" tests/foundations_forecast.lua
for lang in en de; do
    for viewport in standard wide compact screenshot fallback; do
        "$lua" tests/ui_design.lua "$lang" "" "$viewport"
    done
done
