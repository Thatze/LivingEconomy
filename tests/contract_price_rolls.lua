-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2026 Living Economy contributors
for _,n in ipairs({'MarketEngine','WorldMarket','LiveMarket','MarketContracts'}) do dofile('scripts/'..n..'.lua') end
local C,B=LEMarketContracts,LEMarketContracts.board
local function near(a,b) assert(math.abs(a-b)<.00001,tostring(a)..' != '..tostring(b)) end
local ranges={harvest={-10,20},procurement={0,20},private={2,20},emergency={10,20},recurring={-5,15}}
local function check(o)
    local bounds=assert(ranges[o.kind]);local p=(o.price/o.market-1)*100
    assert(o.pricePolicy==1 and p>=bounds[1]-1e-6 and p<=bounds[2]+1e-6,o.kind..' '..p)
end
for k,bounds in pairs(ranges) do
    local min,max=math.huge,-math.huge;local unique={}
    for i=0,1000 do for _,f in ipairs({.75,1,1.25}) do for _,severity in ipairs({0,.5,1}) do
        local p=B.pricePercent(k,i/1000,f,severity)
        assert(p>=bounds[1] and p<=bounds[2])
        min=math.min(p,min);max=math.max(p,max);unique[p]=true
    end end end
    near(min,bounds[1]);near(max,bounds[2]);local count=0;for _ in pairs(unique) do count=count+1 end;assert(count>20)
end
assert(B.pricePercent('procurement',.05,1)==0 and B.pricePercent('procurement',.99,1)>=19)
assert(B.pricePercent('harvest',.5,1.2)>B.pricePercent('harvest',.5,.8))
assert(B.pricePercent('emergency',.5,1,1)>B.pricePercent('emergency',.5,1,0))
print('PASS: all five roll ranges, zero premium, rare high premium, forward forecast and emergency severity')
local rolls={}
for i=1,500 do local o={offerId=i,created=18,good='POTATO',kind='procurement',station='Landhandel',channel='wholesale'};local r=B.roll({worldSeed=38173},o);near(r,B.roll({worldSeed=38173},o));rolls[math.floor(r*10)]=true end
for i=0,9 do assert(rolls[i]) end
print('PASS: deterministic independent offer-ID rolls cover the distribution')
for _,t in ipairs({'Int','Float','String','Bool'}) do _G['setXML'..t]=function(x,k,v)x[k]=v end;_G['getXML'..t]=function(x,k)return x[k] end end
function hasXMLProperty(x,k)return x[k]~=nil end
local current=.395
local station={getName=function()return 'Landhandel' end,acceptedFillTypes={[1]=true,[2]=true,[3]=true},addFillLevelFromTool=function()end,getEffectiveFillTypePrice=function()return current end}
local ids={'POTATO','MILK','BARLEY'}
local function row(desired,stock) return {stock=stock,plan={target=desired*5,safety=desired},ref=desired,desired=desired,offer=0,sold=0,pending=0,player=0,farm=0,consumer=desired*.8,inputWanted=0} end
local function state()
    return {enabled=true,month=18,fieldArea=150,worldSeed=38173,regionScale=1,live={slot=0,rows={POTATO=row(400000,1600000),MILK=row(100000,400000),BARLEY=row(100000,0)},routes={}},goods={}}
end
local ctx={ownedArea=13.14,yields={POTATO=41000,BARLEY=6500},harvest={POTATO={5,6},BARLEY={4,5}}}
local function offers(s,stations) return B.offers(s,stations or {station},ids,1,nil,nil,ctx,{POTATO=90000}) end
local s=state();local seen,priceSet={},{}
for _,o in ipairs(offers(s)) do check(o);near(o.market,395);seen[o.kind]=true;if o.good=='POTATO' then priceSet[o.price]=true end end
for k in pairs(ranges) do assert(seen[k],'missing '..k) end
local unique=0;for _ in pairs(priceSet) do unique=unique+1 end;assert(unique>=4)
print('PASS: new regional and wholesale offers of all five types reference actual station quote; same commodity has varied rates')
-- Legacy XML with four identical-price open orders, and one accepted order.
s=state();local b=B.init(s);b.epoch=18;b.wholesaleEpoch=18;b.seq=5
for i=1,5 do
    local kind=i%2==1 and 'harvest' or 'procurement'
    b.orders[i]={offerId=i,created=18,station='Landhandel',buyer='Fernhandel Sonnenfeld',receiver='trade',good='POTATO',kind=kind,size='medium',amount=10000*i,price=387,market=395,gap=10000*i,acceptUntil=19,startMonth=kind=='harvest' and 28 or 18,deadline=kind=='harvest' and 29 or 19,status='offer',farm=1,channel='wholesale'}
end
local signed=assert(C.accept(s,b.orders[5]));near(signed.price,387)
local xml={};C.write(xml,s);local t=state();C.read(xml,t);s=t
offers(s,{}) -- station not ready
assert(B.find(s.contractBoard,1).pricePolicy==nil)
local snapshots,prices={},{}
for _,o in ipairs(offers(s)) do if o.offerId<=4 then
    check(o);near(o.market,395);near(o.amount,10000*o.offerId);assert(o.acceptUntil==19 and o.station=='Landhandel' and o.buyer=='Fernhandel Sonnenfeld')
    assert(o.startMonth==(o.kind=='harvest' and 28 or 18) and o.deadline==(o.kind=='harvest' and 29 or 19))
    snapshots[o.offerId]=o.price;prices[o.price]=true
end end
assert(snapshots[1] and snapshots[2] and snapshots[3] and snapshots[4]);local n=0;for _ in pairs(prices) do n=n+1 end;assert(n>=3)
near(C.find(s,signed.id).price,387);near(C.find(s,signed.id).market,395)
print('PASS: one-time old board migration, station deferral, dates and amounts preserved, signed price untouched')
local save={};C.write(save,s);local restored=state();C.read(save,restored);current=.5
for _,o in ipairs(offers(restored)) do if snapshots[o.offerId] then check(o);near(o.price,snapshots[o.offerId]);near(o.market,395);near(o.currentMarket,500) end end
near(C.find(restored,signed.id).price,387)
local fresh=assert(B.find(restored.contractBoard,2));local accepted=assert(C.accept(restored,fresh));near(accepted.price,snapshots[2]);assert(accepted.pricePolicy==1)
local x={};C.write(x,restored);local reloaded=state();C.read(x,reloaded);near(C.find(reloaded,accepted.id).price,snapshots[2]);assert(C.find(reloaded,accepted.id).pricePolicy==1)
print('PASS: persisted roll and signed price survive XML reload and live market change; comparison uses current quote')
