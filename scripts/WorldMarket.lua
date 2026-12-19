-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2026 Living Economy contributors
-- Optional physical regional model. Pure Lua, no mutations of GIANTS objects.
LEWorldMarket={}
local W,E=LEWorldMarket,LEMarketEngine
local function clamp(v,a,b) return math.max(a,math.min(b,v)) end
local function noise(s,key,m)
    local h=E.hash(key..':'..tostring(m),s.worldSeed); h=(h*48271)%2147483647; h=(h*48271)%2147483647
    return h/2147483647*2-1
end
-- Nonlinear, domain-separated event draws. The old linear polynomial hash
-- followed by two multiplications correlated proposal, confidence and outcome.
-- Split products keep every integer below 2^53 on double-based Lua runtimes.
local EVENT_MOD=2147483647
function W.eventRandom(s,key,m)
    local h=E.hash('event-v2:'..key..':'..tostring(m),s.worldSeed)
    local function mix(a,b)
        local hi=math.floor(h/32768); local lo=h-hi*32768
        h=(((h*hi)%EVENT_MOD)*32768+h*lo+a*h+b)%EVENT_MOD
    end
    mix(104729,8191); mix(130363,65537); mix(155921,31337)
    return h/EVENT_MOD
end
local function eventNoise(s,key,m) return W.eventRandom(s,key,m)*2-1 end
-- Economy month 0 = March. Generic northern-hemisphere alpha calendars.
W.crops={WHEAT={share=.24,yield=9000,harvest={[4]=.35,[5]=.65}},BARLEY={share=.17,yield=9000,harvest={[3]=.35,[4]=.65}},OAT={share=.09,yield=5700,harvest={[4]=.55,[5]=.45}},MAIZE={share=.18,yield=9200,harvest={[7]=.6,[8]=.4}},CANOLA={share=.12,yield=5800,harvest={[4]=.65,[5]=.35}}}
-- Additional seasonal reference sources, NOT measured map acreage or native growth data.
-- Economy periods: 0 March, 6 September. Keep profile 1/2 replay byte-compatible.
W.extraCrops={SORGHUM={harvest={[6]=.55,[7]=.45},sow={1,2}},SUNFLOWER={harvest={[6]=.5,[7]=.5},sow={0,1}},SOYBEAN={harvest={[7]=.65,[8]=.35},sow={1,2}},RICE={harvest={[6]=.55,[7]=.45},sow={1,2}},RICELONGGRAIN={harvest={[6]=.65,[7]=.35},sow={1}},SUGARBEET={harvest={[7]=.5,[8]=.5},sow={0,1}},POTATO={harvest={[5]=.5,[6]=.5},sow={0,1}},SUGARCANE={harvest={[7]=.5,[8]=.5},sow={0,1,2,3,4,5,6,7,8,9,10,11}},GRAPE={harvest={[6]=1},perennial=true},OLIVE={harvest={[7]=1},perennial=true},COTTON={harvest={[7]=.5,[8]=.5},sow={11,0}},STRAW={harvest={[3]=.15,[4]=.45,[5]=.40}},GRASS_WINDROW={harvest={[1]=.15,[2]=.18,[3]=.18,[4]=.18,[5]=.17,[6]=.14},perennial=true},DRYGRASS_WINDROW={harvest={[1]=.15,[2]=.18,[3]=.18,[4]=.18,[5]=.17,[6]=.14},perennial=true},CARROT={harvest={[5]=.3,[6]=.4,[7]=.3},sow={1,2,3,4}},PARSNIP={harvest={[5]=.3,[6]=.4,[7]=.3},sow={1,2,3,4}},BEETROOT={harvest={[5]=.3,[6]=.4,[7]=.3},sow={1,2,3,4}},PEA={harvest={[3]=.5,[4]=.5},sow={0,1}},GREENBEAN={harvest={[4]=.5,[5]=.5},sow={1,2}},ONION={harvest={[5]=.5,[6]=.5},sow={0,1}},SPINACH={harvest={[2]=.5,[3]=.5},sow={0,1}}}
-- Dynamic physical primary crop definitions are frozen for the active month.
function W.multiCrop(s,n) return s and s.multiCrops and s.multiCrops[n] end
-- Native fill-type identifiers are kept distinct. Recognize SILAGE variants
-- regardless of prefix/underscores; no name matching on translated UI labels.
function W.isSilage(n)
    if type(n)~='string' then return false end
    local id=n:upper()
    return id:find('SILAGE',1,true)~=nil and not id:find('ADDITIVE',1,true) and not id:find('INOCULANT',1,true)
end
function W.silageWeights(s)
    local a,total={},0
    for n in pairs(s.goods) do if W.isSilage(n) and (not s.activeNames or s.activeNames[n]) then
        local id=n:upper();local old=id:find('LEGACY',1,true) or id:find('OLD',1,true) or id:find('ALT',1,true)
        local w=old and 1 or n=='SILAGE' and 30 or 10
        a[n]=w;total=total+w
    end end
    return a,total
end
function W.cropForage(s,n)
    return (s.liveProfile or 0)>=5 and W.isSilage(n) and s.liveRawRefs and s.liveRawRefs[n]~=nil
end
function W.cropFor(s,n)
    if W.cropForage(s,n) then local q=W.multiCrop(s,n);return W.multiCrop(s,'GRASS_WINDROW') or (q and q.ha==0 and q) or W.extraCrops.GRASS_WINDROW end
    local dynamic=W.multiCrop(s,n);if dynamic and next(dynamic.harvest) then return dynamic end
    if (s.liveProfile or 0)>=4 and n=='SILAGE' and s.liveRawRefs and s.liveRawRefs.GRASS_WINDROW and s.liveRawRefs.DRYGRASS_WINDROW then return W.extraCrops.GRASS_WINDROW end
    return W.crops[n] or ((s.liveProfile or 0)>=3 and s.liveRawRefs and s.liveRawRefs[n] and W.extraCrops[n] or nil) end
