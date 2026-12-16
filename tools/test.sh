#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
set -euo pipefail
cd "$(dirname "$0")/.."
LUA_BIN="${LUA_BIN:-texlua}"
python3 tools/check_locale.py
out="test-output"
mkdir -p "$out"
printf 'for _,p in ipairs(arg) do assert(loadfile(p),p) end\nprint("Syntax OK")\n' > "$out/syntax.lua"
"$LUA_BIN" "$out/syntax.lua" scripts/*.lua tests/*.lua
for suite in contracts mission_coexistence procurement multifruit contract_map contract_balance emergency_area independent_orders contract_presentation wholesale_lots contract_price_rolls localisation test; do
  echo "Testing $suite"
  "$LUA_BIN" tools/run_suite.lua "tests/$suite.lua" > "$out/$suite.log" 2>&1 || { tail -50 "$out/$suite.log"; exit 1; }
done
grep -hE '^PASS|^OK' "$out"/*.log | wc -l | awk '{print $1 " test groups passed"}'
