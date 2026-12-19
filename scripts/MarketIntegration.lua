-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2026 Living Economy contributors
local Locale=LEMarketLocale or {t=function(value) return value end,isGerman=function() return not g_languageShort or g_languageShort=="de" end,buyer=function(value) return value end}
local T=Locale.t
-- Market Core alpha. Native transactions remain authoritative.
local E=LEMarketEngine
local W=LEWorldMarket
local L=LELiveMarket
local C=LEMarketContracts
local D,U=LEMarketUIData,LEAgrarMarketUI
local M={}
local VERSION='0.5.8.3'
local unpackValues=table.unpack or unpack
local function pack(...) return {n=select('#',...),...} end
LEMarketDiagnostics={lines={},dropped=0}
local diag=LEMarketDiagnostics
local function log(tag,...)
    local a={'[LEMarket] '..tag}; for i=1,select('#',...) do a[#a+1]=tostring(select(i,...)) end
    local line=table.concat(a,' | '); print(line)
    local entry={month=M.state and M.state.month or -1,text=line}
    diag.lines[#diag.lines+1]=entry
    if #diag.lines>30000 then local keep={}; for i=1001,#diag.lines do keep[#keep+1]=diag.lines[i] end; diag.lines=keep; diag.dropped=diag.dropped+1000 end
end
diag.log=log
function M:marketCoverage()
    local s=self.state;if not s then return end
    local covered,total=0,0
    for _,n in ipairs(L.keys(s.activeNames or s.goods)) do
        local q=s.live and s.live.rows[n];total=total+1;if q then covered=covered+1 end
        log('MARKET_COVERAGE',n,'mode='..L.mode(s,n),'monthlyReference='..(q and tostring(q.ref) or '-'),'stock='..(q and tostring(q.stock) or '-'),'target='..(q and tostring(q.plan.target) or '-'))
    end
    log('MARKET_COVERAGE_TOTAL','quantities='..covered,'discovered='..total,'profile='..tostring(s.liveProfile))
end
function M:exportDiagnostics()
    self:marketCoverage()
    -- Use GIANTS XML API (same mechanism as saved market state). No dependence
    -- on Lua io/os or permission to read the live game log.
    if type(getUserProfileAppPath)~='function' then return false,T('Profilpfad nicht verfügbar') end
    local ok,root=pcall(getUserProfileAppPath); if not ok or type(root)~='string' or root=='' then return false,T('Profilpfad nicht verfügbar') end
    if root:sub(-1)~='/' and root:sub(-1)~='\\' then root=root..'/' end
    local filename=root..'LivingEconomy_Testbericht.xml'; local xml
    local ok,err=pcall(function()
        xml=createXMLFile('LEDiagnostics',filename,'livingEconomyReport'); if not xml or xml==0 then error('createXMLFile failed') end
        setXMLString(xml,'livingEconomyReport#version',VERSION); setXMLInt(xml,'livingEconomyReport#month',self.state and self.state.month or -1); setXMLInt(xml,'livingEconomyReport#entries',#diag.lines); setXMLInt(xml,'livingEconomyReport#dropped',diag.dropped)
        for i,v in ipairs(diag.lines) do local k=('livingEconomyReport.entry(%d)'):format(i-1); setXMLInt(xml,k..'#month',v.month); setXMLString(xml,k..'#text',v.text) end
        if saveXMLFile(xml)==false then error('saveXMLFile failed') end
    end)
    if xml and xml~=0 then pcall(delete,xml) end
    if not ok then log('EXPORT_FAIL',err); return false,T('XML-Export fehlgeschlagen – siehe Log') end
    log('EXPORT_OK',filename); return true,filename
end
local function month()
    local e=g_currentMission and g_currentMission.environment
    if not e or not E.valid(e.currentYear) or not E.valid(e.currentPeriod) or e.currentPeriod<1 or e.currentPeriod>12 then return nil end
    return (e.currentYear-1)*12+e.currentPeriod-1
end
local function hourSlot()
    local e=g_currentMission and g_currentMission.environment
    if not e then return 0 end
    local days=math.max(1,tonumber(e.daysPerPeriod) or 1)
    local day=math.max(0,(tonumber(e.currentDayInPeriod) or 1)-1)
    local hour=math.max(0,math.min(23,tonumber(e.currentHour) or 0))
    return math.min(719,math.floor((day+hour/24)/days*720))
end
local function orderedGoods(state)
    local names={}; for n in pairs(state.goods) do names[#names+1]=n end; table.sort(names); return names
end
local function seedFor(filename)
    local salt=''
    if os and type(os.time)=='function' then salt=tostring(os.time()) end
    if type(getDate)=='function' then local ok,v=pcall(getDate,'%Y%m%d%H%M%S'); if ok then salt=salt..tostring(v) end end
    if type(getTimeSec)=='function' then local ok,v=pcall(getTimeSec); if ok then salt=salt..tostring(v) end end
    return E.hash(filename..':'..salt)
end
local stations
local excluded={DIESEL=true,DEF=true,ELECTRICCHARGE=true,METHANE=true,SEEDS=true,FERTILIZER=true,LIQUIDFERTILIZER=true,HERBICIDE=true,LIME=true,WATER=true,ROAD_SALT=true,ROADSALT=true,FORAGE=true,MINERAL_FEED=true,MINERALFEED=true}
function M:discover()
    local ids={}; local available={}; local activeNames={}
    for _,st in ipairs(stations()) do
        for id,accepted in pairs(st.acceptedFillTypes or {}) do
            if accepted and type(id)=='number' and type(st.getEffectiveFillTypePrice)=='function' then
                local d=g_fillTypeManager.fillTypes[id]
                if d and type(d.name)=='string' and not excluded[d.name] and d.showOnPriceTable==true and E.valid(d.pricePerLiter) and d.pricePerLiter>0 then
                    if not available[id] then
                        local ok,v=pcall(st.getEffectiveFillTypePrice,st,id)
                        if (ok and E.valid(v) and v>0) or self.ids[id]==d.name then available[id]=true end
                    end
                end
            end
        end
    end
    local count=0
    for id in pairs(available) do
        local name=g_fillTypeManager.fillTypes[id].name; ids[id]=name; activeNames[name]=true; E.ensure(self.state,name); count=count+1
    end
    self.ids=ids; self.activeNames=activeNames; self.state.activeNames=activeNames
    if self.catalogCount~=count then log('CATALOG',count); self.catalogCount=count end
end
local function page()
    local m=g_inGameMenu or (g_currentMission and g_currentMission.inGameMenu)
    if not m then return nil end
    if m.pageStatistics and m.pageStatistics.fluctuationPoints then return m.pageStatistics end
    for _,p in pairs(m.pageFrames or {}) do if p.id=='pageStatistics' then return p end end
end
stations=function()
    local s=g_currentMission and g_currentMission.storageSystem
    local out,seen={},{}
    local list=s and (s.getUnloadingStations and s:getUnloadingStations() or s.unloadingStations) or {}
    for k,v in pairs(list or {}) do
        local st=type(v)=='table' and v or type(k)=='table' and k
        if st and st.isSellingPoint and not seen[st] then out[#out+1]=st; seen[st]=true end
    end
    return out
end
-- Third-party mods are not proof of a conflict. Record the active set once
-- per map; keep the required-hook checks and native payment validation.
local compatibilityRisk={FS25_BetterContracts=true,FS25_AdditionalContracts=true,FS25_MilkContract=true,FS25_AdvancedSilageTypes=true,FS25_AutomaticMilkDistribution=true,FS25_UniversalAutoload=true,FS25_CourseplayPlayerUnload=true,FS25_zAutoloadPallets=true}
local function allowed()
    local mission=g_currentMission
    if mission and (mission.isServer==false or mission.isMultiplayer==true or
        (type(mission.missionDynamicInfo)=='table' and mission.missionDynamicInfo.isMultiplayer==true)) then
        return false,'multiplayer not supported'
    end
    if type(g_modIsLoaded)~='table' then return false,'mod list unavailable' end
    if g_modIsLoaded.FS25_LivingEconomy_DevProbe==true or g_modIsLoaded.FS25_LivingEconomy_DevProbe_v0_0_4_0==true then return false,'disable Living Economy DevProbe' end
    local mods={}
    for name,v in pairs(g_modIsLoaded) do
        if v==true and type(name)=='string' and name~='FS25_LivingEconomy' and name~='FS25_precisionFarming' and not name:match('^pdlc_') then mods[#mods+1]=name end
    end
    table.sort(mods)
    local signature=table.concat(mods,',')
    if M.compatibilitySignature~=signature then
        M.compatibilitySignature=signature
        log('COMPATIBILITY_MODE',#mods>0 and 'experimental-third-party' or 'base',#mods)
        for _,name in ipairs(mods) do log('COMPATIBILITY_MOD',name,compatibilityRisk[name] and 'transaction/mission/commodity interaction unverified' or 'unverified') end
    end
    return true
end
local function path(info) return info and type(info.savegameDirectory)=='string' and info.savegameDirectory~='' and info.savegameDirectory..'/livingEconomy.xml' or nil end
local function restore(h) if h and h.obj[h.key]==h.wrapper then h.obj[h.key]=h.previous end end
function M:readState()
    local filename=path(g_currentMission.missionInfo)
    if not filename then error('savegame directory unavailable') end
    if not fileExists(filename) then return E.new(month(),seedFor(filename),false),true end
    local xml=loadXMLFile('LEMarketLoad',filename)
    if not xml or xml==0 then error('state XML unreadable') end
    local ok,s=pcall(function()
        local t=getXMLInt(xml,'livingEconomy#month')
        local schema=getXMLInt(xml,'livingEconomy#schema'); if (schema~=1 and schema~=2 and schema~=3 and schema~=4 and schema~=5 and schema~=6 and schema~=7) or not E.valid(t) or t<0 or t>month() then error('invalid state header') end
        local state=E.new(t,seedFor(filename),false); state.enabled=getXMLBool(xml,'livingEconomy#enabled')==true
        if schema>=2 then
            local seed=getXMLInt(xml,'livingEconomy#worldSeed'); local season=getXMLFloat(xml,'livingEconomy#seasonStrength')
            if not E.valid(seed) or seed<1 or seed>=2147483647 or not E.valid(season) or season<0 or season>1 then error('invalid settings') end
            state.worldSeed=seed; state.seasonStrength=season
            if schema>=3 then state.balanceEnabled=getXMLBool(xml,'livingEconomy#balanceEnabled')==true end
            if schema>=4 then state.salesImpactEnabled=getXMLBool(xml,'livingEconomy#salesImpactEnabled')==true end
            if schema>=5 then state.virtualEnabled=getXMLBool(xml,'livingEconomy#virtualEnabled')==true end
            if schema>=6 then
                local mode=getXMLString(xml,'livingEconomy#regionMode'); local scale=getXMLFloat(xml,'livingEconomy#regionScale')
                if (mode~='fixed' and mode~='auto') or not E.valid(scale) or scale<0.25 or scale>16 then error('invalid region settings') end
                state.regionMode=mode; state.regionScale=scale; state.linksEnabled=getXMLBool(xml,'livingEconomy#linksEnabled')==true
            end
        end
        if schema>=7 then
            for _,key in ipairs({'worldEnabled','eventsEnabled','chainsEnabled','forecastEnabled'}) do state[key]=getXMLBool(xml,'livingEconomy#'..key)==true end
            state.fieldArea=getXMLFloat(xml,'livingEconomy#fieldArea'); state.fertility=getXMLFloat(xml,'livingEconomy#fertility'); state.plantYear=getXMLInt(xml,'livingEconomy#plantYear')
            if not E.valid(state.fieldArea) or state.fieldArea<0 or state.fieldArea>100000 or not E.valid(state.fertility) or state.fertility<.5 or state.fertility>1.5 or not E.valid(state.plantYear) or state.plantYear< -1 or state.plantYear%1~=0 or state.plantYear>math.floor(t/12) then error('invalid world settings') end
            state.ledgerEnabled=hasXMLProperty(xml,'livingEconomy#ledgerEnabled') and getXMLBool(xml,'livingEconomy#ledgerEnabled')==true or false
            state.industryEnabled=hasXMLProperty(xml,'livingEconomy#industryEnabled') and getXMLBool(xml,'livingEconomy#industryEnabled')==true or false
            state.yieldCalibration=hasXMLProperty(xml,'livingEconomy#yieldCalibration') and getXMLInt(xml,'livingEconomy#yieldCalibration') or 0
            state.strawReference=hasXMLProperty(xml,'livingEconomy#strawReference') and getXMLFloat(xml,'livingEconomy#strawReference') or nil
            if state.strawReference~=nil and (not E.valid(state.strawReference) or state.strawReference<1000 or state.strawReference>1e12) then error('invalid straw reference') end
            state.cropYields={}
            for name in pairs(W.crops) do
                local key='livingEconomy#yield'..name; local v=hasXMLProperty(xml,key) and getXMLFloat(xml,key) or nil
                if v~=nil then if not E.valid(v) or v<100 or v>100000 then error('invalid crop yield') end; state.cropYields[name]=v end
            end
        end
        local count=schema==1 and #E.names or getXMLInt(xml,'livingEconomy#count')
        if not E.valid(count) or count<0 or count>4096 or count%1~=0 then error('invalid good count') end
        for i=1,count do
            local k=string.format('livingEconomy.good(%d)',i-1)
            local name=getXMLString(xml,k..'#name')
            if type(name)~='string' or name=='' or state.goods[name] or (schema==1 and name~=E.names[i]) then error('invalid name') end
            local g=E.ensure(state,name)
            local f,seed=getXMLFloat(xml,k..'#factor'),getXMLInt(xml,k..'#seed')
            if getXMLString(xml,k..'#name')~=name or not E.valid(f) or f<0.25 or f>2 or not E.valid(seed) or seed<1 or seed>=2147483647 then error('invalid good '..name) end
            g.factor=f; g.seed=seed
            if schema>=3 then
                local function index(key,lo,hi)
                    local v=getXMLFloat(xml,k..'#'..key)
                    if not E.valid(v) or v<lo-0.00001 or v>hi+0.00001 then error('invalid '..key..' '..name) end
                    return math.max(lo,math.min(hi,v))
                end
                assert(E.setBalance(g,index('supply',0.6,1.5),index('demand',0.6,1.5),index('stock',0.4,1.6)))
            end
            if schema>=4 then
                for _,key in ipairs({'sold','paid','pendingSales','lastSold','lastPaid','lastSalesStock'}) do
                    local v=getXMLFloat(xml,k..'#'..key)
                    if not E.valid(v) or v<0 or v>1e15 or (key=='lastSalesStock' and v>0.20001) then error('invalid sales '..name..' '..key) end
                    g[key]=v
                end
                if g.pendingSales>g.sold+0.01 then error('invalid pending sales '..name) end
            end
            if schema>=5 then
                local vm=getXMLInt(xml,k..'#virtualMonth')
                if not E.valid(vm) or vm%1~=0 or vm< -1 or vm>=t then error('invalid virtual month '..name) end
                g.virtualMonth=vm
                for _,key in ipairs({'virtualSold','virtualBought','virtualUnmet','virtualStockDelta'}) do
                    local v=getXMLFloat(xml,k..'#'..key)
                    if not E.valid(v) or (key=='virtualStockDelta' and math.abs(v)>1.20001) or (key~='virtualStockDelta' and (v<0 or v>1e15)) then error('invalid virtual flow '..name..' '..key) end
                    g[key]=v
                end
            end
            if schema>=6 then
                local ref=getXMLFloat(xml,k..'#virtualReferenceUsed'); local sub=getXMLFloat(xml,k..'#lastSubstitution')
                if not E.valid(ref) or ref<0 or ref>1e9 or not E.valid(sub) or math.abs(sub)>0.06001 then error('invalid region record '..name) end
                g.virtualReferenceUsed=ref; g.lastSubstitution=sub
            elseif g.virtualMonth>=0 then g.virtualReferenceUsed=E.virtualReference[name] or 0 end
            if schema>=7 then
                for key in pairs(W.fields) do
                    local v=W.integerFields[key] and getXMLInt(xml,k..'#'..key) or getXMLFloat(xml,k..'#'..key)
                    if not E.valid(v) or v< -1 or v>1e15 then error('invalid world data '..name..' '..key) end
                    if W.integerFields[key] and v%1~=0 then error('invalid world integer') end
                    g[key]=v
                end
                for key,default in pairs(W.ledgerFields) do
                    if hasXMLProperty(xml,k..'#'..key) then
                        local v=getXMLFloat(xml,k..'#'..key)
                        if not E.valid(v) or v<((key=='tradeStock' or key=='ledgerMonth') and -1 or 0) or v>1e15 then error('invalid ledger field '..name..' '..key) end
                        g[key]=v
                    end
                end
                if g.farmProductionFactor<.77999 or g.farmProductionFactor>1.30001 or g.farmUseTrend<.59999 or g.farmUseTrend>1.60001 then error('invalid producer policy '..name) end
                if g.ledgerActive~=0 and g.ledgerActive~=1 or g.ledgerMonth%1~=0 or g.ledgerMonth>=t or g.tradePressure<.71999 or g.tradePressure>1.35001 or (g.ledgerActive==1 and (g.tradeStock<0 or g.ledgerMonth~=g.virtualMonth)) then error('invalid ledger bounds '..name) end
                for key,default in pairs(W.industryFields) do
                    if hasXMLProperty(xml,k..'#'..key) then local v=getXMLFloat(xml,k..'#'..key); if E.valid(v) and v>=-1 and v<=1e9 then g[key]=v end end
                end
                for key,default in pairs(W.rumorFields) do
                    if hasXMLProperty(xml,k..'#'..key) then local v=W.integerFields[key] and getXMLInt(xml,k..'#'..key) or getXMLFloat(xml,k..'#'..key); if not E.valid(v) then error('invalid rumor field') end; g[key]=v end
                end
                if g.rumorCode<0 or g.rumorCode>4 or g.rumorResult<0 or g.rumorResult>2 or g.rumorProbability<0 or g.rumorProbability>1 or g.rumorSeverity<0 or g.rumorSeverity>.36 or g.rumorDue< -1 or g.rumorResolved< -1 or g.event2Code<0 or g.event2Code>4 or g.event2Severity<0 or g.event2Severity>.36 or g.event2Until< -1 or g.eventStart< -1 or g.event2Start< -1 or g.eventStart>=t or g.event2Start>=t then error('invalid rumor bounds') end
                if g.eventCode<0 or g.eventCode>4 or g.eventSeverity<0 or g.eventSeverity>.36 or g.chainCost<.7499 or g.chainCost>1.3001 or g.lastYield<.4499 or g.lastYield>1.5501 or g.worldMonth>=t or g.lastHarvest<0 or g.lastLoss<0 or g.lastOpeningFarm<0 or g.lastDesired<0 or g.worldSupplyBase<.5999 or g.worldSupplyBase>1.5001 or g.worldDemandBase<.5999 or g.worldDemandBase>1.5001 or g.areaFactor<.7799 or g.areaFactor>1.2201 then error('invalid world bounds '..name) end
            end
            if schema>=7 then
                for j=0,35 do
                    local x=string.format('%s.trade(%d)',k,j)
                    if not hasXMLProperty(xml,x..'#month') then break end
                    local tm=getXMLInt(xml,x..'#month'); local a=g.tradeHistory or {}; g.tradeHistory=a
                    if not E.valid(tm) or tm%1~=0 or tm<0 or tm>=t or (#a>0 and tm<=a[#a].month) then error('invalid trade history month '..name) end
                    local row={month=tm}
                    for _,key in ipairs(W.ledgerHistoryFields) do local v=getXMLFloat(xml,x..'#'..key); if not E.valid(v) or v<0 or v>1e15 then error('invalid trade history '..name..' '..key) end; row[key]=v end
                    for _,key in ipairs(W.policyHistoryFields) do if hasXMLProperty(xml,x..'#'..key) then local v=getXMLFloat(xml,x..'#'..key); if not E.valid(v) or v<0 or v>1e15 then error('invalid policy history '..name) end; row[key]=v end end
                    if row.ref<=0 or row.pressure<.71999 or row.pressure>1.35001 then error('invalid trade history bounds '..name) end
                    a[#a+1]=row
                end
            end
            for j=0,35 do
                local h=string.format('%s.sample(%d)',k,j)
                if not hasXMLProperty(xml,h..'#month') then break end
                local hm,hp=getXMLInt(xml,h..'#month'),getXMLFloat(xml,h..'#price')
                if not E.valid(hm) or hm<0 or hm>t or not E.valid(hp) or hp<=0 or (g.history[#g.history] and hm<=g.history[#g.history].month) then error('invalid history '..name) end
                E.record(g,hm,hp)
            end
        end
        if D then self.uiArchive=D.read(xml,state) end
        L.read(xml,state); C.read(xml,state); LEFarmEconomy.read(xml,state)
        return state
    end)
    delete(xml); if not ok then error(s) end
    log('STATE_LOADED',filename,s.month,s.enabled); return s,false
end
function M:writeState(info)
    if not self.state or self.failed then return end
    self:advanceClock(); self:watchSales()
    local now=month(); if not now or not E.advance(self.state,now) then error('invalid save month') end
    self:refreshFactors(); if self.state.enabled then self:sample() end
    local filename=path(info); if not filename then log('SAVE_SKIPPED','no directory'); return end
    local xml=createXMLFile('LEMarketSave',filename,'livingEconomy')
    if not xml or xml==0 then error('createXMLFile failed') end
    local ok,err=pcall(function()
        local s=self.state; setXMLInt(xml,'livingEconomy#schema',7); setXMLString(xml,'livingEconomy#regionMode',s.regionMode); setXMLFloat(xml,'livingEconomy#regionScale',s.regionScale); setXMLBool(xml,'livingEconomy#linksEnabled',s.linksEnabled); setXMLBool(xml,'livingEconomy#virtualEnabled',s.virtualEnabled); setXMLBool(xml,'livingEconomy#salesImpactEnabled',s.salesImpactEnabled); setXMLBool(xml,'livingEconomy#balanceEnabled',s.balanceEnabled); setXMLInt(xml,'livingEconomy#worldSeed',s.worldSeed); setXMLFloat(xml,'livingEconomy#seasonStrength',s.seasonStrength); setXMLInt(xml,'livingEconomy#count',#orderedGoods(s)); setXMLInt(xml,'livingEconomy#month',s.month); setXMLBool(xml,'livingEconomy#enabled',s.enabled)
        for _,key in ipairs({'worldEnabled','eventsEnabled','chainsEnabled','forecastEnabled'}) do setXMLBool(xml,'livingEconomy#'..key,s[key]) end
        setXMLFloat(xml,'livingEconomy#fieldArea',s.fieldArea); setXMLFloat(xml,'livingEconomy#fertility',s.fertility); setXMLInt(xml,'livingEconomy#plantYear',s.plantYear)
        setXMLBool(xml,'livingEconomy#ledgerEnabled',s.ledgerEnabled==true)
        setXMLBool(xml,'livingEconomy#industryEnabled',s.industryEnabled==true); setXMLInt(xml,'livingEconomy#yieldCalibration',s.yieldCalibration or 0)
        if s.strawReference then setXMLFloat(xml,'livingEconomy#strawReference',s.strawReference) end
        for name,value in pairs(s.cropYields or {}) do setXMLFloat(xml,'livingEconomy#yield'..name,value) end
        for i,name in ipairs(orderedGoods(s)) do
            local k=string.format('livingEconomy.good(%d)',i-1); local g=s.goods[name]
            setXMLString(xml,k..'#name',name); setXMLFloat(xml,k..'#factor',g.factor); setXMLInt(xml,k..'#seed',g.seed); setXMLFloat(xml,k..'#supply',g.supply); setXMLFloat(xml,k..'#demand',g.demand); setXMLFloat(xml,k..'#stock',g.stock)
            for _,key in ipairs({'sold','paid','pendingSales','lastSold','lastPaid','lastSalesStock'}) do setXMLFloat(xml,k..'#'..key,g[key]) end
            setXMLInt(xml,k..'#virtualMonth',g.virtualMonth); setXMLFloat(xml,k..'#virtualReferenceUsed',g.virtualReferenceUsed); setXMLFloat(xml,k..'#lastSubstitution',g.lastSubstitution)
            for _,key in ipairs({'virtualSold','virtualBought','virtualUnmet','virtualStockDelta'}) do setXMLFloat(xml,k..'#'..key,g[key]) end
            for key in pairs(W.fields) do if W.integerFields[key] then setXMLInt(xml,k..'#'..key,g[key]) else setXMLFloat(xml,k..'#'..key,g[key]) end end
            for key in pairs(W.ledgerFields) do setXMLFloat(xml,k..'#'..key,g[key]) end
            for key in pairs(W.industryFields) do setXMLFloat(xml,k..'#'..key,g[key]) end
            for key in pairs(W.rumorFields) do if W.integerFields[key] then setXMLInt(xml,k..'#'..key,g[key]) else setXMLFloat(xml,k..'#'..key,g[key]) end end
            for j,row in ipairs(g.tradeHistory or {}) do local x=string.format('%s.trade(%d)',k,j-1); setXMLInt(xml,x..'#month',row.month); for _,key in ipairs(W.ledgerHistoryFields) do setXMLFloat(xml,x..'#'..key,row[key]) end; for _,key in ipairs(W.policyHistoryFields) do if E.valid(row[key]) then setXMLFloat(xml,x..'#'..key,row[key]) end end end
            for j,h in ipairs(g.history) do local x=string.format('%s.sample(%d)',k,j-1); setXMLInt(xml,x..'#month',h.month); setXMLFloat(xml,x..'#price',h.price) end
        end
        L.write(xml,s); C.write(xml,s); LEFarmEconomy.write(xml,s)
        if D and self.uiArchive then D.capture(s,self.uiArchive); D.track(s,self.uiArchive); D.write(xml,self.uiArchive) end
        if saveXMLFile(xml)==false then error('saveXMLFile failed') end
    end)
    delete(xml); if not ok then error(err) end; log('STATE_SAVED',filename,self.state.month,self.state.enabled)
end
function M:installSave()
    local o=FSCareerMissionInfo; local k='saveToXMLFile'
    if type(o)~='table' or type(o[k])~='function' then return false end
    local prev=rawget(o,k); local original=o[k]
    local w=function(info,...)
        local r=pack(original(info,...))
        if M.active and M.state and r[1]~=false then local ok,err=pcall(M.writeState,M,info); if not ok then log('SAVE_ERROR',err) end end
        return unpackValues(r,1,r.n)
    end
    self.saveHook={obj=o,key=k,previous=prev,wrapper=w}; o[k]=w; return true
end
function M:syncStations()
    local count=0
    for _,st in ipairs(stations()) do
        local k='getEffectiveFillTypePrice'
        if not self.stationHooks[st] and type(st[k])=='function' then
            local original=st[k]; local prev=rawget(st,k)
            local w=function(obj,id,...)
                local name=M.ids[id]
                if not (M.active and M.state and M.state.enabled and not M.nativeHistoryDepth and name and obj.acceptedFillTypes and obj.acceptedFillTypes[id]) then return original(obj,id,...) end
                local before=M.seasonScope; M.seasonScope=name
                local r=pack(pcall(original,obj,id,...)); M.seasonScope=before
                if not r[1] then error(r[2],0) end
                if E.valid(r[2]) then r[2]=r[2]*(M.factors[name] or M.state.goods[name].factor) end
                return unpackValues(r,2,r.n)
            end
            self.stationHooks[st]={obj=st,key=k,previous=prev,wrapper=w,original=original}; st[k]=w
        end
        if self.stationHooks[st] then count=count+1 end
    end
    return count
end
-- Observe the same monotonic counters as the successful DevProbe. No sale hooks,
-- no money mutations, no extra immediate local saturation. Baseline on load.
function M:watchSales()
    if not self.state then return end
    local current={};local changed=false
    for _,st in ipairs(stations()) do
        local now={}; current[st]=now; local prev=self.salesCounters[st] or {}
        local received=type(st.totalReceived)=='table' and st.totalReceived or {}
        local paid=type(st.totalPaid)=='table' and st.totalPaid or {}
        for id,accepted in pairs(st.acceptedFillTypes or {}) do
            local name=self.ids[id]; local r,p=received[id],paid[id]
            if accepted and name and E.valid(r) and E.valid(p) and r>=0 and p>=0 then
                now[id]={r=r,p=p}; local old=prev[id]
                if old and self.state.enabled then
                    local dr,dp=r-old.r,p-old.p
                    -- Verified direct quantities were already booked by the
                    -- native contract wrapper. Remove precisely that part of
                    -- the observed native counters; the remainder is trade.
                    local ex=self.contractDirectExcluded and self.contractDirectExcluded[st] and self.contractDirectExcluded[st][id]
                    if ex and dr>=0 and dp>=0 then
                        if dr+1e-5<ex.litres or dp+.02<ex.paid then
                            log('DIRECT_COUNTER_MISMATCH',name,dr,dp,ex.litres,ex.paid);dr=0;dp=0
                        else dr=math.max(0,dr-ex.litres);dp=math.max(0,dp-ex.paid) end
                    end
                    if dr<0 or dp<0 then log('SALE_COUNTER_RESET',name,tostring(st.id),dr,dp)
                    elseif dr>0 and dp>0 then
                        if E.recordSale(self.state,name,dr,dp) then changed=true;log('SALE',name,tostring(st.getName and st:getName() or st.id),string.format('litres=%.3f',dr),string.format('paid=%.3f',dp),string.format('monthTotal=%.3f',self.state.goods[name].sold),self.state.month,'slot='..tostring(self.state.live and self.state.live.slot+1 or 'monthly'),'hour='..hourSlot()) end
                    elseif dr>0 or dp>0 then log('SALE_UNMATCHED',name,tostring(st.id),dr,dp) end
                end
            end
        end
    end
    self.salesCounters=current;self.contractDirectExcluded={}
    if changed and self.state.live then self.contractOfferCache=nil;self:refreshFactors() end
end
function M:sales(name)
    if not self.state or self.failed then return T('LEMarket: nicht verfügbar') end
    self:advanceClock();self:watchSales()
    if name=='on' or name=='off' then
        if self.state.live then return T('LEMarket: Live-Abrechnung zuerst deaktivieren') end
        self.state.salesImpactEnabled=name=='on'
        if name=='off' then for _,g in pairs(self.state.goods) do g.pendingSales=0 end end
        log('SALES_MODULE',self.state.salesImpactEnabled); return T('LEMarket: Regionale Verkaufswirkung: ')..(name=='on' and T('An') or T('Aus'))
    end
    name=string.upper(tostring(name or 'WHEAT')); local g=self.state.goods[name]
    if not g or not self.activeNames[name] then return T('LEMarket: unbekannte Ware') end
    log('SALES',name,string.format('litres=%.3f',g.sold),string.format('paid=%.3f',g.paid),string.format('pending=%.3f',g.pendingSales),string.format('lastLitres=%.3f',g.lastSold),string.format('lastPaid=%.3f',g.lastPaid),string.format('lastStockAdd=%.6f',g.lastSalesStock),'reference='..tostring(E.reference(self.state,name,'sales') or 'none'),self.state.salesImpactEnabled)
    return T('LEMarket: Verkäufe im Log')
end
function M:refreshFactors()
    self.contractPriceRevision=(self.contractPriceRevision or 0)+1
    self.uiRevision=(self.uiRevision or 0)+1
    W.syncLedger(self.state)
    self.factors={}; local h=hourSlot()
    for name,g in pairs(self.state.goods) do
        local q=self.state.live and self.state.live.rows[name]
        if q then
            local x={seed=g.seed,factor=g.factor,ledgerActive=1,tradePressure=L.pressure(q),chainCost=q.manufactured and 1 or g.chainCost}
            self.factors[name]=E.effective(x,self.state.month,h,true,self.state.chainsEnabled)
        else self.factors[name]=E.effective(g,self.state.month,h,self.state.balanceEnabled,self.state.chainsEnabled) end
    end
    self.hour=h
end
function M:installSeason()
    local o=g_currentMission and g_currentMission.economyManager; local k='getFillTypeSeasonalFactor'
    if not o or type(o[k])~='function' then log('SEASON_UNAVAILABLE'); return false end
    local original=o[k]; local prev=rawget(o,k)
    local w=function(obj,desc,...)
        local r=pack(original(obj,desc,...))
        local name=type(desc)=='table' and desc.name or M.ids[desc]
        if M.active and M.state and M.state.enabled and not M.nativeHistoryDepth and M.seasonScope and M.seasonScope==name and E.valid(r[1]) then
            local native=r[1]; r[1]=E.season(native,M.state.seasonStrength)
            if not M.seasonSeen[name] then M.seasonSeen[name]=true; log('SEASON_APPLIED',name,native,r[1]) end
        end
        return unpackValues(r,1,r.n)
    end
    self.seasonHook={obj=o,key=k,previous=prev,wrapper=w}; o[k]=w; return true
end
function M:sample()
    local totals,counts={},{}
    for _,st in ipairs(stations()) do
        for id,accepted in pairs(st.acceptedFillTypes or {}) do
            local name=self.ids[id]
            if name and accepted and not st.hideFromPricesMenu and type(st.getEffectiveFillTypePrice)=='function' then
                local ok,v=pcall(st.getEffectiveFillTypePrice,st,id)
                if ok and E.valid(v) and v>0 then totals[name]=(totals[name] or 0)+v*1000; counts[name]=(counts[name] or 0)+1 end
            end
        end
    end
    for name,sum in pairs(totals) do
        local g=self.state.goods[name]; self.quotes[name]=sum/counts[name]; self.quoteCounts[name]=counts[name]; local last=g.history[#g.history]; if not last or last.month<self.state.month then E.record(g,self.state.month,self.quotes[name]) end
    end
end
-- Selection structure is runtime-dependent. If unresolved, suppress the seasonal
-- graph rather than showing a misleading prediction during the alpha.
function M:quote(name)
    local total,count=0,0
    for id,n in pairs(self.ids) do if n==name then
        for _,st in ipairs(stations()) do
            if st.acceptedFillTypes and st.acceptedFillTypes[id] and not st.hideFromPricesMenu and type(st.getEffectiveFillTypePrice)=='function' then
                local ok,v=pcall(st.getEffectiveFillTypePrice,st,id)
                if ok and E.valid(v) and v>0 then total=total+v*1000; count=count+1 end
            end
        end
    end end
    self.quotes[name]=count>0 and total/count or nil; self.quoteCounts[name]=count
    if self.visual and self.visual.name==name and self.visual.graph and self.state.forecastEnabled then
        local g=self.state.goods[name]; local f=not self.priceForecastHidden and W.forecast(self.state,name,self.quotes[name],6,self.asyncForecast) or nil
        self.visual.graph=LEMarketChart.layout(g.history,self.state.month,f,self.quotes[name],self.chartMonths) or self.visual.graph
    end
    return self.quotes[name]
end
local function selected(p)
    local row=p.productList and p.productList.selectedIndex
    local section=p.productList and p.productList.selectedSectionIndex or 1
    local list=p.productList
    if list and type(list.getSelectedPath)=='function' then
        local ok,a,b=pcall(list.getSelectedPath,list)
        if ok and type(a)=='number' and type(b)=='number' then section,row=a,b end
    end
    local f=p.fillTypes and p.fillTypes[section]
    local v=f and f[row]
    if type(v)=='number' then v=g_fillTypeManager.fillTypes[v] end
    if type(v)=='table' then
        if type(v.name)=='string' then
            for _,d in pairs(g_fillTypeManager.fillTypes) do if d.name==v.name then return v.name end end
        end
        for _,key in ipairs({'fillType','fillTypeIndex','fillTypeId','type','index','id'}) do
            local q=v[key]; if type(q)=='table' and q.name then return q.name end
            if type(q)=='number' and g_fillTypeManager.fillTypes[q] then return g_fillTypeManager.fillTypes[q].name end
        end
    end
    return nil
end
function M:restoreChartVisual()
    local a=self.visual; if not a then return end
    a.p.hasAnyFluctuations=a.has; a.container:setVisible(a.cv); a.label:setText(a.text); a.label:setVisible(a.lv)
    for _,v in ipairs(a.axes or {}) do v.obj:setVisible(v.visible) end
    self.visual=nil
end
-- Suppress our markup only while the base game computes its own native history.
-- Preserve all native return values and restore the scope even on error.
function M:installNativeHistory()
    local o=g_currentMission and g_currentMission.economyManager; local k='updateFillTypeHistory'
    if not o or type(o[k])~='function' then log('NATIVE_HISTORY_UNAVAILABLE'); return false end
    local original=o[k]; local prev=rawget(o,k)
    local w=function(obj,...)
        local before=M.nativeHistoryDepth; M.nativeHistoryDepth=(before or 0)+1
        local r=pack(pcall(original,obj,...)); M.nativeHistoryDepth=before
        if not r[1] then error(r[2],0) end
        return unpackValues(r,2,r.n)
    end
    self.nativeHistoryHook={obj=o,key=k,previous=prev,wrapper=w}; o[k]=w
    log('NATIVE_HISTORY_HOOK','installed'); return true
end
local function graphRect(p)
    local c=p.fluctuationsContainer
    local pos,size=c and c.absPosition,c and c.absSize
    if type(pos)~='table' or type(size)~='table' or not E.valid(pos[1]) or not E.valid(pos[2]) or not E.valid(size[1]) or not E.valid(size[2]) or size[1]<0.1 or size[2]<0.08 then return nil end
    return pos[1],pos[2],size[1],size[2]
end
local function canDraw(p)
    return type(drawLine2D)=='function' and type(renderText)=='function' and type(setTextColor)=='function' and graphRect(p)~=nil
end
function M:drawHistory(p)
    local a=self.visual
    if not self.state or not self.state.enabled or not a or a.p~=p or not a.graph or p.currentPage~=1 or not p.visible then return end
    local x,y,w,h=graphRect(p); if not x then return end
    local graph=a.graph; local left=x+w*0.08; local right=x+w*0.96; local bottom=y+h*0.13; local top=y+h*0.62
    local virtual=LEMarketChart.virtualLine(self.state,a.name,Locale.isGerman())
    if virtual then top=y+h*0.52 end
    local world=self.state.worldEnabled and self.state.virtualEnabled and self.state.balanceEnabled and virtual
    local outlook=self.state.forecastEnabled and a.name and graph.forecast
    local wide=outlook and w>=.48
    if wide then top=y+h*.58 elseif world or outlook or self.state.chainsEnabled then top=y+h*.405 end
    local compact=self.marketPageReady==true
    if compact then top=y+h*.72 end
    local width=right-left; local height=top-bottom; local line=2*(g_pixelSizeY or 0.0007)
    local function textAt(tx,ty,size,text,r,g,b)
        setTextColor(r or 0.92,g or 0.92,b or 0.92,1); renderText(tx,ty,size,text)
    end
    if type(setTextAlignment)=='function' and RenderText and RenderText.ALIGN_LEFT then setTextAlignment(RenderText.ALIGN_LEFT) end
    if type(setTextBold)=='function' then setTextBold(false) end
    local german=Locale.isGerman()
    local second=wide and (x+w*.57) or left
    local quote=a.name and self.quotes[a.name]
    local headline=quote and string.format(german and 'Marktmittel aktuell (%d Stationen): %s' or 'Current market mean (%d stations): %s',self.quoteCounts[a.name] or 0,Locale.money(quote)..Locale.volumeUnit()) or (german and 'Marktpreis aktuell: nicht verfuegbar' or 'Current market price: unavailable')
    if compact then
        local german=Locale.isGerman()
        textAt(left,y+h*.95,.014,headline)
        local change=graph.change
        if change then textAt(left,y+h*.895,.012,string.format(german and '%+.1f %% zum Vormonat (Stichprobe)' or '%+.1f %% vs previous month (sample)',change),change>0 and .65 or .93,change>0 and .83 or .43,change>0 and .27 or .37) end
        if outlook then local f=graph.forecast[#graph.forecast]; local pct=(f.price/graph.currentPrice-1)*100; local direction=math.abs(pct)<3 and (german and 'stabil' or 'stable') or pct>0 and (german and 'steigend' or 'rising') or (german and 'fallend' or 'falling')
            textAt(x+w*.57,y+h*.95,.014,(german and 'Ausblick +6 M.: ' or 'Outlook +6m: ')..direction,.91,.70,.34)
            textAt(x+w*.57,y+h*.895,.011,T('Modellband: ')..Locale.moneyRange(f.low,f.high),.91,.70,.34)
        end
        self.priceHits={hits={},focus=0}; local hits=self.priceHits
        if self.priceMouseHook then
            local yy=y+h*.79; local hh=h*.075
            for i,n in ipairs({3,12,36}) do U.button(hits,left+(i-1)*w*.12,yy,w*.115,hh,n==36 and T('3 Jahre') or n..T(' M.'),function() self:chartRange(n) end,self.chartMonths==n) end
            U.button(hits,x+w*.49,yy,w*.22,hh,self.priceForecastHidden and T('Prognose aus') or T('Prognose an'),function() self.priceForecastHidden=not self.priceForecastHidden; self:refreshChart() end,not self.priceForecastHidden)
            U.button(hits,x+w*.725,yy,w*.235,hh,T('Agrarmarkt >'),function() U.open(self,a.name) end,false)
        else textAt(left,y+h*.81,.011,german and 'Details und Nachrichten im Agrarmarkt' or T('Details and news in the Agrarmarkt'),.73,.80,.87) end
    else
    textAt(left,y+h*0.95,0.014,headline)
    local good=a.name and self.state.goods[a.name]
    if good and self.state.balanceEnabled then
        textAt(left,y+h*0.895,wide and .0095 or .011,string.format(german and 'Sim. Angebot %.0f %% | Nachfrage %.0f %% | Lager %.0f %% | Marktdruck %+.1f %%' or 'Sim. supply %.0f %% | demand %.0f %% | stocks %.0f %% | market pressure %+.1f %%',good.supply*100,good.demand*100,good.stock*100,(E.pressure(good)-1)*100))
    end
    if graph.change then
        local c=graph.change; local r,g,b=0.85,0.85,0.85
        if c>0.1 then r,g,b=0.65,0.83,0.27 elseif c< -0.1 then r,g,b=0.93,0.43,0.37 end
        textAt(left,y+h*0.845,0.012,string.format(german and 'Letzte Monatsstichprobe: %+.1f %% zum Vormonat' or 'Last monthly sample: %+.1f %% vs previous month',c),r,g,b)
    else
        textAt(left,y+h*0.845,0.012,german and 'Monatsstichproben - noch keine vergleichbare Tendenz' or 'Monthly samples - no comparable trend yet')
    end
    if good then
        local current,previous,effect=LEMarketChart.salesLines(self.state,a.name,german)
        textAt(left,y+h*0.795,wide and .0095 or .011,current)
        textAt(left,y+h*0.745,wide and .0095 or .011,previous)
        textAt(left,y+h*0.695,wide and .0095 or .011,effect,0.73,0.77,0.73)
    end
    if virtual then
        if wide and good and good.virtualMonth==self.state.month-1 and self.state.virtualEnabled and self.state.balanceEnabled then
            virtual=string.format(german and 'KI Vormonat: %.0f l verkauft / %.0f l gekauft' or 'AI last month: %.0f l sold / %.0f l bought',good.virtualSold,good.virtualBought)
        end
        textAt(second,y+h*(wide and .795 or .645),wide and .0095 or .0105,virtual,0.73,0.80,0.87)
    end
    if self.state.virtualEnabled and virtual and good then
        local ref=E.reference(self.state,a.name)
        textAt(second,y+h*(wide and .745 or .595),wide and .0095 or .0105,string.format(german and 'Region x%.2f | Richtwert %.0f l/Monat' or 'Region x%.2f | Baseline %.0f l/month',self.state.regionScale,ref),0.73,0.80,0.87)
    end
    if world and good and good.worldMonth==self.state.month-1 then
        textAt(second,y+h*(wide and .695 or .545),wide and .0095 or .0105,string.format(german and 'KI-Erzeugung Vormonat %.0f l | Hoflager %.0f l | Fehlbedarf %.0f l' or 'AI output last month %.0f l | Farm stock %.0f l | Unmet %.0f l',good.lastHarvest,good.farmStock,good.virtualUnmet),0.73,0.80,0.87)
    elseif self.state.chainsEnabled and good and W.recipeMap(self.state,a.name) then
        textAt(second,y+h*(wide and .745 or .545),wide and .0095 or .0105,string.format(german and 'Rohstoffkosteneffekt %+.1f %% (Modell)' or 'Input cost effect %+.1f %% (model)',(good.chainCost-1)*100),0.73,0.80,0.87)
    end
    if outlook then
        local last=graph.forecast[#graph.forecast]; local pct=(last.price/graph.currentPrice-1)*100
        local direction=math.abs(pct)<3 and (german and 'stabil' or 'stable') or pct>0 and (german and 'steigend' or 'rising') or (german and 'fallend' or 'falling')
        if wide then
            textAt(second,y+h*.95,.014,string.format(german and 'Ausblick +6 M.: %s' or 'Outlook +6m: %s',direction),.9,.70,.34)
            textAt(second,y+h*.895,.0105,T('Modellband: ')..Locale.moneyRange(last.low,last.high),.9,.70,.34)
            local coverage=W.coverage(self.state,a.name)
            textAt(second,y+h*.845,.0095,W.news(self.state,a.name,german) or '',.9,.70,.34)
            if coverage and last.coverage then
                local harvest=W.harvestDistance(self.state,a.name)
                local label=string.format(german and 'Vorrat %.1f -> %.1f M. (Modell)' or 'Coverage %.1f -> %.1f m (model)',coverage,last.coverage)
                if harvest then label=label..string.format(german and ' | Ernte in %d M.' or ' | Harvest in %d m',harvest) end
                textAt(second,y+h*.645,.0095,label,.9,.70,.34)
            end
        else
            textAt(left,y+h*0.495,0.0105,string.format(german and 'Ausblick +6 M.: %s | %s (Modellband)' or 'Outlook +6m: %s | %s (model band)',direction,Locale.moneyRange(last.low,last.high)),.9,.70,.34)
            textAt(left,y+h*0.445,0.0105,W.news(self.state,a.name,german) or '',.9,.70,.34)
        end
    elseif world and good then textAt(left,y+h*0.495,0.0105,W.news(self.state,a.name,german) or '',.9,.70,.34) end
    end
    for i=0,4 do
        local yy=bottom+i*height/4; drawLine2D(left,yy,right,yy,line*0.5,0.7,0.7,0.7,0.25)
        textAt(x+w*0.005,yy,0.011,Locale.money(graph.low+(graph.high-graph.low)*i/4,0,false))
    end
    local months=german and {'Mär','Apr','Mai','Jun','Jul','Aug','Sep','Okt','Nov','Dez','Jan','Feb'} or {'Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec','Jan','Feb'}
    local span=math.max(1,graph.last-graph.first)
    for m=graph.first,graph.last do
        local xx=left+(m-graph.first)/span*width
        drawLine2D(xx,bottom,xx,top,line*0.5,0.7,0.7,0.7,0.18)
        if m==graph.last or m==self.state.month or (m<=self.state.month and (self.state.month-m)%math.max(1,math.ceil((self.chartMonths or 12)/6))==0) or (m>self.state.month and (m-self.state.month)%2==0) then
            textAt(xx-0.012,bottom-h*0.09,0.011,m==self.state.month and outlook and (german and T('Heute') or 'Now') or m>self.state.month and ('+'..(m-self.state.month)..T('M')) or months[m%12+1])
        end
    end
    local prev
    for _,q in ipairs(graph.points) do
        local xx=left+q.x*width; local yy=bottom+q.y*height
        if prev and q.month==prev.month+1 then drawLine2D(prev.x,prev.y,xx,yy,line,0.65,0.83,0.27,1) end
        drawLine2D(xx-line*2,yy,xx+line*2,yy,line*2,0.65,0.83,0.27,1)
        prev={x=xx,y=yy,month=q.month}
    end
    if prev and not outlook then
        local q=graph.points[#graph.points]
        textAt(math.min(prev.x-0.015,right-0.018),math.min(prev.y+0.013,top+0.005),0.013,Locale.money(q.price,0,false),0.65,0.83,0.27)
    end
    if outlook then
        local function px(m) return left+(m-graph.first)/span*width end
        local function py(v) return bottom+(v-graph.low)/(graph.high-graph.low)*height end
        local function dashed(x1,y1,x2,y2,alpha)
            for k=0,7,2 do local a,b=k/8,(k+1)/8; drawLine2D(x1+(x2-x1)*a,y1+(y2-y1)*a,x1+(x2-x1)*b,y1+(y2-y1)*b,line,.91,.69,.32,alpha) end
        end
        textAt(left,bottom-h*.025,.0095,german and 'Gruen: Historie | Gelb: Prognose / Modellband' or 'Green: history | Amber: forecast / model band',.85,.85,.85)
        local px0=px(self.state.month); local q0={month=self.state.month,price=graph.currentPrice,low=graph.currentPrice,high=graph.currentPrice}
        for k=0,15,2 do drawLine2D(px0,bottom+height*k/16,px0,bottom+height*(k+1)/16,line*.7,.9,.9,.9,.5) end
        if prev and prev.month==self.state.month then drawLine2D(px0,prev.y,px0,py(q0.price),line*.8,.65,.83,.27,.5) end
        drawLine2D(px0-line*2,py(q0.price),px0+line*2,py(q0.price),line*3,.65,.83,.27,1)
        textAt(math.max(left,px0-.03),math.min(py(q0.price)+.013,top+.005),.013,Locale.money(q0.price,0,false),.65,.83,.27)
        -- Draw a translucent uncertainty band with the already verified line
        -- renderer, rather than depending on a new texture/overlay API. Subdivide
        -- each trapezoid into adjacent vertical strips; exact visual alpha on
        -- the target GIANTS renderer is a game-test item.
        local anchor=q0
        for _,q in ipairs(graph.forecast) do
            local x1,x2=px(q0.month),px(q.month)
            local stripCount=math.max(8,math.min(160,math.ceil((x2-x1)/(g_pixelSizeX or .0005)/3)))
            local thickness=(x2-x1)/stripCount*1.1*(g_screenWidth or 1920)/(g_screenHeight or 1080)
            for k=0,stripCount-1 do
                local t=(k+.5)/stripCount; local xx=x1+(x2-x1)*t
                drawLine2D(xx,py(q0.low+(q.low-q0.low)*t),xx,py(q0.high+(q.high-q0.high)*t),thickness,.91,.69,.32,.16)
            end
            q0=q
        end
        q0=anchor
        for _,q in ipairs(graph.forecast) do
            dashed(px(q0.month),py(q0.price),px(q.month),py(q.price),1)
            q0=q
        end
    end
    setTextColor(1,1,1,1)
end
function M:installChart()
    local p=page(); local k='updateFluctuations'
    if not p or type(p[k])~='function' or not p.fluctuationsContainer or not p.noFluctuationsText or type(p.fluctuationsContainer.setVisible)~='function' or type(p.noFluctuationsText.setText)~='function' or type(p.noFluctuationsText.setVisible)~='function' then return false end
    local label=p.noFluctuationsText; local container=p.fluctuationsContainer
    -- If the empty-state label is a child of the graph container, hide line via flag
    -- and show the label; verify exact layout in game before release.
    local original=p[k]; local prev=rawget(p,k)
    local w=function(obj,...)
        M:restoreChartVisual()
        local r=pack(original(obj,...))
        if M.active and M.state and M.state.enabled and obj.currentPage==1 then
            local name=selected(obj); local g=name and M.activeNames[name] and M.state.goods[name]
            if g or not name then
                M.visual={p=obj,name=name,has=obj.hasAnyFluctuations,container=container,cv=container.visible,label=label,text=label.text,lv=label.visible}
                obj.hasAnyFluctuations=false; container:setVisible(false)
                if g then M:quote(name) end
                local h=g and g.history[#g.history]
                local german=Locale.isGerman()
                local msg=german and 'Living Economy: Historie wird erfasst (keine Saisonprognose).' or 'Living Economy: recording history (no seasonal forecast).'
                if h then msg=string.format(german and 'Living Economy: Letzte Messung %s | %d Monatswerte' or 'Living Economy: Last sample %s | %d monthly samples',Locale.money(h.price)..Locale.volumeUnit(),#g.history) end
                local graph=g and LEMarketChart.layout(g.history,M.state.month,M.state.forecastEnabled and not M.priceForecastHidden and W.forecast(M.state,name,M.quotes[name],6,M.asyncForecast) or nil,M.quotes[name],M.chartMonths)
                if graph and canDraw(obj) and M.drawHook and not M.drawFailed then
                    M.visual.graph=graph; M.visual.axes={}
                    local axes={}; for _,axis in pairs(obj.monthTexts or {}) do axes[#axes+1]=axis end
                    if obj.fluctuationsLayoutBg then axes[#axes+1]=obj.fluctuationsLayoutBg end
                    for _,axis in ipairs(axes) do
                        if type(axis)=='table' and type(axis.setVisible)=='function' then
                            M.visual.axes[#M.visual.axes+1]={obj=axis,visible=axis.visible}; axis:setVisible(false)
                        end
                    end
                end
                if g and not M.visual.graph then
                    if M.marketPageReady then msg=msg..'\n'..(german and 'Weitere Informationen im Agrarmarkt.' or T('See Agrarmarkt for details.')) else
                        local current,previous,effect=LEMarketChart.salesLines(M.state,name,german); msg=msg..'\n'..current..'\n'..previous..'\n'..effect
                    end
                end
                label:setText(msg); label:setVisible(not M.visual.graph)
                local stamp=name or 'UNRESOLVED'
                if not name and M.lastChart~=stamp then local l=obj.productList; log('CHART_SELECTION_UNKNOWN',l and l.selectedSectionIndex,l and l.selectedIndex) end
                if M.lastChart~=stamp then log('CHART_HISTORY',stamp,#(g and g.history or {}),M.visual.graph and 'graph' or 'text',msg); M.lastChart=stamp end
            end
        end
        return unpackValues(r,1,r.n)
    end
    self.chartHook={obj=p,key=k,previous=prev,wrapper=w,original=original}; p[k]=w
    if type(p.draw)=='function' then
        local d=p.draw; local old=rawget(p,'draw')
        local dw=function(obj,...)
            local r=pack(d(obj,...))
            if obj.visible and obj.currentPage==1 and M.visual then M:pumpForecastFrame() end
            local ok,err=pcall(M.drawHistory,M,obj)
            if not ok then
                M.drawFailed=true; log('CHART_DRAW_ERROR',err)
                if M.visual then
                    M.visual.graph=nil; M.visual.label:setVisible(true)
                    for _,a in ipairs(M.visual.axes or {}) do a.obj:setVisible(a.visible) end
                    if M.visual.name and M.state.goods[M.visual.name] then
                        local current,previous,effect=LEMarketChart.salesLines(M.state,M.visual.name,Locale.isGerman())
                        M.visual.label:setText(M.visual.label.text..'\n'..current..'\n'..previous..'\n'..effect)
                    end
                end
                if type(setTextColor)=='function' then setTextColor(1,1,1,1) end
            end
            return unpackValues(r,1,r.n)
        end
        self.drawHook={obj=p,key='draw',previous=old,wrapper=dw}; p.draw=dw
    end
    return true
end
function M:installMarketUI()
    if not U then return end
    local menu=g_inGameMenu or (g_currentMission and g_currentMission.inGameMenu)
    local ok,result,why=pcall(U.install,self,menu)
    self.marketPageReady=ok and result==true
    if not self.marketPageReady then log('UI_FALLBACK',tostring(ok and why or result)); return end
    local p=page(); if p and type(p.mouseEvent)=='function' then
        local original=p.mouseEvent; local prev=rawget(p,'mouseEvent')
        local wrapper=function(obj,x,y,down,up,button,used,...)
            if not used and up and button==1 and M.active and M.marketPageReady and M.state and M.state.enabled and M.visual and M.visual.p==obj and M.visual.graph and obj.visible and obj.currentPage==1 and M.priceHits then
                local good,handled=pcall(U.click,M.priceHits,x,y); if good and handled then return true elseif not good then log('UI_ACTION_ERROR',handled) end
            end
            return original(obj,x,y,down,up,button,used,...)
        end
        self.priceMouseHook={obj=p,key='mouseEvent',previous=prev,wrapper=wrapper}; p.mouseEvent=wrapper
    end
end
function M:marketUICommand(mode,name)
    if not U or not self.uiArchive then return T('LEMarket: Agrarmarkt nicht verfügbar') end
    if mode=='open' then if not self.marketPageReady or not U.open(self,name and string.upper(name)) then return T('LEMarket: Agrarmarkt nicht verfügbar; siehe UI_FALLBACK') end; return T('LEMarket: Agrarmarkt') end
    if mode=='search' or mode=='industry' or mode=='contracts' then
        local f=self.marketFrame; if not f or not f.ui then return T('LEMarket: Agrarmarkt nicht verfügbar') end
        local u=f.ui; U.releaseSearch(u); u.tab=mode=='search' and 2 or mode=='contracts' and 6 or 5
        U.applySearch(u,mode=='search' and 'searchMarket' or mode=='contracts' and 'searchContracts' or 'searchIndustry',name or '')
        return T('LEMarket: Suchfilter aktualisiert')
    end
    log('UI_STATUS','registered='..tostring(self.marketPageReady),'news='..#self.uiArchive.news,'areaMonths='..#self.uiArchive.areas)
    return T('LEMarket: Menüstatus im Log')
end
function M:refreshChart()
    self.uiRevision=(self.uiRevision or 0)+1
    local p=page(); if p and p.visible and p.currentPage==1 then p:updateFluctuations() end
end
function M:deactivate()
    W.cancelForecast(self.state)
    self:clearContractProbe()
    if self.state then self:watchSales(); self.state.enabled=false; for _,g in pairs(self.state.goods) do g.pendingSales=0 end end
    for _,h in pairs(self.stationHooks or {}) do restore(h) end
    self.stationHooks={}
    self:restoreChartVisual(); self:refreshChart()
end
function M:enable(resume)
    local ok,why=allowed(); if not ok then return false,'other mod active: '..why end
    self:discover(); self:refreshFactors()
    if not self.chartHook or not self.saveHook or next(self.ids)==nil then return false,'required integration unavailable' end
    if self:syncStations()==0 then return false,'no stations' end
    self:watchSales(); self.state.enabled=true; self:sample(); self:refreshChart(); return true
end
function M:cmd(mode)
    if not self.state or self.failed then return T('LEMarket: nicht verfügbar, siehe Log') end
    if mode=='on' then local ok,why=self:enable(); log(ok and 'ENABLED' or 'BLOCKED',why or 'test save only'); return ok and T('LEMarket: aktiv') or T('LEMarket: Aktivierung nicht möglich – siehe Log') end
    if mode=='off' and self.state.live then return T('LEMarket: zuerst Live-Abrechnung deaktivieren (leMarketWorld live off)') end
    if mode=='off' then self:deactivate(); log('DISABLED'); return T('LEMarket: Spielpreise wiederhergestellt') end
    log('STATUS',self.state.enabled,self.state.month)
    log('SETTINGS','season='..self.state.seasonStrength,'goods='..tostring(self.catalogCount),'hour='..tostring(self.hour),'balance='..tostring(self.state.balanceEnabled),'salesImpact='..tostring(self.state.salesImpactEnabled),'virtual='..tostring(self.state.virtualEnabled),'region='..self.state.regionScale,'regionMode='..self.state.regionMode,'links='..tostring(self.state.linksEnabled))
    for _,name in ipairs(orderedGoods(self.state)) do local g=self.state.goods[name]; log('GOOD',name,string.format('factor=%.6f',g.factor),'samples='..#g.history,string.format('effective=%.6f',self.factors[name] or g.factor)) end
    return T('LEMarket: Status in log.txt')
end
function M:history(name)
    if not self.state then return T('LEMarket: nicht bereit') end
    name=string.upper(tostring(name or 'WHEAT')); local g=self.state.goods[name]; if not g then return T('LEMarket: unbekannte Ware') end
    for _,h in ipairs(g.history) do log('HISTORY',name,h.month,string.format('%.3f EUR/1000l',h.price)) end
    return T('LEMarket: Preishistorie in log.txt')
end
function M:shock(name,value)
    if self.state and self.state.live then return T('LEMarket: Live-Abrechnung zuerst deaktivieren') end
    if not self.state or not self.state.enabled then return T('LEMarket: zuerst aktivieren') end
    name=string.upper(tostring(name)); local g=self.state.goods[name]; local f=tonumber(value)
    if not g or not self.activeNames[name] or not E.valid(f) or f<0.55 or f>1.65 then return T('Verwendung: leMarketShock WHEAT 0.7 (0.55-1.65)') end
    g.factor=f; self:refreshFactors(); self:sample(); self:refreshChart(); log('SHOCK',name,f); return T('LEMarket: Faktor gesetzt (wird gespeichert)')
end
function M:season(value)
    if not self.state or self.failed then return T('LEMarket: nicht verfügbar') end
    local v=tonumber(value)
    if not E.valid(v) or v<0 or v>1 then return T('Verwendung: leMarketSeason 0.35 (0-1)') end
    self.state.seasonStrength=v; self.seasonSeen={}; if self.state.enabled then self:sample(); self:refreshChart() end
    log('SEASON_SETTING',v); return T('LEMarket: Saisonstärke gesetzt')
end
function M:inspect(name)
    if not self.state then return T('LEMarket: nicht verfügbar') end
    name=string.upper(tostring(name or 'WHEAT'))
    for id,n in pairs(self.ids) do if n==name then
        for _,st in ipairs(stations()) do if st.acceptedFillTypes and st.acceptedFillTypes[id] then
            local ok,v=pcall(st.getEffectiveFillTypePrice,st,id)
            local tok,t=pcall(function() return st:getCurrentPricingTrend(id) end)
            log('QUOTE',name,tostring(st.getName and st:getName() or st.id),ok and v or 'NA',tok and t or 'NA','hideFromPricesMenu='..tostring(st.hideFromPricesMenu))
        end end
    end end
    local q=self:quote(name); log('QUOTE_MEAN',name,q or 'NA',self.quoteCounts[name] or 0)
    local p=page(); local selectedName=p and selected(p)
    if selectedName==name and type(p.currentStationData)=='table' then
        local n=0
        for k,row in pairs(p.currentStationData) do
            if type(row)=='table' then
                local fields={}
                for key,value in pairs(row) do
                    if type(key)=='string' and (type(value)=='string' or type(value)=='number' or type(value)=='boolean') then fields[#fields+1]=key..'='..tostring(value) end
                end
                table.sort(fields); log('GUI_QUOTE_ROW',name,tostring(k),table.concat(fields,';')); n=n+1
                if n>=30 then break end
            end
        end
    end
    for k,v in pairs(SellingStation or {}) do if type(k)=='string' and (k:find('PRICE') or k:find('TREND')) and type(v)=='number' then log('TREND_CONSTANT',k,v) end end
    return T('LEMarket: Stationspreise und Trendcodes im Log')
end
function M:balance(name,supply,demand,stock)
    if not self.state or self.failed then return T('LEMarket: nicht verfügbar') end
    if name=='on' or name=='off' then
        if self.state.live then return T('LEMarket: Live-Abrechnung zuerst deaktivieren') end
        self:watchSales(); self.state.balanceEnabled=name=='on'; if name=='off' then for _,g in pairs(self.state.goods) do g.pendingSales=0 end end; self:refreshFactors(); self:refreshChart(); log('BALANCE_MODULE',self.state.balanceEnabled); return T('LEMarket: Angebots-/Nachfragemodul: ')..(name=='on' and T('An') or T('Aus'))
    end
    name=string.upper(tostring(name or 'WHEAT')); local g=self.state.goods[name]
    if not g or not self.activeNames[name] then return T('LEMarket: unbekannte Ware') end
    if supply~=nil then
        if not self.state.enabled or not self.state.balanceEnabled then return T('LEMarket: zuerst Markt und Angebots-/Nachfragemodul aktivieren') end
        if W.ledgerApplies(self.state,name) then return T('LEMarket: Warenbilanz aktiv; manuelle Indexänderung gesperrt') end
        if not E.setBalance(g,tonumber(supply),tonumber(demand),tonumber(stock)) then return T('Verwendung: leMarketBalance WHEAT 0.7 1.2 0.8 (Angebot/Nachfrage .6-1.5, Lager .4-1.6)') end
        self:refreshFactors(); self:refreshChart()
    end
    log('BALANCE',name,string.format('supply=%.6f',g.supply),string.format('demand=%.6f',g.demand),string.format('stock=%.6f',g.stock),string.format('pressure=%.6f',E.pressure(g)),string.format('effective=%.6f',self.factors[name] or g.factor),self.state.balanceEnabled)
    return T('LEMarket: Marktbilanz im Log')
end
function M:virtual(name)
    if self.state and self.state.live and (name=='on' or name=='off') then return T('LEMarket: Live-Abrechnung zuerst deaktivieren') end
    if not self.state or self.failed then return T('LEMarket: nicht verfügbar') end
    if name=='on' or name=='off' then
        self.state.virtualEnabled=name=='on'
        self:refreshFactors(); self:refreshChart(); log('VIRTUAL_MODULE',self.state.virtualEnabled)
        return T('LEMarket: Virtueller Handel: ')..(name=='on' and T('An') or T('Aus'))..T(' (ab nächstem Monat)')
    end
    name=string.upper(tostring(name or 'WHEAT'))
    local g=self.state.goods[name]; local ref=E.reference(self.state,name)
    if not g or not self.activeNames[name] or not ref then return T('LEMarket: virtueller Warenstrom nicht unterstützt') end
    log('VIRTUAL',name,'enabled='..tostring(self.state.virtualEnabled),'balance='..tostring(self.state.balanceEnabled),'month='..g.virtualMonth,'sold='..string.format('%.3f',g.virtualSold),'bought='..string.format('%.3f',g.virtualBought),'unmet='..string.format('%.3f',g.virtualUnmet),'stockDelta='..string.format('%.6f',g.virtualStockDelta),'reference='..ref,'settledReference='..g.virtualReferenceUsed)
    return T('LEMarket: virtuelle Warenströme im Log')
end
function M:region(mode)
    if self.state and self.state.live and mode and mode~='status' then return T('LEMarket: Live-Abrechnung zuerst deaktivieren') end
    if not self.state or self.failed then return T('LEMarket: nicht verfügbar') end
    local s=self.state; local side=g_currentMission and g_currentMission.terrainSize
    local auto=E.areaScale(side)
    if mode=='auto' then
        if not auto then return T('LEMarket: Kartengröße nicht verfügbar; numerischen Maßstab verwenden') end
        s.regionMode='auto'; s.regionScale=auto
    elseif mode and mode~='status' then
        local value=tonumber(mode)
        if not E.valid(value) or value<0.25 or value>16 then return T('Verwendung: leMarketRegion auto|status|0.25..16') end
        s.regionMode='fixed'; s.regionScale=value
    end
    self:refreshChart(); log('REGION',s.regionMode,'scale='..s.regionScale,'terrainSide='..tostring(side),'autoScale='..tostring(auto))
    return T('LEMarket: Regionalmaßstab im Log (künftige Abrechnungen)')
end
function M:links(mode)
    if self.state and self.state.live and (mode=='on' or mode=='off') then return T('LEMarket: Live-Abrechnung zuerst deaktivieren') end
    if not self.state or self.failed then return T('LEMarket: nicht verfügbar') end
    local s=self.state
    if mode=='on' or mode=='off' then s.linksEnabled=mode=='on'; log('LINKS_MODULE',s.linksEnabled); return T('LEMarket: Getreide-Substitution: ')..(mode=='on' and T('An') or T('Aus'))..T(' (ab nächstem Monat)') end
    local preview=E.substitution(s)
    for _,name in ipairs({'WHEAT','BARLEY','OAT','MAIZE','SORGHUM'}) do
        if s.goods[name] and self.activeNames[name] then log('LINKS',name,'enabled='..tostring(s.linksEnabled),'last='..string.format('%.6f',s.goods[name].lastSubstitution),'nextIndicative='..string.format('%.6f',preview[name] or 0)) end
    end
    return T('LEMarket: Getreide-Substitution im Log')
end
-- Read-only map calibration. Missing or partial field data falls back to the existing terrain reference.
-- Read-only native planting windows for the player's planning view. Harvest
-- dates and regional output remain explicitly model estimates. No calendar
-- changes in the live plan; the save checkpoint stays reproducible.
function M:readPlantingCalendar()
    local result={};local fm=g_fruitTypeManager;local info=g_currentMission and g_currentMission.missionInfo
    if fm and info and info.growthMode~=nil and type(fm.getFruitTypeByFillTypeIndex)=='function' then
        for id,n in pairs(self.ids) do if n then
            local ok,d=pcall(fm.getFruitTypeByFillTypeIndex,fm,id)
            if ok and type(d)=='table' and type(d.getIsPlantableInPeriod)=='function' then
                local a,valid={},true
                for i=1,12 do local yes,v=pcall(d.getIsPlantableInPeriod,d,info.growthMode,i);if not yes or type(v)~='boolean' then valid=false;break end;if v then a[#a+1]=i-1 end end
                if valid and #a>0 then result[n]=a end
            end
        end end
    end
    self.nativePlanting=result
end
function M:discoverRecipeLinks()
    self:readPlantingCalendar()
    local manager=(g_currentMission and g_currentMission.productionChainManager) or g_productionChainManager
    local points=manager and manager.productionPoints; local recipes,skipped={},0
    local function items(list)
        if type(list)~='table' then return nil end
        local out={}
        for k,v in pairs(list) do
            local id,amount
            if type(v)=='table' then id=v.fillTypeId or v.fillTypeIndex or v.fillType or v.type; amount=v.amount
            elseif type(k)=='number' and type(v)=='number' then id=k; amount=v end
            if type(id)~='number' or not E.valid(amount) or amount<0 then return nil end
            local d=g_fillTypeManager.fillTypes[id]
            if not d or type(d.name)~='string' or not E.valid(d.pricePerLiter) or d.pricePerLiter<0 then return nil end
            out[#out+1]={name=d.name,amount=amount,value=d.pricePerLiter*amount,managed=self.activeNames[d.name]==true}
        end
        return out
    end
    if type(points)=='table' then for _,p in pairs(points) do
        if type(p)=='table' and type(p.productions)=='table' then for _,r in pairs(p.productions) do
            if type(r)=='table' then
                local a,b=items(r.inputs),items(r.outputs); local c=tonumber(r.cyclesPerMonth) or 1
                if a and b and #a>0 and #b>0 and E.valid(c) and c>0 then recipes[#recipes+1]={inputs=a,outputs=b,cycles=math.min(c,10000000)} else skipped=skipped+1 end
            end
        end end
    end end
    self.state.recipeLinks=W.buildLinks(recipes); self.state.industryRecipes=W.buildIndustry(recipes);self.state.quantityGraph=nil
    local count,eligible=0,0; for _,r in pairs(self.state.industryRecipes) do count=count+1; eligible=eligible+#r end; log('INDUSTRY_CATALOG','outputs='..count,'eligibleRecipes='..eligible,'excludedRecipes='..(#recipes-eligible),'capacity=nominal-recipe-proxy')
    local n=0; for _ in pairs(self.state.recipeLinks) do n=n+1 end
    log('WORLD_RECIPES','read='..#recipes,'skipped='..skipped,'outputs='..n,'fallback=pilot-links')
    -- Explain the detected cost graph without dumping thousands of mod recipes.
    for _,output in ipairs({'FLOUR','BREAD','CHEESE','MOZZARELLA','BUTTER','CAKE','CANOLA_OIL','MILK','BUFFALOMILK','GOATMILK','EGG'}) do
        local links=W.recipeMap(self.state,output)
        if links and self.activeNames[output] then
            local keys={}; for raw in pairs(links) do keys[#keys+1]=raw end; table.sort(keys)
            local terms={}; for _,raw in ipairs(keys) do terms[#terms+1]=raw..'='..string.format('%.4f',links[raw]) end
            log('WORLD_CHAIN',output,self.state.recipeLinks[output] and 'native-recipes' or 'model-fallback',table.concat(terms,','))
        end
    end
end
-- Native field survey: field area, nominal crop and windrow yields; no
-- density-map writes. Field state is a representative snapshot, not an exact
-- remaining harvest measurement for partially cut or mixed fields.
local function safeCall(obj,key,...)
    if (type(obj)=='table' or type(obj)=='userdata') and type(obj[key])=='function' then local ok,v=pcall(obj[key],obj,...);if ok then return v end end
end
function M:surveyFields(quiet)
    local fm,fl,ft=g_fieldManager,g_farmlandManager,g_fruitTypeManager
    local fields=safeCall(fm,'getFields') or (fm and fm.fields)
    local survey={farmFields={},area=0,count=0,missing=0,source='terrain-reference-fallback',crops={},farms={},farmAreas={},yields={},strawYields={},strawPotential=0,sow={},harvest={},catchCrops={}}
    local seen={};local names=self.ids or {}
    local fruitGoods={};local registered={};local idsByName={};for id,n in pairs(names) do idsByName[n]=id end;local info=g_currentMission and g_currentMission.missionInfo;local growth=info and info.growthMode
    local function register(d,id)
        if type(d)~='table' then return end
        local fi=d.index or id;if registered[fi] then return end
        local canonical=safeCall(ft,'getFillTypeIndexByFruitTypeIndex',d.index) or (type(d.fillType)=='table' and d.fillType.index) or d.fillTypeIndex or (type(d.fillType)=='number' and d.fillType) or idsByName[d.name] or id
        local wi=safeCall(ft,'getWindrowFillTypeIndexByFruitTypeIndex',d.index) or d.windrowFillTypeIndex;local n=names[canonical];local y=d.literPerSqm
        -- Windrow-only forage has one primary output, not a second crop acreage.
        if names[wi] and names[wi]~='STRAW' and (not n or n==names[wi] or n=='GRASS' or n=='ALFALFA' or n=='CLOVER' or not E.valid(y) or y<=0) then n=names[wi];y=d.windrowLiterPerSqm end
        if not n then return end
        fruitGoods[fi]=n;registered[fi]=true
        if safeCall(d,'getIsCatchCrop')==true then survey.catchCrops[n]=true end
        if E.valid(y) and y>=.01 and y<=100 then survey.yields[n]=y*10000 end
        if names[wi]=='STRAW' and E.valid(d.windrowLiterPerSqm) and d.windrowLiterPerSqm>0 and d.windrowLiterPerSqm<=100 then survey.strawYields[n]=d.windrowLiterPerSqm*10000 end
        for _,v in ipairs({{'getIsPlantableInPeriod',survey.sow},{'getIsHarvestableInPeriod',survey.harvest}}) do
            if growth~=nil and type(d[v[1]])=='function' then local a,valid={},true
                for i=1,12 do local x=safeCall(d,v[1],growth,i);if type(x)~='boolean' then valid=false;break end;if x then a[#a+1]=i-1 end end
                if valid and #a>0 then v[2][n]=a end
            end
        end
    end
    for id,n in pairs(names) do register(safeCall(ft,'getFruitTypeByFillTypeIndex',id) or safeCall(ft,'getFruitTypeByName',n),id) end
    for _,d in pairs(ft and (ft.indexToFruitType or ft.fruitTypes) or {}) do if type(d)=='table' and d.index then register(d,safeCall(ft,'getFillTypeIndexByFruitTypeIndex',d.index)) end end
    if type(fields)=='table' then for _,f in pairs(fields) do if type(f)=='table' and not seen[f] then
        seen[f]=true;local ha=safeCall(f,'getAreaHa');if not E.valid(ha) or ha<=0 then ha=f.areaHa end
        if E.valid(ha) and ha>0 and ha<100000 then
            survey.area=survey.area+ha;survey.count=survey.count+1
            local landId=type(f.farmland)=='table' and f.farmland.id or nil
            local owner=landId and safeCall(fl,'getFarmlandOwner',landId) or nil
            if E.valid(owner) and owner>0 then survey.farmAreas[owner]=(survey.farmAreas[owner] or 0)+ha end
            local st=safeCall(f,'getFieldState');local fruit=type(st)=='table' and st.isValid==true and st.fruitTypeIndex or nil
            local d=E.valid(fruit) and fruit>0 and safeCall(ft,'getFruitTypeByIndex',fruit) or nil
            local id=E.valid(fruit) and fruit>0 and safeCall(ft,'getFillTypeIndexByFruitTypeIndex',fruit);local n=fruitGoods[fruit] or names[id]
            local cut=type(d)=='table' and (safeCall(d,'getIsCut',st.growthState)==true or safeCall(d,'getIsWithered',st.growthState)==true)
            if E.valid(owner) and owner>0 then local a=survey.farmFields[owner] or {};survey.farmFields[owner]=a
                local stableId=f.fieldId or f.id or safeCall(f,'getFieldId') or safeCall(f,'getId');if type(stableId)~='number' and type(stableId)~='string' then stableId=nil end
                a[#a+1]={id=tostring(stableId or landId or '?'),assignable=stableId~=nil,ha=ha,good=n, potential=n and not cut and survey.yields[n] and ha*survey.yields[n] or nil}
            end
            if n and not cut then
                survey.crops[n]=(survey.crops[n] or 0)+ha
                local straw=survey.strawYields[n];if straw then survey.strawPotential=survey.strawPotential+ha*straw end
                if E.valid(owner) and owner>0 then local r=survey.farms[owner] or {};survey.farms[owner]=r
                    if survey.yields[n] then r[n]=(r[n] or 0)+ha*survey.yields[n] end
                    if straw then r.STRAW=(r.STRAW or 0)+ha*straw end
                end
            end
        else survey.missing=survey.missing+1 end
    end end end
    if survey.count>0 and survey.missing==0 and survey.area<100000 then survey.source='field-area'
    else
        -- Fallback to field area on each farmland, never total parcel area.
        local lands=safeCall(fl,'getFarmlands') or (fl and fl.farmlands);local total=0;local found=0;local known=true;local unique={}
        if type(lands)=='table' then for _,f in pairs(lands) do if type(f)=='table' and not unique[f.id or f] then unique[f.id or f]=true
            if E.valid(f.totalFieldArea) and f.totalFieldArea>=0 then total=total+f.totalFieldArea;found=found+1 else known=false end
        end end end
        if known and found>0 and total>0 and total<100000 then survey.area=total;survey.source='farmland-totalFieldArea' else survey.area=0 end
    end
    -- Ownership fallback is based on farmland FIELD area, not parcel area.
    -- Prefer complete farmland totals for each farm when available, including
    -- owned fallow and already harvested fields. Never double-count land.
    local lands=safeCall(fl,'getFarmlands') or (fl and fl.farmlands)
    if type(lands)=='table' then
        local areas,unknown,unique={},{},{};local complete,count=true,0
        for _,f in pairs(lands) do if type(f)=='table' and f.id and not unique[f.id] then
            unique[f.id]=true;local owner=safeCall(fl,'getFarmlandOwner',f.id);count=count+1;if not E.valid(owner) then complete=false end
            if E.valid(owner) and owner>0 then
                if E.valid(f.totalFieldArea) and f.totalFieldArea>=0 and f.totalFieldArea<100000 then areas[owner]=(areas[owner] or 0)+f.totalFieldArea else unknown[owner]=true end
            end
        end end
        for owner,v in pairs(areas) do if not unknown[owner] and v>=(survey.farmAreas[owner] or 0) then survey.farmAreas[owner]=v end end
        local farm=self:contractFarm();if farm and complete and count>0 and not unknown[farm] and survey.farmAreas[farm]==nil then survey.farmAreas[farm]=0 end
    end
    self.fieldSurvey=survey;if quiet then return survey end;self.contractOfferCache=nil
    log('FIELD_SURVEY','fieldHa='..survey.area,'fields='..survey.count,'missing='..survey.missing,'source='..survey.source,'nominalStrawStanding='..survey.strawPotential)
    local keys={};for n in pairs(survey.crops) do keys[#keys+1]=n end;table.sort(keys)
    for _,n in ipairs(keys) do log('FIELD_CROP',n,'ha='..survey.crops[n],'yieldLHa='..tostring(survey.yields[n]),'strawLHa='..tostring(survey.strawYields[n])) end
    local farm=self:contractFarm();log('FARM_AREA',farm,'ownedHa='..tostring(survey.farmAreas[farm]));for n,v in pairs(survey.farms[farm] or {}) do log('FARM_HARVEST_ESTIMATE',farm,n,'nominalL='..v,'source=field-state-snapshot-not-remaining') end
    return survey
end
function M:contractHarvest(n)
    local survey=self.fieldSurvey;local farm=self:contractFarm();return survey and survey.farms[farm] and survey.farms[farm][n] or nil
end
-- GIANTS XML float values are single precision. Canonicalize new opening
-- references before first use, so saving/reloading reproduces the same graph.
local function xmlFloat(v)
    if v==0 then return 0 end;local step=2^(math.floor(math.log(v)/math.log(2))-23);return math.floor(v/step+.5)*step
end
function M:calibrateWorld()
    local s=self.state;local survey=self:surveyFields()
    -- Never alter the inputs needed to replay an existing month checkpoint.
    if s.live or s.liveRestore then log('WORLD_CALIBRATION_DEFERRED','until next month');return end
    s.liveProfile=s.liveProfile or L.profile
    local previous={};for name in pairs(W.crops) do previous[name]=E.reference(s,name) end
    if survey.area>0 then s.fieldArea=xmlFloat(survey.area) end
    s.cropYields=s.cropYields or {}
    for n,v in pairs(survey.yields) do if W.crops[n] and v<=100000 then s.cropYields[n]=xmlFloat(v) end end
    -- Annual straw baseline from native windrow yields and modelled cereal
    -- shares. Standing-crop snapshot is not the annual rotation. Collectable
    -- share 65%; uncollected straw remains outside virtual market supply.
    local strawPerHa,complete=0,true
    for _,n in ipairs({'WHEAT','BARLEY','OAT'}) do local y=survey.strawYields[n];if not y then complete=false else strawPerHa=strawPerHa+W.crops[n].share*y end end
    if complete and s.fieldArea>0 then s.strawReference=xmlFloat(math.max(1000,math.floor(s.fieldArea*strawPerHa*.65/12+.5))) end
    s.autoAreaScale=E.areaScale(g_currentMission.terrainSize);s.yieldCalibration=2;s.quantityGraph=nil
    -- New configurations only at a safe boundary, frozen for a crop year.
    if not s.multiCrops or s.multiYear~=math.floor(s.month/12) then
        local defs,source,pool=W.buildMultifruit(s,survey)
        if defs then
            s.multiCrops=defs;s.multiYear=math.floor(s.month/12);s.plantYear=-1
            for _,n in ipairs(L.keys(defs)) do local q=defs[n];if s.goods[n] then s.goods[n].areaFactor=1 end;log('MULTIFRUIT_CROP',n,'ha='..q.ha,'ref='..q.ref,'yield='..q.yield,'calendar='..q.source) end
            log('MULTIFRUIT_MODEL','year='..s.multiYear,'cropPoolHa='..pool,'source='..source,'goods='..#L.keys(defs))
        end
    end
    log('WORLD_CALIBRATION','fieldHa='..s.fieldArea,'fields='..survey.count,'missing='..survey.missing,'source='..survey.source,'strawReference='..tostring(s.strawReference),'strawCollectionShare=0.65')
    for name,c in pairs(W.crops) do
        local ref=E.reference(s,name);local g=s.goods[name]
        log('WORLD_CROP',name,'yieldLHa='..(s.cropYields[name] or c.yield),'source='..(s.cropYields[name] and 'native-primary-harvest' or 'model'),'reference='..tostring(ref),'estimatedHa='..((s.multiCrops and s.multiCrops[name] and s.multiCrops[name].ha) or s.fieldArea*c.share))
        if g and previous[name] and ref and math.abs(previous[name]-ref)>.01 then log('WORLD_REBASE',name,'oldRef='..previous[name],'newRef='..ref,'farmLitresPreserved='..g.farmStock,'marketIndexPreserved='..g.stock) end
    end
end
function M:industryReport()
    local s=self.state; local count=0
    for _,name in ipairs(orderedGoods(s)) do local g=s.goods[name]
        if g.quantityMonth==s.month and g.quantityRef>0 then log('QUANTITY_INDUSTRY',name,'capacity='..g.quantityCapacity,'plan='..g.quantityPlan,'made='..g.quantityMade,'consumer='..g.quantityConsumed,'inputWanted='..g.quantityInputWanted,'inputUsed='..g.quantityInputUsed) end
        if g.industryMonth==s.month then count=count+1; log('INDUSTRY_GOOD',name,'capacity='..g.industryCapacity,'activity='..g.industryActivity,'availability='..g.industryAvailability,'orders='..g.industryOrder,'marginSignal='..g.industryMargin,'demandDelta='..g.industryDemand,'supplyDelta='..g.industrySupply) end
    end
    log('INDUSTRY_STATUS','enabled='..tostring(s.industryEnabled),'settled='..count)
    if self.uiArchive then
        local count,hit,mae=D.forecastScore(self.uiArchive); log('FORECAST_SCORE','matured='..count,'insideBand='..hit,'meanAbsRelativeError='..tostring(mae))
        local resolved,confirmed,expected=D.rumorScore(s,self.uiArchive); log('RUMOR_SCORE','archiveResolved='..resolved,'confirmed='..confirmed,'expected='..expected,'rng=event-v2')
        for _,n in ipairs(self.uiArchive.news) do local t=n.track; if t and (t.observedMonth==s.month or t.resolved==s.month or n.month==s.month or (n.month+6==s.month and t.actual6) or (n.kind=='event' and D.newsStatus(s,n)=='active')) then
            local q=D.impact(s,self.uiArchive,n); log('EVENT_TRACK',n.name,n.kind,D.newsStatus(s,n),'publication='..n.month,'observed='..tostring(q.observed),'isolated='..tostring(q.effect),'effectMonth='..tostring(q.effectMonth),'peakEffect='..tostring(q.peakEffect),'original6='..tostring(q.forecast),'actual6='..tostring(t.actual6))
        end end
    end
end
function M:worldReport(light)
    self:industryReport()
    local s=self.state
    if s.multiCrops then for _,n in ipairs(L.keys(s.multiCrops)) do local q=s.multiCrops[n];log('MULTIFRUIT_STATUS',n,'ha='..q.ha,'reference='..q.ref,'calendar='..q.source,'harvestIn='..tostring(W.harvestDistance(s,n)),'live='..tostring(s.live and s.live.rows[n]~=nil)) end end
    local active,pending=D.eventCounts(s); local eligible=0; for name in pairs(E.virtualReference) do if self.activeNames[name] and E.reference(s,name) then eligible=eligible+1 end end; log('EVENT_STATUS','month='..s.month,'active='..active,'pending='..pending,'pilotMarkets='..eligible,'monthlyProposalChance=0.09')
    log('WORLD_SETTINGS','month='..s.month,'world='..tostring(s.worldEnabled),'virtual='..tostring(s.virtualEnabled),'events='..tostring(s.eventsEnabled),'chains='..tostring(s.chainsEnabled),'forecast='..tostring(s.forecastEnabled),'fieldHa='..s.fieldArea,'fertility='..s.fertility,'ledger='..tostring(s.ledgerEnabled))
    for _,name in ipairs({'WHEAT','BARLEY','OAT','MAIZE','CANOLA','MILK','BUFFALOMILK','GOATMILK','SILAGE','FLOUR','BREAD','CHEESE','MOZZARELLA'}) do
        local g=s.goods[name]; if g and self.activeNames[name] then
            log('WORLD_GOOD',name,'month='..g.worldMonth,'reference='..tostring(E.reference(s,name)),'settledReference='..g.virtualReferenceUsed,'openingFarm='..g.lastOpeningFarm,'harvest='..g.lastHarvest,'farmStock='..g.farmStock,'loss='..g.lastLoss,'yield='..g.lastYield,'areaFactor='..g.areaFactor,'sold='..g.virtualSold,'desired='..g.lastDesired,'bought='..g.virtualBought,'directConsumerUsed='..tostring(g.directConsumerUsed),'directIndustryUsed='..tostring(g.directIndustryUsed),'unmet='..g.virtualUnmet,'marketDelta='..g.virtualStockDelta,'event='..g.eventCode,'eventUntil='..g.eventUntil,'eventSeverity='..g.eventSeverity,'chain='..g.chainCost,'rumorCode='..g.rumorCode,'rumorDue='..g.rumorDue,'rumorProbability='..g.rumorProbability,'rumorResult='..g.rumorResult,'event2='..g.event2Code,'event2Until='..g.event2Until,'event2Severity='..g.event2Severity)
            if g.ledgerActive==1 then log('TRADE_LEDGER',name,'closed='..g.ledgerMonth,'opening='..g.tradeOpening,'offer='..g.tradeOffer,'sold='..g.virtualSold,'player='..g.tradePlayer,'desired='..g.lastDesired,'bought='..g.virtualBought,'directConsumerUsed='..tostring(g.directConsumerUsed),'directIndustryUsed='..tostring(g.directIndustryUsed),'unmet='..g.virtualUnmet,'deliveryGap='..math.max(0,g.lastDesired-g.virtualSold-g.tradePlayer-(g.directConsumerUsed or 0)-(g.directIndustryUsed or 0)),'reserveDraw='..math.max(0,g.virtualBought-g.virtualSold-g.tradePlayer-(g.directConsumerUsed or 0)-(g.directIndustryUsed or 0)),'capacity='..W.tradeCapacity(name)*g.virtualReferenceUsed,'imports='..(g.tradeImports or 0),'exports='..g.tradeExport,'stock='..g.tradeStock,'pressure='..g.tradePressure,'tradeCoverage='..tostring(W.tradeCoverage(s,name)),'historyMonths='..#(g.tradeHistory or {})) end
            if g.ledgerActive==1 and g.stageIntervals>0 then log('HARVEST_STAGES',name,'closed='..g.ledgerMonth,'intervals='..g.stageIntervals,'firstHarvest='..g.stageEarlyHarvest,'firstSold='..g.stageEarlySold,'firstUnmet='..g.stageEarlyUnmet,'peakStock='..g.stagePeakStock) end
            if g.ledgerActive==1 and g.tradeTargetLitres>0 then log('STOCK_POLICY',name,'target='..g.tradeTargetLitres,'previousTarget='..g.tradePreviousTarget,'stock='..g.tradeStock,'safety='..g.tradeSafety,'capacity='..g.tradeCapacityLitres,'expectedUse='..g.tradeExpectedUse,'expectedDelivery='..g.tradeExpectedDelivery,'restockOrder='..g.tradeRestockOrder,'restockFilled='..g.tradeRestockFilled,'procurement='..g.tradeProcurement,'releasePlan='..g.tradeReleasePlan,'risk='..g.tradeRisk,'farmCapacity='..g.tradeFarmCapacity,'farmExcess='..g.tradeFarmExcess,'productionFactor='..g.farmProductionFactor,'useTrend='..g.farmUseTrend,'unaccepted='..math.max(0,g.tradeOffer-g.virtualSold),'farmStorageLoss='..g.farmStorageLoss,'farmOverflowLoss='..g.farmOverflowLoss) end
            for _,ev in ipairs(W.activeEvents(s,g,s.month)) do log('EVENT_ACTIVE',name,'code='..ev.code,'until='..ev.untilMonth,'severity='..ev.severity) end
            if W.pendingNews(s,g) then log('RUMOR_PENDING',name,'code='..g.rumorCode,'due='..g.rumorDue,'probability='..g.rumorProbability) end
            if g.rumorResolved==s.month-1 and g.rumorResult>0 then log('RUMOR_RESOLVED',name,'code='..g.rumorCode,'result='..g.rumorResult,'month='..g.rumorResolved) end
            if g.eventUntil==s.month and g.eventCode>0 then log('EVENT_EXPIRED',name,g.eventCode) end
            if g.event2Until==s.month and g.event2Code>0 then log('EVENT_EXPIRED',name,g.event2Code) end
            local price=not light and self:quote(name); local f=not light and s.forecastEnabled and W.forecast(s,name,price)
            if f and f[1].flow then for _,i in ipairs({1,3,6}) do local q=f[i].flow; if q then log('TRADE_FORECAST',name,'horizon='..i,'harvest='..q.harvest,'offer='..q.offer,'sold='..q.sold,'desired='..q.desired,'bought='..q.bought,'unmet='..q.unmet,'stock='..q.stock,'coverage='..q.coverage,'target='..tostring(q.target),'restockOrder='..tostring(q.restockOrder),'restockFilled='..tostring(q.restockFilled),'expectedOffer='..tostring(q.expectedDelivery)) end end end
            if f then local z=f[#f]; log('WORLD_FORECAST',name,price,z.price,z.low,z.high,W.news(s,name,true),'coverageNow='..tostring(W.coverage(s,name)),'coverageMedian6m='..tostring(z.coverage),'harvestInMonths='..tostring(W.harvestDistance(s,name)),'baseFactor='..g.factor,'pressure='..E.pressure(g),'chain='..g.chainCost,'forecastBase6='..tostring(z.base),'forecastPressure6='..tostring(z.pressure),'forecastChain6='..tostring(z.chain)) end
        end
    end
end
function M:world(mode,value)
    if not self.state or self.failed then return T('LEMarket: nicht verfügbar') end
    local s=self.state
    if mode=='live' then
        if value=='off' then
            self:watchSales();if s.live then log('LIVE_ABORT','unclosed virtual slots discarded; native transactions unchanged',s.month,s.live.slot) end
            s.live=nil;s.liveRestore=nil;s.liveEnabled=false;s.quantityMode=false;s.quantityRefs={};s.liveRawRefs={};s.quantityGraph=nil
        elseif value=='on' then
            if not (s.enabled and s.balanceEnabled and s.virtualEnabled and s.worldEnabled and s.ledgerEnabled) then return T('LEMarket: zuerst Warenbilanz aktivieren') end
            s.liveEnabled=true;self:discoverRecipeLinks();self:advanceClock()
        else return T('LEMarket: Live-Abrechnung: on/off') end
        self:refreshFactors();self:refreshChart();return T('LEMarket: Live-Abrechnung: ')..(value=='on' and T('An') or T('Aus'))
    end
    if s.live and mode and mode~='status' and mode~='forecast' then return T('LEMarket: Live-Abrechnung zuerst deaktivieren') end
    if mode=='on' then s.worldEnabled=true; s.virtualEnabled=true
    elseif mode=='off' then s.worldEnabled=false
    elseif mode=='calibrate' then self:calibrateWorld(); self:discoverRecipeLinks()
    elseif mode=='fertility' then local v=tonumber(value); if not E.valid(v) or v<.5 or v>1.5 then return T('Verwendung: leMarketWorld fertility 0.5..1.5 (nächstes Anbaujahr)') end; s.fertility=v
    elseif mode=='events' or mode=='chains' or mode=='forecast' or mode=='industry' or mode=='ledger' then
        if value~='on' and value~='off' then return T('Bitte on/off verwenden') end
        s[mode..'Enabled']=value=='on'
        if (mode=='chains' or mode=='industry') and value=='on' then self:discoverRecipeLinks() end
        if mode=='chains' and value=='off' then for _,g in pairs(s.goods) do g.chainCost=1 end end
    end
    self:refreshFactors(); self:refreshChart(); self:worldReport(); return T('LEMarket: Welteinstellungen aktualisiert; Bericht im Log')
end
function M:exportCommand()
    if self.state and not self.failed then self:surveyFields() end
    return self:batchTest('report')
end
-- Shared setup for an installation on a save without any Living Economy state.
-- The old test command still performs audits, but the normal game boot does not.
function M:activateFullMarket(live,source)
    local yes,why=self:enable()
    if not yes then return false,why end
    local s=self.state
    s.balanceEnabled=true; s.virtualEnabled=true; s.worldEnabled=true; s.eventsEnabled=true; s.chainsEnabled=true; s.forecastEnabled=true
    s.industryEnabled=true; s.linksEnabled=true; s.salesImpactEnabled=true; s.ledgerEnabled=true
    s.regionMode='auto'; s.regionScale=E.areaScale(g_currentMission.terrainSize) or s.regionScale
    self:calibrateWorld(); self:discoverRecipeLinks(); s.liveEnabled=live
    self:advanceClock(); self:refreshFactors(); self:refreshChart()
    log(source=='auto' and 'AUTO_START' or 'WORLD_TEST_START',s.month,'live='..tostring(live),'no forced live price shocks')
    return true
end
function M:batchTest(mode)
    if not self.state or self.failed then return T('LEMarket: nicht verfügbar') end
    local ok,result=pcall(W.selftest); log('WORLD_SELFTEST',ok and 'PASS' or 'FAIL',result)
    if not ok then self:exportDiagnostics(); return T('LEMarket: isolierter Test fehlgeschlagen; siehe Log') end
    if D and D.selftest then local uiOK,uiResult=pcall(D.selftest); log('UI_SELFTEST',uiOK and 'PASS' or 'FAIL',uiResult); if not uiOK then self:exportDiagnostics(); return T('LEMarket: Menüdaten-Test fehlgeschlagen; siehe Log') end end
    local auditOK,audit=pcall(W.audit); log('MARKET_AUDIT',auditOK and 'PASS' or 'FAIL',auditOK and #audit or audit); if not auditOK then self:exportDiagnostics(); return T('LEMarket: Prüfung fehlgeschlagen; siehe Log') end
    for _,r in ipairs(audit) do log('AUDIT_CASE',r.label,'changed='..r.changed,'baseline='..r.baseline) end
    local industryOK,industryAudit=pcall(W.industryAudit); log('INDUSTRY_AUDIT',industryOK and 'PASS' or 'FAIL',industryOK and #industryAudit or industryAudit)
    if not industryOK then self:exportDiagnostics(); return T('LEMarket: Industrieprüfung fehlgeschlagen; siehe Log') end
    for _,r in ipairs(industryAudit) do log('INDUSTRY_AUDIT_CASE',r.label,'changed='..r.changed,'baseline='..r.baseline) end
    local ledgerOK,ledgerAudit=pcall(W.ledgerAudit); log('LEDGER_AUDIT',ledgerOK and 'PASS' or 'FAIL',ledgerAudit)
    if not ledgerOK then self:exportDiagnostics(); return T('LEMarket: Warenbilanzprüfung fehlgeschlagen; siehe Log') end
    local policyOK,policyAudit=pcall(W.stockAudit); log('STOCK_POLICY_AUDIT',policyOK and 'PASS' or 'FAIL',policyAudit)
    if not policyOK then self:exportDiagnostics(); return T('LEMarket: Lagerprüfung fehlgeschlagen; siehe Bericht') end
    local farmOK,farmAudit=pcall(W.farmAudit); log('FARM_POLICY_AUDIT',farmOK and 'PASS' or 'FAIL',farmAudit)
    if not farmOK then self:exportDiagnostics(); return T('LEMarket: Hoflagerprüfung fehlgeschlagen; siehe Bericht') end
    local liveOK,liveAudit=pcall(L.audit);log('LIVE_INDUSTRY_AUDIT',liveOK and 'PASS' or 'FAIL',liveAudit);if not liveOK then self:exportDiagnostics();return T('LEMarket: Live-Prüfung fehlgeschlagen') end
    local forageOK,forageAudit=pcall(L.forageAudit);log('FORAGE_AUDIT',forageOK and 'PASS' or 'FAIL',forageAudit);if not forageOK then self:exportDiagnostics();return T('LEMarket: Futterprüfung fehlgeschlagen') end
    local stageOK,stageAudit=pcall(W.stageAudit); log('HARVEST_STAGE_AUDIT',stageOK and 'PASS' or 'FAIL',stageAudit)
    if not stageOK then self:exportDiagnostics(); return T('LEMarket: Erntephasenprüfung fehlgeschlagen; siehe Bericht') end
    local contractOK,contractAudit=pcall(C.audit);log('CONTRACT_AUDIT',contractOK and 'PASS' or 'FAIL',contractAudit);if not contractOK then self:exportDiagnostics();return T('LEMarket: Vertragsprüfung fehlgeschlagen') end
    local trackOK,trackAudit=pcall(D.trackingAudit); log('EVENT_TRACK_AUDIT',trackOK and 'PASS' or 'FAIL',trackAudit)
    if not trackOK then self:exportDiagnostics(); return T('LEMarket: Ereignisprüfung fehlgeschlagen; siehe Log') end
    if mode=='audit' then local yes=self:exportDiagnostics(); return yes and T('LEMarket: Prüfbericht exportiert') or T('LEMarket: isolierte Marktprüfung im Log') end
    if (mode=='start' or mode=='legacy') and not self.state.live then
        local yes,why=self:activateFullMarket(mode=='start','manual'); if not yes then log('BLOCKED',why); return T('LEMarket: blockiert') end
    end
    if D and self.uiArchive then D.capture(self.state,self.uiArchive); D.track(self.state,self.uiArchive) end
    self:advanceClock();self:watchSales()
    self:marketUICommand('status')
    self:worldReport()
    local checked,failures=0,0
    for name,g in pairs(self.state.goods) do
        if g.worldMonth>=0 and g.worldMonth==g.virtualMonth and g.virtualReferenceUsed>0 then
            checked=checked+1
            local tolerance=math.max(.25,(g.lastOpeningFarm+g.lastHarvest)*.000002)
            local invalidTrade
            if g.ledgerMonth==g.virtualMonth and g.tradeStock>=0 then
                local tol=math.max(.25,(g.tradeOpening+g.virtualSold+g.tradePlayer)*.000002)
                invalidTrade=math.abs(g.tradeOpening+g.virtualSold+g.tradePlayer+(g.tradeImports or 0)-g.virtualBought+(g.directConsumerUsed or 0)+(g.directIndustryUsed or 0)-g.tradeExport-g.tradeStock)>tol or math.abs(g.lastDesired-g.virtualBought-g.virtualUnmet)>tol or g.virtualSold>g.tradeOffer+tol or g.tradeStock<0
                if g.tradeTargetLitres>0 then invalidTrade=invalidTrade or g.tradeTargetLitres>g.tradeCapacityLitres+tol or g.tradeSafety>g.tradeTargetLitres+tol or g.tradeStock>g.tradeCapacityLitres+tol or g.tradeRestockFilled>g.tradeRestockOrder+tol or g.tradeRestockFilled>math.max(0,g.tradeStock-g.tradeOpening)+tol end
            else invalidTrade=math.abs(g.virtualStockDelta-(g.virtualSold-g.virtualBought)/(5*g.virtualReferenceUsed))>.00001 end
            if math.abs(g.lastOpeningFarm+g.lastHarvest-g.virtualSold-g.lastLoss-g.farmStock)>tolerance or invalidTrade then
                failures=failures+1; log('WORLD_LIVE_CHECK_FAIL',name)
            end
        end
    end
    log('WORLD_LIVE_CHECK',failures==0 and 'PASS' or 'FAIL','settledGoods='..checked,'failures='..failures)
    local rows,historyErrors=0,0
    for name,g in pairs(self.state.goods) do
        for _,q in ipairs(g.tradeHistory or {}) do
            rows=rows+1; local tol=math.max(.25,(q.opening+q.sold+q.player)*.000002)
            if math.abs(q.opening+q.sold+q.player-q.bought+(q.directConsumerUsed or 0)+(q.directIndustryUsed or 0)-q.exports-q.stock)>tol or math.abs(q.desired-q.bought-q.unmet)>tol or q.sold>q.offer+tol then
                historyErrors=historyErrors+1; log('TRADE_HISTORY_FAIL',name,q.month)
            end
        end
    end
    log('TRADE_HISTORY_CHECK',historyErrors==0 and 'PASS' or 'FAIL','rows='..rows,'failures='..historyErrors)
    if self.state.live then
        local l=self.state.live;local passed,reason=pcall(L.verify,self.state);log('LIVE_CHECK',passed and 'PASS' or 'FAIL','slot='..l.slot,reason)
        if l.forage then local a={};for _,n in ipairs(L.keys(l.forage.alloc)) do a[#a+1]=n..'='..string.format('%.3f',l.forage.alloc[n]) end;log('FORAGE_POOL','plannedGrassEquivalent='..l.forage.pool,'conversionLoss='..l.forage.loss,'allocation='..table.concat(a,',')) end
        for _,r in ipairs(l.routes) do local a={};for _,n in ipairs(L.keys(r.inputs)) do a[#a+1]=n..'='..string.format('%.3f',r.made*r.inputs[n]) end;log('RECIPE_SETTLEMENT',r.out,r.signature,'plan='..r.planned,'made='..r.made,'inputs='..table.concat(a,',')) end
        for _,n in ipairs(L.keys(self.state.industryRecipes)) do if not l.capacity[n] then local missing={};for _,r in ipairs(self.state.industryRecipes[n]) do for _,v in ipairs(r.inputs) do if not l.rows[v.name] then missing[v.name]=true end end end;log('RECIPE_NOT_QUANTITY',n,'missingSources='..table.concat(L.keys(missing),','),'reason='..(next(missing) and 'missing-input' or 'cycle-or-budget')) end end
        for _,n in ipairs(L.keys(l.rows)) do local c=W.cropFor(self.state,n);if c then log('CROP_WINDOW',n,'source='..(c.source or (W.crops[n] and 'pilot-model' or 'extended-model')),'harvestIn='..W.harvestDistance(self.state,n),'plannedHarvest='..l.rows[n].harvest,'nativeSow='..(self.nativePlanting and self.nativePlanting[n] and table.concat(self.nativePlanting[n],',') or 'fallback')) end end
        for _,n in ipairs(L.keys(l.rows)) do local q=l.rows[n];log('LIVE_REPORT',n,'stock='..q.stock,'farm='..q.farm,'production='..q.produced,'plan='..q.outputPlan,'industrialWanted='..q.inputWanted,'industrialUsed='..q.used,'consumer='..q.consumed,'player='..(q.player+q.pending),'unmet='..q.unmet,'pressure='..L.pressure(q)) end
    end
    for _,c in ipairs(C.init(self.state)) do log('CONTRACT_SUMMARY',c.id,c.good,c.station,c.status,'start='..C.start(c),'end='..c.deadline,'kind='..C.kind(c),'channel='..tostring(c.channel or 'local'),'amount='..c.amount,'delivered='..c.delivered,'nativePaid='..c.nativePaid,'shadowAdjustment='..c.shadowAdjustment,'financial='..tostring(c.financial),'held='..tostring(c.withheld),'settlement='..tostring(c.settlement),'penalty='..tostring(c.penalty),'technicalHold='..tostring(c.technicalHold)) end
    for key,r in pairs(self.state.contractRelations or {}) do log('CONTRACT_RELATION',key,r.score,r.success,r.failed) end
    for key,r in pairs(self.state.contractVirtual or {}) do log('CONTRACT_VIRTUAL',key,r.month,r.target,r.delivered,r.success,r.failed) end
    for _,c in ipairs(self:contractOffers()) do log('CONTRACT_WINDOW',c.good,c.station,C.kind(c),'buyer='..tostring(c.buyer),'route='..tostring(c.receiver),'channel='..tostring(c.channel or 'local'),'offer='..tostring(c.offerId),'acceptUntil='..tostring(c.acceptUntil),'start='..C.start(c),'end='..c.deadline,'amount='..c.amount,'size='..tostring(c.size),'stock='..tostring(c.stockAmount),'freeStock='..tostring(c.stockFree),'baseHa='..tostring(c.planBaseHa),'intensiveHa='..tostring(c.planIntensiveHa),'ownedHa='..tostring(c.ownedArea),'freeHa='..tostring(c.freeArea),'crisisThreshold='..tostring(c.crisisThreshold),'crisisCovered='..tostring(c.crisisCovered)) end
    local yes,why=self:exportDiagnostics(); return yes and T('Testbericht gespeichert: LivingEconomy_Testbericht.xml') or T('Testbericht in log.txt (Export nicht verfügbar: ')..tostring(why)..')' 
end
function M:chartRange(value)
    local n=tonumber(value)
    if n~=3 and n~=12 and n~=36 then return T('Verwendung: leMarketChart 3 | 12 | 36') end
    self.chartMonths=n; if self.marketFrame and self.marketFrame.ui then self.marketFrame.ui.range=n end; self:refreshChart()
    log('CHART_RANGE',n); return T('LEMarket: Zeitraum der Preishistorie geändert (nur diese Sitzung)')
end
function M:contractFarm()
    local m=g_currentMission;if not m or type(m.getFarmId)~='function' then return nil end
    local ok,id=pcall(m.getFarmId,m);if ok and E.valid(id) and id>0 and (not FarmManager or id~=FarmManager.SPECTATOR_FARM_ID) then return id end
end
-- Only read stores with verified player ownership. Unknown/missing
-- native APIs do not imply empty storage. Deduplicate shared objects.
function M:contractStock(farm)
    local mission=g_currentMission;local system=mission and mission.storageSystem
    local stocks,seen,recognized={},{},0
    local function add(storage,owner)
        if type(storage)~='table' or seen[storage] then return end
        local own=safeCall(storage,'getOwnerFarmId') or storage.ownerFarmId or owner
        if own~=farm or not E.valid(own) then return end
        local levels=storage.fillLevels
        if type(levels)~='table' then return end
        seen[storage]=true;recognized=recognized+1
        for id,level in pairs(levels) do
            local name=self.ids[id]
            if name and E.valid(level) and level>=0 then stocks[name]=(stocks[name] or 0)+level end
        end
        -- A supported empty fill type is known empty in this storage, not
        -- evidence about loose bales or unrecognized other stores.
        for id,yes in pairs(storage.fillTypes or storage.supportedFillTypes or {}) do
            if yes==true and self.ids[id] and stocks[self.ids[id]]==nil then stocks[self.ids[id]]=0 end
        end
    end
    for k,v in pairs(system and system.storages or {}) do add(type(v)=='table' and v or type(k)=='table' and k) end
    local places=mission and mission.placeableSystem and mission.placeableSystem.placeables
    for _,p in pairs(places or {}) do if type(p)=='table' then
        local own=safeCall(p,'getOwnerFarmId') or p.ownerFarmId
        for _,st in pairs(p.spec_silo and p.spec_silo.storages or {}) do add(st,own) end
        local point=p.spec_productionPoint and p.spec_productionPoint.productionPoint
        if point then add(point.storage,own) end
    end end
    local pm=mission and mission.productionChainManager or g_productionChainManager
    for _,point in pairs(pm and pm.productionPoints or {}) do if type(point)=='table' then
        local own=safeCall(point,'getOwnerFarmId') or point.ownerFarmId
        add(point.storage,own)
    end end
    return recognized>0 and stocks or nil
end
function M:farmSnapshot()
    local farm=self:contractFarm();if not farm then return {},{},nil end
    if not self.farmSnapshotAt or self.farmSnapshotAt~=self.uiRevision then
        self.farmSnapshotAt=self.uiRevision;self.farmSurvey=self:surveyFields(true);self.farmStocks=self:contractStock(farm)
    end
    return LEFarmEconomy.plan(self.state,farm,self.farmSurvey,self.farmStocks),self.farmSurvey,farm
end
function M:contractOffers(forceSurvey,background)
    local farm=self:contractFarm();local state=self.state;local rev=tostring(state.month)..':'..tostring(state.live and state.live.slot)..':'..tostring(self.contractPriceRevision or 0)
    -- Farmland purchases/sales within a month change player capacity. Refresh
    -- read-only acreage on demand, at most every five seconds while viewing
    -- offers, plus immediately before UI acceptance. No forecast recalculation.
    if not background and farm and (forceSurvey or (self.contractSurveyElapsed or 5000)>=5000) then
        local old=self.fieldSurvey
        local survey=(g_fieldManager or g_farmlandManager) and self:surveyFields(true) or old or {farmAreas={},farms={}};self.contractSurveyElapsed=0
        local function area(v) return v and v.farmAreas and v.farmAreas[farm] end
        local changed=not old or area(old)~=area(survey)
        if not changed and area(survey)==nil then
            local a,b=old.farms[farm] or {},survey.farms[farm] or {}
            for n,v in pairs(a) do if b[n]~=v then changed=true;break end end
            if not changed then for n,v in pairs(b) do if a[n]~=v then changed=true;break end end end
        end
        if changed then self.contractOfferCache=nil end
        self.contractStockCache=self:contractStock(farm);self.contractOfferCache=nil
    end
    if forceSurvey then self.contractStockCache=self:contractStock(farm);self.contractOfferCache=nil end
    if not self.contractOfferCache or self.contractOfferCache.rev~=rev or self.contractOfferCache.farm~=farm then
        local projection;if state.live and state.worldSeed and state.goods then
            if (not state.contractBoard or state.contractBoard.epoch~=state.month) and (not self.contractProjectionCache or self.contractProjectionCache.rev~=state.month) then local ok,result=pcall(W.contractProjection,state);if not ok then log('CONTRACT_FORECAST_FALLBACK',result) end;self.contractProjectionCache={rev=state.month,rows=ok and result or nil} end
            projection=self.contractProjectionCache and self.contractProjectionCache.rev==state.month and self.contractProjectionCache.rows or nil
        end
        local survey=self.fieldSurvey
        local context
        if survey then
            local straw,sum=0,0;for _,y in pairs(survey.strawYields or {}) do if E.valid(y) and y>0 then straw=straw+y;sum=sum+1 end end
            context={ownedArea=survey.farmAreas and survey.farmAreas[farm],yields=survey.yields,harvest=survey.harvest,sow=survey.sow,strawYield=sum>0 and straw/sum or nil}
        end
        self.contractOfferCache={rev=rev,farm=farm,rows=C.board.offers(state,stations(),self.ids,farm,projection,survey and survey.farms[farm],context,self.contractStockCache)}
    end
    return self.contractOfferCache.rows
end
-- Only player-controlled dischargeToObject calls can become contracts.
function M:clearContractArm()
    restore(self.contractSourceHook);self.contractSourceHook=nil;self.contractSource=nil;self.contractArm=nil
end
function M:contractVehicle()
    if not g_localPlayer or type(g_localPlayer.getCurrentVehicle)~='function' then return nil end
    local v=g_localPlayer:getCurrentVehicle(); if v and type(v.getSelectedVehicle)=='function' then return v:getSelectedVehicle() or v end;return v
end
function M:syncContractSource()
    local v=self:contractVehicle()
    if self.contractSourceHook and self.contractSourceHook.obj==v and v.dischargeToObject==self.contractSourceHook.wrapper then return end
    self:clearContractArm()
    if not v or type(v.dischargeToObject)~='function' then return end
    local previous=rawget(v,'dischargeToObject');local original=v.dischargeToObject
    local wrapper=function(obj,...)
        local old=M.contractSource;M.contractSource=obj
        local result=pack(pcall(original,obj,...));M.contractSource=old
        if not result[1] then error(result[2],0) end
        return unpackValues(result,2,result.n)
    end
    self.contractSourceHook={obj=v,key='dischargeToObject',previous=previous,wrapper=wrapper};v.dischargeToObject=wrapper
end
-- Train exports are confirmed by the native placeable, not by the
-- currently selected vehicle. The only allowed scope is the actual native
-- sellGoods call, bound to its destination, rental farm and loaded fill types.
-- No sales are synthesized here; the native station still owns the transaction.
function M:contractTrainScope(obj)
    local spec=obj.spec_trainSystem
    local mission=g_currentMission
    if not self.state or not self.state.enabled or not self.state.live or self.state.contractAuto==false or self.failed or self.contractTrainSource or not mission or mission.isServer==false or obj.isServer==false or type(spec)~='table' or spec.isRented~=true or spec.rentFarmId~=self:contractFarm() or not E.valid(spec.rentFarmId) or spec.rentFarmId<=0 or type(spec.sellingStation)~='table' or type(spec.railroadVehicles)~='table' or not ToolType or ToolType.UNDEFINED==nil then return nil end
    local st=spec.sellingStation
    local h=self.contractHooks and self.contractHooks[st]
    if not h or st[h.key]~=h.wrapper then return nil end
    local scope={station=st,farm=spec.rentFarmId,remaining={}}
    for _,v in ipairs(spec.railroadVehicles) do
        if type(v.getFillUnits)=='function' then
            for _,u in ipairs(v:getFillUnits() or {}) do
                if E.valid(u.fillLevel) and u.fillLevel>0 and E.valid(u.fillType) and self.ids[u.fillType] then
                    scope.remaining[u.fillType]=(scope.remaining[u.fillType] or 0)+u.fillLevel
                end
            end
        end
    end
    return scope
end
function M:syncContractTrains()
    self.contractTrainHooks=self.contractTrainHooks or {}
    local mission=g_currentMission
    local places=mission and mission.placeableSystem and mission.placeableSystem.placeables
    if type(places)~='table' then return end
    local seen={}
    for k,v in pairs(places) do
        local p=type(v)=='table' and v or type(k)=='table' and k
        if p and not seen[p] and type(p.spec_trainSystem)=='table' and type(p.sellGoods)=='function' then
            seen[p]=true
            if not self.contractTrainHooks[p] then
                local original=p.sellGoods;local previous=rawget(p,'sellGoods')
                local wrapper=function(obj,...)
                    local old=M.contractTrainSource
                    local ok,scope=pcall(M.contractTrainScope,M,obj)
                    -- Never leak the outer scope into a nested native/mod call.
                    M.contractTrainSource=ok and scope or nil
                    local r=pack(pcall(original,obj,...));M.contractTrainSource=old
                    if not r[1] then error(r[2],0) end
                    return unpackValues(r,2,r.n)
                end
                self.contractTrainHooks[p]={obj=p,key='sellGoods',previous=previous,wrapper=wrapper};p.sellGoods=wrapper
                log('CONTRACT_TRAIN_HOOK',C.stationName(type(p.spec_trainSystem.sellingStation)=='table' and p.spec_trainSystem.sellingStation or {}) or '?')
            end
        end
    end
    for p,h in pairs(self.contractTrainHooks) do if not seen[p] then restore(h);self.contractTrainHooks[p]=nil end end
end
-- Only a native mission which could consume this specific sale has priority.
-- FS25 mission.type.name, sellingStation and fillTypeIndex are used by native
-- contract extensions too. Unknown active delivery paths remain fail-open for
-- native gameplay (no Living Economy diversion). Never change mission state.
local fieldOnlyMission={plowmission=true,sowmission=true,fertilizemission=true,
    herbicidemission=true,spraymission=true,limemission=true,cultivatemission=true,
    weedingmission=true,weedmission=true,mulchermission=true,rollermission=true,
    mulchingmission=true,rollingmission=true}
local function missionTypeName(m)
    local n=type(m.type)=='table' and m.type.name or nil
    return type(n)=='string' and n or 'unknown'
end
local function activeMission(m)
    if type(m.getIsRunning)=='function' then
        local running=m:getIsRunning()
        if running==true or running==false then return running end
    end
    if type(m.getWasStarted)=='function' then return m:getWasStarted()~=false end
    return true
end
function M:contractMissionClear(farm,obj,id)
    local manager=g_missionManager
    if not manager then return false,'mission-api-unavailable' end
    local ok,clear,reason,watched=pcall(function()
        local missions
        if type(manager.getMissions)=='function' then
            local success,rows=pcall(manager.getMissions,manager)
            if success and type(rows)=='table' then missions=rows end
        end
        if not missions and type(manager.missions)=='table' then missions=manager.missions end
        if not missions then return false,'mission-list-unavailable' end
        local watch={}
        for _,m in pairs(missions) do
            if m.farmId==farm and activeMission(m) then
                local name=missionTypeName(m)
                local station=m.sellingStation or m.sellPoint
                local fill=m.fillTypeIndex or m.fillType
                local stationKnown=type(station)=='table' and (station.isSellingPoint==true or type(station.addFillLevelFromTool)=='function' or station==obj)
                local fillKnown=E.valid(fill) and fill>0
                -- If a mod adds delivery fields to a nominal fieldwork mission,
                -- those fields override the name-based fieldwork exemption.
                local fieldOnly=fieldOnlyMission[name:lower()] and station==nil and m.expectedLiters==nil and m.depositedLiters==nil
                if not fieldOnly then
                    if stationKnown and station~=obj then
                        -- Another station cannot consume this sale.
                    elseif fillKnown and fill~=id then
                        -- Another product cannot consume this sale. Runtime
                        -- deposit-counter check below also catches mod aliases.
                    else
                        return false,(stationKnown and fillKnown and 'matching-delivery:' or 'uncertain-delivery:')..name
                    end
                end
                if E.valid(m.depositedLiters) then watch[#watch+1]={mission=m,before=m.depositedLiters} end
            end
        end
        return true,'clear',watch
    end)
    if not ok then return false,'mission-query-error' end
    return clear,reason,watched
end
function M:contractMissionFeedback(farm,obj,id,reason)
    local n=C.stationName(obj) or '?';local good=self.ids[id] or tostring(id)
    local tag=tostring(self.state.month)..':'..farm..':'..n..':'..good..':'..reason
    self.contractMissionNotice=self.contractMissionNotice or {}
    self.contractLastFailure={farm=farm,station=n,good=good,text=T('Keine Vertragszuordnung: ')..(reason:find('matching-delivery:',1,true)==1 and T('LS25-Lieferauftrag hat Vorrang.') or T('Auftragszuordnung nicht sicher.'))}
    if self.contractMissionNotice[tag] then return end
    self.contractMissionNotice[tag]=true
    log('CONTRACT_MISSION_BYPASS',farm,n,good,reason)
    local mission=g_currentMission
    if mission and mission.addIngameNotification and FSBaseMission then
        local kind=FSBaseMission.INGAME_NOTIFICATION_INFO or FSBaseMission.INGAME_NOTIFICATION_OK
        if kind then pcall(mission.addIngameNotification,mission,kind,'Living Economy: '..self.contractLastFailure.text) end
    end
end
function M:contractBook(amount,farm)
    local mission=g_currentMission;local kind=MoneyType and (MoneyType.MISSIONS or MoneyType.SOLD_PRODUCTS or MoneyType.HARVEST_INCOME)
    if not mission or type(mission.addMoney)~='function' or not kind or farm~=self:contractFarm() or mission.isServer==false then return false end
    if amount~=0 then mission:addMoney(amount,farm,kind,true,true) end
    return true
end
function M:contractSettlement(c)
    if not c or c.farm~=self:contractFarm() or not C.invoice(c) then return T('Keine offene Abrechnung') end
    local mission=g_currentMission;if not mission or mission.isServer==false or type(mission.addMoney)~='function' or not MoneyType or not (MoneyType.MISSIONS or MoneyType.SOLD_PRODUCTS or MoneyType.HARVEST_INCOME) then return T('Geldschnittstelle nicht verfügbar') end
    if C.settle(self.state,c,function(net,farm)return self:contractBook(net,farm) end) then
        log('CONTRACT_SETTLED',c.id,c.good,'net='..c.settlement,'penalty='..c.penalty,'held='..c.withheld);self.contractOfferCache=nil
        return T('Abgerechnet: ')..Locale.money(c.settlement,2)..T(' (Strafe ')..Locale.money(c.penalty,2)..')'
    end
    log('CONTRACT_SETTLEMENT_UNCERTAIN',c.id);return T('Abrechnung nicht bestätigt – Diagnose exportieren')
end
-- Use the game's existing navigation target. Never create an approximate
-- point or change the station, transaction or saved contract data.
local function markerCall(obj,key,...)
    if type(obj)=='table' and type(obj[key])=='function' then
        local ok,value=pcall(obj[key],obj,...);if ok then return value end
    end
end
local function validHotspot(h)
    if type(h)~='table' or type(h.getWorldPosition)~='function' then return false end
    local ok,x,z=pcall(h.getWorldPosition,h)
    return ok and E.valid(x) and E.valid(z)
end
local function stationHotspot(st)
    local direct=markerCall(st,'getHotspot') or markerCall(st,'getMapHotspot') or st.mapHotspot
    if validHotspot(direct) then return direct end
    local owner=st.owningPlaceable
    if type(owner)~='table' then return nil end
    local found,seen={},{}
    local function add(h) if validHotspot(h) and not seen[h] then seen[h]=true;found[#found+1]=h end end
    local function addAll(t) if type(t)=='table' then for _,h in pairs(t) do add(h) end end end
    addAll(owner.mapHotspots);addAll(owner.spec_hotspots and owner.spec_hotspots.mapHotspots)
    addAll(markerCall(owner,'getMapHotspots'))
    add(markerCall(owner,'getHotspot'));add(owner.mapHotspot)
    if #found==1 then return found[1] end
    -- Some factories have separate loading and unloading symbols.
    local unloading=PlaceableHotspot and PlaceableHotspot.TYPE and PlaceableHotspot.TYPE.UNLOADING
    if unloading~=nil then
        local candidate
        for _,h in ipairs(found) do
            if (markerCall(h,'getPlaceableType') or h.placeableType)==unloading then
                if candidate then return nil end;candidate=h
            end
        end
        return candidate
    end
end
function M:contractMapIsMarked(c)
    local r=self.contractMapTarget;local mission=g_currentMission
    return c and r and r.station==c.station and mission and mission.currentMapTargetHotspot==r.hotspot or false
end
function M:contractMapMark(c,toggle)
    local mission=g_currentMission
    local name=c and c.station
    local function fail(reason,message)
        log('CONTRACT_MAP_UNAVAILABLE',name or '?',reason);return false,message
    end
    if type(name)~='string' or not mission or type(mission.setMapTargetHotspot)~='function' then
        return fail('api',T('Kartenmarkierung nicht verfügbar'))
    end
    if toggle and self:contractMapIsMarked(c) then
        local ok=pcall(mission.setMapTargetHotspot,mission,nil)
        if ok and mission.currentMapTargetHotspot==nil then self.contractMapTarget=nil;log('CONTRACT_MAP_CLEAR',name);return true,T('Markierung entfernt') end
        return fail('clear',T('Markierung konnte nicht entfernt werden'))
    end
    local ok,h,why=pcall(function()
        local selected
        for _,st in ipairs(stations()) do
            if C.stationName(st)==name then
                if selected then return nil,'ambiguous station' end
                selected=st
            end
        end
        if not selected then return nil,'station missing' end
        return stationHotspot(selected),'missing or ambiguous hotspot'
    end)
    if not ok or not h then return fail(ok and why or 'lookup error',T('Kein eindeutiger Kartenpunkt für diese Annahmestelle')) end
    if mission.currentMapTargetHotspot~=h then
        local applied=pcall(mission.setMapTargetHotspot,mission,h)
        if not applied or mission.currentMapTargetHotspot~=h then return fail('set',T('Kartenmarkierung nicht bestätigt')) end
    end
    self.contractMapTarget={station=name,hotspot=h}
    log('CONTRACT_MAP_MARK',name,c.good or '?');return true,T('Kartenmarkierung gesetzt: ')..name
end
function M:contractCommand(mode,id)
    if not self.state or self.failed or not self.state.enabled then return T('Markt nicht aktiv') end
    local s=self.state;C.expire(s);local c=C.find(s,tonumber(id));local own=c and c.farm==self:contractFarm()
    if mode=='accept' then local o=self:contractOffers()[tonumber(id) or 0]; c=C.accept(s,o);if c then self.contractOfferCache=nil;self.contractSelected=c.id;self:syncContractProbe();log('CONTRACT_ACCEPT',c.id,c.good,c.station,c.amount,c.price,c.farm);local marked=self:contractMapMark(c,false);return marked and T('Vertrag angenommen – Kartenmarkierung gesetzt') or T('Vertrag angenommen – kein Kartenpunkt verfügbar') end
    elseif mode=='priority' and own and c.status=='active' then if s.contractPriority==c.id then s.contractPriority=nil else s.contractPriority=c.id end;return s.contractPriority and T('Lieferprioritaet gesetzt') or T('Lieferprioritaet entfernt')
    elseif mode=='settle' and own then return self:contractSettlement(c)
    elseif mode=='cancel' and own and c.status=='active' and c.financial==1 then c.status='cancelled';return self:contractSettlement(c)
    elseif mode=='toggle' or mode=='off' or mode=='on' then s.contractAuto=mode=='on' or (mode=='toggle' and s.contractAuto==false);return s.contractAuto and T('Automatische Vertragslieferung an') or T('Freier Verkauf aktiv')
    elseif mode=='key' or mode=='arm' then return T('Normales Abladen mit I verwenden')
    elseif mode=='probe' then self:syncContractProbe();log('CONTRACT_PROBE_STATUS','auto='..tostring(s.contractAuto~=false),#self:contractOffers());return T('Diagnose im Bericht')
    end;return T('Keine passende Aktion / kein Angebot')
end
local function validCounter(v) return E.valid(v) and v>=0 end
function M:contractCandidates(obj,farm,id,toolType,litres)
    local s=self.state;local mission=g_currentMission
    if not s or not s.enabled or s.contractAuto==false or self.failed or not s.live or month()~=s.month or farm~=self:contractFarm() or not mission or mission.isServer==false or not MoneyType or type(mission.addMoney)~='function' or self.contractMoneyScope then return nil end
    local n=C.stationName(obj);if not n or not self.ids[id] then return nil end
    local list=C.match(s,farm,n,self.ids[id]);if #list==0 then return nil end
    local v=self.contractSource;local verified=false
    local train=self.contractTrainSource
    if train then
        -- Scope mismatch is never treated as another kind of player delivery.
        if train.station~=obj or train.farm~=farm or not ToolType or toolType~=ToolType.UNDEFINED or not E.valid(litres) or litres<=0 or litres>(train.remaining[id] or 0)+.001 then return nil end
        verified=true
    end
    if ToolType and ToolType.BALE~=nil and toolType==ToolType.BALE then verified=true end
    if self.contractPalletSource and self.contractPalletSource.target==obj then verified=true end
    if not verified and v and v==self:contractVehicle() then
        local ok,match=pcall(function()
            local node=v:getCurrentDischargeNode();local target=v:getDischargeTargetObject(node)
            return target and (target.target or target)==obj and v:getDischargeFillType(node)==id and v:getDischargeState()==Dischargeable.DISCHARGE_STATE_OBJECT
        end);verified=ok and match
    end
    if not verified then return nil end
    if obj.hideFromPricesMenu or (E.valid(obj.ownerFarmId) and obj.ownerFarmId>0 and (not AccessHandler or obj.ownerFarmId~=AccessHandler.EVERYONE)) then return nil end
    local count=0;for _,st in ipairs(stations()) do if C.stationName(st)==n then count=count+1 end end
    if count~=1 then return nil end
    local clear,reason,watched=self:contractMissionClear(farm,obj,id)
    if not clear then self:contractMissionFeedback(farm,obj,id,reason);return nil end
    local failure=self.contractLastFailure;if failure and failure.farm==farm and failure.station==n and failure.good==self.ids[id] then self.contractLastFailure=nil end
    return list,watched
end
-- Delay native sale money only during a verified station call. All other
-- calls remain native. Validate received/paid counters against actual money;
-- on unknown engine paths replay the full native amount and count no contract.
function M:contractSale(original,obj,farm,litres,id,...)
    local ok,list,watched=pcall(self.contractCandidates,self,obj,farm,id,select(2,...),litres)
    local train=self.contractTrainSource
    if train and obj==train.station and farm==train.farm and ToolType and select(2,...)==ToolType.UNDEFINED and E.valid(litres) and litres>0 and train.remaining[id] then
        train.remaining[id]=math.max(0,train.remaining[id]-litres)
    end
    if not ok or not list or not E.valid(litres) or litres<=0 then return original(obj,farm,litres,id,...) end
    local beforeR=type(obj.totalReceived)=='table' and obj.totalReceived[id];local beforeP=type(obj.totalPaid)=='table' and obj.totalPaid[id]
    if not validCounter(beforeR) or not validCounter(beforeP) then return original(obj,farm,litres,id,...) end
    local mission=g_currentMission;local prev=rawget(mission,'addMoney');local money=mission.addMoney;local calls={};local unexpected=false
    local wrapper=function(target,amount,payer,kind,...)
        if target==mission and payer==farm and E.valid(amount) then calls[#calls+1]={amount=amount,kind=kind,args=pack(...)};return end
        unexpected=true;return money(target,amount,payer,kind,...)
    end
    self.contractMoneyScope=true;mission.addMoney=wrapper
    local result=pack(pcall(original,obj,farm,litres,id,...));mission.addMoney=prev;self.contractMoneyScope=nil
    local afterR=type(obj.totalReceived)=='table' and obj.totalReceived[id];local afterP=type(obj.totalPaid)=='table' and obj.totalPaid[id]
    local dr=validCounter(afterR) and afterR-beforeR or 0;local dp=validCounter(afterP) and afterP-beforeP or 0
    local total,base=0,0;for _,c in ipairs(calls) do total=total+c.amount;if c.kind~=nil and (c.kind==MoneyType.SOLD_PRODUCTS or c.kind==MoneyType.HARVEST_INCOME or (obj.moneyChangeType~=nil and c.kind==obj.moneyChangeType)) then base=base+c.amount elseif not (g_modIsLoaded and g_modIsLoaded.FS25_precisionFarming) then unexpected=true end end
    local plan,used={},0
    local missionConsumed=false
    for _,w in ipairs(watched or {}) do
        local after=w.mission.depositedLiters
        if not E.valid(after) or math.abs(after-w.before)>.00001 then missionConsumed=true;break end
    end
    if missionConsumed then self:contractMissionFeedback(farm,obj,id,'native-deposit-changed') end
    if not missionConsumed and result[1] and E.valid(result[2]) and dr>0 and dp>0 and math.abs(result[2]-dr)<.01 and math.abs(base-dp)<=math.max(.02,dp*.0001) and total>0 and not unexpected then plan,used=C.deliveryPlan(list,dr,self.state.month) end
    local ratio=used>0 and used/dr or 0
    for _,c in ipairs(calls) do local pay=c.amount*(1-ratio);if math.abs(pay)>1e-10 then money(mission,pay,farm,c.kind,unpackValues(c.args,1,c.args.n)) end end
    if used>0 then
        local direct,paid=0,0
        for _,item in ipairs(plan) do
            local c=item.c
            if c.receiver=='consumer' or c.receiver=='industry' then
                local value=dp*item.used/dr
                if E.recordDirectSale(self.state,self.ids[id],item.used,value,c.receiver) then
                    direct=direct+item.used;paid=paid+value
                    log('DIRECT_DELIVERY',c.buyer or c.station,c.receiver,self.ids[id],item.used)
                end
            end
        end
        if direct>0 then
            self.contractDirectExcluded=self.contractDirectExcluded or {};local byStation=self.contractDirectExcluded[obj] or {};self.contractDirectExcluded[obj]=byStation
            local ex=byStation[id] or {litres=0,paid=0};ex.litres=ex.litres+direct;ex.paid=ex.paid+paid;byStation[id]=ex
        end
        C.commitDelivery(plan,used,total*ratio);self.contractOfferCache=nil;self.contractProbeCount=(self.contractProbeCount or 0)+1; if self.contractProbeCount<=200 or self.contractProbeCount%100==0 or plan[#plan].c.status=='completed' then log('CONTRACT_DELIVERY',self.ids[id],C.stationName(obj),'litres='..dr,'contract='..used,'surplus='..(dr-used),'held='..(total*ratio),'paid='..(total*(1-ratio)),train and 'source=train' or 'source=unload') end
        for _,item in ipairs(plan) do if item.c.status=='completed' and mission.addIngameNotification and FSBaseMission and FSBaseMission.INGAME_NOTIFICATION_INFO then pcall(mission.addIngameNotification,mission,FSBaseMission.INGAME_NOTIFICATION_INFO,T('Living Economy: Vertrag vollständig – im Agrarmarkt abrechnen')) end end
    elseif dr>0 and not missionConsumed then for _,c in ipairs(list) do c.technicalHold=1 end;self.contractFallbackCount=(self.contractFallbackCount or 0)+1;if self.contractFallbackCount<=30 or self.contractFallbackCount%100==0 then log('CONTRACT_NATIVE_FALLBACK',self.ids[id],'received='..dr,'counterPaid='..dp,'capturedBase='..base,'capturedTotal='..total) end end
    if not result[1] then error(result[2],0) end;return unpackValues(result,2,result.n)
end
function M:syncContractProbe()
    if not self.state or not self.state.enabled then return end
    self.contractHooks=self.contractHooks or {}
    for _,st in ipairs(stations()) do
        local k='addFillLevelFromTool';if type(st[k])=='function' and not self.contractHooks[st] then
            local original=st[k];local prev=rawget(st,k)
            local w=function(obj,farm,litres,id,...)return M:contractSale(original,obj,farm,litres,id,...) end
            self.contractHooks[st]={obj=st,key=k,previous=prev,wrapper=w};st[k]=w
        end
        self.contractPalletHooks=self.contractPalletHooks or {}
        for _,trigger in pairs(st.unloadTriggers or {}) do
            if type(trigger)=='table' and trigger.target==st and type(trigger.unloadPallets)=='function' and not self.contractPalletHooks[trigger] then
                local original=trigger.unloadPallets;local prev=rawget(trigger,'unloadPallets')
                local w=function(obj,...)
                    local old=M.contractPalletSource;M.contractPalletSource=obj;local r=pack(pcall(original,obj,...));M.contractPalletSource=old
                    if not r[1] then error(r[2],0) end;return unpackValues(r,2,r.n)
                end
                self.contractPalletHooks[trigger]={obj=trigger,key='unloadPallets',previous=prev,wrapper=w};trigger.unloadPallets=w;log('CONTRACT_PALLET_HOOK',C.stationName(st))
            end
        end
    end;self:syncContractTrains();self:syncContractSource()
end
function M:clearContractProbe()
    for _,h in pairs(self.contractTrainHooks or {}) do restore(h) end;self.contractTrainHooks={};self.contractTrainSource=nil
    for _,h in pairs(self.contractPalletHooks or {}) do restore(h) end;self.contractPalletHooks={};self.contractPalletSource=nil
    for _,h in pairs(self.contractHooks or {}) do restore(h) end;self.contractHooks={};self:clearContractArm();self.contractSelected=nil
    if self.contractBinding and g_inputBinding and g_inputBinding.removeActionEvent then pcall(g_inputBinding.removeActionEvent,g_inputBinding,self.contractBinding) end;self.contractBinding=nil;self.contractBindingContext=nil;self.contractLastFailure=nil;self.contractProbeEnabled=false;self.contractOfferCache=nil
end
function M:loadMap()
    diag.lines={}; diag.dropped=0;self.compatibilitySignature=nil;self.liveCatalogSig=nil;self.contractHooks={};self.contractPalletHooks={};self.contractPalletSource=nil;self.contractTrainHooks={};self.contractTrainSource=nil;self.contractArm=nil;self.contractSourceHook=nil;self.contractSource=nil;self.contractSelected=nil;self.contractMapTarget=nil;self.contractBinding=nil;self.contractBindingContext=nil;self.contractLastFailure=nil;self.contractMissionNotice={};self.contractProbeEnabled=false;self.contractOfferCache=nil;self.contractProbeCount=0;self.fieldSurvey=nil;self.contractProjectionCache=nil
    self.uiRevision=0;self.asyncForecast=type(coroutine)=='table' and type(coroutine.create)=='function'; self.uiArchive=D and D.new() or nil; self.marketPageReady=false; self.marketFrame=nil; self.priceMouseHook=nil; self.priceHits=nil; self.priceForecastHidden=false
    self.marketModeSig=nil;self.liveCatalogSig=nil;self.contractDirectExcluded={};self.contractStockCache=nil;self.contractBoardError=nil;self.contractSurveyElapsed=5000;self.startWait=nil;self.chartMonths=12; self.active=true; self.elapsed=0; self.ready=false; self.failed=false; self.state=nil; self.ids={}; self.activeNames={}; self.stationHooks={}; self.visual=nil; self.lastChart=nil; self.drawFailed=false; self.nativeHistoryDepth=nil; self.seasonScope=nil; self.seasonSeen={}; self.factors={}; self.quotes={}; self.quoteCounts={}; self.catalogCount=nil; self.catalogElapsed=0; self.salesCounters={}
    self.commands={{'leMarket','cmd'},{'leMarketHistory','history'},{'leMarketShock','shock'},{'leMarketSeason','season'},{'leMarketInspect','inspect'},{'leMarketBalance','balance'},{'leMarketSales','sales'},{'leMarketVirtual','virtual'},{'leMarketRegion','region'},{'leMarketLinks','links'},{'leMarketWorld','world'},{'leMarketTest','batchTest'},{'leMarketChart','chartRange'},{'leMarketUI','marketUICommand'},{'leMarketExport','exportCommand'},{'leMarketContracts','contractCommand'}}
    for _,c in ipairs(self.commands) do addConsoleCommand(c[1],'Living Economy',c[2],self) end
    log('LOAD',VERSION,'automatic first activation; persisted settings respected')
end
function M:advanceClock()
    local s=self.state;if not s or self.failed then return end
    local now=month(); if not now then return end
    if now~=s.month then
        if now<s.month then error('game month moved backwards') end
        if L.enabled(s) then
            while s.month<now do
                local l=s.live or L.begin(s);local old=s.month;local planned=C.virtualPlan(s,l)
                local before=s.business or {}
                assert(E.advance(s,old+1));C.closeVirtual(s,l,planned,old)
                for _,out in ipairs(L.keys(s.business or {}))do local b=s.business[out];local prev=before[out]
                    local announced=b.foundedAt and not (prev and prev.foundedAt)
                    local opened=b.foundedAt and b.foundedAt==s.month
                    if announced or opened then
                        local name=C.foundedName(s,out);log(announced and 'BUSINESS_FOUNDATION_PLANNED' or 'BUSINESS_FOUNDATION_OPEN',out,name,b.foundedAt)
                        local mission=g_currentMission
                        if mission and mission.addIngameNotification and FSBaseMission and FSBaseMission.INGAME_NOTIFICATION_INFO then
                            local prefix=announced and (Locale.isGerman() and 'Neugründung angekündigt: ' or 'New business announced: ') or (Locale.isGerman() and 'Neuer Betrieb eröffnet: ' or 'New business opened: ')
                            pcall(mission.addIngameNotification,mission,FSBaseMission.INGAME_NOTIFICATION_INFO,'Living Economy: '..prefix..Locale.buyer(name,D.title)..' · '..D.date(b.foundedAt))
                        end
                    end
                end
                log('LIVE_MONTH_CLOSED',old,'slots=12','goods='..#L.keys(l.rows),'recipes='..#l.routes)
                if s.month==now then self:calibrateWorld() end
            end
        else assert(E.advance(s,now),'invalid month jump') end
        if s.chainsEnabled then self:discoverRecipeLinks() end
        self:refreshFactors()
        if s.enabled then self:discover();self:refreshFactors();self:syncStations();self:sample();self:refreshChart() end
        if D and self.uiArchive then D.capture(s,self.uiArchive);D.track(s,self.uiArchive) end
        self.contractMissionNotice={};self.contractLastFailure=nil;log('MONTH',now,s.enabled);self:cmd('status');if s.worldEnabled then self:worldReport(s.liveEnabled) end
    end
    if L.enabled(s) then
        if not s.live and not self.fieldSurvey then self:calibrateWorld() end
        local fresh=not s.live;local l=s.live or L.begin(s);local target=math.min(11,math.floor(hourSlot()/60))
        local old=l.slot
        if target>=old then L.progress(s,target) else log('LIVE_CLOCK_BACKWARD',s.month,target,old) end
        if fresh then
            -- Migration mid-period: old un-timestamped sales enter at activation, not historical slots.
            for n,q in pairs(l.rows) do q.pending=q.pending+(s.goods[n].pendingSales or 0) end
            log('LIVE_MONTH_OPEN',s.month,'goods='..#L.keys(l.rows),'recipes='..#l.routes,'slot='..l.slot,'profile='..tostring(s.liveProfile))
            local sig=L.signature(l);local catalog={};for _,r in ipairs(l.routes) do catalog[#catalog+1]=r.out..':'..r.signature end;local catalogSig=E.hash(table.concat(catalog,'|'),38471)
            if self.liveCatalogSig~=catalogSig or self.marketModeSig~=E.hash(table.concat(L.keys(l.rows),'|')..':'..tostring(s.liveProfile),38471) then
                self.liveCatalogSig=catalogSig;self.marketModeSig=E.hash(table.concat(L.keys(l.rows),'|')..':'..tostring(s.liveProfile),38471)
                for _,r in ipairs(l.routes) do log('LIVE_RECIPE',r.out,r.signature,'regionalCapacity='..r.capacity) end
                self:marketCoverage()
            end
        end
        C.virtualPlan(s,l)
        if fresh or l.slot~=old then
            L.verify(s); self:refreshFactors()
            if fresh and D and self.uiArchive and D.captureLive(s,self.uiArchive) then D.track(s,self.uiArchive) end
            log('LIVE_SLOT',s.month,'elapsed='..l.slot,'hour='..hourSlot(),'goods='..#L.keys(l.rows))
            for _,n in ipairs({'WHEAT','FLOUR','BREAD','GOATMILK','SILAGE'}) do local q=l.rows[n];if q then log('LIVE_GOOD',n,'stock='..q.stock,'farm='..q.farm,'made='..q.produced,'used='..q.used,'player='..(q.player+q.pending),'unmet='..q.unmet,'pressure='..L.pressure(q)) end end
        end
    end
end
function M:tick()
    self.uiRevision=(self.uiRevision or 0)+1
    if not self.ready then
        if not month() or not g_fillTypeManager or type(g_fillTypeManager.fillTypes)~='table' or not page() then return end
        local ok,why=allowed(); if not ok then self.failed=true; log('BLOCKED',why); return end
        -- A fresh career or late-loaded map may not have supplied its save path
        -- and stations on the first update. Do not initialize a guessed save.
        local wait
        if not path(g_currentMission.missionInfo) then wait='savegame directory' elseif #stations()==0 then wait='selling stations' end
        if wait then if self.startWait~=wait then log('START_WAIT',wait);self.startWait=wait end;return end
        self.startWait=nil
        local fresh
        self.state,fresh=self:readState(); LEFarmEconomy.enable(self.state); self.state.autoAreaScale=E.areaScale(g_currentMission.terrainSize); if self.state.regionMode=='auto' then self.state.regionScale=E.areaScale(g_currentMission.terrainSize) or self.state.regionScale end; local resume=self.state.enabled; self.state.enabled=false; self:discover(); self:refreshFactors(); if self.state.chainsEnabled then self:discoverRecipeLinks() end
        if self.state.worldEnabled then if self.state.liveRestore then self:surveyFields() else self:calibrateWorld() end end
        if not self.state.liveEnabled and not E.advance(self.state,month()) then error('invalid saved month') end
        self.ready=true
        if not self:installChart() or not self:installSave() then self.failed=true; log('BLOCKED','required hook missing'); return end
        self:installNativeHistory(); self:installSeason(); self:installMarketUI()
        if fresh or resume then
            local yes,reason
            if fresh then yes,reason=self:activateFullMarket(true,'auto') else yes,reason=self:enable(true) end
            if not yes then self.failed=true; log('BLOCKED',reason); return end
        end
        if L.enabled(self.state) then L.configure(self.state) end
        if self.state.liveRestore then assert(L.enabled(self.state),'saved live model unavailable'); L.restore(self.state);log('LIVE_RESTORED',self.state.month,self.state.live.slot);self:marketCoverage(); self:refreshFactors();if D and self.uiArchive then D.captureLive(self.state,self.uiArchive) end end
        if D and self.uiArchive then D.capture(self.state,self.uiArchive); D.track(self.state,self.uiArchive) end
        log('READY',self.state.month,self.state.enabled); log('REGION_INIT',self.state.regionMode,self.state.regionScale,tostring(g_currentMission.terrainSize))
    end
    if not self.state or self.failed then return end
    self:advanceClock();self:watchSales()
    C.expire(self.state);if self.state.enabled then
        self:syncContractProbe();local farm=self:contractFarm()
        local function notify(msg) local mission=g_currentMission;if mission and mission.addIngameNotification and FSBaseMission and FSBaseMission.INGAME_NOTIFICATION_INFO then pcall(mission.addIngameNotification,mission,FSBaseMission.INGAME_NOTIFICATION_INFO,'Living Economy: '..msg)end end
        for _,c in ipairs(C.init(self.state)) do if c.farm==farm and c.financial==1 then
            local ok,delta=C.payRates(self.state,c,function(net,id)return self:contractBook(net,id)end)
            if ok then notify((Locale.isGerman() and 'Monatsrate ausgezahlt: ' or 'Installment paid: ')..Locale.money(delta,2))end
            if c.status=='expired' then self:contractSettlement(c)end
        end end
        if farm then
            LEFarmEconomy.alerts(self.state,farm,function(n)return self:quote(n)end,function(kind,n,v)
                local title=D.title(n);if kind=='price' then notify(title..(Locale.isGerman() and ' · Zielpreis erreicht: ' or ' · Target price reached: ')..Locale.money(v))elseif kind=='news' then notify(D.headline(v))else notify(title..(Locale.isGerman() and ' · Lieferung fällig: ' or ' · Delivery due: ')..D.num(v)..' l')end
            end,self.uiArchive and D.currentNews(self.state,self.uiArchive))
        end
    end
    if self.state.enabled and self.state.live and self:contractFarm() then
        local ok,err=pcall(self.contractOffers,self,false,true)
        if not ok and self.contractBoardError~=tostring(err) then self.contractBoardError=tostring(err);log('CONTRACT_BOARD_ERROR',err) end
    end
    if self.hour~=hourSlot() then self:refreshFactors() end
    if self.state.enabled and self.visual and self.visual.name and self.visual.p.visible and self.visual.p.currentPage==1 then self:quote(self.visual.name) end
    if self.state.enabled then
        if self.chartHook.obj[self.chartHook.key]~=self.chartHook.wrapper or self.saveHook.obj[self.saveHook.key]~=self.saveHook.wrapper or (self.drawHook and self.drawHook.obj.draw~=self.drawHook.wrapper) or (self.nativeHistoryHook and self.nativeHistoryHook.obj[self.nativeHistoryHook.key]~=self.nativeHistoryHook.wrapper) or (self.seasonHook and self.seasonHook.obj[self.seasonHook.key]~=self.seasonHook.wrapper) then error('hook ownership changed') end
        for st,h in pairs(self.stationHooks) do if st[h.key]~=h.wrapper then error('station hook ownership changed') end end
        self.catalogElapsed=self.catalogElapsed+2000
        if self.catalogElapsed>=30000 then self.catalogElapsed=0; self:discover(); self:refreshFactors(); self:syncStations(); self:sample() end
    end
end
function M:pumpForecastFrame()
    if not self.active or self.failed or not self.asyncForecast or not self.state or not self.state.enabled then return end
    local ok,ready,err=pcall(W.pumpForecast,self.state,1)
    if not ok then log('FORECAST_JOB_ERROR',ready);W.cancelForecast(self.state);self.asyncForecast=false;return end
    if ready then self.uiRevision=(self.uiRevision or 0)+1
        if self.visual and self.visual.name then self:quote(self.visual.name) end
    elseif err then log('FORECAST_JOB_ERROR',err);self.asyncForecast=false end
end
function M:update(dt)
    if not self.active or self.failed then return end
    -- GUI draws drive jobs while the singleplayer simulation is paused.
    -- Outside menus, process one scenario-month per game frame instead.
    local frame=self.marketFrame;local visual=self.visual
    if not (frame and frame.leOpen and frame.visible) and not (visual and visual.p.visible and visual.p.currentPage==1 and self.drawHook) then self:pumpForecastFrame() end
    self.contractSurveyElapsed=math.min(5000,(self.contractSurveyElapsed or 5000)+dt)
    if self.state and self.state.enabled then local ok,err=pcall(self.syncContractSource,self);if not ok then self:clearContractArm();log('CONTRACT_SOURCE_ERROR',err) end end
    self.elapsed=self.elapsed+dt; if self.elapsed<2000 then return end; self.elapsed=0
    local ok,err=pcall(self.tick,self)
    if not ok then self:clearContractProbe(); self.failed=true; if U and self.marketFrame then pcall(U.releaseSearch,self.marketFrame.ui) end; if self.state then self.state.enabled=false end; pcall(self.restoreChartVisual,self); for _,h in pairs(self.stationHooks) do restore(h) end; self.stationHooks={}; log('ERROR',err) end
end
function M:deleteMap()
    W.cancelForecast(self.state)
    self.contractMapTarget=nil
    self:clearContractProbe()
    self.active=false; pcall(self.restoreChartVisual,self); restore(self.priceMouseHook); self.priceMouseHook=nil; if U then pcall(U.detach,self) end
    for _,h in pairs(self.stationHooks or {}) do restore(h) end
    restore(self.chartHook); restore(self.drawHook); restore(self.nativeHistoryHook); restore(self.seasonHook); self.seasonHook=nil; restore(self.saveHook); self.chartHook=nil; self.drawHook=nil; self.nativeHistoryHook=nil; self.saveHook=nil
    for _,c in ipairs(self.commands or {}) do removeConsoleCommand(c[1]) end
    self.state=nil; self.stationHooks={}; log('UNLOAD')
end
addModEventListener(M)
