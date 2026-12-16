-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2026 Living Economy contributors
-- Reproducible, offline pilot model stress test. Run from package root.
dofile('scripts/MarketEngine.lua');dofile('scripts/WorldMarket.lua')
local E,W=LEMarketEngine,LEWorldMarket
local names={};for n in pairs(E.virtualReference) do names[#names+1]=n end;table.sort(names)
local function near(a,b) assert(math.abs(a-b)<math.max(.00001,math.abs(a)*1e-10),a..' != '..b) end
print('mode,years,good,months,shortMonths,criticalMonths,offerSurplusMonths,produced,used,unmet,avgPriceFactor,avgFarmMonths,avgTradeMonths,loss,export,player,maxShortStreak')
for _,mode in ipairs({'quiet','events','player'}) do
 local sums={};for _,y in ipairs({1,3,5,10,20}) do sums[y]={} end
 for _,seed in ipairs({1234,24871,5643,909,71983}) do
  local s=E.new(0,seed,false);s.enabled=true;s.worldEnabled=true;s.virtualEnabled=true;s.ledgerEnabled=true;s.eventsEnabled=mode~='quiet';s.salesImpactEnabled=mode=='player';s.linksEnabled=true;s.chainsEnabled=true;s.industryEnabled=true;s.fieldArea=126.85921006066413;s.cropYields={WHEAT=8900,BARLEY=9600,OAT=5700,MAIZE=9200,CANOLA=5800};local stats={}
  for _,n in ipairs(names) do E.ensure(s,n); stats[n]={m=0,short=0,crit=0,surplus=0,prod=0,use=0,unmet=0,price=0,farm=0,trade=0,loss=0,export=0,player=0,streak=0,maxstreak=0} end
  if arg and arg[1]=='industry' then
   local recipes={}
   for _,pair in ipairs({{'WHEAT','FLOUR'},{'FLOUR','BREAD'},{'GOATMILK','GOATCHEESE'},{'CANOLA','CANOLA_OIL'}}) do
    E.ensure(s,pair[2]); recipes[#recipes+1]={inputs={{name=pair[1],value=10,amount=2,managed=true}},outputs={{name=pair[2],value=20,amount=1,managed=true}},cycles=100}
   end
   s.industryRecipes=W.buildIndustry(recipes); s.recipeLinks=W.buildLinks(recipes)
  end
  for m=1,240 do
   if mode=='player' and m%5==0 then E.recordSale(s,'WHEAT',E.reference(s,'WHEAT')*2,10000); E.recordSale(s,'SILAGE',E.reference(s,'SILAGE')*.8,10000) end
   assert(E.advance(s,m))
   for _,n in ipairs(names) do local g=s.goods[n];local z=stats[n];local ref=g.virtualReferenceUsed
    near(g.tradeOpening+g.virtualSold+g.tradePlayer-g.virtualBought-g.tradeExport,g.tradeStock);near(g.lastOpeningFarm+g.lastHarvest-g.virtualSold-g.lastLoss,g.farmStock);near(g.lastDesired,g.virtualBought+g.virtualUnmet)
    assert(g.tradeStock>=0 and g.farmStock>=0 and g.tradeStock<=g.tradeCapacityLitres+.00001 and g.farmStock<=g.tradeFarmCapacity+.00001 and g.virtualSold<=g.tradeOffer+.00001 and g.tradeOffer<=g.lastOpeningFarm+g.lastHarvest+.00001)
    z.m=z.m+1; local short=g.virtualUnmet>.001;z.short=z.short+(short and 1 or 0);z.streak=short and z.streak+1 or 0;z.maxstreak=math.max(z.maxstreak,z.streak);z.crit=z.crit+(g.tradeStock<g.tradeSafety and 1 or 0);z.surplus=z.surplus+(g.tradeOffer>g.virtualSold+.001 and 1 or 0);z.prod=z.prod+g.lastHarvest;z.use=z.use+g.virtualBought;z.unmet=z.unmet+g.virtualUnmet;z.price=z.price+E.effective(g,m,0,true,true);z.farm=z.farm+g.farmStock/ref;z.trade=z.trade+g.tradeStock/ref;z.loss=z.loss+g.lastLoss;z.export=z.export+g.tradeExport;z.player=z.player+g.tradePlayer
   end
   if sums[m/12] then for _,n in ipairs(names) do local dst=sums[m/12][n] or {};sums[m/12][n]=dst;for k,v in pairs(stats[n]) do if k=='maxstreak' then dst[k]=math.max(dst[k] or 0,v) else dst[k]=(dst[k] or 0)+v end end end end
  end
 end
 for _,y in ipairs({1,3,5,10,20}) do for _,n in ipairs(names) do local z=sums[y][n];print(string.format('%s,%d,%s,%d,%d,%d,%d,%.0f,%.0f,%.0f,%.4f,%.3f,%.3f,%.0f,%.0f,%.0f,%d',mode,y,n,z.m,z.short,z.crit,z.surplus,z.prod,z.use,z.unmet,z.price/z.m,z.farm/z.m,z.trade/z.m,z.loss,z.export,z.player,z.maxstreak)) end end
end
