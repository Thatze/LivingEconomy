-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2026 Living Economy contributors
-- 0.5.4: season-aware supply agreements, deferred settlement and virtual procurement.
LEMarketContracts={}
local C,E=LEMarketContracts,LEMarketEngine
local function valid(v) return E.valid(v) and v>=0 end
local function clamp(v,a,b) return math.max(a,math.min(b,v)) end
function C.init(s) s.contracts=s.contracts or {}; s.contractSeq=s.contractSeq or 0; s.contractRelations=s.contractRelations or {}; s.contractVirtual=s.contractVirtual or {}; s.contractVirtualOpen=s.contractVirtualOpen or {}; return s.contracts end
function C.stationName(st)
    if type(st.getName)~='function' then return nil end
    local ok,n=pcall(st.getName,st); if ok and type(n)=='string' and n~='' then return n end
end
-- Categories are catalog-based, not a claim about a player's equipment or fields.
local animal={MILK=true,BUFFALOMILK=true,GOATMILK=true,EGG=true,WOOL=true,ALPACAWOOL=true,ALPACAFLEECE=true,HONEY=true}
local forage={GRASS_WINDROW=true,DRYGRASS_WINDROW=true,SILAGE=true,STRAW=true}
local horticulture={STRAWBERRY=true,TOMATO=true,LETTUCE=true,NAPACABBAGE=true,SPRING_ONION=true,CHILLI=true,GARLIC=true}
local function crop(n,s) local w=LEWorldMarket;return w and ((s and w.multiCrop(s,n)) or w.crops[n] or w.extraCrops[n]) end
function C.category(s,n)
    if animal[n] or forage[n] or ((s.liveProfile or 0)>=5 and LEWorldMarket.isSilage(n)) or (s.multiCrops and s.multiCrops[n] and n:find('_WINDROW',1,true)) then return 'animal' end
    if crop(n,s) or horticulture[n] then return 'crop' end
    if s.industryRecipes and s.industryRecipes[n] then
        for _,recipes in pairs(s.industryRecipes) do for _,r in ipairs(recipes) do for _,v in ipairs(r.inputs or {}) do if v.name==n then return 'intermediate' end end end end
        return 'final'
    end
    return 'other'
end
-- A contract calendar is read-only and separate from the frozen simulation
-- calendar. Prefer the native map harvest months when the survey knows them.
local function calendar(n,s,context)
    local native=context and context.harvest and context.harvest[n]
    if native and #native>0 then local r={};for _,m in ipairs(native) do r[m]=1 end;return r,'native' end
    local c=crop(n,s);return c and c.harvest or nil,'model'
end
function C.seasonal(s,n,context)
    -- Hay/silage, animal products and manufacturing outputs can be made from
    -- stored inputs at any time. Raw grass, windrow crops and straw are seasonal.
    if animal[n] or n=='SILAGE' or n=='DRYGRASS_WINDROW' or ((s.liveProfile or 0)>=5 and LEWorldMarket.isSilage(n)) then return false end
    local h=calendar(n,s,context);if h then for _,v in pairs(h) do if v>0 then return true end end end
    return false
end
-- Current-or-next harvest helper, kept for the calendar diagnostics.
function C.harvestWindow(n,now,s,context)
    local h=calendar(n,s,context);if not h then return nil end
    local function inSeason(m) return (h[m%12] or 0)>0 end
    for d=0,12 do local m=now+d;if inSeason(m) then
        local last=m;while last<m+11 and inSeason(last+1) do last=last+1 end
        return m,last
    end end
end
function C.window(s,n,urgent,context)
    local now=s.month
    if C.seasonal(s,n,context) then
        local h,source=calendar(n,s,context)
        local function inSeason(m) return (h[m%12] or 0)>0 end
        local all=true;for m=0,11 do if not inSeason(m) then all=false;break end end
        -- A map with year-round harvest still needs a forward commitment,
        -- but has no distinct seasonal boundary to wait for.
        if all then return now+1,now+3,'harvest',source end
        local first=now+1
        if inSeason(now) then while inSeason(first) do first=first+1 end end
        while not inSeason(first) do first=first+1 end
        local last=first;while inSeason(last+1) do last=last+1 end
        return first,last,'harvest',source
    end
    -- Processed goods, greenhouse and animal production are flexible, not
    -- dependent on the original input crop's harvest period.
    return now,now+2,(s.industryRecipes and s.industryRecipes[n]) and 'processing' or 'flex','continuous'
end
-- Player forward production is based on ALL owned field hectares, not on
-- the currently planted crop. Both yields are planning scenarios, not a
-- diagnosis of fertilization, Precision Farming, yield buffs or crop density.
local yieldFallback={STRAW=25000,GRASS_WINDROW=12000,POTATO=41000,SUGARBEET=57000,SUGARCANE=110000,CARROT=70000,PARSNIP=65000,BEETROOT=60000}
function C.cropYield(s,n,context)
    local c=crop(n,s)
    local y=context and context.yields and context.yields[n]
    if n=='STRAW' and context and context.strawYield then y=context.strawYield end
    if not valid(y) or y<=0 then y=s.cropYields and s.cropYields[n] or (c and c.yield) end
    if not valid(y) or y<=0 then y=yieldFallback[n] or 10000 end
    return y
end
function C.farmCapacity(s,n,months,farmPotential,context,tier)
    if C.seasonal(s,n,context) then
        local y=C.cropYield(s,n,context)
        local owned=context and context.ownedArea
        -- 20% headroom; intensive scenario estimates fertilization PLUS
        -- favorable field condition. Straw is a co-product: lower uplift.
        local effective=y*.8*(tier=='intensive' and (n=='STRAW' and 1.2 or 1.75) or 1)
        if valid(owned) then return owned*effective,'owned-area',effective,owned end
        local harvest=farmPotential and farmPotential[n]
        if valid(harvest) and harvest>0 then return harvest*.8,'standing-crop' end
        return math.min(10000,y*.8),'starter'
    end
    -- Continuous output: no regional millions. Begin modestly and scale
    -- from the player's actual observed monthly sales, not AI consumption.
    local g=s.goods and s.goods[n]
    local observed=g and math.max(g.lastSold or 0,g.sold or 0) or 0
    return math.min(250000,math.max(10000,observed*1.25)*months),'sales-history'
end
local baseSow={WHEAT={6,7},BARLEY={6,7},OAT={0,1},MAIZE={1,2},CANOLA={5,6}}
-- Approximate concurrent land use, not a crop-rotation simulator. Use the
-- preceding sowing calendar where known, otherwise six months of occupation.
function C.planStart(s,n,first,context)
    local c=crop(n,s)
    local sow=context and context.sow and context.sow[n]
    if not sow or #sow==0 then sow=c and c.sow or baseSow[n] end
    if sow and #sow>0 then
        local periods={};for _,v in ipairs(sow) do periods[v]=true end
        for distance=1,12 do if periods[(first-distance)%12] then
            local start=first-distance;while start>first-12 and periods[(start-1)%12] do start=start-1 end
            return math.max(0,start)
        end end
    end
    return math.max(0,first-6)
end
-- Active contracts reserve their planned hectares; delivered contracts
-- retain the proportional hectares through the overlapping crop cycle.
-- Straw can be harvested alongside cereals and does not occupy extra land.
function C.reservedArea(s,n,farm,first,last)
    local used=0
    for _,c in ipairs(C.init(s)) do
        if c.financial==1 and c.farm==farm and valid(c.planHa) and c.planStart and c.deadline>=first and c.planStart<=last and (n==c.good or (n~='STRAW' and c.good~='STRAW')) then
            local fraction=c.status=='active' and 1 or clamp((c.delivered or 0)/c.amount,0,1)
            used=used+c.planHa*fraction
        end
    end
    return used
end
function C.legacyReserved(s,n,farm,first,last)
    local used=0
    for _,c in ipairs(C.init(s)) do
        if c.financial==1 and c.farm==farm and c.good==n and not valid(c.planHa) and C.kind(c)~='emergency' and c.deadline>=first and C.start(c)<=last then
            used=used+(c.status=='active' and c.amount or (c.delivered or 0))
        end
    end
    return used
