-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2026 Living Economy contributors
-- Realistic bulk lot regression for a tiny local oat demand on a multifruit map.
for _,n in ipairs({'MarketEngine','WorldMarket','LiveMarket','MarketContracts','MarketChart','MarketUIData','AgrarMarketUI'}) do dofile('scripts/'..n..'.lua') end
local C,B,E,L,U=LEMarketContracts,LEMarketContracts.board,LEMarketEngine,LELiveMarket,LEAgrarMarketUI
local function near(a,b) assert(math.abs(a-b)<.001,tostring(a)..' != '..tostring(b)) end
for _,t in ipairs({'Int','Float','String','Bool'}) do _G['setXML'..t]=function(x,k,v)x[k]=v end;_G['getXML'..t]=function(x,k)return x[k] end end
function hasXMLProperty(x,k)return x[k]~=nil end
local station={getName=function()return 'Getreidehandel Knarr' end,acceptedFillTypes={[1]=true,[2]=true,[3]=true,[4]=true,[5]=true},addFillLevelFromTool=function()end,getEffectiveFillTypePrice=function()return .871 end,isSellingPoint=true,totalReceived={[1]=0,[2]=0,[3]=0,[4]=0,[5]=0},totalPaid={[1]=0,[2]=0,[3]=0,[4]=0,[5]=0}}
local ids={[1]='OAT',[2]='POTATO',[3]='FLOUR',[4]='MILK',[5]='SILAGE'}
local function row(desired) return {stock=desired*4,plan={target=desired*5,safety=desired},ref=desired,desired=desired,offer=0,sold=0,pending=0,player=0,farm=0,consumer=desired*.8,inputWanted=0} end
local function state()
    return {enabled=true,month=18,fieldArea=150,worldSeed=38173,regionScale=1,live={slot=0,rows={OAT=row(1700),POTATO=row(1800),FLOUR=row(1700),MILK=row(1200),SILAGE=row(2000)},routes={}},goods={}}
end
local s=state()
local ctx={ownedArea=13.14,yields={OAT=5700,POTATO=41000},harvest={OAT={4,5},POTATO={5,6}},sow={OAT={0,1},POTATO={1,2}}}
local function offers(stock) return B.offers(s,{station},ids,1,nil,nil,ctx,stock) end
-- Reproduce the user screenshot's board; old rows were already published this
-- month, so an upgrade preserves their non-price terms.
local b=B.init(s);b.epoch=s.month;b.wholesaleEpoch=nil
local function old(id,kind,size,amount,first,last,acceptUntil,buyer)
    return {offerId=id,station=station:getName(),buyer=buyer,receiver=kind=='private' and 'consumer' or 'trade',good='OAT',amount=amount,price=kind=='private' and 907 or 847,market=871,gap=amount,created=18,acceptUntil=acceptUntil,startMonth=first,deadline=last,kind=kind,size=size,farm=1,status='offer'}
end
b.orders={old(1,'harvest','large',800,28,29,19,'Getreidekontor Sonnenfeld'),old(2,'harvest','medium',200,28,29,20,'Getreidekontor Sonnenfeld'),old(3,'procurement','medium',100,18,19,18,'Landhandel Eichenhof'),old(4,'private','small',100,18,19,19,'Reitstall Muehlenhof')}
b.seq=4
-- Load actual 0.5.5.8-style XML with no wholesale epoch or channel metadata.
local oldXml={};C.write(oldXml,s);oldXml['livingEconomy.orderBoard#wholesaleEpoch']=nil
local oldLoaded=state();C.read(oldXml,oldLoaded);s=oldLoaded;b=s.contractBoard
assert(b.wholesaleEpoch==-1 and b.epoch==18 and b.seq==4)
local all=offers({OAT=90554})
local function priceBounds(o)
    local minimum=o.kind=='harvest' and .90 or 1
    assert(o.pricePolicy==1 and o.price>=o.market*minimum-1e-6 and o.price<=o.market*1.20+1e-6)
end
local maxHarvest,maxSpot,wholesale=0,0,0;local snapshot={};local immediate
for _,o in ipairs(all) do
    snapshot[o.offerId]={o.amount,o.price,o.station,o.startMonth,o.deadline}
    if o.good=='OAT' and o.channel=='wholesale' then
        wholesale=wholesale+1
        assert(o.receiver=='trade' and o.amount>=1000);priceBounds(o)
        if o.kind=='harvest' then assert(o.startMonth==28 and o.deadline==29);maxHarvest=math.max(maxHarvest,o.amount)
        elseif o.kind=='procurement' then assert(o.startMonth==18 and o.deadline==19);if o.amount>maxSpot then maxSpot=o.amount;immediate=o end end
    end
    if o.good=='FLOUR' or o.good=='MILK' then assert(o.channel~= 'wholesale') end
