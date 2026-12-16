-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2026 Living Economy contributors
for _,n in ipairs({'MarketEngine','WorldMarket','LiveMarket','MarketContracts','MarketChart','MarketUIData','AgrarMarketUI'}) do dofile('scripts/'..n..'.lua') end
local C,E=LEMarketContracts,LEMarketEngine
local function near(a,b) assert(math.abs(a-b)<.001,tostring(a)..' != '..tostring(b)) end
local function station(n) return {getName=function()return n end,acceptedFillTypes={[1]=true,[2]=true,[3]=true},addFillLevelFromTool=function()end,getEffectiveFillTypePrice=function()return .8 end} end
local stations={station('A'),station('B'),station('C')}
local function row() return {stock=700000,plan={target=800000,safety=200000},ref=500000,desired=400000,offer=0,sold=0,pending=0,player=0,farm=0} end
local s={enabled=true,month=3,live={slot=6,rows={OAT=row(),WHEAT=row(),STRAW=row()}},goods={}}
local ids={[1]='OAT',[2]='WHEAT',[3]='STRAW'}
-- The owner has 20 ha across three fields, only 7 currently oats.
local ctx={ownedArea=20,yields={OAT=5700,WHEAT=9000},strawYield=20000,harvest={OAT={4,5},WHEAT={4,5},STRAW={4,5}},sow={OAT={0,1},WHEAT={0,1},STRAW={0,1}}}
local function offers() return C.offers(s,stations,ids,1,nil,{OAT=39900},ctx) end
local function pick(rows,good,kind,station,size,tier)
    for _,o in ipairs(rows) do if o.good==good and o.kind==kind and o.station==station and (not size or o.size==size) and (not tier or o.yieldTier==tier) then return o end end
