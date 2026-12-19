-- Isolated self-tests shipped with the existing runtime.
g_languageShort="en"
for _,name in ipairs({'MarketLocale','MarketEngine','WorldMarket','LiveMarket','MarketChart','MarketContracts','FarmEconomy','MarketUIData','AgrarMarketUI'}) do dofile('scripts/'..name..'.lua') end
local groups={
 {"World",LEWorldMarket,{"selftest","audit","industryAudit","ledgerAudit","stockAudit","farmAudit","stageAudit"}},
 {"Live",LELiveMarket,{"audit","forageAudit"}},
 {"Contracts",LEMarketContracts,{"audit"}},
 {"UI data",LEMarketUIData,{"selftest","trackingAudit"}}
}
for _,g in ipairs(groups) do for _,name in ipairs(g[3]) do
 assert(type(g[2][name])=='function');g[2][name]();print('PASS '..g[1]..' '..name)
end end
print('Passed 12 existing runtime audit groups')

-- Presentation-only live anchoring; missing observations remain gaps and the
-- legacy chart is unchanged unless explicitly asked for the live endpoint.
local history={{month=7,price=600},{month=9,price=720},{month=10,price=750}}
local future={{month=11,price=830,low=770,high=900},{month=12,price=850,low=740,high=950}}
local chart=LEMarketChart.layout(history,10,future,815,12,true)
assert(#chart.points==3 and chart.points[3].live and chart.points[3].month==10 and chart.points[3].price==815 and history[3].price==750)
assert(chart.points[1].month==7 and chart.points[2].month==9 and math.abs(chart.change-(750/720-1)*100)<1e-8)
local old=LEMarketChart.layout(history,10,future,815,12)
assert(old.points[3].price==750 and not old.points[3].live)
local missing=LEMarketChart.layout({{month=7,price=600}},10,nil,815,12,true)
assert(#missing.points==2 and missing.points[1].month==7 and missing.points[2].month==10)
local fresh=LEMarketChart.layout({},10,future,815,12,true)
assert(#fresh.points==1 and fresh.points[1].price==815 and fresh.forecast)
local unavailable=LEMarketChart.layout(history,10,nil,nil,12,true)
assert(unavailable.points[3].price==750 and not unavailable.points[3].live)
print('PASS Chart live origin and preserved history gaps / legacy layout')
