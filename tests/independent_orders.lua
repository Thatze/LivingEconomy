-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2026 Living Economy contributors
-- Run from package root: texlua tests/independent_orders.lua
for _,n in ipairs({'MarketEngine','WorldMarket','LiveMarket','MarketContracts','MarketChart','MarketUIData','AgrarMarketUI'}) do dofile('scripts/'..n..'.lua') end
local C,B,E,L,U=LEMarketContracts,LEMarketContracts.board,LEMarketEngine,LELiveMarket,LEAgrarMarketUI
local function near(a,b) assert(math.abs(a-b)<.001,tostring(a)..' != '..tostring(b)) end
for _,t in ipairs({'Int','Float','String','Bool'}) do _G['setXML'..t]=function(x,k,v)x[k]=v end;_G['getXML'..t]=function(x,k)return x[k] end end
function hasXMLProperty(x,k)return x[k]~=nil end
local ids={[1]='OAT',[2]='WHEAT',[3]='FLOUR',[4]='MODITEM'}
local station={getName=function()return 'Landhandel' end,acceptedFillTypes={[1]=true,[2]=true,[3]=true,[4]=true},addFillLevelFromTool=function()end,getEffectiveFillTypePrice=function()return 1 end,isSellingPoint=true,totalReceived={[1]=0,[2]=0,[3]=0,[4]=0},totalPaid={[1]=0,[2]=0,[3]=0,[4]=0}}
local function row() return {stock=700000,plan={target=800000,safety=200000},ref=500000,desired=400000,offer=0,sold=0,pending=0,player=0,farm=0,consumer=300000,inputWanted=100000} end
local s={enabled=true,month=3,live={slot=0,rows={OAT=row(),WHEAT=row(),FLOUR=row()},routes={{out='BREAD',inputs={FLOUR=1}}}},goods={}}
local ctx={ownedArea=7,yields={OAT=10000,WHEAT=10000},harvest={OAT={4,5},WHEAT={4,5}},sow={OAT={0,1},WHEAT={0,1}}}
local function offers(stock) return B.offers(s,{station},ids,1,nil,nil,ctx,stock) end
local function pick(rows,good,kind,size) for _,o in ipairs(rows) do if o.good==good and o.kind==kind and (not size or o.size==size) then return o end end end
local a=offers({OAT=25000});local big=assert(pick(a,'OAT','harvest','large'));assert(big.amount>70000 and big.feasibility=='growth' and big.startMonth>s.month)
assert(pick(a,'MODITEM','private') or pick(a,'MODITEM','procurement'));local priv=assert(pick(a,'OAT','private'));assert(priv.receiver=='consumer' and priv.buyer~=priv.station and priv.price>priv.market)
assert(not pick(a,'OAT','emergency'));local rec=assert(pick(a,'FLOUR','recurring'));assert(rec.receiver=='industry' and rec.receiverOut=='BREAD' and rec.amount%rec.installments==0)
assert(pick(a,'OAT','harvest','small').stockAmount==25000)
print('PASS: independent regional sizes exceed farm capacity; unproduced/index goods, healthy private demand, industry recurrence and stock hints')
local snapshot={};for _,o in ipairs(a) do snapshot[o.offerId]={o.amount,o.price,o.station,o.buyer} end
s.live.rows.OAT.player=12345;s.live.rows.OAT.stock=780000;ctx.ownedArea=40;station.getEffectiveFillTypePrice=function()return 2 end
for _,o in ipairs(offers({OAT=500000})) do local v=assert(snapshot[o.offerId]);near(o.amount,v[1]);near(o.price,v[2]);assert(o.station==v[3] and o.buyer==v[4]) end
local sq=s.contractBoard.seq;assert(#B.offers(s,{},ids,1,nil,nil,ctx)==0);assert(B.find(s.contractBoard,big.offerId));assert(#offers()>0 and s.contractBoard.seq==sq)
local want=big.amount;local fixed=big.price;big.amount=1;big.price=99;local accepted=assert(C.accept(s,big));near(accepted.amount,want);near(accepted.price,fixed);assert(not C.accept(s,big));assert(not B.find(B.init(s),big.offerId))
for _,o in ipairs(offers()) do assert(snapshot[o.offerId]) end
print('PASS: sale, station price, acreage, inventory and acceptance never reroll existing terms; authoritative acceptance prevents stale/tampered prices')
local b=B.init(s);local expired=assert(b.orders[1]);expired.takeMonth=s.month;expired.takeSlot=2
local x={};C.write(x,s);local t={month=s.month,enabled=true,live=s.live,goods={}};C.read(x,t);s=t
local restored=assert(B.find(B.init(s),expired.offerId));assert(restored.buyer==expired.buyer and restored.acceptUntil==expired.acceptUntil and restored.takeSlot==2)
assert(C.find(s,accepted.id).buyer==accepted.buyer);s.live.slot=2;offers();assert(not B.find(B.init(s),expired.offerId));assert(s.contractBoard.taken>=1)
local seq=s.contractBoard.seq;offers();assert(s.contractBoard.seq==seq)
print('PASS: XML roundtrip of stable board, virtual competition expiry and relationships; no immediate replacement')
local recurring=assert(pick(offers(),'FLOUR','recurring'));local c=assert(C.accept(s,recurring));local installment=c.amount/c.installments
local now=s.month;near(C.due(c,now),installment)
local plan,used=C.deliveryPlan(C.match(s,1,station:getName(),'FLOUR'),installment*2,now);near(used,installment);C.commitDelivery(plan,used,used*.8)
near(C.due(c,now),0);assert(#C.match(s,1,station:getName(),'FLOUR')==0)
s.month=now+2;near(C.due(c,s.month),installment*2)
local kept=nil;for _,o in ipairs(s.contractBoard.orders) do if o.acceptUntil>=s.month and not o.takeMonth then kept=o;break end end
local oldSeq=s.contractBoard.seq;offers();assert(s.contractBoard.epoch==s.month and s.contractBoard.seq>oldSeq)
if kept then assert(B.find(B.init(s),kept.offerId));assert(C.accept(s,kept)) end
print('PASS: monthly installments cannot be delivered early; missed installments catch up; monthly wave preserves unexpired offers')
-- Physical conservation and live checkpoint roundtrip.
local w=L.fixture(921,0);local l=L.begin(w);local q=l.rows.WHEAT
assert(q.consumer>0 and q.inputWanted>0)
assert(E.recordDirectSale(w,'WHEAT',150000,150000,'consumer'));assert(E.recordDirectSale(w,'WHEAT',160000,160000,'industry'))
assert(E.recordSale(w,'WHEAT',25000,25000));near(w.goods.WHEAT.sold,335000)
L.progress(w,1);L.verify(w);near(q.directConsumerReceived,150000);near(q.directIndustryReceived,160000);near(q.player,25000)
assert(q.directConsumerUsed>0 and q.directIndustryUsed>0 and q.directConsumerStock>0 and q.directIndustryStock>0)
assert(E.recordDirectSale(w,'WHEAT',900,900,'consumer'));x={};L.write(x,w);local copy=L.clone(w);copy.live=nil;copy.liveRestore=nil;L.read(x,copy);assert(L.restore(copy));L.verify(copy)
for _,n in ipairs({'stock','directConsumerStock','directIndustryStock','directConsumerUsed','directIndustryUsed','directConsumerPending','player'}) do near(copy.live.rows.WHEAT[n],q[n]) end
assert(E.advance(w,1) and E.advance(copy,1));L.verify(w);L.verify(copy)
for _,n in ipairs({'tradeStock','directConsumerStock','directIndustryStock'}) do near(w.goods.WHEAT[n],copy.goods.WHEAT[n]) end
print('PASS: consumer and industry direct pools conserve litres, exclude central trade receipts and survive live XML replay/month rollover')
-- Native wrapper: direct/normal and mixed trade receipts, two contracts at same station.
local m;function addModEventListener(v)m=v end;function addConsoleCommand()end;function removeConsoleCommand()end
dofile('scripts/MarketIntegration.lua');m:loadMap();m.state=L.fixture(942,0);L.begin(m.state);m.ids=ids;m.refreshFactors=function()end
local cash=0;MoneyType={SOLD_PRODUCTS=1,HARVEST_INCOME=2,MISSIONS=3};ToolType={BALE=7}
local owned={ownerFarmId=1,fillLevels={[2]=25000},fillTypes={[1]=true}}
local other={ownerFarmId=2,fillLevels={[2]=999999}};local unknown={fillLevels={[2]=123456}}
local extra={fillLevels={[2]=5000}}
g_currentMission={getFarmId=function()return 1 end,environment={currentYear=1,currentPeriod=1,currentHour=8},storageSystem={unloadingStations={station},storages={owned,other,unknown}},placeableSystem={placeables={{ownerFarmId=1,spec_silo={storages={owned,extra}}}}},isServer=true,addMoney=function(self,a)cash=cash+a end}
local stock=assert(m:contractStock(1));near(stock.WHEAT,30000);near(stock.OAT,0);assert(stock.FLOUR==nil)
print('PASS: farm ownership, duplicate storage, known empty and unknown stock detection')
local function manual(kind,receiver,amount,deadline)
    return assert(C.acceptLegacy(m.state,{station='Landhandel',buyer='Kunde '..receiver,good='WHEAT',status='offer',amount=amount,price=1200,market=900,gap=amount,created=0,startMonth=0,deadline=deadline,kind=kind,receiver=receiver,farm=1},true))
end
local direct=manual('private','consumer',15000,1);local trade=manual('procurement','trade',10000,0)
m.state.contractPriority=direct.id;assert(C.match(m.state,1,'Landhandel','WHEAT')[1]==direct)
m.contractCandidates=function(self,obj,farm,id)return C.match(self.state,farm,obj:getName(),self.ids[id]),{} end
m:watchSales()
local native=function(obj,farm,l,id) obj.totalReceived[id]=obj.totalReceived[id]+l;obj.totalPaid[id]=obj.totalPaid[id]+l*.9;g_currentMission:addMoney(l*.9,farm,MoneyType.SOLD_PRODUCTS,true,true);return l end
near(m:contractSale(native,station,1,40000,2,nil,ToolType.BALE),40000)
near(direct.delivered,15000);near(trade.delivered,10000);near(cash,13500);near(m.state.live.rows.WHEAT.directConsumerPending,15000)
m:watchSales();near(m.state.live.rows.WHEAT.pending,25000);near(m.state.goods.WHEAT.sold,40000);m:watchSales();near(m.state.goods.WHEAT.sold,40000)
assert(C.settle(m.state,direct,function(v)cash=cash+v;return true end));assert(C.settle(m.state,trade,function(v)cash=cash+v;return true end));near(cash,43500)
x={};C.write(x,m.state);local r={month=0};C.read(x,r);assert(r.contractPriority==direct.id and C.find(r,direct.id).receiver=='consumer')
print('PASS: native priority, mixed direct/trade/surplus, observed counter deduplication, paid only surplus until settlement and persisted metadata')
-- New-board UI hit regions.
function setTextColor()end;function setTextBold()end;function renderText()end;function drawFilledRect()end;function drawLine2D()end
local ui=U.new({state=s,contractOffers=offers,contractFarm=function()return 1 end,contractCommand=function()return 'test' end})
for _,view in ipairs({'offers','own','virtual'}) do ui.contractView=view;ui.hits={};U.contracts(ui,s);for i,a in ipairs(ui.hits) do for j=i+1,#ui.hits do local z=ui.hits[j];assert(not (math.min(a.x+a.w,z.x+z.w)-math.max(a.x,z.x)>1e-8 and math.min(a.y+a.h,z.y+z.h)-math.max(a.y,z.y)>1e-8),'overlap '..view) end end end
print('PASS: independent board UI click regions')
-- New public board, not the legacy generator: genuine shortage and cooldown.
local emergencyState={enabled=true,month=20,live={slot=0,rows={OAT=row()}},goods={}}
local function urgency() return pick(B.offers(emergencyState,{station},{[1]='OAT'},1,nil,nil,{ownedArea=0}), 'OAT','emergency') end
assert(not urgency());local e=emergencyState.live.rows.OAT;e.stock=1
local urgent=assert(urgency());assert(urgent.amount>0 and urgent.amount<=50000 and urgent.price>=urgent.market*1.10-1e-6 and urgent.price<=urgent.market*1.20+1e-6)
e.pending=100000;assert(not urgency());e.pending=0;assert(not urgency()) -- withdrawn offer cannot reroll
emergencyState.month=21;urgent=assert(urgency());local emergencyContract=assert(C.accept(emergencyState,urgent));emergencyContract.status='cancelled';assert(not urgency())
emergencyState.month=23;assert(not urgency());emergencyState.month=24;assert(urgency())
print('PASS: new board acute shortage regardless of farm size, withdrawal on recovery, no same-month reroll, three-month cooldown')
