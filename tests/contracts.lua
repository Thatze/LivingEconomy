-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2026 Living Economy contributors
-- Run from package root: texlua tests/contracts.lua
local function near(a,b) assert(math.abs(a-b)<.00001,tostring(a)..' != '..tostring(b)) end
for _,name in ipairs({'MarketEngine','WorldMarket','LiveMarket','MarketChart','MarketContracts','MarketUIData','AgrarMarketUI'}) do dofile('scripts/'..name..'.lua') end
local C,U,E=LEMarketContracts,LEAgrarMarketUI,LEMarketEngine
assert(C.audit());print('PASS: calendar, categories, native-independent allocation and settlement audit')
local function row() return {stock=10000,plan={target=100000,safety=20000,procurement=40000},ref=100000,desired=20000,offer=10000,sold=0,pending=0} end
local s={enabled=true,month=20,live={slot=6,rows={WHEAT=row(),SILAGE=row(),POTATO=row(),FLOUR=row()}},industryRecipes={FLOUR={{inputs={{name='WHEAT'}}}}}}
local station={getName=function()return 'Muehle' end,acceptedFillTypes={[1]=true,[2]=true,[3]=true,[4]=true},addFillLevelFromTool=function()end,getEffectiveFillTypePrice=function()return 1 end,isSellingPoint=true,totalReceived={[1]=0,[2]=0,[3]=0,[4]=0},totalPaid={[1]=0,[2]=0,[3]=0,[4]=0}}
local ids={[1]='WHEAT',[2]='SILAGE',[3]='POTATO',[4]='FLOUR'}
assert(#C.offers(s,{station},ids,nil)==0);assert(#C.offers(s,{station,station},ids,1)==0)
local offers=C.offers(s,{station},ids,1);local long;for _,o in ipairs(offers) do if o.good=='SILAGE' and o.kind=='long' then long=o end end
assert(long and long.deadline-long.startMonth==5 and long.amount>0)
local proj={WHEAT={}};for i=1,6 do proj.WHEAT[i]={price=1.1,flow={target=200000,stock=10000,procurement=10000,unmet=5000}} end
local f=C.offers(s,{station},ids,1,proj);assert(#f>0)
local function offer(g,amt,start,deadline,st,farm,price,kind) return {station=st or 'Muehle',good=g,status='offer',amount=amt,price=price or 1000,market=900,gap=amt*2,created=s.month,startMonth=start or s.month,deadline=deadline or s.month+2,kind=kind or 'flex',farm=farm or 1} end
local wheat=C.accept(s,offer('WHEAT',2000));local silage=C.accept(s,offer('SILAGE',1000));local potato=C.accept(s,offer('POTATO',1000,s.month+1,s.month+2));assert(wheat and silage and potato and not C.accept(s,offer('WHEAT',2000)))
assert(#C.match(s,1,'Muehle','POTATO')==0 and #C.match(s,2,'Muehle','WHEAT')==0 and #C.match(s,1,'wrong','WHEAT')==0)
local other=C.accept(s,offer('WHEAT',2000,nil,nil,'Other'));assert(other and #C.match(s,1,'Muehle','WHEAT')==1)
-- Actual integration wrapper with mocked native counters, money and source methods.
local m;function addModEventListener(v)m=v end;function addConsoleCommand()end;function removeConsoleCommand()end
dofile('scripts/MarketIntegration.lua');m:loadMap();m.state=s;m.ids=ids
local cash=0;local nativeCalls=0;MoneyType={SOLD_PRODUCTS=1,HARVEST_INCOME=2,MISSIONS=3};ToolType={BALE=7};local nativeMissions={};g_missionManager={getMissions=function()return nativeMissions end}
g_currentMission={getFarmId=function()return 1 end,environment={currentYear=2,currentPeriod=9,currentHour=8},storageSystem={unloadingStations={station}},isServer=true,addMoney=function(self,a,farm,kind,...)cash=cash+a;nativeCalls=nativeCalls+1 end}
local originalMoney=g_currentMission.addMoney
local original=function(self,farm,l,id) self.totalReceived[id]=self.totalReceived[id]+l;self.totalPaid[id]=self.totalPaid[id]+l*.9;g_currentMission:addMoney(l*.9,farm,MoneyType.SOLD_PRODUCTS,true,true);return l,'native' end
station.addFillLevelFromTool=original
local v={state=1,id=1};Dischargeable={DISCHARGE_STATE_OFF=0,DISCHARGE_STATE_OBJECT=1};g_localPlayer={getCurrentVehicle=function()return v end}
function v:getCurrentDischargeNode()return {}end;function v:getDischargeTargetObject()return {target=station}end;function v:getDischargeFillType()return self.id end;function v:getDischargeState()return self.state end
function v:dischargeToObject(l) return station:addFillLevelFromTool(1,l,self.id) end
local originalDischarge=v.dischargeToObject
m:syncContractProbe();assert(v.dischargeToObject~=originalDischarge)
-- unverified production sale, then a verified partial and oversupply
station:addFillLevelFromTool(1,100,1);near(cash,90);near(wheat.delivered,0)
local a,b=v:dischargeToObject(500);near(a,500);assert(b=='native');near(cash,90);near(wheat.delivered,500);near(wheat.withheld,450)
v:dischargeToObject(2000);near(cash,540);near(wheat.delivered,2000);assert(wheat.status=='completed');near(silage.delivered,0);near(other.delivered,0)
assert(m:contractCommand('settle',wheat.id):find('Abgerechnet'));near(cash,2540);assert(wheat.status=='settled');near(C.relation(s,1,'Muehle').score,5)
m:contractCommand('settle',wheat.id);near(cash,2540)
-- alternative product at same station, and future window early delivery
v.id=3;v:dischargeToObject(500);near(cash,2990);near(potato.delivered,0)
v.id=2;v:dischargeToObject(400);near(cash,2990);near(silage.delivered,400)
-- free sales toggle; native mission exclusion; normal non-selected sale
m:contractCommand('off');v:dischargeToObject(100);near(cash,3080);near(silage.delivered,400);m:contractCommand('on')
nativeMissions[1]={farmId=1,getWasStarted=function()return true end};v:dischargeToObject(100);near(cash,3170);near(silage.delivered,400);nativeMissions={}
-- Bale path, without selected vehicle. Same station and correct farm, native tool type.
station:addFillLevelFromTool(1,100,2,nil,ToolType.BALE);near(silage.delivered,500);near(cash,3170)
-- Failure of unverified native-money path must not advance contract, and native return preserved.
local bad=function(self,farm,l,id) self.totalReceived[id]=self.totalReceived[id]+l;self.totalPaid[id]=self.totalPaid[id]+l*.8;g_currentMission:addMoney(l*.9,farm,MoneyType.SOLD_PRODUCTS,true,true);return l end
m:clearContractProbe();station.addFillLevelFromTool=bad;m:syncContractProbe();v:dischargeToObject(100);near(cash,3260);near(silage.delivered,500);assert(g_currentMission.addMoney==originalMoney)
m:clearContractProbe();station.addFillLevelFromTool=original
-- Technical failure: cancellation pays only verified deliveries and waives penalty; no adverse relationship effect.
assert(m:contractCommand('cancel',silage.id):find('Abgerechnet'));near(cash,3760);near(silage.penalty,0);assert(silage.technicalHold==1);near(C.relation(s,1,'Muehle').score,5);m:contractCommand('cancel',silage.id);near(cash,3760)
-- Expired empty contract: 10% remaining liability; repeated settlement impossible.
s.month=23;C.expire(s);assert(potato.status=='expired');assert(m:contractCommand('settle',potato.id):find('Abgerechnet'));near(cash,3660)
assert(g_currentMission.addMoney==originalMoney and station.addFillLevelFromTool==original and v.dischargeToObject==originalDischarge)
print('PASS: native trailer, two goods at same station, partial, excess, exact payout, wrong station, early window, free sale, missions, bale, fail-open native money, cancellation, expiry, no duplicate, cleanup')
-- Pallet path with scope, same exact station, no vehicle discharge; direct calls remain free sales.
s.month=20;local flour=C.accept(s,offer('FLOUR',1000));local trigger={target=station,unloadPallets=function(self,l)return station:addFillLevelFromTool(1,l,4)end};station.unloadTriggers={trigger};local originalPallet=trigger.unloadPallets;m:syncContractProbe();trigger:unloadPallets(1200);near(flour.delivered,1000);near(cash,3840);assert(flour.status=='completed');m:clearContractProbe();assert(trigger.unloadPallets==originalPallet)
print('PASS: pallet trigger scope and surplus')
-- PF scoped separate bonus and base sale: both held proportionally. Ordinary sale fallback if unknown type without PF.
local pf=C.accept(s,offer('SILAGE',1000));g_modIsLoaded={FS25_precisionFarming=true};local pfOriginal=function(self,farm,l,id)local x=original(self,farm,l,id);g_currentMission:addMoney(l*.09,farm,9,true);return x end
station.addFillLevelFromTool=pfOriginal;m:syncContractProbe();v.id=2;v:dischargeToObject(1200);near(pf.delivered,1000);near(pf.withheld,990);near(cash,4038);m:clearContractProbe();g_modIsLoaded={};station.addFillLevelFromTool=original
print('PASS: PF-style scoped bonus, proportional surplus')
-- Persist and restore old/new states, virtual plans and closed virtual contracts.
local plan=C.virtualPlan(s,s.live);assert(plan.WHEAT and plan.WHEAT.target>0);local t=plan.WHEAT.target;s.live.rows.WHEAT.sold=t;C.closeVirtual(s,s.live,plan,s.month);assert(s.contractVirtual.WHEAT.success==1);C.closeVirtual(s,s.live,plan,s.month);assert(s.contractVirtual.WHEAT.success==1);assert(C.virtualPlan(s,s.live).WHEAT.target==t)
local x={};for _,t in ipairs({'Int','Float','String'}) do _G['setXML'..t]=function(x,k,v)x[k]=v end;_G['getXML'..t]=function(x,k)return x[k] end end;function hasXMLProperty(x,k)return x[k]~=nil end
C.write(x,s);local loaded={month=s.month};C.read(x,loaded);assert(C.find(loaded,wheat.id).status=='settled');near(C.find(loaded,wheat.id).settlement,2000);assert(loaded.contractVirtual.WHEAT.success==1);near(loaded.contractVirtualOpen.WHEAT.target,t);near(C.relation(loaded,1,'Muehle').score,C.relation(s,1,'Muehle').score)
x['livingEconomy.contractTrial.contract(0)#financial']=nil;local old={month=s.month};C.read(x,old);assert(C.find(old,wheat.id).status=='historical' and not C.invoice(C.find(old,wheat.id)))
print('PASS: closed/active invoices, legacy non-financial migration, virtual frozen plan, no duplicate month close, relationship XML roundtrip')
-- UI hitboxes across all 3 views. No real engine graphics required.
local manager={state=s,contractOffers=function()return offers end,contractFarm=function()return 1 end,contractCommand=function()return 'test' end}
function setTextColor()end;function setTextBold()end;function renderText()end;function drawFilledRect()end;function drawLine2D()end
local u=U.new(manager);u.tab=6
for _,view in ipairs({'offers','own','virtual'}) do u.contractView=view;u.hits={};U.contracts(u,s);for i,a in ipairs(u.hits) do for j=i+1,#u.hits do local b=u.hits[j];assert(not (math.min(a.x+a.w,b.x+b.w)-math.max(a.x,b.x)>1e-8 and math.min(a.y+a.h,b.y+b.h)-math.max(a.y,b.y)>1e-8),'overlapping click targets '..view) end end end
print('PASS: offer, own and virtual UI click regions')
-- A 120-month paired simulation: virtual contracts are a classification of real
-- AI procurement and cannot introduce additional litres or mutate forecast RNG.
local L=LELiveMarket;local a,b=L.fixture(372,0),L.fixture(372,0);a.eventsEnabled=true;b.eventsEnabled=true
local successes,failures=0,0
for month=0,119 do
    local live=L.begin(a);local plan=C.virtualPlan(a,live);assert(C.virtualPlan(a,live).WHEAT==nil or C.virtualPlan(a,live).WHEAT.target==plan.WHEAT.target)
    assert(E.advance(a,month+1) and E.advance(b,month+1));C.closeVirtual(a,live,plan,month)
    for n,r in pairs(a.contractVirtual) do assert(r.delivered<=r.target+1e-8);if r.month==month then assert(r.delivered<=live.rows[n].sold+1e-8) end end
    for n,g in pairs(a.goods) do if g.ledgerActive==1 then near(g.tradeStock,b.goods[n].tradeStock);near(g.farmStock,b.goods[n].farmStock);near(g.virtualSold,b.goods[n].virtualSold) end end
end
for _,r in pairs(a.contractVirtual) do successes=successes+r.success;failures=failures+r.failed end
assert(successes>0);print('PASS: 120-month paired virtual-contract simulation, physical stock/AI sales identical, completed='..successes..', missed='..failures)
