-- Isolated self-tests shipped with the existing runtime.
g_languageShort="en"
for _,name in ipairs({'MarketLocale','MarketEngine','WorldMarket','LiveMarket','MarketChart','MarketContracts','MarketUIData','AgrarMarketUI'}) do dofile('scripts/'..name..'.lua') end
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