-- Generic native crop candidates. Unknown calendar is explicitly an estimate.
local standardYields={SORGHUM=8200,SUNFLOWER=5200,SOYBEAN=4500,RICE=8000,RICELONGGRAIN=6500,SUGARBEET=57000,POTATO=41000,SUGARCANE=110000,GRAPE=9000,OLIVE=5700,COTTON=5000,CARROT=70000,PARSNIP=65000,BEETROOT=60000,PEA=9500,GREENBEAN=11000,ONION=42000,SPINACH=16000}
local aliases={WINTERWHEAT='WHEAT',WINTERBARLEY='BARLEY',RYE='WHEAT',SPELT='WHEAT',TRITICALE='WHEAT',ALFALFA_WINDROW='GRASS_WINDROW',CLOVER_WINDROW='GRASS_WINDROW'}
local baseSow={WHEAT={6,7},BARLEY={6,7},OAT={0,1},MAIZE={1,2},CANOLA={5,6}}
local function monthsCopy(a) local b={};for k,v in pairs(a or {}) do b[k]=v end;return b end
local function uniform(a) local r={};for _,m in ipairs(a or {}) do r[m]=1 end;local count=0;for _ in pairs(r) do count=count+1 end;for k in pairs(r) do r[k]=1/count end;return r end
function W.buildMultifruit(s,survey)
    local defs,order={},{};local extra=0
    local function active(n) return s.goods[n] and (not s.activeNames or s.activeNames[n]) end
    local function add(n,y,native)
        if not active(n) or not E.valid(y) or y<100 or y>1000000 or defs[n] then return end
        if n=='STRAW' or n=='GRASS_WINDROW' or n=='DRYGRASS_WINDROW' or n=='SILAGE' or ((s.liveProfile or 0)>=5 and W.isSilage(n)) then return end
        local alias=aliases[n] or n;local base=W.crops[alias] or W.extraCrops[alias]
        if n:find('_WINDROW',1,true) then y=y*3 end -- nominal three cuts, not an actual crop count
        local sow=survey.sow and survey.sow[n] or (base and (base.sow or baseSow[alias])) or {}
        local harvest=uniform(survey.harvest and survey.harvest[n]);local source='native-harvest'
        if not next(harvest) then
            source='model-calendar';if base then harvest=monthsCopy(base.harvest)
            elseif #sow>0 then harvest=uniform({(sow[1]+5)%12,(sow[1]+6)%12})
            else harvest=uniform({4,5}) end
        end
        defs[n]={yield=y,harvest=harvest,sow=monthsCopy(sow),source=source,ha=0,ref=0,weight=(W.crops[n] and W.crops[n].share or standardYields[n] and .035 or .025)}
        if not W.crops[n] and not standardYields[n] then extra=extra+1 end;order[#order+1]=n
    end
    for n,y in pairs(survey.yields or {}) do if not (survey.catchCrops and survey.catchCrops[n]) then add(n,y,true) end end
    -- Preserve known vanilla field markets even if the native metadata is incomplete.
    for n,b in pairs(W.crops) do add(n,(s.cropYields and s.cropYields[n]) or b.yield,false) end
    for n,y in pairs(standardYields) do add(n,y,false) end
    if extra==0 then return nil end
    table.sort(order)
    local field=s.fieldArea or 0;local areaSource='field-survey'
    if field<=0 then field=100000*(s.regionScale or 1)*12/(9000*.24);areaSource='terrain-proxy' end
    if areaSource=='field-survey' and s.regionMode=='fixed' then field=field*(s.regionScale or 1)/(s.autoAreaScale or s.regionScale or 1) end
    local pool=field*.8;local observed,weights=0,0
    for _,n in ipairs(order) do observed=observed+math.max(0,(survey.crops or {})[n] or 0);weights=weights+defs[n].weight end
    local mix=observed>0 and .7 or 0;local straw,strawMonths=0,{}
    for _,n in ipairs(order) do
        local q=defs[n];local share=(1-mix)*q.weight/weights+(observed>0 and mix*math.max(0,(survey.crops or {})[n] or 0)/observed or 0)
        q.ha=pool*share;q.ref=math.max(.001,q.ha*q.yield/12);q.weight=nil
        local sy=survey.strawYields and survey.strawYields[n]
        if not E.valid(sy) and ({WHEAT=true,BARLEY=true,OAT=true})[n] then sy=q.yield end
        if E.valid(sy) and sy>0 then local amount=q.ha*sy*.65;straw=straw+amount;for k,v in pairs(q.harvest) do strawMonths[k]=(strawMonths[k] or 0)+amount*v end end
    end
    if active('STRAW') and straw>0 then for k,v in pairs(strawMonths) do strawMonths[k]=v/straw end;defs.STRAW={ref=straw/12,ha=0,yield=0,harvest=strawMonths,sow={},source='shared-straw-model'} end
    -- Standard grass/hay/silage compete for one separate 20% grass-equivalent pool.
    -- Yield is a nominal annual proxy (native per-cut yield x 3 cuts), not a census.
    if (s.liveProfile or 0)>=5 then
        local variants,weight=W.silageWeights(s)
        if weight>0 then
            local grass=field*.2*((survey.yields or {}).GRASS_WINDROW or 12000)*3
            local grassCalendar=uniform(survey.harvest and survey.harvest.GRASS_WINDROW);local grassSource='shared-grass-native-calendar'
            if not next(grassCalendar) then grassCalendar=W.extraCrops.GRASS_WINDROW.harvest;grassSource='shared-grass-model' end
            local function put(n,ref)
                if active(n) then defs[n]={ref=ref,ha=0,yield=0,harvest=monthsCopy(grassCalendar),sow={},source=grassSource} end
            end
            put('GRASS_WINDROW',grass*.25/12)
            put('DRYGRASS_WINDROW',grass*.35/1.10/12)
            for n,w in pairs(variants) do put(n,grass*.40/1.05/12*w/weight) end
        end
    else
    if active('GRASS_WINDROW') and active('DRYGRASS_WINDROW') and active('SILAGE') then
        local grass=field*.2*((survey.yields or {}).GRASS_WINDROW or 12000)*3
        local grassCalendar=uniform(survey.harvest and survey.harvest.GRASS_WINDROW);local grassSource='shared-grass-native-calendar'
        if not next(grassCalendar) then grassCalendar=W.extraCrops.GRASS_WINDROW.harvest;grassSource='shared-grass-model' end
        for _,v in ipairs({{'GRASS_WINDROW',.25,1},{'DRYGRASS_WINDROW',.35,1.10},{'SILAGE',.40,1.05}}) do defs[v[1]]={ref=grass*v[2]/v[3]/12,ha=0,yield=0,harvest=monthsCopy(grassCalendar),sow={},source=grassSource} end
    end
    end
    return defs,areaSource,pool
end
W.perishable={MILK=true,BUFFALOMILK=true,GOATMILK=true}
W.fields={farmStock=-1,lastHarvest=0,lastLoss=0,lastOpeningFarm=0,lastDesired=0,lastYield=1,yieldYear=-1,eventCode=0,eventUntil=-1,eventSeverity=0,chainCost=1,worldMonth=-1,worldSupplyBase=1,worldDemandBase=1,areaFactor=1}
W.settings={ledgerEnabled=false,industryEnabled=false,worldEnabled=false,eventsEnabled=false,chainsEnabled=false,forecastEnabled=false,fieldArea=0,fertility=1,plantYear=-1}
W.rumorFields={eventStart=-1,event2Start=-1,rumorCode=0,rumorDue=-1,rumorProbability=0,rumorRevision=0,rumorInitialProbability=0,rumorSeverity=0,rumorResult=0,rumorResolved=-1,event2Code=0,event2Until=-1,event2Severity=0}
W.integerFields={rumorRevision=true,eventStart=true,event2Start=true,event2Code=true,event2Until=true,rumorCode=true,rumorDue=true,rumorResult=true,rumorResolved=true,yieldYear=true,eventCode=true,eventUntil=true,worldMonth=true}
W.industryFields={industryCapacityBase=0,industryCapacity=0,industryActivity=0,industryAvailability=0,industryOrder=0,industryMargin=0,industryDemand=0,industrySupply=0,industrySupplyBase=-1,industryDemandBase=-1,industryMonth=-1}
-- Explicit virtual trade ledger. -1 is an unknown/unmigrated quantity.
W.ledgerHistoryFields={'ref','opening','offer','sold','player','desired','bought','unmet','exports','stock','farm','harvest','loss','pressure'}
W.policyHistoryFields={'target','safety','capacity','expectedUse','expectedDelivery','restockOrder','restockFilled','procurement','release','risk','productionFactor','farmOverflowLoss','farmStorageLoss'}
W.ledgerFields={ledgerMonth=-1,ledgerActive=0,tradeStock=-1,tradeOpening=0,tradeOffer=0,tradePlayer=0,tradeExport=0,tradePressure=1,tradeTargetLitres=0,tradeSafety=0,tradeCapacityLitres=0,tradeExpectedUse=0,tradeExpectedDelivery=0,tradeRestockOrder=0,tradeRestockFilled=0,tradeProcurement=0,tradeReleasePlan=0,tradeRisk=0,tradePreviousTarget=0,tradeFarmCapacity=0,tradeFarmExcess=0,farmProductionFactor=1,farmUseTrend=1,farmOverflowLoss=0,farmStorageLoss=0,stageIntervals=0,stageEarlyHarvest=0,stageEarlySold=0,stageEarlyUnmet=0,stagePeakStock=0}
function W.ledgerApplies(s,name)
    return s.ledgerEnabled and s.worldEnabled and s.virtualEnabled and s.balanceEnabled and (E.virtualReference[name]~=nil or (s.quantityRefs and s.quantityRefs[name]~=nil) or (s.liveRawRefs and s.liveRawRefs[name]~=nil)) and (not s.activeNames or s.activeNames[name])
end
function W.syncLedger(s)
    for name,g in pairs(s.goods) do
        if not W.ledgerApplies(s,name) and not (s.liveEnabled and not s.quantityRefs and g.virtualReferenceUsed and g.virtualReferenceUsed>0) then g.ledgerActive=0 end
    end
end
-- Stock scarcity and unserved demand are alternative regimes, not additive
-- multipliers of the same shortage. All quantities are regional estimates.
function W.tradeTarget(name) return W.perishable[name] and .5 or 3 end
function W.tradeCapacity(name) return W.perishable[name] and 1 or 6 end
function W.tradePressure(stock,ref,desired,unmet,name,target)
    -- A single continuous scarcity curve; unmet consumption extends the curve
    -- only at zero stock, not an independent extra stock multiplier.
    return clamp(1+.28*(1-stock/math.max(1,target or W.tradeTarget(name)*ref))+(desired>0 and .07*unmet/desired or 0),.72,1.35)
end
-- The producer offers only its own inventory. Player deliveries are a distinct
-- external inflow. Overflow is a regional export, not another purchase.
function W.tradeSettlement(opening,offer,desired,player,capacity)
    local bought=math.min(desired,opening+offer+player)
    local sold=math.min(offer,math.max(0,capacity-opening-player+bought))
    local available=opening+sold+player-bought
    local exports=math.max(0,available-capacity)
    return sold,bought,desired-bought,math.max(0,available-exports),exports
end
function W.initGood(g) for k,v in pairs(W.ledgerFields) do if g[k]==nil then g[k]=v end end; for k,v in pairs(W.industryFields) do if g[k]==nil then g[k]=v end end; for k,v in pairs(W.fields) do if g[k]==nil then g[k]=v end end; for k,v in pairs(W.rumorFields) do if g[k]==nil then g[k]=v end end end
function W.init(s) for k,v in pairs(W.settings) do if s[k]==nil then s[k]=v end end; for _,g in pairs(s.goods) do W.initGood(g) end end
function W.reference(s,name,base)
    local crop=W.crops[name]
    if s.worldEnabled and crop and s.fieldArea>0 then
        -- Estimated acreage shares, not a census of planted crops. Region scale
        -- applies to map-area fallback only; calibrated field area already has size.
        local multiplier=s.regionMode=='fixed' and s.regionScale/(s.autoAreaScale or s.regionScale) or 1
        return math.max(1000,s.fieldArea*crop.share*(s.cropYields and s.cropYields[name] or crop.yield)/12*multiplier)
    end
    return base
end
-- At the beginning of each simulated crop year, reallocate a bounded share of
-- the virtual pilot crop area according to the last observed relative price.
-- The baseline demand/reference is not changed. Sum of estimated hectares is conserved.
function W.plan(s,closed)
    if not (s.enabled and s.worldEnabled and s.virtualEnabled and s.balanceEnabled) then return end
    local year=math.floor(closed/12); if s.plantYear==year then return end
    local names={}; for n,c in pairs(s.multiCrops or W.crops) do if (not s.multiCrops or c.ha>0) and not ((s.liveProfile or 0)>=5 and W.isSilage(n)) and s.goods[n] and (not s.activeNames or s.activeNames[n]) then names[#names+1]=n end end; table.sort(names)
    local weights,prices,area,total={}, {},0,0
    for _,n in ipairs(names) do local g=s.goods[n]; local c=W.multiCrop(s,n) or W.crops[n]; local ref=E.reference(s,n)
        local ha=ref*12/(c.ha and c.yield or (s.cropYields and s.cropYields[n] or c.yield))
        local price=clamp(g.factor*E.pressure(g),.55,1.65)
        if LEFarmEconomy and LEFarmEconomy.active(s) and s.cropSignals and s.cropSignals[n] then price=.75*s.cropSignals[n]+.25*price end
        weights[n]=ha; prices[n]=price; area=area+ha; total=total+ha*price
    end
    if area>0 then
        local mean=total/area; local delta,largest={},0
        for _,n in ipairs(names) do local d=.30*(prices[n]-mean); delta[n]=d; largest=math.max(largest,math.abs(d)) end
        local scale=largest>.22 and .22/largest or 1
        for _,n in ipairs(names) do s.goods[n].areaFactor=1+delta[n]*scale end
    end
    s.plantYear=year
end
-- Two independent confirmed effects may overlap on one market, provided their
-- codes differ. Pending rumors are not price multipliers. Confirm once at due.
local function dimension(code) return code==1 or code==2 end
function W.startEvent(s,name,g,closed,code,severity,duration)
    W.initGood(g)
    if code==0 or code==g.eventCode or code==g.event2Code then return false end
    local ending=closed+duration
    if code==1 and W.cropFor(s,name) then
        local last=0; for m in pairs(W.cropFor(s,name).harvest) do last=math.max(last,m) end
        ending=math.max(ending,closed+(last-closed%12)%12+1)
    end
    if g.eventCode==0 then g.eventCode,g.eventSeverity,g.eventUntil,g.eventStart=code,severity,ending,closed
    elseif g.event2Code==0 then g.event2Code,g.event2Severity,g.event2Until,g.event2Start=code,severity,ending,closed
    else return false end
    return true
end
function W.activeEvents(s,g,month)
    local a={}; if not (s.eventsEnabled and s.worldEnabled and s.virtualEnabled and s.balanceEnabled) then return a end
    if g.eventCode>0 and g.eventUntil>month then a[#a+1]={code=g.eventCode,severity=g.eventSeverity,untilMonth=g.eventUntil,startMonth=g.eventStart} end
    if (g.event2Code or 0)>0 and g.event2Until>month then a[#a+1]={code=g.event2Code,severity=g.event2Severity,untilMonth=g.event2Until,startMonth=g.event2Start} end
    return a
end
function W.event(s,name,g,closed)
    W.initGood(g)
    if not s.eventsEnabled then g.eventCode,g.eventUntil,g.eventSeverity=0,-1,0; for k,v in pairs(W.rumorFields) do g[k]=v end; return end
    if g.event2Until<=closed then g.event2Code,g.event2Until,g.event2Severity,g.event2Start=0,-1,0,-1 end
    if g.eventUntil<=closed then g.eventCode,g.eventUntil,g.eventSeverity,g.eventStart=g.event2Code,g.event2Until,g.event2Severity,g.event2Start; g.event2Code,g.event2Until,g.event2Severity,g.event2Start=0,-1,0,-1 end
    if g.rumorCode>0 and g.rumorResult==0 then
        if closed<g.rumorDue then
            if s.liveEnabled and g.rumorDue-closed<=2 and (g.rumorRevision or 0)==0 then
                g.rumorInitialProbability=g.rumorProbability;g.rumorProbability=clamp(g.rumorProbability+.12*eventNoise(s,'rumor-revision:'..name,closed),.15,.85);g.rumorRevision=1
            end
            return
        end
        local confirmed=(eventNoise(s,'rumor-resolution:'..name,closed)+1)/2<g.rumorProbability
        if confirmed then confirmed=W.startEvent(s,name,g,closed,g.rumorCode,g.rumorSeverity,(s.liveEnabled and W.cropFor(s,name) and g.rumorCode>=3) and 9 or 4) end
        g.rumorResult=confirmed and 1 or 2; g.rumorResolved=closed
        return
    end
    if g.event2Code>0 or (g.rumorResolved>=0 and closed-g.rumorResolved<2) then return end
    local draw=eventNoise(s,'event:'..name,closed)
    -- 9% per eligible pilot market/month, previously 3.25%.
    -- No guaranteed events; a quiet month remains possible.
    if draw>((s.liveProfile or 0)>=5 and s.marketFallback and s.marketFallback[name] and .96 or .82) then
        local selector=eventNoise(s,'event-kind:'..name,closed)
        local code=selector<-.25 and (W.cropFor(s,name) and 1 or 2) or selector<.45 and 3 or 4
        if code==g.eventCode or code==g.event2Code then return end
        local severity=.18+.17*(eventNoise(s,'event-strength:'..name,closed)+1)/2
        if eventNoise(s,'event-notice:'..name,closed)>(s.liveEnabled and -.48 or -.15) then
            g.rumorCode=code; g.rumorDue=closed+1+math.floor((eventNoise(s,'rumor-delay:'..name,closed)+1)*1.5)
            if s.liveEnabled then
                local delay=2+math.floor((eventNoise(s,'rumor-delay:'..name,closed)+1)*2)
                if W.cropFor(s,name) then
                    delay=6+math.floor((eventNoise(s,'rumor-delay:'..name,closed)+1)*3)
                    if code==1 then
                        delay=18
                        for k in pairs(W.cropFor(s,name).harvest) do local d=(k-closed%12)%12; if d<5 then d=d+12 end; delay=math.min(delay,d) end
                    end
                end
                g.rumorDue=closed+delay
            end
            g.rumorProbability=.25+.50*(eventNoise(s,'rumor-confidence:'..name,closed)+1)/2
            g.rumorSeverity=severity; g.rumorResult=0; g.rumorResolved=-1;g.rumorRevision=0;g.rumorInitialProbability=g.rumorProbability
        else W.startEvent(s,name,g,closed,code,severity,3+math.floor((eventNoise(s,'event-duration:'..name,closed)+1)*1.5)) end
    end
end
function W.effects(g,closed,enabled)
    if not enabled then return 1,1 end
    local prod,dem=1,1
    local function apply(code,untilMonth,severity)
        if not code or not untilMonth or untilMonth<=closed then return end
        if dimension(code) then prod=prod*(1-severity) elseif code==3 then dem=dem*(1+severity) elseif code==4 then dem=dem*(1-severity) end
    end
    apply(g.eventCode,g.eventUntil,g.eventSeverity); apply(g.event2Code,g.event2Until,g.event2Severity)
    return prod,dem
end
-- Slow regional capacity adaptation for continuously produced pilot goods.
-- Previous settled consumption is observable. No future event outcome, no
-- instant stock refill and no change to the finite arable area pool.
function W.adaptCapacity(s,name,g,ref,closed)
    if not W.ledgerApplies(s,name) or W.cropFor(s,name) then return end
    if g.ledgerActive~=1 or g.ledgerMonth~=closed-1 or g.virtualReferenceUsed<=0 then return end
    g.farmUseTrend=clamp(.88*g.farmUseTrend+.12*g.lastDesired/g.virtualReferenceUsed,.6,1.6)
    local target=math.max(1,g.tradeTargetLitres+(W.perishable[name] and 0 or ref*2))
    local buffer=clamp((target-g.tradeStock-math.max(0,g.farmStock))/target,-1,1)
    local desired=clamp(g.farmUseTrend+.20*buffer,.78,1.30)
    local step=W.perishable[name] and .025 or .015
    g.farmProductionFactor=clamp(g.farmProductionFactor+clamp(.18*(desired-g.farmProductionFactor),-step,step),.78,1.30)
end
function W.production(s,name,g,ref,closed,supply,forecast)
    local crop=W.cropFor(s,name); local prod,dem=W.effects(g,closed,s.eventsEnabled)
    if crop then
        local year=math.floor(closed/12)
        if not forecast and g.yieldYear~=year then
            g.yieldYear=year; g.lastYield=clamp(s.fertility*(1+.18*noise(s,'weather',year)+.12*noise(s,'yield:'..name,year)),.45,1.55)
        end
        local yield=(forecast and g.yieldYear~=year) and s.fertility or g.lastYield
        return ref*12*(crop.harvest[closed%12] or 0)*(g.areaFactor or 1)*yield*prod,dem
    end
    -- Milk is continuous; silage is staggered, with stronger summer production.
    local season= name=='SILAGE' and ((closed%12>=1 and closed%12<=6) and 1.55 or .45) or 1
    return ref*clamp(supply,.65,1.35)*season*prod*(W.ledgerApplies(s,name) and g.farmProductionFactor or 1),dem
end
-- Procurement policy: public expectations only, no forecast recursion or hidden future RNG.
-- Capacity remains a regional engineering proxy, fixed relative to reference volume.
-- Virtual producer strategies: shares of the same inventory, not additional stocks.
-- A sale is only an offer here; settlement decides acceptance. Current visible
-- scarcity/price may release old stock but never creates harvest or demand.
function W.farmOffer(name,ref,opening,harvest,price,tradeStock,tradeTarget,period,cropOverride)
    opening=math.max(0,opening); harvest=math.max(0,harvest)
    local available=opening+harvest
    if W.perishable[name] then return available end
    local target=math.max(1,tradeTarget or ref*W.tradeTarget(name))
    local scarcity=clamp(1-math.max(0,tradeStock or target)/target,0,1)
    local priceSignal=clamp((price-1)*1.5,-.6,.8)
    local capacity=ref*18
    local fullness=clamp(opening/capacity,0,1)
    local crop=cropOverride or W.crops[name]; local nextHarvest=6
    if crop then
        nextHarvest=12
        for m in pairs(crop.harvest) do local d=(m-period%12)%12; if d>0 then nextHarvest=math.min(nextHarvest,d) end end
    end
    -- Fast sellers, steady marketers and patient stockholders. Different
    -- rates respond to the same public signals; they sum to one inventory.
    local offer=0
    for _,v in ipairs({{.35,.55,.30,.15},{.40,.25,.18,.23},{.25,.08,.08,.32}}) do
        local fresh=clamp(v[2]+v[4]*priceSignal+.18*scarcity,.02,.85)
        local release=clamp(v[3]+v[4]*priceSignal+.28*scarcity+.15*fullness,.035,.85)
        -- Regular releases over the year; old stock is offered more readily
        -- as the next harvest approaches, without a guaranteed sale.
        local rotation=clamp(1/(nextHarvest+1)*(.65+.35*scarcity),.04,.55)
        offer=offer+v[1]*(harvest*fresh+opening*math.max(release,rotation))
    end
    -- Capacity stress can lead to offers larger than all local orders.
    -- A portion of ordinary marketing continues even in low-stock months;
    -- this is a bounded willingness to sell, never a guaranteed sale.
    local regular=ref*clamp(.95+.7*(price-1)+.09*(available/ref-4)+.55*scarcity,.35,3.0)
    return math.min(available,math.max(offer,regular,available-capacity))
end
function W.expectedDelivery(s,name,g,ref,period,inventory,supply,price)
    local crop=W.cropFor(s,name); local prod,dem=W.effects(g,period,s.eventsEnabled)
    local risk=0
    if s.eventsEnabled and g.rumorResult==0 and g.rumorCode>0 and g.rumorDue<=period then
        local w=g.rumorProbability*g.rumorSeverity
        if dimension(g.rumorCode) then prod=prod*(1-w); risk=w
        elseif g.rumorCode==3 then dem=dem*(1+w) elseif g.rumorCode==4 then dem=dem*(1-w) end
    end
    local harvest
    if crop then harvest=ref*12*(crop.harvest[period%12] or 0)*(g.areaFactor or 1)*clamp(s.fertility,.5,1.5)*prod
    else harvest=ref*clamp(supply,.65,1.35)*(name=='SILAGE' and ((period%12>=1 and period%12<=6) and 1.55 or .45) or 1)*prod*(W.ledgerApplies(s,name) and g.farmProductionFactor or 1) end
    local available=math.max(0,inventory)+harvest
    local offer
    if W.ledgerApplies(s,name) then
        offer=W.farmOffer(name,ref,inventory,harvest,price,g.tradeStock>=0 and g.tradeStock or nil,g.tradeTargetLitres>0 and g.tradeTargetLitres or nil,period,crop)
    else offer=W.perishable[name] and available or math.min(available,ref*clamp(.95+.7*(price-1)+.09*(available/ref-4),.35,2.4)) end
    return offer,dem,risk,harvest
end
function W.stockPlan(s,name,g,ref,closed,opening,consumption,inventory,supply,demand,price,expectedOverride)
    local cap=W.tradeCapacity(name)*ref
    local base=W.tradeTarget(name)
    local expected,dem,_,harvest=W.expectedDelivery(s,name,g,ref,closed+1,math.max(0,inventory-consumption),supply,price)
    if expectedOverride~=nil then expected=expectedOverride; harvest=0 end
    local nextUse=ref*clamp(demand*dem*(1+.035*math.cos((closed+1)%12*math.pi/6)),.35,1.8)
    local use=clamp(.55*consumption+.45*nextUse,.35*ref,1.8*ref)
    local risk=0
    if s.eventsEnabled then
        for _,ev in ipairs(W.activeEvents(s,g,closed)) do if dimension(ev.code) or ev.code==3 then risk=risk+ev.severity elseif ev.code==4 then risk=risk-ev.severity*.5 end end
        if g.rumorResult==0 and g.rumorCode>0 and g.rumorDue>=closed then
            local w=g.rumorProbability*g.rumorSeverity
            if dimension(g.rumorCode) or g.rumorCode==3 then risk=risk+w elseif g.rumorCode==4 then risk=risk-w*.5 end
        end
    end
    risk=clamp(risk,0,.65)
    -- Weighted conservative/lean procurement strategies, not independent ledgers.
    local shortage=clamp((nextUse-expected)/ref,0,1)
    local incoming=clamp((expected-nextUse)/ref,0,1.5)
    local harvestRelief=W.cropFor(s,name) and clamp(harvest/(ref*4),0,1) or 0
    local lean=base*(.80+.45*risk+.14*shortage-.12*incoming-.12*harvestRelief)
    local conservative=base*(1.20+1.25*risk+.28*shortage-.07*incoming-.12*harvestRelief)
    local wanted=clamp(use*(.5*lean+.5*conservative),ref*base*.55,cap*.90)
    local prev=g.tradeTargetLitres>0 and g.tradeTargetLitres or ref*base
    local target=clamp(prev+clamp((wanted-prev)*.35,-ref*.30,ref*.30),ref*base*.55,cap*.90)
    local safety=target*(W.perishable[name] and .40 or .35)
    local gap=target-opening
    local urgency=clamp((safety-opening)/math.max(1,safety),0,1)
    -- The order is a desired stock INCREASE, not final consumption. Expected
    -- net deliveries only defer discretionary orders; they never create stock.
    -- A forecast surplus can defer optional buying, but must not prevent
    -- replenishment of a depleted reserve. Do not book expected deliveries.
    local defer=math.min(math.max(0,gap)*.20,.15*math.max(0,expected-nextUse))*(1-urgency)
    local restock=clamp(gap*(.42+.30*urgency)-defer,0,ref*.65)
    local release=clamp(-gap*.35,0,consumption*.60)
    return {target=target,previous=prev,safety=safety,capacity=cap,use=use,expected=expected,risk=risk,restock=restock,release=release,procurement=math.max(0,consumption+restock-release)}
end
function W.policySettlement(opening,offer,consumption,player,plan)
    -- Consumption is served first. Only incoming physical deliveries can refill stock.
    local request=math.max(0,plan.procurement-player,consumption-opening-player)
    local sold,bought,unmet,ending,exports=W.tradeSettlement(opening,math.min(offer,request),consumption,player,plan.capacity)
    local filled=math.min(plan.restock,math.max(0,ending-opening))
    return sold,bought,unmet,ending,exports,filled
end
-- Internal chronological clearing for seasonal crops. One month is divided
-- into twelve equal model intervals; no game clock is used here. The first
-- interval has no new harvest. Old farm reserves may still be offered.
-- The monthly order budget is shared across intervals and can be used as soon
-- as offers arrive: unused orders carry forward, rejected offers
-- stay with the farmer and are not counted again in the same month.
W.stageCount=12
local harvestWeights={0,1,2,3,4,5,6,6,5,4,3,2}
local totalHarvestWeight=0; for _,v in ipairs(harvestWeights) do totalHarvestWeight=totalHarvestWeight+v end
function W.stagedSettlement(opening,farmOpening,harvest,offer,consumption,player,plan,limit)
    local count=W.stageCount
    local steps=limit==nil and count or math.max(0,math.min(count,math.floor(limit)))
    offer=math.min(offer,farmOpening+harvest)
    local oldOffer=farmOpening+harvest>0 and offer*farmOpening/(farmOpening+harvest) or 0
    local freshOffer=offer-oldOffer
    local stock,farm=opening,farmOpening
    local offered,sold,bought,unmet,exports,produced,usedPlayer,usedDemand=0,0,0,0,0,0,0,0
    local rows={}; local peak=opening
    for i=1,steps do
        local w=harvestWeights[i]/totalHarvestWeight
        local h=harvest*w; farm=farm+h; produced=produced+h
        -- Floating point-safe last slice; no repeated offers or invented harvest.
        local wantOffer=oldOffer/count+freshOffer*w
        local o=math.min(farm,math.max(0,wantOffer)); offered=offered+o
        local use=consumption/count; usedDemand=usedDemand+use
        -- Existing aggregate player delivery has no submonthly timestamp.
        -- It enters at the first slice in this offline solver (same as the
        -- previous whole-month availability assumption). Live timestamping
        -- must replace this with actual observed slot inputs before use live.
        local delivery=i==1 and player or 0; usedPlayer=usedPlayer+delivery
        local budget=math.max(0,plan.procurement-sold-usedPlayer)
        local request=math.max(budget,use-stock-delivery,0)
        local accepted,served,missing,ending,out=W.tradeSettlement(stock,math.min(o,request),use,delivery,plan.capacity)
        farm=farm-accepted; stock=ending; sold=sold+accepted; bought=bought+served; unmet=unmet+missing; exports=exports+out; peak=math.max(peak,stock)
        rows[i]={harvest=h,offer=o,sold=accepted,desired=use,bought=served,unmet=missing,stock=stock,farm=farm,player=delivery,exports=out}
    end
    return {sold=sold,bought=bought,unmet=unmet,stock=stock,exports=exports,filled=math.min(plan.restock,math.max(0,stock-opening)),farm=farm,harvest=produced,offer=offered,desired=usedDemand,player=usedPlayer,peak=peak,rows=rows}
end
function W.policyPressure(stock,target,desired,unmet)
    -- Single continuous scarcity curve. Unmet consumption is only the empty-stock extension.
    return W.tradePressure(stock,1,desired,stock<=.000001 and unmet or 0,nil,target)
end
local function settle(s,name,g,ref,supply,demand,closed)
    local crop=W.cropFor(s,name); local perishable=W.perishable[name]
    if g.farmStock<0 then
        local months=12; if crop then for m in pairs(crop.harvest) do months=math.min(months,(m-closed%12)%12) end end
        -- Estimated opening stock for a migrated/new simulated market, not a measured harvest.
        g.farmStock=ref*(crop and math.max(.5,months-1.5) or (perishable and .15 or 2))
    end
    g.worldSupplyBase,g.worldDemandBase=supply,demand
    local opening=g.farmStock
    local harvest,dem=W.production(s,name,g,ref,closed,supply,false)
    local desired=ref*clamp(demand*dem*(1+.035*math.cos((closed%12)*math.pi/6)),.35,1.8)
    local inventory=opening+harvest
    local price=clamp(g.factor*E.pressure(g),.55,1.65)
    local offer=perishable and inventory or math.min(inventory,ref*clamp(.95+.7*(price-1)+.09*(inventory/ref-4),.35,2.4))
    local unit=ref*5; local marketOpening=g.stock*unit
    local bought,sold,endingMarket
    if W.ledgerApplies(s,name) then
        -- Migrate the *accessible* legacy stock, not the artificial floor.
        -- After migration litres survive reference/region changes unchanged. Milk
        -- now has a smaller target/cap; excess legacy reserve is recorded as
        -- a regional outflow at the first normal settlement, never erased on load.
        local migrated=g.ledgerActive~=1 or g.tradeStock<0
        local oldRef=g.virtualReferenceUsed>0 and g.virtualReferenceUsed or ref
        marketOpening=migrated and math.max(0,g.stock-.4)*oldRef*5 or g.tradeStock
        local player=s.salesImpactEnabled and math.max(0,g.pendingSales or 0) or 0
        local unmet,ending,exports,filled
        offer=W.farmOffer(name,ref,opening,harvest,price,marketOpening,g.tradeTargetLitres>0 and g.tradeTargetLitres or nil,closed,crop)
        local plan=W.stockPlan(s,name,g,ref,closed,marketOpening,desired,inventory,supply,demand,price)
        -- Capacity pressure releases offers, never guaranteed purchases.
        local farmCap=ref*(perishable and .5 or 18)
        if not perishable then offer=math.min(inventory,math.max(offer,inventory-farmCap)) end
        if s.captureLive then
            s.captureLive[name]={ref=ref,opening=marketOpening,farmOpening=opening,harvest=harvest,offer=offer,desired=desired,plan=plan,price=price,supply=supply,demand=demand,farmCap=farmCap}
            g.ledgerActive=1; g.ledgerMonth=closed
            return
        end
        if crop and harvest>0 then
            local staged=W.stagedSettlement(marketOpening,opening,harvest,offer,desired,player,plan)
            sold,bought,unmet,ending,exports,filled=staged.sold,staged.bought,staged.unmet,staged.stock,staged.exports,staged.filled
            if unmet<.000001 then bought=desired; unmet=0 end
            offer=staged.offer
            g.stageIntervals=W.stageCount; g.stageEarlyHarvest=staged.rows[1].harvest; g.stageEarlySold=staged.rows[1].sold; g.stageEarlyUnmet=staged.rows[1].unmet; g.stagePeakStock=staged.peak
        else
            sold,bought,unmet,ending,exports,filled=W.policySettlement(marketOpening,offer,desired,player,plan)
            g.stageIntervals=0; g.stageEarlyHarvest=0; g.stageEarlySold=0; g.stageEarlyUnmet=0; g.stagePeakStock=0
        end
        g.tradeTargetLitres=plan.target; g.tradePreviousTarget=plan.previous; g.tradeSafety=plan.safety; g.tradeCapacityLitres=plan.capacity
        g.tradeExpectedUse=plan.use; g.tradeExpectedDelivery=plan.expected; g.tradeRisk=plan.risk
        g.tradeRestockOrder=plan.restock; g.tradeRestockFilled=filled; g.tradeProcurement=plan.procurement; g.tradeReleasePlan=plan.release
        g.tradeFarmCapacity=farmCap; g.tradeFarmExcess=math.max(0,inventory-farmCap)
        g.ledgerActive=1; g.ledgerMonth=closed; g.tradeOpening=marketOpening; g.tradeStock=ending
        g.tradeOffer=offer; g.tradePlayer=player; g.tradeExport=exports
        g.tradePressure=W.policyPressure(ending,plan.target,desired,unmet)
        endingMarket=.4+.6*ending/plan.target -- normalised to commodity target, not a second balance
    else
        g.ledgerActive=0
        bought=math.min(desired,math.max(0,marketOpening+offer-.4*unit))
        sold=math.min(offer,math.max(0,1.6*unit-marketOpening+bought))
        endingMarket=(marketOpening+sold-bought)/unit
    end
    local remaining=inventory-sold
    local loss=remaining*(perishable and .65 or .004)
    local cap=ref*(perishable and .5 or 18)
    g.farmStorageLoss=loss; g.farmOverflowLoss=math.max(0,remaining-loss-cap)
    loss=loss+g.farmOverflowLoss
    g.farmStock=math.max(0,remaining-loss);
    if g.ledgerActive==1 then g.tradeExpectedDelivery=W.expectedDelivery(s,name,g,ref,closed+1,g.farmStock,supply,price) end; g.lastOpeningFarm=opening; g.lastHarvest=harvest; g.lastLoss=loss; g.lastDesired=desired; g.worldMonth=closed
    g.virtualReferenceUsed=ref; g.virtualMonth=closed; g.virtualSold=sold; g.virtualBought=bought; g.virtualUnmet=math.max(0,desired-bought); g.virtualStockDelta=endingMarket-g.stock
    g.stock=clamp(endingMarket,.4,1.6); g.supply=clamp(offer/ref,.6,1.5); g.demand=clamp(desired/ref,.6,1.5)
end
-- Archive only live monthly settlements, not simulated forecasts.
function W.recordTrade(g,closed)
    local h=g.tradeHistory or {}; g.tradeHistory=h
    local last=h[#h]; if last and last.month>=closed then return end
    h[#h+1]={month=closed,ref=g.virtualReferenceUsed,opening=g.tradeOpening,offer=g.tradeOffer,sold=g.virtualSold,player=g.tradePlayer,desired=g.lastDesired,bought=g.virtualBought,unmet=g.virtualUnmet,exports=g.tradeExport,stock=g.tradeStock,farm=g.farmStock,harvest=g.lastHarvest,loss=g.lastLoss,pressure=g.tradePressure,target=g.tradeTargetLitres,safety=g.tradeSafety,capacity=g.tradeCapacityLitres,expectedUse=g.tradeExpectedUse,expectedDelivery=g.tradeExpectedDelivery,restockOrder=g.tradeRestockOrder,restockFilled=g.tradeRestockFilled,procurement=g.tradeProcurement,release=g.tradeReleasePlan,risk=g.tradeRisk,productionFactor=g.farmProductionFactor,farmOverflowLoss=g.farmOverflowLoss,farmStorageLoss=g.farmStorageLoss}
    while #h>36 do table.remove(h,1) end
end
-- One-month marginal counterfactual: same opening stocks, random yield, and
-- other events; remove only the named restriction. Not an additive causal total.
function W.flow(s,name,g,ref,supply,demand,closed)
    W.initGood(g); W.adaptCapacity(s,name,g,ref,closed)
    local public=s.forecastPublicEvents and s.forecastPublicEvents[name]
    if public then for k,v in pairs(public) do g[k]=v end else W.event(s,name,g,closed) end
    local ex=s.liveExclude
    if ex and ex.name==name then
        if g.eventCode==ex.code and g.eventStart==ex.start then g.eventCode=0;g.eventUntil=-1;g.eventSeverity=0;g.eventStart=-1 end
        if g.event2Code==ex.code and g.event2Start==ex.start then g.event2Code=0;g.event2Until=-1;g.event2Severity=0;g.event2Start=-1 end
    end
    local active=not s.forecastScenario and W.activeEvents(s,g,closed) or {}
    local before={}; if #active>0 then for k,v in pairs(g) do before[k]=v end end
    settle(s,name,g,ref,supply,demand,closed)
    if s.captureLive then return end
    if not s.forecastScenario and g.ledgerActive==1 then W.recordTrade(g,closed) end
    g.eventEffects={}
    for _,ev in ipairs(active) do
        local alternative={}; for k,v in pairs(before) do alternative[k]=v end
        if alternative.eventCode==ev.code then alternative.eventCode=0 elseif alternative.event2Code==ev.code then alternative.event2Code=0 end
        settle(s,name,alternative,ref,supply,demand,closed)
        local function factor(x) return clamp(x.factor*E.pressure(x)*(s.chainsEnabled and x.chainCost or 1),.55,1.65) end
        g.eventEffects[#g.eventEffects+1]={code=ev.code,untilMonth=ev.untilMonth,month=closed+1,delta=(factor(g)/factor(alternative)-1)*100,productionDelta=g.lastHarvest-alternative.lastHarvest}
    end
end
-- Pilot cost-pass-through links. Fixed indicative weights, not actual recipe margins.
W.recipes={FLOUR={WHEAT=.35,BARLEY=.12,OAT=.08},BREAD={FLOUR=.42},CAKE={FLOUR=.13,MILK=.12,EGG=.1,SUGAR=.1},CHEESE={MILK=.48},BUTTER={MILK=.5},MOZZARELLA={BUFFALOMILK=.5},BOTTLEDMILK={MILK=.55},MILK_BOTTLED={MILK=.55},CANOLA_OIL={CANOLA=.5},MILK={SILAGE=.18,DRYGRASS_WINDROW=.08},BUFFALOMILK={SILAGE=.18,DRYGRASS_WINDROW=.08},GOATMILK={SILAGE=.12,DRYGRASS_WINDROW=.12},EGG={WHEAT=.12,BARLEY=.12,MAIZE=.12}}
-- Runtime recipe data is read-only. Derive indicative cost weights from base
-- input and output values, aggregate alternate recipes by nominal throughput.
-- The passthrough is capped; not a replacement for production accounting.
function W.recipeMap(s,name) return (s.recipeLinks and s.recipeLinks[name]) or W.recipes[name] end
function W.buildLinks(recipes)
    local accum,weights={},{}
    for _,r in ipairs(recipes) do
        local totalInput,totalOutput=0,0
        for _,v in ipairs(r.inputs) do totalInput=totalInput+v.value end
        for _,v in ipairs(r.outputs) do totalOutput=totalOutput+v.value end
        if totalInput>0 and totalOutput>0 then
            local pass=math.min(.65,totalInput/totalOutput*.65)
            for _,out in ipairs(r.outputs) do
                if out.managed then
                    local weight=math.max(.000001,out.value*(r.cycles or 1)); accum[out.name]=accum[out.name] or {}; weights[out.name]=(weights[out.name] or 0)+weight
                    for _,raw in ipairs(r.inputs) do
                        if raw.managed and raw.name~=out.name then accum[out.name][raw.name]=(accum[out.name][raw.name] or 0)+pass*raw.value/totalInput*weight end
                    end
                end
            end
        end
    end
    local links={}
    for name,map in pairs(accum) do
        links[name]={}; for input,v in pairs(map) do links[name][input]=v/weights[name] end
    end
    return links
end
-- Only complete, single-output runtime recipes participate in this pilot.
-- Recipe weights use nominal throughput, not the actual volume produced by a player factory.
function W.buildIndustry(recipes)
    local out={}
    for _,r in ipairs(recipes) do
        local product=#r.outputs==1 and r.outputs[1] or nil
        if product and product.managed and E.valid(product.amount) and product.amount>0 and not E.virtualReference[product.name] then
            local valid=#r.inputs>0; local cost=0
            for _,v in ipairs(r.inputs) do if not v.managed or v.name==product.name or not E.valid(v.amount) or v.amount<=0 then valid=false end; cost=cost+v.value end
            if valid and cost>0 and product.value>0 then
                local a=out[product.name] or {}; out[product.name]=a
                a[#a+1]={inputs=r.inputs,outputAmount=product.amount,capacity=math.min(1e9,product.amount*(r.cycles or 1)),cost=cost,outputValue=product.value}
            end
        end
    end
    return out
end
function W.industrySnapshot(s)
    local result={}
    if s.quantityMode then return result end
    if not (s.enabled and s.balanceEnabled and s.chainsEnabled and s.industryEnabled) then return result end
    local function get(n) if not result[n] then result[n]={demand=0,supply=0,orders=0,weight=0} end; return result[n] end
    local names={}; for n in pairs(s.industryRecipes or {}) do names[#names+1]=n end; table.sort(names)
    for _,n in ipairs(names) do
        local g=s.goods[n]; local recipes=s.industryRecipes[n]
        if g and (not s.activeNames or s.activeNames[n]) then
            local total,orders,activity,availability,margin=0,0,0,0,0
            for _,r in ipairs(recipes) do total=total+r.capacity end
            local row=get(n); local base=g.industryCapacityBase>0 and g.industryCapacityBase or total
            row.capacityBase=base; row.capacity=clamp(total/math.max(1,base),.5,1.5)
            for _,r in ipairs(recipes) do
                local share=r.capacity/total; local available=1; local inputCost=0; local valid=true
                for _,v in ipairs(r.inputs) do
                    local raw=s.goods[v.name]
                    if not raw or (s.activeNames and not s.activeNames[v.name]) then valid=false; break end
                    local fill=raw.lastDesired>0 and clamp(1-(raw.virtualUnmet or 0)/raw.lastDesired,0,1) or 1
                    available=math.min(available,clamp((raw.stock-.4)/.6,0,1)*.65+.35,fill)
                    inputCost=inputCost+v.value*clamp(raw.factor*E.pressure(raw)*(raw.chainCost or 1),.55,1.65)
                end
                if valid then
                    local price=clamp(g.factor*E.pressure(g)*(g.chainCost or 1),.55,1.65)
                    local profitability=clamp(price-inputCost/r.cost,-.8,.8)
                    local wanted=clamp(1+.65*(g.demand-1)+.30*profitability,.65,1.35)*row.capacity
                    local made=clamp(wanted*available,0,1.6)
                    orders=orders+share*wanted; activity=activity+share*made; availability=availability+share*available; margin=margin+share*profitability
                    for _,v in ipairs(r.inputs) do
                        local raw=get(v.name); local weight=r.capacity*v.value/r.cost
                        raw.orders=raw.orders+weight*(wanted-1); raw.weight=raw.weight+weight
                    end
                end
            end
            row.activity=activity; row.availability=availability; row.margin=margin; row.orderIndex=orders
            -- Supply and demand enter the existing balance exactly once; no extra price multiplier.
            row.supply=clamp(.24*(activity-1),-.24,.12)
        end
    end
    for _,r in pairs(result) do if r.weight>0 then r.demand=clamp(.24*r.orders/r.weight,-.12,.12) end end
    return result
end
function W.chainSnapshot(s)
    local out={}
    for name,g in pairs(s.goods) do
        local map=W.recipeMap(s,name); local target=1
        if s.enabled and s.chainsEnabled and map then
            local keys={}; for input in pairs(map) do keys[#keys+1]=input end; table.sort(keys)
            for _,input in ipairs(keys) do local raw=s.goods[input]; if raw and (not s.activeNames or s.activeNames[input]) then target=target+map[input]*(clamp(raw.factor*(s.balanceEnabled and E.pressure(raw) or 1)*(raw.chainCost or 1),.55,1.65)-1) end end
        end
        out[name]=(s.quantityMode and s.quantityRefs and s.quantityRefs[name]) and 1 or (s.enabled and s.chainsEnabled and map) and clamp(.6*(g.chainCost or 1)+.4*target,.75,1.3) or 1
    end
    return out
end
local eventDE={[1]='Ernteausfallrisiko',[2]='Produktionsstoerung',[3]='Nachfrageboom',[4]='Nachfrageeinbruch'}
local eventEN={[1]='Crop failure risk',[2]='Production disruption',[3]='Demand boom',[4]='Demand slump'}
function W.eventLabel(code,de) return (de and eventDE[code] or eventEN[code]) or '' end
function W.pendingNews(s,g)
    if s.eventsEnabled and s.worldEnabled and s.virtualEnabled and s.balanceEnabled and g.rumorCode>0 and g.rumorResult==0 then return 'Geruecht: Vorwarnung '..W.eventLabel(g.rumorCode,true) end
end
function W.news(s,name,de)
    local g=s.goods[name]; if not g then return nil end
    local active=W.activeEvents(s,g,s.month); if #active>0 then return (de and 'Bestaetigte Marktmeldung: ' or 'Confirmed market event: ')..W.eventLabel(active[1].code,de) end
    if s.worldEnabled and s.virtualEnabled and s.balanceEnabled and s.eventsEnabled and g.rumorCode>0 then
        if g.rumorResult==0 then return (de and 'Geruecht: Vorwarnung ' or 'Rumor: pending ')..W.eventLabel(g.rumorCode,de) end
        if g.rumorResult==2 and g.rumorResolved==s.month-1 then return de and 'Analyse: Geruecht nicht bestaetigt' or 'Analysis: rumor not confirmed' end
    end
    if s.worldEnabled and s.virtualEnabled and s.balanceEnabled and (W.multiCrop(s,name) or W.crops[name]) and g.lastYield<.85 then
        local last=0; for m in pairs((W.multiCrop(s,name) or W.crops[name]).harvest) do last=math.max(last,m) end
        if g.yieldYear==math.floor(s.month/12) and s.month%12<=last then return de and 'Analyse: schwache kommende Ernte moeglich' or 'Analysis: weak upcoming harvest possible' end
        return de and 'Marktbericht: schwacher letzter Ertrag' or 'Market report: weak previous yield'
    end
    if s.worldEnabled and s.virtualEnabled and s.balanceEnabled and (W.multiCrop(s,name) or W.crops[name]) and g.areaFactor>1.12 then return de and 'Analyse: grosse Anbauflaeche (Ueberangebot moeglich)' or 'Analysis: high acreage (possible oversupply)' end
    if s.balanceEnabled and g.stock<.78 then return de and 'Analyse: weitere Knappheit moeglich' or 'Analysis: further shortages possible' end
    if s.balanceEnabled and g.stock>1.22 then return de and 'Analyse: Ueberangebot moeglich' or 'Analysis: possible oversupply' end
    if s.chainsEnabled and W.recipeMap(s,name) and math.abs((g.chainCost or 1)-1)>.015 then return de and 'Analyse: Rohstoffkosten veraendert' or 'Analysis: input costs changed' end
    return de and 'Marktbericht: keine deutlichen Warnsignale' or 'Market report: no strong warning signals'
end
-- Monte Carlo scenarios use an independent synthetic stream, never the live
-- world seed or the hidden future event schedule. Empirical central 80% of this
-- model ensemble, not a statistically calibrated real-world prediction interval.
-- One joint ensemble per observable state, reused across goods and quote refreshes.
-- Live RNG seeds, historical prices and UI state never enter the scenario seed.
local forecastCache=setmetatable({}, {__mode='k'})
local function sortedKeys(t)
    local keys={}; for k in pairs(t or {}) do keys[#keys+1]=k end
    table.sort(keys,function(a,b) return tostring(a)<tostring(b) end); return keys
end
local function publicSignature(t,parts)
    for _,k in ipairs(sortedKeys(t)) do
        if k~='seed' and k~='worldSeed' and k~='history' and k~='eventEffects' and k~='tradeHistory' and k~='live' and k~='liveRestore' and k~='watch' and k~='quantityGraph' and k~='forecastObserved' and k~='forecastPublicEvents' and k~='contractBoard' then
            local v=t[k]; parts[#parts+1]=tostring(k)
            if type(v)=='table' then parts[#parts+1]='{'; publicSignature(v,parts); parts[#parts+1]='}'
            else parts[#parts+1]=tostring(v) end
        end
    end
end
local function clonePublic(t)
    local out={}
    for k,v in pairs(t) do
        if k~='seed' and k~='worldSeed' and k~='history' and k~='eventEffects' and k~='tradeHistory' and k~='live' and k~='liveRestore' and k~='watch' and k~='quantityGraph' and k~='forecastObserved' and k~='forecastPublicEvents' and k~='contractBoard' then out[k]=type(v)=='table' and clonePublic(v) or v end
    end
    return out
end
function W.scenario(s,trial)
    local t=clonePublic(s)
    t.forecastScenario=true
    if s.live then
        t.forecastObserved=LELiveMarket.observations(s);t.forecastPublicEvents=LELiveMarket.publicEvents(s);if s.live.activeCatalog then t.activeNames=clonePublic(s.live.activeCatalog) end
    end
    t.worldSeed=E.hash('forecast-v2:'..s.month..':'..trial,15821)
    for name,g in pairs(t.goods) do g.seed=E.hash(name,t.worldSeed); g.history={} end
    return t
end
local function modelFactor(s,g,name)
    local q=s.live and s.live.rows[name]
    if q and LELiveMarket then return clamp(g.factor*LELiveMarket.pressure(q)*(s.chainsEnabled and not q.manufactured and g.chainCost or 1),.55,1.65) end
    return clamp(g.factor*(s.balanceEnabled and E.pressure(g) or 1)*(s.chainsEnabled and (g.chainCost or 1) or 1),.55,1.65)
end
-- Estimated coverage: accessible market reserve plus farm inventory. Farm
-- inventory is not guaranteed to be offered, so this is not a delivery promise.
function W.coverage(s,name)
    local g=s.goods[name]; local ref=E.reference(s,name)
    if not (s.worldEnabled and s.virtualEnabled and s.balanceEnabled and g and ref and g.farmStock>=0) then return nil end
    local desired=g.lastDesired>0 and g.virtualReferenceUsed>0 and g.lastDesired/g.virtualReferenceUsed*ref or ref
    if g.ledgerActive==1 and g.lastDesired>0 then desired=g.lastDesired end
    return (g.farmStock+(g.ledgerActive==1 and g.tradeStock or math.max(0,g.stock-.4)*ref*5))/math.max(1,desired)
end
function W.tradeCoverage(s,name)
    local g=s.goods[name]; if not g or g.ledgerActive~=1 or not W.ledgerApplies(s,name) then return nil end
    return g.tradeStock/math.max(1,g.lastDesired)
end
function W.harvestDistance(s,name)
    local crop=W.cropFor(s,name); if not crop then return nil end
    local distance=12
    for period in pairs(crop.harvest) do distance=math.min(distance,(period-s.month%12)%12) end
    return distance
end
local function percentile(a,index) table.sort(a); return a[index] end
-- These top-level records are UI planning / contractual bookkeeping only;
-- native receipts enter the model through the actual observed goods ledger.
local nonEconomic={contracts=true,contractSeq=true,contractRelations=true,contractVirtual=true,contractVirtualOpen=true,contractPriority=true,contractAuto=true,contractBoard=true,farmPlanning=true,farmFieldPlan=true}
local function forecastSignature(s)
    local model={};for k,v in pairs(s)do if not nonEconomic[k] then model[k]=v end end
    local parts={};publicSignature(model,parts)
    if s.live then publicSignature(LELiveMarket.observations(s),parts);publicSignature(LELiveMarket.publicEvents(s),parts) end
    return table.concat(parts,'\31')
end
local function cloneCheckpoint(t,seen)
    seen=seen or {};if seen[t] then return seen[t] end
    local out={};seen[t]=out
    for k,v in pairs(t)do out[k]=type(v)=='table' and cloneCheckpoint(v,seen) or v end
    return out
end
local jobs=setmetatable({}, {__mode='k'})
-- Immutable start and end checkpoints let 6 -> 12 -> 24 months continue
-- the exact same 31/61 independent paths instead of repeating their prefixes.
local function prepareEnsemble(s,horizon,signature,cached)
    local base,goods={},{}
    for name,g in pairs(s.goods)do if not s.activeNames or s.activeNames[name] then base[name]=modelFactor(s,g,name);goods[name]=true end end
    local model={};for k,v in pairs(s)do if not nonEconomic[k] then model[k]=v end end
    local prefix=cached and cached.signature==signature and cached.states and cached.horizon<horizon and cached or nil
    return {signature=signature,horizon=horizon,month=s.month,base=base,names=sortedKeys(goods),trials=s.liveEnabled and 31 or 61,prefix=prefix,template=not prefix and W.scenario(model,1) or nil}
end
local function computeEnsemble(p,yieldStep)
    local out,states={},{};local trials=p.trials;local median=math.floor(trials/2)+1;local lower=math.floor(trials*.10)+1;local upper=trials-lower+1
    local first=p.prefix and p.prefix.horizon+1 or 1
    for _,name in ipairs(p.names)do
        local a={};out[name]=a
        for i=1,first-1 do a[i]=p.prefix.goods[name][i] end
        for i=first,p.horizon do a[i]={prices={},coverage={},pressure={},base={},chain={},residual={},flows={}} end
    end
    for trial=1,trials do
        local t=cloneCheckpoint(p.prefix and p.prefix.states[trial] or p.template)
        if not p.prefix then
            t.worldSeed=E.hash('forecast-v2:'..p.month..':'..trial,15821)
            for name,g in pairs(t.goods)do g.seed=E.hash(name,t.worldSeed) end
        end
        for i=first,p.horizon do
            assert(E.advance(t,p.month+i))
            for name,a in pairs(out) do
                local g=t.goods[name]
                local residual=(E.hash('native-residual:'..name..':'..i,t.worldSeed)/2147483647*2-1)*.025*math.sqrt(i)
                a[i].prices[trial]=modelFactor(t,g,name)/p.base[name]*(1+residual)
                a[i].residual[trial]=residual;a[i].pressure[trial]=t.balanceEnabled and E.pressure(g) or 1;a[i].base[trial]=g.factor;a[i].chain[trial]=t.chainsEnabled and g.chainCost or 1
                if g.ledgerActive==1 and g.ledgerMonth==t.month-1 then
                    a[i].flows[trial]={offer=g.tradeOffer,sold=g.virtualSold,desired=g.lastDesired,bought=g.virtualBought,unmet=g.virtualUnmet,stock=g.tradeStock,harvest=g.lastHarvest,coverage=W.tradeCoverage(t,name),player=g.tradePlayer,exports=g.tradeExport,target=g.tradeTargetLitres,safety=g.tradeSafety,expectedUse=g.tradeExpectedUse,expectedDelivery=g.tradeExpectedDelivery,restockOrder=g.tradeRestockOrder,restockFilled=g.tradeRestockFilled,procurement=g.tradeProcurement,release=g.tradeReleasePlan,farm=g.farmStock,productionFactor=g.farmProductionFactor}
                end
                local coverage=W.coverage(t,name);if coverage then a[i].coverage[#a[i].coverage+1]=coverage end
            end
            if yieldStep then yieldStep() end
        end
        -- Bound memory on huge filltype catalogs; no continuation after 24m.
        if p.horizon<24 and #p.names*trials<=12000 then states[trial]=t end
    end
    for _,name in ipairs(p.names)do local a=out[name]
        for i=first,p.horizon do local q=a[i]
            local order={};for j=1,trials do order[j]=j end
            table.sort(order,function(x,y)if q.prices[x]==q.prices[y] then return x<y end;return q.prices[x]<q.prices[y] end)
            local mid=order[median]
            a[i]={month=p.month+i,price=q.prices[mid],low=q.prices[order[lower]],high=q.prices[order[upper]],coverage=#q.coverage==trials and percentile(q.coverage,median) or nil,pressure=q.pressure[mid],base=q.base[mid],chain=q.chain[mid],residual=q.residual[mid],flow=q.flows[mid]}
        end
        if yieldStep then yieldStep() end
    end
    return {signature=p.signature,goods=out,horizon=p.horizon,states=#states==trials and states or nil}
end
local function ensemble(s,horizon)
    local signature=forecastSignature(s);local cached=forecastCache[s]
    if cached and cached.signature==signature and cached.horizon>=horizon then return cached.goods end
    local result=computeEnsemble(prepareEnsemble(s,horizon,signature,cached));forecastCache[s]=result
    return result.goods
end
-- The in-game UI requests a non-blocking result. Simulation-only callers
-- keep the synchronous API; no forecast uses a partially computed ensemble.
local function requestEnsemble(s,horizon)
    local signature=forecastSignature(s);local cached=forecastCache[s]
    if cached and cached.signature==signature and cached.horizon>=horizon then return cached.goods end
    local job=jobs[s]
    if not job or job.signature~=signature then
        local p=prepareEnsemble(s,horizon,signature,cached)
        job={signature=signature,horizon=horizon,thread=coroutine.create(function()return computeEnsemble(p,coroutine.yield)end)};jobs[s]=job
    end
    return nil
end
function W.forecastPending(s)return jobs[s]~=nil end
function W.cancelForecast(s)if s then jobs[s]=nil;forecastCache[s]=nil end end
function W.pumpForecast(s,steps)
    local job=jobs[s];if not job then return false end
    local cached=forecastCache[s]
    if cached and cached.signature==job.signature and cached.horizon>=job.horizon then jobs[s]=nil;return true end
    for i=1,steps or 1 do
        local ok,result=coroutine.resume(job.thread)
        if not ok then jobs[s]=nil;return false,result end
        if coroutine.status(job.thread)=='dead' then
            jobs[s]=nil
            if result.signature==forecastSignature(s) then forecastCache[s]=result end
            return true -- refresh pending UI even when a stale result was dropped
        end
    end
    return false
end
-- Shared public six-month scenario for future purchasing. Treat forecasted
-- receipts as uncertain; this does not add accepted contracts to stocks.
function W.contractProjection(s)
    if not s.live or not s.goods or not s.worldSeed then return nil end
    return ensemble(s,6)
end
function W.forecast(s,name,price,horizon,async)
    horizon=horizon or 6; if horizon~=6 and horizon~=12 and horizon~=24 then return nil end
    if not s.goods[name] or not E.valid(price) or price<=0 then return nil end
    local values;if async then values=requestEnsemble(s,horizon) else values=ensemble(s,horizon) end
    local ratios=values and values[name];if not ratios then return nil end
    local result={};local g=s.goods[name];local adjusted=price*modelFactor(s,g)/modelFactor(s,g,name)
    for i=1,horizon do local q=ratios[i]; result[i]={month=q.month,price=q.price*adjusted,low=q.low*adjusted,high=q.high*adjusted,coverage=q.coverage,pressure=q.pressure,base=q.base,chain=q.chain,residual=q.residual,flow=q.flow and clonePublic(q.flow) or nil} end
    if (s.liveProfile or 0)>=4 then
        -- Provisional dispersion margin, NOT a calibrated coverage guarantee.
        for _,q in ipairs(result) do q.low=math.max(0,q.price-(q.price-q.low)*1.35);q.high=q.price+(q.high-q.price)*1.35 end
    end
    return result
end
-- UI-only batch projection using the same median and adjustment as W.forecast.
-- Requests are {name={price=liveQuote,months=harvestDistance}}.
function W.harvestPrices(s,requests,async)
    local out,maximum={},0
    for name,r in pairs(requests or {})do if s.goods[name] and E.valid(r.price) and r.price>0 then maximum=math.max(maximum,math.max(1,math.min(24,r.months or 6)));out[name]=r.price end end
    if maximum==0 or not s.forecastEnabled then return out end
    local horizon=maximum<=6 and 6 or maximum<=12 and 12 or 24;local values;if async then values=requestEnsemble(s,horizon) else values=ensemble(s,horizon) end
    if not values then return {} end
    for name,p in pairs(out)do local r=requests[name];local h=math.floor(math.max(1,math.min(24,r.months or 6)));local q=values[name] and values[name][h];local g=s.goods[name]
        if q then out[name]=q.price*p*modelFactor(s,g)/modelFactor(s,g,name)end
    end
    return out
end
-- Small independent smoke test, safe to run in-game without changing live state.
function W.selftest()
    local s=E.new(0,1234); W.init(s); s.enabled=true; s.worldEnabled=true; s.virtualEnabled=true; s.chainsEnabled=true; s.eventsEnabled=false
    local g=s.goods.WHEAT; local harvested=0
    for m=1,12 do assert(E.advance(s,m)); local r=g.virtualReferenceUsed; assert(math.abs(g.lastOpeningFarm+g.lastHarvest-g.virtualSold-g.lastLoss-g.farmStock)<.001); assert(g.stock>=.4 and g.stock<=1.6); assert(g.virtualBought<=g.lastDesired+.001); if (m-1)%12~=4 and (m-1)%12~=5 then assert(g.lastHarvest==0) end; harvested=harvested+g.lastHarvest; assert(r>0) end
    assert(harvested>0); local seed=g.seed; local stock=g.farmStock; local f=W.forecast(s,'WHEAT',1000); assert(#f==6 and f[6].low<f[6].price and f[6].high>f[6].price); assert(g.seed==seed and g.farmStock==stock)
    local a,b=E.new(0,1234),E.new(0,1234)
    for _,v in ipairs({a,b}) do
        v.enabled=true; v.worldEnabled=true; v.virtualEnabled=true; v.eventsEnabled=true; v.chainsEnabled=true; v.linksEnabled=true
        for n in pairs(E.virtualReference) do E.ensure(v,n) end
        E.ensure(v,'FLOUR'); E.ensure(v,'BREAD')
    end
    for m=1,120 do
        assert(E.advance(a,m))
        for name in pairs(E.virtualReference) do local q=a.goods[name]; assert(q.farmStock>=0 and q.stock>=.4 and q.stock<=1.6); assert(math.abs(q.lastOpeningFarm+q.lastHarvest-q.virtualSold-q.lastLoss-q.farmStock)<.001); assert(math.abs(q.virtualStockDelta-(q.virtualSold-q.virtualBought)/(q.virtualReferenceUsed*5))<.000001) end
    end
    assert(E.advance(b,120)); assert(math.abs(a.goods.WHEAT.farmStock-b.goods.WHEAT.farmStock)<.001)
    local c=E.new(0,444); c.enabled=true; c.chainsEnabled=true; E.ensure(c,'FLOUR'); E.ensure(c,'BREAD'); c.goods.WHEAT.factor=1.5
    local first=W.chainSnapshot(c); assert(first.FLOUR>1 and first.BREAD==1); c.goods.FLOUR.chainCost=first.FLOUR; assert(W.chainSnapshot(c).BREAD>1)
    local q=c.goods.WHEAT; q.eventCode=1; q.eventSeverity=.3; q.eventUntil=6; q.lastYield=1; q.yieldYear=0; c.eventsEnabled=true
    local reduced=W.production(c,'WHEAT',q,100000,4,1,true); c.eventsEnabled=false; local normal=W.production(c,'WHEAT',q,100000,4,1,true); assert(math.abs(reduced/normal-.7)<.00001)
    local p=E.new(0,1234); p.enabled=true; p.worldEnabled=true; p.virtualEnabled=true; p.fieldArea=100; p.regionMode='auto'; p.goods.WHEAT.factor=1.6; p.goods.BARLEY.factor=.7
    W.plan(p,0); assert(p.goods.WHEAT.areaFactor>1 and p.goods.BARLEY.areaFactor<1)
    local area=24*p.goods.WHEAT.areaFactor+17*p.goods.BARLEY.areaFactor; assert(math.abs(area-41)<.00001)
    local links=W.buildLinks({{inputs={{name='WHEAT',value=5,managed=true}},outputs={{name='FLOUR',value=10,managed=true}},cycles=100}})
    assert(math.abs(links.FLOUR.WHEAT-.325)<.00001)
    return '120 months deterministic; harvest, farm/market conservation, demand, events, area allocation, recipe links, chain lag, forecast isolation'
end

-- Paired experiments with identical opening stock, RNG and calendar. The
-- results measure the isolated mechanism, not a promise of net future returns.
function W.audit()
    local rows={}; local function check(label,a,b,sign)
        assert((a-b)*sign>0.000001,label..': '..a..' vs '..b)
        rows[#rows+1]={label=label,changed=a,baseline=b}
    end
    local function state(name,month)
        local s=E.new(month or 0,1234,false); s.enabled=true; s.worldEnabled=true; s.virtualEnabled=true; s.eventsEnabled=true; s.chainsEnabled=true; local g=E.ensure(s,name); g.farmStock=0; g.yieldYear=0; return s,g
    end
    local s,g=state('WHEAT'); g.stock=1.5; local high=E.pressure(g); g.stock=1; check('high stock',high,E.pressure(g),-1); g.stock=.4; check('low stock',E.pressure(g),1,1)
    local function flow(code,sev,name,month,stock)
        local s,g=state(name,month); g.stock=stock or 1; g.eventCode=code; g.eventSeverity=sev; g.eventUntil=month+4; W.flow(s,name,g,E.reference(s,name),1,1,month); return E.pressure(g),g
    end
    local normal=flow(0,0,'MILK',0); check('demand slump',flow(4,.3,'MILK',0),normal,-1); check('demand boom',flow(3,.3,'MILK',0),normal,1); check('production disruption',flow(2,.3,'MILK',0),normal,1)
    local _,a=flow(1,.3,'WHEAT',4); local _,b=flow(0,0,'WHEAT',4); check('crop failure litres',a.lastHarvest,b.lastHarvest,-1)
    local _,empty=flow(0,0,'WHEAT',0,.4); assert(empty.virtualUnmet>0 and empty.virtualSold==0); rows[#rows+1]={label='shortage unmet litres',changed=empty.virtualUnmet,baseline=0}; check('shortage price pressure',E.pressure(empty),1,1)
    -- Concurrent production loss and demand slump of equal size offset in a
    -- balanced continuous market (hold seasonal demand adjustment fixed).
    local t,q=state('MILK',0); assert(W.startEvent(t,'MILK',q,0,2,.2,4)); assert(W.startEvent(t,'MILK',q,0,4,.2,4)); assert(not W.startEvent(t,'MILK',q,0,4,.2,4)); local pr,dem=W.effects(q,0,true); assert(math.abs(pr-dem)<1e-8); W.flow(t,'MILK',q,E.reference(t,'MILK'),1,1/1.035,0); assert(math.abs(E.pressure(q)-1)<1e-8); rows[#rows+1]={label='offsetting concurrent events',changed=E.pressure(q),baseline=1}
    -- Long-term normalisation of the abstract price factor in a paired state;
    -- compare distance to equilibrium after 36 months, not exact fixed price.
    local t,q=state('FLOUR'); t.eventsEnabled=false; t.worldEnabled=false; t.virtualEnabled=false; t.balanceEnabled=false; t.chainsEnabled=false; q.factor=1.6; E.advance(t,36); check('normalisation distance',math.abs(q.factor-1),.6,-1)
    g.eventCode,g.eventSeverity,g.eventUntil=4,.3,2; local _,active=W.effects(g,1,true); local _,expired=W.effects(g,2,true); check('event expiry demand',expired,active,1); assert(expired==1)
    for _,prob in ipairs({1,0}) do local t,q=state('WHEAT'); q.rumorCode=3; q.rumorDue=2; q.rumorProbability=prob; q.rumorSeverity=.3; W.event(t,'WHEAT',q,1); assert(q.eventCode==0); W.event(t,'WHEAT',q,2); assert(q.rumorResult==(prob==1 and 1 or 2)); local _,d=W.effects(q,2,true); assert(math.abs(d-(prob==1 and 1.3 or 1))<1e-8); W.event(t,'WHEAT',q,3); assert(q.eventCode==(prob==1 and 3 or 0)); rows[#rows+1]={label=prob==1 and 'rumor confirmed once' or 'rumor rejected',changed=d,baseline=1} end
    -- Public probability changes forecast ensemble; actual RNG remains untouched.
    local t,q=state('MILK'); q.rumorCode=4; q.rumorDue=1; q.rumorProbability=1; q.rumorSeverity=.35; local f=W.forecast(t,'MILK',1000); q.rumorProbability=0; local k=W.forecast(t,'MILK',1000); check('rumor forecast month 2',f[2].price,k[2].price,-1); assert(q.eventCode==0 and q.rumorResult==0)
    q.rumorProbability=.5; local mix=W.forecast(t,'MILK',1000); local yes=0
    for trial=1,61 do local v=W.scenario(t,trial); W.event(v,'MILK',v.goods.MILK,1); if v.goods.MILK.rumorResult==1 then yes=yes+1 end end
    assert(yes>12 and yes<49); rows[#rows+1]={label='uncertain rumor confirmations / 61',changed=yes,baseline=30.5}
    assert(mix[2].high-mix[2].low>k[2].high-k[2].low); rows[#rows+1]={label='uncertain rumor interval width EUR',changed=mix[2].high-mix[2].low,baseline=k[2].high-k[2].low}
    return rows
end

-- Industry pilot: independent paired experiments, never mutate live state.
function W.industryAudit()
    local s=E.new(0,27272,false); s.enabled=true; s.worldEnabled=true; s.virtualEnabled=true; s.balanceEnabled=true; s.chainsEnabled=true; s.industryEnabled=true
    local wheat=E.ensure(s,'WHEAT'); local flour=E.ensure(s,'LE_TEST_FLOUR'); local bread=E.ensure(s,'LE_TEST_BREAD')
    local function recipe(raw,out,capacity)
        return {inputs={{name=raw,value=10,amount=2,managed=true}},outputs={{name=out,value=20,amount=1,managed=true}},cycles=capacity}
    end
    local recipes={recipe('WHEAT','LE_TEST_FLOUR',100),recipe('LE_TEST_FLOUR','LE_TEST_BREAD',100)}
    s.industryRecipes=W.buildIndustry(recipes); s.recipeLinks=W.buildLinks(recipes)
    local rows={}; local function case(label,a,b,sign) assert(E.valid(a) and E.valid(b) and (a-b)*sign>1e-8,label); rows[#rows+1]={label=label,changed=a,baseline=b} end
    local normal=W.industrySnapshot(s); assert(math.abs(normal.WHEAT.demand)<1e-8 and math.abs(normal.LE_TEST_FLOUR.activity-1)<1e-8)
    bread.demand=1.4; local higher=W.industrySnapshot(s); case('bread demand -> flour order index',higher.LE_TEST_FLOUR.demand,normal.LE_TEST_FLOUR.demand,1)
    assert(higher.WHEAT.demand==normal.WHEAT.demand) -- no intra-month recursion
    flour.demand=1+higher.LE_TEST_FLOUR.demand; local nextMonth=W.industrySnapshot(s); case('lagged flour demand -> wheat order index',nextMonth.WHEAT.demand,normal.WHEAT.demand,1)
    bread.demand=1; flour.demand=1; wheat.stock=.4; wheat.lastDesired=100; wheat.virtualUnmet=75
    local shortage=W.industrySnapshot(s); case('raw shortage -> lower production index',shortage.LE_TEST_FLOUR.activity,normal.LE_TEST_FLOUR.activity,-1)
    case('raw shortage -> lower output supply index',shortage.LE_TEST_FLOUR.supply,normal.LE_TEST_FLOUR.supply,-1)
    wheat.stock=1; wheat.lastDesired=0; wheat.virtualUnmet=0; wheat.factor=1.5
    local costly=W.industrySnapshot(s); case('higher input price -> reduced production index',costly.LE_TEST_FLOUR.activity,normal.LE_TEST_FLOUR.activity,-1)
    wheat.factor=1; flour.industryCapacityBase=100; recipes[1].cycles=150; s.industryRecipes=W.buildIndustry(recipes)
    local expanded=W.industrySnapshot(s); case('capacity expansion -> higher wheat demand index',expanded.WHEAT.demand,normal.WHEAT.demand,1)
    s.industryEnabled=false; assert(next(W.industrySnapshot(s))==nil); s.industryEnabled=true
    -- Deliberate cycle; one common snapshot per step, capped impulses and existing price bounds.
    recipes[#recipes+1]=recipe('LE_TEST_BREAD','LE_TEST_FLOUR',20); s.industryRecipes=W.buildIndustry(recipes); s.recipeLinks=W.buildLinks(recipes)
    for i=1,1200 do assert(E.advance(s,i)); for _,g in pairs(s.goods) do assert(g.stock>=.4 and g.stock<=1.6 and g.supply>=.6 and g.supply<=1.5 and g.demand>=.6 and g.demand<=1.5 and math.abs(g.industryDemand)<=.120001 and g.industrySupply>=-.240001 and g.industrySupply<=.120001 and E.effective(g,i,0,true,true)>=.55 and E.effective(g,i,0,true,true)<=1.65) end end
    rows[#rows+1]={label='cycle stability months',changed=1200,baseline=0}
    return rows
end

-- Pure, reproducible ledger stress audit, does not touch the live save.
function W.ledgerAudit()
    local function near(a,b) assert(math.abs(a-b)<math.max(.00001,math.abs(a)*1e-10),tostring(a)..' ~= '..tostring(b)) end
    local sold,bought,unmet,stock,exports=W.tradeSettlement(6000,0,5000,0,30000)
    near(sold,0); near(bought,5000); near(unmet,0); near(stock,1000); near(exports,0)
    sold,bought,unmet,stock,exports=W.tradeSettlement(1000,0,5000,0,30000)
    near(bought,1000); near(unmet,4000); near(stock,0); assert(W.tradePressure(stock,5000,5000,unmet)>W.tradePressure(1000,5000,5000,0))
    sold,bought,unmet,stock,exports=W.tradeSettlement(0,1000,5000,4000,30000)
    near(sold,1000); near(bought,5000); near(unmet,0); near(stock,0)
    sold,bought,unmet,stock,exports=W.tradeSettlement(30000,10000,5000,12000,30000)
    near(sold,0); near(bought,5000); near(stock,30000); near(exports,7000)
    local s=E.new(0,5643,false); s.enabled=true;s.worldEnabled=true;s.virtualEnabled=true;s.ledgerEnabled=true;s.salesImpactEnabled=true;s.eventsEnabled=true
    for n in pairs(E.virtualReference) do E.ensure(s,n) end
    for i=1,240 do
        if i%7==0 then E.recordSale(s,'OAT',15000,10000) end
        assert(E.advance(s,i))
        for n in pairs(E.virtualReference) do local g=s.goods[n]
            near(g.tradeOpening+g.virtualSold+g.tradePlayer-g.virtualBought-g.tradeExport,g.tradeStock)
            near(g.lastOpeningFarm+g.lastHarvest-g.virtualSold-g.lastLoss,g.farmStock)
            near(g.lastDesired,g.virtualBought+g.virtualUnmet)
            assert(g.tradeStock>=0 and g.farmStock>=0 and g.virtualSold<=g.tradeOffer+.00001 and g.tradePressure>=.72 and g.tradePressure<=1.35)
        end
    end
    assert(W.tradeTarget('GOATMILK')==.5 and W.tradeCapacity('GOATMILK')==1 and W.tradeCapacity('WHEAT')==6)
    for n in pairs(W.perishable) do local g=s.goods[n]; assert(g.tradeStock<=g.virtualReferenceUsed*W.tradeCapacity(n)+.00001) end
    return '240 months x 9 goods; reserve draw, unmet demand, player inflow, exports, milk-specific cap and conservation'
end

-- Deterministic paired tests; never touch the live save or station objects.
function W.stockAudit()
    local function near(a,b) assert(math.abs(a-b)<math.max(.00001,math.abs(a)*1e-10),tostring(a)..' ~= '..tostring(b)) end
    local s=E.new(0,24871,false);s.enabled=true;s.worldEnabled=true;s.virtualEnabled=true;s.ledgerEnabled=true;s.eventsEnabled=true
    local g=E.ensure(s,'WHEAT');g.tradeTargetLitres=300000
    local function plan(opening,period,inventory,demand) return W.stockPlan(s,'WHEAT',g,100000,period,opening,100000*(demand or 1),inventory,1,demand or 1,1) end
    local low,high=plan(100000,0,100000),plan(450000,0,100000)
    assert(low.restock>0 and high.restock==0 and high.release>0 and low.procurement>high.procurement)
    local normal=plan(250000,0,100000); g.rumorCode=1;g.rumorDue=2;g.rumorSeverity=.35;g.rumorProbability=.75;g.rumorResult=0
    local risk=plan(250000,0,100000);assert(risk.target>normal.target and risk.restock>normal.restock)
    g.rumorCode=0;local beforeHarvest=plan(150000,3,100000);local offSeason=plan(150000,0,100000);assert(beforeHarvest.expected>offSeason.expected and beforeHarvest.target<offSeason.target and beforeHarvest.restock<offSeason.restock)
    g.rumorCode=1;g.rumorDue=4;g.rumorProbability=.75;g.rumorSeverity=.35;local weak=plan(150000,3,100000);assert(weak.expected<beforeHarvest.expected and weak.target>beforeHarvest.target);g.rumorCode=0
    local higherUse=plan(250000,0,100000,1.3);assert(higherUse.use>normal.use and higherUse.target>normal.target)
    assert(beforeHarvest.expected>0); local sold,bought,unmet,stock,exports,filled=W.policySettlement(0,0,100000,0,beforeHarvest);near(stock,0);near(unmet,100000);near(filled,0)
    sold,bought,unmet,stock,exports,filled=W.policySettlement(100000,200000,100000,0,low);near(bought,100000);near(stock,100000+sold-bought-exports);assert(filled>0 and filled<=low.restock)
    sold,bought,unmet,stock,exports,filled=W.policySettlement(10000,0,100000,90000,low);near(bought,100000);near(stock,0);near(unmet,0);near(filled,0)
    assert(W.policyPressure(0,300000,100000,100000)>W.policyPressure(0,300000,100000,0));assert(W.policyPressure(100000,300000,100000,0)>W.policyPressure(300000,300000,100000,0));near(W.policyPressure(300000,300000,100000,0),1)
    for name in pairs(E.virtualReference) do E.ensure(s,name) end
    for i=1,240 do
        if i%7==0 then s.salesImpactEnabled=true; E.recordSale(s,'OAT',15000,10000) end
        assert(E.advance(s,i))
        for name in pairs(E.virtualReference) do local x=s.goods[name]
            assert(x.tradeSafety>0 and x.tradeSafety<x.tradeTargetLitres and x.tradeTargetLitres<=x.tradeCapacityLitres and x.tradeStock<=x.tradeCapacityLitres+.00001 and x.tradeRestockFilled<=x.tradeRestockOrder+.00001 and x.tradeRestockOrder<=x.virtualReferenceUsed*.65+.00001)
            near(x.tradeOpening+x.virtualSold+x.tradePlayer-x.virtualBought-x.tradeExport,x.tradeStock)
            near(x.virtualBought+x.virtualUnmet,x.lastDesired)
        end
    end
    return 'low/high stock, public rumor, harvest expectation, consumption increase, no phantom inflow, player inflow, monotone pressure, 240 months x 9 goods'
end

-- Focused paired experiments: no live state or native objects are modified.
function W.farmAudit()
    local ref=100000
    local low=W.farmOffer('WHEAT',ref,300000,0,.75,450000,300000,7)
    local high=W.farmOffer('WHEAT',ref,300000,0,1.35,450000,300000,7)
    local scarce=W.farmOffer('WHEAT',ref,300000,0,1.35,20000,300000,7)
    assert(low>0 and high>low and scarce>high and scarce<=300000)
    local harvest=W.farmOffer('WHEAT',ref,0,1200000,1,60000,100000,4)
    assert(harvest>250000 and harvest<1200000)
    local sold,bought,unmet,stock,exports=W.policySettlement(60000,harvest,20000,0,{procurement=60000,capacity=200000,restock=40000})
    assert(sold<harvest and bought==20000 and unmet==0 and stock==100000 and exports==0)
    assert(W.farmOffer('GOATMILK',50000,5000,35000,1,0,25000,4)==40000)
    local function state(need,stock)
        local s=E.new(0,731,false);s.enabled=true;s.worldEnabled=true;s.virtualEnabled=true;s.ledgerEnabled=true
        local g=E.ensure(s,'GOATMILK');g.ledgerActive=1;g.ledgerMonth=0;g.virtualReferenceUsed=50000;g.lastDesired=need;g.tradeStock=stock;g.tradeTargetLitres=25000;g.farmStock=0
        for m=1,12 do g.ledgerMonth=m-1;local prev=g.farmProductionFactor;W.adaptCapacity(s,'GOATMILK',g,50000,m);assert(math.abs(g.farmProductionFactor-prev)<=.025001) end
        return g.farmProductionFactor
    end
    assert(state(70000,0)>1 and state(30000,50000)<1)
    local s=E.new(0,1234,false);s.enabled=true;s.worldEnabled=true;s.virtualEnabled=true;s.ledgerEnabled=true;s.eventsEnabled=false
    local g=E.ensure(s,'WHEAT');g.farmStock=500000;g.tradeStock=100000;g.ledgerActive=1;g.ledgerMonth=-1
    for m=1,12 do assert(E.advance(s,m));assert(math.abs(g.lastLoss-g.farmStorageLoss-g.farmOverflowLoss)<.00001);assert(g.virtualSold<=g.tradeOffer+.00001);assert(g.farmStock>=0) end
    return 'price-sensitive stock release, unaccepted surplus, fresh milk, bounded lagged capacity, separate producer losses'
end

function W.stageAudit()
    local function near(a,b) assert(math.abs(a-b)<.00001,tostring(a)..' ~= '..tostring(b)) end
    local plan={procurement=60000,capacity=200000,restock=40000}
    local r=W.stagedSettlement(60000,0,300000,250000,20000,0,plan)
    assert(#r.rows==12 and r.rows[1].harvest==0 and r.rows[1].sold==0)
    near(r.harvest,300000);near(r.offer,250000);near(r.sold,60000);near(r.stock,100000);near(r.farm,240000)
    assert(r.offer>r.sold)
    local q=W.stagedSettlement(60000,0,300000,250000,20000,0,plan,6)
    for i=1,6 do for k,v in pairs(q.rows[i]) do near(v,r.rows[i][k]) end end
    assert(q.harvest<r.harvest and q.farm<=q.harvest)
    local early=W.stagedSettlement(0,0,300000,250000,20000,0,plan)
    assert(early.rows[1].unmet>0 and early.unmet>0 and early.stock>0)
    local reserve=W.stagedSettlement(0,300000,0,60000,20000,0,plan)
    assert(reserve.rows[1].sold>0 and reserve.unmet==0)
    local overflow=W.stagedSettlement(190000,0,400000,300000,20000,40000,plan)
    for _,x in ipairs({r,q,early,reserve,overflow}) do
        for _,z in ipairs(x.rows) do assert(z.stock>=0 and z.stock<=plan.capacity+.00001 and z.farm>=0 and z.sold<=z.offer+.00001);near(z.desired,z.bought+z.unmet) end
        near(x.desired,x.bought+x.unmet)
    end
    near(190000+overflow.sold+overflow.player-overflow.bought-overflow.exports,overflow.stock)
    near(overflow.harvest-overflow.sold,overflow.farm)
    return '12 ordered intervals; no fresh harvest first interval; stored grain sale; prefix equality; rejection, overflow, early unmet and conservation'
end
