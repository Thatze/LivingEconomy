-- Repeatable 100-year model audit. Run from the runtime source directory.
g_languageShort='en'
for _,n in ipairs({'MarketLocale','MarketEngine','WorldMarket','LiveMarket','MarketChart','MarketContracts','MarketUIData'}) do dofile('scripts/'..n..'.lua') end
if io.open('scripts/FarmEconomy.lua','r') then dofile('scripts/FarmEconomy.lua') end
local E,W,L,C=LEMarketEngine,LEWorldMarket,LELiveMarket,LEMarketContracts
local goods={'WHEAT','BARLEY','OAT','MAIZE','CANOLA','MILK','SILAGE','DRYGRASS_WINDROW','GRASS_WINDROW','STRAW','FLOUR','BREAD','CAKE','POTATO','EGG'}
local base={WHEAT=750,BARLEY=700,OAT=850,MAIZE=650,CANOLA=1450,MILK=1300,SILAGE=300,DRYGRASS_WINDROW=160,GRASS_WINDROW=100,STRAW=100,FLOUR=1050,BREAD=2100,CAKE=5400,POTATO=400,EGG=2500,WINTERWHEAT=790}
local function setup(seed,area,multi)
 local s=L.fixture(seed,0);s.fieldArea=area;s.regionScale=area/320;s.eventsEnabled=true;s.linksEnabled=true;s.forecastEnabled=true
 s.activeNames={};for _,n in ipairs(goods) do E.ensure(s,n);s.activeNames[n]=true end
 if multi then E.ensure(s,'WINTERWHEAT');s.activeNames.WINTERWHEAT=true;s.multiCrops=W.buildMultifruit(s,{yields={WINTERWHEAT=8500,WHEAT=9000,OAT=5700,POTATO=41000,GRASS_WINDROW=12000},crops={WINTERWHEAT=area*.2,OAT=area*.1,POTATO=area*.1},harvest={WINTERWHEAT={4,5}},sow={WINTERWHEAT={6,7}}}) end
 s.quantityGraph=nil;if LEFarmEconomy then LEFarmEconomy.enable(s)end;return s
end
local function price(s,n)
 local g=s.goods[n];local q=s.live and s.live.rows[n]
 local x=q and {seed=g.seed,factor=g.factor,ledgerActive=1,tradePressure=L.pressure(q),chainCost=q.manufactured and 1 or g.chainCost} or g
 return base[n]*E.effective(x,s.month,360,true,s.chainsEnabled)
end
local function stations(s)
 local names=L.keys(s.activeNames);local ids,accepted={},{}
 for i,n in ipairs(names) do ids[i]=n;accepted[i]=true end
 local st={name='Audit Station',getName=function()return 'Audit Station' end,acceptedFillTypes=accepted,addFillLevelFromTool=function()end,getEffectiveFillTypePrice=function(_,id)return price(s,ids[id])/1000 end}
 return {st},ids
