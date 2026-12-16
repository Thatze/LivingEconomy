-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2026 Living Economy contributors
-- Actual German/English render paths with the same model data and archived German event strings.
for _,n in ipairs({'MarketLocale','MarketEngine','WorldMarket','LiveMarket','MarketContracts','MarketChart'}) do dofile('scripts/'..n..'.lua') end
local E,W,C,L=LEMarketEngine,LEWorldMarket,LEMarketContracts,LEMarketLocale
local function state()
 local s=E.new(18,735,false);s.enabled=true;s.worldEnabled=true;s.virtualEnabled=true;s.balanceEnabled=true;s.eventsEnabled=true;s.chainsEnabled=true;s.forecastEnabled=true;s.fieldArea=100
 for _,n in ipairs({'WHEAT','BARLEY','OAT','MAIZE','CANOLA','MILK','FLOUR','BREAD','CHEESE'}) do local g=E.ensure(s,n);E.record(g,17,900);E.record(g,18,1000) end
 local g=s.goods.WHEAT;g.eventCode=4;g.eventSeverity=.25;g.eventUntil=20;g.virtualMonth=17;g.virtualUnmet=500;g.lastDesired=1000
 return s
end
local s=state()
local station={getName=function() return 'Bäckerei Brunner' end,price=0.4,isSellingPoint=true,acceptedFillTypes={[1]=true},addFillLevelFromTool=function()end,getEffectiveFillTypePrice=function(self)return self.price end}
s.live={slot=0,rows={WHEAT={stock=700000,plan={target=800000,safety=200000},ref=500000,desired=400000,offer=0,sold=0,pending=0,player=0,farm=0,consumer=300000,inputWanted=0}},routes={}}
local orders=C.board.offers(s,{station},{[1]='WHEAT'},1,nil,nil,{ownedArea=13.14},{WHEAT=0})
assert(#orders>0)
s.live=nil -- test all ordinary tabs without fabricated live ledger fields
local rendered={}
function setTextColor(...) end
function setTextBold(v) end
function drawFilledRect(...)end
function drawLine2D(...)end
function getTextWidth(size,t)return (utf8.len(t) or #t)*size*.36 end
function renderText(x,y,size,t)assert(type(t)=='string');rendered[#rendered+1]=t end
local function has(prefix) for _,v in ipairs(rendered) do if v:find(prefix,1,true) then return true end end end
local archive,oldHeadline
local savedBuyer=orders[1].buyer;local savedPrice=orders[1].price;local savedStation=orders[1].station
for _,lang in ipairs({'de','en'}) do
 g_languageShort=lang
 dofile('scripts/MarketUIData.lua');dofile('scripts/AgrarMarketUI.lua')
 local D,U=LEMarketUIData,LEAgrarMarketUI
 if lang=='de' then
  assert(D.num(12345.6,2)=='12.345,60' and D.date(19)=='Okt · Jahr 2')
  assert(D.title('WHEAT')=='Weizen' and D.title('POTATO')=='Kartoffeln' and D.title('WINTERWHEAT')=='Winterweizen' and D.title('STRAW')=='Stroh')
  archive=D.new();D.capture(s,archive)
 else
  assert(D.num(12345.6,2)=='12,345.60' and D.date(19)=='Oct · Year 2')
  assert(D.title('WHEAT')=='Wheat' and D.title('POTATO')=='Potatoes' and D.title('WINTERWHEAT')=='Winter wheat' and D.title('STRAW')=='Straw')
 end
 assert(D.selftest())
 local n;for _,event in ipairs(archive.news) do if event.kind=='event' and event.name=='WHEAT' then n=event;break end end
 assert(n and (D.topic(n.message)=='demandUp' or D.topic(n.message)=='demandDown'))
 local article=D.article(n)
 assert(article.title:find(lang=='de' and 'Nachfrage' or 'Demand',1,true))
 assert(#article.lead>30 and #article.outlook>30)
 if lang=='de' then oldHeadline=article.title else assert(oldHeadline~=article.title) end
 local m={state=s,uiArchive=archive,uiRevision=0,quote=function() return 1000 end,chartRange=function()end,contractOffers=function()return orders end,contractFarm=function()return 1 end,contractCommand=function()return 'OK' end,contractMapMark=function()return true,'OK' end,contractMapIsMarked=function()return false end}
 local u=U.new(m)
 local headings=lang=='de' and {'Regionale Wirtschaftslage','Marktpreis und Fundamentaldaten','Agrarmarkt-Nachrichten','Regionale Landwirtschaft','Industrie & Produktionsketten','Lieferverträge & Großaufträge','Living Economy – Einstellungen'} or {'Regional economy','Market price and fundamentals','Agricultural market news','Regional agriculture','Industry & production chains','Delivery contracts & wholesale orders','Living Economy – Settings'}
 for i=1,7 do
  rendered={};u.tab=i; U.draw(u);assert(#u.hits>=6 and #rendered>10,'tab '..i);assert(has(headings[i]),'missing tab '..lang..' '..headings[i])
 end
 u.tab=6;u.contractView='offers';u.offerItem=orders[1];u.contractSort='amount';rendered={};U.draw(u)
 assert(has(lang=='de' and 'Annahmefrist bis:' or 'Accept by:'))
 assert(has(lang=='de' and 'Markt aktuell:' or 'Current market:'))
 assert(has(lang=='de' and 'Verträge' or 'Contracts'))
 assert(has(lang=='de' and 'Meine Verträge' or 'My contracts'))
 assert(has(lang=='de' and 'Automatik: An' or 'Auto allocation: On'))
 -- Click internal tabs using the actual hit targets.
 U.click(u,.105+6*.113+.01,.77);assert(u.tab==7);rendered={};U.draw(u);assert(has(headings[7]))
 U.click(u,.105+5*.113+.01,.77);assert(u.tab==6)
 local complete={id=990,farm=1,good='WHEAT',station=savedStation,buyer=savedBuyer,status='completed',kind='procurement',amount=1000,delivered=1000,price=1234.56,market=1000,financial=1,created=s.month,startMonth=s.month,deadline=s.month+1}
 local contracts=C.init(s);contracts[#contracts+1]=complete
 u.contractView='own';u.contractItem=complete.id;u.contractPage=0;rendered={};U.draw(u)
 assert(has(lang=='de' and 'Vertrag abrechnen' or 'Settle contract'))
 table.remove(contracts)
 assert(L.buyer('Produktion POTATO Nordtal',D.title)==(lang=='de' and 'Produktion: Kartoffeln Nordtal' or 'Production: Potatoes Nordtal'))
 assert(orders[1].buyer==savedBuyer and orders[1].price==savedPrice and orders[1].station==savedStation)
end
assert(L.buyer('Pferdehof Sonnenberg')=='Horse farm Sonnenberg')
assert(L.buyer('Landhandel Eichenhof')=='Farm supply trader Eichenhof')
assert(savedStation=='Bäckerei Brunner')
print('PASS: German and English numbers, dates, commodities and archived news render from identical model data')
print('PASS: diagnostic UI selftest succeeds in both languages')
print('PASS: all seven tabs render with translated headings in both languages; contract price, IDs, buyer and station unchanged')
print('PASS: virtual buyer display is translated without changing real station names or stable buyer identities')

-- Actual command return values are rendered in settings and console. These
-- previously bypassed the locale dictionary in German mode.
local manager
function addModEventListener(v)manager=v end
dofile('scripts/MarketIntegration.lua')
for _,lang in ipairs({'de','en'}) do
 g_languageShort=lang
 manager.state=nil; manager.failed=false
 local unavailable=manager:balance('off')
 assert(unavailable==(lang=='de' and 'LEMarket: nicht verfügbar' or 'LEMarket: unavailable'),unavailable)
 manager.state={enabled=true,live={},goods={}}
 assert(manager:sales('off')==(lang=='de' and 'LEMarket: Live-Abrechnung zuerst deaktivieren' or 'LEMarket: disable live settlement first'))
 local prev=manager.watchSales;manager.watchSales=function()end;manager.advanceClock=function()end
 manager.state.live=nil
 local reply=manager:sales('on')
 assert(reply==(lang=='de' and 'LEMarket: Regionale Verkaufswirkung: An' or 'LEMarket: Regional sales impact: On'),reply)
 manager.state=state()
 local balance=0
 g_currentMission={getFarmId=function()return 1 end,isServer=true,addMoney=function(_,v)balance=balance+v end}
 MoneyType={MISSIONS=1}
 local c={id=1,farm=1,good='WHEAT',station='Bäckerei Brunner',status='completed',amount=1000,delivered=1000,price=1234.56,withheld=0,financial=1,created=18,deadline=19}
 local settled=manager:contractSettlement(c)
 assert(settled==(lang=='de' and 'Abgerechnet: 1.234,56 EUR (Strafe 0,00 EUR)' or 'Settled: 1,234.56 EUR (penalty 0.00 EUR)'),settled)
 assert(balance==1234.56 and c.status=='settled')
 manager.state=nil;manager.watchSales=prev
end
print('PASS: exact translated contract captions, native internal tab order, fallback commodity/buyer text and real settings feedback in both languages')
