-- SPDX-License-Identifier: GPL-3.0-only
-- Persistent planning and virtual company economy. No native buildings are changed.
LEFarmEconomy={}
local F,E,W,C=LEFarmEconomy,LEMarketEngine,LEWorldMarket,LEMarketContracts
local function clamp(v,a,b)return math.max(a,math.min(b,v))end
local function keys(t)local a={};for k in pairs(t or {})do a[#a+1]=k end;table.sort(a);return a end
local function copy(t)local a={};for k,v in pairs(t or {}) do a[k]=v end;return a end
function F.enable(s) s.businessStart=s.businessStart or s.month+((s.liveRestore or s.live) and 1 or 0);s.business=s.business or {};s.farmPlanning=s.farmPlanning or {} end
function F.active(s)return s.businessStart~=nil and s.month>=s.businessStart end
function F.baseCapacity(s,out)local b=s.business and s.business[out];return F.active(s) and b and ((b.effective and s.month>=b.effective and b.nextFactor) or b.factor) or 1 end
-- One additional independent virtual site per supported output; no synthetic
-- recipes or buildings. The new site shares the established regional input
-- routes and must compete for actual stock, not get a guaranteed supply.
F.foundationFactor=.20
function F.foundedCapacity(s,out)
    local b=s.business and s.business[out]
    return F.active(s) and b and b.foundedAt and s.month>=b.foundedAt and F.foundationFactor or 0
end
function F.capacity(s,r)return F.baseCapacity(s,r.out)+F.foundedCapacity(s,r.out) end
-- Imports are a limited, price-sensitive emergency buffer, never a free
-- unlimited supply. Exports are real removals from surplus trade inventory.
function F.trade(s,q,need)
    if not F.active(s) then return 0 end
    local shortage=math.max(0,need-q.stock)
    local reserve=math.max(0,q.plan.safety-q.stock)*.035/12
    return math.min(q.slotDemand*.28,shortage+reserve)
end
function F.export(s,q)
    if not F.active(s)then return 0 end
    return math.min(q.slotDemand*.10, math.max(0,q.stock-math.max(q.plan.safety,q.plan.target*1.35)))
end
-- Accounts use normalized virtual margin units, not real cash: compare the
-- market-adjusted value sold to raw material costs and operating overhead.
-- Expansion is slow, bounded, and conditional on sustained demand & supply.
function F.closeMonth(s,l)
    if not F.active(s) then return end
    local business=copy(s.business);local groups={}
    for _,r in ipairs(l.routes) do
        local v=groups[r.out] or {capacity=0,made=0,cost=0,wanted=0,used=0,supplySafe=true};groups[r.out]=v
        v.capacity=v.capacity+r.capacity;v.made=v.made+r.made
        local burden,weight=0,0
        for n,k in pairs(r.inputs)do local g=s.goods[n];local w=(r.unitCosts and r.unitCosts[n]) or k;weight=weight+w;burden=burden+w*clamp(g.factor*E.pressure(g),.55,1.65)end
        for n in pairs(r.inputs)do local raw=l.rows[n];if not raw or (raw.unmet>math.max(1,raw.desired*.15) and raw.stock<raw.plan.safety*.25) then v.supplySafe=false end end
        v.cost=v.cost+r.made*(weight>0 and burden/weight or 1)*.62
        v.wanted=v.wanted+r.planned;v.used=v.used+r.made
    end
    for _,out in ipairs(keys(groups)) do
        local g=groups[out]
        local b=copy(business[out]);b.factor=b.factor or 1;b.capital=b.capital or 0;b.streak=b.streak or 0;b.cooldown=b.cooldown or 0
        if b.effective and s.month>=b.effective then b.factor=b.nextFactor;b.effective=nil;b.nextFactor=nil end
        local q=l.rows[out];local utilisation=g.capacity>0 and g.made/g.capacity or 0
        local sold=math.min(g.made,q.sold);local reference=math.max(1,g.capacity)
        local margin=(sold*clamp(s.goods[out].factor*E.pressure(s.goods[out]),.55,1.65)-g.cost-g.capacity*.10)/reference
        b.margin=margin;b.utilisation=utilisation;b.averageUtilisation=(b.averageUtilisation or utilisation)*.85+utilisation*.15;b.averageMargin=(b.averageMargin or margin)*.85+margin*.15;b.capital=clamp(b.capital+margin,-1,3)
        local healthy=g.wanted<=1 or g.used/g.wanted>=.88
        local shortage=q.unmet>q.desired*.03 or q.stock<q.plan.safety
        if b.averageMargin>.035 and healthy and shortage and utilisation>.58 and b.averageUtilisation>.58 then b.streak=math.max(0,b.streak)+1
        elseif (b.averageMargin<-.045 and not shortage) or (b.averageUtilisation<.45 and b.averageMargin<.03) then b.streak=math.min(0,b.streak)-1
        else b.streak=0 end
        if not b.effective and s.month>=b.cooldown then
            local dest
            if b.streak>=6 and b.capital>=.35 then dest=math.min(1.45,b.factor+.15)
            elseif b.streak<=-9 then dest=math.max(.75,b.factor-.10) end
            if dest and math.abs(dest-b.factor)>.001 then
                b.nextFactor=dest;b.effective=s.month+7;b.cooldown=b.effective+12;b.streak=0
                if dest>b.factor then b.capital=b.capital-.35 end
            end
        end
        -- A new entrant has a distinct identity and a real commissioning
        -- date. Require twelve consecutive viable, undersupplied months;
        -- one founding per output and at most one announcement per region
        -- per six months, so growth cannot compound without bound.
        if not b.foundedAt then
            local viable=g.supplySafe and healthy and shortage and utilisation>.58 and b.averageUtilisation>.58 and b.averageMargin>.035
            b.foundationStreak=viable and math.min(12,(b.foundationStreak or 0)+1) or 0
            if b.foundationStreak>=12 and (s.foundationCooldown or 0)<=s.month then
                b.foundedAt=s.month+7;b.foundationStreak=0;s.foundationCooldown=s.month+6
            end
        end
        business[out]=b
    end
    s.business=business
    local trends=copy(s.cropSignals)
    for n,g in pairs(s.goods)do if W.cropFor(s,n) then local price=clamp(g.factor*E.pressure(g),.55,1.65);trends[n]=(trends[n] or price)*.85+price*.15 end end
    s.cropSignals=trends
end
function F.profile(s,farm,n)
    s.farmPlanning=s.farmPlanning or {};local key=tostring(farm)..':'..n
    local p=s.farmPlanning[key];if not p then p={farm=farm,good=n,hectares=0,target=0,above=0,newsMonth=-1};s.farmPlanning[key]=p end;return p
end
-- Only currently owned fields with a unique, stable identifier may be assigned.
-- Assignments are planning metadata; the native field or fruit is never changed.
function F.fields(survey,farm)
    local candidates=survey.farmFields and survey.farmFields[farm] or {};local count={}
    for _,r in ipairs(candidates)do local id=tostring(r.id or '');count[id]=(count[id] or 0)+1 end
    local out={}
    for _,r in ipairs(candidates)do
        local id=tostring(r.id or '')
        if r.assignable~=false and id~='' and id~='?' and count[id]==1 and E.valid(r.ha) and r.ha>0 then out[#out+1]=r end
    end
    table.sort(out,function(a,b)local x,y=tonumber(a.id),tonumber(b.id);if x and y and x~=y then return x<y end;return tostring(a.id)<tostring(b.id)end)
    return out
end
local function assignmentKey(farm,id)return tostring(farm)..':'..tostring(id)end
function F.assignment(s,farm,id)
    local a=(s.farmFieldPlan or {})[assignmentKey(farm,id)];return a and a.good or nil
end
local function cropYield(s,survey,n)
    -- Straw, hay and silage are derived outputs rather than sowable crops.
    if n=='STRAW' or n=='SILAGE' or n=='DRYGRASS_WINDROW' then return nil end
    local crop=W.multiCrop(s,n) or W.crops[n]
    return (survey.yields or {})[n] or (crop and crop.yield)
end
function F.assignField(s,farm,survey,id,good)
    id=tostring(id)
    local owned=false;for _,r in ipairs(F.fields(survey,farm))do if tostring(r.id)==id then owned=true;break end end
    if not owned then return false end
    if good then
        local y=cropYield(s,survey,good)
        if not s.goods[good] or (s.activeNames and not s.activeNames[good]) or not E.valid(y) or y<=0 then return false end
    end
    s.farmFieldPlan=s.farmFieldPlan or {};local key=assignmentKey(farm,id)
    if not good or F.assignment(s,farm,id)==good then s.farmFieldPlan[key]=nil
    else
        s.farmFieldPlan[key]={farm=farm,id=id,good=good}
        -- Replace legacy manually entered acreage on first actual assignment,
        -- otherwise the same land could silently be counted twice.
        F.profile(s,farm,good).hectares=0
    end
    return true
end
function F.assignedAreas(s,farm,survey)
    local area,counts,ids={},{},{}
    for _,r in ipairs(F.fields(survey,farm))do local n=F.assignment(s,farm,r.id)
        if n and s.goods[n] and (not s.activeNames or s.activeNames[n]) then area[n]=(area[n] or 0)+r.ha;counts[n]=(counts[n] or 0)+1;ids[n]=ids[n] or {};ids[n][#ids[n]+1]=tostring(r.id) end
    end
    return area,counts,ids
end
function F.cost(n,y)
    -- Indicative direct costs per hectare (seed, lime, fertilizer, fuel).
    local crop=W.crops[n]
    if n=='POTATO' or n=='SUGARBEET' or n=='CARROT' or n=='PARSNIP' or n=='BEETROOT' then return 1600 end
    if y and y>30000 then return 1300 end
    if n=='GRASS_WINDROW' or n=='DRYGRASS_WINDROW' then return 400 end
    return 650
end
function F.economics(n,y,price)
    if not E.valid(y) or y<=0 or not E.valid(price) or price<=0 then return end
    local cost=F.cost(n,y);return y*price/1000,cost,y*price/1000-cost
end
function F.plan(s,farm,survey,stock)
    local rows={};local assigned,counts,ids=F.assignedAreas(s,farm,survey);local grown={};for _,r in ipairs(survey.farmFields and survey.farmFields[farm] or {})do if r.good then grown[r.good]=true end end;local potentials=survey.farms and survey.farms[farm] or {};local committed={}
    for _,c in ipairs(C.init(s))do if c.farm==farm and (c.status=='active' or c.status=='completed')then
        local a=committed[c.good] or {min=0,max=0,value=0};local left=math.max(0,c.amount-c.delivered)
        a.max=a.max+left;a.min=a.min+math.max(0,(c.minAmount or c.amount)-c.delivered);a.value=a.value+math.max(0,c.amount*c.price/1000-(c.ratePaid or 0));committed[c.good]=a
    end end
    for _,n in ipairs(keys(s.goods))do if not s.activeNames or s.activeNames[n] then
        local a=committed[n] or {min=0,max=0,value=0};local p=(s.farmPlanning or {})[tostring(farm)..':'..n]
        local y=cropYield(s,survey,n)
        local known=stock and stock[n]~=nil;local amount=known and stock[n] or nil
        rows[#rows+1]={good=n,stock=amount,free=known and math.max(0,amount-a.max) or nil,committed=a.max,minimum=a.min,value=a.value,potential=potentials[n] or 0,yield=y,hectares=assigned[n] or (p and p.hectares or 0),assignedCount=counts[n] or 0,assignedIds=ids[n],manualArea=(not assigned[n] and p and p.hectares) or 0,grown=grown[n]==true,target=p and p.target or 0,watch=s.goods[n].watch==1}
    end end
    return rows
end
function F.alerts(s,farm,quote,notify,news)
    for _,a in ipairs(news or {}) do if a.month==s.month and (a.kind=='event' or a.kind=='rumor') and s.goods[a.name] and s.goods[a.name].watch==1 then
        local p=F.profile(s,farm,a.name);if (p.newsMonth or -1)<a.month then p.newsMonth=a.month;notify('news',a.name,a)end
    end end
    for _,p in pairs(s.farmPlanning or {})do if p.farm==farm and p.target>0 then
        local v=quote(p.good);if E.valid(v) and v>=p.target and p.above~=1 then p.above=1;notify('price',p.good,v)
        elseif E.valid(v) and v<p.target*.95 then p.above=0 end
    end end
    for _,c in ipairs(C.init(s))do if c.farm==farm and c.status=='active' and s.month>=C.start(c) and s.month<=c.deadline and C.requiredDue(c,s.month)>0 and c.reminderMonth~=s.month then
        c.reminderMonth=s.month;notify('delivery',c.good,C.requiredDue(c,s.month))
    end end
end
function F.write(x,s)
    if not s.businessStart then return end
    local k='livingEconomy.business';setXMLInt(x,k..'#start',s.businessStart);if s.foundationCooldown then setXMLInt(x,k..'#foundationCooldown',s.foundationCooldown)end
    for i,n in ipairs(keys(s.business))do local p=k..'.company('..(i-1)..')';setXMLString(x,p..'#good',n);for _,f in ipairs({'factor','capital','margin','utilisation','averageMargin','averageUtilisation','streak','cooldown','effective','nextFactor','foundedAt','foundationStreak'})do local v=s.business[n][f];if v~=nil then setXMLString(x,p..'#'..f,string.format('%.17g',v))end end end
    for i,n in ipairs(keys(s.cropSignals))do local p=k..'.signal('..(i-1)..')';setXMLString(x,p..'#good',n);setXMLString(x,p..'#value',string.format('%.17g',s.cropSignals[n]))end
    for i,n in ipairs(keys(s.farmFieldPlan))do local p=k..'.fieldPlan('..(i-1)..')';local v=s.farmFieldPlan[n];setXMLInt(x,p..'#farm',v.farm);setXMLString(x,p..'#id',v.id);setXMLString(x,p..'#good',v.good)end
    for i,n in ipairs(keys(s.farmPlanning))do local p=k..'.plan('..(i-1)..')';local v=s.farmPlanning[n];setXMLInt(x,p..'#farm',v.farm);setXMLString(x,p..'#good',v.good);for _,f in ipairs({'hectares','target','above','newsMonth'})do setXMLFloat(x,p..'#'..f,v[f] or 0)end end
end
function F.read(x,s)
    local k='livingEconomy.business';if not hasXMLProperty(x,k..'#start')then return end
    s.businessStart=getXMLInt(x,k..'#start');assert(E.valid(s.businessStart) and s.businessStart>=0 and s.businessStart<=s.month+1);s.business={};s.farmPlanning={};s.cropSignals={};s.farmFieldPlan={};s.foundationCooldown=hasXMLProperty(x,k..'#foundationCooldown') and getXMLInt(x,k..'#foundationCooldown') or nil;assert(not s.foundationCooldown or (E.valid(s.foundationCooldown) and s.foundationCooldown>=0 and s.foundationCooldown<=s.month+6))
    for i=0,4095 do local p=k..'.company('..i..')';if not hasXMLProperty(x,p..'#good')then break end;local n=getXMLString(x,p..'#good');local b={}
        for _,f in ipairs({'factor','capital','margin','utilisation','averageMargin','averageUtilisation','streak','cooldown','effective','nextFactor','foundedAt','foundationStreak'})do local v=getXMLString(x,p..'#'..f);if v then b[f]=tonumber(v);assert(E.valid(b[f]))end end
        assert(b.factor and b.factor>=.75 and b.factor<=1.45 and (not b.effective or b.nextFactor and b.nextFactor>=.75 and b.nextFactor<=1.45));assert(not b.foundedAt or (b.foundedAt>=0 and b.foundedAt<=s.month+7 and b.foundedAt%1==0));assert(not b.foundationStreak or (b.foundationStreak>=0 and b.foundationStreak<=12 and b.foundationStreak%1==0));s.business[n]=b
    end
    for i=0,4095 do local p=k..'.signal('..i..')';if not hasXMLProperty(x,p..'#good')then break end;local n=getXMLString(x,p..'#good');local v=tonumber(getXMLString(x,p..'#value'));assert(E.valid(v) and v>=.55 and v<=1.65);s.cropSignals[n]=v end
    for i=0,4095 do local p=k..'.fieldPlan('..i..')';if not hasXMLProperty(x,p..'#id')then break end;local id=getXMLString(x,p..'#id');local good=getXMLString(x,p..'#good');local farm=getXMLInt(x,p..'#farm');assert(E.valid(farm) and farm>0 and type(id)=='string' and id~='' and type(good)=='string' and good~='');local key=assignmentKey(farm,id);assert(not s.farmFieldPlan[key]);s.farmFieldPlan[key]={farm=farm,id=id,good=good}end
    for i=0,4095 do local p=k..'.plan('..i..')';if not hasXMLProperty(x,p..'#good')then break end;local n=getXMLString(x,p..'#good');local farm=getXMLInt(x,p..'#farm');assert(E.valid(farm) and farm>0);local v=F.profile(s,farm,n);for _,f in ipairs({'hectares','target','above','newsMonth'})do v[f]=getXMLFloat(x,p..'#'..f) or (f=='newsMonth' and -1 or 0);assert(E.valid(v[f]) and v[f]>=(f=='newsMonth' and -1 or 0))end end
end
return F
