-- Profile 5: quantity coverage, shared forage, recipe precedence and migration.
g_languageShort='en'
for _,v in ipairs({'MarketLocale','MarketEngine','WorldMarket','LiveMarket','MarketChart','MarketContracts','FarmEconomy','MarketUIData'}) do dofile('scripts/'..v..'.lua') end
local E,W,L,C,F,D=LEMarketEngine,LEWorldMarket,LELiveMarket,LEMarketContracts,LEFarmEconomy,LEMarketUIData
local function near(a,b,tol) assert(E.valid(a) and E.valid(b) and math.abs(a-b)<(tol or math.max(.00001,math.abs(b)*1e-8)),tostring(a)..' vs '..tostring(b)) end
local silages={'SILAGE_GRASS','GRASSSILAGE','MAIZE_SILAGE','SILAGE_CLOVER','ALFALFA_SILAGE','GPS_SILAGE_LEGACY','GRASS_SILAGE_OLD','MIXED_SILAGE'}
local function build(area,count,standard,profile)
    local s=E.new(4,119,false)
    for _,k in ipairs({'enabled','balanceEnabled','virtualEnabled','worldEnabled','ledgerEnabled','chainsEnabled','industryEnabled','liveEnabled','salesImpactEnabled'}) do s[k]=true end
    s.liveProfile=profile or 5;s.fieldArea=area;s.regionScale=area/320;s.activeNames={}
    local function add(n) E.ensure(s,n);s.activeNames[n]=true end
    for _,n in ipairs({'WHEAT','BARLEY','OAT','MAIZE','CANOLA','MILK','BUFFALOMILK','GRASS_WINDROW','DRYGRASS_WINDROW','WINTERWHEAT','CLOVER_WINDROW','MOD_RAW','MOD_PRODUCT','MOD_UNLINKED','LOOP_A','LOOP_B','SILAGE_ADDITIVE','FLOUR','BREAD'}) do add(n) end
    if standard then add('SILAGE') end
    for _,n in ipairs(silages) do add(n) end
    for i=1,count or 0 do add('NICHE_'..i) end
    E.ensure(s,'UNLISTED')
    local function item(n,a,managed) return {name=n,amount=a,value=a,managed=managed~=false} end
    local function recipe(raw,out,m,cycles) return {inputs={raw},outputs={item(out,m)},cycles=cycles} end
    local r={recipe(item('WHEAT',2),'FLOUR',1,20000),recipe(item('FLOUR',1),'BREAD',2,10000),
             recipe(item('MOD_RAW',1),'MOD_PRODUCT',2,1000),recipe(item('LOOP_A',1),'LOOP_B',1,1000),recipe(item('LOOP_B',1),'LOOP_A',1,1000),
             recipe(item('WATER',1,false),'MOD_UNLINKED',1,1000)}
    s.industryRecipes=W.buildIndustry(r);s.recipeLinks=W.buildLinks(r)
    s.multiCrops=W.buildMultifruit(s,{yields={WINTERWHEAT=9000,CLOVER_WINDROW=7500,GRASS_WINDROW=12500},crops={WINTERWHEAT=area*.2},harvest={WINTERWHEAT={4,5},CLOVER_WINDROW={1,3,5},GRASS_WINDROW={1,3,5}},sow={WINTERWHEAT={6,7}}})
    assert(s.multiCrops and s.multiCrops.WINTERWHEAT)
    s.multiYear=math.floor(s.month/12);F.enable(s);L.configure(s);return s
end
local s=build(320,25,true)
local l=L.begin(s)
assert(not l.rows.UNLISTED)
local count,fallback,forage=0,0,0
for n in pairs(s.activeNames) do
    local q=l.rows[n];assert(q and q.ref>0,'missing volume market '..n);count=count+1
    if s.marketFallback[n] then fallback=fallback+q.ref end
    if W.isSilage(n) then forage=forage+q.ref;assert(C.category(s,n)=='animal' and not C.seasonal(s,n));assert(l.forage.inputs[n]) end