end
local function qty(v) return string.format('%.0f',v) end
local function run(label,seed,area,multi,stress,forecast)
 local s=setup(seed,area,multi);local st,ids=stations(s);local ctx={ownedArea=area*.05,yields={WHEAT=9000,OAT=5700,POTATO=41000,WINTERWHEAT=8500}}
 local stats,pred,scored={}, {},{n=0,hit=0,err=0,naive=0};local offerMax,offerSum,offerCount,duplicates=0,0,0,0
 local shocks,recoveries,actionGross=0,0,0;local pendingRecovery;local injected=0;local minArea,maxArea=1,1
 for n in pairs(s.activeNames) do stats[n]={min=math.huge,max=0,first=0,last=0,short=0,full=0,unmet=0,demand=0,run=0,long=0,sum=0} end
 for m=0,1199 do
  if stress and m%60==8 then
   W.startEvent(s,'WHEAT',s.goods.WHEAT,m,1,.35,5) -- before monthly plan
   pendingRecovery={m=m,need=0};shocks=shocks+1
  end
  local l=L.begin(s)
  if stress and m%12==5 then local q=l.rows.OAT;if q then local amount=math.min(area*5700*.18,q.ref*8);assert(E.recordSale(s,'OAT',amount,amount*price(s,'OAT')/1000));injected=injected+amount end end
  if m%12==0 then
   local offers=C.board.offers(s,st,ids,1,nil,nil,ctx,{OAT=90000})
   for _,o in ipairs(offers) do if o.good=='OAT' then offerMax=math.max(offerMax,o.amount);offerSum=offerSum+o.amount;offerCount=offerCount+1 end end
   if stress and #offers>0 then
    local pick;for _,o in ipairs(offers)do if o.good=='OAT' and o.startMonth<=m and o.amount<=90000 and o.kind=='procurement' then pick=o;break end end
    if pick then local c=C.accept(s,pick);if c then
       assert(not C.accept(s,pick),'repeat acceptance succeeded');duplicates=duplicates+1
       local plan,used=C.deliveryPlan(C.match(s,1,c.station,c.good),c.amount,m);assert(used<=c.amount+1e-6);C.commitDelivery(plan,used,used*price(s,c.good)/1000);assert(E.recordSale(s,c.good,used,used*price(s,c.good)/1000))
       C.settle(s,c,function(net)actionGross=actionGross+net;return true end);assert(not C.settle(s,c,function() error('duplicate payout')end))
    end end
   end
  else C.board.update(s,st,ids,1,nil,ctx) end
  if forecast and m%60==12 then
   local f=W.forecast(s,'WHEAT',price(s,'WHEAT'),6)
   for _,h in ipairs({1,3,6}) do pred[m+h]={price=f[h].price,low=f[h].low,high=f[h].high,naive=price(s,'WHEAT')} end
  end
  local p=pred[m];if p then local actual=price(s,'WHEAT');scored.n=scored.n+1;scored.hit=scored.hit+(actual>=p.low and actual<=p.high and 1 or 0);scored.err=scored.err+math.abs(actual-p.price)/actual;scored.naive=scored.naive+math.abs(actual-p.naive)/actual end
  L.progress(s,12);L.verify(s)
  for n,a in pairs(stats)do local q=l.rows[n];if q then local v=price(s,n)/base[n];assert(E.valid(v) and v>=.55 and v<=1.65);a.min=math.min(a.min,v);a.max=math.max(a.max,v);a.sum=a.sum+v
   if m<120 then a.first=a.first+v elseif m>=1080 then a.last=a.last+v end
   local short=q.unmet>q.desired*.05;if short then a.short=a.short+1;a.run=a.run+1;a.long=math.max(a.long,a.run)else a.run=0 end
   if q.stock>=q.plan.capacity*.95 then a.full=a.full+1 end;a.unmet=a.unmet+q.unmet;a.demand=a.demand+q.desired;a.imports=(a.imports or 0)+(q.imports or 0);a.exports=(a.exports or 0)+q.exports
  end end
  if pendingRecovery and m>=pendingRecovery.m+6 then local q=l.rows.WHEAT;if q.unmet<=q.desired*.05 then recoveries=recoveries+1;pendingRecovery=nil end end
  local f=s.goods.WHEAT.areaFactor;minArea=math.min(minArea,f);maxArea=math.max(maxArea,f)
  local virt=C.virtualPlan(s,l);assert(E.advance(s,m+1));C.closeVirtual(s,l,virt,m);C.expire(s);for _,c in ipairs(C.init(s))do if c.status=='expired' then C.settle(s,c,function()return true end)end end
 end
 print(('SCENARIO %s area=%s seed=%s months=1200 goods=%s'):format(label,area,seed,#L.keys(stats)))
 for _,n in ipairs(L.keys(stats)) do local a=stats[n];if a.demand>0 then print(('%s price %.3f..%.3f mean %.3f decade-change %+.1f%% short %.1f%% longest %dm full %.1f%% unmet-volume %.1f%% import %.1f%% export %.1f%%'):format(n,a.min,a.max,a.sum/1200,(a.last/math.max(a.first,1e-9)-1)*100,a.short/12,a.long,a.full/12,a.unmet/a.demand*100,(a.imports or 0)/a.demand*100,(a.exports or 0)/a.demand*100)) end end
 print(('OAT contracts n=%d mean=%s max=%s l area-factor-wheat %.3f..%.3f'):format(offerCount,qty(offerSum/math.max(1,offerCount)),qty(offerMax),minArea,maxArea))
 print(('FORECAST sampled=%d inside-band=%.1f%% MAPE=%.1f%% naive=%.1f%%'):format(scored.n,100*scored.hit/math.max(1,scored.n),100*scored.err/math.max(1,scored.n),100*scored.naive/math.max(1,scored.n)))
 print(('STRESS forced shocks=%d recovered after event=%d sale-litres=%s duplicate offer/payout rejections=%d fixed-contract-gross=%s'):format(shocks,recoveries,qty(injected),duplicates,qty(actionGross)))
 if s.business then for _,n in ipairs(L.keys(s.business))do local b=s.business[n];print(('COMPANY %s capacity %.2f utilisation %.2f margin %.3f'):format(n,b.factor,b.utilisation,b.margin))end end
 print('Conservation PASS; bounds PASS')
end
local arg1=arg and arg[1] or 'all'
if arg1=='all' or arg1=='small' then run('small',921,80,false,false,false) end
if arg1=='all' or arg1=='medium' then run('medium',119,320,false,false,true) end
if arg1=='all' or arg1=='large' then run('large-multifruit',2718,1280,true,true,false) end
local t=setup(777,320,false);t.goods.WHEAT.factor=1.6;t.goods.BARLEY.factor=.7;W.plan(t,0)
print(('PAIRED ACREAGE price wheat high barley low: wheat allocation %.3f barley %.3f'):format(t.goods.WHEAT.areaFactor,t.goods.BARLEY.areaFactor))
print('Gross revenue benchmark (nominal yields * illustrative regional base quotes; before expenses):')
for _,n in ipairs({'WHEAT','OAT','CANOLA','POTATO'}) do local y=(W.crops[n] and W.crops[n].yield or 41000);print(n,qty(y*base[n]/1000)..' currency/ha') end
