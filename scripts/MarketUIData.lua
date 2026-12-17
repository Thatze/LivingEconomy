-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2026 Living Economy contributors
local Locale=LEMarketLocale or {t=function(value) return value end,isGerman=function() return not g_languageShort or g_languageShort=="de" end,buyer=function(value) return value end}
local T=Locale.t
-- Presentation model: separate from the simulation and its forecast RNG/signature.
LEMarketUIData={}
local D,E,W=LEMarketUIData,LEMarketEngine,LEWorldMarket
D.crops={'WHEAT','BARLEY','OAT','MAIZE','CANOLA'}
D.months={T('Mär'),'Apr',T('Mai'),'Jun','Jul','Aug','Sep',T('Okt'),'Nov',T('Dez'),'Jan','Feb'}
function D.date(m) m=math.floor(m); return D.months[m%12+1]..T(' · Jahr ')..(math.floor((m+2)/12)+1) end
function D.num(n,d,forceGerman) if not E.valid(n) then return '–' end; local a=string.format('%.'..(d or 0)..'f',n); local w,f=a:match('^(.-)%.(%d+)$'); w=w or a; local sign=w:sub(1,1)=='-' and '-' or ''; local german=forceGerman==true or Locale.isGerman(); local sep=german and '.' or ','; w=w:gsub('^-',''):reverse():gsub('(%d%d%d)','%1'..sep):reverse():gsub('^[.,]',''); return sign..w..(f and (german and ',' or '.')..f or '') end
local fallbackTitles={WHEAT=T('Weizen'),BARLEY=T('Gerste'),OAT=T('Hafer'),MAIZE=T('Mais'),CANOLA=T('Raps'),MILK=T('Milch'),FLOUR=T('Mehl'),BREAD=T('Brot'),CHEESE=T('Käse'),SILAGE='Silage',DRYGRASS_WINDROW=T('Heu'),EGG=T('Eier'),EGGS=T('Eier'),BUFFALOMILK=T('Büffelmilch'),GOATMILK=T('Ziegenmilch'),CAKE=T('Kuchen'),CANOLA_OIL=T('Rapsöl'),BUTTER='Butter',BOTTLEDMILK=T('Milch (abgefüllt)'),MILK_BOTTLED=T('Milch (abgefüllt)'),MOZZARELLA='Mozzarella',WINTERWHEAT=T('Winterweizen'),WINTERBARLEY=T('Wintergerste'),RYE=T('Roggen'),SPELT=T('Dinkel'),TRITICALE='Triticale',SORGHUM=T('Hirse'),SUNFLOWER=T('Sonnenblumen'),SOYBEAN=T('Sojabohnen'),RICE=T('Reis'),RICELONGGRAIN=T('Langkornreis'),RICE_LONG_GRAIN=T('Langkornreis'),SUGARBEET=T('Zuckerrüben'),POTATO=T('Kartoffeln'),SUGARCANE=T('Zuckerrohr'),GRAPE=T('Trauben'),OLIVE=T('Oliven'),COTTON=T('Baumwolle'),STRAW=T('Stroh'),GRASS_WINDROW=T('Gras'),GRASS=T('Gras'),ALFALFA_WINDROW=T('Luzerne'),ALFALFA=T('Luzerne'),CLOVER_WINDROW=T('Klee'),CLOVER=T('Klee'),CARROT=T('Karotten'),PARSNIP=T('Pastinaken'),BEETROOT=T('Rote Bete'),PEA=T('Erbsen'),GREENBEAN=T('Grüne Bohnen'),ONION=T('Zwiebeln'),SPINACH=T('Spinat'),WOOL=T('Wolle'),ALPACAWOOL=T('Alpakawolle'),ALPACAFLEECE=T('Alpakavlies'),HONEY=T('Honig'),STRAWBERRY=T('Erdbeeren'),TOMATO=T('Tomaten'),LETTUCE=T('Salat'),NAPACABBAGE=T('Chinakohl'),SPRING_ONION=T('Frühlingszwiebeln'),CHILLI=T('Chili'),GARLIC=T('Knoblauch'),SUGAR=T('Zucker'),SUNFLOWER_OIL=T('Sonnenblumenöl'),OLIVE_OIL=T('Olivenöl'),CEREAL=T('Müsli'),CHAFF=T('Häckselgut'),FORAGE=T('Mischration'),MANURE=T('Mist'),LIQUIDMANURE=T('Gülle'),DIGESTATE=T('Gärreste'),COFFEE=T('Kaffee'),BANANA=T('Bananen'),BEAN=T('Bohnen')}
local titleManager,titleMap
function D.title(name)
    if titleManager~=g_fillTypeManager or not titleMap then titleManager=g_fillTypeManager; titleMap={}; for _,v in pairs(g_fillTypeManager and g_fillTypeManager.fillTypes or {}) do if v.name and type(v.title)=='string' then titleMap[v.name]=v.title end end end
    if titleMap[name] and titleMap[name]~=name and titleMap[name]~="" then return titleMap[name] end
    return fallbackTitles[name] or name