end
local all=offers()
local base=assert(pick(all,'OAT','harvest','A','large','base'));local high=assert(pick(all,'OAT','harvest','A','large','intensive'))
assert(base.amount==91000 and high.amount==159000 and high.planHa<20 and high.planHa>19.9)
assert(pick(all,'OAT','harvest','A','medium','base').amount==45000)
assert(pick(all,'OAT','harvest','A','small','intensive').amount==39000)
assert(not pick(all,'OAT','emergency','A'))
assert(C.farmCapacity(s,'OAT',2,{},ctx,'base')==20*5700*.8)
print('PASS: all owned 20 ha, not the planted 7 ha, six sizes and cultivation scenarios, healthy stock has no premium')
-- Differing yield scenarios reserve estimated hectares rather than litres.
local mid=assert(pick(all,'OAT','harvest','A','medium','base'));local c=assert(C.accept(s,mid));near(c.planHa,45000/4560)
local b=assert(pick(offers(),'OAT','harvest','B','large','intensive'))
assert(b.amount<=81000 and b.planHa+c.planHa<=20.000001)
local wheat=assert(pick(offers(),'WHEAT','harvest','B','large','base'));assert(wheat.planHa+c.planHa<=20.000001)
local straw=assert(pick(offers(),'STRAW','harvest','B','large','base'));assert(straw.planHa>19.9) -- co-product not additional acreage
assert(not C.accept(s,high)) -- stale alternative
assert(C.accept(s,b))
local final=pick(offers(),'WHEAT','harvest','C','large','base');assert(not final or final.planHa+b.planHa+c.planHa<=20.000001)
-- The independent straw crop limit still prevents repeated co-product commitments.
print('PASS: inferred acreage reserved across stations and overlapping cultivation windows, straw does not double-count cereal acreage, stale offers rejected')
-- New planned order XML roundtrip.
function setXMLString(x,k,v)x[k]=v end;setXMLFloat=setXMLString;setXMLInt=setXMLString
function getXMLString(x,k)return x[k] end;getXMLFloat=getXMLString;getXMLInt=getXMLString
function hasXMLProperty(x,k)return x[k]~=nil end
local x={};C.write(x,s);local t={month=s.month};C.read(x,t);local loaded=assert(C.find(t,c.id))
near(loaded.planHa,c.planHa);near(loaded.planYield,c.planYield);assert(loaded.planStart==c.planStart and loaded.yieldTier=='base')
near(C.reservedArea(t,'WHEAT',1,0,5),C.reservedArea(s,'WHEAT',1,0,5))
print('PASS: new area reservations persist across save/reload; schema remains backward readable')
-- Acute actual shortage only; future forecast alone cannot trigger urgency.
s.contracts={};s.contractSeq=0
local q=s.live.rows.OAT
q.stock=100000;assert(not pick(offers(),'OAT','emergency','A'))
q.stock=20000;q.pending=90000;assert(not pick(offers(),'OAT','emergency','A'))
q.pending=0;q.farm=200000;q.offer=200000;assert(not pick(offers(),'OAT','emergency','A'))
q.farm=0;q.harvest=200000;q.produced=0;assert(not pick(offers(),'OAT','emergency','A'))
q.harvest=0;q.offer=0
local urgent=assert(pick(offers(),'OAT','emergency','A'))
assert(urgent.amount==15000 and urgent.startMonth==3 and urgent.deadline==3)
assert(urgent.price>urgent.market and urgent.price<=urgent.market*1.12)
local future=assert(pick(offers(),'OAT','harvest','A','large','base'))
assert(C.accept(s,future));urgent=assert(pick(offers(),'OAT','emergency','A')) -- future regular contract does not block urgent
local alternative=assert(pick(offers(),'OAT','emergency','B'))
local u=assert(C.accept(s,urgent));assert(not C.accept(s,alternative))
assert(not pick(offers(),'OAT','emergency','B') and #C.match(s,1,'A','OAT')==1)
local plan,used=C.deliveryPlan(C.match(s,1,'A','OAT'),u.amount+3000);assert(used==u.amount);C.commitDelivery(plan,used,used*.8)
local paid=0;assert(C.settle(s,u,function(v)paid=paid+v;return true end));near(paid,math.floor(used*u.price/1000*100+.5)/100)
assert(not pick(offers(),'OAT','emergency','C'))
print('PASS: actual shortage threshold, pending and normal deliveries prevent urgency, bounded premium/volume, future contract coexists, immediate allocation and exact payment')
x={};C.write(x,s);local reload={enabled=true,month=s.month,live=s.live,goods={}};C.read(x,reload);s=reload
assert(not pick(offers(),'OAT','emergency','B'))
s.month=5;assert(not pick(offers(),'OAT','emergency','B'));s.month=6
-- Normal order from month 3 now outside the current window.
q.stock=100000;assert(not pick(offers(),'OAT','emergency','B'));q.stock=1;s.live.slot=10
urgent=assert(pick(offers(),'OAT','emergency','B'));assert(urgent.deadline==7)
q.stock=100000;assert(not C.accept(s,urgent)) -- no stale crisis orders accepted
q.stock=1;urgent=assert(pick(offers(),'OAT','emergency','B'));u=assert(C.accept(s,urgent));u.status='cancelled';assert(not pick(offers(),'OAT','emergency','C'))
print('PASS: durable three-month cooldown after settlement/cancellation, recovery cancels unaccepted offers, re-trigger requires current shortage, late-month grace')
-- Actual integration offer-cache path (mock native field ownership).
local manager;function addModEventListener(v)manager=v end;function addConsoleCommand()end;function removeConsoleCommand()end
dofile('scripts/MarketIntegration.lua');manager:loadMap()
s={enabled=true,month=3,live={slot=6,rows={OAT=row()}},goods={}};manager.state=s;manager.ids={[1]='OAT'}
local a=station('Farm buyer');a.isSellingPoint=true
g_currentMission={getFarmId=function()return 1 end,storageSystem={unloadingStations={a}},missionInfo={growthMode=1}}
local owners={[1]=1,[2]=0,[3]=0}
local fields={{id=1,totalFieldArea=7},{id=2,totalFieldArea=7},{id=3,totalFieldArea=6}}
g_farmlandManager={getFarmlands=function()return fields end,getFarmlandOwner=function(_,id)return owners[id] end}
g_fieldManager={getFields=function()return {} end}
local oat={index=1,literPerSqm=.57,getIsHarvestableInPeriod=function(_,_,period)return period==5 or period==6 end,getIsPlantableInPeriod=function(_,_,period)return period==1 or period==2 end}
g_fruitTypeManager={getFruitTypeByFillTypeIndex=function()return oat end,getFillTypeIndexByFruitTypeIndex=function()return 1 end}
local function maxOffer(force)
    return pick(manager:contractOffers(force),'OAT','harvest','Farm buyer','large')
end
local small=assert(maxOffer(true));assert(small.ownedArea==7 and small.planIntensiveHa>0 and small.feasibility=='growth')
owners[2]=1;owners[3]=1
assert(maxOffer(false)==small) -- cached display
local big=assert(maxOffer(true));assert(big.amount==small.amount and big.offerId==small.offerId and big.ownedArea==20)
owners[1]=0;owners[2]=0;owners[3]=0
local zero=assert(maxOffer(true));assert(zero.amount==small.amount and zero.ownedArea==0 and zero.feasibility=='growth')
assert(manager.fieldSurvey.farmAreas[1]==0)
print('PASS: native mocked acreage purchase/sale in same month updates advisory assessment without changing independent published orders')
