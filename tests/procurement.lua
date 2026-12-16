-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2026 Living Economy contributors
-- Run from package root: texlua tests/procurement.lua
local function near(a,b,tol) assert(math.abs(a-b)<(tol or .001),tostring(a)..' != '..tostring(b)) end
for _,n in ipairs({'MarketEngine','WorldMarket','LiveMarket','MarketChart','MarketContracts','MarketUIData','AgrarMarketUI'}) do dofile('scripts/'..n..'.lua') end
local C,E,L,W=LEMarketContracts,LEMarketEngine,LELiveMarket,LEWorldMarket
local function station(n,p) return {getName=function()return n end,acceptedFillTypes={[1]=true},addFillLevelFromTool=function()end,getEffectiveFillTypePrice=function()return p end} end
local stations={station('Ballen Verkaufsstation',.07),station('Biomasse-Heizkraftwerk',.065)}
local q={stock=247281,plan={target=240000,safety=80000},ref=300000,desired=68908,offer=300000,sold=100000,pending=0,player=0}
local s={enabled=true,month=16,live={slot=6,rows={STRAW=q}}};local ids={[1]='STRAW'}
local function offers(potential,projection) return C.offers(s,stations,ids,1,projection,potential or {STRAW=67000}) end
local function pick(rows,st,kind,size) for _,o in ipairs(rows) do if o.station==st and o.kind==kind and o.size==size then return o end end end
local rows=offers();local a=assert(pick(rows,'Ballen Verkaufsstation','harvest','large'));local b=assert(pick(rows,'Biomasse-Heizkraftwerk','harvest','large'))
assert(a.amount==53000 and b.amount==53000 and a.startMonth==27 and a.deadline==29,'raw straw should be capped by the farm and open next harvest')
assert(pick(rows,a.station,'harvest','small').amount==13000)
assert(pick(rows,a.station,'harvest','medium').amount==26000)
for _,o in ipairs(rows) do assert(o.kind=='harvest' and o.startMonth>s.month) end
print('PASS: healthy-stock regular straw procurement, capped farm sizes and next harvest; alternative stations')
-- Accepted offers use one regional budget AND one farm capacity.
local medium=assert(pick(rows,a.station,'harvest','medium'));local c=assert(C.accept(s,medium));assert(not C.accept(s,b),'stale alternate offer accepted');local nextRows=offers();local alt=assert(pick(nextRows,b.station,'harvest','large'));assert(alt.amount<=a.amount-medium.amount+1000);assert(not pick(nextRows,a.station,'harvest','large'))
local c2=assert(C.accept(s,alt));assert(c.amount+c2.amount<=a.amount+1000)
assert(not pick(offers(),b.station,'harvest','large'));assert(#C.match(s,1,c.station,'STRAW')==0)
-- Old accepted contract size and terms are not rewritten; no phantom goods.
assert(c.amount==26000 and c.delivered==0 and q.stock==247281 and q.player==0 and q.pending==0)
print('PASS: stale alternatives rejected, accepted commitments reserve overlapping regional AND farm periods, no stock mutation')
-- Sales during the month reduce the current procurement allotment; new
-- orders can still cover future consumption. No duplicate gap per forecast month.
s.contracts={};q.player=68983;local free=C.procurement(s,'STRAW',q);assert(free[16].free==0 and free[17].free>0)
q.player=0;s.contractVirtualOpen={STRAW={month=16,target=130000}};local without=C.procurement(s,'STRAW',q);assert(without[16].free<free[17].free)
s.contractVirtualOpen=nil;local proj={STRAW={}};for i=1,6 do proj.STRAW[i]={price=1.1,flow={desired=100000,target=240000,stock=140000,unmet=0}} end
local peak=C.procurement(s,'STRAW',q,proj);local extra=0;for m=16,39 do extra=extra+peak[m].extra end;near(extra,50000);assert(peak[17].use==100000 and peak[22].use==q.desired)
print('PASS: current observed sales, current AI commitments, forecast demand and one-off future restocking gap; beyond forecast baseline')
-- Continuous production retains annual contracts, with a priced cap.
local continuous={enabled=true,month=16,live={slot=6,rows={SILAGE=q}}}
local ar=assert(pick(C.offers(continuous,stations,{[1]='SILAGE'},1,nil),a.station,'annual','large'));assert(ar.amount<=120000 and ar.price<=ar.market and ar.deadline-ar.startMonth==11)
local ac=assert(C.accept(continuous,ar));local x={};for _,t in ipairs({'Int','Float','String'}) do _G['setXML'..t]=function(x,k,v)x[k]=v end;_G['getXML'..t]=function(x,k)return x[k] end end;function hasXMLProperty(x,k)return x[k]~=nil end
C.write(x,continuous);local loaded={month=continuous.month};C.read(x,loaded);local got=C.find(loaded,ac.id);assert(got.kind=='annual' and got.size=='large' and got.amount==ac.amount and got.deadline==ac.deadline and got.price==ac.price)
print('PASS: annual continuous contract, capped price and amount, tier and fixed terms roundtrip in original save schema')
-- Native field area and fruit state survey; separate primary and windrow
-- yields, ownership, harvest snapshots and robust farmland fallback.
local m;function addModEventListener(v)m=v end;function addConsoleCommand()end;function removeConsoleCommand()end
dofile('scripts/MarketIntegration.lua');m:loadMap();g_currentMission={terrainSize=4096,getFarmId=function()return 1 end}
local desc={{index=11,literPerSqm=.8,windrowLiterPerSqm=5},{index=12,literPerSqm=.9,windrowLiterPerSqm=5},{index=13,literPerSqm=.6,windrowLiterPerSqm=5},{index=14,literPerSqm=.7,windrowLiterPerSqm=4}}
local nativeIds={[1]='WHEAT',[2]='BARLEY',[3]='OAT',[4]='RYE',[5]='STRAW'};m.ids=nativeIds
local function field(ha,id,fruit,method) local f={areaHa=ha,farmland={id=id},getFieldState=function()return {isValid=true,fruitTypeIndex=fruit,growthState=4} end};if method then f.getAreaHa=function()return ha end end;return f end
local f1,f2=field(2.5,1,11,true),field(3,2,14,false);g_fieldManager={getFields=function()return {f1,f2,f1} end}
g_farmlandManager={getFarmlandOwner=function(_,id)return id==1 and 1 or 0 end,getFarmlands=function()return {{id=1,totalFieldArea=2.5},{id=2,totalFieldArea=3}} end}
g_fruitTypeManager={getFruitTypeByFillTypeIndex=function(_,i)return desc[i] end,getFruitTypeByIndex=function(_,i)return desc[i-10] end,getFillTypeIndexByFruitTypeIndex=function(_,i)return i-10 end,getWindrowFillTypeIndexByFruitTypeIndex=function(_,i)if i>=11 and i<=14 then return 5 end end}
local st=L.fixture(90,16);st.regionMode='auto';st.regionScale=4;E.ensure(st,'STRAW');m.state=st;local survey=m:surveyFields();near(survey.area,5.5);near(survey.farmAreas[1],2.5);near(survey.crops.RYE,3);near(survey.yields.WHEAT,8000);near(survey.strawYields.WHEAT,50000);near(m:contractHarvest('STRAW'),125000);near(m:contractHarvest('WHEAT'),20000);near(survey.strawPotential,245000)
local before=st.fieldArea;local live=L.begin(st);local sig=L.signature(live);m:calibrateWorld();assert(st.fieldArea==before and not st.strawReference and L.signature(live)==sig)
-- Closing old month before applying new reference preserves checkpoint plan.
assert(E.advance(st,17));m:calibrateWorld();near(st.fieldArea,5.5);assert(st.strawReference>1000);near(L.rawSources(st).STRAW,st.strawReference)
local new=L.begin(st);L.progress(st,3);local checkpoint={};_G.setXMLBool=function(x,k,v)x[k]=v end;_G.getXMLBool=function(x,k)return x[k] end;L.write(checkpoint,st);local restored=L.clone(st);restored.live=nil;restored.liveRestore=nil;L.read(checkpoint,restored);assert(L.restore(restored));near(restored.live.rows.STRAW.stock,new.rows.STRAW.stock);assert(L.signature(restored.live)==L.signature(new))
-- Missing area on one field: use totalFieldArea, not parcel area or partial sum.
g_fieldManager.getFields=function()return {f1,{farmland={id=2}}} end;survey=m:surveyFields();near(survey.area,5.5);assert(survey.source=='farmland-totalFieldArea')
print('PASS: native field survey, multifruit straw estimate, farmland fallback, deferred migration and live checkpoint roundtrip')