end
function D.names(s) local a={}; for n in pairs(s.goods) do if not s.activeNames or s.activeNames[n] then a[#a+1]=n end end; table.sort(a,function(a,b) local x,y=D.title(a),D.title(b); if x==y then return a<b end; return x<y end); return a end
function D.area(s,name)
    local c,g=(W.multiCrop(s,name) or W.crops[name]),s.goods[name]; if not c or not g or not s.worldEnabled or not s.virtualEnabled or not s.balanceEnabled or (s.activeNames and not s.activeNames[name]) then return nil end
    local ref=E.reference(s,name); if not ref then return nil end
    if c.ha==0 then return nil end
    local yield=c.ha and c.yield or (s.cropYields and s.cropYields[name] or c.yield)
    return ref*12/yield*g.areaFactor,yield
end
function D.areaRows(s)
    local a,total={},0
    for _,name in ipairs(s.multiCrops and LELiveMarket.keys(s.multiCrops) or D.crops) do local ha,y=D.area(s,name); if ha then a[#a+1]={name=name,ha=ha,yield=y,potential=ha*y}; total=total+ha end end
    local base=s.fieldArea or 0; if base>0 and s.regionMode=='fixed' then base=base*s.regionScale/(s.autoAreaScale or s.regionScale) end
    return a,total,base
end
function D.new() return {news={},areas={},lastMonth=-1} end
-- Snapshot public facts at publication; old archive entries remain valid but have no snapshot.
local snapshotFields={'stock','supply','demand','unmet','desired','yield','area','areaFactor','coverage','harvestIn','severity','untilMonth','chain','price','eventCode','eventStart','driverDelta','rumorProbability','rumorDue','rumorSeverity','rumorCode','rumorResult','rumorResolved','tradeStock','tradeCoverage','tradeSold','tradeBought','tradePlayer','tradeOffer','tradeExport','tradeTarget','tradeSafety','tradeExpectedUse','tradeExpectedDelivery','tradeRestockOrder','tradeRestockFilled','tradePreviousTarget','tradeRelease','tradeRisk','liveTiming'}
function D.snapshot(s,name)
    local g=s.goods[name]; local q={}; if not g then return q end
    if s.balanceEnabled then q.stock,q.supply,q.demand=g.stock,g.supply,g.demand end
    if s.virtualEnabled and s.balanceEnabled and g.virtualMonth==s.month-1 then q.unmet,q.desired=g.virtualUnmet,g.lastDesired end
    if s.worldEnabled and s.virtualEnabled and s.balanceEnabled and (W.multiCrop(s,name) or W.crops[name]) then q.yield,q.areaFactor=g.lastYield,g.areaFactor; q.area=D.area(s,name); q.harvestIn=W.harvestDistance(s,name) end
    q.coverage=W.coverage(s,name)
    if g.ledgerActive==1 and W.ledgerApplies(s,name) and g.ledgerMonth==s.month-1 then q.tradeStock,q.tradeCoverage,q.tradeSold,q.tradeBought,q.tradePlayer,q.tradeOffer,q.tradeExport=g.tradeStock,W.tradeCoverage(s,name),g.virtualSold,g.virtualBought,g.tradePlayer,g.tradeOffer,g.tradeExport end
    if q.tradeStock and g.tradeTargetLitres>0 then q.tradeTarget,q.tradeSafety,q.tradeExpectedUse,q.tradeExpectedDelivery,q.tradeRestockOrder,q.tradeRestockFilled,q.tradePreviousTarget,q.tradeRelease,q.tradeRisk=g.tradeTargetLitres,g.tradeSafety,g.tradeExpectedUse,g.tradeExpectedDelivery,g.tradeRestockOrder,g.tradeRestockFilled,g.tradePreviousTarget,g.tradeReleasePlan,g.tradeRisk end
    if s.eventsEnabled and s.worldEnabled and s.virtualEnabled and s.balanceEnabled and g.eventCode>0 and g.eventUntil>s.month then q.severity,q.untilMonth,q.eventCode=g.eventSeverity,g.eventUntil,g.eventCode end
    if s.eventsEnabled and s.worldEnabled and s.virtualEnabled and s.balanceEnabled and g.rumorCode>0 then q.rumorProbability,q.rumorDue,q.rumorSeverity,q.rumorCode,q.rumorResult,q.rumorResolved=g.rumorProbability,g.rumorDue,g.rumorSeverity,g.rumorCode,g.rumorResult,g.rumorResolved end
    if s.chainsEnabled and W.recipeMap(s,name) then q.chain=g.chainCost
        if D.drivers then local best; for _,r in ipairs(D.drivers(s,name)) do if r.delta and (not best or math.abs(r.delta)>math.abs(best.delta)) then best=r end end; if best then q.driverName,q.driverDelta=best.name,best.delta end end
    end
    local last=g.history and g.history[#g.history]; if last then q.price=last.price end
    return q
end
function D.topic(msg)
    if msg:find('Nicht abgenommenes Angebot',1,true) then return 'unaccepted' end
    if msg:find('Lagerbeschaffung',1,true) then return 'restock' end
    if msg:find('Lagerabbau',1,true) then return 'destock' end
    if msg:find('Marktereignis beendet',1,true) then return 'expired' end
    if msg:find('Geruecht nicht bestaetigt',1,true) then return 'denied' end
    if msg:find('Fehlbedarf',1,true) then return 'shortage' end
    if msg:find('Ernteausfallrisiko',1,true) then return 'cropEvent' end
    if msg:find('Produktionsstoerung',1,true) then return 'productionEvent' end
    if msg:find('Nachfrageboom',1,true) then return 'demandUp' end
    if msg:find('Nachfrageeinbruch',1,true) then return 'demandDown' end
    if msg:find('schwache kommende',1,true) then return 'weakHarvest' end
    if msg:find('schwacher letzter',1,true) then return 'pastHarvest' end
    if msg:find('Anbauflaeche',1,true) then return 'acreage' end
    if msg:find('Knappheit',1,true) then return 'scarcity' end
    if msg:find('Ueberangebot',1,true) then return 'surplus' end
    if msg:find('Rohstoffkosten',1,true) then return 'costs' end
    return 'other'
end
local headlines={unaccepted=T('Angebot übersteigt die Abnahme'),restock=T('Handel will seine Vorräte aufstocken'),destock=T('Handel reduziert seine Bestellungen'),shortage=T('Nachfrage kann nicht gedeckt werden'),cropEvent=T('Risiko für die kommende Ernte'),productionEvent=T('Produktion unter Druck'),demandUp=T('Nachfrage zieht an'),demandDown=T('Nachfrage bricht ein'),weakHarvest=T('Schwache Ernte möglich'),pastHarvest=T('Letzte Ernte unter Normalertrag'),acreage=T('Größere Anbauflächen gemeldet'),scarcity=T('Weitere Knappheit möglich'),surplus=T('Hohe Lagerbestände'),costs=T('Rohstoffkosten verändern sich'),denied=T('Vorwarnung bestätigt sich nicht'),expired=T('Marktstörung ist ausgelaufen'),other=T('Neue Marktlage')}
local alternatives={shortage={T('Lieferengpass belastet den Handel'),T('Abnehmer suchen dringend Ware')},cropEvent={T('Ernteaussichten trüben sich ein'),T('Ertragseinbußen zeichnen sich ab')},productionEvent={T('Lieferangebot gerät unter Druck'),T('Erzeugung fällt vorübergehend zurück')},demandUp={T('Abnehmer erhöhen ihren Bedarf'),T('Handel erwartet mehr Bestellungen')},demandDown={T('Kaufinteresse lässt spürbar nach'),T('Abnehmer drosseln Bestellungen')},weakHarvest={T('Ernteaussichten bleiben verhalten'),T('Schwächere Ernte möglich')},pastHarvest={T('Erträge bleiben hinter Erwartungen zurück'),T('Unterdurchschnittliche Ernte gemeldet')},acreage={T('Mehr Fläche für die nächste Ernte'),T('Größere Aussaat verändert Aussichten')},scarcity={T('Reserven werden knapp'),T('Versorgungslage bleibt angespannt')},surplus={T('Volle Lager belasten den Markt'),T('Reserven liegen über dem Normalniveau')},costs={T('Rohstoffpreise verändern Kalkulation'),T('Verarbeitungskosten in Bewegung')},denied={T('Vorwarnung bestätigt sich nicht'),T('Angekündigte Marktveränderung bleibt aus')}}
function D.headline(n)
    local t=D.topic(n.message); local v=alternatives[t]; local variant=E.hash(n.name..':'..t..':'..tostring(n.month or 0),3181)%3
    local h=(variant==0 or t=='demandDown') and headlines[t] or (v and v[variant] or headlines[t]); if n.kind=='rumor' and (n.facts or {}).rumorProbability then h=({cropEvent=T('Schwächere Ernte möglich'),productionEvent=T('Lieferausfälle möglich'),demandUp=T('Mehr Nachfrage möglich'),demandDown=T('Nachfragerückgang möglich')})[t] or (T('Ausblick: ')..h) end
    return D.title(n.name)..': '..h
end
local trackFields={'startPrice','originMonth','startKnown','lastPrice','observedMonth','effect','effectMonth','peakEffect','peakMonth','productionDelta','result','resolved','forecastOrigin','forecast1','forecast3','forecast6','low6','high6','actual1','actual3','actual6','latestProbability','revisionMonth'}
local function sampleAt(g,m)
    for i=#(g.history or {}),1,-1 do local h=g.history[i]; if h.month==m then return h.price elseif h.month<m then break end end
end
function D.eventLink(a,n)
    local q=n.facts or {}; if not q.rumorDue or not q.rumorCode then return nil end
    for _,v in ipairs(a.news) do local z=v.facts or {}; if v.name==n.name and v.kind=='event' and z.eventCode==q.rumorCode and z.rumorResolved==q.rumorDue and z.rumorResult==1 then return v end end
end
-- Public forecast snapshots and observed monthly price samples. Never recreate
-- forecasts from old data; missing history is explicitly unavailable.
function D.track(s,a)
    if not s.enabled then return end
    for _,n in ipairs(a.news) do
        local q=n.facts or {}; local g=s.goods[n.name]
        if g and (n.kind=='event' and q.eventCode and q.untilMonth or n.kind=='rumor' and q.rumorDue and q.rumorCode) then
            local t=n.track or {}; n.track=t
            if n.kind=='event' then
                local known=q.eventStart and q.eventStart>=0 and (q.eventStart<n.month or q.liveTiming==1 and q.eventStart==n.month)
                t.originMonth=t.originMonth or (known and q.eventStart or (n.firstMonth or n.month)-1); t.startKnown=t.startKnown or (known and 1 or 0)
                t.startPrice=t.startPrice or sampleAt(g,t.originMonth)
                local last=math.min(s.month,q.untilMonth)
                local observed=sampleAt(g,last)
                if observed and (not t.observedMonth or last>t.observedMonth) then t.lastPrice=observed; t.observedMonth=last end
                for _,ev in ipairs(g.eventEffects or {}) do
                    if ev.code==q.eventCode and ev.untilMonth==q.untilMonth and ev.month<=q.untilMonth and (not t.effectMonth or ev.month>t.effectMonth) then
                        t.effect=ev.delta; t.effectMonth=ev.month; t.productionDelta=ev.productionDelta
                        if not t.peakEffect or math.abs(ev.delta)>math.abs(t.peakEffect) then t.peakEffect=ev.delta; t.peakMonth=ev.month end
                    end
                end
            else
                if not t.result then
                    if g.rumorCode==q.rumorCode and g.rumorDue==q.rumorDue and g.rumorResult>0 then t.result=g.rumorResult; t.resolved=g.rumorResolved+1
                    elseif D.eventLink(a,n) then t.result=1; t.resolved=q.rumorDue+(q.liveTiming==1 and 0 or 1)
                    else for _,v in ipairs(a.news) do local z=v.facts or {}; if v.name==n.name and D.topic(v.message)=='denied' and z.rumorDue==q.rumorDue and z.rumorCode==q.rumorCode then t.result=2; t.resolved=q.rumorDue+1; break end end end
                end
            end
            if not t.forecastOrigin and n.newPublication and n.month==s.month and s.forecastEnabled then
                local origin=sampleAt(g,n.month)
                if origin and origin>0 then local f=W.forecast(s,n.name,origin)
                    if f then t.forecastOrigin=origin; t.forecast1=f[1].price; t.forecast3=f[3].price; t.forecast6=f[6].price; t.low6=f[6].low; t.high6=f[6].high end
                end
            end
            if n.newPublication and s.chainsEnabled then local linked=D.related(s,n.name); local selected={}; local length=0; for _,v in ipairs(linked) do if length+#v+1>2048 then break end; selected[#selected+1]=v; length=length+#v+1 end; t.links=table.concat(selected,',') end
            n.newPublication=nil
            if t.forecastOrigin then for _,h in ipairs({1,3,6}) do if not t['actual'..h] and s.month>=n.month+h then t['actual'..h]=sampleAt(g,n.month+h) end end end
        end
    end
end
-- Link closure articles to their original event/rumor; no new forecast is
-- attributed to a retrospective report.
function D.historyRef(a,n)
    local q=n.facts or {}; local topic=D.topic(n.message)
    if n.kind=='analysis' and (topic=='expired' or topic=='denied') then
        for i=#a.news,1,-1 do local v=a.news[i]; local z=v.facts or {}
            if v.name==n.name and ((topic=='expired' and v.kind=='event' and q.eventCode and q.untilMonth and z.eventCode==q.eventCode and z.untilMonth==q.untilMonth) or (topic=='denied' and v.kind=='rumor' and q.rumorDue and q.rumorCode and z.rumorDue==q.rumorDue and z.rumorCode==q.rumorCode)) then return v end
        end
    end
    return n
end
function D.impact(s,a,n)
    n=D.historyRef(a,n)
    local t=n.track or {}; local linked=n.kind=='rumor' and D.eventLink(a,n); local e=linked and linked.track or t
    local change=e and e.startPrice and e.startPrice>0 and e.lastPrice and (e.lastPrice/e.startPrice-1)*100 or nil
    return {observed=change,effect=e and e.effect,effectMonth=e and e.effectMonth,peakEffect=e and e.peakEffect,peakMonth=e and e.peakMonth,observedMonth=e and e.observedMonth,forecast=t.forecastOrigin and t.forecastOrigin>0 and t.forecast6 and (t.forecast6/t.forecastOrigin-1)*100 or nil,forecastError=t.actual6 and t.forecast6 and t.forecast6>0 and (t.actual6/t.forecast6-1)*100 or nil,hit=t.actual6 and t.low6 and t.high6 and (t.actual6>=t.low6 and t.actual6<=t.high6),scored=t.actual6~=nil,productionDelta=e and e.productionDelta,links=t.links,startKnown=e and e.startKnown==1,originMonth=e and e.originMonth}
end
function D.forecastScore(a)
    local count,hit,errorSum,seen=0,0,0,{}
    for _,n in ipairs(a.news) do local t=n.track or {}; local key=n.name..':'..n.month
        if not seen[key] and t.actual6 and t.forecast6 and t.forecast6>0 and t.low6 and t.high6 then seen[key]=true; count=count+1; if t.actual6>=t.low6 and t.actual6<=t.high6 then hit=hit+1 end; errorSum=errorSum+math.abs(t.actual6/t.forecast6-1)*100 end
    end
    return count,hit,count>0 and errorSum/count or nil
end
-- Count only archived predictions with a documented resolution and probability.
function D.rumorScore(s,a)
    local count,yes,expected,seen=0,0,0,{}
    for _,n in ipairs(a.news) do
        local q=n.facts or {}; local key=n.name..':'..tostring(q.rumorCode)..':'..tostring(q.rumorDue)
        if n.kind=='rumor' and q.rumorCode and q.rumorDue and E.valid(q.rumorProbability) and q.rumorProbability>=0 and q.rumorProbability<=1 and not seen[key] then
            local status=D.newsStatus(s,n)
            if status=='confirmed' or status=='denied' then seen[key]=true; count=count+1; expected=expected+q.rumorProbability; if status=='confirmed' then yes=yes+1 end end
        end
    end
    return count,yes,expected
end
-- Up to three recipe levels, names frozen at publication. These are possible
-- downstream exposures, not measured causal changes in other products.
function D.related(s,name)
    local seen={[name]=true}; local frontier={name}; local result={}
    for depth=1,3 do local nextFrontier={}; local wanted={}; for _,v in ipairs(frontier) do wanted[v]=true end
        for _,n in ipairs(D.names(s)) do if not seen[n] then local map=W.recipeMap(s,n); if map then for raw in pairs(map) do if wanted[raw] then seen[n]=true; nextFrontier[#nextFrontier+1]=n; result[#result+1]=n; break end end end end end
        frontier=nextFrontier; if #frontier==0 then break end
    end
    return result
end
function D.newsStatus(s,n)
    local g=LELiveMarket and LELiveMarket.publicGood(s,n.name) or s.goods[n.name]; local q=n.facts or {}; if not g then return 'archive' end
    if n.kind=='event' then
        for _,ev in ipairs(W.activeEvents(s,g,s.month)) do if q.eventCode==ev.code and q.untilMonth==ev.untilMonth then return 'active' end end
        return q.untilMonth and q.untilMonth<=s.month and 'expired' or 'archive'
    elseif n.kind=='rumor' and q.rumorDue and q.rumorCode then
        if n.track and n.track.result then return n.track.result==1 and 'confirmed' or 'denied' end
        if g.rumorCode==q.rumorCode and g.rumorDue==q.rumorDue then
            if g.rumorResult==1 then return 'confirmed' elseif g.rumorResult==2 then return 'denied' elseif W.pendingNews(s,g) then return 'pending' end
        end
        return 'archive'
    end
    if D.topic(n.message)=='expired' then return 'expired' elseif D.topic(n.message)=='denied' then return 'denied' end
    return 'archive'
end
-- Current news: active lifecycle reports and newly published analyses.
-- Historical analyses remain frozen and are not silently reclassified as live.
function D.markRead(n) if n and n.kind=='analysis' then n.read=true end end
function D.newsVisible(s,n,filter)
    local status=D.newsStatus(s,n)
    if filter=='history' then return (n.kind=='analysis' and n.read==true) or status=='confirmed' or status=='denied' or status=='expired' end
    if n.kind=='analysis' and n.read then return false end
    return filter=='all' or n.kind==filter
end
function D.currentNews(s,a)
    local active,recent={},{}
    for i=#a.news,1,-1 do
        local n=a.news[i]; local status=D.newsStatus(s,n)
        if status=='active' or status=='pending' then active[#active+1]=n
        elseif n.kind=='analysis' and not n.read and n.month==s.month then recent[#recent+1]=n end
    end
    for _,n in ipairs(recent) do active[#active+1]=n end
    return active
end
function D.eventCounts(s)
    local active,pending=0,0; for _,n in ipairs(D.names(s)) do local g=LELiveMarket and LELiveMarket.publicGood(s,n) or s.goods[n]; active=active+#W.activeEvents(s,g,s.month); if W.pendingNews(s,g) then pending=pending+1 end end
    return active,pending
end
function D.capture(s,a)
    if not s.enabled or a.lastMonth==s.month then return end
    a.lastMonth=s.month
    local rows=D.areaRows(s)
    if #rows>0 then local entry={month=s.month,values={}}; for _,r in ipairs(rows) do entry.values[r.name]=r.ha end; a.areas[#a.areas+1]=entry; while #a.areas>36 do table.remove(a.areas,1) end end
    for _,name in ipairs(D.names(s)) do
        local g=s.goods[name]; local msg=W.news(s,name,true) or ''
        local candidates={}; local events=W.activeEvents(s,g,s.month); local pending=W.pendingNews(s,g)
        for _,event in ipairs(events) do
            local q=D.snapshot(s,name); q.eventCode,q.severity,q.untilMonth,q.eventStart=event.code,event.severity,event.untilMonth,event.startMonth
            candidates[#candidates+1]={message='Bestaetigte Marktmeldung: '..W.eventLabel(event.code,true),kind='event',facts=q}
        end
        if pending then candidates[#candidates+1]={message=pending,kind='rumor',facts=D.snapshot(s,name)} end
        -- At the boundary, the prior month was the final month of this event.
        -- Do not confuse an expired restriction with a recovered price.
        if s.eventsEnabled and s.worldEnabled and s.virtualEnabled and s.balanceEnabled then
            for _,ev in ipairs({{g.eventCode,g.eventUntil,g.eventSeverity},{g.event2Code,g.event2Until,g.event2Severity}}) do
                if ev[1]>0 and ev[2]==s.month then local q=D.snapshot(s,name); q.eventCode,q.untilMonth,q.severity=ev[1],ev[2],ev[3]; candidates[#candidates+1]={message='Analyse: Marktereignis beendet: '..W.eventLabel(ev[1],true),kind='analysis',facts=q} end
            end
        end
        if g.rumorResult==2 and g.rumorResolved==s.month-1 and s.eventsEnabled and s.worldEnabled and s.virtualEnabled and s.balanceEnabled then candidates[#candidates+1]={message='Analyse: Geruecht nicht bestaetigt',kind='analysis',facts=D.snapshot(s,name)} end
        if #candidates==0 then
            local q=D.snapshot(s,name); local kind=msg:find('Geruecht',1,true) and 'rumor' or 'analysis'
            if q.unmet and q.desired and q.unmet>math.max(1,q.desired*.03) then msg='Fehlbedarf: '..D.num(q.unmet,nil,true)..' l konnten im Vormonat nicht gedeckt werden'; kind='analysis' end
            candidates[1]={message=msg,kind=kind,facts=q}
        end
        local q=D.snapshot(s,name)
        if q.tradeTarget and q.tradeExpectedUse>0 then
            if q.tradeOffer-q.tradeSold>=q.tradeExpectedUse*.5 and q.tradeStock>=q.tradeTarget*.85 then candidates[#candidates+1]={message='Analyse: Nicht abgenommenes Angebot',kind='analysis',facts=q} end
            if q.tradeRestockOrder>=q.tradeExpectedUse*.15 then candidates[#candidates+1]={message='Analyse: Lagerbeschaffung',kind='analysis',facts=q}
            elseif q.tradeRelease>=q.tradeExpectedUse*.15 then candidates[#candidates+1]={message='Analyse: Lagerabbau',kind='analysis',facts=q} end
        end
        for _,c in ipairs(candidates) do
            local msg,kind,facts=c.message,c.kind,c.facts; local topic=D.topic(msg)
            if msg~='' and not msg:find('keine deutlichen',1,true) and (topic~='costs' or math.abs((facts.chain or 1)-1)>=.04) then
                local prev; for i=#a.news,1,-1 do local n=a.news[i]; if n.name==name and n.kind==kind and D.topic(n.message)==topic then prev=n; break end end
                local old=prev and prev.facts or {}; local substantial=topic=='shortage' and facts.desired and facts.desired>0 and old.desired and old.desired>0 and math.abs(facts.unmet/facts.desired-(old.unmet or 0)/old.desired)>=.20
                local signChanged=topic=='costs' and old.chain and facts.chain and (old.chain-1)*(facts.chain-1)<0
                local changed=not prev or (kind=='event' and (old.untilMonth~=facts.untilMonth or old.eventCode~=facts.eventCode)) or (kind=='rumor' and old.rumorDue~=facts.rumorDue) or (topic=='denied' and old.rumorDue~=facts.rumorDue) or (topic=='expired' and (old.untilMonth~=facts.untilMonth or old.eventCode~=facts.eventCode))
                if changed or signChanged or (substantial and s.month-prev.month>=2) or (prev and s.month-prev.month>=6 and kind=='analysis' and topic~='denied' and topic~='expired') then
                    a.news[#a.news+1]={month=s.month,firstMonth=s.month,name=name,kind=kind,message=msg,facts=facts,newPublication=true}
                end
            end
        end
    end
    -- Limit routine commentary, not confirmed events, genuine rumors or
    -- closure / shortage reports. Rank current-month analyses by signal size.
    local routine={}; for _,n in ipairs(a.news) do if n.month==s.month and n.kind=='analysis' then local t=D.topic(n.message); if t~='denied' and t~='expired' and t~='shortage' then routine[#routine+1]=n end end end
    local function magnitude(n) local q=n.facts or {}; local t=D.topic(n.message); if t=='unaccepted' then return (q.tradeOffer-q.tradeSold)/math.max(1,q.tradeExpectedUse or 1) elseif t=='restock' or t=='destock' then return math.max(q.tradeRestockOrder or 0,q.tradeRelease or 0)/math.max(1,q.tradeExpectedUse or 1) elseif t=='costs' then return math.abs((q.chain or 1)-1) elseif t=='weakHarvest' or t=='pastHarvest' then return math.abs((q.yield or 1)-1) elseif t=='acreage' then return math.abs((q.areaFactor or 1)-1) else return math.abs((q.stock or 1)-1) end end
    table.sort(routine,function(x,y) local a,b=magnitude(x),magnitude(y); if a==b then return x.name<y.name end; return a>b end)
    local drop={}; for i=7,#routine do drop[routine[i]]=true end; for i=#a.news,1,-1 do if drop[a.news[i]] then table.remove(a.news,i) end end
    local priority={event=3,rumor=2,analysis=1}
    table.sort(a.news,function(x,y) if x.month==y.month then if x.kind~=y.kind then return priority[x.kind]<priority[y.kind] end; if x.name==y.name then return x.message<y.message end; return x.name<y.name end; return x.month<y.month end)
    -- Keep lifecycle entries preferentially; routine reports are expendable.
    while #a.news>720 do local idx; for i,n in ipairs(a.news) do if n.kind=='analysis' and D.topic(n.message)~='expired' and D.topic(n.message)~='denied' then idx=i; break end end; table.remove(a.news,idx or 1) end
end
-- Publish current-period decisions at the live boundary rather than a month late.
-- Only current public lifecycle fields are copied; no future harvest totals or RNG.
function D.captureLive(s,a)
    if not s.live or not s.enabled then return false end
    local published=false
    local function matching(name,kind,code,ending)
        for i=#a.news,1,-1 do local n=a.news[i];local q=n.facts or {};if n.name==name and n.kind==kind then
            if kind=='event' and q.eventCode==code and q.untilMonth==ending or kind=='rumor' and q.rumorCode==code and q.rumorDue==ending then return n end
        end end
    end
    for _,name in ipairs(D.names(s)) do if s.live.rows[name] then
        local g=LELiveMarket.publicGood(s,name);local facts=D.snapshot(s,name);facts.liveTiming=1
        for k in pairs(W.rumorFields) do facts[k]=g[k] end
        for _,ev in ipairs(W.activeEvents(s,g,s.month)) do
            if not matching(name,'event',ev.code,ev.untilMonth) then
                local q={};for k,v in pairs(facts) do q[k]=v end;q.eventCode,q.severity,q.untilMonth,q.eventStart=ev.code,ev.severity,ev.untilMonth,ev.startMonth
                a.news[#a.news+1]={name=name,kind='event',month=s.month,firstMonth=s.month,message='Bestaetigte Marktmeldung: '..W.eventLabel(ev.code,true),facts=q,newPublication=true};published=true
            end
        end
        if W.pendingNews(s,g) then
            local n=matching(name,'rumor',g.rumorCode,g.rumorDue)
            if not n then a.news[#a.news+1]={name=name,kind='rumor',month=s.month,firstMonth=s.month,message=W.pendingNews(s,g),facts=facts,newPublication=true};published=true
            elseif math.abs((n.facts.rumorProbability or 0)-g.rumorProbability)>.0001 then
                n.track=n.track or {};if n.track.latestProbability~=g.rumorProbability then n.track.latestProbability=g.rumorProbability;n.track.revisionMonth=s.month;published=true end
            end
        elseif g.rumorResult>0 and g.rumorResolved==s.month then
            local n=matching(name,'rumor',g.rumorCode,g.rumorDue)
            if n then n.track=n.track or {};if not n.track.result then n.track.result=g.rumorResult;n.track.resolved=s.month;published=true end end
            if g.rumorResult==2 then
                local found=false;for _,n in ipairs(a.news) do local q=n.facts or {};if n.name==name and D.topic(n.message)=='denied' and q.rumorDue==g.rumorDue and q.rumorCode==g.rumorCode then found=true;break end end
                if not found then a.news[#a.news+1]={name=name,kind='analysis',month=s.month,firstMonth=s.month,message='Analyse: Geruecht nicht bestaetigt',facts=facts};published=true end
            end
        end
    end end
    while #a.news>720 do local idx;for i,n in ipairs(a.news) do if n.kind=='analysis' and D.topic(n.message)~='expired' and D.topic(n.message)~='denied' then idx=i;break end end;table.remove(a.news,idx or 1) end
    return published
end
-- Editorial copy uses frozen facts only. Fictional outlets have no access to
-- hidden outcomes. Do not invent weather, export contracts or individual firms.
local outlets={T('AgrarMarkt Journal · Wirtschaftsredaktion'),T('Land & Ernte · Marktbeobachtung'),T('AgrarWirtschaft Aktuell · Redaktion'),T('Institut für regionale Agrarmärkte · Marktbericht'),T('Feld & Handel · Wirtschaftsredaktion')}
local editorial={
 unaccepted={T('Der regionale Handel nimmt weniger Ware ab, als die Erzeuger anbieten.'),T('Die Kaufbereitschaft und die freien Lagerplätze begrenzen die Abnahme.'),T('Nicht abgenommene Ware kann den Wettbewerb um Käufer erhöhen und Ankaufspreise belasten.'),T('Landwirte können Vorräte zurückhalten, sofern Platz und Haltbarkeit es erlauben. Die übrigen Marktfaktoren bleiben entscheidend.')},
 restock={T('Der regionale Handel plant zusätzliche Einkäufe.'),T('Die Beschaffungsplanung sieht eine Aufstockung der Reserven vor.'),T('Zusätzliche Bestellungen können die Ankaufspreise stützen, sofern die Ware knapp bleibt.'),T('Ob die Vorräte tatsächlich wachsen, hängt von den gelieferten Mengen ab. Erwartungen sind keine Lieferzusagen.')},
 destock={T('Der regionale Handel fährt seine Beschaffung zurück.'),T('Die vorhandenen Vorräte erlauben eine stärkere Versorgung aus eigenen Reserven.'),T('Weniger Bestellungen können die Ankaufspreise belasten.'),T('Künftige Ernten und Verbrauch entscheiden, wann die Händler wieder stärker einkaufen.')},
 expired={T('Eine zeitlich begrenzte Marktstörung ist ausgelaufen.'),T('Die bisherige Einschränkung oder zusätzliche Nachfrage gilt ab diesem Monat nicht mehr. Die Folgen für Lager und Liefermengen können jedoch fortbestehen.'),T('Mit dem Ende der Störung entfällt ihr direkter Einfluss. Preise können sich erholen oder entspannen, je nach Art der Störung.'),T('Ob sich der Handel normalisiert, entscheidet die weitere Entwicklung von Angebot, Bedarf und Reserven. Ein Ende des Ereignisses ist keine Garantie für eine sofortige Preisänderung.')},
 shortage={T('Die Versorgung des regionalen Handels ist angespannt. Abnehmer konnten zuletzt nicht ihren gesamten Bedarf decken.'),T('Die verfügbaren Lieferungen und Handelsreserven reichen nicht aus, um alle Bestellungen zu bedienen.'),T('Knappheit kann die Ankaufspreise stützen, solange der Bedarf nicht zurückgeht.'),T('Ob sich die Lage entspannt, hängt von neuen Lieferungen und dem Verbrauch ab. Betriebe können ihre verfügbaren Vorräte und die nächsten Erntetermine vergleichen.')},
 cropEvent={T('Für die kommende Ernte zeichnen sich Ertragseinbußen ab.'),T('Der regionalen Landwirtschaft steht eine schwächere Erzeugung bevor; genaue Ursachen wie Wetter oder Krankheiten sind nicht näher bekannt.'),T('Ein geringeres Ernteaufkommen kann das Angebot verknappen. Bestehende Vorräte können den Preisdruck nach oben zunächst abfedern.'),T('Entscheidend ist, wie viel Ware bis zur Ernte verfügbar bleibt. Eine schwache Ernte kann noch Monate später auf die Versorgung wirken.')},
 productionEvent={T('Das regionale Lieferangebot fällt vorübergehend geringer aus.'),T('Die Erzeugung ist eingeschränkt; wie einzelne Betriebe betroffen sind, ist nicht bekannt.'),T('Bei unverändertem Bedarf könnten Käufer höhere Preise akzeptieren.'),T('Mit einer Erholung der Erzeugung kann sich die Lage wieder entspannen. Entscheidend bleiben Liefermengen und Lagerreserven.')},
 demandUp={T('Das Kaufinteresse auf dem regionalen Markt nimmt zu.'),T('Abnehmer benötigen mehr Ware als zuvor erwartet; die Gründe einzelner Käufer sind nicht bekannt.'),T('Zusätzliche Käufe können die Reserven abbauen und Ankaufspreise stützen.'),T('Bleibt die Nachfrage hoch, kann der Aufwärtsdruck anhalten. Größere Liefermengen oder ein Ende des Nachfrageimpulses können ihn abschwächen.')},
 demandDown={T('Der regionale Handel muss sich auf weniger Bestellungen einstellen.'),T('Der Bedarf der Abnehmer ist gegenüber den bisherigen Erwartungen gesunken. Die Gründe einzelner Käufer sind nicht bekannt.'),T('Weniger Käufe können die Lager füllen und Verkaufspreise unter Druck setzen.'),T('Mit einer Rückkehr der Nachfrage kann sich der Markt wieder erholen. Bis dahin kommt es darauf an, ob Lieferanten ihr Angebot reduzieren oder Ware einlagern.')},
 weakHarvest={T('Die Ernteaussichten bleiben verhalten.'),T('Die bislang erwarteten Erträge liegen unter dem üblichen Niveau.'),T('Ein schwächeres Ernteaufkommen kann die Preise stützen, wenn die Nachfrage stabil bleibt.'),T('Die endgültige Erntemenge steht noch nicht fest. Bis zur Ernte können vorhandene Vorräte den Markt abfedern.')},
 pastHarvest={T('Die zuletzt ermittelte Ertragslage fällt unterdurchschnittlich aus.'),T('Der Ertrag lag unter dem üblichen Niveau.'),T('Geringere Erträge können die verfügbaren Mengen begrenzen.'),T('Wie lange sich dies auswirkt, hängt von den verbleibenden Vorräten und der nächsten Ernte ab.')},
 acreage={T('Die regionale Landwirtschaft setzt stärker auf diese Kultur.'),T('Die geschätzte Anbaufläche liegt über ihrer Ausgangsgröße. Bei normalen Erträgen kann daraus mehr Ware entstehen.'),T('Ein wachsendes Angebot kann zur Ernte die Preise drücken, sofern der Bedarf nicht mitwächst.'),T('Bis zur Ernte bleiben die bestehenden Vorräte wichtig. Ob das größere Angebot tatsächlich auf den Markt gelangt, hängt auch von den Erträgen ab.')},
 scarcity={T('Die Reserven im regionalen Handel sind geschrumpft.'),T('Die verfügbaren Lagerbestände liegen unter dem üblichen Niveau. Eine akute Versorgungslücke ist damit noch nicht belegt.'),T('Weitere Knappheit könnte den Preis stützen.'),T('Neue Lieferungen, nachlassende Nachfrage oder eine bevorstehende Ernte können die Lage entschärfen. Eine reine Bestandswarnung ist keine bestätigte Krise.')},
 surplus={T('Der regionale Handel verfügt über überdurchschnittliche Reserven.'),T('Die Bestände liegen über dem üblichen Niveau. Die genaue Ursache des Lageraufbaus ist nicht immer bekannt.'),T('Hohe Reserven können Ankaufspreise dämpfen, auch wenn Nachfrage oder andere Ereignisse gegenläufig wirken.'),T('Eine Entlastung hängt davon ab, ob der Bedarf wächst oder Liefermengen zurückgehen. Lagerkosten und Liquidität bleiben bei einer späteren Vermarktung zu berücksichtigen.')},
 costs={T('Die Kalkulation der verarbeitenden Betriebe verändert sich.'),T('Die Preise der benötigten Rohstoffe weichen von ihrem üblichen Niveau ab.'),T('Veränderte Einkaufskosten können mit Verzögerung auf Endproduktpreise durchschlagen.'),T('Die Weitergabe hängt auch vom Absatzmarkt ab. Rohstoffkosten allein sagen nichts über die Gewinnmarge eines Betriebs aus.')},
 denied={T('Eine zuvor veröffentlichte Vorwarnung hat sich nicht bestätigt.'),T('Die angekündigte zusätzliche Marktveränderung ist zum erwarteten Zeitpunkt ausgeblieben.'),T('Aus der Vorwarnung entsteht deshalb kein zusätzlicher direkter Preiseffekt.'),T('Die übrigen Entwicklungen auf dem Markt bleiben maßgeblich; eine neue Lageeinschätzung kann von der früheren Prognose abweichen.')},
 other={T('Die Redaktion beobachtet eine Veränderung der Marktlage.'),T('Zu dieser älteren Meldung stehen keine weiteren Einzelheiten zur Verfügung.'),T('Eine eindeutige Preiswirkung lässt sich daraus nicht ableiten.'),T('Weitere Marktberichte können die Entwicklung einordnen.')}}
function D.article(n)
    local q=n.facts or {}; local t=D.topic(n.message); local v=editorial[t] or editorial.other; local rumor=n.kind=='rumor' and q.rumorProbability~=nil
    local why=v[2]; local impact=v[3]; local lead=v[1]; local outlook=v[4]
    local variant=E.hash(n.name..':'..t..':'..tostring(n.month or 0),9127)%3
    if variant==1 then lead=T('Im Fokus der regionalen Marktbeobachtung steht derzeit ')..D.title(n.name)..'. '..lead elseif variant==2 then lead=T('Für die weitere Vermarktung von ')..D.title(n.name)..T(' zeichnet sich eine veränderte Lage ab. ')..lead end
    local function num(v,d,suffix) return E.valid(v) and D.num(v,d)..(suffix or '') or T('nicht aufgezeichnet') end
    if rumor then
        lead=T('Branchenbeobachter halten eine Veränderung für möglich. Eine Bestätigung steht noch aus.')
        why=T('Die Redaktion schätzt die Eintrittschance auf ')..D.num(q.rumorProbability*100,0)..T(' %. Klärung erwartet: ')..D.date(q.rumorDue+(q.liveTiming==1 and 0 or 1))..'.'
        if n.track and n.track.latestProbability then why=why..T(' Neue Einschätzung (')..D.date(n.track.revisionMonth)..'): '..D.num(n.track.latestProbability*100,0)..' %.' end
        if q.rumorSeverity then why=why..T(' Im Eintrittsfall wäre eine Veränderung von etwa ')..D.num(q.rumorSeverity*100,0)..T(' % möglich.') end
        impact=T('Sollte sich die Vorwarnung bestätigen, gilt: ')..impact
        outlook=T('Bis zur Klärung bleiben mehrere Entwicklungen möglich. Die Eintrittschance fließt in die Markterwartung ein; Erwartete Risiken können bereits die Lagerbestellungen beeinflussen; der eigentliche Produktionsausfall tritt erst bei Bestätigung ein.')
    elseif n.kind=='rumor' then lead=T('Aus dem Handel kommen Hinweise auf eine mögliche Veränderung. Eine Bestätigung liegt nicht vor.')
    elseif n.kind=='event' and q.rumorResult==1 and q.rumorCode==q.eventCode and (q.rumorResolved==n.month-1 or q.liveTiming==1 and q.rumorResolved==n.month) then lead=T('Die frühere Vorwarnung hat sich bestätigt. ')..v[1] end
    if t=='shortage' and q.unmet and q.desired and q.desired>0 then why=why..T(' Rund ')..D.num(q.unmet/q.desired*100,1)..T(' % des Bedarfs blieben offen.')
    elseif not rumor and (t=='demandUp' or t=='demandDown') and q.severity then why=why..T(' Der Bedarf liegt dadurch ')..D.num(q.severity*100,1)..' % '..(t=='demandUp' and T('höher.') or T('niedriger.'))
    elseif not rumor and (t=='cropEvent' or t=='productionEvent') and q.severity then why=why..T(' Die Erzeugung liegt durch die Einschränkung bis zu ')..D.num(q.severity*100,1)..T(' % niedriger.')
    elseif t=='acreage' and q.area and q.areaFactor then why=why..T(' Geschätzt ')..D.num(q.area,2)..' ha, '..D.num((q.areaFactor-1)*100,1)..T(' % über der Basisfläche.')
    elseif (t=='weakHarvest' or t=='pastHarvest') and q.yield then why=why..T(' Der Ertrag liegt bei ')..D.num(q.yield*100,1)..T(' % des Normalwerts.')
    elseif t=='costs' and q.chain then impact=(q.chain>1 and T('Höhere Rohstoffkosten können den Endproduktpreis stützen.') or T('Niedrigere Rohstoffkosten können den Endproduktpreis dämpfen.')); if q.driverName and q.driverDelta then why=why..T(' Der stärkste aktuelle Kostentreiber war ')..D.title(q.driverName)..'.' end
    elseif (t=='scarcity' or t=='surplus') and q.stock then if q.tradeTarget and q.tradeTarget>0 and q.tradeStock then why=why..T(' Der Handelsbestand erreicht ')..D.num(q.tradeStock/q.tradeTarget*100,0)..T(' % des Lagerziels.') else why=why..T(' Der Lagerindex beträgt ')..D.num(q.stock*100,0)..' %.' end end
    if t=='unaccepted' and q.tradeOffer and q.tradeSold then why=why..T(' Angeboten wurden ')..D.num(q.tradeOffer)..T(' l, angenommen ')..D.num(q.tradeSold)..T(' l. Damit blieben ')..D.num(math.max(0,q.tradeOffer-q.tradeSold))..T(' l des Angebots ohne Abnahme.') end
    if q.tradeStock and q.tradeBought and q.desired and (t=='shortage' or t=='scarcity' or t=='surplus') then why=why..T(' Im Berichtsmonat wurden ')..D.num(q.tradeBought)..T(' von ')..D.num(q.desired)..T(' l Bedarf gedeckt. Der Handelsbestand lag bei ')..D.num(q.tradeStock)..' l.' end
    if (t=='restock' or t=='destock') and q.tradeTarget then
        why=why..T(' Der Handel strebt ')..D.num(q.tradeTarget)..T(' l an; am Monatsende waren ')..D.num(q.tradeStock)..T(' l verfügbar.'); if q.tradePreviousTarget and q.tradePreviousTarget>0 and math.abs(q.tradeTarget/q.tradePreviousTarget-1)>.02 then why=why..T(' Gegenüber dem letzten Ziel entspricht das ')..string.format('%+.1f %%',(q.tradeTarget/q.tradePreviousTarget-1)*100)..'.' end
        if t=='restock' then why=why..T(' Zusätzlich zur laufenden Versorgung waren ')..D.num(q.tradeRestockOrder)..T(' l zur Auffüllung eingeplant. Davon wurden ')..D.num(q.tradeRestockFilled)..T(' l als Netto-Lagerzuwachs erreicht.')
            if (q.tradeRisk or 0)>.05 then why=why..T(' Erwartete Versorgungsrisiken flossen in die Planung ein.') end
        else why=why..T(' Geplant war eine Reduzierung der Einkäufe um ')..D.num(q.tradeRelease)..T(' l gegenüber dem laufenden Bedarf.') end
    end
    local facts={}
    if t=='expired' and q.eventCode then facts[#facts+1]={T('Ausgelaufene Störung'),W.eventLabel(q.eventCode,Locale.isGerman())}; if q.untilMonth then facts[#facts+1]={T('Ende'),D.date(q.untilMonth)} end end
    if rumor then facts[#facts+1]={T('Eintrittschance'),num(q.rumorProbability*100,0,' %')}; facts[#facts+1]={T('Erwartete Klärung'),D.date(q.rumorDue+(q.liveTiming==1 and 0 or 1))}
    elseif q.unmet and q.desired and t=='shortage' then facts[#facts+1]={T('Ungedeckter Bedarf'),num(q.unmet,0,' l')..' / '..num(q.desired,0,' l')}
    elseif q.severity and n.kind=='event' then facts[#facts+1]={T('Stärke der Veränderung'),num(q.severity*100,1,' %')}; if q.untilMonth then facts[#facts+1]={T('Voraussichtliches Ende'),D.date(q.untilMonth)} end
    elseif q.area and t=='acreage' then facts[#facts+1]={T('Geschätzte Anbaufläche'),num(q.area,2,' ha')}
    elseif q.yield and (t=='weakHarvest' or t=='pastHarvest') then facts[#facts+1]={T('Ertragsniveau'),num(q.yield*100,1,' %')}
    elseif q.chain and t=='costs' then facts[#facts+1]={T('Kostenwirkung'),num((q.chain-1)*100,1,' %')} end
    if q.tradeStock then facts[#facts+1]={T('Handelslager bei Meldung'),num(q.tradeStock,0,' l')}; if q.tradeCoverage then facts[#facts+1]={T('Handelsvorrat'),num(q.tradeCoverage,1,T(' Monate'))} end
    elseif q.stock then facts[#facts+1]={T('Lagerbestand relativ'),num(q.stock*100,0,' %')} end
    if q.tradeTarget and (t=='restock' or t=='destock') then facts[#facts+1]={T('Ziellager'),num(q.tradeTarget,0,' l')}; facts[#facts+1]={T('Zusatzbestellung / Lagerzuwachs'),num(q.tradeRestockOrder,0,' l')..' / '..num(q.tradeRestockFilled,0,' l')} end
    if #facts==0 then facts[1]={T('Historische Messwerte'),T('Nicht gespeichert (ältere Meldung)')} end
    local source=outlets[E.hash(n.name..':'..t..':'..tostring(n.month or 0),3181)%#outlets+1]
    return {title=D.headline(n),source=source,lead=lead,why=why,impact=impact,outlook=outlook,facts=facts}
end
-- Today's decision support, separate from the archived editorial snapshot.
-- The coverage median and price median need not describe the same scenario.
function D.analysisOutlook(s,name,f,p)
    if not s.goods[name] or not f or #f==0 or not E.valid(p) or p<=0 then return T('Für eine Verkaufsplanung fehlt eine aktuelle Preisprognose.') end
    local z=f[#f]; local delta=(z.price/p-1)*100; local coverage=W.coverage(s,name)
    local horizon=#f; local parts={}
    local g=s.goods[name]
    if g.ledgerActive==1 and W.ledgerApplies(s,name) and g.ledgerMonth==s.month-1 then
        parts[#parts+1]=T('Im letzten Monat wurden ')..D.num(g.virtualBought)..T(' von ')..D.num(g.lastDesired)..T(' l Bedarf gedeckt; im Handelslager verbleiben ')..D.num(g.tradeStock)..' l.'
        local direct=(g.directConsumerUsed or 0)+(g.directIndustryUsed or 0);if direct>0 then parts[#parts+1]=T('Direktlieferungen deckten ')..D.num(direct)..T(' l Bedarf außerhalb des Handelslagers.') end;local gap=math.max(0,g.lastDesired-g.virtualSold-g.tradePlayer-(g.directConsumerUsed or 0)-(g.directIndustryUsed or 0)); local drawn=math.min(gap,math.max(0,g.virtualBought-g.virtualSold-g.tradePlayer-(g.directConsumerUsed or 0)-(g.directIndustryUsed or 0))); if drawn>0 then parts[#parts+1]=T('Aus den Reserven wurden ')..D.num(drawn)..T(' l zur Bedarfsdeckung entnommen.') end; if g.virtualUnmet>0 then parts[#parts+1]=T('Der ungedeckte Bedarf stützt den Preis.') end
    end
    if E.valid(coverage) and E.valid(z.coverage) and math.abs(z.coverage-coverage)>=.5 then
        parts[#parts+1]=T('Die geschätzte Vorratsreichweite ')..(z.coverage<coverage and T('sinkt') or T('steigt'))..T(' in der mittleren Vorratsvariante von ')..D.num(coverage,1)..T(' auf ')..D.num(z.coverage,1)..T(' Monate.')
    elseif s.balanceEnabled and z.pressure and math.abs(z.pressure-E.pressure(s.goods[name]))>.025 then
        parts[#parts+1]=T('Die erwartete Angebots- und Lagerlage wirkt ')..(z.pressure>E.pressure(s.goods[name]) and T('preisstützend.') or T('preisdämpfend.'))
    end
    parts[#parts+1]=T('Der mittlere Preisausblick in ')..horizon..T(' Monaten liegt bei ')..Locale.money(z.price)..' ('..string.format('%+.1f %%',delta)..').'
    local harvest=W.harvestDistance(s,name)
    if harvest and harvest<=horizon then parts[#parts+1]=harvest==0 and T('Das Erntefenster ist bereits geöffnet.') or T('Eine Ernte wird innerhalb des Ausblicks erwartet.') end
    if delta>3 then parts[#parts+1]=T('Wer verkaufsfähige Vorräte hat, kann eine spätere Vermarktung prüfen; Lagerkosten und Preisrisiken bleiben.')
    elseif delta< -3 then parts[#parts+1]=T('Wer verkaufsfähige Vorräte hat, kann frühere Teilverkäufe prüfen; eine spätere Erholung bleibt möglich.')
    else parts[#parts+1]=T('Der mittlere Ausblick liefert derzeit kein starkes Verkaufssignal.') end
    return table.concat(parts,' ')
end
-- Explain opposing movements using the components of the median-ranked
-- price scenario for the chosen horizon (not a single predicted path).
function D.forecastExplanation(s,name,f,p)
    local g=s.goods[name]; if not g or not f or not p or p<=0 then return T('Für diesen Markt liegt kein Ausblick vor.') end
    local z=f[#f]; local parts={}; local delta=(z.price/p-1)*100
    local events=W.activeEvents(s,g,s.month); for _,ev in ipairs(events) do if ev.untilMonth<=s.month+6 then parts[#parts+1]=T('Der Einfluss einer aktuellen Marktstörung dürfte innerhalb des Ausblicks enden.'); break end end
    if #events>1 then parts[#parts+1]=T('Mehrere bestätigte Einflüsse wirken gleichzeitig.') end
    if g.rumorCode>0 and g.rumorResult==0 and s.eventsEnabled and s.worldEnabled and s.virtualEnabled and s.balanceEnabled then parts[#parts+1]=T('Die Vorwarnung geht mit ')..D.num(g.rumorProbability*100,0)..T(' % Eintrittschance in die Szenarien ein.') end
    local coverage=W.coverage(s,name)
    if E.valid(coverage) and E.valid(z.coverage) and math.abs(z.coverage-coverage)>=.5 then parts[#parts+1]=T('Die mittlere Vorratsreichweite verändert sich von ')..D.num(coverage,1)..T(' auf ')..D.num(z.coverage,1)..T(' Monate.') end
    local before=s.balanceEnabled and E.pressure(g) or 1
    if z.pressure and math.abs(z.pressure-before)>.025 then parts[#parts+1]=(z.pressure>before and T('Die erwartete Angebots- und Lagerlage stützt den Preis') or T('Die erwartete Angebots- und Lagerlage dämpft den Preis'))..' ('..string.format('%+.1f %%',100*(z.pressure/before-1))..').' end
    if z.base and math.abs(z.base-g.factor)>.035 then parts[#parts+1]=(z.base>g.factor and T('Die allgemeine Preisentwicklung wirkt stützend') or T('Die allgemeine Preisentwicklung wirkt dämpfend'))..' ('..string.format('%+.1f %%',100*(z.base/g.factor-1))..').' end
    local chain=s.chainsEnabled and g.chainCost or 1
    if z.chain and math.abs(z.chain-chain)>.02 then parts[#parts+1]=(z.chain>chain and T('Auch die Rohstoffkosten wirken stützend') or T('Auch die Rohstoffkosten wirken dämpfend'))..' ('..string.format('%+.1f %%',100*(z.chain/chain-1))..').' end
    if #parts==0 then parts[1]=T('Mehrere gegenläufige Einflüsse bleiben möglich.') end
    return table.concat(parts,' ')..T(' Zusammen ergibt sich in der mittleren Preisvariante: ')..(delta>3 and T('steigende') or delta< -3 and T('fallende') or T('weitgehend stabile'))..T(' Preiserwartung.')
end
-- Measured price movers only: no synthetic history and no gaps bridged.
function D.leaders(s)
    local a={}; for _,n in ipairs(D.names(s)) do local h=s.goods[n].history; local p,q=h[#h-1],h[#h]; if p and q and q.month==s.month and p.month==q.month-1 and p.price>0 then a[#a+1]={name=n,change=(q.price/p.price-1)*100,price=q.price} end end
    table.sort(a,function(x,y) if x.change==y.change then return x.name<y.name end; return x.change>y.change end); return a
end
-- Read-only cost drivers, based on the same input formula as the engine.
function D.drivers(s,name)
    local a={}; for input,w in pairs(W.recipeMap(s,name) or {}) do local g=s.goods[input]; local delta
        if s.chainsEnabled and g and (not s.activeNames or s.activeNames[input]) then delta=w*(math.max(.55,math.min(1.65,g.factor*(s.balanceEnabled and E.pressure(g) or 1)*(g.chainCost or 1)))-1)*100 end
        a[#a+1]={name=input,weight=w,delta=delta}
    end
    table.sort(a,function(x,y) if x.weight==y.weight then return x.name<y.name end; return x.weight>y.weight end); return a
end
function D.downstream(s,name)
    local a={}; for _,n in ipairs(D.names(s)) do local r=W.recipeMap(s,n); if r and r[name] then a[#a+1]=n end end; return a
end
function D.read(xml,s)
    local a=D.new(); local root='livingEconomy.ui'; local last=hasXMLProperty(xml,root..'#lastMonth') and getXMLInt(xml,root..'#lastMonth'); if E.valid(last) and last>=0 and last<=s.month then a.lastMonth=last end
    for i=0,719 do local k=root..'.news('..i..')'; local m=hasXMLProperty(xml,k..'#month') and getXMLInt(xml,k..'#month'); if not E.valid(m) then break end
        local name,kind,msg=getXMLString(xml,k..'#name'),getXMLString(xml,k..'#kind'),getXMLString(xml,k..'#message')
        if m>=0 and m<=s.month and s.goods[name] and (kind=='event' or kind=='rumor' or kind=='analysis') and type(msg)=='string' and #msg<=512 then local first=hasXMLProperty(xml,k..'#firstMonth') and getXMLInt(xml,k..'#firstMonth') or m; a.news[#a.news+1]={month=m,firstMonth=E.valid(first) and math.max(0,math.min(first,m)) or m,name=name,kind=kind,message=msg,read=kind=='analysis' and hasXMLProperty(xml,k..'#read') and getXMLBool(xml,k..'#read')==true}; local q={}; for _,f in ipairs(snapshotFields) do local v=hasXMLProperty(xml,k..'#fact_'..f) and getXMLFloat(xml,k..'#fact_'..f); if E.valid(v) and math.abs(v)<=1e10 then q[f]=v end end; local driver=hasXMLProperty(xml,k..'#fact_driverName') and getXMLString(xml,k..'#fact_driverName'); if type(driver)=='string' and #driver<=128 and s.goods[driver] then q.driverName=driver end; if next(q) then a.news[#a.news].facts=q end; local track={}; for _,f in ipairs(trackFields) do local v=hasXMLProperty(xml,k..'#track_'..f) and getXMLFloat(xml,k..'#track_'..f); if E.valid(v) and math.abs(v)<=1e10 then track[f]=v end end; local links=hasXMLProperty(xml,k..'#track_links') and getXMLString(xml,k..'#track_links'); if type(links)=='string' and #links<=2048 then track.links=links end; if next(track) then a.news[#a.news].track=track end end
    end
    for i=0,35 do local k=root..'.area('..i..')'; local m=hasXMLProperty(xml,k..'#month') and getXMLInt(xml,k..'#month'); if not E.valid(m) then break end
        if m>=0 and m<=s.month then local row={month=m,values={}}; for _,n in ipairs(LELiveMarket.keys(s.goods)) do local v=hasXMLProperty(xml,k..'#'..n) and getXMLFloat(xml,k..'#'..n); if E.valid(v) and v>=0 and v<=1e7 then row.values[n]=v end end; a.areas[#a.areas+1]=row end
    end
    return a
end
function D.write(xml,a)
    if not a then return end; local root='livingEconomy.ui'; setXMLInt(xml,root..'#lastMonth',a.lastMonth)
    for i,v in ipairs(a.news) do local k=root..'.news('..(i-1)..')'; setXMLInt(xml,k..'#month',v.month); setXMLInt(xml,k..'#firstMonth',v.firstMonth or v.month); setXMLString(xml,k..'#name',v.name); setXMLString(xml,k..'#kind',v.kind); setXMLString(xml,k..'#message',v.message); if v.kind=='analysis' then setXMLBool(xml,k..'#read',v.read==true) end; for _,f in ipairs(snapshotFields) do if v.facts and E.valid(v.facts[f]) then setXMLFloat(xml,k..'#fact_'..f,v.facts[f]) end end; if v.facts and v.facts.driverName then setXMLString(xml,k..'#fact_driverName',v.facts.driverName) end; for _,f in ipairs(trackFields) do if v.track and E.valid(v.track[f]) then setXMLFloat(xml,k..'#track_'..f,v.track[f]) end end; if v.track and v.track.links then setXMLString(xml,k..'#track_links',v.track.links) end end
    for i,v in ipairs(a.areas) do local k=root..'.area('..(i-1)..')'; setXMLInt(xml,k..'#month',v.month); for n,ha in pairs(v.values) do setXMLFloat(xml,k..'#'..n,ha) end end
end

-- Lightweight isolated checks run by the existing combined game test, no live writes.
function D.selftest()
    local s=E.new(10,735,false); s.enabled=true; s.worldEnabled=true; s.virtualEnabled=true; s.eventsEnabled=true; s.chainsEnabled=true; s.fieldArea=100
    local g=E.ensure(s,'WHEAT'); local flour=E.ensure(s,'FLOUR'); g.eventCode=4; g.eventSeverity=.25; g.eventUntil=14; g.virtualMonth=9; g.virtualUnmet=500; g.lastDesired=1000
    E.record(g,9,800); E.record(g,10,1000); E.record(flour,9,1000); E.record(flour,10,950)
    local a=D.new(); D.capture(s,a); local n; for _,v in ipairs(a.news) do if v.name=='WHEAT' then n=v end end
    assert(n and n.kind=='event' and n.facts.severity==.25 and n.facts.unmet==500)
    local article=D.article(n); assert((D.topic(n.message)=='demandUp' or D.topic(n.message)=='demandDown') and #article.why>30 and #article.impact>30)
    g.eventSeverity=.1; assert(n.facts.severity==.25); D.capture(s,a); assert(#a.areas==1)
    local leaders=D.leaders(s); assert(#leaders==2 and leaders[1].name=='WHEAT' and leaders[2].name=='FLOUR')
    local read={kind='analysis',name='WHEAT',message='Analyse: Ueberangebot moeglich',month=s.month}; a.news[#a.news+1]=read; assert(D.newsVisible(s,read,'all')); D.markRead(read); assert(not D.newsVisible(s,read,'all') and D.newsVisible(s,read,'history')); for _,entry in ipairs(D.currentNews(s,a)) do assert(entry~=read) end
    g.factor=1.2; local drivers=D.drivers(s,'FLOUR'); local hasWheat=false; for _,v in ipairs(drivers) do if v.name=='WHEAT' then assert(v.delta and v.delta>0); hasWheat=true end end; assert(hasWheat)
    local downstream=D.downstream(s,'WHEAT'); assert(#downstream>0)
    local old=D.article({name='WHEAT',kind='analysis',message='Analyse: Rohstoffkosten veraendert'}); assert(old.facts[1][2]==T('Nicht gespeichert (ältere Meldung)'))
    return 'publication facts, event priority, price movers, cost drivers, legacy news'
end

function D.trackingAudit()
    local s=E.new(4,1234,false); s.enabled=true; s.worldEnabled=true; s.virtualEnabled=true; s.balanceEnabled=true; s.eventsEnabled=true; s.forecastEnabled=true
    local g=E.ensure(s,'WHEAT'); g.farmStock=0; g.yieldYear=0; g.lastYield=1; g.eventCode=1; g.eventSeverity=.3; g.eventUntil=7; g.event2Code=4; g.event2Severity=.2; g.event2Until=7
    E.record(g,4,1000); assert(E.advance(s,5)); E.record(g,5,950)
    assert(#g.eventEffects==2); local effects={}; for _,v in ipairs(g.eventEffects) do effects[v.code]=v end
    assert(effects[1].productionDelta<0 and effects[4].productionDelta==0)
    local archive=D.new(); D.capture(s,archive); D.track(s,archive)
    local event; for _,n in ipairs(archive.news) do if n.kind=='event' and n.facts.eventCode==1 then event=n end end
    assert(event and event.track and math.abs(event.track.startPrice-1000)<.00001 and event.track.forecast6 and event.track.effect~=nil)
    local frozen=event.track.forecast6; local imp=D.impact(s,archive,event); assert(math.abs(imp.observed+5)<1e-8 and math.abs(imp.effect-effects[1].delta)<1e-8)
    assert(E.advance(s,6)); E.record(g,6,1020); D.capture(s,archive); D.track(s,archive); assert(event.track.forecast6==frozen)
    assert(E.advance(s,7)); E.record(g,7,1050); D.capture(s,archive); D.track(s,archive); assert(event.track.lastPrice==1050)
    for i=8,11 do assert(E.advance(s,i)); E.record(g,i,1100); D.capture(s,archive); D.track(s,archive) end
    assert(event.track.lastPrice==1050 and event.track.actual6==1100 and event.track.forecast6==frozen)
    local count,hit,err=D.forecastScore(archive); assert(count>=1 and hit>=0 and hit<=count and E.valid(err))
    return 'concurrent marginal effects; observed change separate; original forecast immutable; final reaction frozen; forecast scored'
end