end
-- Critical procurement, not a recurring spot premium. All quantities are
-- current physical-model quantities. Pending sales and credible near-term
-- normal procurement reduce the unmet need; a forecast deficit alone cannot
-- generate a premium. Cooldown includes completed, cancelled and expired
-- contracts, so changing stations or reloading cannot reset it.
function C.urgentNeed(s,n,farm,q)
    if not q or not q.plan or not valid(q.desired) or q.desired<=0 or not valid(q.plan.safety) or q.plan.safety<=0 or not valid(q.plan.target) or q.plan.target<=0 or not valid(q.stock) then return nil end
    local threshold=math.min(q.plan.safety*.5,q.plan.target*.25,q.desired*.25)
    local stock=q.stock+(q.pending or 0)
    if stock>=threshold then return nil end
    local last=s.month+((s.live.slot or 0)>=9 and 1 or 0)
    local slots=math.max(1,12-(s.live.slot or 0))
    local nearFraction=math.min(1,3/slots)
    local remainingOffer=math.max(0,(q.offer or 0)-(q.sold or 0))
    local incoming=math.min(remainingOffer,remainingOffer*nearFraction+(q.offerBudget or 0))
    -- Plausible stock available for those deliveries, including production
    -- already scheduled for the next slots of this very month.
    if valid(q.farm) then incoming=math.min(incoming,q.farm+math.max(0,(q.harvest or 0)-(q.produced or 0))*nearFraction) end
    for _,c in ipairs(C.init(s)) do
        if c.financial==1 and c.good==n then
            if C.kind(c)=='emergency' and c.farm==farm and (c.status=='active' or s.month-(c.acceptedMonth or c.created)<3) then return nil end
            if c.status=='active' and C.start(c)<=last and c.deadline>=s.month then incoming=incoming+math.max(0,c.amount-c.delivered) end
        end
    end
    incoming=incoming+math.min(q.desired*.25,(q.directConsumerStock or 0)+(q.directConsumerPending or 0)+(q.directIndustryStock or 0)+(q.directIndustryPending or 0))
    local missing=threshold-stock-incoming
    if missing<100 then return nil end
    local severity=clamp(missing/math.max(threshold,1),0,1)
    return math.min(missing,q.desired*.15,50000),.03+.09*severity,last,threshold,stock+incoming
end
function C.reservedFarmCapacity(s,n,farm,first,last)
    local used=0
    for _,c in ipairs(C.init(s)) do
        if c.financial==1 and c.farm==farm and c.good==n and c.deadline>=first and C.start(c)<=last then
            if c.status=='active' then used=used+c.amount
            elseif c.status~='historical' then used=used+(c.delivered or 0) end
        end
    end
    return used
