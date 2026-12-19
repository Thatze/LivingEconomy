-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2026 Living Economy contributors
-- Shared twelve-slot regional clearing. No native factory or farm stock writes.
LELiveMarket={}
local L,E,W=LELiveMarket,LEMarketEngine,LEWorldMarket
local legacyAdvance=E.advance
local function clamp(v,a,b) return math.max(a,math.min(b,v)) end
local function keys(t) local a={} for k in pairs(t or {}) do a[#a+1]=k end table.sort(a);return a end
local function copy(t) local a={} for k,v in pairs(t) do a[k]=v end return a end
local function clone(t) local a={} for k,v in pairs(t) do a[k]=type(v)=='table' and clone(v) or v end return a end
local function add(t,k,v) t[k]=(t[k] or 0)+v end
local function sum(t) local a=0 for _,v in pairs(t) do a=a+v end return a end
L.count=12
L.profile=5
-- Additional regional primary sources. Reference throughput is a gameplay
-- proxy, not measured acreage or a census. Only catalogued primary goods.
L.primary={SORGHUM=.75,SUNFLOWER=.60,SOYBEAN=.70,RICE=.60,RICELONGGRAIN=.45,SUGARBEET=2,POTATO=1.5,SUGARCANE=1.3,GRAPE=.55,OLIVE=.45,WOOL=.20,COTTON=.45,STRAW=.75,GRASS_WINDROW=2,DRYGRASS_WINDROW=3,SUGARBEET_CUT=0}
function L.rawSources(s)
    local a={};if (s.liveProfile or L.profile)<2 then return a end
    local wheat=(s.multiCrops and W.reference(s,'WHEAT',100000*(s.regionScale or 1))) or E.reference(s,'WHEAT') or 100000*(s.regionScale or 1)
    for n,v in pairs(L.primary) do
        if v>0 and s.goods[n] and (not s.activeNames or s.activeNames[n]) and not (s.industryRecipes and s.industryRecipes[n]) then a[n]=math.max(1000,wheat*v) end
    end
    if (s.liveProfile or L.profile)>=3 then
        for n,v in pairs({CARROT=.65,PARSNIP=.4,BEETROOT=.45,PEA=.35,GREENBEAN=.35,ONION=.6,SPINACH=.3,STRAWBERRY=.18,TOMATO=.25,LETTUCE=.2}) do
            if s.goods[n] and (not s.activeNames or s.activeNames[n]) and not (s.industryRecipes and s.industryRecipes[n]) then a[n]=math.max(1000,wheat*v) end
        end
    end
    if (s.liveProfile or L.profile)>=4 then
        for n,v in pairs({NAPACABBAGE=.25,SPRING_ONION=.15,CHILLI=.10,GARLIC=.15}) do
            if s.goods[n] and (not s.activeNames or s.activeNames[n]) and not (s.industryRecipes and s.industryRecipes[n]) then a[n]=math.max(1000,wheat*v) end
        end
    end
    if a.STRAW and E.valid(s.strawReference) and s.strawReference>0 then local scale=s.regionMode=='fixed' and s.regionScale/(s.autoAreaScale or s.regionScale) or 1;a.STRAW=math.max(1000,s.strawReference*scale) end
    if a.DRYGRASS_WINDROW then local ref=(s.liveProfile or L.profile)>=5 and E.virtualReference.SILAGE*(s.regionScale or 1) or (E.reference(s,'SILAGE') or 200000);a.DRYGRASS_WINDROW=math.max(a.DRYGRASS_WINDROW,ref*.45) end
    if s.multiCrops then for n,q in pairs(s.multiCrops) do if not E.virtualReference[n] and s.goods[n] and (not s.activeNames or s.activeNames[n]) then a[n]=q.ref end end end
    if (s.liveProfile or L.profile)<5 then return a end
    -- All silage fill types share ONE regional silage budget (including maps
    -- replacing SILAGE entirely). Legacy compatibility fill types get a small
    -- share; no extra acreage/production is invented per variety.
    local all,score=W.silageWeights(s)
    local budget=E.virtualReference.SILAGE*(s.regionScale or 1)
    if s.multiCrops then
        -- Profile 5 persists the calibrated shared pool even on replacement
        -- maps with no canonical SILAGE. Profile 4's single master is also valid.
        local grass=s.multiCrops.GRASS_WINDROW
        if grass and grass.ha==0 and grass.source:find('shared-grass',1,true) then budget=grass.ref*.40/(.25*1.05)
        else
            local total=0
            for _,n in ipairs(keys(s.multiCrops)) do local q=s.multiCrops[n]
                if W.isSilage(n) and q.ha==0 and q.source:find('shared-grass',1,true) then total=total+q.ref end
            end
            if total>0 then budget=total end
        end
    end
    for n,w in pairs(all) do a[n]=budget*w/score end
    -- Unknown tradeable roots receive a modest, explicitly estimated market
    -- reference. All uncovered goods share at most 30% of regional wheat
    -- throughput, capped at 4% each. Never multiply a whole market by the
    -- number of modded fill types. Actual supported recipes take precedence.
    local unknown={}
    for _,n in ipairs(keys(s.goods)) do
        if (not s.activeNames or s.activeNames[n]) and not E.virtualReference[n] and not a[n] then unknown[#unknown+1]=n end
    end
    local fallback={};local benchmark=E.reference(s,'WHEAT') or wheat;local ref=math.min(benchmark*.04,benchmark*.30/math.max(1,#unknown))
    for _,n in ipairs(unknown) do
        fallback[n]=ref
        if not (s.industryRecipes and s.industryRecipes[n]) then a[n]=ref end
    end
    return a,fallback
end
local weights={0,1,2,3,4,5,6,6,5,4,3,2};local weightSum=sum(weights)
L.fields={tradeImports=0,quantityRef=0,quantityCapacity=0,quantityPlan=0,quantityMade=0,quantityConsumer=0,quantityConsumed=0,quantityInputWanted=0,quantityInputUsed=0,quantityMonth=0,watch=0,directConsumerStock=0,directIndustryStock=0,directConsumerUsed=0,directIndustryUsed=0,directConsumerReceived=0,directIndustryReceived=0}
for k,v in pairs(L.fields) do W.ledgerFields[k]=v; if k~="watch" then W.policyHistoryFields[#W.policyHistoryFields+1]=k end end
function L.enabled(s) return s.enabled and s.liveEnabled and s.balanceEnabled and s.virtualEnabled and s.worldEnabled and s.ledgerEnabled end
-- Layered acyclic subset of native single-output recipes. Inputs must have a
-- physical source. Alternate recipes are accepted only from earlier layers.
-- Scale nominal recipe throughput against each upstream reference budget;
-- this is regional calibration, NOT actual LS factory utilisation.
function L.graph(s)
    local refs,available,baseInput,routes,capacity={},{},{},{},{}
    for n in pairs(E.virtualReference) do if s.goods[n] and (not s.activeNames or s.activeNames[n]) then available[n]=E.reference(s,n) end end
    if not (s.chainsEnabled and s.industryEnabled) then return refs,baseInput,routes,capacity end
    for n,v in pairs(s.liveRawRefs or {}) do available[n]=v end
    -- Experimental regional feed conversion, not native husbandry rations.
    -- Reserve a bounded baseline share before allocating native recipes.
    if (s.liveProfile or L.profile)>=5 and available.DRYGRASS_WINDROW then
        local feeds,total,herd={},0,0
        for _,n in ipairs(keys(available)) do if W.isSilage(n) then feeds[n]=available[n];total=total+available[n] end end
        for _,n in ipairs({'MILK','BUFFALOMILK','GOATMILK'}) do herd=herd+(available[n] or 0) end
        if total>0 and herd>0 then
            local scale=math.min(1,total*.35/(herd*.20),available.DRYGRASS_WINDROW*.35/(herd*.10))
            for _,n in ipairs({'MILK','BUFFALOMILK','GOATMILK'}) do if available[n] then
                local ref=available[n];local cap=ref/.70*scale
                refs[n]=ref;capacity[n]=cap
                for _,feed in ipairs(keys(feeds)) do
                    local part=cap*feeds[feed]/total
                    routes[#routes+1]={out=n,inputs={[feed]=.20,DRYGRASS_WINDROW=.10},capacity=part,signature='regional-feed-v5:'..n..':'..feed..':'..string.format('%.12g',part),livestock=true,silageFeed=feed}
                    add(baseInput,feed,part*.70*.20);add(baseInput,'DRYGRASS_WINDROW',part*.70*.10)
                end
            end end
        end
    else
    if (s.liveProfile or L.profile)>=2 and available.SILAGE and available.DRYGRASS_WINDROW then
        local herd=0;for _,n in ipairs({'MILK','BUFFALOMILK','GOATMILK'}) do herd=herd+(available[n] or 0) end
        if herd>0 then
            local scale=math.min(1,available.SILAGE*.35/(herd*.20),available.DRYGRASS_WINDROW*.35/(herd*.10))
            for _,n in ipairs({'MILK','BUFFALOMILK','GOATMILK'}) do if available[n] then
                local ref=available[n];local cap=ref/.70*scale
                refs[n]=ref;capacity[n]=cap
                routes[#routes+1]={out=n,inputs={SILAGE=.20,DRYGRASS_WINDROW=.10},capacity=cap,signature='regional-feed-v2:'..n..':'..string.format('%.12g',cap),livestock=true}
                add(baseInput,'SILAGE',cap*.70*.20);add(baseInput,'DRYGRASS_WINDROW',cap*.70*.10)
            end end
        end
    end
    end
    -- Modelled primary egg production with a shared grain budget. This is
    -- not the native chicken diet or a measured herd population.
    if (s.liveProfile or L.profile)>=4 and s.goods.EGG and (not s.activeNames or s.activeNames.EGG) and available.WHEAT and available.BARLEY and available.MAIZE and not (s.industryRecipes and s.industryRecipes.EGG) then
        local inputs={WHEAT=.5,BARLEY=.25,MAIZE=.25};local ref=available.WHEAT*.20
        local cap=ref/.70
        for _,n in ipairs(keys(inputs)) do cap=math.min(cap,math.max(0,available[n]*.35-(baseInput[n] or 0))/(.70*inputs[n])) end
        if cap>.01 then
            refs.EGG=cap*.70;capacity.EGG=cap;available.EGG=refs.EGG
            routes[#routes+1]={out='EGG',inputs=inputs,capacity=cap,signature='regional-egg-v4:'..string.format('%.12g',cap),livestock=true}
            for n,v in pairs(inputs) do add(baseInput,n,cap*.70*v) end
        end
    end
    local done={}; local names=keys(s.industryRecipes)
    for layer=1,16 do
        local candidates,totals={},{}
        for _,n in ipairs(names) do if not done[n] and not available[n] and s.goods[n] and (not s.activeNames or s.activeNames[n]) then
            local a={}
            for _,r in ipairs(s.industryRecipes[n]) do
                local inputs,unitCosts={},{};local valid=E.valid(r.outputAmount) and r.outputAmount>0 and E.valid(r.capacity) and r.capacity>0
                for _,v in ipairs(r.inputs) do if not available[v.name] then valid=false end; if valid then add(inputs,v.name,v.amount/r.outputAmount);add(unitCosts,v.name,v.value/r.outputAmount) end end
                if valid and next(inputs) then
                    local sig={} for _,k in ipairs(keys(inputs)) do sig[#sig+1]=k..':'..string.format('%.12g',inputs[k]) end
                    a[#a+1]={out=n,inputs=inputs,unitCosts=unitCosts,capacity=r.capacity,signature=table.concat(sig,',')..':'..string.format('%.12g',r.capacity)}
                end
            end
            table.sort(a,function(x,y)return x.signature<y.signature end)
            if #a>0 then candidates[n]=a;for _,r in ipairs(a) do for k,v in pairs(r.inputs) do add(totals,k,r.capacity*.70*v) end end end
        end end
        if not next(candidates) then break end
        local added={}
        for _,n in ipairs(keys(candidates)) do
            done[n]=true;local cap=0
            for _,r in ipairs(candidates[n]) do
                local scale=1
                for k in pairs(r.inputs) do scale=math.min(scale,math.max(0,available[k]*.35-(baseInput[k] or 0))/math.max(1e-12,totals[k])) end
                r.capacity=r.capacity*scale
                if r.capacity>0.01 then cap=cap+r.capacity;routes[#routes+1]=r end
            end
            if cap>0 then refs[n]=cap*.70;capacity[n]=cap;added[n]=refs[n] end
        end
        -- Update budgets only after all routes in the layer were scaled.
        for _,n in ipairs(keys(candidates)) do for _,r in ipairs(candidates[n]) do if r.capacity>.01 then for k,v in pairs(r.inputs) do add(baseInput,k,r.capacity*.70*v) end end end end
        for n,v in pairs(added) do available[n]=v end
    end
    return refs,baseInput,routes,capacity
end
function L.configure(s)
    s.liveProfile=s.liveProfile or L.profile
    local raw,fallback={},{}
    if L.enabled(s) then raw,fallback=L.rawSources(s);fallback=fallback or {} end
    s.liveRawRefs=raw;s.marketFallback={}
    local function finish(refs)
        for n,v in pairs(fallback) do
            if not refs[n] then raw[n]=v;s.marketFallback[n]=true end
        end
    end
    s.quantityMode=L.enabled(s) and s.chainsEnabled and s.industryEnabled or false
    if not s.quantityMode then s.quantityRefs={};s.quantityGraph=nil;finish(s.quantityRefs);return {},{},{},{} end
    local c=s.quantityGraph
    local catalog=(s.liveProfile or L.profile)>=5 and table.concat(keys(s.activeNames or s.goods),'|') or nil
    if not c or c.source~=s.industryRecipes or c.field~=s.fieldArea or c.scale~=s.regionScale or c.mode~=s.regionMode or c.profile~=s.liveProfile or c.multi~=s.multiCrops or c.catalog~=catalog then
        local refs,base,routes,capacity=L.graph(s)
        c={source=s.industryRecipes,field=s.fieldArea,scale=s.regionScale,mode=s.regionMode,profile=s.liveProfile,multi=s.multiCrops,catalog=catalog,refs=refs,base=base,routes=routes,capacity=capacity};s.quantityGraph=c
    end
    s.quantityRefs=c.refs;finish(c.refs)
    return c.refs,c.base,clone(c.routes),c.capacity
end
local function shadow(s)
    local t=copy(s);t.goods={};t.live=nil;t.liveRestore=nil;t.captureLive={};t.forecastDeliveries=nil
    for n,g in pairs(s.goods) do local h=copy(g);h.history={};h.tradeHistory=nil;h.pendingSales=0;h.sold=0;h.paid=0;t.goods[n]=h end
    return t
end
local function plannedOutput(s,t,r)
    local g=s.goods[r.out]; local price=clamp(g.factor*E.pressure(g),.55,1.65)
    local costs,count=0,0
    for n,v in pairs(r.inputs) do local raw=s.goods[n];costs=costs+v*clamp(raw.factor*E.pressure(raw)*(raw.chainCost or 1),.55,1.65);count=count+v end
    local margin=price-costs/math.max(1e-12,count)
    local demand=clamp(g.demand or 1,.6,1.5)
    local wanted=clamp(1+.65*(demand-1)+.30*margin,.5,1.35)
    local prod=W.effects(t.goods[r.out],s.month,s.eventsEnabled)
    return math.min(r.capacity,r.capacity*.70*wanted)*prod
end
-- One regional grass cut, allocated once among the three products. Coefficients
-- are model grass-equivalents per output litre, not real dry-matter conversion.
-- Baseline scale preserves the sum of the previous reference volumes; it is
-- not measured grass acreage. Demand and relative stocks shift the allocation.
L.forageInputs={GRASS_WINDROW=1,DRYGRASS_WINDROW=1.10,SILAGE=1.05}
function L.allocateForage(s,t,rows)
    if (s.liveProfile or L.profile)<4 then return nil end
    local source='GRASS_WINDROW';local inputs=L.forageInputs
    if (s.liveProfile or L.profile)>=5 then
        inputs={}
        for _,n in ipairs(keys(rows)) do
            if not rows[n].manufactured then
                if W.isSilage(n) then inputs[n]=1.05
                elseif L.forageInputs[n] then inputs[n]=L.forageInputs[n] end
            end
        end
        -- Preserve the legacy independent sources on maps without silage.
        local hasSilage=false;for n in pairs(inputs) do if W.isSilage(n) then hasSilage=true;break end end
        if not hasSilage then return nil end
        if not rows[source] or not inputs[source] then source=keys(inputs)[1] end
    else
        local grass=rows.GRASS_WINDROW
        if not grass or grass.manufactured or not rows.DRYGRASS_WINDROW or not rows.SILAGE then return nil end
    end
    local annual,weightsTotal=0,0;local scores,eff={},{}
    local prod=W.effects(t.goods[source],s.month,s.eventsEnabled)
    local crop=W.multiCrop(s,'GRASS_WINDROW') or ((s.liveProfile or L.profile)>=5 and W.cropFor(s,source)) or W.extraCrops.GRASS_WINDROW
    for _,n in ipairs(keys(inputs)) do
        local q=rows[n];if q.manufactured then return nil end
        local c=inputs[n];annual=annual+q.ref*12*c
        local g=s.goods[n];local target=g.tradeTargetLitres>0 and g.tradeTargetLitres or q.ref*W.tradeTarget(n)
        local gap=clamp(1-(q.opening+q.farmOpening*.35)/math.max(1,target),-1,1)
        local score=q.ref*c*clamp(1+.30*gap+.20*(q.price-1),.65,1.35)
        scores[n]=score;weightsTotal=weightsTotal+score
        eff[n]=n==source and 1 or clamp(W.effects(t.goods[n],s.month,s.eventsEnabled),0,1)
    end
    local pool=annual*(crop.harvest[s.month%12] or 0)*clamp(t.goods[source].lastYield or 1,.45,1.55)*prod
    local a={pool=pool,loss=0,alloc={},inputs=inputs}
    for _,n in ipairs(keys(scores)) do
        local input=pool*scores[n]/weightsTotal;local usable=input*eff[n]
        rows[n].harvest=usable/inputs[n];a.alloc[n]=input;a.loss=a.loss+input-usable
    end
    return a
end
function L.begin(s)
    if s.live then return s.live end
    -- A station may expose a new fill type mid-month. Freeze the simulated
    -- catalog at opening; on restore row IDs are the saved active catalog.
    local actualActive=s.activeNames
    local frozen
    if (s.liveProfile or L.profile)>=5 then
        frozen={}
        for n in pairs(s.liveRestore and s.liveRestore.rows or s.activeNames or s.goods) do frozen[n]=true end
        s.activeNames=frozen
    end
    local refs,baseInput,routes,capacity=L.configure(s)
    s.quantityRefs=refs
    local t=shadow(s);assert(legacyAdvance(t,s.month+1))
    local live={month=s.month,slot=0,rows=t.captureLive,next=t,routes=routes,capacity=capacity,baseInput=baseInput,activeCatalog=frozen,names=keys(t.captureLive)}
    s.activeNames=actualActive
    t.captureLive=nil
    local inputWanted,outputPlan={},{}
    if LEFarmEconomy and LEFarmEconomy.active(s) then live.capacity=copy(capacity);for _,r in ipairs(routes)do local f=LEFarmEconomy.capacity(s,r);live.capacity[r.out]=(live.capacity[r.out] or 0)+r.capacity*(f-1);r.capacity=r.capacity*f;if f~=1 then r.signature=r.signature..':business:'..string.format('%.10g',f)end end end
    for _,r in ipairs(routes) do
        r.planned=plannedOutput(s,t,r);r.made=0
        add(outputPlan,r.out,r.planned)
        for n,v in pairs(r.inputs) do add(inputWanted,n,r.planned*v) end
    end
    if (s.liveProfile or L.profile)>=4 then
        local groups={}
        for _,r in ipairs(routes) do if not r.livestock or r.silageFeed then groups[r.out]=groups[r.out] or {};groups[r.out][#groups[r.out]+1]=r end end
        for _,out in ipairs(keys(groups)) do
            local group=groups[out]
            if #group>1 then
                local function burden(r)
                    local cost=0
                    for _,n in ipairs(keys(r.inputs)) do
                        local g=s.goods[n];local ref=E.reference(s,n) or 1
                        local cover=g.tradeStock>=0 and g.tradeStock/math.max(1,ref) or 2
                        cost=cost+(r.unitCosts and r.unitCosts[n] or r.inputs[n])*clamp(g.factor*E.pressure(g),.55,1.65)*(1+.25*clamp(1-cover,0,1))
                    end
                    return cost
                end
                table.sort(group,function(a,b) local x,y=burden(a),burden(b);if x==y then return a.signature<b.signature end;return x<y end)
                local cheap,expensive=group[1],group[#group]
                local prod=W.effects(t.goods[out],s.month,s.eventsEnabled)
                local shift=math.min(expensive.planned*.20,math.max(0,cheap.capacity*math.min(1,prod)-cheap.planned))*clamp((burden(expensive)-burden(cheap))/math.max(.001,burden(expensive)),0,1)
                cheap.planned=cheap.planned+shift;expensive.planned=expensive.planned-shift
            end
        end
        inputWanted={};outputPlan={}
        for _,r in ipairs(routes) do add(outputPlan,r.out,r.planned);for n,v in pairs(r.inputs) do add(inputWanted,n,r.planned*v) end end
    end
    for n,q in pairs(live.rows) do q.manufactured=refs[n]~=nil end
    live.forage=L.allocateForage(s,t,live.rows)
    for n,q in pairs(live.rows) do
        local g=s.goods[n];q.outputPlan=outputPlan[n] or 0
        q.consumer=math.max(q.ref*.25,q.desired-(baseInput[n] or 0));q.inputWanted=inputWanted[n] or 0
        q.desired=q.consumer+q.inputWanted;q.slotConsumer=q.consumer/L.count;q.slotInput=q.inputWanted/L.count;q.slotDemand=q.desired/L.count
        if q.manufactured then q.harvest=0 end
        local inventory=q.farmOpening+(q.manufactured and q.outputPlan or q.harvest)
        q.plan=W.stockPlan(t,n,t.goods[n],q.ref,s.month,q.opening,q.desired,inventory,q.supply,q.demand,q.price,q.manufactured and q.outputPlan or nil)
        if q.manufactured then q.plan.expected=q.outputPlan end
        q.offer=W.farmOffer(n,q.ref,q.farmOpening,q.manufactured and q.outputPlan or q.harvest,q.price,q.opening,q.plan.target,s.month,W.cropFor(s,n))
        q.oldOffer=inventory>0 and q.offer*q.farmOpening/inventory or 0;q.freshOffer=q.offer-q.oldOffer
        q.stock=q.opening;q.farm=q.farmOpening;q.produced=0;q.offered=0;q.sold=0;q.bought=0;q.unmet=0;q.exports=0;q.imports=0;q.player=0;q.pending=0;q.deliveries={};q.used=0;q.consumed=0;q.demandSoFar=0;q.peak=q.stock;q.pressure=W.policyPressure(q.stock,q.plan.target,0,0)
        q.directConsumerStock=g.directConsumerStock or 0;q.directIndustryStock=g.directIndustryStock or 0
        q.directConsumerOpening=q.directConsumerStock;q.directIndustryOpening=q.directIndustryStock
        q.directConsumerPending=0;q.directIndustryPending=0;q.directConsumerUsed=0;q.directIndustryUsed=0;q.directConsumerReceived=0;q.directIndustryReceived=0
        q.directConsumerDeliveries={};q.directIndustryDeliveries={}
        q.offerBudget=0;q.earlySold=0;q.earlyHarvest=0;q.earlyUnmet=0;q.inputDetail={};q.farmOverflow=0;q.consumerPlanSoFar=0;q.inputPlanSoFar=0
    end
    s.live=live
    return live
end
local observedFields={'opening','farmOpening','stock','farm','produced','offered','sold','bought','unmet','exports','imports','player','pending','used','consumed','demandSoFar','consumerPlanSoFar','inputPlanSoFar','farmOverflow','peak','earlySold','earlyHarvest','earlyUnmet','directConsumerStock','directIndustryStock','directConsumerOpening','directIndustryOpening','directConsumerPending','directIndustryPending','directConsumerUsed','directIndustryUsed','directConsumerReceived','directIndustryReceived'}
function L.observations(s)
    local l=s.live;if not l then return nil end
    local a={slot=l.slot,rows={},routes={}}
    for n,q in pairs(l.rows) do local v={};for _,k in ipairs(observedFields) do v[k]=q[k] end;v.deliveries=clone(q.deliveries);v.directConsumerDeliveries=clone(q.directConsumerDeliveries);v.directIndustryDeliveries=clone(q.directIndustryDeliveries);v.inputDetail=clone(q.inputDetail);v.target=q.plan.target;v.safety=q.plan.safety;v.capacity=q.plan.capacity;v.planSoFar=q.outputPlan*l.slot/L.count;a.rows[n]=v end
    for i,r in ipairs(l.routes) do a.routes[i]={signature=r.signature,out=r.out,made=r.made} end
    return a
end
function L.publicEvents(s)
    local a={};if not s.live then return a end
    for n in pairs(s.live.rows) do local g=s.live.next.goods[n];local v={};for k in pairs(W.rumorFields) do v[k]=g[k] end;for _,k in ipairs({'eventCode','eventUntil','eventSeverity'}) do v[k]=g[k] end;a[n]=v end
    return a
end
function L.publicGood(s,n) return s.live and s.live.rows[n] and s.live.next.goods[n] or s.goods[n] end
function L.applyObserved(s,a)
    local l=s.live;assert(l and a.slot>=0 and a.slot<L.count)
    for n,q in pairs(l.rows) do local v=a.rows[n];if v then
        for _,k in ipairs(observedFields) do q[k]=v[k] end
        q.deliveries=clone(v.deliveries);q.directConsumerDeliveries=clone(v.directConsumerDeliveries or {});q.directIndustryDeliveries=clone(v.directIndustryDeliveries or {});q.inputDetail=clone(v.inputDetail)
        q.consumer=q.consumerPlanSoFar+q.slotConsumer*(L.count-a.slot);q.inputWanted=q.inputPlanSoFar+q.slotInput*(L.count-a.slot);q.desired=q.demandSoFar+q.slotDemand*(L.count-a.slot)
        q.outputPlan=v.planSoFar+q.outputPlan*(L.count-a.slot)/L.count
        q.plan.target=v.target;q.plan.safety=v.safety;q.plan.capacity=v.capacity
    end end
    for i,r in ipairs(l.routes) do local v=a.routes[i];assert(v and v.signature==r.signature and v.out==r.out,'forecast route mismatch');r.made=v.made;r.lastMade=v.made end
    if l.forage then
        l.forage.observedSlot=a.slot;l.forage.observedEquivalent=0
        for n,c in pairs(l.forage.inputs or L.forageInputs) do l.forage.observedEquivalent=l.forage.observedEquivalent+l.rows[n].produced*c end
    end
    l.slot=a.slot;L.verify(s)
end
function L.deliver(s,n,litres)
    local q=s.live and s.live.rows[n]; if not q or not E.valid(litres) or litres<=0 then return false end
    q.pending=q.pending+litres;return true
end
-- Direct contract deliveries never enter the central market. They satisfy
-- existing regional end-use; unconsumed stock stays in the corresponding
-- dedicated pool. (Consumer and industrial pools are regional, not native.)
function L.deliverDirect(s,n,litres,receiver)
    local q=s.live and s.live.rows[n]
    if not q or not E.valid(litres) or litres<=0 then return false end
    local k=receiver=='industry' and 'directIndustryPending' or 'directConsumerPending'
    q[k]=(q[k] or 0)+litres
    return true
end
function E.recordDirectSale(s,name,litres,paid,receiver)
    local g=s.goods[name]
    if not g or not E.valid(litres) or not E.valid(paid) or litres<=0 or paid<0 then return false end
    g.sold=g.sold+litres;g.paid=g.paid+paid
    if s.live then L.deliverDirect(s,name,litres,receiver) end
    return true
end
function L.pressure(q)
    return W.policyPressure(math.min(q.plan.capacity,q.stock+q.pending),q.plan.target,q.demandSoFar,q.unmet)
end
-- All inputs are reserved from the same pool; a recipe runs only at its
-- bottleneck fraction. Outputs enter producer stock after ALL input allocation,
-- so no same-slot instant chain or duplicated input consumption is possible.
function L.step(s)
    local l=s.live or L.begin(s);if l.slot>=L.count then return false end
    local i=l.slot+1;local names=l.names or keys(l.rows);local ratios={}
    for _,n in ipairs(names) do
        local q=l.rows[n];local w=W.cropFor(s,n) and weights[i]/weightSum or 1/L.count
        local h=q.manufactured and 0 or q.harvest*w
        q.farm=q.farm+h;q.produced=q.produced+h
        local fresh=q.manufactured and q.freshOffer/L.count or q.freshOffer*w
        q.offerBudget=q.offerBudget+q.oldOffer/L.count+fresh
        local offer=math.min(q.farm,math.max(0,q.offerBudget));q.offerBudget=q.offerBudget-offer
        local player=q.pending;q.pending=0;q.deliveries[i]=player;q.player=q.player+player
        local dc,di=q.directConsumerPending,q.directIndustryPending
        q.directConsumerPending=0;q.directIndustryPending=0
        q.directConsumerDeliveries[i]=dc;q.directIndustryDeliveries[i]=di
        q.directConsumerReceived=q.directConsumerReceived+dc;q.directIndustryReceived=q.directIndustryReceived+di
        q.directConsumerStock=q.directConsumerStock+dc;q.directIndustryStock=q.directIndustryStock+di
        -- Satisfy the already planned end demand directly first. Industry
        -- reserve is consumed only by actual production, not by retail use.
        local servedDirect=math.min(q.slotConsumer,q.directConsumerStock)
        q.directConsumerStock=q.directConsumerStock-servedDirect;q.directConsumerUsed=q.directConsumerUsed+servedDirect
        local expectedDirectIndustry=math.min(q.slotInput,q.directIndustryStock)
        local use=q.slotDemand
        local consumerNeed=q.slotConsumer-servedDirect
        local tradeNeed=math.max(0,use-servedDirect-expectedDirectIndustry)
        local request=math.max(0,q.plan.procurement-q.sold-q.player-q.directConsumerUsed-q.directIndustryUsed-expectedDirectIndustry,tradeNeed-q.stock-player)
        local accepted=math.min(offer,request,math.max(0,q.plan.capacity-q.stock-player+tradeNeed))
        q.farm=q.farm-accepted;q.stock=q.stock+accepted+player;q.offered=q.offered+offer;q.sold=q.sold+accepted
        if LEFarmEconomy then local import=LEFarmEconomy.trade(s,q,tradeNeed);q.stock=q.stock+import;q.imports=q.imports+import end
        q.demandSoFar=q.demandSoFar+use;q.consumerPlanSoFar=q.consumerPlanSoFar+q.slotConsumer;q.inputPlanSoFar=q.inputPlanSoFar+q.slotInput
        local served=math.min(consumerNeed,q.stock*(consumerNeed/math.max(1e-12,tradeNeed)))
        q.stock=q.stock-served;q.consumed=q.consumed+served+servedDirect;q.slotConsumed=served+servedDirect
        ratios[n]=q.slotInput>0 and clamp((q.stock+q.directIndustryStock)/q.slotInput,0,1) or 1
        if i==1 then q.earlySold=accepted;q.earlyHarvest=h end
    end
    for _,r in ipairs(l.routes) do
        local made=r.planned/L.count;local f=1
        for n in pairs(r.inputs) do f=math.min(f,ratios[n] or 0) end
        made=made*f;r.made=r.made+made
        for n,v in pairs(r.inputs) do local q=l.rows[n];local use=made*v;local direct=math.min(use,q.directIndustryStock);q.directIndustryStock=q.directIndustryStock-direct;q.directIndustryUsed=q.directIndustryUsed+direct;local trade=use-direct;assert(q.stock+1e-6>=trade,'industry double allocation');q.stock=math.max(0,q.stock-trade);q.used=q.used+use
            local out=l.rows[r.out];local d=out.inputDetail[n] or {wanted=0,used=0};out.inputDetail[n]=d;d.wanted=d.wanted+r.planned/L.count*v;d.used=d.used+use
        end
    end
    for _,n in ipairs(names) do
        local q=l.rows[n];local extra=math.min(q.stock,math.max(0,q.slotConsumer-q.slotConsumed));q.stock=q.stock-extra;q.consumed=q.consumed+extra
        local overflow=math.max(0,q.stock-q.plan.capacity);if LEFarmEconomy then overflow=math.min(q.stock,overflow+LEFarmEconomy.export(s,q)) end;q.exports=q.exports+overflow;q.stock=q.stock-overflow
        q.bought=q.consumed+q.used;q.unmet=math.max(0,q.demandSoFar-q.bought);q.peak=math.max(q.peak,q.stock);q.pressure=L.pressure(q)
        if i==1 then q.earlyUnmet=q.unmet end
    end
    -- Output is physically produced now, sale can occur at the NEXT interval.
    for _,r in ipairs(l.routes) do
        local q=l.rows[r.out];local made=r.made-(r.lastMade or 0);r.lastMade=r.made
        q.farm=q.farm+made;q.produced=q.produced+made
    end
    for _,q in pairs(l.rows) do local overflow=math.max(0,q.farm-q.farmCap);q.farm=q.farm-overflow;q.farmOverflow=q.farmOverflow+overflow end
    l.slot=i;return true
end
function L.progress(s,slot)
    if not L.enabled(s) then return false end
    local l=s.live or L.begin(s);slot=clamp(math.floor(slot),0,L.count)
    if slot<l.slot then return false end
    while l.slot<slot do L.step(s) end
    return true
end
local function verify(q)
    local tol=math.max(1e-5,(q.opening+q.farmOpening+q.produced+q.player)*1e-8)
    assert(math.abs(q.opening+q.sold+q.player+(q.imports or 0)-q.bought+q.directConsumerUsed+q.directIndustryUsed-q.exports-q.stock)<tol,'live trade conservation')
    assert(math.abs(q.directConsumerOpening+q.directConsumerReceived-q.directConsumerUsed-q.directConsumerStock)<math.max(tol,(q.directConsumerOpening+q.directConsumerReceived)*1e-8),'direct consumer conservation')
    assert(math.abs(q.directIndustryOpening+q.directIndustryReceived-q.directIndustryUsed-q.directIndustryStock)<math.max(tol,(q.directIndustryOpening+q.directIndustryReceived)*1e-8),'direct industry conservation')
    assert(math.abs(q.farmOpening+q.produced-q.sold-q.farm-q.farmOverflow)<tol,'live producer conservation')
    assert(math.abs(q.demandSoFar-q.bought-q.unmet)<tol,'live demand conservation')
    assert(q.stock>=0 and q.farm>=0 and q.sold<=q.offered+tol and q.consumed<=q.consumer+tol and q.used<=q.inputWanted+tol,'live bounds')
end
function L.verify(s)
    if s.live then
        local l=s.live;local made,used={},{}
        for _,r in ipairs(l.routes) do add(made,r.out,r.made);for n,v in pairs(r.inputs) do add(used,n,r.made*v) end end
        if l.forage then
            local produced=0;local fraction=0;for i=(l.forage.observedSlot or 0)+1,l.slot do fraction=fraction+weights[i]/weightSum end
            for n,c in pairs(l.forage.inputs or L.forageInputs) do produced=produced+l.rows[n].produced*c end
            assert(math.abs(produced-(l.forage.observedEquivalent or 0)-(l.forage.pool-l.forage.loss)*fraction)<math.max(.00001,l.forage.pool*1e-8),'shared forage conservation')
        end
        for n,q in pairs(l.rows) do verify(q);local tol=math.max(.00001,(q.produced+q.used)*1e-8)
            assert(math.abs(q.used-(used[n] or 0))<=tol,'input recipe conservation '..n)
            if q.manufactured then assert(math.abs(q.produced-(made[n] or 0))<=tol,'output recipe conservation '..n) end
        end
    end
    return true
end
function L.finish(s,noAttribution)
    local l=s.live or L.begin(s);L.progress(s,L.count);L.verify(s)
    local t=l.next
    for n,q in pairs(l.rows) do
        local g=t.goods[n];local p=q.plan
        local loss=q.farm*(W.perishable[n] and .65 or .004);local overflow=math.max(0,q.farm-loss-q.farmCap)
        g.farmStorageLoss,g.farmOverflowLoss=loss,overflow+q.farmOverflow;g.lastLoss=loss+overflow+q.farmOverflow;g.farmStock=math.max(0,q.farm-loss-overflow)
        g.lastOpeningFarm,g.lastHarvest,g.lastDesired=q.farmOpening,q.produced,q.desired;g.worldMonth=s.month;g.worldSupplyBase,g.worldDemandBase=q.supply,q.demand
        g.ledgerActive=1;g.ledgerMonth=s.month;g.tradeOpening,g.tradeStock,g.tradeOffer,g.tradePlayer,g.tradeExport=q.opening,q.stock,q.offered,q.player,q.exports
        g.tradeImports=q.imports or 0
        g.tradeTargetLitres,g.tradePreviousTarget,g.tradeSafety,g.tradeCapacityLitres=p.target,p.previous,p.safety,p.capacity
        g.tradeExpectedUse,g.tradeExpectedDelivery,g.tradeRisk=p.use,q.manufactured and W.farmOffer(n,q.ref,g.farmStock,q.outputPlan,q.price,q.stock,p.target,s.month+1) or W.expectedDelivery(t,n,g,q.ref,s.month+1,g.farmStock,q.supply,q.price),p.risk
        g.tradeRestockOrder,g.tradeRestockFilled,g.tradeProcurement,g.tradeReleasePlan=p.restock,math.min(p.restock,math.max(0,q.stock-q.opening)),p.procurement,p.release
        g.tradeFarmCapacity,g.tradeFarmExcess=q.farmCap,q.farmOverflow
        g.tradePressure=W.policyPressure(q.stock,p.target,q.desired,q.unmet);g.virtualReferenceUsed=q.ref;g.virtualMonth=s.month;g.virtualSold,g.virtualBought,g.virtualUnmet=q.sold,q.bought,q.unmet
        local index=clamp(.4+.6*q.stock/p.target,.4,1.6);g.virtualStockDelta=index-s.goods[n].stock;g.stock=index;g.supply=clamp(q.offered/q.ref,.6,1.5);g.demand=clamp(q.desired/q.ref,.6,1.5)
        g.stageIntervals=L.count;g.stageEarlyHarvest=q.earlyHarvest;g.stageEarlySold=q.earlySold;g.stageEarlyUnmet=q.earlyUnmet;g.stagePeakStock=q.peak
        g.quantityRef=q.manufactured and q.ref or 0;g.quantityCapacity=l.capacity[n] or 0;g.quantityPlan=q.outputPlan;g.quantityMade=q.manufactured and q.produced or 0;g.quantityConsumer=q.consumer;g.quantityConsumed=q.consumed;g.quantityInputWanted=q.inputWanted;g.quantityInputUsed=q.used;g.quantityMonth=s.month+1
        g.directConsumerStock=q.directConsumerStock;g.directIndustryStock=q.directIndustryStock;g.directConsumerUsed=q.directConsumerUsed;g.directIndustryUsed=q.directIndustryUsed;g.directConsumerReceived=q.directConsumerReceived;g.directIndustryReceived=q.directIndustryReceived
        g.quantityDetails=q.inputDetail;g.eventEffects={} -- no false attribution from the old isolated monthly solver
    end
    if not s.forecastScenario and not noAttribution then
        for n,q in pairs(l.rows) do
            local g=t.goods[n]
            for _,ev in ipairs(W.activeEvents(t,g,s.month)) do
                local a=copy(s);a.goods={};a.live=nil;a.liveRestore=nil;a.liveExclude={name=n,code=ev.code,start=ev.startMonth};if l.activeCatalog then a.activeNames=l.activeCatalog end
                for name,old in pairs(s.goods) do a.goods[name]=copy(old);a.goods[name].history={};a.goods[name].tradeHistory=nil end
                local alt=L.begin(a)
                for i=1,L.count do for name,x in pairs(alt.rows) do x.pending=(l.rows[name] and l.rows[name].deliveries[i]) or 0;x.directConsumerPending=(l.rows[name] and l.rows[name].directConsumerDeliveries[i]) or 0;x.directIndustryPending=(l.rows[name] and l.rows[name].directIndustryDeliveries[i]) or 0 end;L.step(a) end
                L.finish(a,true)
                local h=a.goods[n]
                local function factor(v) return clamp(v.factor*E.pressure(v)*(s.chainsEnabled and v.chainCost or 1),.55,1.65) end
                g.eventEffects[#g.eventEffects+1]={code=ev.code,untilMonth=ev.untilMonth,month=s.month+1,delta=(factor(g)/factor(h)-1)*100,productionDelta=g.lastHarvest-h.lastHarvest}
            end
        end
    end
    for n,g in pairs(s.goods) do
        local h=t.goods[n]
        if h then
            local history,tradeHistory,watch,sold,paid=g.history,g.tradeHistory,g.watch,g.sold,g.paid
            for k,v in pairs(h) do if k~='history' and k~='tradeHistory' then g[k]=v end end
            g.history=history;g.tradeHistory=tradeHistory;g.watch=watch;g.lastSold=sold;g.lastPaid=paid;g.sold=0;g.paid=0;g.pendingSales=0
            if l.rows[n] and not s.forecastScenario then
                W.recordTrade(g,s.month)
                local last=g.tradeHistory[#g.tradeHistory];if last and last.month==s.month then for k in pairs(L.fields) do if k~='watch' then last[k]=g[k] end end end
            end
        end
    end
    if LEFarmEconomy and not noAttribution then LEFarmEconomy.closeMonth(s,l) end
    if (s.liveProfile or L.profile)<5 then s.multiYear=nil end
    s.month=t.month;s.plantYear=t.plantYear;s.live=nil;s.liveProfile=L.profile;s.forecastDeliveries=nil;s.forecastObserved=nil;s.forecastPublicEvents=nil
    return true
end
-- Legacy saves and disabled modules retain the original monthly engine.
function E.advance(s,month)
    if month<s.month or month-s.month>1200 then return false end
    if not L.enabled(s) then return legacyAdvance(s,month) end
    while s.month<month do
        local l=s.live or L.begin(s)
        if s.forecastObserved then L.applyObserved(s,s.forecastObserved);s.forecastObserved=nil end
        -- Batch projections use only already observed sales, not future real sales.
        local delivery=s.forecastDeliveries
        if not delivery and l.slot==0 then for n,q in pairs(l.rows) do if q.pending==0 then q.pending=s.goods[n].pendingSales or 0 end end end
        while l.slot<L.count do
            if delivery then for n,q in pairs(l.rows) do q.pending=q.pending+((delivery[n] or {})[l.slot+1] or 0) end end
            L.step(s)
        end
        L.finish(s)
    end
    return true
end
-- Persist only elapsed slots and observations. Deterministic plan replay from
-- the unchanged month-opening state; refuse a changed recipe plan on reload.
function L.signature(l)
    local a={tostring(l.month)}
    for _,n in ipairs(keys(l.rows)) do a[#a+1]=n end
    for _,r in ipairs(l.routes) do a[#a+1]=r.out..':'..r.signature end
    return E.hash(table.concat(a,'|'),38471)
end
function L.write(xml,s)
    setXMLBool(xml,'livingEconomy#liveEnabled',s.liveEnabled==true)
    setXMLInt(xml,'livingEconomy#liveProfile',s.liveProfile or L.profile)
    if s.multiCrops then
        setXMLInt(xml,'livingEconomy#multiYear',s.multiYear or math.floor(s.month/12))
        for i,n in ipairs(keys(s.multiCrops)) do local q=s.multiCrops[n];local k='livingEconomy.multiCrop('..(i-1)..')'
            setXMLString(xml,k..'#name',n);setXMLString(xml,k..'#source',q.source)
            for _,f in ipairs({'ref','ha','yield'}) do setXMLString(xml,k..'#'..f,string.format('%.17g',q[f])) end
            for j=0,11 do if q.harvest[j] then setXMLString(xml,k..'#h'..j,string.format('%.17g',q.harvest[j])) end end
            for j,v in ipairs(q.sow) do setXMLInt(xml,k..'#s'..j,v) end
        end
    end
    local index=0
    for _,n in ipairs(keys(s.goods)) do local g=s.goods[n];if g.quantityDetails and next(g.quantityDetails) then
        local k='livingEconomy.quantity('..index..')';index=index+1;setXMLString(xml,k..'#name',n)
        for i,input in ipairs(keys(g.quantityDetails)) do local d=g.quantityDetails[input];local p=k..'.input('..(i-1)..')';setXMLString(xml,p..'#name',input);setXMLFloat(xml,p..'#wanted',d.wanted);setXMLFloat(xml,p..'#used',d.used) end
    end end
    if not s.live then return end
    local l=s.live;local k='livingEconomy.live' ;setXMLInt(xml,k..'#slot',l.slot);setXMLInt(xml,k..'#signature',L.signature(l))
    for i,n in ipairs(keys(l.rows)) do local q=l.rows[n];local p=k..'.row('..(i-1)..')';setXMLString(xml,p..'#name',n);setXMLFloat(xml,p..'#pending',q.pending);setXMLFloat(xml,p..'#directConsumerPending',q.directConsumerPending);setXMLFloat(xml,p..'#directIndustryPending',q.directIndustryPending);for _,v in ipairs({'stock','farm','produced','sold','bought','desired','outputPlan','farmOverflow','directConsumerStock','directIndustryStock','directConsumerUsed','directIndustryUsed','imports'}) do setXMLFloat(xml,p..'#check'..v,q[v]) end;for j=1,l.slot do setXMLFloat(xml,p..'#s'..j,q.deliveries[j]);setXMLFloat(xml,p..'#dc'..j,q.directConsumerDeliveries[j]);setXMLFloat(xml,p..'#di'..j,q.directIndustryDeliveries[j]) end end
end
function L.read(xml,s)
    s.liveEnabled=hasXMLProperty(xml,'livingEconomy#liveEnabled') and getXMLBool(xml,'livingEconomy#liveEnabled')==true or false
    if hasXMLProperty(xml,'livingEconomy#multiYear') then
        s.multiYear=getXMLInt(xml,'livingEconomy#multiYear');assert(E.valid(s.multiYear) and s.multiYear>=0 and s.multiYear<=math.floor(s.month/12),'invalid multifruit year');s.multiCrops={}
        for i=0,4095 do local k='livingEconomy.multiCrop('..i..')';if not hasXMLProperty(xml,k..'#name') then break end
            local n=getXMLString(xml,k..'#name');assert(s.goods[n] and not s.multiCrops[n],'invalid multifruit good');local q={harvest={},sow={},source=getXMLString(xml,k..'#source') or 'model-calendar'}
            for _,f in ipairs({'ref','ha','yield'}) do q[f]=tonumber(getXMLString(xml,k..'#'..f));assert(E.valid(q[f]) and q[f]>=0 and q[f]<1e15,'invalid multifruit quantity') end
            assert(q.ref>0,'empty multifruit reference');local total=0
            for j=0,11 do if hasXMLProperty(xml,k..'#h'..j) then local v=tonumber(getXMLString(xml,k..'#h'..j));assert(E.valid(v) and v>0 and v<=1,'invalid harvest weight');q.harvest[j]=v;total=total+v end end
            assert(math.abs(total-1)<1e-8,'invalid multifruit calendar')
            for j=1,12 do if not hasXMLProperty(xml,k..'#s'..j) then break end;local v=getXMLInt(xml,k..'#s'..j);assert(E.valid(v) and v%1==0 and v>=0 and v<12,'invalid sow month');q.sow[j]=v end
            s.multiCrops[n]=q
        end
        assert(next(s.multiCrops),'empty multifruit model')
    end
    for i=0,4095 do local k='livingEconomy.quantity('..i..')';if not hasXMLProperty(xml,k..'#name') then break end
        local n=getXMLString(xml,k..'#name');local g=s.goods[n];assert(g,'invalid quantity product');g.quantityDetails={}
        for j=0,4095 do local p=k..'.input('..j..')';if not hasXMLProperty(xml,p..'#name') then break end
            local raw=getXMLString(xml,p..'#name');local wanted=getXMLFloat(xml,p..'#wanted');local used=getXMLFloat(xml,p..'#used');assert(s.goods[raw] and E.valid(wanted) and E.valid(used) and wanted>=0 and used>=0 and used<=wanted+.25,'invalid recipe detail');g.quantityDetails[raw]={wanted=wanted,used=used}
        end
    end
    local k='livingEconomy.live';s.liveProfile=hasXMLProperty(xml,'livingEconomy#liveProfile') and getXMLInt(xml,'livingEconomy#liveProfile') or (hasXMLProperty(xml,k..'#slot') and 1 or L.profile)
    assert(s.liveProfile==1 or s.liveProfile==2 or s.liveProfile==3 or s.liveProfile==4 or s.liveProfile==L.profile,'unknown live model profile')
    if not hasXMLProperty(xml,k..'#slot') then s.liveProfile=L.profile;return end
    local slot=getXMLInt(xml,k..'#slot');local sig=getXMLInt(xml,k..'#signature');assert(E.valid(slot) and slot%1==0 and slot>=0 and slot<L.count and E.valid(sig),'invalid live header')
    local a={slot=slot,signature=sig,rows={}}
    for i=0,4095 do local p=k..'.row('..i..')';if not hasXMLProperty(xml,p..'#name') then break end;local n=getXMLString(xml,p..'#name');assert(s.goods[n] and not a.rows[n],'invalid live good');local q={pending=getXMLFloat(xml,p..'#pending'),deliveries={},directConsumerDeliveries={},directIndustryDeliveries={},directConsumerPending=getXMLFloat(xml,p..'#directConsumerPending') or 0,directIndustryPending=getXMLFloat(xml,p..'#directIndustryPending') or 0};assert(E.valid(q.pending) and q.pending>=0 and q.pending<1e15 and E.valid(q.directConsumerPending) and q.directConsumerPending>=0 and q.directConsumerPending<1e15 and E.valid(q.directIndustryPending) and q.directIndustryPending>=0 and q.directIndustryPending<1e15,'invalid live sale');for j=1,slot do local v=getXMLFloat(xml,p..'#s'..j);assert(E.valid(v) and v>=0 and v<1e15,'invalid slot sale');q.deliveries[j]=v;local dc,di=getXMLFloat(xml,p..'#dc'..j) or 0,getXMLFloat(xml,p..'#di'..j) or 0;assert(E.valid(dc) and dc>=0 and dc<1e15 and E.valid(di) and di>=0 and di<1e15,'invalid direct delivery');q.directConsumerDeliveries[j]=dc;q.directIndustryDeliveries[j]=di end;q.check={};for _,v in ipairs({'stock','farm','produced','sold','bought','desired','outputPlan','farmOverflow'}) do local z=getXMLFloat(xml,p..'#check'..v);assert(E.valid(z) and z>=0,'invalid live checkpoint');q.check[v]=z end;for _,v in ipairs({'directConsumerStock','directIndustryStock','directConsumerUsed','directIndustryUsed','imports'}) do if hasXMLProperty(xml,p..'#check'..v) then local z=getXMLFloat(xml,p..'#check'..v);assert(E.valid(z) and z>=0);q.check[v]=z end end;a.rows[n]=q end
    s.liveRestore=a
end
function L.restore(s)
    local a=s.liveRestore;if not a then return false end
    local l=L.begin(s);assert(L.signature(l)==a.signature,'live plan changed: restore previous mod/map/settings')
    for n in pairs(l.rows) do assert(a.rows[n],'missing live good') end
    for j=1,a.slot do for n,q in pairs(l.rows) do q.pending=a.rows[n].deliveries[j];q.directConsumerPending=a.rows[n].directConsumerDeliveries[j];q.directIndustryPending=a.rows[n].directIndustryDeliveries[j] end;L.step(s) end
    for n,q in pairs(l.rows) do
        q.pending=a.rows[n].pending;q.directConsumerPending=a.rows[n].directConsumerPending;q.directIndustryPending=a.rows[n].directIndustryPending
        for k,v in pairs(a.rows[n].check) do assert(math.abs(q[k]-v)<=math.max(.25,math.abs(v)*.0001),'live checkpoint mismatch: '..n..' '..k) end
    end
    s.liveRestore=nil;return true
end
-- Model crop calendar, explicitly not the player's native field state.
local sow={WHEAT={6,7},BARLEY={6,7},OAT={0,1},MAIZE={1,2},CANOLA={5,6}}
function L.planning(s,n,nativePlanting)
    local crop=W.cropFor(s,n);if not crop then return nil end
    local native=nativePlanting and nativePlanting[n];local a=native or (W.multiCrop(s,n) and #crop.sow>0 and crop.sow) or sow[n] or crop.sow;if not a or #a==0 then return nil end
    local sowIn=12;for _,m in ipairs(a) do sowIn=math.min(sowIn,(m-s.month%12)%12) end
    local harvestIn=18;for m in pairs(crop.harvest) do local d=(m-s.month%12)%12;while d<=sowIn do d=d+12 end;harvestIn=math.min(harvestIn,d) end
    return sowIn,harvestIn,native and "native-planting" or "model"
end
function L.mode(s,n)
    local q=s.live and s.live.rows[n]
    if q then return q.manufactured and 'recipe' or (s.marketFallback and s.marketFallback[n]) and 'estimated' or ((s.liveProfile or 0)>=5 and W.isSilage(n)) and 'forage' or 'primary' end
    if s.live and ((s.liveProfile or L.profile)<L.profile or (L.enabled(s) and s.activeNames and s.activeNames[n])) then return 'migration' end
    return 'index'
end
L.keys=keys
L.legacyAdvance=legacyAdvance
L.verifyRow=verify
L.clone=clone
L.sum=sum
L.clamp=clamp
L.sow=sow
function L.fixture(seed,period)
    local s=E.new(period or 0,seed or 925,false)
    for _,k in ipairs({'enabled','balanceEnabled','virtualEnabled','worldEnabled','ledgerEnabled','chainsEnabled','industryEnabled','liveEnabled','salesImpactEnabled'}) do s[k]=true end
    for _,n in ipairs({'WHEAT','BARLEY','FLOUR','BREAD','CAKE','MILK','UNSUPPORTED','LOOP'}) do E.ensure(s,n) end
    local function item(n,a) return {name=n,amount=a,value=a,managed=true} end
    local function recipe(inputs,out,amount,cycles) return {inputs=inputs,outputs={item(out,amount)},cycles=cycles} end
    local r={recipe({item('WHEAT',2)},'FLOUR',1,20000),recipe({item('FLOUR',1)},'BREAD',2,10000),recipe({item('FLOUR',1),item('MILK',2)},'CAKE',1,10000),recipe({item('UNSUPPORTED',1)},'BREAD',1,5000),recipe({item('LOOP',1)},'UNSUPPORTED',1,5000),recipe({item('UNSUPPORTED',1)},'LOOP',1,5000)}
    s.industryRecipes=W.buildIndustry(r);s.recipeLinks=W.buildLinks(r)
    L.configure(s)
    return s
end
function L.audit()
    local function close(a,b,tol) assert(math.abs(a-b)<(tol or 1e-5),tostring(a)..' ~= '..tostring(b)) end
    local s=L.fixture(921,0);s.liveProfile=4;s.quantityGraph=nil
    for _,g in pairs(s.goods) do g.farmStock=0;g.tradeStock=0;g.ledgerActive=1;g.ledgerMonth=-1;g.virtualMonth=-1 end
    local l=L.begin(s);assert(l.rows.FLOUR and l.rows.BREAD and l.rows.CAKE and not l.rows.UNSUPPORTED and not l.rows.LOOP)
    L.progress(s,1);L.verify(s);close(l.rows.FLOUR.produced,0);close(l.rows.BREAD.produced,0);assert(l.rows.WHEAT.unmet>0)
    local initial=l.rows.WHEAT.unmet;local p=L.pressure(l.rows.WHEAT)
    assert(E.recordSale(s,'WHEAT',80000,80000));assert(L.pressure(l.rows.WHEAT)<p);L.progress(s,2);L.verify(s)
    close(l.rows.WHEAT.player,80000);assert(l.rows.WHEAT.unmet>=initial-1e-6);assert(l.rows.FLOUR.produced>0);close(l.rows.BREAD.produced,0)
    L.progress(s,3);L.verify(s);assert(l.rows.BREAD.produced>0)
    L.progress(s,12);L.verify(s);assert(l.rows.WHEAT.used>0);close(l.rows.WHEAT.used,2*l.rows.FLOUR.produced)
    close(l.rows.FLOUR.used,l.rows.BREAD.produced/2+l.rows.CAKE.produced)
    close(l.rows.MILK.used,2*l.rows.CAKE.produced)
    assert(E.advance(s,1));close(s.goods.WHEAT.tradePlayer,80000);close(s.goods.WHEAT.lastSold,80000);close(s.goods.WHEAT.pendingSales,0);assert(#s.goods.WHEAT.tradeHistory==1)
    assert(E.advance(s,2));close(s.goods.WHEAT.tradePlayer,0);assert(#s.goods.WHEAT.tradeHistory==2)
    local a,b=L.fixture(108,4),L.fixture(108,4);a.eventsEnabled=true;b.eventsEnabled=true
    for m=5,124 do
        local q=L.begin(a);if m==5 then L.progress(a,1);close(q.rows.WHEAT.produced,0) end
        for i=q.slot+1,12 do L.progress(a,i);L.verify(a) end
        assert(E.advance(a,m));assert(E.advance(b,m))
        for n,g in pairs(a.goods) do if g.ledgerActive==1 then
            local h=b.goods[n];close(g.tradeStock,h.tradeStock,.001);close(g.farmStock,h.farmStock,.001)
            close(g.tradeOpening+g.virtualSold+g.tradePlayer-g.virtualBought-g.tradeExport,g.tradeStock,.001)
            close(g.lastOpeningFarm+g.lastHarvest-g.virtualSold-g.lastLoss,g.farmStock,.001)
            assert(g.tradeStock<=g.tradeCapacityLitres+.001);assert(g.quantityInputUsed<=g.quantityInputWanted+.001)
        end end
    end
    local si,hi=L.planning(a,'WHEAT');assert(hi>si)
    return '120 months deterministic; delayed harvest, dated sales once, no retroactive cover, physical recipe ratios, bottleneck allocation, acyclic routes and trade conservation'
end

-- Lightweight in-game regression using isolated model state, never the farm.
function L.forageAudit()
    local function build(month)
        local s=L.fixture(119,month);s.liveProfile=4;s.eventsEnabled=false
        for _,n in ipairs({'GRASS_WINDROW','DRYGRASS_WINDROW','SILAGE','EGG','MAIZE'}) do E.ensure(s,n) end
        s.quantityGraph=nil;L.configure(s);return s
    end
    local a,b=build(4),build(4);b.eventsEnabled=true;assert(W.startEvent(b,'GRASS_WINDROW',b.goods.GRASS_WINDROW,4,2,.3,4))
    local x,y=L.begin(a),L.begin(b);assert(x.forage.pool>0 and math.abs(y.forage.pool/x.forage.pool-.7)<1e-8)
    assert(x.rows.EGG.manufactured);L.progress(a,1);L.verify(a);for n in pairs(L.forageInputs) do assert(x.rows[n].produced==0) end
    L.progress(a,12);L.verify(a);assert(x.rows.EGG.produced>0)
    local c=build(10);local z=L.begin(c);assert(z.forage.pool==0);L.progress(c,12);L.verify(c)
    return 'shared grass equivalent, 30% cut loss, staged harvest, winter, egg recipe and conservation'
end
