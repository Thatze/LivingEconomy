-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2026 Living Economy contributors
-- Run from package root: texlua tests/test.lua
local function eq(a,b) assert(a==b,debug.traceback(tostring(a)..' ~= '..tostring(b))) end
local function near(a,b) assert(math.abs(a-b)<0.00001,tostring(a)..' ~= '..tostring(b)) end
dofile('scripts/MarketEngine.lua')
dofile('scripts/WorldMarket.lua')
dofile('scripts/LiveMarket.lua')
dofile('scripts/MarketChart.lua')
dofile('scripts/MarketContracts.lua')
local E=LEMarketEngine
local a,b=E.new(6),E.new(6)
assert(E.advance(a,1206)); for i=7,1206 do assert(E.advance(b,i)) end
for _,n in ipairs(E.names) do near(a.goods[n].factor,b.goods[n].factor); eq(a.goods[n].seed,b.goods[n].seed); assert(a.goods[n].factor>=.55 and a.goods[n].factor<=1.65) end
assert(not E.advance(a,1205)); assert(not E.advance(a,3000))
for i=1,40 do E.record(a.goods.WHEAT,i,i*10) end; eq(#a.goods.WHEAT.history,36); E.record(a.goods.WHEAT,40,500); eq(a.goods.WHEAT.history[36].price,500); E.record(a.goods.WHEAT,39,999); eq(a.goods.WHEAT.history[36].price,500)
local commands,files={},{}
function addConsoleCommand(n,_,method,obj) commands[n]=function(...) return obj[method](obj,...) end end
function removeConsoleCommand(n) commands[n]=nil end
function addModEventListener(o) listener=o end
function fileExists(p) return files[p]~=nil end
function createXMLFile(_,p,_) return {p=p,data={}} end
function loadXMLFile(_,p) return {p=p,data=files[p]} end
function saveXMLFile(x) files[x.p]=x.data; return true end
function delete(_) end
function hasXMLProperty(x,k) return x.data[k]~=nil end
for _,t in ipairs({'Int','Float','String','Bool'}) do _G['getXML'..t]=function(x,k) return x.data[k] end; _G['setXML'..t]=function(x,k,v) x.data[k]=v end end
FSCareerMissionInfo={saveToXMLFile=function() return true end}
local function element(text,visible) return {text=text,visible=visible,setText=function(s,v) s.text=v end,setVisible=function(s,v) s.visible=v end} end
local f={{name='WHEAT',index=1},{name='BARLEY',index=2},{name='MILK',index=3},{name='OAT',index=4},{name='DIESEL',index=5}}
for _,d in ipairs(f) do d.showOnPriceTable=true; d.pricePerLiter=1 end
g_fillTypeManager={fillTypes=f}; local st={isSellingPoint=true,acceptedFillTypes={[1]=true,[2]=true,[3]=true,[4]=true,[5]=true},getEffectiveFillTypePrice=function(_,id) return id*g_currentMission.economyManager:getFillTypeSeasonalFactor(f[id]), 'extra' end}
local drawn=0
function drawLine2D(...) drawn=drawn+1 end
local rendered={}
function renderText(x,y,size,text) drawn=drawn+1; rendered[#rendered+1]={text=text,y=y,size=size} end
function setTextColor(...) end
local p={draw=function() end,id='pageStatistics',currentPage=1,visible=true,fluctuationPoints={},productList={selectedIndex=1},fillTypes={f,{f[3]}},fluctuationsContainer=element('',true),noFluctuationsText=element('native',false),updateFluctuations=function(s) s.hasAnyFluctuations=true; s.fluctuationsContainer:setVisible(true); s.noFluctuationsText:setVisible(false); return 'native' end}
p.fluctuationsContainer.absPosition={0.3,0.1}; p.fluctuationsContainer.absSize={0.6,0.4}
p.monthTexts={element('Mar',true)}
g_inGameMenu={pageStatistics=p}; g_modIsLoaded={FS25_LivingEconomy=true,FS25_precisionFarming=true}
g_currentMission={environment={currentYear=1,currentPeriod=7},storageSystem={unloadingStations={st}},missionInfo={savegameDirectory='savegame4'},economyManager={getFillTypeSeasonalFactor=function() return 0.8 end,updateFillTypeHistory=function() return st:getEffectiveFillTypePrice(1) end}}
dofile('scripts/MarketUIData.lua'); dofile('scripts/AgrarMarketUI.lua'); dofile('scripts/MarketIntegration.lua')
-- New installs activate the complete market on the normal mission lifecycle;
-- no developer command, forced shock or expensive audit is necessary.
do
    local info=g_currentMission.missionInfo; local originalDir=info.savegameDirectory
    info.savegameDirectory='savegameAuto0552'
    st.totalReceived={[1]=3200};st.totalPaid={[1]=2200}
    listener:loadMap();listener:update(2000)
    local s=assert(listener.state);assert(listener.ready and not listener.failed and LELiveMarket.enabled(s))
    for _,key in ipairs({'balanceEnabled','virtualEnabled','worldEnabled','eventsEnabled','chainsEnabled','forecastEnabled','industryEnabled','linksEnabled','salesImpactEnabled','ledgerEnabled','liveEnabled'}) do assert(s[key],key) end
    eq(s.regionMode,'auto');assert(s.contractAuto~=false);assert(s.live.rows.WHEAT);eq(s.goods.WHEAT.sold,0)
    local starts,audits=0,0
    for _,v in ipairs(LEMarketDiagnostics.lines) do if v.text:find('AUTO_START',1,true) then starts=starts+1 end;if v.text:find('WORLD_SELFTEST',1,true) then audits=audits+1 end end
    eq(starts,1);eq(audits,0)
    local live=s.live;listener:update(2000);eq(listener.state.live,live);eq(s.goods.WHEAT.sold,0)
    local slot=live.slot;local stock=live.rows.WHEAT.stock;local seed=s.worldSeed
    FSCareerMissionInfo.saveToXMLFile(info);listener:deleteMap();listener:loadMap();listener:update(2000)
    s=listener.state;assert(not listener.failed and LELiveMarket.enabled(s));eq(s.live.slot,slot);near(s.live.rows.WHEAT.stock,stock);eq(s.worldSeed,seed)
    for _,v in ipairs(LEMarketDiagnostics.lines) do assert(not v.text:find('AUTO_START',1,true)) end
    print('PASS: automatic first activation, full live economy and baseline without command or startup audits; saved live resume without reinitialization')
    commands.leMarketWorld('live','off');commands.leMarketWorld('forecast','off');commands.leMarketContracts('off');commands.leMarket('off')
    FSCareerMissionInfo.saveToXMLFile(info);listener:deleteMap();listener:loadMap();listener:update(2000)
    assert(not listener.failed and not listener.state.enabled and not listener.state.liveEnabled and not listener.state.forecastEnabled and listener.state.contractAuto==false)
    near(st:getEffectiveFillTypePrice(1),.8);listener:deleteMap()
    print('PASS: explicitly disabled market, forecast and automatic delivery persist across reload')
    -- Late game initialization: wait for a real save path and native selling stations.
    info.savegameDirectory=nil;listener:loadMap();listener:update(2000);assert(not listener.ready and not listener.failed and not listener.state)
    info.savegameDirectory='savegameLate0552';local stations=g_currentMission.storageSystem.unloadingStations;g_currentMission.storageSystem.unloadingStations={}
    listener:update(2000);assert(not listener.ready and not listener.failed and not listener.state)
    g_currentMission.storageSystem.unloadingStations=stations;listener:update(2000);assert(listener.ready and LELiveMarket.enabled(listener.state));listener:deleteMap()
    print('PASS: automatic activation waits for actual save directory and late loading stations')
    -- Support remains single-player only. Never activate or write a fresh state on a blocked startup.
    info.savegameDirectory='savegameBlocked0552'
    g_currentMission.missionDynamicInfo={isMultiplayer=true};listener:loadMap();listener:update(2000);assert(listener.failed and not listener.state);near(st:getEffectiveFillTypePrice(1),.8);listener:deleteMap();g_currentMission.missionDynamicInfo=nil
    g_currentMission.isServer=false;listener:loadMap();listener:update(2000);assert(listener.failed and not listener.state);listener:deleteMap();g_currentMission.isServer=nil
    g_modIsLoaded.FS25_LivingEconomy_DevProbe=true;listener:loadMap();listener:update(2000);assert(listener.failed and not listener.state);listener:deleteMap();g_modIsLoaded.FS25_LivingEconomy_DevProbe=nil
    eq(files[info.savegameDirectory..'/livingEconomy.xml'],nil)
    files[info.savegameDirectory..'/livingEconomy.xml']={['livingEconomy#schema']=999};local bad=files[info.savegameDirectory..'/livingEconomy.xml']
    listener:loadMap();listener:update(2000);assert(listener.failed and not listener.state);FSCareerMissionInfo.saveToXMLFile(info);eq(files[info.savegameDirectory..'/livingEconomy.xml'],bad);listener:deleteMap()
    print('PASS: unsupported multiplayer, DevProbe and invalid saved XML cannot auto-activate or overwrite data')
    info.savegameDirectory=originalDir;st.totalReceived=nil;st.totalPaid=nil
end
-- Explicit preexisting inactive legacy save: preserve the old core regression
-- setup separately from the automatic first-installation test above.
-- The current game supports up to 1023 fill types (since FS25 1.25.1).
-- Sparse indices must work through discovery, native price hooks and save/load;
-- canonical names (not the numeric index) are persisted.
do
    local info=g_currentMission.missionInfo; local originalDir=info.savegameDirectory
    info.savegameDirectory='savegameExtendedFillTypes'
    local originalPrice=st.getEffectiveFillTypePrice
    f[256]={name='WINTERWHEAT',index=256,showOnPriceTable=true,pricePerLiter=.7}
    f[1023]={name='RYE',index=1023,showOnPriceTable=true,pricePerLiter=.8}
    st.acceptedFillTypes[256]=true;st.acceptedFillTypes[1023]=true
    st.getEffectiveFillTypePrice=function(obj,id)
        if id==256 or id==511 or id==1023 then return f[id].pricePerLiter,'extended' end
        return originalPrice(obj,id)
    end
    listener:loadMap();listener:update(2000)
    assert(listener.ready and not listener.failed)
    eq(listener.ids[256],'WINTERWHEAT');eq(listener.ids[1023],'RYE')
    local state=listener.state
    assert(state.goods.WINTERWHEAT and state.goods.RYE)
    local price,extra=st:getEffectiveFillTypePrice(1023)
    assert(price>0);eq(extra,'extended')
    E.record(state.goods.RYE,state.month,777)
    local seed=state.goods.RYE.seed
    FSCareerMissionInfo.saveToXMLFile(info);listener:deleteMap()
    -- Simulate a map/mod load assigning a different index to the same commodity.
    f[511]=f[1023];f[511].index=511;f[1023]=nil
    st.acceptedFillTypes[1023]=nil;st.acceptedFillTypes[511]=true
    listener:loadMap();listener:update(2000)
    assert(listener.ready and not listener.failed);eq(listener.ids[511],'RYE');eq(listener.ids[1023],nil)
    eq(listener.state.goods.RYE.seed,seed)
    eq(listener.state.goods.RYE.history[#listener.state.goods.RYE.history].price,777)
    assert(st:getEffectiveFillTypePrice(511)>0)
    listener:deleteMap()
    f[256]=nil;f[511]=nil;st.acceptedFillTypes[256]=nil;st.acceptedFillTypes[511]=nil
    st.getEffectiveFillTypePrice=originalPrice;info.savegameDirectory=originalDir
    print('PASS: sparse fill type indices 256, 511 and 1023; discovery, native price and canonical-name save/reload')
end

local inactive={['livingEconomy#schema']=1,['livingEconomy#month']=6,['livingEconomy#enabled']=false}
for i,n in ipairs(E.names) do local k='livingEconomy.good('..(i-1)..')';inactive[k..'#name']=n;inactive[k..'#factor']=1;inactive[k..'#seed']=39217+i*17389 end
files['savegame4/livingEconomy.xml']=inactive
listener:loadMap(); listener:update(2000); eq(listener.state.enabled,false); near(st:getEffectiveFillTypePrice(1),.8)
commands.leMarket('on'); assert(listener.state.enabled); eq(p.hasAnyFluctuations,false); eq(p.fluctuationsContainer.visible,false); eq(p.noFluctuationsText.visible,false); p:draw(); assert(drawn>0); eq(p.monthTexts[1].visible,false)
commands.leMarketShock('WHEAT','.7'); local x,y=st:getEffectiveFillTypePrice(1); near(x,.93*listener.factors.WHEAT); eq(y,'extra'); near(st:getEffectiveFillTypePrice(2),2*.93*listener.factors.BARLEY); near(g_currentMission.economyManager:updateFillTypeHistory(),.8); near(st:getEffectiveFillTypePrice(1),.93*listener.factors.WHEAT); near(g_currentMission.economyManager:getFillTypeSeasonalFactor(f[1]),.8); near(st:getEffectiveFillTypePrice(5),4)
p.productList.selectedSectionIndex=2; p.productList.selectedIndex=1; p:updateFluctuations(); eq(listener.lastChart,'MILK'); p.productList.selectedSectionIndex=1
commands.leMarketShock('WHEAT','1.5'); near(st:getEffectiveFillTypePrice(1),.93*listener.factors.WHEAT); eq(#listener.state.goods.WHEAT.history,1)
p.productList.selectedIndex=4; p:updateFluctuations(); eq(listener.lastChart,'OAT'); eq(p.fluctuationsContainer.visible,false); p.productList.selectedIndex=5; p:updateFluctuations(); eq(p.fluctuationsContainer.visible,true); eq(p.noFluctuationsText.text,'native'); eq(p.monthTexts[1].visible,true)
g_currentMission.environment.currentPeriod=8; listener:update(2000); eq(#listener.state.goods.WHEAT.history,2); local factor=listener.state.goods.WHEAT.factor; local effective=listener.factors.WHEAT; assert(listener.state.goods.OAT); assert(not listener.state.goods.DIESEL)
FSCareerMissionInfo.saveToXMLFile(g_currentMission.missionInfo); assert(files['savegame4/livingEconomy.xml'])
listener:deleteMap(); near(st:getEffectiveFillTypePrice(1),.8); eq(next(commands),nil)
listener:loadMap(); listener:update(2000); assert(listener.state.enabled); near(st:getEffectiveFillTypePrice(1),.93*effective); near(listener.state.goods.WHEAT.factor,factor); eq(#listener.state.goods.WHEAT.history,2)
commands.leMarket('off'); near(st:getEffectiveFillTypePrice(1),.8); eq(p.fluctuationsContainer.visible,true)
listener:deleteMap(); g_modIsLoaded.Other=true; g_modIsLoaded.FS25_Illschwang=true; g_modIsLoaded.FS25_PerfectEdge=true; g_modIsLoaded.FS25_MilkContract=true; listener:loadMap(); listener:update(2000); assert(not listener.failed and listener.state.enabled); assert(listener.compatibilitySignature:find('FS25_PerfectEdge',1,true)); commands.leMarket('off'); near(st:getEffectiveFillTypePrice(1),.8); commands.leMarket('on'); assert(listener.state.enabled); listener:deleteMap()
g_modIsLoaded.FS25_LivingEconomy_DevProbe=true; listener:loadMap(); listener:update(2000); assert(listener.failed); near(st:getEffectiveFillTypePrice(1),.8); listener:deleteMap(); g_modIsLoaded.FS25_LivingEconomy_DevProbe=nil
g_modIsLoaded.FS25_Illschwang=nil; g_modIsLoaded.FS25_PerfectEdge=nil; g_modIsLoaded.FS25_MilkContract=nil
local activeMods=g_modIsLoaded; g_modIsLoaded=nil; listener:loadMap(); listener:update(2000); assert(listener.failed); near(st:getEffectiveFillTypePrice(1),.8); listener:deleteMap(); g_modIsLoaded=activeMods
local graph=LEMarketChart.layout({{month=6,price=600},{month=8,price=750}},8); eq(#graph.points,2); eq(graph.points[2].x,1); assert(graph.points[1].y<graph.points[2].y); assert(LEMarketChart.layout({},8)==nil)
-- Schema 1 migration, exact factor/seed/history preservation and discovery.
local legacy={['livingEconomy#schema']=1,['livingEconomy#month']=7,['livingEconomy#enabled']=true}
for i,n in ipairs(E.names) do local k='livingEconomy.good('..(i-1)..')'; legacy[k..'#name']=n; legacy[k..'#factor']=.8; legacy[k..'#seed']=12345+i; legacy[k..'.sample(0)#month']=7; legacy[k..'.sample(0)#price']=500+i end
files['savegame4/livingEconomy.xml']=legacy; g_modIsLoaded.Other=nil
listener:loadMap(); listener:update(2000); assert(listener.state.enabled); near(listener.state.goods.WHEAT.factor,.8); eq(listener.state.goods.WHEAT.history[1].price,501); eq(listener.state.goods.WHEAT.seed,12346); assert(listener.state.goods.OAT.history[1]);
commands.leMarketSeason('0'); near(st:getEffectiveFillTypePrice(1),listener.factors.WHEAT); near(g_currentMission.economyManager:updateFillTypeHistory(),.8)
commands.leMarketSeason('1'); near(st:getEffectiveFillTypePrice(1),.8*listener.factors.WHEAT)
local prior=listener.factors.WHEAT; g_currentMission.environment.currentHour=12; listener:update(2000); assert(prior~=listener.factors.WHEAT); local after=listener.factors.WHEAT; listener:update(2000); eq(listener.factors.WHEAT,after)
FSCareerMissionInfo.saveToXMLFile(g_currentMission.missionInfo); eq(files['savegame4/livingEconomy.xml']['livingEconomy#schema'],7); listener:deleteMap(); near(st:getEffectiveFillTypePrice(1),.8)
assert(graph.change==nil); near(LEMarketChart.layout({{month=7,price=100},{month=8,price=90}},8).change,-10); near(LEMarketChart.layout({{month=7,price=100},{month=8,price=120}},8).change,20)
print('PASS: deterministic 100-year simulation, bounded factors, history, hooks, selection, restoration, mocked save/reload and mod guard')

-- Balance model: neutral migration, monotonic pressure, reproducibility, bounds.
local a,b=E.new(0,1234),E.new(0,1234)
near(E.pressure(a.goods.WHEAT),1)
assert(E.setBalance(a.goods.WHEAT,.7,1.2,.8)); assert(E.pressure(a.goods.WHEAT)>1)
assert(E.setBalance(b.goods.WHEAT,1.3,.8,1.2)); assert(E.pressure(b.goods.WHEAT)<1)
assert(not E.setBalance(b.goods.WHEAT,0,1,1))
a,b=E.new(0,1234),E.new(0,1234)
for i=1,1200 do assert(E.advance(a,i)); for _,g in pairs(a.goods) do assert(g.supply>=.6 and g.supply<=1.5 and g.demand>=.6 and g.demand<=1.5 and g.stock>=.4 and g.stock<=1.6); assert(E.pressure(g)>=.72 and E.pressure(g)<=1.35); local f=E.effective(g,i,0,true); assert(f>=.55 and f<=1.65) end end
assert(E.advance(b,1200)); for name,g in pairs(a.goods) do near(g.supply,b.goods[name].supply); near(g.demand,b.goods[name].demand); near(g.stock,b.goods[name].stock) end
-- Simulate schema 2 migration, test non-overwriting history and schema 3 save/reload.
local old=files['savegame4/livingEconomy.xml']; old['livingEconomy#schema']=2; old['livingEconomy#balanceEnabled']=nil
listener:loadMap(); listener:update(2000); assert(listener.state.enabled); local g=listener.state.goods.WHEAT; near(E.pressure(g),1)
commands.leMarketShock('WHEAT','1'); local base=st:getEffectiveFillTypePrice(1); local previous=g.history[#g.history].price
commands.leMarketBalance('WHEAT','.7','1.2','.8'); local shortage=st:getEffectiveFillTypePrice(1); assert(shortage>base); eq(g.history[#g.history].price,previous)
commands.leMarketBalance('WHEAT','1.3','.8','1.2'); assert(st:getEffectiveFillTypePrice(1)<base)
commands.leMarketBalance('off'); near(st:getEffectiveFillTypePrice(1),base)
commands.leMarketBalance('on'); assert(st:getEffectiveFillTypePrice(1)<base)
commands.leMarketSeason('0'); eq(g.history[#g.history].price,previous)
FSCareerMissionInfo.saveToXMLFile(g_currentMission.missionInfo); eq(g.history[#g.history].price,previous)
local priorPrice=st:getEffectiveFillTypePrice(1); listener:deleteMap(); listener:loadMap(); listener:update(2000)
local g=listener.state.goods.WHEAT; near(g.supply,1.3); near(g.demand,.8); near(g.stock,1.2); near(st:getEffectiveFillTypePrice(1),priorPrice); eq(g.history[#g.history].price,previous)
commands.leMarketBalance('off'); FSCareerMissionInfo.saveToXMLFile(g_currentMission.missionInfo); listener:deleteMap(); listener:loadMap(); listener:update(2000); eq(listener.state.balanceEnabled,false); listener:deleteMap()
print('PASS: balance pressure direction, 100-year bounded deterministic indices, schema 2 migration, schema 3 state and module toggle persistence, immutable monthly samples')

-- Schema 3 migration and observed paid volume (no native transaction override).
local saved=files['savegame4/livingEconomy.xml']; saved['livingEconomy#schema']=3
st.totalReceived={[1]=2000}; st.totalPaid={[1]=1400}
listener:loadMap(); listener:update(2000); local g=listener.state.goods.WHEAT
assert(listener.state.enabled); eq(listener.state.salesImpactEnabled,false); eq(g.sold,0)
commands.leMarketBalance('on'); commands.leMarketSales('on')
st.totalReceived[1]=3000; st.totalPaid[1]=2100; listener:update(2000)
near(g.sold,1000); near(g.paid,700); near(g.pendingSales,1000)
listener:update(2000); near(g.sold,1000)
st.totalReceived[1]=13000; st.totalPaid[1]=9100; commands.leMarketSales('WHEAT'); near(g.sold,11000); near(g.pendingSales,11000)
FSCareerMissionInfo.saveToXMLFile(g_currentMission.missionInfo); listener:deleteMap(); listener:loadMap(); listener:update(2000)
g=listener.state.goods.WHEAT; near(g.sold,11000); near(g.paid,7700); near(g.pendingSales,11000); assert(listener.state.salesImpactEnabled)
-- Reset station counters, no phantom sales; negative delta excluded.
st.totalReceived[1]=0; st.totalPaid[1]=0; listener:update(2000); near(g.sold,11000)
st.totalReceived[1]=100; listener:update(2000); near(g.sold,11000) -- unpaid delivery ignored
local prev=g.stock; g_currentMission.environment.currentPeriod=9; listener:update(2000)
near(g.lastSold,11000); near(g.lastSalesStock,.022); near(g.sold,0); near(g.pendingSales,0)
commands.leMarketSales('off'); st.totalReceived[1]=1100; st.totalPaid[1]=700; listener:update(2000); near(g.sold,1000); near(g.pendingSales,0)
listener:deleteMap()
local z=E.new(0,1234); z.enabled=true; z.salesImpactEnabled=true; E.recordSale(z,'WHEAT',1000000,100); E.closeSalesMonth(z,'WHEAT',z.goods.WHEAT); near(z.goods.WHEAT.lastSalesStock,.2); near(z.goods.WHEAT.pendingSales,0)
print('PASS: observed paid station volume, no duplication, reset/unpaid exclusion, schema 3 migration, schema 4 reload, optional monthly stock impact and cap')

-- Sales display: render observed current/previous month and optional impact,
-- do not conflate farm-specific accounting or manufacture price history.
local z=E.new(0,1234); z.enabled=true; z.salesImpactEnabled=true
E.recordSale(z,'WHEAT',11000,8414.27)
local current,previous,effect=LEMarketChart.salesLines(z,'WHEAT',true)
assert(current:find('11.000 l',1,true) and current:find('8.414,27 EUR',1,true))
assert(effect:find('+2,20 Pp.',1,true)); near(z.goods.WHEAT.pendingSales,11000)
E.closeSalesMonth(z,'WHEAT',z.goods.WHEAT)
current,previous,effect=LEMarketChart.salesLines(z,'WHEAT',true)
assert(current:find('0 l',1,true) and previous:find('11.000 l',1,true) and previous:find('+2,20 Pp.',1,true))
assert(effect:find('+0,00 Pp.',1,true))
assert(select(3,LEMarketChart.salesLines(z,'MILK',true)):find('Nächster Lagerimpuls',1,true))
E.ensure(z,'FLOUR'); assert(select(3,LEMarketChart.salesLines(z,'FLOUR',true)):find('nicht verfügbar',1,true))
z.salesImpactEnabled=false; assert(select(3,LEMarketChart.salesLines(z,'WHEAT',true)):find('aus',1,true))
assert(select(1,LEMarketChart.salesLines(z,'WHEAT',false)):find('Observed station sales',1,true))
-- Re-open the saved integration fixture and verify actual draw callback output.
listener:loadMap(); listener:update(2000)
commands.leMarket('on'); commands.leMarketBalance('on'); commands.leMarketSales('on')
p.productList.selectedSectionIndex=1; p.productList.selectedIndex=1; p:updateFluctuations()
local g=listener.state.goods.WHEAT; E.recordSale(listener.state,'WHEAT',11000,8414.27)
rendered={}; p:draw(); local seen={}
for _,v in ipairs(rendered) do
    if v.text:find('Erfasste Stationsverkäufe',1,true) then seen.current=v; assert(v.text:find('11.000 l',1,true)) end
    if v.text:find('Vormonat:',1,true) then seen.previous=v end
    if v.text:find('Nächster Lagerimpuls',1,true) then seen.effect=v; assert(v.text:find('+2,20 Pp.',1,true)) end
end
assert(seen.current and seen.previous and seen.effect)
assert(seen.current.y-seen.previous.y>=seen.previous.size and seen.previous.y-seen.effect.y>=seen.effect.size)
commands.leMarketSales('off'); rendered={}; p:draw(); local off=false
for _,v in ipairs(rendered) do if v.text=='Regionalwirkung: aus' then off=true end end; assert(off)
commands.leMarket('off'); rendered={}; p:draw(); eq(#rendered,0); listener:deleteMap()
print('PASS: observed sales display, previous month, localized formatting, optional stock impact, no price mutation, draw callback and native restoration')

-- Virtual flow: opt-in, bounded reserve, explicit trade, no second stock update.
local a=E.new(0,999); a.enabled=true; a.virtualEnabled=true
local g=a.goods.WHEAT; E.setBalance(g,.8,1.2,1)
E.virtualFlow(g,100000,.8,1.2,0)
near(g.virtualSold,80000); near(g.virtualBought,120000); near(g.stock,.92); near(g.virtualStockDelta,-.08)
E.setBalance(g,.6,1.5,.4); E.virtualFlow(g,100000,.6,1.5,0)
near(g.stock,.4); near(g.virtualBought,60000); near(g.virtualUnmet,90000)
E.setBalance(g,1.5,.6,1.6); E.virtualFlow(g,100000,1.5,.6,0)
near(g.stock,1.6); near(g.virtualSold,60000)
local a,b=E.new(0,999),E.new(0,999); a.enabled=true; b.enabled=true; a.virtualEnabled=true; b.virtualEnabled=true
for i=1,1200 do
    local before=a.goods.WHEAT.stock
    assert(E.advance(a,i))
    local g=a.goods.WHEAT; near(g.stock-before,g.virtualStockDelta); near(g.virtualStockDelta,(g.virtualSold-g.virtualBought)/500000)
    assert(g.stock>=.4 and g.stock<=1.6); eq(g.virtualMonth,i-1); assert(g.sold==0 and g.paid==0)
end
assert(E.advance(b,1200)); near(a.goods.WHEAT.stock,b.goods.WHEAT.stock); near(a.goods.MILK.virtualBought,b.goods.MILK.virtualBought)
local z=E.new(0,999); z.enabled=true; z.virtualEnabled=true; z.salesImpactEnabled=true
E.recordSale(z,'WHEAT',11000,8000); local old=z.goods.WHEAT.stock; E.advance(z,1); local g=z.goods.WHEAT
near(g.stock-old,g.virtualStockDelta+g.lastSalesStock); near(g.lastSalesStock,.022); near(g.lastSold,11000)
z.virtualEnabled=false; E.advance(z,2); eq(g.virtualMonth,0); assert(LEMarketChart.virtualLine(z,'WHEAT',true):find('aus',1,true))
-- Migration from actual v4 fixture and persistent virtual records, no replay on reload.
local old=files['savegame4/livingEconomy.xml']; old['livingEconomy#schema']=4; old['livingEconomy#virtualEnabled']=nil
listener:loadMap(); listener:update(2000); commands.leMarket('on'); commands.leMarketBalance('on')
eq(listener.state.virtualEnabled,false); commands.leMarketVirtual('on'); assert(listener.state.virtualEnabled)
g_currentMission.environment.currentPeriod=10; listener:update(2000)
local g=listener.state.goods.WHEAT; assert(g.virtualSold>0 and g.virtualBought>0); eq(g.virtualMonth,listener.state.month-1)
local amount,delta,mon=g.virtualSold,g.virtualStockDelta,g.virtualMonth
assert(LEMarketChart.virtualLine(listener.state,'WHEAT',true):find('KI Vormonat',1,true))
FSCareerMissionInfo.saveToXMLFile(g_currentMission.missionInfo); listener:deleteMap(); listener:loadMap(); listener:update(2000)
g=listener.state.goods.WHEAT; eq(g.virtualMonth,mon); near(g.virtualSold,amount); near(g.virtualStockDelta,delta); assert(listener.state.virtualEnabled)
commands.leMarketVirtual('off'); assert(not listener.state.virtualEnabled); listener:deleteMap()
print('PASS: virtual flows, reserve limits, no double stock change, 100-year deterministic simulation, separate player sales, schema 4 migration and schema 5 reload')

-- Region scaling, historical reference integrity and delayed cereal substitution.
near(E.areaScale(2048),1); near(E.areaScale(4096),4); near(E.areaScale(8192),16); near(E.areaScale(512),.25); assert(E.areaScale(nil)==nil)
local a,b=E.new(0,1234),E.new(0,1234); a.enabled=true; b.enabled=true; a.virtualEnabled=true; b.virtualEnabled=true; b.regionScale=4
for i=1,1200 do
    assert(E.advance(a,i)); assert(E.advance(b,i))
    for _,name in ipairs(E.names) do
        local x,y=a.goods[name],b.goods[name]; near(x.stock,y.stock); near(y.virtualSold,x.virtualSold*4); near(y.virtualBought,x.virtualBought*4); near(y.virtualStockDelta,x.virtualStockDelta); near(y.virtualReferenceUsed,x.virtualReferenceUsed*4)
    end
end
local z=E.new(0,1234); z.enabled=true; z.salesImpactEnabled=true; z.regionScale=4
E.recordSale(z,'WHEAT',11000,8000); E.closeSalesMonth(z,'WHEAT',z.goods.WHEAT); near(z.goods.WHEAT.lastSalesStock,.0055)
E.recordSale(z,'MILK',15000,10000); E.closeSalesMonth(z,'MILK',z.goods.MILK); near(z.goods.MILK.lastSalesStock,.005)
local a,b=E.new(0,321),E.new(0,321); a.enabled=true; b.enabled=true; a.linksEnabled=true
for _,s in ipairs({a,b}) do s.goods.WHEAT.factor=1.5; s.goods.BARLEY.factor=.7 end
local sub=E.substitution(a); assert(sub.WHEAT<0 and sub.BARLEY>0); near(sub.WHEAT+sub.BARLEY,0); assert(math.abs(sub.WHEAT)<=.06 and sub.MILK==nil)
assert(E.advance(a,1)); assert(E.advance(b,1)); assert(a.goods.WHEAT.demand<b.goods.WHEAT.demand and a.goods.BARLEY.demand>b.goods.BARLEY.demand); near(a.goods.MILK.demand,b.goods.MILK.demand)
for i=2,1200 do assert(E.advance(a,i)); for _,g in pairs(a.goods) do assert(g.demand>=.6 and g.demand<=1.5 and math.abs(g.lastSubstitution)<=.060001) end end
local saved=files['savegame4/livingEconomy.xml']; saved['livingEconomy#schema']=5
listener:loadMap(); listener:update(2000); assert(not listener.failed); near(listener.state.regionScale,1); assert(not listener.state.linksEnabled)
local g=listener.state.goods.WHEAT; local historic=g.virtualSold; local historicRef=g.virtualReferenceUsed; local last=g.history[#g.history].price
commands.leMarketRegion('auto'); near(listener.state.regionScale,1) -- no size yet
commands.leMarketRegion('99'); near(listener.state.regionScale,1)
g_currentMission.terrainSize=4096; commands.leMarketRegion('auto'); near(listener.state.regionScale,4); eq(listener.state.regionMode,'auto'); near(g.virtualSold,historic); near(g.virtualReferenceUsed,historicRef); near(g.history[#g.history].price,last)
commands.leMarketLinks('on'); commands.leMarketVirtual('on'); commands.leMarketBalance('on'); commands.leMarket('on')
commands.leMarketShock('WHEAT','1.5'); commands.leMarketShock('BARLEY','.7'); commands.leMarketLinks('status')
local q=listener:quote('WHEAT'); near(q,st:getEffectiveFillTypePrice(1)*1000); eq(listener.quoteCounts.WHEAT,1)
g_currentMission.environment.currentPeriod=11; listener:update(2000); g=listener.state.goods.WHEAT; near(g.virtualReferenceUsed,400000); assert(g.lastSubstitution<0)
FSCareerMissionInfo.saveToXMLFile(g_currentMission.missionInfo); local sub=g.lastSubstitution; local sold=g.virtualSold
listener:deleteMap(); listener:loadMap(); listener:update(2000); assert(not listener.failed); near(listener.state.regionScale,4); assert(listener.state.linksEnabled); near(listener.state.goods.WHEAT.virtualSold,sold); near(listener.state.goods.WHEAT.lastSubstitution,sub)
commands.leMarketLinks('off'); commands.leMarketRegion('2'); near(listener.state.regionScale,2); eq(listener.state.regionMode,'fixed'); near(listener.state.goods.WHEAT.virtualReferenceUsed,400000); listener:deleteMap()
print('PASS: area scaling, scaled sale impulse including milk, 100-year scale invariance, lagged bounded substitution, schema 5 migration, schema 6 reload, quote count')

-- World model: physical farm inventory, crop seasons, native-yield calibration,
-- optional events and lagged chain effects, immutable scenario projections.
local W=LEWorldMarket
assert(W.selftest())
local function world(seed)
    local s=E.new(0,seed); s.enabled=true; s.worldEnabled=true; s.virtualEnabled=true; s.balanceEnabled=true; s.eventsEnabled=true; s.chainsEnabled=true; s.forecastEnabled=true; s.linksEnabled=true
    for n in pairs(E.virtualReference) do E.ensure(s,n) end
    for n in pairs(W.recipes) do E.ensure(s,n) end
    return s
end
local a,b=world(1234),world(1234); local events,unmet,years=0,0,0
for m=1,1200 do
    assert(E.advance(a,m))
    for name in pairs(E.virtualReference) do
        local g=a.goods[name]; local ref=g.virtualReferenceUsed
        assert(ref>0); assert(g.farmStock>=0 and g.stock>=.4 and g.stock<=1.6)
        assert(math.abs(g.lastOpeningFarm+g.lastHarvest-g.virtualSold-g.lastLoss-g.farmStock)<.00001)
        assert(math.abs(g.virtualStockDelta-(g.virtualSold-g.virtualBought)/(5*ref))<.00001)
        assert(g.virtualUnmet>=0 and g.virtualBought<=g.lastDesired+.00001)
        if W.crops[name] and not W.crops[name].harvest[(m-1)%12] then eq(g.lastHarvest,0) end
        if W.perishable[name] then assert(g.lastHarvest>0) end
        if g.eventCode>0 then events=events+1 end
        if g.virtualUnmet>0 then unmet=unmet+1 end
        assert(E.effective(g,m,0,true,true)>=.55 and E.effective(g,m,0,true,true)<=1.65)
    end
    if m%12==0 then years=years+1 end
end
assert(years==100 and events>0 and unmet>0); assert(E.advance(b,1200))
for name in pairs(E.virtualReference) do local x,y=a.goods[name],b.goods[name]; near(x.farmStock,y.farmStock); near(x.stock,y.stock); eq(x.eventCode,y.eventCode); near(x.lastYield,y.lastYield) end
local x,y=world(11),world(11); x.eventsEnabled=false; y.eventsEnabled=false; x.fertility=.7; y.fertility=1.2
assert(E.advance(x,6) and E.advance(y,6)); assert(x.goods.WHEAT.lastHarvest<y.goods.WHEAT.lastHarvest); assert(x.goods.WHEAT.lastYield<y.goods.WHEAT.lastYield)
local z=world(77); z.fieldArea=100; z.regionMode='auto'; z.cropYields={WHEAT=8000}; near(E.reference(z,'WHEAT'),16000)
local sub=E.substitution(z); z.goods.WHEAT.factor=1.5; z.goods.BARLEY.factor=.7; sub=E.substitution(z); local sum=0; for n,v in pairs(sub) do sum=sum+v*E.reference(z,n) end; assert(math.abs(sum)<.000001)
local c=world(12); c.goods.WHEAT.factor=1.6; c.goods.BARLEY.factor=1.3; c.goods.OAT.factor=1.3; local first=W.chainSnapshot(c); assert(first.FLOUR>1 and first.BREAD==1); c.goods.FLOUR.chainCost=first.FLOUR; local second=W.chainSnapshot(c); assert(second.BREAD>1); c.chainsEnabled=false; near(W.chainSnapshot(c).FLOUR,1)
local t=world(12); local g=t.goods.WHEAT; g.eventCode=1; g.eventUntil=6; g.eventSeverity=.3; g.lastYield=1; g.yieldYear=0
local p1=W.production(t,'WHEAT',g,100000,4,1,true); t.eventsEnabled=false; local p2=W.production(t,'WHEAT',g,100000,4,1,true); near(p1/p2,.7)
t.eventsEnabled=true; assert(W.news(t,'WHEAT',false):find('Crop failure',1,true)); assert(E.advance(t,1)); local seed=g.seed; local stock=g.farmStock; local month=t.month; local forecast=W.forecast(t,'WHEAT',1000); eq(#forecast,6); eq(g.seed,seed); eq(g.farmStock,stock); eq(t.month,month)
local graph=LEMarketChart.layout({{month=0,price=900},{month=1,price=1000}},1,forecast,1000); eq(graph.last,7); eq(#graph.points,2); eq(#graph.forecast,6); assert(graph.high>forecast[6].high)
print('PASS: world 100 years deterministic, farm/market volume conservation, season timing, fertility, continuous milk, events, unmet demand, weighted substitution, chain lag, non-mutating six-month forecast')
-- Previous schema 6 migration, calibration fallback and optional native readings,
-- one-command activation, monthly settlement, GUI, schema 7 save/reload.
local old=files['savegame4/livingEconomy.xml']; old['livingEconomy#schema']=6
listener:loadMap(); listener:update(2000); assert(not listener.failed and not listener.state.worldEnabled)
local oldSample=listener.state.goods.WHEAT.history[1].price
commands.leMarketWorld('calibrate'); eq(listener.state.fieldArea,0)
g_fieldManager={fields={{getAreaHa=function() return 20 end},{getAreaHa=function() return 30 end}}}
g_fruitTypeManager={getFruitTypeByFillTypeIndex=function(_,id) if id==1 then return {literPerSqm=.8,windrowLiterPerSqm=3.68,hasWindrow=true} end end, getFillTypeLiterPerSqm=function() error('windrow API must not be used') end}
commands.leMarketTest('legacy'); assert(listener.state.worldEnabled and listener.state.eventsEnabled and listener.state.chainsEnabled and listener.state.forecastEnabled); near(listener.state.fieldArea,50); near(E.reference(listener.state,'WHEAT'),8000)
local oldMonth=listener.state.month; g_currentMission.environment.currentPeriod=12; listener:update(2000); assert(not listener.failed); eq(listener.state.month,oldMonth+1); local g=listener.state.goods.WHEAT; assert(g.farmStock>=0); eq(g.history[1].price,oldSample)
p.productList.selectedSectionIndex=1; p.productList.selectedIndex=1; p:updateFluctuations(); assert(listener.visual.graph.forecast); rendered={}; p:draw(); assert(not listener.drawFailed); local found={}
for _,v in ipairs(rendered) do if v.text:find('Ausblick +6 M.',1,true) then found.forecast=true end; if v.text:find('KI-Erzeugung',1,true) then found.production=true end end; assert(found.forecast and found.production)
FSCareerMissionInfo.saveToXMLFile(g_currentMission.missionInfo); local inv,harvest,code,chain=g.farmStock,g.lastHarvest,g.eventCode,g.chainCost
listener:deleteMap(); listener:loadMap(); listener:update(2000); assert(not listener.failed and listener.state.enabled); g=listener.state.goods.WHEAT; near(g.farmStock,inv); near(g.lastHarvest,harvest); eq(g.eventCode,code); near(g.chainCost,chain); near(listener.state.fieldArea,50); assert(listener.state.forecastEnabled)
commands.leMarketTest(); commands.leMarketWorld('forecast','off'); assert(not listener.state.forecastEnabled); commands.leMarketWorld('chains','off'); assert(not listener.state.chainsEnabled); commands.leMarket('off'); near(st:getEffectiveFillTypePrice(1),.8); listener:deleteMap()
print('PASS: schema 6 migration and schema 7 reload, map calibration/fallback, one-command smoke test, monthly settlement, forecast/production draw, opt-out and native restoration')

-- Adaptive acreage: conserve total virtual hectares, preserve demand reference.
local a=world(5); a.regionMode='auto'; a.fieldArea=100; a.goods.WHEAT.factor=1.6; a.goods.BARLEY.factor=.7
local ref=E.reference(a,'WHEAT'); W.plan(a,0); local ha0,ha1=0,0
for n,c in pairs(W.crops) do ha0=ha0+100*c.share; ha1=ha1+100*c.share*a.goods[n].areaFactor; assert(a.goods[n].areaFactor>=.78 and a.goods[n].areaFactor<=1.22) end
near(ha0,ha1); near(E.reference(a,'WHEAT'),ref); assert(a.goods.WHEAT.areaFactor>1 and a.goods.BARLEY.areaFactor<1)
local prior=a.goods.WHEAT.areaFactor; a.goods.WHEAT.factor=.6; W.plan(a,1); near(a.goods.WHEAT.areaFactor,prior); W.plan(a,12); assert(a.goods.WHEAT.areaFactor<1)
local graph=W.buildLinks({{inputs={{name='WHEAT',value=5,managed=true}},outputs={{name='FLOUR',value=10,managed=true}},cycles=100},{inputs={{name='BARLEY',value=4,managed=true}},outputs={{name='FLOUR',value=10,managed=true}},cycles=100},{inputs={{name='FLOUR',value=2,managed=true}},outputs={{name='BREAD',value=4,managed=true}},cycles=10}})
near(graph.FLOUR.WHEAT,.1625); near(graph.FLOUR.BARLEY,.13); near(graph.BREAD.FLOUR,.325)
local z=world(3); z.recipeLinks=graph; z.goods.WHEAT.factor=1.6; z.goods.BARLEY.factor=1.5; local costs=W.chainSnapshot(z); assert(costs.FLOUR>1 and costs.BREAD==1)
-- Exercise real adapter with previously observed type/amount structure.
f[6]={name='FLOUR',index=6,showOnPriceTable=true,pricePerLiter=2}; st.acceptedFillTypes[6]=true
local original=st.getEffectiveFillTypePrice
-- fixture's original price method reads f[id]; no native write hooks on production.
g_currentMission.productionChainManager={productionPoints={{productions={{inputs={{type=1,amount=5}},outputs={{type=6,amount=4}},cyclesPerMonth=100}}}}}
listener:loadMap(); listener:update(2000); commands.leMarketWorld('chains','on'); assert(listener.state.recipeLinks.FLOUR.WHEAT>0); near(listener.state.recipeLinks.FLOUR.WHEAT,.40625); listener:deleteMap(); eq(st.getEffectiveFillTypePrice,original)
print('PASS: annual acreage conservation and lag, unchanged demand reference, weighted alternate recipe links, live adapter with type/amount records')

-- Scenario forecast must not depend on hidden live RNG seeds or consume state.
local a=world(88); assert(E.advance(a,6)); local g=a.goods.WHEAT
local fc=W.forecast(a,'WHEAT',1000); local seed=g.seed; local worldSeed=a.worldSeed
assert(#fc==6)
for i,q in ipairs(fc) do assert(q.month==a.month+i and q.low>0 and q.low<=q.price and q.price<=q.high) end
g.seed=1234; a.worldSeed=4321; local other=W.forecast(a,'WHEAT',1000)
for i,q in ipairs(fc) do near(q.price,other[i].price); near(q.low,other[i].low); near(q.high,other[i].high) end
g.seed=seed; a.worldSeed=worldSeed
-- Mock the GIANTS primitive to verify the alpha strips, dashed forecast and
-- their geometry; this does not certify native pixel output.
listener:loadMap(); listener:update(2000); commands.leMarketTest('legacy')
p.productList.selectedSectionIndex=1; p.productList.selectedIndex=1; p:updateFluctuations()
local savedDraw=drawLine2D; local strips,dashes=0,0
function drawLine2D(x1,y1,x2,y2,thick,r,g,b,alpha)
    if r==.91 and g==.69 and b==.32 and alpha==.16 then assert(x1==x2 and y2>=y1 and thick>0); strips=strips+1 end
    if r==.91 and g==.69 and b==.32 and alpha==1 then assert(x2>x1); dashes=dashes+1 end
end
p:draw(); assert(not listener.drawFailed and strips>=48 and dashes==24)
drawLine2D=savedDraw; listener:deleteMap()
print('PASS: independent scenario ensemble, ordered interval, translucent band geometry and dashed forecast in mock renderer')

-- Joint scenario engine, coverage, dependency propagation and history ranges.
local z=world(123); assert(E.advance(z,9)); local origin=z.goods.WHEAT
local fc=W.forecast(z,'WHEAT',1000); local snapshot=W.scenario(z,17)
assert(snapshot.worldSeed~=z.worldSeed and snapshot.goods.WHEAT.seed~=origin.seed)
assert(snapshot.goods.WHEAT~=origin and snapshot.goods.WHEAT.history~=origin.history)
assert(E.advance(snapshot,10)); eq(z.month,9)
local ratios={}; local base=math.max(.55,math.min(1.65,origin.factor*E.pressure(origin)*origin.chainCost))
for i=1,61 do local q=W.scenario(z,i); assert(E.advance(q,10)); local g=q.goods.WHEAT
    local value=math.max(.55,math.min(1.65,g.factor*E.pressure(g)*g.chainCost))/base
    local residual=(E.hash('native-residual:WHEAT:1',q.worldSeed)/2147483647*2-1)*.025
    ratios[i]=1000*value*(1+residual)
end
table.sort(ratios); near(fc[1].price,ratios[31]); near(fc[1].low,ratios[7]); near(fc[1].high,ratios[55]); assert(fc[6].coverage and W.coverage(z,'WHEAT'))
eq(W.harvestDistance(z,'WHEAT'),7); eq(W.harvestDistance(z,'MILK'),nil)
local f2=W.forecast(z,'WHEAT',2000); near(f2[1].price,2*fc[1].price)
local f3=W.forecast(z,'WHEAT',1000); near(f3[6].price,fc[6].price)
local chain=world(4321); chain.goods.SILAGE.factor=1.6; local effects=W.chainSnapshot(chain); assert(effects.MILK>1 and effects.CHEESE==1); chain.goods.MILK.chainCost=effects.MILK
assert(W.chainSnapshot(chain).CHEESE>1)
local h={}; for m=0,35 do h[#h+1]={month=m,price=1000+m} end
for _,n in ipairs({3,12,36}) do local graph=LEMarketChart.layout(h,35,nil,nil,n); eq(#graph.points,n); eq(graph.last,35) end
print('PASS: joint engine scenario median/quantiles, coverage, independent RNG, feed-to-milk-to-cheese chain, history ranges')
-- Simulate schema-7 old incorrect straw-based calibration. No rewriting observed
-- history or already settled farm volumes; only future reference is corrected.
local old=files['savegame4/livingEconomy.xml']; old['livingEconomy#yieldCalibration']=nil; old['livingEconomy#yieldWHEAT']=36800
local wheatKey; for i=0,old['livingEconomy#count']-1 do local k='livingEconomy.good('..i..')'; if old[k..'#name']=='WHEAT' then wheatKey=k end end
assert(wheatKey); local oldStock=old[wheatKey..'#farmStock']; local lastHistory=old[wheatKey..'.sample(0)#price']; local oldRef=old[wheatKey..'#virtualReferenceUsed']
listener:loadMap(); listener:update(2000); assert(not listener.failed); eq(listener.state.yieldCalibration,2); near(listener.state.cropYields.WHEAT,8000); near(listener.state.goods.WHEAT.farmStock,oldStock); near(listener.state.goods.WHEAT.virtualReferenceUsed,oldRef); near(listener.state.goods.WHEAT.history[1].price,lastHistory)
commands.leMarketChart('3'); eq(listener.chartMonths,3); commands.leMarketChart('36'); eq(listener.chartMonths,36); commands.leMarketChart('4'); eq(listener.chartMonths,36)
FSCareerMissionInfo.saveToXMLFile(g_currentMission.missionInfo); eq(files['savegame4/livingEconomy.xml']['livingEconomy#yieldCalibration'],2); listener:deleteMap()
print('PASS: schema 7 straw-yield migration, preserved settled litres/history, saved calibration revision, chart range command')
-- Typical catalogue size: a shared ensemble, no dependence on live RNG.
local full=world(521); local n=0; for _ in pairs(full.goods) do n=n+1 end
for i=n+1,138 do E.ensure(full,'MOD_GOOD_'..i) end
full.activeNames={}; for name in pairs(full.goods) do full.activeNames[name]=true end
assert(E.advance(full,21)); local start=os.clock(); local f=W.forecast(full,'WHEAT',1118); local elapsed=os.clock()-start
assert(#f==6 and f[6].low<=f[6].price and f[6].price<=f[6].high)
local fMilk=W.forecast(full,'MILK',1962); assert(#fMilk==6)
full.worldSeed=99; for _,g in pairs(full.goods) do g.seed=77 end
local same=W.forecast(full,'WHEAT',1118); near(f[6].price,same[6].price)
print(string.format('PASS: shared 138-good ensemble, cached across goods, hidden RNG independence (local CPU %.3f s)',elapsed))

-- UI data is display-only, persists independently from the simulation.
local D,U=LEMarketUIData,LEAgrarMarketUI
local uiState=world(4321); uiState.fieldArea=126.85921; uiState.cropYields={WHEAT=8900,BARLEY=9600,OAT=5700,MAIZE=9200,CANOLA=5800}; uiState.regionMode='auto'; uiState.autoAreaScale=1; uiState.regionScale=1
assert(E.advance(uiState,1)); local archive=D.new(); local g=uiState.goods.WHEAT; g.stock=1.5
local area,yield=D.area(uiState,'WHEAT'); near(area,E.reference(uiState,'WHEAT')*12/8900*g.areaFactor); eq(yield,8900)
local rows,total,base=D.areaRows(uiState); eq(#rows,5); near(total,base*.8)
local oldStock=g.farmStock; local oldSeed=g.seed; D.capture(uiState,archive); D.capture(uiState,archive); eq(#archive.areas,1); assert(#archive.news>0); eq(g.farmStock,oldStock); eq(g.seed,oldSeed)
assert(E.advance(uiState,2)); D.capture(uiState,archive); eq(#archive.areas,2)
local xml=createXMLFile('ui','ui.xml','livingEconomy'); D.write(xml,archive); local archived=D.read(xml,uiState); eq(#archived.areas,2); eq(#archived.news,#archive.news); near(archived.areas[1].values.WHEAT,archive.areas[1].values.WHEAT)
assert(D.num(12345.6,2)=='12.345,60'); eq(D.num(-12345,0),'-12.345'); eq(D.num(nil),'–')
print('PASS: Agrarmarkt presentation data, hectare conservation, bounded archive and XML round-trip without simulation mutation')

-- All six views, real renderer arguments, hit regions, and working navigation.
local mock={state=uiState,uiArchive=archived,uiRevision=0,quote=function(_,n) return 1000 end,chartRange=function(m,r) m.range=r end,cmd=function(m,v) m.state.enabled=v=='on' end,world=function(m,k,v) if v then m.state[k..'Enabled']=v=='on' else m.state.worldEnabled=k=='on' end end}
for _,n in ipairs({'WHEAT','BARLEY','OAT','MAIZE','CANOLA','MILK','FLOUR','BREAD','CHEESE'}) do local good=E.ensure(uiState,n); E.record(good,1,900); E.record(good,2,1000) end
uiState.forecastEnabled=true; uiState.chainsEnabled=true
local ui=U.new(mock); local nativeDraw=drawLine2D; local nativeText=renderText; local frames={}; local currentFrame
function drawFilledRect(x,y,w,h,r,g,b,a) assert(x>=0 and y>=0 and x+w<=1.00001 and y+h<=1.00001); if currentFrame then currentFrame[#currentFrame+1]={'R',x,y,w,h,r,g,b,a} end end
local tc={1,1,1,1}; local bold=false
function setTextColor(r,g,b,a) tc={r,g,b,a} end
function setTextBold(v) bold=v end
function drawLine2D(x,y,x2,y2,t,r,g,b,a) assert(x>=0 and y>=0 and x2<=1.00001 and y2<=1.00001 and t>0); if currentFrame then currentFrame[#currentFrame+1]={'L',x,y,x2,y2,t,r,g,b,a} end end
function renderText(x,y,size,txt) assert(x>=0 and y>=0 and x<=1 and y<=1 and size>0 and type(txt)=='string'); if currentFrame then currentFrame[#currentFrame+1]={'T',x,y,size,tc[1],tc[2],tc[3],tc[4],bold and 1 or 0,txt:gsub('[\r\n\t]',' ')} end end
for _,i in ipairs({1,2,3,4,5,7}) do ui.tab=i; currentFrame={}; U.draw(ui); frames[i]=currentFrame; assert(#ui.hits>=6 and #currentFrame>30) end
currentFrame=nil; ui.tab=1; U.draw(ui); assert(U.click(ui,.105+.133+.01,.77)); eq(ui.tab,2); U.draw(ui); U.click(ui,.345,.55); eq(ui.range,3); eq(mock.range,3); U.draw(ui); U.click(ui,.84,.55); eq(ui.showForecast,false)
ui.tab=3; U.draw(ui); U.click(ui,.105+.13*3+.01,.66); eq(ui.filter,'rumor'); ui.tab=7; U.draw(ui); U.click(ui,.77,.655); eq(mock.state.enabled,false); U.draw(ui); U.click(ui,.77,.655); eq(mock.state.enabled,true)
-- Save primitive traces outside the ZIP for a layout review if requested by the developer.
if os.getenv('LE_UI_TRACE') then for i,f in ipairs(frames) do local out=assert(io.open(os.getenv('LE_UI_TRACE')..'/ui'..i..'.tsv','w')); for _,r in ipairs(f) do for j,v in ipairs(r) do if j>1 then out:write('\t') end; out:write(tostring(v)) end; out:write('\n') end; out:close() end end
print('PASS: all six Agrarmarkt render paths, chart ranges, forecast switch, news filters, settings callbacks and hit testing')

-- Mock the documented native GUI interface; old tests above deliberately ran
-- without it so that the detailed price fallback remains covered as well.
g_currentModDirectory='./'; local baseFrame={}; TabbedMenuFrameElement=baseFrame
function Class(cls,base) setmetatable(cls,{__index=base}); return {__index=cls} end
function baseFrame.new(_,mt) return setmetatable({elements={},visible=false},mt) end
function baseFrame:setTitle(v) self.title=v end
function baseFrame:setVisible(v) self.visible=v end
function baseFrame:onFrameOpen() end
function baseFrame:onFrameClose() end
function baseFrame:draw() end
function baseFrame:mouseEvent() return false end
function baseFrame:keyEvent() return false end
function baseFrame:requestClose() return true end
function baseFrame:setMenuButtonInfo(v) self.buttons=v end
InputAction={MENU_EXTRA_1='MENU_EXTRA_1',MENU_EXTRA_2='MENU_EXTRA_2',MENU_ACCEPT='MENU_ACCEPT',MENU_BACK='MENU_BACK'}
GuiUtils={getUVs=function(v,ref) eq(ref[1],64); return v end}
g_gui={loadGui=function(_,path,name,f,isFrame) assert(path=='./gui/AgrarMarket.xml' and isFrame); local root={name=name}; f.elements={root}; return root end}
local pg={pages={},elements={}}
function pg:addElement(f) self.elements[#self.elements+1]=f; self.pages[#self.pages+1]={element=f,title=''} end
function pg:removeElement(f) for i,v in ipairs(self.elements) do if v==f then table.remove(self.elements,i); table.remove(self.pages,i); break end end end
function pg:updatePageMapping() end
function pg:getPageIdByElement(f) for i,v in ipairs(self.elements) do if v==f then return i end end end
function pg:getPageMappingIndex(id) return id end
local menu={pageStatistics=p,pagingElement=pg,pageFrames={},pageSelector={setState=function(a,v) a.state=v end},predicates={}}
function menu:registerPage(f,pos,predicate) table.insert(self.pageFrames,pos or #self.pageFrames+1,f); self.predicates[f]=predicate; self.lastRegistered=f; f:setVisible(false) end
function menu:addPageTab(f,path,uv) assert(path=='./gui/marketIcon.dds' and uv[3]==64); if self.failTab then error('mock tab registration failure') end end
function menu:unregisterPage() local f=self.lastRegistered; for i,v in ipairs(self.pageFrames) do if v==f then table.remove(self.pageFrames,i);break end end; self.predicates[f]=nil end
function menu:rebuildTabList() end
function menu:updatePages() end
p.mouseEvent=function() return false end; local oldMouse=p.mouseEvent
-- A nonempty native menu reproduces the real insertion position and keeps
-- native page ordering and the selected Settings page intact.
do
local mapPage,settingsPage,helpPage={name='map'},{name='settings'},{name='help'}
menu.pageSettings=settingsPage;menu.pageHelpLine=helpPage
local function resetNativePages()
    menu.pageFrames={mapPage,p,settingsPage,helpPage}
    pg.elements={};pg.pages={}
    for _,v in ipairs(menu.pageFrames) do pg:addElement(v) end
    pg.currentPageIndex=3;pg.currentPageMappingIndex=3
end
resetNativePages()
g_inGameMenu=menu; listener:loadMap(); listener:update(2000); assert(listener.marketPageReady)
eq(#menu.pageFrames,5);eq(#pg.pages,5);eq(pg.pages[3].title,'Agrarmarkt')
local function checkPageOrder(frame)
    local expected={mapPage,p,frame,settingsPage,helpPage}
    for i,v in ipairs(expected) do eq(menu.pageFrames[i],v);eq(pg.pages[i].element,v);eq(pg.elements[i],v) end
end
checkPageOrder(listener.marketFrame);eq(pg.currentPageIndex,4);eq(pg.currentPageMappingIndex,4)

commands.leMarketTest('legacy'); p.productList.selectedIndex=1; p.productList.selectedSectionIndex=1; p:updateFluctuations(); assert(listener.visual.graph.forecast)
local strings={}; function renderText(x,y,size,txt) strings[#strings+1]=txt end
p:draw(); local seen={}; for _,v in ipairs(strings) do seen[v]=true; assert(not v:find('KI Vormonat',1,true) and not v:find('Erfasste Stationsverkäufe',1,true)) end
assert(seen['Agrarmarkt >']); local hits=listener.priceHits.hits; local h=hits[4]; assert(p:mouseEvent(h.x+.001,h.y+.001,false,true,1,false)); eq(listener.priceForecastHidden,true); listener:quote('WHEAT'); assert(not listener.visual.graph.forecast)
p:draw(); h=listener.priceHits.hits[5]; assert(p:mouseEvent(h.x+.001,h.y+.001,false,true,1,false)); eq(menu.pageSelector.state,3); eq(listener.marketFrame.ui.tab,2)
local frame=listener.marketFrame; frame:setVisible(true); frame:onFrameOpen(); frame:draw(); assert(not frame.leDrawFailed); assert(frame.buttons and #frame.buttons==4)
local oldFocus=frame.ui.focus; frame.buttons[2].callback(); assert(frame.ui.focus~=oldFocus)
FSCareerMissionInfo.saveToXMLFile(g_currentMission.missionInfo); local savedArchive=listener.uiArchive; listener:deleteMap(); eq(p.mouseEvent,oldMouse); assert(not menu.predicates[frame]()); listener:loadMap(); listener:update(2000); eq(#menu.pageFrames,5);checkPageOrder(frame); eq(listener.marketFrame,frame); assert(menu.predicates[frame]()); eq(#listener.uiArchive.areas,#savedArchive.areas); listener:deleteMap()
-- failed append does not leave a dangling menu entry or affect prices
menu.leAgrarMarketFrame=nil; resetNativePages(); menu.predicates={}; menu.failTab=true
listener:loadMap(); listener:update(2000); assert(not listener.failed and not listener.marketPageReady); eq(#menu.pageFrames,4); eq(#pg.pages,4);eq(menu.pageFrames[3],settingsPage);eq(pg.pages[3].element,settingsPage); listener:deleteMap()
renderText=nativeText; drawLine2D=nativeDraw
print('PASS: native Agrarmarkt registration, controller actions, compact native price chart, forecast toggle, menu jump, save/reload rebind and safe fallback (mock engine)')
print('PASS: native page placed after Prices, before Settings, other pages and registration failure rollback preserved')
end

-- Editorial news facts are immutable, old entries remain readable, and the
-- combined in-game data test covers event priority, price movers and drivers.
assert(D.selftest())
local editorial=world(123456); editorial.month=12; editorial.fieldArea=100
local eg=editorial.goods.WHEAT; eg.stock=.5; eg.eventCode=4; eg.eventSeverity=.31; eg.eventUntil=17; eg.virtualMonth=11; eg.virtualUnmet=6000; eg.lastDesired=10000
local ea=D.new(); D.capture(editorial,ea); local en
for _,v in ipairs(ea.news) do if v.name=='WHEAT' then en=v end end
assert(en and en.kind=='event'); near(en.facts.severity,.31); eq(D.topic(en.message),'demandDown')
eg.eventSeverity=.12; eg.stock=1.3; editorial.month=13; local before=#ea.news; D.capture(editorial,ea); near(en.facts.severity,.31); near(en.facts.stock,.5)
for _,v in ipairs(ea.news) do if v.name=='WHEAT' then assert(v==en) end end
-- Round-trip current and legacy items together without inventing old facts.
ea.news[#ea.news+1]={month=11,firstMonth=11,name='FLOUR',kind='analysis',message='Analyse: Rohstoffkosten veraendert'}
local ux=createXMLFile('ui','uinews.xml','livingEconomy'); D.write(ux,ea); local loaded=D.read(ux,editorial); local restored,legacyNews
for _,v in ipairs(loaded.news) do if v.name=='WHEAT' then restored=v elseif v.month==11 and v.name=='FLOUR' then legacyNews=v end end
assert(restored and legacyNews and not legacyNews.facts); near(restored.facts.severity,.31); near(restored.facts.stock,.5); assert(D.article(legacyNews).facts[1][2]:find('Nicht gespeichert',1,true))
-- A fresh event always outranks a contemporaneous unmet-demand notice.
assert(D.article(restored).impact:find('Weniger Käufe',1,true)); assert(#D.article(restored).why>40)
local rs=world(9); rs.month=12; local rg=rs.goods.WHEAT; rg.factor=1.3; rs.chainsEnabled=true
local inputs=D.drivers(rs,'FLOUR'); local wheat
for _,v in ipairs(inputs) do if v.name=='WHEAT' then wheat=v end end
assert(wheat and wheat.delta>0); near(wheat.delta,wheat.weight*30); rs.chainsEnabled=false; for _,v in ipairs(D.drivers(rs,'FLOUR')) do assert(v.delta==nil) end
local goods={'WHEAT','FLOUR','CHEESE'}; eq(U.filterNames(goods,'weiz')[1],'WHEAT'); eq(U.filterNames(goods,'käse')[1],'CHEESE'); eq(U.filterNames(goods,'Kaese')[1],'CHEESE'); eq(#U.filterNames(goods,'nichts'),0)
local linear=U.fillColor({34/255,34/255,34/255,1}); near(linear[1],.01599629336551); eq(linear[4],1)
print('PASS: article detail, historical fact migration, event priority, cooldown, cost contribution and search normalization, native palette conversion')

-- Test search input, UTF-8 backspace, selection and concrete news/detail actions.
local keys={KEY_return=13,KEY_esc=27,KEY_KP_enter=271,KEY_backspace=8}
ui.tab=5; ui.searchIndustry=''; ui.searchFocus='searchIndustry'; for _,c in ipairs({75,228,115,101}) do assert(U.searchKey(ui,c,999,keys)) end; eq(ui.searchIndustry,'Käse'); assert(U.searchKey(ui,0,keys.KEY_backspace,keys)); eq(ui.searchIndustry,'Käs'); assert(U.searchKey(ui,0,keys.KEY_backspace,keys)); assert(U.searchKey(ui,0,keys.KEY_backspace,keys)); eq(ui.searchIndustry,'K'); assert(U.searchKey(ui,0,keys.KEY_return,keys)); assert(not ui.searchFocus)
ui.searchIndustry='Mehl'; ui.industryOffset=0; U.draw(ui); eq(ui.industryName,'FLOUR'); assert(U.click(ui,.30,.67)); eq(ui.searchIndustry,''); ui.searchMarket='Weiz'; ui.tab=2; U.draw(ui); eq(ui.selected,'WHEAT'); assert(U.click(ui,.12,.67)); eq(ui.searchFocus,'searchMarket'); U.searchKey(ui,0,keys.KEY_return,keys)
ui.tab=3; ui.filter='all'; mock.uiArchive.news=loaded.news; ui.newsSelected=restored; ui.newsPage=0; uiState.forecastEnabled=true; U.draw(ui); assert(U.click(ui,.41,.13)); eq(ui.tab,2); eq(ui.selected,'WHEAT'); eq(ui.searchMarket,'')
print('PASS: keyboard search with umlauts, UTF-8 deletion, search reset, filtered selection and news-to-market navigation')
-- Export the actual new drawing primitives for review; not a game screenshot.
if os.getenv('LE_UI_TRACE') then
    function setTextColor(r,g,b,a) tc={r,g,b,a} end
    function setTextBold(v) bold=v end
    function drawLine2D(x,y,x2,y2,t,r,g,b,a) if currentFrame then currentFrame[#currentFrame+1]={'L',x,y,x2,y2,t,r,g,b,a} end end
    function renderText(x,y,size,txt) if currentFrame then currentFrame[#currentFrame+1]={'T',x,y,size,tc[1],tc[2],tc[3],tc[4],bold and 1 or 0,txt:gsub('[\r\n\t]',' ')} end end
    local function export(name)
        currentFrame={}; U.draw(ui); local out=assert(io.open(os.getenv('LE_UI_TRACE')..'/'..name..'.tsv','w')); for _,r in ipairs(currentFrame) do for j,v in ipairs(r) do if j>1 then out:write('\t') end; out:write(tostring(v)) end; out:write('\n') end; out:close(); currentFrame=nil
    end
    mock.state=editorial; mock.uiRevision=mock.uiRevision+1; editorial.forecastEnabled=true; ui.tab=3; ui.newsSelected=restored; ui.filter='all'; ui.focus=3; export('uiNews'); ui.tab=5; ui.industryName=nil; ui.searchIndustry=''; ui.focus=5; export('uiIndustry')
end

;(function()
-- 0.3.4: verify public rumor lifecycle, two simultaneous confirmed events,
-- immutable old reports, archive migration and numeric price decomposition.
local audit=W.audit(); eq(#audit,16)
local rs=world(567); rs.month=12; local wheat=rs.goods.WHEAT; wheat.eventCode=4; wheat.eventSeverity=.24; wheat.eventUntil=17
wheat.event2Code=1; wheat.event2Severity=.2; wheat.event2Until=18
wheat.rumorCode=3; wheat.rumorProbability=.5; wheat.rumorSeverity=.25; wheat.rumorDue=14; wheat.rumorResult=0
local aa=D.new(); D.capture(rs,aa); local count=0; local pending
for _,n in ipairs(aa.news) do if n.name=='WHEAT' then count=count+1; if n.kind=='rumor' then pending=n end end end
eq(count,3); assert(pending and pending.facts.rumorProbability==.5)
local ar=D.article(pending); assert(ar.why:find('50',1,true) and #ar.outlook>60 and #ar.source>0)
assert(ar.lead:find('Bestätigung',1,true)); assert(D.article({name='WHEAT',kind='analysis',message='Analyse: Geruecht nicht bestaetigt',month=13}).impact:find('kein zusätzlicher',1,true))
local f=W.forecast(rs,'WHEAT',1000); local z=f[6]; local cur=math.max(.55,math.min(1.65,wheat.factor*E.pressure(wheat)*wheat.chainCost)); local future=math.max(.55,math.min(1.65,z.base*z.pressure*z.chain)); near(z.price,1000*future/cur*(1+z.residual)); assert(D.forecastExplanation(rs,'WHEAT',f,1000):find('gleichzeitig',1,true))
wheat.rumorProbability=0; wheat.rumorResult=2; wheat.rumorResolved=12; rs.month=13; D.capture(rs,aa); eq(pending.facts.rumorProbability,.5)
local rejected=false; for _,n in ipairs(aa.news) do if n.name=='WHEAT' and D.topic(n.message)=='denied' then rejected=true end end; assert(rejected)
local saved=createXMLFile('ui','rumorNews.xml','livingEconomy'); D.write(saved,aa); local rr=D.read(saved,rs); local foundPending=false; for _,n in ipairs(rr.news) do if n.kind=='rumor' and n.name=='WHEAT' then eq(n.facts.rumorProbability,.5); foundPending=true end end; assert(foundPending)
for _,msg in ipairs({'Fehlbedarf','Ernteausfallrisiko','Produktionsstoerung','Nachfrageboom','Nachfrageeinbruch','schwache kommende','schwacher letzter','Anbauflaeche','Knappheit','Ueberangebot','Rohstoffkosten','Geruecht nicht bestaetigt','unbekannt'}) do local n={name='WHEAT',message=msg,kind='analysis',month=10}; local v=D.article(n); assert(v.source and #v.lead>30 and #v.why>30 and #v.impact>25 and #v.outlook>30); for _,word in ipairs({'Wirtschaftsmodell','Ereignisfaktor','simulierten','modellierte'}) do assert(not (v.lead..v.why..v.impact..v.outlook):find(word,1,true)) end end
print('PASS: 16 paired audit cases, rumor confirmation/rejection, overlapping events archive, editorial types, frozen snapshots and median price decomposition')

-- Native InputBinding-like context stack, ownership, keyboard navigation,
-- selection, delete, UTF-8, leaving through click or close.
local context='MENU'; local calls=0
local bind={getContextName=function() return context end,setContext=function(_,name,_,_) eq(context,'MENU'); context=name; calls=calls+1 end,revertContext=function(_,clear) assert(clear); eq(context,'LE_AGRARMARKT_SEARCH'); context='MENU'; calls=calls+1 end}
g_inputBinding=bind; local su=U.new(mock); su.searchMarket='Käse'; assert(U.beginSearch(su,'searchMarket')); eq(context,'LE_AGRARMARKT_SEARCH')
local keys={KEY_return=13,KEY_esc=27,KEY_left=1,KEY_right=2,KEY_home=3,KEY_end=4,KEY_delete=5,KEY_backspace=8,KEY_a=97,MOD_LCTRL=64,MOD_LSHIFT=1}
assert(U.searchKey(su,0,keys.KEY_home,keys)); assert(U.searchKey(su,0,keys.KEY_right,keys)); assert(U.searchKey(su,0,keys.KEY_delete,keys)); eq(su.searchMarket,'Kse')
assert(U.searchKey(su,0,keys.KEY_a,keys,64)); assert(U.searchKey(su,77,999,keys)); eq(su.searchMarket,'M')
U.releaseSearch(su); U.releaseSearch(su); eq(context,'MENU'); eq(calls,2)
assert(U.beginSearch(su,'searchIndustry')); U.click(su,0,0); eq(context,'MENU'); eq(calls,4)
assert(U.beginSearch(su,'searchIndustry')); context='OTHER'; U.releaseSearch(su); eq(context,'OTHER'); eq(calls,5); context='MENU'; g_inputBinding=nil
print('PASS: search context capture/restoration/ownership, cursor, selection, UTF-8 deletion and click-outside cleanup (mock engine)')

-- Persistence via the actual save adapter: old schema-7 entries don't have
-- optional fields; new values survive exactly without touching old prices.
menu.failTab=false; menu.leAgrarMarketFrame=nil; menu.pageFrames={}; pg.elements={}; pg.pages={}; menu.predicates={}
listener:loadMap(); listener:update(2000); assert(listener.state and not listener.failed); local ss=listener.state; local gg=ss.goods.WHEAT
ss.eventsEnabled=true; ss.worldEnabled=true; ss.virtualEnabled=true; ss.balanceEnabled=true
local hist=gg.history[1].price; gg.rumorCode=3; gg.rumorDue=ss.month+2; gg.rumorProbability=.55; gg.rumorSeverity=.27; gg.rumorResult=0; gg.rumorResolved=-1; gg.event2Code=4; gg.event2Until=ss.month+4; gg.event2Severity=.24
FSCareerMissionInfo.saveToXMLFile(g_currentMission.missionInfo); listener:deleteMap(); listener:loadMap(); listener:update(2000); assert(not listener.failed); gg=listener.state.goods.WHEAT; eq(gg.rumorCode,3); near(gg.rumorProbability,.55); eq(gg.event2Code,4); near(gg.event2Severity,.24); eq(gg.history[1].price,hist)
-- Frame close releases text focus while the mock native context is still active.
local ff=listener.marketFrame; assert(ff); g_inputBinding=bind; context='MENU'; ff:setVisible(true); ff:onFrameOpen(); assert(U.beginSearch(ff.ui,'searchMarket')); ff:onFrameClose(); eq(context,'MENU'); assert(U.beginSearch(ff.ui,'searchMarket')); listener:deleteMap(); eq(context,'MENU'); g_inputBinding=nil
print('PASS: optional schema-7 rumor and second-event state round-trip, historical prices, menu close and unload input cleanup')

end)()

;(function()
-- 0.3.5: native dialog callback paths, cancellation, stale callback and UTF-8 limit.
local target,callback,default,caption
TextInputDialog={show=function(cb,t,v,title) callback,target,default,caption=cb,t,v,title end}
local v=U.new(mock); v.searchMarket='Weiz'; assert(U.beginSearch(v,'searchMarket')); eq(default,'Weiz'); eq(caption,'Ware suchen'); assert(not v.searchFocus and not v.searchBinding)
callback(target,'Weizen',true); eq(v.searchMarket,'Weizen'); eq(v.offset,0); assert(not v.searchDialogToken)
assert(U.beginSearch(v,'searchIndustry')); callback(target,'Käse',false); eq(v.searchIndustry,''); assert(not v.searchDialogToken)
assert(U.beginSearch(v,'searchIndustry')); callback(target,'Käse',true); eq(v.searchIndustry,'Käse'); eq(v.industryOffset,0)
assert(U.beginSearch(v,'searchIndustry')); local stale=callback; U.releaseSearch(v); stale(v,'Mehl',true); eq(v.searchIndustry,'Käse')
assert(U.applySearch(v,'searchIndustry',string.rep('a',47)..'ä')); eq(#v.searchIndustry,47)
TextInputDialog=nil
print('PASS: native search dialog callback, cancel, stale callback, UTF-8 limit and no custom input capture (mock)')

-- Raw GUI fallback delivers text before the frame consumes it and restores only its own hook.
local c='MENU'; g_inputBinding={getContextName=function() return c end,setContext=function(_,n) c=n end,revertContext=function() c='MENU' end}
local rawCalls=0; local old=function() rawCalls=rawCalls+1 end; g_gui.keyEvent=old; Input={KEY_return=13,KEY_esc=27,KEY_KP_enter=271}
assert(U.beginSearch(v,'searchMarket')); assert(g_gui.keyEvent~=old); assert(g_gui:keyEvent(77,999,0,true)); eq(v.searchMarket,'WeizenM'); eq(rawCalls,0); assert(g_gui:keyEvent(0,13,0,false)); eq(g_gui.keyEvent,old); eq(c,'MENU'); g_gui:keyEvent(77,999,0,true); eq(rawCalls,1); g_inputBinding=nil; Input=nil; g_gui.keyEvent=nil
print('PASS: raw GUI fallback keyboard routing and owned hook/context restoration (mock)')

-- Expiry follow-up, current filter status, archive cap for routine commentary.
local state=E.new(10,932,false); state.enabled=true; state.worldEnabled=true; state.virtualEnabled=true; state.eventsEnabled=true; state.chainsEnabled=true
local g=E.ensure(state,'WHEAT'); g.eventCode=4;g.eventUntil=11;g.eventSeverity=.3;g.rumorCode=1;g.rumorDue=12;g.rumorProbability=.5;g.rumorSeverity=.2
for i=1,20 do local x=E.ensure(state,'TESTPRODUCT'..i); x.stock=1.3+i*.01 end
local a=D.new(); D.capture(state,a); local ev,rum,regular
regular=0; for _,n in ipairs(a.news) do if n.name=='WHEAT' and n.kind=='event' then ev=n elseif n.name=='WHEAT' and n.kind=='rumor' then rum=n elseif n.kind=='analysis' then regular=regular+1 end end
assert(ev and rum); eq(D.newsStatus(state,ev),'active');eq(D.newsStatus(state,rum),'pending');eq(regular,6); local active,pending=D.eventCounts(state);eq(active,1);eq(pending,1)
state.month=11; D.capture(state,a); eq(D.newsStatus(state,ev),'expired'); local expiry; for _,n in ipairs(a.news) do if D.topic(n.message)=='expired' then expiry=n end end; assert(expiry and expiry.facts.eventCode==4);assert(D.article(expiry).title:find('ausgelaufen',1,true)); state.goods.WHEAT.rumorResult=2;state.goods.WHEAT.rumorResolved=12;state.month=13;D.capture(state,a);eq(D.newsStatus(state,rum),'denied')
print('PASS: active/pending status, event expiry follow-up, rumor resolution display, six routine reports per month')

-- 60 independent seeds, 120 months each, 9 pilot markets. Count new confirmed
-- event identities once, and six-month windows with no confirmation.
local total,quiet,windows=0,0,0
for seed=1,60 do
 local s=E.new(0,E.hash('testseed:'..seed,3197),false); s.enabled=true;s.worldEnabled=true;s.virtualEnabled=true;s.eventsEnabled=true;s.linksEnabled=true;s.chainsEnabled=true
 for name in pairs(E.virtualReference) do E.ensure(s,name) end
 local prev={}; local wc=0
 for m=1,120 do assert(E.advance(s,m)); local now={}; local new=0
  for name,g in pairs(s.goods) do for _,ev in ipairs({{g.eventCode,g.eventUntil},{g.event2Code,g.event2Until}}) do if ev[1]>0 and ev[2]>m-1 then local key=name..':'..ev[1]..':'..ev[2]; now[key]=true;if not prev[key] then new=new+1 end end end end
  prev=now;total=total+new;wc=wc+new;if m%6==0 then windows=windows+1;if wc==0 then quiet=quiet+1 end;wc=0 end
 end
end
assert(total>2500 and total<5000 and quiet<120 and quiet>0)
print(('PASS: event cadence: %d confirmed events / 7200 months; %d quiet six-month windows / %d'):format(total,quiet,windows))

-- Export actual integration logs through mocked native XML; no save or time change.
function getUserProfileAppPath() return 'profile/' end
menu.failTab=false; menu.leAgrarMarketFrame=nil; menu.pageFrames={}; pg.elements={}; pg.pages={}; menu.predicates={}
listener:loadMap(); listener:update(2000); assert(listener.state and not listener.failed); local s=listener.state; local before=s.month; local saved=files['savegame4/livingEconomy.xml']; local result=commands.leMarketTest('report'); assert(result:find('Testbericht gespeichert',1,true)); local x=files['profile/LivingEconomy_Testbericht.xml']; assert(x);eq(x['livingEconomyReport#version'],'0.5.6.3');eq(x['livingEconomyReport#month'],before);assert(x['livingEconomyReport#entries']>10);local first=x['livingEconomyReport.entry(0)#text'];assert(first:find('LOAD',1,true));assert(commands.leMarketUI('search','Weizen'));eq(listener.marketFrame.ui.searchMarket,'Weizen');assert(commands.leMarketUI('industry','Käse'));eq(listener.marketFrame.ui.searchIndustry,'Käse');commands.leMarketExport();local y=files['profile/LivingEconomy_Testbericht.xml'];assert(y['livingEconomyReport#entries']>x['livingEconomyReport#entries']);eq(y['livingEconomyReport.entry(0)#text'],first);eq(s.month,before);eq(files['savegame4/livingEconomy.xml'],saved);listener:deleteMap();getUserProfileAppPath=nil
print('PASS: combined live diagnostic XML export, session retention, repeat export, console search fallback and no savegame writes (mock)')
end)()

;(function()
local audit=W.industryAudit(); eq(#audit,7); for _,v in ipairs(audit) do print(('INDUSTRY CASE %s: %.6f vs %.6f'):format(v.label,v.changed,v.baseline)) end
print('PASS: native-recipe industry pilot, opposite direction, lag, input shortage, price, capacity and 1200-month cyclic stability')
assert(D.trackingAudit()); print('PASS: independent event counterfactual, concurrent events, immutable historical forecast, final price reaction and scoring')
-- Runtime recipe filtering, alternate recipes, no physical pilot duplication.
local function item(n,a,v,m) return {name=n,amount=a,value=v,managed=m~=false} end
local inputs={item('WHEAT',2,10)}; local valid={inputs=inputs,outputs={item('FLOUR',1,20)},cycles=100}
local mixed={inputs=inputs,outputs={item('FLOUR',1,20),item('BRAN',1,5)},cycles=100}
local unsupported={inputs={item('UNMANAGED',1,5,false)},outputs={item('FLOUR',1,20)},cycles=100}
local physical={inputs=inputs,outputs={item('MILK',1,20)},cycles=100}
local self={inputs={item('FLOUR',1,5)},outputs={item('FLOUR',1,20)},cycles=100}
local recipes=W.buildIndustry({valid,mixed,unsupported,physical,self}); eq(#recipes.FLOUR,1); assert(not recipes.MILK)
local state=E.new(9,124,false);state.enabled=true;state.worldEnabled=true;state.virtualEnabled=true;state.eventsEnabled=true;state.forecastEnabled=true;state.chainsEnabled=true;state.industryEnabled=true
local g=E.ensure(state,'WHEAT'); E.ensure(state,'FLOUR'); state.industryRecipes=recipes; state.recipeLinks=W.buildLinks({valid}); E.record(g,8,1000); E.record(g,9,950)
local a=D.new(); local n={month=9,firstMonth=9,name='WHEAT',kind='event',message='Bestaetigte Marktmeldung: Nachfrageeinbruch',facts={eventCode=4,untilMonth=10,severity=.2},newPublication=true}; a.news={n}; g.eventCode=4;g.eventUntil=10;g.eventSeverity=.2;g.eventEffects={{code=4,untilMonth=10,month=9,delta=-3,productionDelta=0}}
D.track(state,a); assert(n.track.forecast6); near(n.track.effect,-3);near(D.impact(state,a,n).observed,-5)
local xx=createXMLFile('ui','industryTracking.xml','livingEconomy');D.write(xx,a);local read=D.read(xx,state);eq(#read.news,1);near(read.news[1].track.forecast6,n.track.forecast6);near(read.news[1].track.effect,-3)
local old={month=9,name='WHEAT',kind='event',message=n.message,facts=n.facts}; local a2=D.new(); a2.news={old}; D.track(state,a2); assert(not old.track.forecast6) -- migrated archive cannot reconstruct original forecast
print('PASS: incomplete/multi-output/self-input recipes excluded, historical tracking XML round-trip and no fabricated legacy forecasts')
-- Actual save adapter retains optional pilot fields and legacy archive.
menu.failTab=false; menu.leAgrarMarketFrame=nil; menu.pageFrames={}; pg.elements={}; pg.pages={}; menu.predicates={}
listener:loadMap();listener:update(2000);assert(not listener.failed);local ss=listener.state;ss.industryEnabled=true; local gg=ss.goods.WHEAT;gg.industryDemand=.05;gg.industryMonth=ss.month;gg.industryDemandBase=1;gg.industryCapacityBase=12345
FSCareerMissionInfo.saveToXMLFile(g_currentMission.missionInfo);listener:deleteMap();listener:loadMap();listener:update(2000);assert(not listener.failed);gg=listener.state.goods.WHEAT;assert(listener.state.industryEnabled);near(gg.industryDemand,.05);near(gg.industryCapacityBase,12345);listener:deleteMap()
print('PASS: optional industry settings and numeric state through real save adapter (mock XML)')
end)()

;(function()
-- Full engine comparison (not just the snapshot): bread-demand change reaches
-- wheat only after an extra month, with the physical wheat flow conserving litres.
local function fixture(on)
    local s=E.new(0,3461,false); s.enabled=true;s.worldEnabled=true;s.virtualEnabled=true;s.chainsEnabled=true;s.industryEnabled=on
    local function recipe(a,b) return {inputs={{name=a,amount=1,value=10,managed=true}},outputs={{name=b,amount=1,value=20,managed=true}},cycles=100} end
    for _,n in ipairs({'WHEAT','FLOUR','BREAD'}) do E.ensure(s,n) end
    s.goods.WHEAT.farmStock=300000;s.goods.BREAD.demand=1.4;local r={recipe('WHEAT','FLOUR'),recipe('FLOUR','BREAD')};s.industryRecipes=W.buildIndustry(r);s.recipeLinks=W.buildLinks(r)
    return s
end
local a,b=fixture(true),fixture(false);assert(E.advance(a,1));assert(E.advance(b,1));near(a.goods.WHEAT.lastDesired,b.goods.WHEAT.lastDesired); assert(a.goods.FLOUR.industryDemand>0)
assert(E.advance(a,2));assert(E.advance(b,2));assert(a.goods.WHEAT.lastDesired>b.goods.WHEAT.lastDesired);local g=a.goods.WHEAT;near(g.lastOpeningFarm+g.lastHarvest-g.virtualSold-g.lastLoss,g.farmStock)
print(('PASS: full engine industry feedback, wheat demand %.2f vs %.2f litres and conserved farm stock'):format(g.lastDesired,b.goods.WHEAT.lastDesired))
local a2=D.new();local event={name='WHEAT',kind='event',month=1,message='Bestaetigte Marktmeldung: Ernteausfallrisiko',facts={eventCode=1,untilMonth=3},track={startPrice=1000,lastPrice=900,effect=2,links='FLOUR,BREAD',forecastOrigin=1000,forecast6=1200,actual6=1100,low6=900,high6=1400}};local closing={name='WHEAT',kind='analysis',month=3,message='Analyse: Marktereignis beendet: Ernteausfallrisiko',facts={eventCode=1,untilMonth=3}};a2.news={event,closing};near(D.impact(a,a2,closing).observed,-10);eq(D.impact(a,a2,closing).links,'FLOUR,BREAD');eq(D.newsStatus(a,closing),'expired');local dup={name=event.name,month=event.month,track=event.track};a2.news[#a2.news+1]=dup;local n,h=D.forecastScore(a2);eq(n,1);eq(h,1);local related=D.related(a,'WHEAT');assert(#related>=2);assert(related[1]=='FLOUR' and related[2]=='BREAD');print('PASS: historical closure links, frozen downstream exposure and deduplicated forecast scoring')
end)()

;(function()
-- Draw the new history filter and both detail modes with a completed event,
-- checking the exact UI callback path (the renderer is still mocked).
local savedState,savedArchive=mock.state,mock.uiArchive
local s=E.new(10,314,false); s.enabled=true; s.worldEnabled=true; s.virtualEnabled=true; s.chainsEnabled=true; s.forecastEnabled=true
local g=E.ensure(s,'WHEAT'); E.ensure(s,'FLOUR'); E.record(g,9,1000); E.record(g,10,950)
local n={name='WHEAT',kind='event',month=8,message='Bestaetigte Marktmeldung: Ernteausfallrisiko',facts={eventCode=1,untilMonth=10,eventStart=7,severity=.2},track={startPrice=1100,lastPrice=950,startKnown=1,originMonth=7,observedMonth=10,effect=2.5,effectMonth=10,peakEffect=4.2,peakMonth=9,links='FLOUR',forecastOrigin=1000,forecast6=980,low6=800,high6=1150}}
mock.state=s;mock.uiArchive={news={n},areas={},lastMonth=10};mock.uiRevision=mock.uiRevision+1
local v=U.new(mock);v.tab=3;v.filter='history';v.newsSelected=n;U.draw(v);assert(v.newsSelected==n);v.newsDetail='forecast';U.draw(v);assert(#v.hits>8)
mock.state=savedState;mock.uiArchive=savedArchive
print('PASS: history-filter selection, journalistic reaction and measured forecast-detail rendering (mock)')
end)()

;(function()
local s=E.new(10,314,false);s.enabled=true;s.worldEnabled=true;s.virtualEnabled=true;s.eventsEnabled=true;local g=E.ensure(s,'WHEAT');assert(W.startEvent(s,'WHEAT',g,10,3,.2,2));eq(g.eventStart,10);assert(W.startEvent(s,'WHEAT',g,10,4,.2,4));eq(g.event2Start,10);W.event(s,'WHEAT',g,12);eq(g.eventCode,4);eq(g.eventStart,10);eq(g.event2Start,-1)
print('PASS: known event start timestamps, second-event promotion and historical measurement identity')
end)()

-- Conditional calibration must use actual scheduled rumors, not independent forced coin flips.
;(function()
local E,W=LEMarketEngine,LEWorldMarket
local names={'WHEAT','BARLEY','OAT','MAIZE','CANOLA','MILK','BUFFALOMILK','GOATMILK','SILAGE'}
local groups={}; for i=1,5 do groups[i]={n=0,yes=0,sum=0} end
local count,yes,sum=0,0,0
for seed=1,120 do
 local s=E.new(0,E.hash('seed:'..seed,3197),false); s.enabled=true;s.worldEnabled=true;s.virtualEnabled=true;s.eventsEnabled=true
 for _,name in ipairs(names) do E.ensure(s,name) end
 for m=0,119 do
  for _,name in ipairs(names) do local g=s.goods[name];local pending=g.rumorCode>0 and g.rumorResult==0;local p=g.rumorProbability
   W.event(s,name,g,m)
   if pending and g.rumorResult>0 then local b=groups[math.min(5,math.floor((p-.25)*10)+1)]; b.n=b.n+1;b.sum=b.sum+p;count=count+1;sum=sum+p;if g.rumorResult==1 then b.yes=b.yes+1;yes=yes+1 end end
  end
 end
end
assert(count>4000 and count<7000)
assert(math.abs(yes-sum)/count<.025)
for i,b in ipairs(groups) do assert(b.n>700 and math.abs(b.yes-b.sum)/b.n<.05, 'uncalibrated rumor band '..i) end
print(('PASS: conditional rumor calibration, %d resolved, %d confirmed, %.2f expected; all five probability bands within 5 pp'):format(count,yes,sum))
end)()

;(function()
 local s=E.new(0,123,false);local D=LEMarketUIData; local a=D.new(); E.ensure(s,'WHEAT'); E.ensure(s,'BARLEY');
 local r={name='WHEAT',kind='rumor',facts={rumorCode=1,rumorDue=4,rumorProbability=.6},track={result=1}};a.news={r,r,{name='BARLEY',kind='rumor',facts={rumorCode=1,rumorDue=4,rumorProbability=.4},track={result=2}},{name='WHEAT',kind='rumor',facts={rumorCode=1,rumorDue=8,rumorProbability=.7}}}; local n,y,p=D.rumorScore(s,a);eq(n,2);eq(y,1);near(p,1)
 print('PASS: archived rumor calibration excludes unresolved records and deduplicates identities')
end)()

;(function()
 local s=E.new(10,932,false); s.enabled=true;s.worldEnabled=true;s.virtualEnabled=true;s.eventsEnabled=true;s.chainsEnabled=true
 local g=E.ensure(s,'WHEAT');g.eventCode=4;g.eventUntil=12;g.eventSeverity=.3;g.rumorCode=1;g.rumorDue=12;g.rumorProbability=.5;g.rumorSeverity=.2
 local m=E.ensure(s,'MAIZE');m.stock=1.3;m.farmStock=120000
 local a=D.new();D.capture(s,a);local current=D.currentNews(s,a);eq(#current,3);eq(current[1].kind,'event');eq(current[2].kind,'rumor');eq(current[3].kind,'analysis')
 local old=current[3];s.month=11;current=D.currentNews(s,a);eq(#current,2);assert(old.month==10)
 local f={};for i=1,6 do f[i]={price=1300,coverage=4,pressure=1.1} end
 local result=D.analysisOutlook(s,'MAIZE',f,1000);assert(result:find('sinkt',1,true) and result:find('+30.0 %',1,true) and result:find('spätere Vermarktung',1,true));f[6].price=800;assert(D.analysisOutlook(s,'MAIZE',f,1000):find('frühere Teilverkäufe',1,true));assert(D.analysisOutlook(s,'MAIZE',nil,1000):find('fehlt',1,true))
 print('PASS: current news includes current-month analyses without stale reports, active priority and actionable coverage outlook')
end)()

;(function()
 local s=E.new(10,932,false);s.enabled=true; local g=E.ensure(s,'WHEAT'); E.record(g,9,1000); E.record(g,10,1080)
 local a=D.new();local price=1080; local v=U.new({state=s,uiArchive=a,uiRevision=0,quote=function() return price end});v.tab=2;v.showForecast=false
 local oldText,oldColor=renderText,setTextColor;local colors,tc={},{}
 function setTextColor(r,g,b,a) tc={r,g,b,a} end
 function renderText(x,y,size,txt) if txt:find('zur Vormonatsstichprobe',1,true) then colors[#colors+1]={txt=txt,color=tc} end end
 U.draw(v);eq(#colors,1);assert(colors[1].txt:find('+8.0',1,true));assert(colors[1].color[2]>colors[1].color[1]);price=920;v.manager.uiRevision=1;U.draw(v);eq(#colors,2);assert(colors[2].txt:find('-8.0',1,true));assert(colors[2].color[1]>colors[2].color[2]);price=1000;v.manager.uiRevision=2;U.draw(v);eq(#colors,3);near(colors[3].color[1],colors[3].color[2]);renderText=oldText;setTextColor=oldColor
 print('PASS: actual market-card render emits green positive, red negative and neutral zero monthly changes (mock)')
end)()

;(function()
    assert(W.ledgerAudit())
    local a,b=world(54321),world(54321);a.ledgerEnabled=true;b.ledgerEnabled=true;a.salesImpactEnabled=true;b.salesImpactEnabled=true
    for m=1,1200 do
        if m%11==0 then E.recordSale(a,'OAT',15000,10000); E.recordSale(b,'OAT',15000,10000) end
        assert(E.advance(a,m)); assert(E.advance(b,m))
        for n in pairs(E.virtualReference) do
            local g,h=a.goods[n],b.goods[n]; near(g.tradeStock,h.tradeStock); near(g.tradePressure,h.tradePressure); near(g.farmStock,h.farmStock)
            near(g.tradeOpening+g.virtualSold+g.tradePlayer-g.virtualBought-g.tradeExport,g.tradeStock)
            near(g.lastDesired,g.virtualBought+g.virtualUnmet); near(g.lastSalesStock,0)
        end
    end
    local s=world(105);s.ledgerEnabled=true;s.eventsEnabled=false;s.salesImpactEnabled=true;local g=s.goods.OAT;local ref=E.reference(s,'OAT')
    g.stock=.9;g.farmStock=0;g.virtualReferenceUsed=ref;g.factor=1;g.seed=1
    assert(E.recordSale(s,'OAT',10000,5000)); assert(E.advance(s,1)); near(g.tradeOpening,.5*ref*5);near(g.tradePlayer,10000);near(g.lastSold,10000);near(g.lastSalesStock,0)
    local stock=g.tradeStock;s.regionScale=2;assert(E.advance(s,2));near(g.tradeOpening,stock)
    s.ledgerEnabled=false; assert(E.advance(s,3));eq(g.ledgerActive,0); assert(E.pressure(g)>=.72)
    print('PASS: ledger audit, 100-year deterministic physical trade, conservation, player flow once, migration, reference change without rescaling and opt-out')
end)()

;(function()
    local s=world(741);s.ledgerEnabled=true; s.eventsEnabled=false; s.salesImpactEnabled=true; assert(E.advance(s,4));local g=s.goods.OAT;E.record(g,3,1500);E.record(g,4,1664)
    local stock,seed,month=g.tradeStock,g.seed,s.month;local f=W.forecast(s,'OAT',1664);local f12=W.forecast(s,'OAT',1664,12);local f24=W.forecast(s,'OAT',1664,24)
    eq(#f,6);eq(#f12,12);eq(#f24,24);eq(f24[24].month,month+24)
    for i=1,6 do near(f[i].price,f12[i].price);near(f[i].price,f24[i].price);near(f[i].flow.stock,f24[i].flow.stock) end
    for _,q in ipairs(f24) do assert(q.low<=q.price and q.price<=q.high and q.flow);near(q.flow.desired,q.flow.bought+q.flow.unmet);assert(q.flow.stock>=0 and q.flow.sold<=q.flow.offer+.00001) end
    eq(g.tradeStock,stock);eq(g.seed,seed);eq(s.month,month)
    f24[1].flow.stock=-123;assert(W.forecast(s,'OAT',1664,24)[1].flow.stock>=0)
    local u=U.new({state=s,uiArchive=D.new(),uiRevision=0,quote=function() return 1664 end,chartRange=function() end});u.tab=2;u.selected='OAT';U.draw(u);U.click(u,.88,.70);assert(u.flowDetail);U.draw(u)
    U.click(u,.76,.55);eq(u.forecastHorizon,24);U.draw(u);U.click(u,.88,.70);assert(not u.flowDetail);U.draw(u)
    print('PASS: 6/12/24 month shared scenario prefixes, intact state and forecast flow identities, forecast cache defensive copies, new ledger view and horizon controls (mock)')
end)()

;(function()
    menu.failTab=false; menu.leAgrarMarketFrame=nil; menu.pageFrames={}; pg.elements={}; pg.pages={}; menu.predicates={}
    listener:loadMap();listener:update(2000);assert(not listener.failed);commands.leMarketTest('legacy');local s=listener.state;local g=s.goods.WHEAT
    local env=g_currentMission.environment;env.currentPeriod=env.currentPeriod+1;if env.currentPeriod>12 then env.currentPeriod=1;env.currentYear=env.currentYear+1 end
    E.recordSale(s,'WHEAT',12345,10000);listener:update(2000);assert(not listener.failed);eq(g.ledgerActive,1);near(g.tradePlayer,12345);local stock,pressure,period,history=g.tradeStock,g.tradePressure,g.ledgerMonth,g.history[1].price;local target,order=g.tradeTargetLitres,g.tradeRestockOrder; local storageLoss,overflowLoss=g.farmStorageLoss,g.farmOverflowLoss
    FSCareerMissionInfo.saveToXMLFile(g_currentMission.missionInfo);listener:deleteMap();listener:loadMap();listener:update(2000);assert(not listener.failed and listener.state.ledgerEnabled);g=listener.state.goods.WHEAT;near(g.tradeStock,stock);near(g.tradePressure,pressure);eq(g.ledgerMonth,period);near(g.tradePlayer,12345);near(g.history[1].price,history);assert(g.tradeHistory and #g.tradeHistory>0);near(g.tradeHistory[#g.tradeHistory].player,12345);eq(g.tradeHistory[#g.tradeHistory].month,period);near(g.tradeTargetLitres,target);near(g.tradeRestockOrder,order);near(g.tradeHistory[#g.tradeHistory].target,target);near(g.farmStorageLoss,storageLoss);near(g.farmOverflowLoss,overflowLoss);near(g.tradeHistory[#g.tradeHistory].farmStorageLoss,storageLoss)
    commands.leMarketWorld('ledger','off');eq(g.ledgerActive,0);listener:deleteMap()
    print('PASS: actual save adapter round-trip of trade ledger, mode and historical samples, no duplicate sale on reload, module off restores old formula (mock XML)')
end)()

;(function()
    -- Controlled oat season: an exhausted market in June cannot buy what does
    -- not exist. July harvest and a player delivery independently relieve it.
    local function oat()
        local s=E.new(3,799,false);s.enabled=true;s.worldEnabled=true;s.virtualEnabled=true;s.ledgerEnabled=true;s.salesImpactEnabled=true
        local g=E.ensure(s,'OAT');g.farmStock=0;g.tradeStock=0;g.ledgerActive=1;g.ledgerMonth=2;g.virtualMonth=2;g.worldMonth=2;g.virtualReferenceUsed=E.reference(s,'OAT');g.tradePressure=1.35;g.stock=.4
        return s,g
    end
    local s,g=oat();local a,h=oat();E.recordSale(a,'OAT',150000,100000)
    assert(E.advance(s,4));assert(E.advance(a,4));eq(g.lastHarvest,0);eq(g.virtualBought,0);assert(g.virtualUnmet>0);near(g.tradeStock,0);assert(h.virtualBought>0 and h.virtualUnmet<g.virtualUnmet);assert(h.tradePressure<g.tradePressure)
    local prior=g.tradePressure; assert(E.advance(s,5));assert(g.lastHarvest>0 and g.virtualBought>0 and g.virtualUnmet>0 and g.virtualUnmet<g.lastDesired and g.tradePressure<prior)
    local count=#g.tradeHistory;W.recordTrade(g,g.ledgerMonth);eq(#g.tradeHistory,count)
    local initial=g.tradeHistory[1].stock;local f=W.forecast(s,'OAT',1664,24);eq(#g.tradeHistory,count);near(g.tradeHistory[1].stock,initial)
    assert(E.advance(s,65));eq(#g.tradeHistory,36);eq(g.tradeHistory[36].month,64)
    local u=U.new({state=s,uiArchive=D.new(),uiRevision=0,quote=function() return 1664 end,chartRange=function() end});u.tab=2;u.selected='OAT';u.flowDetail=true;u.showForecast=false;U.draw(u);U.click(u,.55,.55);assert(u.flowHistory);U.draw(u);U.click(u,.55,.17);eq(u.flowOffset,10);U.draw(u)
    print('PASS: controlled oat shortage -> player delivery and harvest relief, price pressure response, 36-month history, no forecast history writes, history pagination (mock)')
end)()

;(function()
    local s=world(741);s.ledgerEnabled=true; s.eventsEnabled=false; assert(E.advance(s,4));local g=s.goods.OAT
    local facts=D.snapshot(s,'OAT');near(facts.tradeStock,g.tradeStock);near(facts.tradeBought,g.virtualBought)
    local a=D.new();a.news={{month=s.month,firstMonth=s.month,name='OAT',kind='analysis',message='Analyse: Ueberangebot moeglich',facts=facts}}
    local x=createXMLFile('ui','tradeNews.xml','livingEconomy');D.write(x,a);local r=D.read(x,s);near(r.news[1].facts.tradeStock,g.tradeStock);near(r.news[1].facts.tradeBought,g.virtualBought)
    local count=0;for _ in pairs(s.goods) do count=count+1 end;for i=1,138-count do E.ensure(s,'EXTRA_'..i) end
    local t=os.clock();local f=W.forecast(s,'OAT',1664,24);local dt=os.clock()-t;eq(#f,24);assert(f[24].flow and W.forecast(s,'EXTRA_1',1000)[1].price>0)
    print(('PASS: historical trade facts round-trip; shared 138-good 24-month ensemble (local CPU %.3f s)'):format(dt))
end)()

;(function()
    local function milk(active)
        local s=E.new(0,909,false);s.enabled=true;s.worldEnabled=true;s.virtualEnabled=true;s.ledgerEnabled=true;s.eventsEnabled=true
        local g=E.ensure(s,'GOATMILK');g.farmStock=0;g.tradeStock=200000;g.ledgerActive=1;g.ledgerMonth=-1;g.virtualMonth=-1;g.virtualReferenceUsed=50000;g.stock=1.2;g.rumorResolved=0
        if active then g.eventCode=2;g.eventUntil=8;g.eventSeverity=.30;g.eventStart=0 end
        return s,g
    end
    local s,g=milk(true); local a,h=milk(false); near(g.tradeStock,200000)
    W.flow(s,'GOATMILK',g,50000,1,1,0);W.flow(a,'GOATMILK',h,50000,1,1,0)
    near(g.lastHarvest/h.lastHarvest,.7);near(g.tradeStock,50000);assert(g.tradeExport>0);near(g.tradeOpening+g.virtualSold+g.tradePlayer-g.virtualBought-g.tradeExport,g.tradeStock)
    for m=1,6 do g.rumorResolved=m;h.rumorResolved=m;W.flow(s,'GOATMILK',g,50000,1,1,m); W.flow(a,'GOATMILK',h,50000,1,1,m);near(g.tradeOpening+g.virtualSold-g.virtualBought-g.tradeExport,g.tradeStock);assert(g.tradeStock<=50000+.00001);near(g.lastDesired,g.virtualBought+g.virtualUnmet) end
    assert(g.virtualUnmet>0 and h.virtualUnmet==0 and g.tradePressure>h.tradePressure)
    print('PASS: milk reserve cap migration, explicit overflow, 30% production disruption drains reserves and eventually creates genuine unmet demand')
end)()

;(function()
    local s=E.new(10,203,false);s.enabled=true; E.ensure(s,'WHEAT'); E.ensure(s,'OAT');local a=D.new(); local n={name='WHEAT',kind='analysis',month=10,message='Analyse: Ueberangebot moeglich'};local m={name='OAT',kind='analysis',month=10,message='Analyse: weitere Knappheit moeglich'};a.news={n,m}
    local u=U.new({state=s,uiArchive=a,uiRevision=0,quote=function() return 1000 end});u.tab=3;u.filter='active';U.draw(u);eq(#D.currentNews(s,a),2);assert(not m.read)
    U.click(u,.2,.57);eq(m.read,true);eq(#D.currentNews(s,a),1);U.draw(u);eq(u.newsSelected,m);assert(not D.newsVisible(s,m,'analysis'));assert(not D.newsVisible(s,m,'all'));assert(D.newsVisible(s,m,'history'))
    U.click(u,.2,.57);U.draw(u);eq(n.read,true);eq(#D.currentNews(s,a),0);eq(u.newsSelected,n)
    local x=createXMLFile('ui','readnews.xml','livingEconomy');D.write(x,a);local r=D.read(x,s);eq(#r.news,2);eq(#D.currentNews(s,r),0);assert(r.news[1].read and r.news[2].read);assert(D.newsVisible(s,r.news[1],'history'))
    local ev={name='WHEAT',kind='event',month=10,message='Bestaetigte Marktmeldung: Nachfrageboom'};D.markRead(ev);assert(not ev.read)
    print('PASS: explicit UI click removes analysis from current/unread lists, detail remains, history and saved read status, events unchanged (mock)')
end)()

;(function()
    assert(W.stockAudit())
    local s=world(555);s.ledgerEnabled=true;s.eventsEnabled=false; assert(E.advance(s,3));local g=s.goods.WHEAT
    local target,stock,history=g.tradeTargetLitres,g.tradeStock,#g.tradeHistory;local f=W.forecast(s,'WHEAT',1000,24)
    assert(f[1].flow.target>0 and f[24].flow.restockOrder>=0);near(g.tradeTargetLitres,target);near(g.tradeStock,stock);eq(#g.tradeHistory,history)
    local u=U.new({state=s,uiArchive=D.new(),uiRevision=0,quote=function() return 1000 end,chartRange=function() end});u.tab=2;u.selected='WHEAT';u.flowDetail=true;u.showForecast=false;U.draw(u);U.click(u,.48,.55);assert(u.flowSupply);U.draw(u);U.click(u,.55,.55);assert(u.flowHistory and not u.flowSupply)
    local a=D.new();g.tradeRestockOrder=g.tradeExpectedUse*.5;g.tradeRestockFilled=g.tradeRestockOrder*.2; D.capture(s,a);local found
    for _,n in ipairs(a.news) do if n.name=='WHEAT' and D.topic(n.message)=='restock' then found=n end end
    assert(found and D.article(found).why:find('Netto-Lagerzuwachs',1,true));local xml=createXMLFile('policy','stockNews.xml','livingEconomy');D.write(xml,a);local r=D.read(xml,s);local preserved
    for _,n in ipairs(r.news) do if n.name=='WHEAT' and D.topic(n.message)=='restock' then preserved=n end end
    assert(preserved);near(preserved.facts.tradeTarget,target);near(preserved.facts.tradeRestockOrder,g.tradeRestockOrder)
    print('PASS: dynamic procurement paired audit, 240 months conservation, forecast isolation, supply screen and frozen news facts')
end)()

;(function()
    assert(W.farmAudit())
    local s=world(555);s.ledgerEnabled=true;s.eventsEnabled=false;assert(E.advance(s,5));local g=s.goods.WHEAT
    g.tradeOffer=100000;g.virtualSold=10000;g.lastDesired=20000;g.tradeStock=g.tradeTargetLitres
    local a=D.new();D.capture(s,a);local found
    for _,n in ipairs(a.news) do if n.name=='WHEAT' and D.topic(n.message)=='unaccepted' then found=n end end
    assert(found and D.article(found).why:find('90.000',1,true));local xml=createXMLFile('marketing','marketingNews.xml','livingEconomy');D.write(xml,a);local r=D.read(xml,s);local preserved
    for _,n in ipairs(r.news) do if n.name=='WHEAT' and D.topic(n.message)=='unaccepted' then preserved=n end end
    assert(preserved and preserved.facts.tradeOffer==100000 and preserved.facts.tradeSold==10000)
    print('PASS: producer strategies, delayed capacity, separate losses, unaccepted-offer news snapshot and round-trip')
end)()

assert(W.stageAudit())
eq(D.date(9),'Dez · Jahr 1');eq(D.date(10),'Jan · Jahr 2');eq(D.date(12),'Mär · Jahr 2')
print('PASS: chronological harvest-stage audit and continuous calendar-year labels')

;(function()
    local L=LELiveMarket;assert(L.audit())
    local s=L.fixture(921,4);s.eventsEnabled=true;local l=L.begin(s);L.progress(s,3);E.recordSale(s,'WHEAT',1000,1000);L.progress(s,5);E.recordSale(s,'FLOUR',100,100)
    local before=L.observations(s);local f=W.forecast(s,'WHEAT',1000,24);local z=W.forecast(s,'FLOUR',1000,24);eq(#f,24);near(f[1].flow.player,1000);near(z[1].flow.player,100);assert(f[1].flow.harvest>=before.rows.WHEAT.produced);assert(f[1].flow.bought>=before.rows.WHEAT.bought);near(s.live.rows.WHEAT.stock,before.rows.WHEAT.stock);eq(s.live.slot,5)
    for i=1,24 do assert(f[i].low<=f[i].price and f[i].price<=f[i].high);near(f[i].flow.desired,f[i].flow.bought+f[i].flow.unmet) end
    local sig=L.signature(l);local saved=createXMLFile('live','liveCheckpoint.xml','livingEconomy');L.write(saved,s);local t=L.clone(s);t.live=nil;t.quantityGraph=nil;L.read(saved,t);assert(L.restore(t));eq(L.signature(t.live),sig);eq(t.live.slot,s.live.slot);near(t.live.rows.WHEAT.stock,l.rows.WHEAT.stock);near(t.live.rows.FLOUR.pending,100)
    assert(E.advance(s,5));assert(E.advance(t,5));for n,g in pairs(s.goods) do near(g.tradeStock,t.goods[n].tradeStock);near(g.quantityMade,t.goods[n].quantityMade) end
    print('PASS: live quantities, physical recipe audit, observed-prefix forecast isolation and live checkpoint round-trip')
end)()

;(function()
    local L=LELiveMarket;local s=L.fixture(102,0);s.eventsEnabled=true;s.forecastEnabled=false
    local g=s.goods.WHEAT;g.rumorCode=3;g.rumorDue=2;g.rumorProbability=.55;g.rumorSeverity=.3;g.rumorResult=0
    local a=D.new();L.begin(s);assert(D.captureLive(s,a));local found
    for _,n in ipairs(a.news) do if n.name=='WHEAT' and n.kind=='rumor' then found=n end end
    assert(found and found.facts.liveTiming==1);eq(D.newsStatus(s,found),'pending');assert(D.article(found).why:find(D.date(2),1,true));local count=#a.news;D.captureLive(s,a);eq(#a.news,count)
    assert(E.advance(s,1));L.begin(s);D.captureLive(s,a);assert(E.advance(s,2));L.begin(s);D.captureLive(s,a);assert(D.newsStatus(s,found)=='confirmed' or D.newsStatus(s,found)=='denied');assert(found.track and found.track.result)
    local x=createXMLFile('news','liveNews.xml','livingEconomy');D.write(x,a);local b=D.read(x,s);assert(#b.news==#a.news)
    local u=U.new({state=s,uiArchive=a,uiRevision=0,quote=function() return 1000 end,chartRange=function() end});u.tab=2;u.selected='WHEAT';u.showForecast=false;U.draw(u);U.click(u,.47,.70);eq(s.goods.WHEAT.watch,1);U.click(u,.60,.70);assert(u.planning);U.draw(u);u.planning=false;u.flowDetail=true;u.flowLive=true;U.draw(u);u.tab=5;u.industryName='FLOUR';U.draw(u)
    print('PASS: live publication, rumor resolution once, journal date, saved archive and new watch/plan/live/industry UI (mock)')
end)()

;(function()
    local L=LELiveMarket
    menu.failTab=false;menu.leAgrarMarketFrame=nil;menu.pageFrames={};pg.elements={};pg.pages={};menu.predicates={}
    g_currentMission.missionInfo.savegameDirectory='savegameLive0440';g_currentMission.environment={currentYear=1,currentPeriod=5,currentDayInPeriod=1,currentHour=0,daysPerPeriod=1}
    g_fillTypeManager.fillTypes[7]={name='BREAD',index=7,showOnPriceTable=true,pricePerLiter=3};st.acceptedFillTypes[7]=true
    g_currentMission.productionChainManager={productionPoints={{productions={{inputs={{type=1,amount=2}},outputs={{type=6,amount=1}},cyclesPerMonth=10000},{inputs={{type=6,amount=1}},outputs={{type=7,amount=2}},cyclesPerMonth=10000}}}}}
    st.totalReceived={[1]=0,[6]=0};st.totalPaid={[1]=0,[6]=0};listener:loadMap();listener:update(2000);assert(not listener.failed)
    p.visible=false;assert(not listener.failed and listener.state.liveEnabled);local s=listener.state;assert(s.live.rows.FLOUR and s.live.rows.BREAD);eq(s.live.slot,0)
    local env=g_currentMission.environment;env.currentHour=2;listener:update(2000);eq(s.live.slot,1);near(s.live.rows.WHEAT.produced,0)
    env.currentHour=6;listener:update(2000);eq(s.live.slot,3);assert(s.live.rows.WHEAT.produced>0)
    local q=s.live.rows.WHEAT;local prior=listener.factors.WHEAT;st.totalReceived[1]=1000;st.totalPaid[1]=600;listener:update(2000);near(q.pending,1000);assert(listener.factors.WHEAT<=prior+.000001);listener:update(2000);near(q.pending,1000)
    env.currentHour=8;listener:update(2000);eq(s.live.slot,4);near(q.player,1000);near(q.pending,0);st.totalReceived[1]=1500;st.totalPaid[1]=900;listener:update(2000);near(q.pending,500)
    s.goods.WHEAT.watch=1;local stock=q.stock;local produced=q.produced;local quote=listener.factors.WHEAT;FSCareerMissionInfo.saveToXMLFile(g_currentMission.missionInfo);listener:deleteMap();listener:loadMap();listener:update(2000);assert(not listener.failed);s=listener.state;q=s.live.rows.WHEAT;eq(s.live.slot,4);near(q.stock,stock);near(q.produced,produced);near(q.player,1000);near(q.pending,500);near(listener.factors.WHEAT,quote);eq(s.goods.WHEAT.watch,1)
    env.currentPeriod=6;env.currentHour=0;listener:update(2000);assert(not listener.failed);eq(s.month,5);near(s.goods.WHEAT.tradePlayer,1500);near(s.goods.WHEAT.lastSold,1500);near(s.goods.WHEAT.pendingSales,0);eq(s.live.slot,0);near(s.live.rows.WHEAT.pending,0);eq(s.goods.FLOUR.quantityMonth,5)
    local hist=#s.goods.WHEAT.tradeHistory;listener:update(2000);eq(#s.goods.WHEAT.tradeHistory,hist);FSCareerMissionInfo.saveToXMLFile(g_currentMission.missionInfo);listener:deleteMap();listener:loadMap();listener:update(2000);assert(not listener.failed);s=listener.state;near(s.goods.WHEAT.tradePlayer,1500);assert(s.goods.FLOUR.quantityDetails and s.goods.FLOUR.quantityDetails.WHEAT);eq(#s.goods.WHEAT.tradeHistory,hist)
    commands.leMarketWorld('live','off');commands.leMarket('off');near(st:getEffectiveFillTypePrice(1),.8);listener:deleteMap();p.visible=true
    print('PASS: actual integration mock clock, detected sale, instantaneous quote, duplicate prevention, mid-month save/reload, month close, recipe detail and watchlist persistence')
end)()

;(function()
    local L=LELiveMarket
    local function expanded(profile)
        local s=L.fixture(982,0);s.liveProfile=profile
        for _,n in ipairs({'SILAGE','DRYGRASS_WINDROW','GOATMILK','BUFFALOMILK','SUNFLOWER','SUNFLOWER_OIL','RICE','RICEFLOUR','SUGARBEET','SUGAR','WOOL','FABRIC','CLOTHES'}) do E.ensure(s,n) end
        local function item(n,a) return {name=n,amount=a,value=a,managed=true} end
        local function recipe(raw,out,a,b) return {inputs={item(raw,a)},outputs={item(out,b)},cycles=10000} end
        local r={recipe('WHEAT','FLOUR',2,1),recipe('FLOUR','BREAD',1,2),recipe('SUNFLOWER','SUNFLOWER_OIL',2,1),recipe('RICE','RICEFLOUR',2,1),recipe('SUGARBEET','SUGAR',3,1),recipe('WOOL','FABRIC',2,1),recipe('FABRIC','CLOTHES',2,1)}
        s.industryRecipes=W.buildIndustry(r);s.recipeLinks=W.buildLinks(r);s.quantityGraph=nil;L.configure(s);return s
    end
    local old=expanded(1);local l=L.begin(old);assert(not l.rows.SUNFLOWER and not l.rows.MILK.manufactured)
    L.progress(old,5);E.recordSale(old,'WHEAT',1000,1000);local x=createXMLFile('migration','legacyLive.xml','livingEconomy');L.write(x,old);x.data['livingEconomy#liveProfile']=nil
    local migrated=L.clone(old);migrated.live=nil;migrated.quantityGraph=nil;L.read(x,migrated);eq(migrated.liveProfile,1);assert(L.restore(migrated));eq(migrated.live.slot,5);near(migrated.live.rows.WHEAT.pending,1000)
    assert(E.advance(migrated,1));eq(migrated.liveProfile,L.profile);near(migrated.goods.WHEAT.tradePlayer,1000)
    local expandedMonth=L.begin(migrated);assert(expandedMonth.rows.SUNFLOWER_OIL and expandedMonth.rows.RICEFLOUR and expandedMonth.rows.SUGAR and expandedMonth.rows.CLOTHES);assert(expandedMonth.rows.MILK.manufactured and expandedMonth.rows.GOATMILK.manufactured)
    local s=expanded(2);for _,g in pairs(s.goods) do g.farmStock=0;g.tradeStock=0;g.ledgerActive=1;g.ledgerMonth=-1;g.virtualMonth=-1 end
    local live=L.begin(s);for _,n in ipairs({'MILK','GOATMILK','BUFFALOMILK'}) do assert(live.rows[n].manufactured) end
    -- With no feed deliveries production is impossible, even if the plan is positive.
    for _,n in ipairs({'SILAGE','DRYGRASS_WINDROW'}) do local q=live.rows[n];q.harvest=0;q.oldOffer=0;q.freshOffer=0 end
    L.progress(s,1);L.verify(s);near(live.rows.MILK.produced,0);near(live.rows.GOATMILK.produced,0)
    E.recordSale(s,'SILAGE',100000,1000);E.recordSale(s,'DRYGRASS_WINDROW',100000,1000);L.progress(s,2);L.verify(s);assert(live.rows.MILK.produced>0 and live.rows.GOATMILK.produced>0)
    local milk=0;for _,n in ipairs({'MILK','GOATMILK','BUFFALOMILK'}) do milk=milk+live.rows[n].produced end;near(live.rows.SILAGE.used,milk*.20);near(live.rows.DRYGRASS_WINDROW.used,milk*.10)
    for m=2,61 do local q=L.begin(migrated);L.progress(migrated,12);L.verify(migrated);assert(E.advance(migrated,m));for n,g in pairs(migrated.goods) do if g.ledgerActive==1 then near(g.tradeOpening+g.virtualSold+g.tradePlayer-g.virtualBought-g.tradeExport,g.tradeStock);assert(g.quantityInputUsed<=g.quantityInputWanted+.00001) end end end
    local q=L.begin(migrated);L.progress(migrated,3);E.recordSale(migrated,'SUNFLOWER',1000,1000);local saved=createXMLFile('expanded','expanded.xml','livingEconomy');L.write(saved,migrated);local restored=L.clone(migrated);restored.live=nil;restored.quantityGraph=nil;L.read(saved,restored);assert(L.restore(restored));near(restored.live.rows.SUNFLOWER.pending,1000);near(restored.live.rows.MILK.produced,q.rows.MILK.produced)
    local f=W.forecast(migrated,'MILK',1000,6);assert(#f==6 and f[1].flow);eq(migrated.live.slot,3);near(migrated.live.rows.SUNFLOWER.pending,1000)
    local u=U.new({state=migrated,uiArchive=D.new(),uiRevision=0,quote=function() return 1000 end,chartRange=function() end});u.tab=2;u.selected='SUNFLOWER';u.flowDetail=true;u.flowSupply=true;u.showForecast=false;U.draw(u);u.flowSupply=false;u.flowLive=true;U.draw(u)
    eq(select(2,U.stockStatus(20,100,30)),'red');eq(select(2,U.stockStatus(50,100,30)),'amber');eq(select(2,U.stockStatus(100,100,30)),'green');near(U.currentChange({history={{month=60,price=100}}},61,125),25)
    print('PASS: expanded raw catalog and native chains, livestock feed starvation/recovery and conservation, 60 months, old-profile checkpoint migration, expanded reload, forecast isolation, live storage and price comparison')
end)()

;(function()
    local L,W=LELiveMarket,LEWorldMarket
    local function build(profile)
        local s=L.fixture(593,0);s.liveProfile=profile
        for _,n in ipairs({'SUNFLOWER','SUNFLOWER_OIL','CARROT','POTATO','DRYGRASS_WINDROW','SILAGE'}) do E.ensure(s,n) end
        local function item(n,a) return {name=n,amount=a,value=a,managed=true} end
        s.industryRecipes=W.buildIndustry({{inputs={item('SUNFLOWER',2)},outputs={item('SUNFLOWER_OIL',1)},cycles=10000}});s.quantityGraph=nil;L.configure(s);return s
    end
    local old=build(2);L.progress(old,4);local l=old.live;assert(l.rows.SUNFLOWER.produced>0 and not l.rows.CARROT);E.recordSale(old,'SUNFLOWER',500,100)
    local xml=createXMLFile('v2','v2.xml','livingEconomy');L.write(xml,old);local migrated=L.clone(old);migrated.live=nil;migrated.quantityGraph=nil;L.read(xml,migrated);eq(migrated.liveProfile,2);assert(L.restore(migrated));near(migrated.live.rows.SUNFLOWER.stock,l.rows.SUNFLOWER.stock);near(migrated.live.rows.SUNFLOWER.pending,500)
    assert(E.advance(migrated,1));eq(migrated.liveProfile,L.profile);near(migrated.goods.SUNFLOWER.tradePlayer,500);local expanded=L.begin(migrated);assert(expanded.rows.CARROT and expanded.rows.SUNFLOWER_OIL);near(expanded.rows.SUNFLOWER.harvest,0)
    local s=build(3);local crop=W.cropFor(s,'SUNFLOWER');assert(crop);local annual=0;for _,v in pairs(crop.harvest) do annual=annual+v end;near(annual,1)
    for m=0,23 do local q=L.begin(s);if m%12==6 or m%12==7 then assert(q.rows.SUNFLOWER.harvest>0) else near(q.rows.SUNFLOWER.harvest,0) end;L.progress(s,1);near(q.rows.SUNFLOWER.produced,0);L.progress(s,12);L.verify(s);assert(E.advance(s,m+1)) end
    local sow,harvest,source=L.planning(s,'SUNFLOWER',{SUNFLOWER={2,3}});eq(sow,2);eq(harvest,6);eq(source,'native-planting');eq(select(1,L.planning(s,'SUNFLOWER')),0)
    local f=W.forecast(s,'SUNFLOWER',1000,6);eq(#f,6);assert(f[1].flow);eq(s.month,24)
    print('PASS: profile-2 checkpoint migration, added raw sources, seasonal harvest conservation over 24 months, native planting override and forecast')
end)()

;(function()
    local L,W=LELiveMarket,LEWorldMarket
    local function build(profile,month)
        local s=L.fixture(119,month);s.liveProfile=profile;s.eventsEnabled=false
        for _,n in ipairs({'GRASS_WINDROW','DRYGRASS_WINDROW','SILAGE','EGG','MAIZE','NAPACABBAGE','CHILLI','GARLIC','SPRING_ONION'}) do E.ensure(s,n) end
        s.quantityGraph=nil;L.configure(s);return s
    end
    local old=build(3,3);L.progress(old,5);E.recordSale(old,'SILAGE',1000,100)
    local xml=createXMLFile('v3','v3.xml','livingEconomy');L.write(xml,old);local migrated=L.clone(old);migrated.live=nil;migrated.quantityGraph=nil;L.read(xml,migrated);eq(migrated.liveProfile,3);assert(L.restore(migrated));near(migrated.live.rows.SILAGE.pending,1000);assert(not migrated.live.forage)
    assert(E.advance(migrated,4));eq(migrated.liveProfile,L.profile);near(migrated.goods.SILAGE.tradePlayer,1000)
    local q=L.begin(migrated);assert(q.forage and q.forage.pool>0 and q.rows.EGG.manufactured and q.rows.NAPACABBAGE)
    local total=0;for n,c in pairs(L.forageInputs) do total=total+q.rows[n].harvest*c end;near(total+q.forage.loss,q.forage.pool)
    L.progress(migrated,1);L.verify(migrated);for n in pairs(L.forageInputs) do near(q.rows[n].produced,0) end
    L.progress(migrated,6);L.verify(migrated);local saved=createXMLFile('v4','v4.xml','livingEconomy');L.write(saved,migrated);local restored=L.clone(migrated);restored.live=nil;restored.quantityGraph=nil;L.read(saved,restored);assert(L.restore(restored));near(restored.live.forage.pool,q.forage.pool);near(restored.live.rows.EGG.produced,q.rows.EGG.produced)
    local a,b=build(4,4),build(4,4);b.eventsEnabled=true;assert(W.startEvent(b,'GRASS_WINDROW',b.goods.GRASS_WINDROW,4,2,.3,4));local x,y=L.begin(a),L.begin(b);near(y.forage.pool/x.forage.pool,.7)
    local c,d=build(4,4),build(4,4);c.goods.SILAGE.ledgerActive=1;d.goods.SILAGE.ledgerActive=1;c.goods.SILAGE.tradeStock=0;d.goods.SILAGE.tradeStock=1e6;local cx,dx=L.begin(c),L.begin(d);near(cx.forage.pool,dx.forage.pool);assert(cx.forage.alloc.SILAGE>dx.forage.alloc.SILAGE)
    local winter=build(4,10);local w=L.begin(winter);near(w.forage.pool,0);L.progress(winter,12);L.verify(winter);for n in pairs(L.forageInputs) do near(w.rows[n].produced,0) end
    for m=5,28 do L.progress(migrated,12);L.verify(migrated);assert(E.advance(migrated,m));L.begin(migrated) end
    local f=W.forecast(restored,'SILAGE',1000,6);assert(#f==6 and f[6].low<=f[6].price and f[6].high>=f[6].price);eq(restored.live.slot,6)
    print('PASS: shared forage-equivalent harvest, scarcity allocation, crop shock, winter, egg chain, 24 months and profile-3/4 checkpoint replay')
end)()

;(function()
    local L,W=LELiveMarket,LEWorldMarket
    local function state(profile)
        local s=L.fixture(732,4);s.liveProfile=profile;s.eventsEnabled=false
        local function item(n,a) return {name=n,amount=a,value=a,managed=true} end
        s.industryRecipes=W.buildIndustry({{inputs={item('WHEAT',2)},outputs={item('FLOUR',1)},cycles=10000},{inputs={item('BARLEY',2)},outputs={item('FLOUR',1)},cycles=10000}});s.quantityGraph=nil
        s.goods.WHEAT.factor=1.5;s.goods.BARLEY.factor=.6;L.configure(s);return s
    end
    local a,b=state(3),state(4);local x,y=L.begin(a),L.begin(b);local function route(l,n) for _,r in ipairs(l.routes) do if r.out=='FLOUR' and r.inputs[n] then return r end end end
    assert(route(y,'BARLEY').planned>route(x,'BARLEY').planned);assert(route(y,'WHEAT').planned<route(x,'WHEAT').planned);near(x.rows.FLOUR.outputPlan,y.rows.FLOUR.outputPlan);L.progress(b,12);L.verify(b)
    print('PASS: alternative recipes shift limited output plan toward cheaper available input without changing total plan')
end)()

assert(LELiveMarket.forageAudit());print("PASS: forage audit callable by game batch test")
