-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2026 Living Economy contributors
for _,n in ipairs({'MarketEngine','WorldMarket','LiveMarket','MarketContracts'}) do dofile('scripts/'..n..'.lua') end
local C,E=LEMarketContracts,LEMarketEngine
local function station(n) return {getName=function()return n end,acceptedFillTypes={[1]=true,[2]=true},addFillLevelFromTool=function()end,getEffectiveFillTypePrice=function()return .8 end} end
local stations={station('A'),station('B')}
local function row() return {stock=10000000,plan={target=17000000,safety=10000000},ref=5000000,desired=5000000,offer=0,sold=0,pending=0,player=0} end
local s={enabled=true,month=3,live={slot=6,rows={OAT=row(),FLOUR=row()}},industryRecipes={FLOUR={{inputs={{name='WHEAT'}}}}},goods={FLOUR={sold=0,lastSold=0}}}
local ids={[1]='OAT',[2]='FLOUR'}
local context={ownedArea=7,yields={OAT=10000},harvest={OAT={4,5}}}
local function offers(p,proj) return C.offers(s,stations,ids,1,proj,p or {OAT=70000},context) end
local function pick(list,good,kind,size,st) for _,o in ipairs(list) do if o.good==good and o.kind==kind and o.size==size and o.station==st and o.yieldTier~='intensive' then return o end end end
local rows=offers();local a=assert(pick(rows,'OAT','harvest','large','A'));local b=assert(pick(rows,'OAT','harvest','medium','B'))
assert(a.amount==56000 and b.amount==28000 and a.startMonth==4 and a.deadline==5)
assert(pick(rows,'OAT','harvest','small','A').amount==14000)
for _,o in ipairs(rows) do if o.good=='OAT' then assert(o.amount<=98000 and o.startMonth==4 and o.deadline==5 and o.kind=='harvest') end end
print('PASS: 7 ha / 70,000 l oats, 14k/28k/56k base offers (intensive up to 98k) despite multi-million regional demand; no immediate or annual crop bypass')
local first=assert(C.accept(s,b));assert(not C.accept(s,a))
local alt=assert(pick(offers(),'OAT','harvest','large','A'));assert(alt.amount==28000)
local second=assert(C.accept(s,alt));assert(not pick(offers(),'OAT','harvest','large','A'));assert(#C.match(s,1,'B','OAT')==0)
s.month=4;assert(#C.match(s,1,'B','OAT')==1);local p,u=C.deliveryPlan(C.match(s,1,'B','OAT'),first.amount+5000);assert(u==first.amount);C.commitDelivery(p,u,u*.75);assert(C.settle(s,first,function()return true end))
-- During the harvest, newly announced contracts apply to the following year,
-- while old accepted contracts remain deliverable until the agreed deadline.
local f,l=C.window(s,'OAT',true,context);assert(f==16 and l==17)
assert(#C.match(s,1,'A','OAT')==1);s.month=6;assert(#C.match(s,1,'A','OAT')==0)
print('PASS: farm-wide capacity across buyers, pre-window rejection, partial/over-delivery, established contracts unchanged and next season during harvest')
s.month=3;s.contracts={};s.contractSeq=0
local proj={FLOUR={}};for i=1,6 do proj.FLOUR[i]={price=1.25,flow={desired=5000000,target=17000000,stock=1,unmet=1000000}} end
rows=offers(nil,proj)
for _,o in ipairs(rows) do if o.good=='FLOUR' then assert(o.startMonth==s.month and o.amount<=120000 and o.price<o.market) end end
local c=assert(pick(rows,'FLOUR','processing','large','A'));assert(c.amount==30000)
local f1=assert(C.accept(s,c));local d=C.match(s,1,'A','FLOUR');assert(#d==1);local pp,uu=C.deliveryPlan(d,f1.amount);C.commitDelivery(pp,uu,uu*.8);assert(C.settle(s,f1,function()return true end))
assert(not pick(offers(),'FLOUR','processing','large','B'))
local remain=assert(pick(offers(),'FLOUR','annual','large','B'));assert(remain.amount==90000 and remain.price<remain.market)
print('PASS: intermediate goods flexible, no spot premium even with strong forecast and shortage, completed orders reserve overlapping production capacity')
local small=C.offers(s,stations,ids,1,nil,{},nil);for _,o in ipairs(small) do if o.good=='OAT' then assert(o.amount<=10000) end end
local cap,source=C.farmCapacity(s,'OAT',2,{},context);assert(cap==56000 and source=='owned-area')
local ss={month=11};local mixed={harvest={OAT={11,0,1}}};local a,b=C.window(ss,'OAT',false,mixed);assert(a==23 and b==25)
local yr={harvest={OAT={0,1,2,3,4,5,6,7,8,9,10,11}}};a,b=C.window(ss,'OAT',false,yr);assert(a==12 and b==14)
print('PASS: missing-data conservative fallback, full unplanted owned acreage, wraparound seasons and year-round maps')
s.month=3;s.contracts={};s.contractSeq=0
local function forwardPrice(ratio)
    local prediction={OAT={}}
    for i=1,6 do prediction.OAT[i]={price=ratio,flow={desired=5000000,target=17000000,stock=1000000,unmet=1000000}} end
    return assert(pick(offers(nil,prediction),'OAT','harvest','large','A'))
end
local lower=forwardPrice(.8);local higher=forwardPrice(1.2)
assert(lower.price<lower.market and higher.price>higher.market)
local accepted=assert(C.accept(s,lower));s.month=4
local settledPrice=accepted.price
local plan,used=C.deliveryPlan(C.match(s,1,'A','OAT'),accepted.amount)
assert(used==accepted.amount)
C.commitDelivery(plan,used,used*1.1)
local cash=0;assert(C.settle(s,accepted,function(amount) cash=cash+amount;return true end))
assert(math.abs(cash-used*settledPrice/1000)<.00001)
print('PASS: forward prices can be lower or higher than current spot; settlement uses accepted fixed price even if actual delivery quote is higher')
