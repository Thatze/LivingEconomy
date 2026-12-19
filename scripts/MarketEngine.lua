-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2026 Living Economy contributors
-- Pure simulation: no engine state, no global RNG.
LEMarketEngine = {}
local E = LEMarketEngine
E.names = {'WHEAT','BARLEY','MILK'} -- legacy schema order only
local MOD=2147483647
local function clamp(v,a,b) return math.max(a,math.min(b,v)) end
function E.valid(v) return type(v)=='number' and v==v and math.abs(v)<math.huge end
function E.hash(s,seed)
    local h=seed or 39217
    for i=1,#s do h=(h*131+s:byte(i))%MOD end
    return math.max(1,h)
end
function E.group(name)
    if ({WHEAT=true,BARLEY=true,OAT=true,MAIZE=true,SORGHUM=true,RICE=true,RICE_LONG_GRAIN=true,RICELONGGRAIN=true,CANOLA=true,SOYBEAN=true,SUNFLOWER=true})[name] then return 'crop',0.10 end
    if name:find('MILK',1,true) or name=='EGG' or name=='EGGS' or name=='WOOL' then return 'animal',0.08 end
    if ({SILAGE=true,DRYGRASS_WINDROW=true,GRASS_WINDROW=true,STRAW=true,CHAFF=true,FORAGE=true})[name] then return 'feed',0.09 end
    return 'other',0.06
end
function E.ensure(s,name,legacySeed)
    if not s.goods[name] then s.goods[name]={factor=1,seed=legacySeed or E.hash(name,s.worldSeed),history={},supply=1,demand=1,stock=1,sold=0,paid=0,pendingSales=0,lastSold=0,lastPaid=0,lastSalesStock=0,virtualMonth=-1,virtualSold=0,virtualBought=0,virtualUnmet=0,virtualStockDelta=0,virtualReferenceUsed=0,lastSubstitution=0} end
    if LEWorldMarket then LEWorldMarket.initGood(s.goods[name]) end
    return s.goods[name]
end
function E.new(month,seed,legacy)
    local s={month=month,enabled=false,goods={},worldSeed=seed or 39217,seasonStrength=0.35,balanceEnabled=true,salesImpactEnabled=false,virtualEnabled=false,regionMode="fixed",regionScale=1,linksEnabled=false}
    if legacy~=false then for i,name in ipairs(E.names) do E.ensure(s,name,39217+i*17389) end end
    if LEWorldMarket then LEWorldMarket.init(s) end
    return s
end
-- Virtual market indices, not physical quantities or real-world forecasts.
function E.pressure(g)
    if g.ledgerActive==1 then return g.tradePressure end
    return clamp(1+0.38*(g.demand/g.supply-1)+0.30*(1-g.stock),0.72,1.35)
end
function E.setBalance(g,supply,demand,stock)
    if not E.valid(supply) or supply<0.6 or supply>1.5 or not E.valid(demand) or demand<0.6 or demand>1.5 or not E.valid(stock) or stock<0.4 or stock>1.6 then return false end
    g.supply,g.demand,g.stock=supply,demand,stock; return true
end
local function signal(s,key)
    local h=E.hash(key..':'..tostring(s.month),s.worldSeed)
    h=(h*48271)%MOD; h=(h*48271)%MOD
    return h/MOD*2-1
end
-- Monthly illustrative regional turnover, not map-calibrated. A stock index
-- of 1 represents five reference months; reserve bounds are gameplay limits.
E.virtualReference={WHEAT=100000,BARLEY=100000,OAT=100000,MAIZE=100000,CANOLA=100000,MILK=150000,BUFFALOMILK=80000,GOATMILK=50000,SILAGE=200000}
-- Scale by terrain area relative to 2048m x 2048m. A gameplay proxy,
-- not an estimate of actual farmland or industrial production.
function E.areaScale(side)
    if not E.valid(side) or side<=0 then return nil end
    return clamp((side/2048)^2,0.25,16)
end
function E.reference(s,name,kind)
    if s.worldEnabled and (s.liveProfile or 0)>=5 and LEWorldMarket.isSilage(name) and s.liveRawRefs and s.liveRawRefs[name] then return s.liveRawRefs[name] end
    local dynamic=s.worldEnabled and s.multiCrops and s.multiCrops[name]
    if dynamic then return dynamic.ref end
    local base
    if kind=='sales' then
        base=E.salesReference[name]
        -- All nine pilot commodities support the independently optional real-sales impact.
        if not base then base=E.virtualReference[name] end
    else base=E.virtualReference[name] end
    if not base then return (s.quantityRefs and s.quantityRefs[name]) or (s.liveRawRefs and s.liveRawRefs[name]) end
    local ref=base and base*(s.regionScale or 1) or nil
    if ref and LEWorldMarket then return LEWorldMarket.reference(s,name,ref) end
    return ref
