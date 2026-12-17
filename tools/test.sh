#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if command -v texlua >/dev/null; then lua=texlua; else lua=lua; fi
"$lua" tests/currency.lua en
"$lua" tests/currency.lua de
"$lua" tests/regression.lua