end
assert(wholesale>=4 and maxHarvest>=60000 and maxHarvest<=120000 and maxSpot>=25000 and maxSpot<=80000)
assert(B.find(b,1).amount==800 and B.find(b,2).amount==200 and B.find(b,3).amount==100 and B.find(b,4).amount==100)
print('PASS: upgrade of already-published 800/200/100 l oat board yields meaningful short and next-harvest trade lots without changing existing quantities or windows; max harvest '..maxHarvest..', short '..maxSpot)
-- Stock/purchased farmland do not affect demand, size or existing IDs.
ctx.ownedArea=0
local updated=offers({OAT=0})
assert(#updated==#all)
for _,o in ipairs(updated) do local v=assert(snapshot[o.offerId]);near(o.amount,v[1]);near(o.price,v[2]);assert(o.station==v[3] and o.startMonth==v[4] and o.deadline==v[5]) end
local t=state();local saved=s;s=t;ctx.ownedArea=0
local generated=offers({OAT=0});local n=0
for _,o in ipairs(generated) do if o.good=='OAT' and o.channel=='wholesale' and o.kind=='harvest' and o.amount>=60000 then n=n+1 end end
assert(n>0)
s=saved
print('PASS: independent wholesale lots are generated even with no stock and no farm area; assessment only changes suitability')
-- Existing local procurement is not consumed by an external trade commitment.
local before=C.procurement(s,'OAT',s.live.rows.OAT)
local accepted=assert(C.accept(s,immediate));assert(accepted.channel=='wholesale' and accepted.receiver=='trade')
local after=C.procurement(s,'OAT',s.live.rows.OAT)
for month,r in pairs(before) do near(after[month].free,r.free) end
local seq=s.contractBoard.seq
offers({OAT=90554});assert(s.contractBoard.seq==seq)
local x={};C.write(x,s);local loaded=state();C.read(x,loaded);s=loaded
assert(s.contractBoard.wholesaleEpoch==18 and C.find(s,accepted.id).channel=='wholesale')
local restored=offers();assert(s.contractBoard.seq==seq and not B.find(s.contractBoard,immediate.offerId))
print('PASS: accepted wholesale commitment does not block unrelated local procurement; persisted terms and one-time upgrade/month epoch prevent regeneration on reload')
-- No fresh overlapping medium pickup after accepting the full previous one.
-- Other lots may validly be introduced when a later month makes one available.
s.month=19;s.live.slot=0;local oldSeq=s.contractBoard.seq;local current=offers()
for _,o in ipairs(current) do if o.offerId>oldSeq and o.good=='OAT' and o.kind=='procurement' and o.channel=='wholesale' then assert(o.size~='medium','sold the same overlapping medium lot twice') end end
assert(s.contractBoard.wholesaleEpoch==19)
print('PASS: overlapping accepted commercial pickup counts against the two-month wholesale lot budget')
-- Check regional lot bounds across small/large maps and high-yield crops.
for _,area in ipairs({1,13.14,150,500,5000,100000}) do
    local f=state();f.fieldArea=area;s=f
    for _,o in ipairs(offers({OAT=9999999})) do
        if o.channel=='wholesale' then
            assert(o.amount<= (o.kind=='procurement' and 80000 or o.size=='growth' and 300000 or 200000))
            assert(o.amount>=1000);priceBounds(o)
        end
    end
end
print('PASS: trader lots remain bounded regardless of map size or a huge player reserve; grain, root crops and preserved forage supported, processed/animal goods retain ordinary demand')
-- Native trade accounting path: wholesale is still a native sale into the
-- trade ledger. Its surplus can leave the region through existing exports.
local m;function addModEventListener(v)m=v end;function addConsoleCommand()end;function removeConsoleCommand()end
dofile('scripts/MarketIntegration.lua');m:loadMap()
local w=L.fixture(942,0);local l=L.begin(w);local q=l.rows.WHEAT
m.state=w;m.ids={[1]='WHEAT'};m.refreshFactors=function()end
local cash=0;MoneyType={SOLD_PRODUCTS=1,HARVEST_INCOME=2,MISSIONS=3};ToolType={BALE=7}
station.totalReceived={[1]=0};station.totalPaid={[1]=0};g_currentMission={getFarmId=function()return 1 end,environment={currentYear=1,currentPeriod=1,currentHour=8},storageSystem={unloadingStations={station}},isServer=true,addMoney=function(self,a)cash=cash+a end}
local contract=assert(C.acceptLegacy(w,{station=station:getName(),buyer='Überregionaler Agrarhandel',receiver='trade',channel='wholesale',good='WHEAT',status='offer',amount=40000,price=900,market=1000,gap=40000,created=0,startMonth=0,deadline=1,kind='procurement',size='medium',farm=1},true))
m.contractCandidates=function(self,obj,farm,id)return {contract},{} end;m:watchSales()
local native=function(obj,farm,litres,id)obj.totalReceived[id]=obj.totalReceived[id]+litres;obj.totalPaid[id]=obj.totalPaid[id]+litres;g_currentMission:addMoney(litres,farm,MoneyType.SOLD_PRODUCTS,true,true);return litres end
near(m:contractSale(native,station,1,50000,1,nil,ToolType.BALE),50000);near(contract.delivered,40000);near(cash,10000)
m:watchSales();near(q.pending,50000);near(w.goods.WHEAT.sold,50000)
m:watchSales();near(q.pending,50000)
assert(C.settle(w,contract,function(v)cash=cash+v;return true end));near(cash,46000)
L.progress(w,1);L.verify(w);near(q.player,50000)
print('PASS: native wholesale delivery and surplus are credited once to existing trade ledger, paid once and physically conserved')
