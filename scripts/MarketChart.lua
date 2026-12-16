-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2026 Living Economy contributors
-- Historical observations only. Missing months remain gaps, never forecasts.
LEMarketChart = {}
local C = LEMarketChart
local E = LEMarketEngine
function C.layout(history, now, forecast, currentPrice, months)
    local first=math.max(0,now-(months or 12)+1); local values={}; local lo,hi
    for _,h in ipairs(history) do
        if h.month>=first and h.month<=now and E.valid(h.price) and h.price>0 then
            values[#values+1]={month=h.month,price=h.price}
            lo=not lo and h.price or math.min(lo,h.price)
            hi=not hi and h.price or math.max(hi,h.price)
        end
    end
    if not lo then return nil end
    local last=now
    if forecast and #forecast>0 and E.valid(currentPrice) and currentPrice>0 then
        last=forecast[#forecast].month; lo=math.min(lo,currentPrice); hi=math.max(hi,currentPrice)
        for _,q in ipairs(forecast) do lo=math.min(lo,q.low); hi=math.max(hi,q.high) end
    else forecast=nil end
    local padding=math.max((hi-lo)*0.12,hi*0.04,1)
    lo=math.max(0,lo-padding); hi=hi+padding
    local points={}
    for _,h in ipairs(values) do points[#points+1]={month=h.month,price=h.price,x=(h.month-first)/math.max(1,last-first),y=(h.price-lo)/(hi-lo)} end
    local change
    local a,b=points[#points-1],points[#points]
    if a and b and b.month==a.month+1 then change=(b.price/a.price-1)*100 end
    return {points=points,first=first,last=last,low=lo,high=hi,change=change,forecast=forecast,currentPrice=currentPrice}
end

-- Presentation only: measured station sales are not farm-specific and do not
-- include virtual flows. Never modify state or evaluate a second price factor.
local function grouped(value, digits, german)
    local raw=string.format('%.'..digits..'f',value)
    local whole,frac=raw:match('^(%d+)%.(%d+)$')
    if not whole then whole=raw end
    local sep=german and '.' or ','
    whole=whole:reverse():gsub('(%d%d%d)','%1'..sep):reverse()
    if whole:sub(1,1)==sep then whole=whole:sub(2) end
    return whole..(frac and ((german and ',' or '.')..frac) or '')
end
function C.salesLines(state,name,german)
    local g=state.goods[name]
    if not g then return nil end
    local function qty(v) return grouped(v,0,german)..' l' end
    local function money(v) return grouped(v,2,german)..' EUR' end
    local function points(v) return '+'..grouped(v*100,2,german)..' Pp.' end
    local current=(german and 'Erfasste Stationsverkäufe: ' or 'Observed station sales: ')..qty(g.sold)..' | '..money(g.paid)
    local previous=(german and 'Vormonat: ' or 'Previous month: ')..qty(g.lastSold)..' | '..money(g.lastPaid)
    local ref=E.reference(state,name,'sales')
    local effect
    if not state.balanceEnabled or not state.salesImpactEnabled then
        effect=german and 'Regionalwirkung: aus' or 'Regional impact: off'
    elseif LEWorldMarket and LEWorldMarket.ledgerApplies(state,name) then
        effect=(german and 'Nächste Handelsbilanz: ' or 'Next trade settlement: ')..qty(g.pendingSales)
    elseif not ref then
        effect=german and 'Regionalwirkung: nicht verfügbar' or 'Regional impact: unavailable'
    else
        local pending=math.min(0.20,g.pendingSales/ref*0.20)
        effect=(german and 'Nächster Lagerimpuls: bis ' or 'Next stock impulse: up to ')..points(pending)
    end
    if g.ledgerMonth==state.month-1 and g.ledgerActive==1 then
        previous=previous..(german and ' | Regional gebucht: ' or ' | Regional inflow: ')..qty(g.tradePlayer)
    else previous=previous..(german and ' | Lagerimpuls ' or ' | Stock impulse ')..points(g.lastSalesStock) end
    return current,previous,effect
end

-- Previous completed month only; historical records are retained on opt-out.
function C.virtualLine(state,name,german)
    local g=state.goods[name]
    if not g or not E.virtualReference[name] then return nil end
    if not state.virtualEnabled or not state.balanceEnabled then
        return german and 'Virtueller Handel: aus' or 'Virtual trade: off'
    end
    if g.virtualMonth~=state.month-1 or g.virtualMonth<0 then
        return german and 'Virtueller Handel: erste Monatsabrechnung ausstehend' or 'Virtual trade: first monthly settlement pending'
    end
    return string.format(german and 'KI Vormonat: Verkauf %s l | Kauf %s l | Lager %+.2f Pp.' or 'AI last month: sold %s l | bought %s l | stock %+.2f pp.',grouped(g.virtualSold,0,german),grouped(g.virtualBought,0,german),g.virtualStockDelta*100)
end