end
assert(count==#L.keys(l.rows));assert(fallback<=E.reference(s,'WHEAT')*.30+.001)
near(forage,s.multiCrops.GRASS_WINDROW.ref*.40/(.25*1.05))
assert(not W.isSilage('SILAGE_ADDITIVE') and s.marketFallback.SILAGE_ADDITIVE)
assert(L.mode(s,'MOD_UNLINKED')=='estimated' and L.mode(s,'LOOP_A')=='estimated')
assert(l.rows.MOD_PRODUCT.manufactured and not l.rows.MOD_RAW.manufactured)
assert(not l.rows.LOOP_A.manufactured and not l.rows.LOOP_B.manufactured)
assert(l.rows.WINTERWHEAT.harvest>0 and W.cropFor(s,'WINTERWHEAT').harvest[4])
local herd,caps=0,0
for _,r in ipairs(l.routes) do
    if r.livestock and r.silageFeed then caps=caps+r.capacity;assert(r.inputs[r.silageFeed]==.20);assert(r.inputs.DRYGRASS_WINDROW==.10) end
end
herd=E.reference(s,'MILK')+E.reference(s,'BUFFALOMILK');assert(caps<=herd/.70+.001)
local n='SILAGE_GRASS';assert(E.recordSale(s,n,27000,5400));L.progress(s,1);near(l.rows[n].player,27000)
L.progress(s,12);L.verify(s)
assert(l.rows.MOD_PRODUCT.produced>0 and l.rows.MOD_RAW.used>0)
assert(l.rows[n].bought>0 and l.rows[n].plan.capacity>0)
for k,q in pairs(l.rows) do assert(E.valid(L.pressure(q)) and L.pressure(q)>=.72 and L.pressure(q)<=1.35) end
assert(E.advance(s,s.month+1));near(s.goods[n].tradePlayer,27000);assert(s.goods[n].ledgerActive==1)
print('PASS '..count..' active goods, all litre balances; bounded fallback budget, native crop dates, physical recipes, cycles isolated, shared silage and feed, player sale')

-- Maps with no canonical SILAGE, disabled industry/chains, and small/large regions.
for _,area in ipairs({80,320,1280}) do
    local a=build(area,60,false);local b=L.begin(a)
    for _,k in ipairs(silages) do assert(b.rows[k] and b.forage.inputs[k]) end
    local sum=0;for _,k in ipairs(silages) do sum=sum+b.rows[k].ref end
    near(sum,a.multiCrops.GRASS_WINDROW.ref*.40/(.25*1.05))
    L.progress(a,12);L.verify(a)
    local off=build(area,6,false);off.chainsEnabled=false;off.industryEnabled=false
    local rows=L.begin(off).rows;for k in pairs(off.activeNames) do assert(rows[k],k) end
    L.progress(off,12);L.verify(off)
end
local only=E.new(4,378,false);for _,k in ipairs({'enabled','balanceEnabled','virtualEnabled','worldEnabled','ledgerEnabled','chainsEnabled','industryEnabled','liveEnabled','salesImpactEnabled'}) do only[k]=true end
only.activeNames={GRASS_SILAGE=true,SPECIAL_PRODUCT=true};for k in pairs(only.activeNames) do E.ensure(only,k) end;F.enable(only)
local minimal=L.begin(only);assert(minimal.rows.GRASS_SILAGE and minimal.forage.inputs.GRASS_SILAGE and minimal.rows.SPECIAL_PRODUCT)
L.progress(only,12);L.verify(only)
print('PASS replacement silage (no canonical SILAGE), no industry/chains, 80/320/1280 ha, many niche markets')

-- Legacy profile-4 checkpoint replays with its original model and switches at
-- the next boundary. Preserve a new profile-5 mid-month stock across reload.
for _,k in ipairs({'Int','Float','String','Bool'}) do
    _G['setXML'..k]=function(x,k,v)x[k]=v end;_G['getXML'..k]=function(x,k)return x[k]end
end
function hasXMLProperty(x,k) return x[k]~=nil end
local old=build(320,3,true,4);local o=L.begin(old);assert(not o.rows.SILAGE_GRASS and not o.rows.MOD_UNLINKED)
L.progress(old,7);assert(E.recordSale(old,'WHEAT',12345,9000));local xml={}
L.write(xml,old);F.write(xml,old)
local restore=L.clone(old);restore.live=nil;restore.liveRestore=nil;L.read(xml,restore);F.read(xml,restore);L.restore(restore)
assert(restore.liveProfile==4 and not restore.live.rows.SILAGE_GRASS);near(restore.live.rows.WHEAT.pending,12345)
E.advance(restore,5);assert(restore.liveProfile==5);assert(L.begin(restore).rows.SILAGE_GRASS)
L.progress(restore,4);local f=L.clone(restore);local x={}
L.write(x,restore);F.write(x,restore)
f.live=nil;f.liveRestore=nil;L.read(x,f);F.read(x,f);L.restore(f)
near(f.live.rows.SILAGE_GRASS.stock,restore.live.rows.SILAGE_GRASS.stock)
near(f.live.rows.MOD_PRODUCT.produced,restore.live.rows.MOD_PRODUCT.produced)
assert(L.signature(f.live)==L.signature(restore.live))
-- A newly discovered independent commodity must NOT change a saved open-month signature.
local new=L.clone(restore);new.live=nil;new.liveRestore=nil;E.ensure(new,'ANOTHER_NICHE');new.activeNames.ANOTHER_NICHE=true
L.read(x,new);F.read(x,new);L.restore(new);assert(not new.live.rows.ANOTHER_NICHE)
E.advance(new,6);assert(L.begin(new).rows.ANOTHER_NICHE)
print('PASS profile 4 migration, profile 5 XML replay, catalog addition at next month, no duplicate injections')
f.forecastEnabled=true
local snapshot=f.live.rows.SILAGE_GRASS.stock;local forecast=W.forecast(f,'SILAGE_GRASS',230,6)
assert(forecast and #forecast==6 and forecast[6].flow and forecast[6].flow.stock>=0);near(f.live.rows.SILAGE_GRASS.stock,snapshot)
print('PASS multifruit forecast litre flows and isolation')

-- Long-run stress: 100 years, 3 region sizes. Skip only optional expensive
-- historical event attribution/counterfactual reporting, not economic events.
if arg and arg[1]=='long' then
    for _,area in ipairs({80,320,1280}) do
        local a=build(area,10,true);a.eventsEnabled=true;a.forecastScenario=true
        local qtyStats,short,imports,exports={},0,0,0
        local start=a.month
        for m=start,start+1199 do
            local q=L.begin(a);if m%12==5 then assert(E.recordSale(a,'SILAGE_GRASS',area*100,area*20)) end
            L.progress(a,12);L.verify(a)
            for n,v in pairs(q.rows) do
                local st=qtyStats[n] or {demand=0,unmet=0,full=0,min=2,max=0};qtyStats[n]=st
                local pressure=L.pressure(v)
                assert(E.valid(pressure) and pressure>=.72 and pressure<=1.35)
                st.min=math.min(st.min,pressure);st.max=math.max(st.max,pressure)
                st.demand=st.demand+v.desired;st.unmet=st.unmet+v.unmet
                st.full=st.full+(v.stock>=v.plan.capacity*.95 and 1 or 0)
                imports=imports+v.imports;exports=exports+v.exports
            end
            assert(E.advance(a,m+1))
        end
        local worst,full=0,0;local worstName='?'
        for n,v in pairs(qtyStats) do local rate=v.unmet/math.max(1,v.demand);if rate>worst then worst=rate;worstName=n end;full=math.max(full,v.full) end
        local z=qtyStats.SILAGE_GRASS
        local founded=0;for out,b in pairs(a.business or {})do if b.foundedAt then founded=founded+1;assert(b.foundedAt<=a.month+7) end;assert(F.capacity(a,{out=out})<=1.65+.00001)end
        print(('FOUNDATIONS | %d ha | %d founded or announced / %d modeled sectors'):format(area,founded,#L.keys(a.business)))
        print(('PASS 100 years / %d ha / %d markets | max unserved-volume %.1f%% (%s) | max near-full months %d/1200 | Grass silage unserved %.1f%% pressure %.2f..%.2f | imports %.0f exports %.0f'):format(area,#L.keys(qtyStats),worst*100,worstName,full,z.unmet/z.demand*100,z.min,z.max,imports,exports))
    end
end
