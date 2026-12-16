-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2026 Living Economy contributors
-- Run from package root: texlua tests/multifruit.lua
for _,n in ipairs({'MarketEngine','WorldMarket','LiveMarket','MarketChart','MarketContracts','MarketUIData','AgrarMarketUI'}) do dofile('scripts/'..n..'.lua') end
local E,W,L,C,D=LEMarketEngine,LEWorldMarket,LELiveMarket,LEMarketContracts,LEMarketUIData
local function near(a,b,tol) assert(math.abs(a-b)<(tol or .00001),tostring(a)..' != '..tostring(b)) end
local s=L.fixture(712,16);s.regionMode='auto';s.fieldArea=1000;s.eventsEnabled=false
for _,n in ipairs({'WINTERWHEAT','WINTERBARLEY','RYE','SPELT','TRITICALE','ALFALFA_WINDROW','CLOVER_WINDROW','MOD_NEW_CROP','STRAW','GRASS_WINDROW','DRYGRASS_WINDROW','SILAGE','CATCH_ONLY','MOD_UNVERIFIED'}) do E.ensure(s,n) end
local survey={area=1000,crops={WHEAT=100,WINTERWHEAT=220,RYE=80,ALFALFA_WINDROW=50},yields={WHEAT=9000,WINTERWHEAT=10500,WINTERBARLEY=9500,RYE=8500,SPELT=8000,TRITICALE=9500,ALFALFA_WINDROW=11000,CLOVER_WINDROW=9500,MOD_NEW_CROP=22000,CATCH_ONLY=4000,GRASS_WINDROW=12000},strawYields={WHEAT=30000,WINTERWHEAT=32000,RYE=28000},sow={WINTERWHEAT={6,7},MOD_NEW_CROP={1}},harvest={WINTERWHEAT={4,5},MOD_NEW_CROP={8,9}},catchCrops={CATCH_ONLY=true}}
local defs,source,pool=W.buildMultifruit(s,survey);assert(source=='field-survey');near(pool,800);assert(defs.WINTERWHEAT and defs.RYE and defs.MOD_NEW_CROP and defs.ALFALFA_WINDROW and not defs.CATCH_ONLY and not defs.MOD_UNVERIFIED);assert(defs.WINTERWHEAT.ha>defs.WHEAT.ha)
local area=0;for _,q in pairs(defs) do area=area+q.ha;local v=0;for _,w in pairs(q.harvest) do v=v+w end;near(v,1) end;near(area,pool);near(defs.WINTERWHEAT.ref,defs.WINTERWHEAT.ha*10500/12);assert(defs.WINTERWHEAT.source=='native-harvest' and defs.RYE.source=='model-calendar');assert(defs.STRAW.ha==0)
print('PASS: generic multifruit detection, observed crop mix, finite shared area, native and fallback calendars, no duplicate straw acreage')
-- Previous model checkpoint can still be replayed before activating the new model.
local function xmlMock() for _,t in ipairs({'Int','Float','String','Bool'}) do _G['setXML'..t]=function(x,k,v)x[k]=v end;_G['getXML'..t]=function(x,k)return x[k] end end;function hasXMLProperty(x,k)return x[k]~=nil end end
xmlMock();local old=L.begin(s);L.progress(s,3);assert(not old.rows.WINTERWHEAT);local x={};L.write(x,s);local t=L.clone(s);t.live=nil;t.liveRestore=nil;L.read(x,t);assert(L.restore(t));assert(L.signature(t.live)==L.signature(old));near(t.live.rows.WHEAT.stock,old.rows.WHEAT.stock);assert(E.advance(s,17));local oldStock=s.goods.WHEAT.tradeStock
s.multiCrops=defs;s.multiYear=math.floor(s.month/12);s.plantYear=-1;s.quantityGraph=nil;for n in pairs(defs) do s.goods[n].areaFactor=1 end
local function input(name,amount)return{name=name,amount=amount,value=amount,managed=true}end
s.industryRecipes=W.buildIndustry({{inputs={input('WINTERWHEAT',2)},outputs={input('FLOUR',1)},cycles=1000},{inputs={input('WHEAT',2)},outputs={input('FLOUR',1)},cycles=1000}})
s.recipeLinks=W.buildLinks({{inputs={input('WINTERWHEAT',2)},outputs={input('FLOUR',1)},cycles=1000},{inputs={input('WHEAT',2)},outputs={input('FLOUR',1)},cycles=1000}})
local live=L.begin(s);assert(live.rows.WINTERWHEAT and live.rows.MOD_NEW_CROP and live.rows.ALFALFA_WINDROW and not live.rows.MOD_UNVERIFIED);near(live.rows.WHEAT.opening,oldStock);local found=false;for _,r in ipairs(live.routes) do if r.out=='FLOUR' and r.inputs.WINTERWHEAT then found=true end end;assert(found)
local start,h,kind=C.window(s,'WINTERWHEAT');assert(kind=='harvest' and start==28 and h==29);assert(C.category(s,'WINTERWHEAT')=='crop');assert(C.category(s,'ALFALFA_WINDROW')=='animal');local first,last=C.harvestWindow('MOD_NEW_CROP',17,s);assert(first==20 and last==21)
local station={getName=function()return 'Mühle' end,acceptedFillTypes={[1]=true,[2]=true},addFillLevelFromTool=function()end,getEffectiveFillTypePrice=function()return .65 end}
local offers=C.offers(s,{station},{[1]='WINTERWHEAT',[2]='MOD_NEW_CROP'},1,nil);local picked;for _,v in ipairs(offers) do if v.good=='WINTERWHEAT' and v.kind=='harvest' then picked=v;break end end;assert(picked and picked.amount>0);local c=assert(C.accept(s,picked));assert(#C.match(s,1,'Mühle','WINTERWHEAT')==0);local delivery=L.clone(s);delivery.month=c.startMonth;local dc=C.find(delivery,c.id);local p,n=C.deliveryPlan(C.match(delivery,1,'Mühle','WINTERWHEAT'),dc.amount+500);assert(n==dc.amount);C.commitDelivery(p,n,n*.65);assert(dc.status=='completed');local paid=0;assert(C.settle(delivery,dc,function(v)paid=paid+v;return true end));near(paid,dc.amount*dc.price/1000);assert(not C.settle(delivery,dc,function()error('duplicate')end));assert(E.recordSale(s,'WINTERWHEAT',1000,650));L.progress(s,3);L.verify(s)
print('PASS: old checkpoint, new ledger/recipe route, distinct calendar, contract generation, allocation and single payout')
-- Config is exact in XML and does not rely on a fresh map survey mid-month.
x={};L.write(x,s);C.write(x,s);t=L.clone(s);t.live=nil;t.liveRestore=nil;t.multiCrops=nil;t.multiYear=nil;t.quantityGraph=nil;L.read(x,t);C.read(x,t);assert(L.restore(t));assert(t.multiCrops.WINTERWHEAT.ref==s.multiCrops.WINTERWHEAT.ref);assert(L.signature(t.live)==L.signature(s.live));near(t.live.rows.WINTERWHEAT.stock,s.live.rows.WINTERWHEAT.stock);assert(C.find(t,c.id).status=='active' and C.find(t,c.id).startMonth==28);local forecast=W.forecast(s,'WINTERWHEAT',650,6);assert(forecast[1].flow and forecast[6].price>0);L.verify(s)
for i=1,36 do L.progress(s,12);L.verify(s);assert(E.advance(s,s.month+1));local q=L.begin(s);assert(q.rows.WINTERWHEAT and q.rows.MOD_NEW_CROP);local area=0;for n,d in pairs(defs) do if d.ha>0 then area=area+d.ha*q.next.goods[n].areaFactor end end;near(area,pool,.0001) end
print('PASS: exact multifruit save/load, contract archive, forecast isolation, 36-month physical conservation and rotation area')
-- On a vanilla-only save, do not silently change the legacy model.
local vanilla=L.fixture(7,16);assert(not W.buildMultifruit(vanilla,{yields={WHEAT=9000,BARLEY=8500},crops={}}));print('PASS: legacy vanilla model unaffected')
-- GIANTS integration mock, including native windrow-only source and calendar.
local m;function addModEventListener(v)m=v end;function addConsoleCommand()end;function removeConsoleCommand()end
dofile('scripts/MarketIntegration.lua');m:loadMap();g_currentMission={terrainSize=4096,missionInfo={growthMode=1},getFarmId=function()return 1 end}
local function desc(index,name,y,wy,harvest)
    return {index=index,name=name,literPerSqm=y,windrowLiterPerSqm=wy,getIsHarvestableInPeriod=function(_,mode,i)assert(mode==1);return harvest[i]==true end,getIsPlantableInPeriod=function(_,mode,i)return i==7 or i==8 end}
end
local descs={[11]=desc(11,'WHEAT',.9,3,{[5]=true,[6]=true}),[12]=desc(12,'WINTERWHEAT',1.05,3.2,{[5]=true,[6]=true}),[13]=desc(13,'ALFALFA',.4,1.1,{[2]=true,[3]=true,[4]=true,[5]=true,[6]=true}),[14]=desc(14,'MOD_NEW_CROP',2.2,0,{[9]=true,[10]=true})}
local mapping={[11]=1,[12]=2,[13]=6,[14]=5};local reverse={[1]=11,[2]=12,[5]=14,[6]=13,[3]=13};local windrow={[11]=4,[12]=4,[13]=3}
m.ids={[1]='WHEAT',[2]='WINTERWHEAT',[3]='ALFALFA_WINDROW',[4]='STRAW',[5]='MOD_NEW_CROP'}
g_fruitTypeManager={indexToFruitType=descs,getFruitTypeByFillTypeIndex=function(_,id)return descs[reverse[id]] end,getFruitTypeByIndex=function(_,id)return descs[id] end,getFillTypeIndexByFruitTypeIndex=function(_,id)return mapping[id] end,getWindrowFillTypeIndexByFruitTypeIndex=function(_,id)return windrow[id] end}
local function field(ha,id,fruit)return {getAreaHa=function()return ha end,farmland={id=id},getFieldState=function()return {isValid=true,fruitTypeIndex=fruit,growthState=4} end} end
g_fieldManager={getFields=function()return {field(100,1,11),field(220,2,12),field(80,3,13),field(100,4,14)} end};g_farmlandManager={getFarmlandOwner=function(_,id)return id==2 and 1 or 0 end}
s=L.fixture(88,16);s.regionMode='auto';for _,n in pairs(m.ids) do E.ensure(s,n) end;m.state=s
local a=m:surveyFields();near(a.area,500);near(a.crops.WINTERWHEAT,220);near(a.yields.ALFALFA_WINDROW,11000);assert(a.harvest.WINTERWHEAT[1]==4 and a.harvest.MOD_NEW_CROP[1]==8);near(m:contractHarvest('WINTERWHEAT'),2310000)
old=L.begin(s);m:calibrateWorld();assert(not s.multiCrops);assert(E.advance(s,17));m:calibrateWorld();assert(s.multiCrops.WINTERWHEAT and s.multiCrops.ALFALFA_WINDROW and s.multiCrops.MOD_NEW_CROP);assert(s.multiCrops.WINTERWHEAT.source=='native-harvest');assert(L.begin(s).rows.WINTERWHEAT);print('PASS: native adapter mock, deduplicated fruit/windrow mapping, real harvest periods, safe calibration at month boundary')
