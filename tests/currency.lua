-- Run from repository root with texlua tests/currency.lua [en|de].
local language=(arg and arg[1]) or 'en'
g_languageShort=language
local files={'MarketLocale','MarketEngine','WorldMarket','LiveMarket','MarketChart','MarketContracts','FarmEconomy','MarketUIData','AgrarMarketUI','AgrarMarketDesign','MarketIntegration'}
for _,name in ipairs(files) do assert(loadfile('scripts/'..name..'.lua')) end
local manager
function addModEventListener(v) manager=v end
for _,name in ipairs(files) do dofile('scripts/'..name..'.lua') end
local Locale,E,W,C,D,U=LEMarketLocale,LEMarketEngine,LEWorldMarket,LEMarketContracts,LEMarketUIData,LEAgrarMarketUI
local groups=0
local function check(name,fn) fn(); groups=groups+1; print('PASS '..language..' '..name) end
local unit,symbol,rate=1,'€',1
local calls={}
GS_MONEY_EURO,GS_MONEY_DOLLAR,GS_MONEY_POUND=1,2,3
g_gameSettings={getValue=function(_,key) assert(key=='moneyUnit');return unit end}
-- Deliberately different fake rates prove that rendering uses the engine result
-- rather than merely replacing a symbol or converting twice. These are NOT game rates.
g_i18n={formatMoney=function(_,v,d,withSymbol,group)
    assert(type(v)=='number' and type(d)=='number' and group==true)
    calls[#calls+1]={v,d,withSymbol}
    local amount=string.format('%.'..d..'f',v*rate)
    return withSymbol and (symbol..amount) or amount
end}
local function switch(i,s,r) unit,symbol,rate=i,s,r end
check('native format EUR/USD/GBP and live change',function()
 for _,v in ipairs({{1,'€',1},{2,'$',2},{3,'£',.5},{1,'€',1}}) do
    switch(table.unpack(v))
    assert(Locale.money(1000)==symbol..string.format('%.0f',1000*rate))
    assert(Locale.money(1000,2)==symbol..string.format('%.2f',1000*rate))
    assert(Locale.money(-10,2)==symbol..string.format('%.2f',-10*rate))
    assert(Locale.money(1000,0,false)==string.format('%.0f',1000*rate))
    assert(Locale.priceUnit()==symbol..(language=='de' and '/1.000 l' or '/1,000 l'))
    assert(Locale.moneyRange(100,200)==Locale.money(100)..'–'..Locale.money(200))
    assert(Locale.money(0)==symbol..'0')
 end
 local n=#calls;assert(Locale.money(nil)=='–' and Locale.money(0/0)=='–' and Locale.money(math.huge)=='–' and #calls==n)
end)
check('native API absent and failing fallback',function()
 local old=g_i18n; g_i18n=nil
 for _,v in ipairs({{1,'€',1},{2,'$',2},{3,'£',.5}}) do
    switch(table.unpack(v)); assert(Locale.currencySymbol()==symbol)
    assert(Locale.money(1234.5,2)==(language=='de' and '1.234,50 ' or '1,234.50 ')..symbol)
 end
 g_i18n={formatMoney=function()error('not initialized')end}
 assert(Locale.money(10)=='10 £')
 g_i18n=old
end)
local s=E.new(10,735,false);s.enabled=true
local good=E.ensure(s,'WHEAT')
good.sold,good.paid,good.lastSold,good.lastPaid=12000,1234.50,2000,333
check('sales stats and untouched monetary values',function()
 for _,v in ipairs({{1,'€',1},{2,'$',2},{3,'£',.5}}) do
    switch(table.unpack(v));local a,b=LEMarketChart.salesLines(s,'WHEAT',language=='de')
    assert(a:find(Locale.money(good.paid,2),1,true));assert(b:find(Locale.money(good.lastPaid,2),1,true))
    assert(good.paid==1234.50 and good.lastPaid==333 and good.sold==12000)
 end
end)
local rendered={}
function setTextColor()end
function setTextBold()end
function drawLine2D()end
function drawFilledRect()end
function renderText(_,_,_,t) rendered[#rendered+1]=t end
function getTextWidth(size,t)return #t*size*.18 end
local function contains(v) for _,t in ipairs(rendered) do if t:find(v,1,true) then return true end end return false end
local offer={created=10,startMonth=10,deadline=12,acceptUntil=11,farm=1,station='Grain Mill',good='WHEAT',status='offer',amount=10000,price=1000,market=900,currentMarket=900,gap=20000,kind='procurement',size='medium',offerId='test',buyer='Landhandel Test',receiver='trade'}
local mock={state=s,contractOffers=function()return {offer} end,contractFarm=function()return 1 end}
local ui=U.new(mock);ui.tab=6;ui.offerItem=offer
check('rendered contract offer, market comparison and fixed total',function()
 for _,v in ipairs({{1,'€',1},{2,'$',2},{3,'£',.5}}) do
    switch(table.unpack(v));rendered={};U.draw(ui);assert(not ui.designFailed,ui.designFailed)
    assert(contains(Locale.money(1000)..Locale.volumeUnit()))
    assert(contains(Locale.money(900)))
    assert(contains(Locale.money(10000)))
    assert(offer.price==1000 and offer.amount==10000 and offer.market==900)
 end
end)
check('rendered cancellation and payment settlement without double conversion',function()
 local o={created=10,startMonth=10,deadline=12,farm=1,station='Grain Mill',good='WHEAT',status='offer',amount=1000,price=1000,market=900,gap=2000}
 local c=C.accept(s,o);assert(c);ui.contractView='own';ui.contractItem=c.id
 local cash=0;MoneyType={MISSIONS=1};g_currentMission={isServer=true,addMoney=function(_,amount)cash=cash+amount end}
 manager.state=s;manager.contractFarm=function()return 1 end
 for _,v in ipairs({{1,'€',1},{2,'$',2},{3,'£',.5}}) do
    switch(table.unpack(v));rendered={};U.draw(ui);assert(not ui.designFailed,ui.designFailed)
    assert(contains(Locale.money(100)))
 end
 switch(2,'$',2);c.delivered=200;c.status='expired'
 local net,penalty=C.invoice(c);assert(net==120 and penalty==80)
 local msg=manager:contractSettlement(c)
 assert(cash==net and msg:find(Locale.money(net,2),1,true) and msg:find(Locale.money(penalty,2),1,true))
 g_currentMission=nil;MoneyType=nil
end)
check('chart ticks are native converted numbers',function()
 switch(2,'$',2);rendered={};local graph=LEMarketChart.layout({{month=9,price=1000},{month=10,price=1100}},10,nil,nil,12)
 U.plot(.1,.2,.7,.4,graph,s,12)
 assert(contains(Locale.money(graph.low,0,false)));assert(contains(Locale.money(graph.high,0,false)))
end)
check('news and forecast text',function()
 local f={{price=1200,low=1000,high=1500}}
 for _,v in ipairs({{1,'€',1},{2,'$',2},{3,'£',.5}}) do
    switch(table.unpack(v)); local text=D.analysisOutlook(s,'WHEAT',f,1000)
    assert(text:find(Locale.money(1200),1,true));assert(f[1].price==1200)
 end
end)
print('Passed '..groups..' currency groups ('..language..')')