end
function C.start(c) return c.startMonth or c.created end
function C.kind(c) return c.kind or 'legacy' end
-- Shared regional procurement budget, not a physical purchase or a promise of
-- additional demand. Offers are alternatives until accepted. All stations and
-- farms draw on the same per-good period budget.
function C.procurement(s,n,q,projection)
    local slots={};local now=s.month;local stock=q.stock+(q.pending or 0)
    local remaining=q.desired*math.max(0,1-s.live.slot/12)
    local expected=math.max(0,(q.offer or 0)-(q.sold or 0))
    local ai=s.contractVirtualOpen and s.contractVirtualOpen[n]
    local committed=ai and ai.month==now and math.max(0,ai.target-(q.sold or 0)) or 0
    local gap=math.max(0,q.plan.target+remaining-stock-math.max(expected*.65,committed))
    -- Regular orders replace part of the future spot/AI procurement, even if
    -- stocks are healthy. Only the current net restocking gap adds a one-off
    -- premium volume; do not sum the same projected deficit every month.
    local peakMonth,peak=now,gap
    for m=now+1,now+23 do local v=projection and projection[n] and projection[n][m-now+1];local f=v and v.flow
        if f and valid(f.target) and valid(f.stock) then local need=math.max(0,f.target-f.stock)+(f.unmet or 0);if need>peak then peakMonth,peak=m,need end end
    end
    for m=now,now+23 do
        local v=projection and projection[n] and projection[n][m-now+1];local f=v and v.flow
        local use=m==now and remaining or (f and valid(f.desired) and f.desired or q.desired)
        local observed=m==now and math.max(0,(q.player or 0)+(q.pending or 0)+(q.directConsumerReceived or 0)+(q.directIndustryReceived or 0)+(q.directConsumerPending or 0)+(q.directIndustryPending or 0)) or 0
        local extra=m==now and gap*.5 or (m==peakMonth and (peak-gap)*.5 or 0)
        local other=m==now and committed or 0
        local cap=math.max(0,math.min(use*.65+extra,use+extra-other)-observed)
        slots[m]={free=cap,initial=cap,use=use,extra=extra,price=v and valid(v.price) and clamp(v.price,.75,1.25) or 1,forecast=f~=nil,gap=m==now and gap or (f and valid(f.target) and valid(f.stock) and math.max(0,f.target-f.stock)+(f.unmet or 0) or 0)}
    end
    local active={};for _,c in ipairs(C.init(s)) do if c.status=='active' and c.good==n and c.deadline>=now and c.channel~='wholesale' then active[#active+1]=c end end
    table.sort(active,function(a,b) if a.deadline~=b.deadline then return a.deadline<b.deadline end;return (a.id or 0)<(b.id or 0) end)
    -- Reserve entire outstanding commitments, including amounts beyond one
    -- month's cap. Any shortfall in their window reduces the remaining horizon
    -- instead of publishing replacement orders against already committed goods.
    for _,c in ipairs(active) do
        local left=math.max(0,c.amount-c.delivered);local allocated=0
        for m=math.max(now,C.start(c)),math.min(now+23,c.deadline) do
            local r=slots[m];local due=c.installments and math.max(0,c.amount*math.min(c.installments,m-C.start(c)+1)/c.installments-c.delivered-allocated) or left
            local take=math.min(left,r.free,due);r.free=r.free-take;left=left-take;allocated=allocated+take
        end
        if left>0 then for m=now,now+23 do local r=slots[m];local take=math.min(left,r.free);r.free=r.free-take;left=left-take;if left<=0 then break end end end
    end
    return slots,gap,committed
end
function C.offers(s,stations,ids,farm,projection,farmPotential,context)
    local out,counts={},{}; if not s.enabled or not s.live or not farm or farm<=0 then return out end
    local groups={};local budgets={}
    for _,st in ipairs(stations) do local n=C.stationName(st); if n then counts[n]=(counts[n] or 0)+1 end end
    for _,st in ipairs(stations) do local station=C.stationName(st)
        if station and counts[station]==1 and not st.hideFromPricesMenu and (not E.valid(st.ownerFarmId) or st.ownerFarmId<=0 or (AccessHandler and st.ownerFarmId==AccessHandler.EVERYONE)) and type(st.addFillLevelFromTool)=='function' and type(st.getEffectiveFillTypePrice)=='function' then
            for id,accepted in pairs(st.acceptedFillTypes or {}) do local n=ids[id]; local q=n and s.live.rows[n]
                if accepted and q and q.plan and valid(q.stock) and valid(q.plan.target) and valid(q.desired) and valid(q.ref) and q.ref>0 then
                    local active=false;for _,c in ipairs(C.init(s)) do if c.status=='active' and c.good==n and c.farm==farm and c.station==station and C.kind(c)~='emergency' then active=true;break end end
                    local ok,p=pcall(st.getEffectiveFillTypePrice,st,id)
                    if ok and valid(p) and p>0 then
                        local budget=budgets[n];if not budget then local slots,gap,ai=C.procurement(s,n,q,projection);budget={slots=slots,gap=gap,ai=ai};budgets[n]=budget end
                        local relation=C.relation(s,farm,station)
                        local seenHarvestAmounts={}
                        local function offer(first,last,k,tiers,calendarSource,yieldTier)
                            local total,regular,priceFactor,months,shortage,forecastMonths=0,0,0,0,0,0
                            for m=first,last do local r=budget.slots[m];if r then total=total+r.free;regular=regular+r.use;priceFactor=priceFactor+r.price;months=months+1;shortage=math.max(shortage,r.gap);if r.forecast then forecastMonths=forecastMonths+1 end end end
                            if months==0 then return end
                            local capacity,capacitySource,perHa,owned=C.farmCapacity(s,n,months,farmPotential,context,yieldTier)
                            local reserved=C.reservedFarmCapacity(s,n,farm,first,last)
                            local planStart,freeArea
                            if k=='harvest' and perHa then
                                planStart=C.planStart(s,n,first,context)
                                local occupied=C.reservedArea(s,n,farm,planStart,last)
                                local legacy=C.legacyReserved(s,n,farm,first,last)
                                freeArea=math.max(0,owned-occupied-legacy/perHa)
                                reserved=occupied*perHa+legacy
                            end
                            local freeFarm=math.max(0,capacity-reserved)
                            local available=math.min(total,freeFarm)
                            local lot=available<1000 and 100 or 1000
                            if available<lot then return end
                            priceFactor=priceFactor/months
                            local basis=clamp(.97+.03*shortage/math.max(q.plan.target,1)+relation.score*.0002,.95,1.03)
                            local price=p*1000*priceFactor*basis
                            if first<=s.month then price=math.min(price,p*1000*.99) end
                            local already=k=='harvest' and seenHarvestAmounts or {};local candidates=groups[n] or {};groups[n]=candidates
                            for _,t in ipairs(tiers) do
                                local amount=math.floor(available*t[2]/lot)*lot
                                if amount>=lot and not already[amount] then already[amount]=true
                                    candidates[#candidates+1]={station=station,good=n,amount=amount,price=price,market=p*1000,gap=total,shortage=shortage,regularUse=regular,forecastMonths=forecastMonths,aiReserved=budget.ai,farmCapacity=capacity,farmReserved=reserved,farmFree=freeFarm,capacitySource=capacitySource,calendarSource=calendarSource,created=s.month,startMonth=first,deadline=last,kind=k,size=t[1],rank=t[3],sequence=s.contractSeq,farm=farm,status='offer',yieldTier=perHa and yieldTier or nil,planHa=perHa and amount/perHa or nil,planStart=planStart,planYield=perHa,ownedArea=owned,freeArea=freeArea}
                                end
                            end
                        end
                        local first,last,kind,calendarSource=C.window(s,n,false,context)
                        if not active then
                            local tiers={{'large',1,1},{'medium',.5,2},{'small',.25,3}}
                            offer(first,last,kind,tiers,calendarSource,kind=='harvest' and 'base' or nil)
                            if kind=='harvest' then
                                if context and valid(context.ownedArea) and context.ownedArea>0 then
                                    offer(first,last,kind,{{'large',1,1.1},{'medium',.5,2.1},{'small',.25,3.1}},calendarSource,'intensive')
                                end
                            elseif relation.score>=0 and q.desired>=4000 then
                                offer(first,first+5,'long',{{'large',1,4}},calendarSource)
                                offer(first,first+11,'annual',{{'large',1,5}},calendarSource)
                            end
                        end
                        if kind=='harvest' then
                            local needed,premium,deadline,threshold,covered=C.urgentNeed(s,n,farm,q)
                            if needed then
                                local capacity=C.farmCapacity(s,n,1,farmPotential,context,'intensive')
                                local regular=0;for m=s.month,deadline do regular=regular+budget.slots[m].free end
                                local limit=math.min(needed,math.max(1000,capacity*.10),regular)
                                local lot=limit<1000 and 100 or 1000;local amount=math.floor(limit/lot)*lot
                                if amount>=lot then
                                    local candidates=groups[n] or {};groups[n]=candidates
                                    candidates[#candidates+1]={station=station,good=n,amount=amount,price=p*1000*(1+premium),market=p*1000,gap=needed,shortage=threshold-covered,farmCapacity=math.max(1000,capacity*.10),farmFree=limit,capacitySource='emergency',calendarSource='urgent',created=s.month,startMonth=s.month,deadline=deadline,kind='emergency',size='small',rank=0,sequence=s.contractSeq,farm=farm,status='offer',crisisThreshold=threshold,crisisCovered=covered}
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    -- One alternative per commodity first, then distribute remaining slots
    -- round-robin. Stable ordering and no global station deduplication.
    local names={};for n,rows in pairs(groups) do if #rows>0 then names[#names+1]=n;table.sort(rows,function(a,b)
        if a.rank~=b.rank then return a.rank<b.rank end;if a.price~=b.price then return a.price>b.price end
        if a.station~=b.station then return a.station<b.station end;return a.kind<b.kind end)
        local first,rest,seen={},{},{};for _,c in ipairs(rows) do local k=c.kind..':'..c.size..':'..tostring(c.yieldTier);if not seen[k] then first[#first+1]=c;seen[k]=true else rest[#rest+1]=c end end
        for _,c in ipairs(rest) do first[#first+1]=c end;groups[n]=first
    end end
    table.sort(names,function(a,b) local x,y=groups[a][1],groups[b][1];if x.amount~=y.amount then return x.amount>y.amount end;return a<b end)
    local i=1;while #out<512 do local found=false;for _,n in ipairs(names) do local c=groups[n][i];if c then out[#out+1]=c;found=true;if #out>=512 then break end end end;if not found then break end;i=i+1 end
    return out
end
function C.acceptLegacy(s,offer,board)
    local list=C.init(s); if not offer or (offer.sequence~=nil and offer.sequence~=s.contractSeq) or (not board and offer.created~=s.month) or offer.status~='offer' or not valid(offer.amount) or offer.amount<=0 or not valid(offer.price) or offer.price<=0 then return nil end
    if C.kind(offer)=='emergency' then
        local q=s.live and s.live.rows[offer.good]
        local needed=C.urgentNeed(s,offer.good,offer.farm,q)
        if not needed or offer.amount>needed+1e-6 then return nil end
    end
    if #list>=128 then for i,c in ipairs(list) do
        if c.status=='historical' or (c.status=='settled' and c.deadline<s.month and (C.kind(c)~='emergency' or s.month-(c.acceptedMonth or c.created)>=3)) then table.remove(list,i);break end
    end end
    if #list>=128 then return nil end
    if not board then for _,c in ipairs(list) do if c.status=='active' and c.good==offer.good and c.farm==offer.farm and c.station==offer.station and (C.kind(c)=='emergency')==(C.kind(offer)=='emergency') then return nil end end end
    s.contractSeq=s.contractSeq+1; local c={};for k,v in pairs(offer) do c[k]=v end
    c.id=s.contractSeq;c.acceptedMonth=s.month;c.status='active';c.delivered=0;c.nativePaid=0;c.shadowAdjustment=0;c.financial=1;c.withheld=0;c.settlement=0;c.penalty=0;c.technicalHold=0;list[#list+1]=c;return c
end
function C.expire(s) for _,c in ipairs(C.init(s)) do if c.status=='active' and s.month>c.deadline then c.status=(c.minAmount and c.delivered>=c.minAmount-1e-6) and 'completed' or 'expired' end end end
function C.find(s,id) for _,c in ipairs(C.init(s)) do if c.id==id then return c end end end
function C.allocate(c,month,farm,station,good,litres,paid)
    if not c or c.status~='active' or month<C.start(c) or month>c.deadline or farm~=c.farm or station~=c.station or good~=c.good or not valid(litres) or litres<=0 or not valid(paid) or paid<=0 then return 0,0 end
    local used=math.min(litres,C.due(c,month)); local adjustment=used*(c.price/1000-paid/litres)
    c.delivered=c.delivered+used;c.nativePaid=c.nativePaid+paid*used/litres;c.shadowAdjustment=c.shadowAdjustment+adjustment
    if c.delivered>=c.amount-1e-6 then c.status='completed' end
    return used,adjustment
end
-- Only verified, actually accepted physical sales reach this allocation.
function C.relation(s,farm,station)
    C.init(s);local key=tostring(farm)..':'..station;local r=s.contractRelations[key]
    if not r then return {score=0,success=0,failed=0} end;return r
end
function C.loyalty(s,farm,buyer)
    local r=C.relation(s,farm,buyer);return r.success>=3 and clamp(r.score*.08,0,8) or 0
end
function C.payRates(s,c,book)
    if c.kind~='recurring' or not c.installments or c.financial~=1 or (c.status~='active' and c.status~='completed') then return false end
    local fulfilled=math.min(c.installments-1,math.max(0,s.month-C.start(c)+1),math.floor(c.delivered/c.amount*c.installments+1e-8))
    if fulfilled<=(c.paidInstallments or 0) then return false end
    local cumulative=math.floor(c.amount*c.price/1000*fulfilled/c.installments*100+.5)/100
    local delta=cumulative-(c.ratePaid or 0);if delta<0 then return false end
    local before=c.status;c.status='settling';local ok,result=pcall(book,delta,c.farm)
    if ok and result==false then c.status=before;return false end
    if not ok or result~=true then return false end
    c.ratePaid=cumulative;c.paidInstallments=fulfilled;c.status=before;return true,delta
end
function C.match(s,farm,station,good)
    local out={};for _,c in ipairs(C.init(s)) do
        if c.financial==1 and c.status=='active' and c.farm==farm and c.station==station and c.good==good and s.month>=C.start(c) and s.month<=c.deadline and C.due(c,s.month)>1e-6 then out[#out+1]=c end
    end
    table.sort(out,function(a,b) if (a.id==s.contractPriority)~=(b.id==s.contractPriority) then return a.id==s.contractPriority end;if a.deadline~=b.deadline then return a.deadline<b.deadline end;return a.id<b.id end);return out
end
function C.deliveryPlan(list,litres,month)
    local left=litres;local plan={};for _,c in ipairs(list) do local used=math.min(left,month and C.due(c,month) or math.max(0,c.amount-c.delivered));if used>0 then plan[#plan+1]={c=c,used=used};left=left-used end;if left<=0 then break end end
    return plan,litres-left
end
function C.commitDelivery(plan,litres,held)
    for _,v in ipairs(plan) do local c=v.c;c.delivered=math.min(c.amount,c.delivered+v.used);c.withheld=(c.withheld or 0)+held*v.used/litres;if c.delivered>=c.amount-1e-6 then c.delivered=c.amount;c.status='completed' end end
end
function C.invoice(c)
    local framework=c.kind=='framework' and c.minAmount and c.delivered>=c.minAmount-1e-6 and c.status=='active'
    if c.financial~=1 or not (({completed=true,expired=true,cancelled=true})[c.status] or framework) then return nil end
    local gross=c.delivered*c.price/1000;local penalty=(c.status=='completed' or framework or c.technicalHold==1) and 0 or math.max(0,(c.minAmount or c.amount)-c.delivered)*c.price/1000*.10
    return math.floor((gross-penalty-(c.ratePaid or 0))*100+.5)/100,penalty,gross
end
function C.settle(s,c,book)
    local net,penalty=C.invoice(c);if not net then return false end
    local before=c.status;c.status='settling';local ok,result=pcall(book,net,c.farm)
    if ok and result==false then c.status=before;return false end
    if not ok or result~=true then c.status='settling';return false end -- uncertain side effect: no automatic retry
    c.status='settled';c.settlement=net;c.penalty=penalty;c.settledMonth=s.month
    local party=c.buyer or c.station;local key=tostring(c.farm)..':'..party;local r=C.relation(s,c.farm,party);s.contractRelations[key]=r
    if before=='completed' or (before=='active' and c.kind=='framework' and c.minAmount and c.delivered>=c.minAmount) then r.success=r.success+1;r.score=clamp(r.score+5,-100,100) elseif c.technicalHold~=1 then r.failed=r.failed+1;r.score=clamp(r.score-10,-100,100) end
    return true
end
-- Virtual agreements earmark existing regional procurement, never create stock.
-- At month close use actual simulated AI purchases, not a second transaction.
function C.virtualPlan(s,l)
    C.init(s);if not l then return {} end
    local out={};for n,q in pairs(l.rows) do
        local v=s.contractVirtualOpen[n]
        if not v or v.month~=s.month then
            local player=0;for _,c in ipairs(s.contracts) do if c.financial==1 and c.status=='active' and c.good==n and C.start(c)<=s.month and c.deadline>=s.month then player=player+math.max(0,c.amount-c.delivered)/math.max(1,c.deadline-s.month+1) end end
            local h=s.contractVirtual[n];local reliability=h and (h.success+2)/(h.success+h.failed+4) or .5
            local target=math.max(0,math.min(q.offer or 0,(q.plan.procurement or 0)*(.20+.30*reliability)-player*.35));v={month=s.month,target=target,delivered=0};s.contractVirtualOpen[n]=v
        end
        if v.target>=1 then out[n]={month=v.month,target=v.target,delivered=math.min(v.target,q.sold or 0)} end
    end;return out
end
function C.closeVirtual(s,l,planned,closed)
    C.init(s);for n,v in pairs(planned or {}) do local q=l.rows[n];local old=s.contractVirtual[n] or {success=0,failed=0};if old.month~=closed then
        local delivered=math.min(v.target,q and q.sold or 0);old.month=closed;old.target=v.target;old.delivered=delivered
        if delivered>=v.target*.95 then old.success=old.success+1 else old.failed=old.failed+1 end;s.contractVirtual[n]=old
    end end
end
local stringFields={'station','good','status'};local intFields={'id','created','deadline','farm'};local floatFields={'amount','price','market','gap','delivered','nativePaid','shadowAdjustment'}
function C.write(x,s)
    local list=C.init(s);setXMLInt(x,'livingEconomy.contractTrial#seq',s.contractSeq)
    for i,c in ipairs(list) do local k=('livingEconomy.contractTrial.contract(%d)'):format(i-1)
        for _,n in ipairs(stringFields) do setXMLString(x,k..'#'..n,c[n]) end
        for _,n in ipairs(intFields) do setXMLInt(x,k..'#'..n,c[n]) end
        for _,n in ipairs(floatFields) do setXMLFloat(x,k..'#'..n,c[n]) end
        if c.yieldTier and c.planHa and c.planStart and c.planYield then
            setXMLString(x,k..'#yieldTier',c.yieldTier);setXMLFloat(x,k..'#planHa',c.planHa);setXMLInt(x,k..'#planStart',c.planStart);setXMLFloat(x,k..'#planYield',c.planYield)
        end
        if C.board then C.board.writeMeta(x,k,c) end
        setXMLInt(x,k..'#startMonth',C.start(c));setXMLString(x,k..'#kind',C.kind(c));if c.size then setXMLString(x,k..'#size',c.size) end;setXMLInt(x,k..'#financial',c.financial or 0);setXMLInt(x,k..'#technicalHold',c.technicalHold or 0);setXMLInt(x,k..'#settledMonth',c.settledMonth or -1);for _,n in ipairs({'withheld','settlement','penalty'}) do setXMLFloat(x,k..'#'..n,c[n] or 0) end
    end
    local function writeMap(map,prefix,fields) local keys={};for k in pairs(map) do keys[#keys+1]=k end;table.sort(keys);for i,key in ipairs(keys) do local k=prefix..'('..(i-1)..')';setXMLString(x,k..'#key',key);for _,f in ipairs(fields) do setXMLFloat(x,k..'#'..f,map[key][f] or 0) end end end
    writeMap(s.contractRelations,'livingEconomy.contractTrial.relation',{'score','success','failed'});writeMap(s.contractVirtual,'livingEconomy.contractTrial.virtual',{'month','target','delivered','success','failed'});writeMap(s.contractVirtualOpen,'livingEconomy.contractTrial.virtualOpen',{'month','target','delivered'})
    setXMLInt(x,'livingEconomy.contractTrial#auto',s.contractAuto==false and 0 or 1)
end
function C.read(x,s)
    local list=C.init(s); s.contractSeq=getXMLInt(x,'livingEconomy.contractTrial#seq') or 0; assert(valid(s.contractSeq) and s.contractSeq%1==0)
    local seen={};for i=0,127 do local k=('livingEconomy.contractTrial.contract(%d)'):format(i);if not hasXMLProperty(x,k..'#id') then break end
        local c={};for _,n in ipairs(stringFields) do c[n]=getXMLString(x,k..'#'..n);assert(type(c[n])=='string' and c[n]~='') end
        for _,n in ipairs(intFields) do c[n]=getXMLInt(x,k..'#'..n);assert(valid(c[n]) and c[n]%1==0) end
        for _,n in ipairs(floatFields) do c[n]=getXMLFloat(x,k..'#'..n);assert(E.valid(c[n]) and (n=='shadowAdjustment' or c[n]>=0)) end
        c.startMonth=getXMLInt(x,k..'#startMonth') or c.created;c.kind=getXMLString(x,k..'#kind') or 'legacy';c.size=getXMLString(x,k..'#size');if c.size and not ({small=true,medium=true,large=true,farm=true,growth=true})[c.size] then c.size=nil end
        assert(valid(c.startMonth) and c.startMonth%1==0 and c.startMonth>=c.created and c.startMonth<=c.deadline and ({legacy=true,stock=true,flex=true,harvest=true,processing=true,long=true,annual=true,emergency=true,procurement=true,private=true,recurring=true,framework=true})[c.kind])
        if C.board then C.board.readMeta(x,k,c) end
        c.yieldTier=getXMLString(x,k..'#yieldTier')
        if c.yieldTier then
            c.planHa=getXMLFloat(x,k..'#planHa');c.planStart=getXMLInt(x,k..'#planStart');c.planYield=getXMLFloat(x,k..'#planYield')
            assert((c.yieldTier=='base' or c.yieldTier=='intensive') and c.kind=='harvest' and valid(c.planHa) and c.planHa>0 and valid(c.planStart) and c.planStart%1==0 and c.planStart<=c.startMonth and valid(c.planYield) and c.planYield>0)
        end
        assert(c.id>0 and c.id<=s.contractSeq and not seen[c.id] and c.amount>0 and c.price>0 and c.delivered<=c.amount+1e-5 and c.farm>0 and c.deadline>=c.created and c.created<=s.month and (c.status=='active' or c.status=='completed' or c.status=='expired' or c.status=='cancelled' or c.status=='settled' or c.status=='settling' or c.status=='historical'))
        c.financial=getXMLInt(x,k..'#financial') or 0;assert(c.financial==0 or c.financial==1);c.technicalHold=getXMLInt(x,k..'#technicalHold') or 0;assert(c.technicalHold==0 or c.technicalHold==1);c.settledMonth=getXMLInt(x,k..'#settledMonth') or -1;for _,n in ipairs({'withheld','settlement','penalty'}) do c[n]=getXMLFloat(x,k..'#'..n) or 0;assert(E.valid(c[n]) and (n=='settlement' or c[n]>=0)) end
        if c.financial==0 then c.status='historical' end
        seen[c.id]=true;list[#list+1]=c
    end;C.expire(s)
    local function readMap(map,prefix,fields) for i=0,4095 do local k=prefix..'('..i..')';if not hasXMLProperty(x,k..'#key') then break end;local key=getXMLString(x,k..'#key');local r={};for _,f in ipairs(fields) do r[f]=getXMLFloat(x,k..'#'..f);assert(E.valid(r[f])) end;map[key]=r end end
    readMap(s.contractRelations,'livingEconomy.contractTrial.relation',{'score','success','failed'});readMap(s.contractVirtual,'livingEconomy.contractTrial.virtual',{'month','target','delivered','success','failed'});readMap(s.contractVirtualOpen,'livingEconomy.contractTrial.virtualOpen',{'month','target','delivered'});s.contractAuto=getXMLInt(x,'livingEconomy.contractTrial#auto')~=0
end
function C.audit()
    local s={month=10,industryRecipes={FLOUR={{inputs={{name='WHEAT'}}}},BREAD={{inputs={{name='FLOUR'}}}}}}
    local a,b,k=C.window(s,'WHEAT',false);assert(a==16 and b==17 and k=='harvest')
    a,b,k=C.window(s,'FLOUR',false);assert(a==10 and b==12 and k=='processing')
    a,b,k=C.window(s,'BREAD',false);assert(a==10 and b==12 and k=='processing')
    a,b,k=C.window(s,'GRASS_WINDROW',false);assert(a==13 and b==18 and k=='harvest')
    a,b,k=C.window(s,'SILAGE',false);assert(a==10 and b==12 and k=='flex')
    a,b,k=C.window(s,'STRAW',false);assert(a==15 and b==17 and k=='harvest')
    assert(C.category(s,'WHEAT')=='crop' and C.category(s,'FLOUR')=='intermediate' and C.category(s,'BREAD')=='final' and C.category(s,'MILK')=='animal')
    local c={created=10,startMonth=16,deadline=17,farm=1,station='M',good='WHEAT',status='active',amount=1000,delivered=0,price=1000,nativePaid=0,shadowAdjustment=0}
    assert(C.allocate(c,15,1,'M','WHEAT',500,400)==0)
    local used,delta=C.allocate(c,16,1,'M','WHEAT',1500,1800);assert(used==1000 and math.abs(delta+200)<1e-8 and c.status=='completed')
    assert(C.allocate(c,17,1,'M','WHEAT',500,400)==0)
    local t={month=16};local o={created=16,startMonth=16,deadline=17,farm=1,station='M',good='WHEAT',status='offer',amount=1000,price=1000,market=900,gap=2000};local c2=C.accept(t,o);local p,u=C.deliveryPlan(C.match(t,1,'M','WHEAT'),1500);assert(u==1000);C.commitDelivery(p,u,900);assert(c2.status=='completed' and c2.withheld==900);local cash=0;assert(C.settle(t,c2,function(x)cash=cash+x;return true end));assert(cash==1000 and not C.settle(t,c2,function()error('duplicate')end));assert(C.relation(t,1,'M').score==5)
    local c3=C.accept(t,o);c3.delivered=200;c3.status='expired';local net,fee=C.invoice(c3);assert(net==120 and fee==80)
    return 'future harvest/continuous windows, categories, allocation, surplus, deferred settlement, duplicate guard, partial-default penalty, relationships'
end

-- Persistent independent order board (0.5.5.5-0.5.5.7).
-- Buyer identities and orders are virtual; the station is only a handover
-- point. Published terms never depend on the player's fields or inventory.
local B={}
C.board=B
local MAX_ORDERS=1800
local function sortedKeys(t) local a={} for k in pairs(t or {}) do a[#a+1]=k end table.sort(a);return a end
local function hash(s,k) return E.hash(tostring(k),s.worldSeed or 91827)/2147483647 end
local function round(v) local lot=v>=1000 and 1000 or 100;return math.floor(v/lot)*lot end
function B.init(s)
    if not s.contractBoard then s.contractBoard={epoch=-1,wholesaleEpoch=-1,seq=0,orders={},urgent={},taken=0,expired=0} end
    return s.contractBoard
end
local traderNames={'Landhandel Eichenhof','Agrarhandel Nordtal','Getreidekontor Sonnenfeld','Landhandel Bergblick'}
local horseNames={'Pferdehof Sonnenberg','Reitstall Muehlenhof','Pferdehof Waldwiese'}
local consumerNames={'Landmarkt Lindenhof','Gastronomie Alte Muehle','Hofladen Bergblick','Regionalmarkt Wiesental'}
local livestockNames={'Viehbetrieb Gruenau','Tierhof Eichenfeld','Viehhaltung Sonnenfeld'}
local industryNames={FLOUR='Muehle',BREAD='Baeckerei',CHEESE='Molkerei',MOZZARELLA='Molkerei',BUTTER='Molkerei',MILK='Viehbetrieb',SUGAR='Zuckerfabrik',CAKE='Grossbaeckerei',CANOLA_OIL='Oelmuehle',SUNFLOWER_OIL='Oelmuehle',CEREAL='Lebensmittelbetrieb'}
local locations={'Sonnenfeld','Eichenhof','Nordtal','Wiesental'}
function C.companyName(s,out) return (industryNames[out] or ('Produktion '..out))..' '..locations[1+math.floor(hash(s,'plant:'..out)*#locations)] end
-- Stable unique new buyer, with the fill type localized only for display.
function C.foundedName(s,out) return 'Neubetrieb '..out..' '..locations[1+math.floor(hash(s,'new-plant:'..out)*#locations)] end
local function buyer(s,n,route,good)
    if route=='industry' then
        local types={}
        for _,r in ipairs(s.live and s.live.routes or {}) do if r.inputs[n] and r.inputs[n]>0 then types[r.out]=true end end
        local a=sortedKeys(types)
        if #a>0 then local out=a[1+math.floor(hash(s,'industry:'..n)*#a)];return C.companyName(s,out),out end
        route='consumer'
    end
    local a=route=='trade' and traderNames or ((n=='OAT' or n=='STRAW' or n=='DRYGRASS_WINDROW') and horseNames or (n=='SILAGE' or n=='GRASS_WINDROW') and livestockNames or consumerNames)
    return a[1+math.floor(hash(s,route..':'..n..':'..(good or ''))*#a)]
end
-- Stable station choices are made only among unique, public, accepting
-- native selling points. No virtual coordinates or new physical triggers.
function B.stations(stations,ids)
    local counts,rows={},{}
    for _,st in ipairs(stations or {}) do local n=C.stationName(st);if n then counts[n]=(counts[n] or 0)+1 end end
    for _,st in ipairs(stations or {}) do
        local name=C.stationName(st)
        if name and counts[name]==1 and not st.hideFromPricesMenu and (not E.valid(st.ownerFarmId) or st.ownerFarmId<=0 or (AccessHandler and st.ownerFarmId==AccessHandler.EVERYONE)) and type(st.addFillLevelFromTool)=='function' and type(st.getEffectiveFillTypePrice)=='function' then
            for id,yes in pairs(st.acceptedFillTypes or {}) do if yes and ids[id] then
                local ok,p=pcall(st.getEffectiveFillTypePrice,st,id)
                if ok and valid(p) and p>0 then local n=ids[id];rows[n]=rows[n] or {};rows[n][#rows[n]+1]={station=name,price=p*1000} end
            end end
        end
    end
    for _,a in pairs(rows) do table.sort(a,function(x,y)return x.station<y.station end) end
    return rows
end
local function onBoard(b,id)
    for i,o in ipairs(b.orders) do if o.offerId==id then return o,i end end
end
B.find=onBoard
local function taken(s,o)
    return o.takeMonth and (s.month>o.takeMonth or (s.month==o.takeMonth and (s.live and s.live.slot or 0)>=o.takeSlot))
end
-- Live comparison quote, never part of the stored offer or accepted contract.
local function stationQuote(map,o)
    for _,v in ipairs(map[o.good] or {}) do if v.station==o.station then return v.price end end
end
local function validOffer(s,o)
    if s.month>o.acceptUntil or s.month>o.deadline or taken(s,o) then return false end
    if C.kind(o)=='emergency' then
        local need=C.urgentNeed(s,o.good,o.farm,s.live and s.live.rows[o.good])
        if not need or need+1e-6<o.amount then return false end
    end
    return true
end
function B.prune(s)
    local b=B.init(s);local keep={};local changed=false
    for _,o in ipairs(b.orders) do
        if validOffer(s,o) then keep[#keep+1]=o
        else
            changed=true
            if taken(s,o) then b.taken=b.taken+1 else b.expired=b.expired+1 end
        end
    end
    if changed then b.orders=keep end
end
local function deduct(slots,first,last,amount)
    local left=amount
    for m=first,last do local r=slots[m];if r then local use=math.min(left,r.free);r.free=r.free-use;left=left-use;if left<=0 then break end end end
    return left
end
local function reserveOrder(slots,o,now)
    -- Wholesale lots have a separate commercial throughput budget. They do
    -- not consume local end-user demand until goods are physically delivered.
    if o.channel=='wholesale' then return end
    if o.installments then
        for m=math.max(now,o.startMonth),o.deadline do deduct(slots,m,m,o.amount/o.installments) end
    else deduct(slots,math.max(now,o.startMonth),o.deadline,o.amount) end
end
local function total(slots,first,last)
    local v,p,count=0,0,0
    for m=first,last do local r=slots[m];if r then v=v+r.free;p=p+r.price;count=count+1 end end
    return v,count>0 and p/count or 1
end
-- Fixed quote, rolled per offer (not per good, month or UI refresh).
-- All percentages reference the actual effective station price at creation.
-- A dedicated mixed hash avoids correlated rolls for adjacent offer IDs and
-- does not consume the engine's global RNG.
function B.roll(s,o)
    local key=table.concat({'price-policy-1',tostring(o.offerId),tostring(o.created),o.good,o.kind,o.station,o.channel or 'regional'},':')
    local h=E.hash(key,s.worldSeed or 91827)
    for i=1,3 do h=(h*48271)%2147483647 end
    return h/2147483647
end
function B.pricePercent(kind,r,forecast,shortage)
    r=clamp(r,0,1)
    local p
    if kind=='harvest' then
        local bias=clamp(((forecast or 1)-1)*100,-10,10)*.6
        p=clamp(-10+30*r+bias,-10,20)
    elseif kind=='procurement' then
        p=r<=.12 and 0 or 20*((r-.12)/.88)^1.25
    elseif kind=='private' then
        p=2+18*r^1.4
    elseif kind=='emergency' then
        p=10+6*clamp(shortage or 0,0,1)+4*r
    elseif kind=='recurring' then
        p=-5+20*r
    elseif kind=='framework' then
        p=-3+15*r
    else error('invalid order price kind') end
    return math.floor(p*10+.5)/10
end
local function setQuote(s,o,market,forecast,shortage)
    o.market=market
    o.price=market*(1+B.pricePercent(o.kind,B.roll(s,o),forecast,shortage)/100)
    o.loyaltyPct=C.loyalty(s,o.farm,o.buyer);o.price=o.price*(1+o.loyaltyPct/100)
    o.pricePolicy=1
end
local function shortageSeverity(threshold,covered)
    return valid(threshold) and threshold>0 and valid(covered) and clamp((threshold-covered)/threshold,0,1) or 0
end
local function addOrder(s,b,n,st,farm,k,route,first,last,amount,validUntil,size,calendarSource,installments,channel,forecast,shortage)
    if #b.orders>=MAX_ORDERS or amount<100 or not valid(amount) or not valid(st.price) or st.price<=0 then return end
    b.seq=b.seq+1
    local name,out=buyer(s,n,route,k)
    if channel=='wholesale' then name=({'Überregionaler Agrarhandel','Agrargroßhandel','Fernhandel'})[1+math.floor(hash(s,'wholesale:'..n)*3)]..' '..locations[1+math.floor(hash(s,'wholesale-location:'..n)*#locations)] end
    if route=='industry' and not out then route='consumer' end
    local o={offerId=b.seq,station=st.station,buyer=name,receiver=route,receiverOut=out,good=n,amount=amount,gap=amount,created=s.month,acceptUntil=math.min(validUntil,last),startMonth=first,deadline=last,kind=k,size=size,farm=farm,status='offer',calendarSource=calendarSource,installments=installments,channel=channel}
    if k=='framework' then o.minAmount=math.floor(amount*.60/100)*100;o.minAmount=math.max(100,o.minAmount) end
    setQuote(s,o,st.price,forecast,shortage)
    if k~='emergency' and hash(s,'competition:'..b.seq)<.28 then
        -- Competitors take a subset of offers. Earmarking already modelled
        -- ordinary purchases does not simulate a second physical delivery.
        o.takeMonth=math.min(o.acceptUntil,s.month+1)
        local minSlot=o.takeMonth==s.month and math.min(11,(s.live.slot or 0)+2) or 2
        o.takeSlot=math.min(11,minSlot+math.floor(hash(s,'take:'..b.seq)*(12-minSlot)))
        if o.takeMonth==s.month and o.takeSlot<=(s.live.slot or 0) then o.takeMonth=nil;o.takeSlot=nil end
    end
    b.orders[#b.orders+1]=o
    return o
end
local function indexRow(s,n)
    -- Eligible price-index-only commodities have small regional purchasing
    -- lots; no invented physical industry chain or central inventory.
    local d=math.max(1000,math.min(25000,E.reference(s,n) or 6000*(s.regionScale or 1)))
    return {ref=d,stock=d,plan={target=d*2,safety=d*.4},desired=d,offer=d*.6,sold=0,player=0,pending=0,consumer=d,inputWanted=0}
end
-- The local final-user demand is sometimes tiny on multifruit maps (a crop
-- absent from current field observations gets only a small model share).
-- Real bulk trade also consolidates lots for resale outside the region.
-- Model a separate, bounded commercial lot budget; never inflate the
-- existing regional consumer/recipe demand or use the player's silo as demand.
function B.wholesaleLot(s,n,context)
    local area=E.valid(s.fieldArea) and s.fieldArea>0 and s.fieldArea or 150*(s.regionScale or 1)
    local scale=clamp(math.sqrt(math.max(1,area)/150),.75,1.35)
    return round(clamp(C.cropYield(s,n,context)*1.6*scale,7000,25000))
end
local function committedLots(s,b,n,kind,first,last)
    local sizes,all={},0
    local function add(c,amount)
        if c.good~=n or C.kind(c)~=kind or C.start(c)>last or c.deadline<first or amount<=0 then return end
        local size=c.size or 'small'
        sizes[size]=(sizes[size] or 0)+amount;all=all+amount
    end
    for _,o in ipairs(b.orders) do add(o,o.amount) end
    for _,c in ipairs(C.init(s)) do
        if c.financial==1 and c.status~='historical' then
            add(c,c.status=='active' and c.amount or (c.delivered or 0))
        end
    end
    return sizes,all
end
local function forwardFactor(s,n,first,last,projection)
    local sum,count=0,0
    for m=first,last do
        local v=projection and projection[n] and projection[n][m-s.month+1]
        if v and valid(v.price) and v.price>0 then sum=sum+clamp(v.price,.75,1.25);count=count+1 end
    end
    return count>0 and sum/count or 1
end
-- One-time migration of unaccepted offers only. Preserve IDs, quantities,
-- dates, buyers and competition. Never touch signed contracts.
function B.repriceOpen(s,b,map,projection)
    for _,o in ipairs(b.orders) do
        if not o.pricePolicy then
            local market=stationQuote(map,o)
            if market then
                local factor=o.kind=='harvest' and forwardFactor(s,o.good,o.startMonth,o.deadline,projection) or 1
                setQuote(s,o,market,factor,shortageSeverity(o.crisisThreshold,o.crisisCovered))
            end
        end
    end
end
function B.publishWholesale(s,b,map,farm,projection,context,station)
    if b.wholesaleEpoch==s.month or not next(map) then return end
    for _,n in ipairs(sortedKeys(map)) do
        local seasonal=C.seasonal(s,n,context)
        -- Only genuine agricultural bulk commodities, not pallets/milk/eggs
        -- or a blanket minimum across every mod fill type.
        if seasonal or n=='SILAGE' or n=='DRYGRASS_WINDROW' then
            local lot=B.wholesaleLot(s,n,context)
            local function wave(kind,first,last,tiers,calendarSource)
                local filled,committed=committedLots(s,b,n,kind,first,last)
                local cap=0
                for _,tier in ipairs(tiers) do cap=cap+tier.amount end
                for _,tier in ipairs(tiers) do
                    local wanted=math.max(0,tier.amount-(filled[tier.size] or 0))
                    local qty=round(math.max(0,math.min(wanted,cap-committed)))
                    -- A partial regular lot can satisfy a tier. Never publish
                    -- another tiny sliver solely to hit an exact target.
                    if qty>=math.max(1000,tier.amount*.5) then
                        local st=station(n,'wholesale:'..kind..':'..tier.size)
                        local factor=kind=='harvest' and forwardFactor(s,n,first,last,projection) or 1
                        local endOffer=math.min(last,s.month+(kind=='harvest' and (tier.size=='large' and 1 or 2) or 1))
                        local o=addOrder(s,b,n,st,farm,kind,'trade',first,last,qty,endOffer,tier.size,calendarSource,nil,'wholesale',factor)
                        if o then committed=committed+qty end
                    end
                end
            end
            if seasonal then
                local first,last,_,cal=C.window(s,n,false,context)
                local tiers={{size='small',amount=lot},{size='medium',amount=lot*3},{size='large',amount=math.min(200000,lot*8)}}
                -- Growth lot decision is fixed for the harvest season, not
                -- rerolled every month or after a sale.
                if hash(s,'wholesale-growth:'..n..':'..first)<.25 then tiers[#tiers+1]={size='growth',amount=math.min(300000,lot*12)} end
                wave('harvest',first,last,tiers,cal)
            end
            -- Warehouse pickup from current stocks: two different practical
            -- lots, with a shared two-month commitment cap. A completed
            -- order counts for its remaining delivery window, too.
            wave('procurement',s.month,s.month+1,{{size='small',amount=lot},{size='medium',amount=math.min(80000,lot*4)}},'continuous')
        end
    end
    b.wholesaleEpoch=s.month
end
function B.update(s,stations,ids,farm,projection,context)
    if not s.enabled or not s.live or not farm or farm<=0 then return {} end
    local b=B.init(s);local map=B.stations(stations,ids)
    B.prune(s)
    B.repriceOpen(s,b,map,projection)
    local monthly=b.epoch~=s.month
    local function station(n,k)
        local a=map[n];return a[1+math.floor(hash(s,s.month..':'..n..':'..k)*#a)]
    end
    if monthly and next(map) then
        for _,n in ipairs(sortedKeys(map)) do
            local q=s.live.rows[n] or indexRow(s,n)
            local physical=s.live.rows[n]~=nil
            local slots=C.procurement(s,n,q,projection)
            -- Open offers reserve capacity too, not just accepted contracts.
            for _,o in ipairs(b.orders) do if o.good==n then reserveOrder(slots,o,s.month) end end
            local desired=q.desired
            local seasonal=C.seasonal(s,n,context)
            local industry=physical and (q.inputWanted or 0)>0
            local function publish(k,route,first,last,want,cap,months,size,calendarSource,installments)
                local free,_=total(slots,first,last);local qty=installments and round(math.min(want,cap,free)/installments)*installments or round(math.min(want,cap,free))
                if qty<100 then return end
                -- Do not call a few hundred litres a medium or large harvest lot.
                if k=='harvest' and qty<(({medium=3000,large=8000,growth=15000})[size] or 100) then return end
                local st=station(n,k..':'..size)
                local factor=k=='harvest' and forwardFactor(s,n,first,last,projection) or 1
                local o=addOrder(s,b,n,st,farm,k,route,first,last,qty,s.month+months-1,size,calendarSource,installments,nil,factor)
                if o then reserveOrder(slots,o,s.month) end
            end
            -- Three genuinely separate regional lots; no farm-size hard cap.
            if seasonal then
                local first,last,_,cal=C.window(s,n,false,context)
                publish('harvest','trade',first,last,desired*.035,15000,3,'small',cal)
                publish('harvest',industry and 'industry' or 'trade',first,last,desired*.14,80000,3,'medium',cal)
                publish('harvest','trade',first,last,desired*.48,350000,2,'large',cal)
                if hash(s,n..':framework:'..s.month)<.35 then publish('framework','trade',first,last,desired*.25,180000,2,'medium',cal) end
                if hash(s,n..':large:'..s.month)<.35 then publish('harvest',industry and 'industry' or 'trade',first,last,desired*.65,650000,2,'growth',cal) end
            end
            for _,out in ipairs(sortedKeys(s.business or {}))do local company=s.business[out]
                if company.effective and company.nextFactor and company.nextFactor>company.factor and company.effective>s.month and company.effective<=s.month+6 then
                    local additional=0
                    for _,r in ipairs(s.live.routes or {})do if r.out==out and r.inputs[n] then additional=additional+r.capacity*r.inputs[n]*(company.nextFactor-company.factor)/LEFarmEconomy.capacity(s,r)*.7 end end
                    local first=company.effective;local last=first+2;local free=total(slots,first,last)
                    local qty=round(math.min(additional*1.5,free,80000))
                    if qty>=100 then
                        local already=false;for _,o in ipairs(b.orders)do if o.good==n and o.receiverOut==out and o.calendarSource=='expansion' and o.startMonth==first then already=true end end
                        for _,o in ipairs(C.init(s))do if o.good==n and o.receiverOut==out and o.calendarSource=='expansion' and o.startMonth==first then already=true end end
                        if not already then
                            local o=addOrder(s,b,n,station(n,'expansion:'..out),farm,'procurement','industry',first,last,qty,s.month+1,'growth','expansion')
                            if o then o.buyer=C.companyName(s,out);o.receiver='industry';o.receiverOut=out;setQuote(s,o,o.market,1);reserveOrder(slots,o,s.month) end
                        end
                    end
                end
            end
            -- Commissioning and continuing supply orders for the new site.
            -- Allocate from the same existing procurement slots as every
            -- other buyer; no additional unbacked stock or demand is booked.
            if LEFarmEconomy then for _,out in ipairs(sortedKeys(s.business or {}))do
                local company=s.business[out]
                local born=company.foundedAt
                if born and born<=s.month+6 then
                    local first=math.max(s.month,born);local last=first+1
                    local name=C.foundedName(s,out);local initial=born>s.month
                    local already=false
                    if initial then
                        for _,o in ipairs(b.orders)do if o.good==n and o.buyer==name and o.calendarSource=='foundation' and o.startMonth==first then already=true end end
                        for _,o in ipairs(C.init(s))do if o.good==n and o.buyer==name and o.calendarSource=='foundation' and o.startMonth==first then already=true end end
                    end
                    local input=0
                    for _,r in ipairs(s.live.routes or {})do if r.out==out and r.inputs[n] then input=input+r.capacity/LEFarmEconomy.capacity(s,r)*LEFarmEconomy.foundationFactor*r.inputs[n]*.7 end end
                    local free=total(slots,first,last)
                    local qty=round(math.min(input*(initial and .50 or .30),free,25000))
                    if not already and qty>=100 then
                        local o=addOrder(s,b,n,station(n,'foundation:'..out),farm,'procurement','industry',first,last,qty,math.min(first,s.month+1),'small','foundation')
                        if o then o.buyer=name;o.receiver='industry';o.receiverOut=out;setQuote(s,o,o.market,1);reserveOrder(slots,o,s.month) end
                    end
                end
            end end
            -- Orders from normal procurement are useful outside harvest, but
            -- cannot be endlessly obtained by selling or reloading.
            publish('procurement','trade',s.month,s.month+1,desired*.10,80000,1,'medium','continuous')
            -- Independent private / business demand is carved out of existing
            -- consumer demand, even in a healthy market. The initial cadence
            -- deliberately gives every eligible good at least one chance.
            if b.epoch<0 or (s.month+math.floor(hash(s,'private:'..n)*3))%3~=2 then
                local demand=q.consumer or desired*.6
                publish('private','consumer',s.month,s.month+1,demand*.08,25000,2,'small','continuous')
            end
            if not seasonal then
                local duration=hash(s,n..':duration:'..s.month)<.5 and 6 or 12
                local route=industry and 'industry' or 'consumer'
                local demand=industry and q.inputWanted or (q.consumer or desired)
                -- Equal monthly installments: cap each installment by each
                -- monthly budget, not only the aggregate horizon.
                local per=math.min(demand*.08,25000)
                for m=s.month,s.month+duration-1 do per=math.min(per,slots[m] and slots[m].free or 0) end
                per=round(per)
                if per>=100 then publish('recurring',route,s.month,s.month+duration-1,per*duration,300000,1,'large','continuous',duration) end
            end
        end
        b.epoch=s.month
    end
    -- A new optional epoch makes this one-time supplemental wave work on
    -- already-published boards from 0.5.5.7/.8 without changing any old terms.
    B.publishWholesale(s,b,map,farm,projection,context,station)
    -- Eilaufträge: critical actual shortage only, one published lot per
    -- commodity per month and cooldown after acceptance. No inventory cap.
    for _,n in ipairs(sortedKeys(map)) do
        local q=s.live.rows[n]
        if q and b.urgent[n]~=s.month then
            local needed,premium,last,threshold,covered=C.urgentNeed(s,n,farm,q)
            if needed then
                local slots=C.procurement(s,n,q,projection)
                for _,o in ipairs(b.orders) do if o.good==n then reserveOrder(slots,o,s.month) end end
                local free=total(slots,s.month,last)
                local qty=round(math.min(needed,free))
                if qty>=100 then
                    local st=station(n,'emergency');local o=addOrder(s,b,n,st,farm,'emergency','trade',s.month,last,qty,last,'small','urgent',nil,nil,1,shortageSeverity(threshold,covered))
                    if o then o.crisisThreshold=threshold;o.crisisCovered=covered;b.urgent[n]=s.month end
                end
            end
        end
    end
    return b.orders,map
end
-- Non-binding assessment; never used as an acceptance gate.
function B.assess(s,o,context,stock)
    local a={};for k,v in pairs(o) do a[k]=v end
    local now=s.month;local reserve=0
    for _,c in ipairs(C.init(s)) do if c.financial==1 and c.status=='active' and c.good==o.good and c.farm==o.farm then reserve=reserve+math.max(0,c.amount-c.delivered) end end
    a.stockKnown=stock and stock[o.good]~=nil or false
    a.stockAmount=a.stockKnown and stock[o.good] or nil
    a.stockFree=a.stockKnown and math.max(0,a.stockAmount-reserve) or nil
    local need=math.max(0,o.amount-(a.stockFree or 0))
    if o.kind=='harvest' and C.seasonal(s,o.good,context) then
        local y=C.cropYield(s,o.good,context)*.8
        a.planBaseHa=need/y;a.planYieldHint=y*(o.good=='STRAW' and 1.2 or 1.75);a.planIntensiveHa=need/a.planYieldHint;a.planStartHint=C.planStart(s,o.good,o.startMonth,context)
        a.ownedArea=context and context.ownedArea
        if valid(a.ownedArea) then
            local from=C.planStart(s,o.good,o.startMonth,context)
            local occupied=C.reservedArea(s,o.good,o.farm,from,o.deadline)
            -- Older contracts without area metadata are still visible as
            -- commitments; no permanent reservation blocks an acceptance.
            a.freeArea=math.max(0,a.ownedArea-occupied-C.legacyReserved(s,o.good,o.farm,o.startMonth,o.deadline)/(y*1.75))
        end
    end
    if a.stockKnown and a.stockFree>=o.amount then a.feasibility='stock'
    elseif a.planIntensiveHa and valid(a.freeArea) then a.feasibility=a.planIntensiveHa<=a.freeArea and 'farm' or 'growth'
    elseif not C.seasonal(s,o.good,context) and s.goods and s.goods[o.good] and math.max(s.goods[o.good].lastSold or 0,s.goods[o.good].sold or 0)>0 and math.max(s.goods[o.good].lastSold or 0,s.goods[o.good].sold or 0)*math.max(1,o.deadline-math.max(s.month,o.startMonth)+1)>=need then a.feasibility='farm'
    elseif o.size=='growth' or o.amount>=100000 then a.feasibility='growth'
    else a.feasibility='unknown' end
    return a
end
function B.offers(s,stations,ids,farm,projection,_,context,stock)
    local rows,map=B.update(s,stations,ids,farm,projection,context)
    local out={}
    for _,o in ipairs(rows) do
        local current=o.farm==farm and map and stationQuote(map,o)
        if current then
            local view=B.assess(s,o,context,stock)
            view.currentMarket=current
            out[#out+1]=view
        end
    end
    return out
end
function B.accept(s,offer)
    local b=B.init(s);local saved,i=onBoard(b,offer.offerId)
    if not saved or saved.farm~=offer.farm or not validOffer(s,saved) then return nil end
    -- Use the immutable board row, not UI-supplied quantities/price.
    local c=C.acceptLegacy(s,saved,true)
    if c then
        if c.kind=='harvest' and valid(offer.planIntensiveHa) and offer.planIntensiveHa>0 and valid(offer.planYieldHint) and offer.planYieldHint>0 and valid(offer.planStartHint) and offer.planStartHint<=c.startMonth then
            c.yieldTier='intensive';c.planHa=offer.planIntensiveHa;c.planStart=offer.planStartHint;c.planYield=offer.planYieldHint
        end
        table.remove(b.orders,i)
    end
    return c
end
-- Split installments into cumulative due quantities. Missed monthly amounts
-- can be caught up later; pre-delivery of future installments is excluded.
function C.due(c,month)
    if c.installments and c.installments>0 then
        local periods=clamp(month-C.start(c)+1,0,c.installments)
        return math.max(0,c.amount*periods/c.installments-c.delivered)
    end
    return math.max(0,c.amount-c.delivered)
end

function C.requiredDue(c,month)
    if c.minAmount then return math.max(0,c.minAmount-c.delivered) end
    return C.due(c,month)
end

function C.accept(s,offer)
    if offer and offer.offerId then return B.accept(s,offer) end
    return C.acceptLegacy(s,offer,false)
end
local metaStrings={'buyer','receiver','receiverOut','calendarSource','channel'}
local metaInts={'offerId','acceptUntil','acceptedMonth','installments','takeMonth','takeSlot','pricePolicy','paidInstallments','reminderMonth'}
local metaFloats={'crisisThreshold','crisisCovered','loyaltyPct','minAmount','ratePaid'}
function B.writeMeta(x,k,o)
    for _,n in ipairs(metaStrings) do if o[n]~=nil then setXMLString(x,k..'#'..n,o[n]) end end
    for _,n in ipairs(metaInts) do if o[n]~=nil then setXMLInt(x,k..'#'..n,o[n]) end end
    for _,n in ipairs(metaFloats) do if o[n]~=nil then setXMLFloat(x,k..'#'..n,o[n]) end end
end
function B.readMeta(x,k,o)
    for _,n in ipairs(metaStrings) do o[n]=getXMLString(x,k..'#'..n) end
    for _,n in ipairs(metaInts) do local v=getXMLInt(x,k..'#'..n);if v~=nil then assert(valid(v) and v%1==0);o[n]=v end end
    for _,n in ipairs(metaFloats) do local v=getXMLFloat(x,k..'#'..n);if v~=nil then assert(valid(v));o[n]=v end end
    if o.minAmount then assert(o.kind=='framework' and o.minAmount>0 and o.minAmount<=o.amount) end
    if o.loyaltyPct then assert(o.loyaltyPct>=0 and o.loyaltyPct<=8) end
    if o.ratePaid then assert(o.installments and o.ratePaid>=0 and o.ratePaid<=o.amount*o.price/1000+.01 and (o.paidInstallments or 0)<o.installments) end
    if o.pricePolicy then assert(o.pricePolicy==1,'unknown order price policy') end
    if o.channel then assert(o.channel=='wholesale' and o.receiver=='trade' and (o.kind=='harvest' or o.kind=='procurement'),'invalid wholesale lot') end
    if o.offerId then
        assert(o.offerId>0 and o.buyer and ({trade=true,consumer=true,industry=true})[o.receiver] and o.acceptUntil and o.acceptUntil>=o.created and o.acceptUntil<=o.deadline,'invalid virtual order metadata')
        if o.installments then assert(o.installments>=1 and o.installments<=12 and o.installments==o.deadline-o.startMonth+1,'invalid installments') end
        if o.takeMonth then assert(o.takeSlot and o.takeSlot>=0 and o.takeSlot<=11 and o.takeMonth<=o.acceptUntil,'invalid competitor offer') end
    end
end
local originalWrite,originalRead=C.write,C.read
function C.write(x,s)
    originalWrite(x,s)
    local b=B.init(s);local k='livingEconomy.orderBoard'
    setXMLInt(x,k..'#epoch',b.epoch);setXMLInt(x,k..'#wholesaleEpoch',b.wholesaleEpoch or -1);setXMLInt(x,k..'#seq',b.seq);setXMLInt(x,k..'#taken',b.taken);setXMLInt(x,k..'#expired',b.expired)
    if s.contractPriority then setXMLInt(x,k..'#priority',s.contractPriority) end
    for i,o in ipairs(b.orders) do
        local p=k..'.order('..(i-1)..')'
        for _,n in ipairs({'station','good','kind','size'}) do setXMLString(x,p..'#'..n,o[n]) end
        for _,n in ipairs({'created','startMonth','deadline','farm'}) do setXMLInt(x,p..'#'..n,o[n]) end
        for _,n in ipairs({'amount','price','market','gap'}) do setXMLFloat(x,p..'#'..n,o[n]) end
        B.writeMeta(x,p,o)
    end
    for i,n in ipairs(sortedKeys(b.urgent)) do local p=k..'.urgent('..(i-1)..')';setXMLString(x,p..'#good',n);setXMLInt(x,p..'#month',b.urgent[n]) end
end
function C.read(x,s)
    originalRead(x,s)
    local b=B.init(s);local k='livingEconomy.orderBoard'
    if not hasXMLProperty(x,k..'#epoch') then return end
    b.epoch=getXMLInt(x,k..'#epoch');b.wholesaleEpoch=getXMLInt(x,k..'#wholesaleEpoch') or -1;b.seq=getXMLInt(x,k..'#seq');b.taken=getXMLInt(x,k..'#taken') or 0;b.expired=getXMLInt(x,k..'#expired') or 0;s.contractPriority=getXMLInt(x,k..'#priority')
    assert(E.valid(b.epoch) and b.epoch>=-1 and b.epoch<=s.month and E.valid(b.wholesaleEpoch) and b.wholesaleEpoch%1==0 and b.wholesaleEpoch>=-1 and b.wholesaleEpoch<=s.month and valid(b.seq) and valid(b.taken) and valid(b.expired),'invalid board header')
    local seen={}
    for i=0,MAX_ORDERS-1 do local p=k..'.order('..i..')';if not hasXMLProperty(x,p..'#offerId') then break end
        local o={status='offer'}
        for _,n in ipairs({'station','good','kind','size'}) do o[n]=getXMLString(x,p..'#'..n);assert(type(o[n])=='string' and o[n]~='') end
        for _,n in ipairs({'created','startMonth','deadline','farm'}) do o[n]=getXMLInt(x,p..'#'..n);assert(valid(o[n]) and o[n]%1==0) end
        for _,n in ipairs({'amount','price','market','gap'}) do o[n]=getXMLFloat(x,p..'#'..n);assert(valid(o[n]) and o[n]>0) end
        B.readMeta(x,p,o)
        assert(o.offerId<=b.seq and not seen[o.offerId] and o.created<=s.month and o.created<=o.startMonth and o.startMonth<=o.deadline and ({harvest=true,procurement=true,private=true,emergency=true,recurring=true,framework=true})[o.kind])
        seen[o.offerId]=true;b.orders[#b.orders+1]=o
    end
    for i=0,4095 do local p=k..'.urgent('..i..')';if not hasXMLProperty(x,p..'#good') then break end;local n=getXMLString(x,p..'#good');local m=getXMLInt(x,p..'#month');assert(type(n)=='string' and valid(m) and m<=s.month);b.urgent[n]=m end
end
return C