end
-- Lagged, price-relative substitution among comparable cereals only. No recipe
-- propagation, no changes to real feed recipes. Snapshot before monthly updates.
local substitutes={'WHEAT','BARLEY','OAT','MAIZE','SORGHUM'}
function E.substitution(s)
    local prices,total,count,weights,totalWeight={},0,0,{},0
    if not (s.enabled and s.balanceEnabled and s.linksEnabled) then return prices end
    for _,name in ipairs(substitutes) do
        local g=s.goods[name]
        if g and (not s.activeNames or s.activeNames[name]) and (not s.worldEnabled or E.reference(s,name)) then
            local v=clamp(g.factor*E.pressure(g),0.55,1.65)
            local weight=s.worldEnabled and E.reference(s,name) or 1
            prices[name]=v; weights[name]=weight; total=total+v*weight; totalWeight=totalWeight+weight; count=count+1
        end
    end
    if count<2 then return {} end
    -- Center the redistribution, bounded to +/- 0.06 index points.
    local mean=total/totalWeight; local out={}; local largest=0
    for name,v in pairs(prices) do local d=0.15*(mean-v); out[name]=d; largest=math.max(largest,math.abs(d)) end
    local scale=largest>0.06 and 0.06/largest or 1
    for name,v in pairs(out) do out[name]=v*scale end
    return out
end
function E.virtualFlow(g,reference,supply,demand,closedMonth)
    local unit=reference*5
    local initial=g.stock*unit
    local desiredSales=supply*reference
    local desiredBuys=demand*reference
    local bought=math.min(desiredBuys, math.max(0,initial+desiredSales-0.4*unit))
    local sold=math.min(desiredSales, math.max(0,1.6*unit-initial+bought))
    local stock=clamp((initial+sold-bought)/unit,0.4,1.6)
    g.virtualReferenceUsed=reference; g.virtualMonth=closedMonth; g.virtualSold=sold; g.virtualBought=bought
    g.virtualUnmet=desiredBuys-bought; g.virtualStockDelta=stock-g.stock
    g.stock=stock
end
function E.advanceBalance(s,name,g,substitution,industry)
    local group=E.group(name)
    -- Supply responds to previous scarcity, demand to previous cost; stocks absorb flow.
    local p=E.pressure(g)
    local ref=E.reference(s,name)
    local physical=s.enabled and s.virtualEnabled and s.worldEnabled and ref and LEWorldMarket and (not s.activeNames or s.activeNames[name])
    local previousSupply=physical and g.worldMonth>=0 and g.worldSupplyBase or g.supply
    local previousDemand=physical and g.worldMonth>=0 and g.worldDemandBase or g.demand
    if g.industrySupplyBase and g.industrySupplyBase>=0 then previousSupply=g.industrySupplyBase end
    if g.industryDemandBase and g.industryDemandBase>=0 then previousDemand=g.industryDemandBase end
    local supply=clamp(1+(previousSupply-1)*0.82+0.07*(p-1)+0.055*signal(s,group..':supply')+0.035*signal(s,name..':supply'),0.6,1.5)
    local demandBase=clamp(1+(previousDemand-1)*0.85-0.045*(p-1)+0.045*signal(s,group..':demand')+0.025*signal(s,name..':demand'),0.6,1.5)
    local demand=clamp(demandBase+(substitution or 0),0.6,1.5)
    g.lastSubstitution=demand-demandBase
    if industry then
        g.industrySupplyBase=supply; g.industryDemandBase=demand
        g.industryDemand=industry.demand or 0; g.industrySupply=industry.supply or 0
        g.industryCapacityBase=industry.capacityBase or g.industryCapacityBase
        g.industryCapacity=industry.capacity or 0; g.industryActivity=industry.activity or 0; g.industryAvailability=industry.availability or 0; g.industryOrder=industry.orderIndex or 0; g.industryMargin=industry.margin or 0; g.industryMonth=s.month
        supply=clamp(supply+g.industrySupply,.6,1.5); demand=clamp(demand+g.industryDemand,.6,1.5)
    elseif g.industryMonth and g.industryMonth>=0 then
        for k,v in pairs(LEWorldMarket.industryFields) do if k~='industryCapacityBase' then g[k]=v end end
    end
    local stock=clamp(1+(g.stock-1)*0.83+0.28*(supply-demand),0.4,1.6)
    g.supply,g.demand=supply,demand
    if s.enabled and s.virtualEnabled and ref and (not s.activeNames or s.activeNames[name]) then
        -- Replace legacy abstract stock update; do not add another virtual shock.
        if s.worldEnabled and LEWorldMarket then LEWorldMarket.flow(s,name,g,ref,supply,demand,s.month-1) else E.virtualFlow(g,ref,supply,demand,s.month-1) end
    else
        g.stock=stock
    end
