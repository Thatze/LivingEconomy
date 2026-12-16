-- SPDX-License-Identifier: GPL-3.0-only
local path=assert(arg[1],"suite path required")
dofile('scripts/MarketLocale.lua')
table.remove(arg,1)
dofile(path)