end
-- Experimental reference volumes in litres/month; not calibrated regional output.
E.salesReference={WHEAT=100000,BARLEY=100000,OAT=100000,MAIZE=100000,CANOLA=100000}
function E.recordSale(s,name,litres,paid)
    local g=s.goods[name]
    if not g or not E.valid(litres) or not E.valid(paid) or litres<=0 or paid<=0 then return false end
    g.sold=g.sold+litres; g.paid=g.paid+paid
    if s.enabled and s.balanceEnabled and s.salesImpactEnabled and E.reference(s,name,'sales') then g.pendingSales=g.pendingSales+litres; if LELiveMarket and s.live then LELiveMarket.deliver(s,name,litres) end end
    return true
end
function E.closeSalesMonth(s,name,g)
    g.lastSold,g.lastPaid=g.sold,g.paid; g.lastSalesStock=0
    local reference=E.reference(s,name,'sales')
    if g.ledgerActive==1 and g.ledgerMonth==s.month-1 then
        -- Player inflow is already settled in the trade ledger.
    elseif reference and s.enabled and s.balanceEnabled and s.salesImpactEnabled then
        local old=g.stock
        g.stock=clamp(old+math.min(0.20,g.pendingSales/reference*0.20),0.4,1.6)
        g.lastSalesStock=g.stock-old
    end
    g.sold,g.paid,g.pendingSales=0,0,0
end
function E.advance(s,month)
    if month<s.month or month-s.month>1200 then return false end
    while s.month<month do
        if LEWorldMarket then LEWorldMarket.syncLedger(s) end
        local substitution=E.substitution(s)
        local chains=LEWorldMarket and LEWorldMarket.chainSnapshot(s) or {}
        local industry=LEWorldMarket and LEWorldMarket.industrySnapshot(s) or {}
        s.month=s.month+1
        if LEWorldMarket then LEWorldMarket.plan(s,s.month-1) end
        for name,g in pairs(s.goods) do
            g.seed=(g.seed*48271)%MOD
            local _,vol=E.group(name)
            if LEWorldMarket and LEWorldMarket.ledgerApplies(s,name) and s.enabled then vol=vol*.35 end
            if not s.enabled then g.ledgerActive=0 end
            local shock=(g.seed/MOD*2-1)*vol
            g.factor=clamp(1+(g.factor-1)*0.88+shock,0.55,1.65)
            if s.balanceEnabled then E.advanceBalance(s,name,g,substitution[name],industry[name]) else g.lastSubstitution=0 end
            E.closeSalesMonth(s,name,g)
            g.chainCost=chains[name] or 1
        end
    end
    return true
end
-- Time-addressed noise: no RNG consumption from price queries or reloads.
function E.effective(g,month,hour,balanceEnabled,chainsEnabled)
    local h=E.hash(tostring(month)..':'..tostring(hour or 0),g.seed)
    h=(h*48271)%MOD; h=(h*48271)%MOD
    return clamp(g.factor*(1+(h/MOD*2-1)*0.015)*(balanceEnabled and E.pressure(g) or 1)*(chainsEnabled and (g.chainCost or 1) or 1),0.55,1.65)
end
function E.season(value,strength)
    if not E.valid(value) or value<=0 then return value end
    return 1+(value-1)*strength
end
function E.record(g,month,price)
    if not E.valid(price) or price<=0 then return end
    local h=g.history; local last=h[#h]
    if last and last.month==month then last.price=price
    elseif not last or month>last.month then h[#h+1]={month=month,price=price} end
    while #h>36 do table.remove(h,1) end
end
