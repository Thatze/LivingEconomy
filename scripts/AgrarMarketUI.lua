-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2026 Living Economy contributors
local Locale=LEMarketLocale or {t=function(value) return value end,isGerman=function() return not g_languageShort or g_languageShort=="de" end,buyer=function(value) return value end}
local T=Locale.t
-- Native pause-menu page, custom chart/dashboard drawing. No simulation writes
-- except explicit settings actions delegated to existing console handlers.
LEAgrarMarketUI={}
local U,D,E,W,C=LEAgrarMarketUI,LEMarketUIData,LEMarketEngine,LEWorldMarket,LEMarketChart
local L=LELiveMarket
local tabs={T('Übersicht'),T('Warenmärkte'),T('Nachrichten'),T('Landwirtschaft'),T('Industrie'),T('Verträge'),T('Einstellungen')}
-- Palette is specified in display (sRGB) colors, matching the native price page.
-- GIANTS renders solid primitive colors in linear space (observed screenshot).
local colors={bg={34/255,34/255,34/255,1},panel={43/255,43/255,43/255,1},row={59/255,59/255,59/255,1},line={.39,.39,.39,1},white={.94,.94,.92,1},muted={.72,.72,.70,1},green={.68,.82,.29,1},lime={130/255,171/255,13/255,1},amber={.91,.73,.43,1},red={.93,.48,.45,1},blue={.65,.76,.87,1},black={.07,.08,.03,1}}
local function linear(v) return v<=.04045 and v/12.92 or ((v+.055)/1.055)^2.4 end
function U.fillColor(c) return {linear(c[1]),linear(c[2]),linear(c[3]),c[4]} end
local palette={{.84,.71,.37,1},{.65,.74,.45,1},{.71,.61,.47,1},{.81,.56,.23,1},{.9,.8,.29,1}}
local modDir=g_currentModDirectory
local unpackValues=table.unpack or unpack
local function report(tag,...)
    if LEMarketDiagnostics and LEMarketDiagnostics.log then LEMarketDiagnostics.log('UI_'..tag,...) else print('[LEMarket] UI_'..tag..' | '..table.concat({...},' | ')) end
end
local function col(c) return type(c)=='table' and c or colors[c or 'white'] end
local function text(x,y,size,str,c,bold)
    local a=col(c); setTextColor(unpackValues(a)); if setTextBold then setTextBold(bold==true) end
    if setTextAlignment and RenderText and RenderText.ALIGN_LEFT then setTextAlignment(RenderText.ALIGN_LEFT) end
    renderText(x,y,size,tostring(str or ''))
end
local function rect(x,y,w,h,c)
    local a=U.fillColor(col(c)); if w<=0 or h<=0 then return end
    if type(drawFilledRect)=='function' then drawFilledRect(x,y,w,h,unpackValues(a))
    else
        -- Draw horizontal strips using the renderer already exercised in the price chart.
        local n=math.max(1,math.ceil(h/.025)); for i=0,n-1 do drawLine2D(x,y+(i+.5)*h/n,x+w,y+(i+.5)*h/n,h/n,unpackValues(a)) end
    end
end
local function line(x1,y1,x2,y2,c,thickness) drawLine2D(x1,y1,x2,y2,thickness or .001,unpackValues(col(c))) end
local function clip(s,n)
    s=tostring(s or ''); if #s<=n then return s end
    if utf8 and utf8.offset then local q=utf8.offset(s,n-2); if q then return s:sub(1,q-1)..'…' end end
    local q=n-3; while q>1 and s:byte(q+1) and s:byte(q+1)>=128 and s:byte(q+1)<192 do q=q-1 end; return s:sub(1,q)..'...'
end
local function wrapped(width,str,size)
    local rows,cur={},''; for word in tostring(str or ''):gmatch('%S+') do local next=cur=='' and word or cur..' '..word; local tooWide
        if type(getTextWidth)=='function' then tooWide=getTextWidth(size,next)>width else tooWide=#next>math.floor(width/(size*.30)) end
        if tooWide and cur~='' then rows[#rows+1]=cur; cur=word else cur=next end
    end; if cur~='' then rows[#rows+1]=cur end
    return rows
end
local function paragraph(x,y,width,str,size,c,maxLines,bold)
    local rows=wrapped(width,str,size); local count=math.min(maxLines or 5,#rows)
    for i=1,count do text(x,y-(i-1)*size*1.38,size,rows[i],c,bold) end
    return y-count*size*1.38
end
-- Fit the full article in the native menu; choose the largest readable size.
local function articleBody(x,y,width,article)
    local sections={{nil,article.lead,true},{T('Hintergrund'),article.why,false},{T('Auswirkung auf den Markt'),article.impact,true},{T('Einschätzung der Redaktion'),article.outlook,false}}
    if article.today then sections[#sections+1]={T('Heutiger Ausblick & Vermarktung'),article.today,false} end
    local size=.014; local bottom=.185; local total
    repeat
        total=0; for _,section in ipairs(sections) do total=total+#wrapped(width,section[2],size)*size*1.36+(section[1] and .023 or 0) end
        if total<=y-bottom or size<=.0105 then break end; size=size-.0005
    until false
    for _,section in ipairs(sections) do
        if section[1] then text(x,y-.004,.013,section[1],'white',true); y=y-.023 end
        for _,row in ipairs(wrapped(width,section[2],size)) do if y<bottom then return end; text(x,y,size,row,section[3] and 'white' or 'muted',section[3]); y=y-size*1.36 end
    end
end
function U.new(manager) return {manager=manager,tab=1,selected='WHEAT',offset=0,newsPage=0,filter='all',industryOffset=0,range=12,showForecast=true,hits={},focus=1,searchMarket='',searchIndustry=''} end
local function fold(s) return (tostring(s or ''):lower():gsub('Ä','ä'):gsub('Ö','ö'):gsub('Ü','ü'):gsub('ä','ae'):gsub('ö','oe'):gsub('ü','ue'):gsub('ß','ss')) end
U.sortName=fold
function U.matchesSearch(query,...) local q=fold(query);if q=='' then return true end;for i=1,select('#',...)do if fold(select(i,...)):find(q,1,true)then return true end end;return false end
function U.filterNames(names,query) local a={}; local q=fold(query); for _,n in ipairs(names) do if q=='' or fold(D.title(n)):find(q,1,true) or fold(n):find(q,1,true) then a[#a+1]=n end end; return a end
-- Isolate menu action events while typing, like GIANTS TextInputElement.
-- Own context only; never revert someone else's context.
local searchContext='LE_AGRARMARKT_SEARCH'
function U.releaseSearch(u)
    if not u then return end
    u.searchFocus=nil; u.cursor=nil; u.anchor=nil; u.searchEndKey=nil; u.searchDialogToken=nil
    local hook=u.searchRawHook; u.searchRawHook=nil; if hook and hook.obj.keyEvent==hook.wrapper then hook.obj.keyEvent=hook.previous end
    local binding=u.searchBinding; u.searchBinding=nil
    if binding and binding:getContextName()==searchContext then
        binding:revertContext(true)
        local menu=g_inGameMenu; if menu and menu.disableInputForDuration then pcall(menu.disableInputForDuration,menu,200) end
        report('SEARCH_CONTEXT','released')
    end
end
local farmSearchFields={searchFarmStock=true,searchFarmFields=true,searchFarmCrops=true,searchFarmProfit=true,searchFarmAlerts=true}
function U.applySearch(u,field,value)
    if (field~='searchMarket' and field~='searchIndustry' and field~='searchContracts' and not farmSearchFields[field]) or type(value)~='string' then return false end
    value=value:gsub('[%c]',' '):sub(1,48)
    -- Do not keep a partial UTF-8 character at the byte limit.
    if #value==48 then local i=48; while i>1 and value:byte(i)>=128 and value:byte(i)<192 do i=i-1 end; local b=value:byte(i); local len=b>=240 and 4 or b>=224 and 3 or b>=192 and 2 or 1; if i+len-1>48 then value=value:sub(1,i-1) end end
    u[field]=value; if farmSearchFields[field] then u.farmOffset=0;u.designDrop=nil;u.designDropBounds=nil elseif field=='searchMarket' then u.offset=0 elseif field=='searchContracts' then u.contractPage=0;u.offerItem=nil;u.contractItem=nil else u.industryOffset=0 end
    u.manager.uiRevision=(u.manager.uiRevision or 0)+1
    return true
end
function U.beginSearch(u,field)
    U.releaseSearch(u)
    -- The base game owns focus, keyboard handling and input contexts here.
    -- In 0.3.4 the custom context was active but the frame received no text.
    local native=TextInputDialog and type(TextInputDialog.show)=='function'
    local legacy=g_gui and type(g_gui.showTextInputDialog)=='function' and g_gui.guis and g_gui.guis.TextInputDialog
    if native or legacy then
        local token={}; u.searchDialogToken=token
        local function accepted(target,value,ok)
            if u.searchDialogToken~=token then return end
            -- Native releases differ in whether the target is supplied.
            if target~=u then if type(target)=='string' then ok=value; value=target elseif type(target)=='boolean' and type(value)=='string' then ok=target else return end end
            if type(value)=='boolean' and type(ok)=='string' then value,ok=ok,value end
            u.searchDialogToken=nil
            if ok~=false and type(value)=='string' then U.applySearch(u,field,value); report('SEARCH_DIALOG','accepted',field,'length='..#value) else report('SEARCH_DIALOG','cancelled',field) end
        end
        local title=field=='searchFarmFields' and (Locale.isGerman() and 'Feld oder Frucht suchen' or 'Search fields or crops') or farmSearchFields[field] and T('Ware suchen') or field=='searchMarket' and T('Ware suchen') or field=='searchContracts' and T('Vertrag suchen') or T('Produkt suchen')
        local ok,result
        if native then ok,result=pcall(TextInputDialog.show,accepted,u,u[field] or '',title)
        else ok,result=pcall(g_gui.showTextInputDialog,g_gui,{callback=accepted,target=u,defaultText=u[field] or '',text=title,dialogPrompt=title,imePrompt=title,maxCharacters=48}) end
        if ok and result~=false then report('SEARCH_DIALOG','opened',field); return true end
        u.searchDialogToken=nil; report('SEARCH_DIALOG','failed',tostring(result))
        -- No new input context after a partially failed native dialog.
        return false
    end
    local binding=g_inputBinding
    if binding and type(binding.getContextName)=='function' and type(binding.setContext)=='function' and type(binding.revertContext)=='function' then
        if binding:getContextName()==searchContext then return false end
        binding:setContext(searchContext,true,false)
        if binding:getContextName()~=searchContext then report('SEARCH_CONTEXT','unavailable'); return false end
        u.searchBinding=binding; report('SEARCH_CONTEXT','captured')
    elseif binding then report('SEARCH_CONTEXT','unavailable'); return false end
    u.searchFocus=field; u.cursor=#(u[field] or '')+1; u.anchor=nil
    if g_gui and type(g_gui.keyEvent)=='function' then
        local gui=g_gui; local previous=rawget(gui,'keyEvent'); local original=gui.keyEvent
        local wrapper=function(obj,unicode,sym,modifier,down,...)
            local frame=u.manager.marketFrame
            if u.searchFocus and Input and (not frame or (frame.leOpen and frame.visible)) and not (obj.getIsDialogVisible and obj:getIsDialogVisible()) then
                if sym==Input.KEY_return or sym==Input.KEY_KP_enter or sym==Input.KEY_esc then if not down then U.releaseSearch(u) end
                elseif down then U.searchKey(u,unicode,sym,Input,modifier) end
                return true
            end
            return original(obj,unicode,sym,modifier,down,...)
        end
        u.searchRawHook={obj=gui,previous=previous,wrapper=wrapper}; gui.keyEvent=wrapper; report('SEARCH_RAW','installed')
    end
    return true
end
local function prevChar(v,i) i=math.max(1,i-1); while i>1 and v:byte(i) and v:byte(i)>=128 and v:byte(i)<192 do i=i-1 end; return i end
local function nextChar(v,i) i=math.min(#v+1,i+1); while i<=#v and v:byte(i)>=128 and v:byte(i)<192 do i=i+1 end; return i end
local function encode(cp)
    if type(cp)=='string' then return not cp:find('[%c]') and cp or nil end
    if type(cp)~='number' or cp<32 or cp>0x10ffff or (cp>=55296 and cp<=57343) then return nil end
    if cp<128 then return string.char(cp) elseif cp<2048 then return string.char(192+math.floor(cp/64),128+cp%64) elseif cp<65536 then return string.char(224+math.floor(cp/4096),128+math.floor(cp/64)%64,128+cp%64) end
    return string.char(240+math.floor(cp/262144),128+math.floor(cp/4096)%64,128+math.floor(cp/64)%64,128+cp%64)
end
function U.searchKey(u,unicode,sym,keys,modifier)
    local field=u.searchFocus; if not field then return false end
    local function key(name) return keys[name]~=nil and sym==keys[name] end
    if key('KEY_return') or key('KEY_esc') or key('KEY_KP_enter') then U.releaseSearch(u); return true end
    local v=u[field] or ''; local pos=math.min(#v+1,u.cursor or #v+1)
    local function mod(name) local mask=keys[name]; return type(mask)=='number' and mask>0 and type(modifier)=='number' and math.floor(modifier/mask)%2==1 end
    local ctrl=mod('MOD_LCTRL') or mod('MOD_RCTRL') or mod('MOD_CTRL'); local shift=mod('MOD_LSHIFT') or mod('MOD_RSHIFT') or mod('MOD_SHIFT')
    if ctrl and (key('KEY_a') or unicode==1) then u.anchor=1; u.cursor=#v+1; return true end
    if key('KEY_left') or key('KEY_right') or key('KEY_home') or key('KEY_end') then
        local from=pos; if key('KEY_home') then pos=1 elseif key('KEY_end') then pos=#v+1 elseif key('KEY_left') then pos=prevChar(v,pos) else pos=nextChar(v,pos) end
        if shift then u.anchor=u.anchor or from else u.anchor=nil end; u.cursor=pos; return true
    end
    local left,right=math.min(pos,u.anchor or pos),math.max(pos,u.anchor or pos)
    if key('KEY_backspace') or key('KEY_delete') then
        if left==right then if key('KEY_backspace') then left=prevChar(v,pos) else right=nextChar(v,pos) end end
        v=v:sub(1,left-1)..v:sub(right); pos=left
    elseif not ctrl or (key('KEY_v') and type(localGetClipboard)=='function') then
        local add=ctrl and localGetClipboard() or encode(unicode); if type(add)=='string' then add=add:gsub('[%c]',' ') else add=nil end; if not add or #add==0 or #v-(right-left)+#add>48 then return true end
        v=v:sub(1,left-1)..add..v:sub(right); pos=left+#add
    else return true end
    u[field]=v; u.cursor=pos; u.anchor=nil; if field=='searchMarket' then u.offset=0 elseif field=='searchContracts' then u.contractPage=0;u.offerItem=nil;u.contractItem=nil else u.industryOffset=0 end; return true
end
local function searchBox(u,field,x,y,w)
    local v=u[field] or ''; local shown=v=='' and T('Suchen ...') or v
    if u.searchFocus==field then local pos=u.cursor or #v+1; shown=v:sub(1,pos-1)..'|'..v:sub(pos) end
    U.button(u,x,y,w-.041,.033,shown,function() U.beginSearch(u,field) end,false)
    if u.searchFocus==field then
        line(x,y,x+w-.041,y,'green',.002)
        if u.anchor and u.cursor and u.anchor~=u.cursor then text(x+.008,y+.024,.009,T('Text markiert'),'muted') end
    end
    U.button(u,x+w-.036,y,.036,.033,'X',function() u[field]=''; U.releaseSearch(u); if field=='searchMarket' then u.offset=0 elseif field=='searchContracts' then u.contractPage=0;u.offerItem=nil;u.contractItem=nil else u.industryOffset=0 end end,false)
end
function U.button(u,x,y,w,h,label,callback,active,baseColor)
    local idx=#u.hits+1; rect(x,y,w,h,active and 'lime' or (baseColor or 'row')); if u.focus==idx then line(x,y,x+w,y,'green',.002) end
    local size=.014
    local caption=clip(label,math.max(5,math.floor(w/.0067)))
    if not Locale.isGerman() and type(getTextWidth)=='function' then
        caption=tostring(label or '')
        if setTextBold then setTextBold(true) end
        while size>.0105 and getTextWidth(size,caption)>w-.014 do size=math.max(.0105,size-.0005) end
        if getTextWidth(size,caption)>w-.014 then
            local n=#caption; repeat n=n-1 until n<=4 or getTextWidth(size,clip(caption,n))<=w-.014
            caption=clip(caption,math.max(4,n))
        end
    end
    text(x+.008,y+h*.32,size,caption,active and 'black' or 'white',true)
    u.hits[idx]={x=x,y=y,w=w,h=h,action=callback}; if setTextBold then setTextBold(false) end; return idx
end
function U.click(u,x,y)
    for i=#u.hits,1,-1 do local h=u.hits[i]; if x>=h.x and x<=h.x+h.w and y>=h.y and y<=h.y+h.h then u.focus=i; U.releaseSearch(u); h.action(); if u.manager then u.manager.uiRevision=(u.manager.uiRevision or 0)+1 end; return true end end; U.releaseSearch(u); return false
end
function U.select(u,name) u.watchOnly=false;u.selected=name; u.tab=2; u.offset=0; u.marketListInitialised=true; u.readDetail=nil; u.searchMarket=''; U.releaseSearch(u); for i,n in ipairs(D.names(u.manager.state)) do if n==name then u.offset=math.floor((i-1)/10)*10; break end end; u.focus=2 end
local function direction(f,price) if not f or not price or price<=0 then return '–',nil end; local p=(f[#f].price/price-1)*100; return math.abs(p)<3 and T('Stabil') or p>0 and T('Steigend') or T('Fallend'),p end
function U.currentChange(g,month,p)
    if not E.valid(p) or p<=0 then return nil end
    for i=#(g.history or {}),1,-1 do local h=g.history[i];if h.month==month-1 and E.valid(h.price) and h.price>0 then return (p/h.price-1)*100 end end
end
function U.stockStatus(stock,target,safety)
    if stock<safety then return T('Kritische Reserve'),'red' end
    if stock<target*.85 then return T('Angespannt'),'amber' end
    if stock>target*1.25 then return T('Überschuss'),'green' end
    return T('Ausgeglichen'),'green'
end
local function changeColor(v) return not E.valid(v) and 'muted' or v>=.05 and 'green' or v<=-.05 and 'red' or 'muted' end
local function number(v,d,suffix) return D.num(v,d)..(E.valid(v) and (suffix or '') or '') end
local function metric(x,y,w,label,value,c,sub,subColor)
    rect(x,y,w,.103,'panel')
    local function fit(str,size,bold)
        if Locale.isGerman() or type(getTextWidth)~='function' then return size,str end
        str=tostring(str or ''); if setTextBold then setTextBold(bold==true) end
        while size>.0105 and getTextWidth(size,str)>w-.024 do size=math.max(.0105,size-.0005) end
        if getTextWidth(size,str)>w-.024 then
            local n=#str; repeat n=n-1 until n<=4 or getTextWidth(size,clip(str,n))<=w-.024
            str=clip(str,math.max(4,n))
        end
        return size,str
    end
    local ls,lt=fit(label,.013,false);text(x+.012,y+.078,ls,lt,'muted')
    local vs,vt=fit(value,.025,true);text(x+.012,y+.036,vs,vt,c or 'white',true)
    if sub then local ss,st=fit(sub,.011,false);text(x+.012,y+.013,ss,st,subColor or 'muted') end
end
local function heading(x,y,title,sub)
    text(x,y,.023,title,'white',true); if sub then text(x,y-.025,.013,sub,'muted') end
end
local function pairsLine(x,y,label,value,c)
    text(x,y,.014,label,'muted'); text(x+.20,y,.014,value,c or 'white',true)
end
local function plot(x,y,w,h,graph,s,range)
    if not graph then text(x+.02,y+h*.5,.016,T('Noch keine historischen Messwerte verfügbar.'),'muted'); return end
    local futureStep=math.max(3,math.ceil((graph.last-s.month)/3))
    local historyStep=math.max(1,math.ceil(range/(graph.last-s.month>6 and 3 or 5)))
    local l,r,b,t=x+.049,x+w-.012,y+.042,y+h-.025; local width,height=r-l,t-b
    local function px(m) return l+(m-graph.first)/math.max(1,graph.last-graph.first)*width end
    local function py(v) return b+(v-graph.low)/(graph.high-graph.low)*height end
    for i=0,4 do local yy=b+i*height/4; line(l,yy,r,yy,{.65,.68,.65,.25},.0007); text(x+.005,yy-.004,.011,Locale.money(graph.low+(graph.high-graph.low)*i/4,0,false),'muted') end
    for m=graph.first,graph.last do
        local xx=px(m); line(xx,b,xx,t,{.65,.68,.65,.13},.0006)
        if m==s.month or m==graph.last or (m<s.month and (s.month-m)%historyStep==0) or (m>s.month and (m-s.month)%futureStep==0) then
            text(xx-.012,b-.025,.011,m==s.month and T('Heute') or m>s.month and '+'..(m-s.month)..T(' M.') or D.months[m%12+1],'muted')
        end
    end
    local prev
    for _,q in ipairs(graph.points) do local xx,yy=px(q.month),py(q.price); if prev and q.month==prev.month+1 then line(px(prev.month),py(prev.price),xx,yy,'green',.002) end; line(xx-.002,yy,xx+.002,yy,'green',.003); prev=q end
    if graph.forecast then
        local a={month=s.month,price=graph.currentPrice,low=graph.currentPrice,high=graph.currentPrice}; local anchor=a
        for _,q in ipairs(graph.forecast) do local x1,x2=px(a.month),px(q.month); local n=math.max(12,math.min(80,math.ceil((x2-x1)/.0015))); local thick=(x2-x1)/n*1.08*(g_screenWidth or 1920)/(g_screenHeight or 1080)
            for k=0,n-1 do local u=(k+.5)/n; local xx=x1+(x2-x1)*u; line(xx,py(a.low+(q.low-a.low)*u),xx,py(a.high+(q.high-a.high)*u),{.91,.70,.34,.19},thick) end; a=q end
        a=anchor; for _,q in ipairs(graph.forecast) do for k=0,7,2 do local z1,z2=k/8,(k+1)/8; line(px(a.month)+(px(q.month)-px(a.month))*z1,py(a.price)+(py(q.price)-py(a.price))*z1,px(a.month)+(px(q.month)-px(a.month))*z2,py(a.price)+(py(q.price)-py(a.price))*z2,'amber',.002) end; a=q end
        for i=0,15,2 do line(px(s.month),b+i*height/16,px(s.month),b+(i+1)*height/16,{.8,.8,.8,.6}) end
        if prev and prev.month==s.month then line(px(s.month),py(prev.price),px(s.month),py(graph.currentPrice),'green',.001) end
        line(px(s.month)-.003,py(graph.currentPrice),px(s.month)+.003,py(graph.currentPrice),'green',.004)
    end
    text(l,y+.003,.0105,graph.forecast and T('Historie (grün)  ·  Prognose (gelb)  ·  Modellband (keine Garantie)') or T('Historische Monatsstichproben · fehlende Daten bleiben Lücken'),'muted')
end
U.plot=plot
local function refreshCache(u)
    local rev=u.manager.uiRevision or 0
    if u.revision~=rev then u.revision=rev; u.prices={}; u.forecasts={}; u.names=D.names(u.manager.state) end
end
local function quote(u,n)
    refreshCache(u); if u.prices[n]==nil then u.prices[n]=u.manager:quote(n) or false end
    return u.prices[n] or nil
end
local function forecastFor(u,n,p,horizon)
    refreshCache(u); local k=n..':'..(horizon or 6); if u.forecasts[k]==nil then u.forecasts[k]=W.forecast(u.manager.state,n,p,horizon,u.manager.asyncForecast) or false end; return u.forecasts[k] or nil
end
local function newsLabel(k) return k=='event' and T('Bestätigtes Ereignis') or k=='rumor' and T('Gerücht · unsicher') or T('Marktanalyse') end
local function newsColor(k) return k=='event' and 'red' or k=='rumor' and 'blue' or 'amber' end
local function stateOf(s,names)
    local sum,count,unmet=0,0,false
    for _,n in ipairs(names) do local g=s.goods[n]; if g and (not s.activeNames or s.activeNames[n]) then sum=sum+E.pressure(g); count=count+1; if g.virtualMonth==s.month-1 and g.virtualUnmet>1 then unmet=true end end end
    if count==0 then return T('Keine Daten'),'muted' end
    if not s.balanceEnabled then return T('Modul aus'),'muted' end
    if unmet then return T('Knappheit'),'red' end
    local p=sum/count; return p>1.07 and T('Angespannt') or p<.93 and T('Überangebot') or T('Stabil'),p>1.07 and 'amber' or p<.93 and 'blue' or 'green'
end
function U.overview(u,s)
    heading(.105,.725,T('Regionale Wirtschaftslage'),T('Stand: ')..D.date(s.month)..'  ·  Living Economy')
    local sectors={{T('Getreide'),{'WHEAT','BARLEY','OAT','MAIZE'}},{T('Milch'),{'MILK','BUFFALOMILK','GOATMILK'}},{T('Ölsaaten'),{'CANOLA','SUNFLOWER'}},{T('Lebensmittel'),{'FLOUR','BREAD','CHEESE','CAKE'}}}
    for i,v in ipairs(sectors) do local status,c=stateOf(s,v[2]); metric(.105+(i-1)*.20,.563,.19,v[1],status,c) end
    heading(.105,.515,T('Marktentwicklung'),T('Änderung der Monatsstichprobe · keine Prognose'))
    local a=D.leaders(s); local up,down={},{}; for _,r in ipairs(a) do if r.change>0 then up[#up+1]=r elseif r.change<0 then down[#down+1]=r end end
    text(.105,.455,.014,T('GEWINNER'),'green',true); text(.31,.455,.014,T('VERLIERER'),'red',true)
    for k=1,5 do for j,list in ipairs({up,down}) do local r; if j==1 then r=list[k] else r=list[#list-k+1] end; local x=.105+(j-1)*.205; local y=.408-(k-1)*.044
        if r then U.button(u,x,y,.195,.037,clip(D.title(r.name),14),function() U.select(u,r.name) end,false); text(x+.12,y+.012,.013,string.format('%+.1f %%',r.change),changeColor(r.change),true) end
    end end
    if #up==0 then text(.105,.41,.013,T('Keine Daten'),'muted') end; if #down==0 then text(.31,.41,.013,T('Keine Daten'),'muted') end
    U.button(u,.105,.13,.20,.035,T('Warenmärkte öffnen'),function() u.tab=2;u.watchOnly=false end,false);local watches=0;for _,g in pairs(s.goods) do if g.watch==1 then watches=watches+1 end end;U.button(u,.315,.13,.18,.035,T('Beobachten (')..watches..')',function() u.tab=2;u.watchOnly=true;u.searchMarket='';u.offset=0 end,false)
    line(.51,.135,.51,.51,'line',.0007)
    heading(.525,.515,T('Aktuelle Schlagzeilen'),T('Wichtigste Meldungen zuerst'))
    local src=D.currentNews(s,u.manager.uiArchive); if u.watchHeadlines then local a={};for _,n in ipairs(src) do if s.goods[n.name] and s.goods[n.name].watch==1 then a[#a+1]=n end end;src=a end;U.button(u,.758,.48,.137,.027,u.watchHeadlines and T('Nur beobachtet') or T('Alle Waren'),function() u.watchHeadlines=not u.watchHeadlines end,u.watchHeadlines);local count=0; for i=1,math.min(3,#src) do local n=src[i]; count=count+1; local y=.394-(count-1)*.077; rect(.525,y,.37,.069,'panel'); rect(.525,y,.003,.069,newsColor(n.kind)); text(.535,y+.046,.011,newsLabel(n.kind)..' · '..D.date(n.month),newsColor(n.kind)); U.button(u,.535,y+.005,.35,.035,D.headline(n),function() u.tab=3; u.filter='active'; u.newsSelected=n; u.newsPage=0; u.newsDetail='article'; D.markRead(n); u.readDetail=n.read and n or nil end,false) end
    if count==0 then text(.525,.41,.015,T('Keine aktuellen ungelesenen Meldungen.'),'muted') end
    local scored,hits,err=D.forecastScore(u.manager.uiArchive); text(.525,.19,.011,scored>0 and (T('Prognoseprüfung +6 M.: ')..hits..'/'..scored..T(' im Band · Abweichung ')..D.num(err,1)..' %') or T('Prognoseprüfung: noch keine abgeschlossenen 6-Monats-Prognosen.'),'muted')
    local resolved,confirmed,expected=D.rumorScore(s,u.manager.uiArchive); if resolved>0 then text(.525,.174,.011,T('Gerüchte (Archiv): ')..confirmed..'/'..resolved..T(' bestätigt · Erwartung ')..D.num(expected,1),'muted') end
    U.button(u,.525,.13,.20,.035,T('Alle Nachrichten'),function() u.tab=3; u.newsPage=0 end,false)
end
function U.markets(u,s)
    refreshCache(u); local names=U.filterNames(u.names,u.searchMarket); if u.watchOnly then local a={};for _,n in ipairs(names) do if s.goods[n].watch==1 then a[#a+1]=n end end;names=a end; heading(.105,.725,T('Warenmärkte'),u.watchOnly and T('Beobachtete Waren') or T('Ware auswählen')); searchBox(u,'searchMarket',.105,.653,.214); U.button(u,.105,.15,.214,.027,u.watchOnly and T('Alle Waren anzeigen') or T('Beobachtungsliste'),function() u.watchOnly=not u.watchOnly;u.offset=0 end,u.watchOnly);if #names==0 then text(.105,.61,.014,T('Keine Treffer'),'muted'); return end
    if not u.marketListInitialised then u.marketListInitialised=true; for i,n in ipairs(names) do if n==u.selected then u.offset=math.floor((i-1)/10)*10; break end end end
    local exists=false; for _,n in ipairs(names) do if n==u.selected then exists=true end end; if not exists then u.selected=names[1] end
    local maxOffset=math.max(0,#names-10); u.offset=math.max(0,math.min(u.offset,maxOffset))
    U.button(u,.105,.611,.103,.033,T('< Zurück'),function() u.offset=math.max(0,u.offset-10) end,false)
    U.button(u,.216,.611,.103,.033,T('Weiter >'),function() u.offset=math.min(maxOffset,u.offset+10) end,false)
    for i=u.offset+1,math.min(#names,u.offset+10) do local n=names[i]; U.button(u,.105,.568-(i-u.offset-1)*.043,.214,.038,D.title(n),function() u.selected=n end,n==u.selected,i%2==0 and 'row' or 'panel') end
    line(.33,.145,.33,.693,'line',.0007); text(.105,.125,.012,(T('Waren %d–%d von %d')):format(u.offset+1,math.min(#names,u.offset+10),#names),'muted')
    local n=u.selected; local g=s.goods[n]; local p=quote(u,n); local horizon=u.forecastHorizon or 6; local f=s.forecastEnabled and u.showForecast and forecastFor(u,n,p,horizon) or nil; local label,v=direction(f,p); local graph=C.layout(g.history,s.month,f,p,u.range); local currentChange=U.currentChange(g,s.month,p)
    heading(.342,.725,D.title(n),s.live and s.live.rows[n] and (T('Live · Intervall ')..(s.live.slot+1)..'/12') or (L.mode(s,n)=='migration' and T('Modellwechsel · nächster Monat') or T('Marktpreis und Fundamentaldaten')))
    U.button(u,.465,.687,.12,.032,g.watch==1 and T('Beobachtet') or T('Beobachten'),function() g.watch=g.watch==1 and 0 or 1 end,g.watch==1)
    U.button(u,.593,.687,.119,.032,u.planning and T('Zur Marktlage') or T('Planung'),function() u.planning=not u.planning;u.flowDetail=false end,u.planning)
    U.button(u,.72,.687,.175,.032,u.flowDetail and T('Zur Marktlage') or T('Warenbilanz öffnen'),function() u.flowDetail=not u.flowDetail;u.planning=false;if u.flowDetail and u.flowLive==nil and s.live and s.live.rows[n] then u.flowLive=true end end,u.flowDetail)
    metric(.342,.583,.265,T('Aktueller Marktpreis · ')..Locale.priceUnit(),Locale.money(p),'white',currentChange and string.format(T('%+.1f %% zur Vormonatsstichprobe'),currentChange) or T('Keine Vormonatsstichprobe'),changeColor(currentChange))
    metric(.619,.583,.276,T('Ausblick · ')..horizon..T(' Monate'),label,f and changeColor(v and math.abs(v)>=3 and v or 0) or 'muted',f and (Locale.moneyRange(f[#f].low,f[#f].high)..T(' (Modellband)')) or T('Keine Prognose'))
    if u.planning then U.planning(u,s,n,g,p,f,horizon);return end
    if u.flowDetail then
        local live=s.live and s.live.rows[n]
        if live then
            for i,v in ipairs({{'Live','flowLive'},{T('Monat'),'flowMonth'},{T('Lager'),'flowSupply'},{T('Verlauf'),'flowHistory'}}) do
                U.button(u,.342+(i-1)*.075,.54,.069,.033,v[1],function() u.flowLive=v[2]=='flowLive';u.flowSupply=v[2]=='flowSupply';u.flowHistory=v[2]=='flowHistory' end,(u.flowLive and v[2]=='flowLive') or (u.flowSupply and v[2]=='flowSupply') or (u.flowHistory and v[2]=='flowHistory') or (not u.flowLive and not u.flowSupply and not u.flowHistory and v[2]=='flowMonth'))
            end
        else
            U.button(u,.342,.54,.093,.033,T('Monatsbilanz'),function() u.flowHistory=false; u.flowSupply=false end,not u.flowHistory and not u.flowSupply)
            U.button(u,.442,.54,.093,.033,T('Lagerplanung'),function() u.flowSupply=true; u.flowHistory=false end,u.flowSupply==true)
            U.button(u,.542,.54,.093,.033,T('Verlauf'),function() u.flowHistory=true; u.flowSupply=false end,u.flowHistory==true)
        end
    else for i,r in ipairs({3,12,36}) do U.button(u,.342+(i-1)*.10,.54,.093,.033,r==36 and T('3 Jahre') or r..T(' Monate'),function() u.range=r; u.manager:chartRange(r) end,u.range==r) end end
    for i,h in ipairs({6,12,24}) do U.button(u,.65+(i-1)*.047,.54,.044,.033,'+'..h..T(' M'),function() u.forecastHorizon=h end,horizon==h and u.showForecast) end
    U.button(u,.794,.54,.101,.033,u.showForecast and T('Prognose an') or T('Prognose aus'),function() u.showForecast=not u.showForecast end,u.showForecast)
    if u.flowDetail then
        local settled=g.ledgerActive==1 and g.ledgerMonth==s.month-1 and W.ledgerApplies(s,n)
        rect(.342,.142,.553,.385,'panel')
        if u.flowLive and s.live and s.live.rows[n] then U.liveBalance(u,s,n);return end
        if u.flowSupply then
            if s.live and s.live.rows[n] then U.liveStorage(u,s,n,f);return end
            text(.354,.502,.015,T('Lagerplanung · letzte Monatsabrechnung'),'white',true)
            if not settled or g.tradeTargetLitres<=0 then paragraph(.354,.465,.52,T('Noch keine dynamische Lagerplanung verfügbar. Nur mengenbasierte Pilotwaren nach der nächsten Monatsabrechnung.'),.014,'muted',3); return end
            local stock,target,safety,cap=g.tradeStock,g.tradeTargetLitres,g.tradeSafety,g.tradeCapacityLitres
            local status=g.virtualUnmet>0 and T('Akuter Fehlbedarf') or stock<safety and T('Kritische Reserve') or stock<target*.85 and T('Angespannt') or stock>target*1.25 and T('Überschuss') or T('Ausgeglichen')
            local c=(g.virtualUnmet>0 or stock<safety) and 'red' or stock<target*.85 and 'amber' or 'green'
            text(.354,.468,.017,status,c,true); text(.66,.468,.014,D.num(stock/target*100,1)..T(' % des Ziels'),'white',true)
            rect(.354,.428,.52,.021,'row'); rect(.354,.428,.52*math.min(1,stock/cap),.021,c)
            for _,marker in ipairs({{safety,'red'},{target,'white'}}) do local x=.354+.52*marker[1]/cap; line(x,.424,x,.453,marker[2],.0018) end
            text(.354,.407,.011,T('Rot: Sicherheitsreserve · Weiß: Zielbestand · Balken: tatsächlicher Bestand'),'muted')
            local rows={{T('Handelsbestand'),stock},{T('Dynamischer Zielbestand'),target},{T('Sicherheitsreserve'),safety},{T('Kapazität'),cap},{T('Fehlmenge zum Ziel'),math.max(0,target-stock)},{T('Verbrauch / erwartet'),g.lastDesired,g.tradeExpectedUse},{T('Zusatzbestellung / erreicht'),g.tradeRestockOrder,g.tradeRestockFilled},{T('Geplanter Einkauf / Reduktion'),g.tradeProcurement,g.tradeReleasePlan},{T('Erwartetes KI-Lieferangebot +1 M.'),g.tradeExpectedDelivery},{T('KI-Hoflager / Kapazität'),g.farmStock,g.tradeFarmCapacity},{T('Handelsüberschuss über Ziel'),math.max(0,stock-target)},{T('KI-Angebot / nicht angenommen'),g.tradeOffer,math.max(0,g.tradeOffer-g.virtualSold)}}
            for i,r in ipairs(rows) do local y=.383-(i-1)*.018; text(.354,y,.012,r[1],'muted'); text(.625,y,.012,number(r[2],0,' l')..(r[3] and (' / '..number(r[3],0,' l')) or ''),'white',true) end
            local q=f and f[1] and f[1].flow; local tendency=q and (q.stock/math.max(1,q.target)>stock/target+.05 and T('Entspannung erwartet') or q.stock/math.max(1,q.target)<stock/target-.05 and T('Anspannung erwartet') or T('Ähnliches Niveau erwartet')) or T('Keine Prognose')
            text(.354,.171,.011,T('Reichweite ')..number(W.tradeCoverage(s,n),1,T(' M.'))..T(' · Ziel ')..number(target/math.max(1,g.tradeExpectedUse),1,T(' M.'))..' · '..tendency,'amber',true)
            text(.354,.149,.010,T('Zieldefizit ist kein Fehlbedarf. Erwartetes Angebot ist keine Lieferzusage.'),'muted'); return
        end
        if u.flowHistory then
            text(.354,.502,.015,T('Historische Warenströme · bis zu 36 Monatsbilanzen'),'white',true)
            local h=g.tradeHistory or {}; local headers={{.354,T('Monat')},{.455,T('Erzeugung')},{.545,T('Bedarf')},{.635,T('Gedeckt')},{.72,T('Fehlbedarf')},{.81,T('Handel / Ziel') }}
            if #h==0 then text(.354,.46,.014,T('Noch keine historischen Mengenbilanzen gespeichert.'),'muted'); return end
            local maxOffset=math.max(0,#h-10); local offset=math.max(0,math.min(maxOffset,u.flowOffset or 0));u.flowOffset=offset
            for _,v in ipairs(headers) do text(v[1],.468,.011,v[2],'muted',true) end
            for i=1,math.min(10,#h-offset) do
                local row=h[#h-offset-i+1]; local y=.438-(i-1)*.025
                text(.354,y,.011,D.date(row.month),'white'); for j,v in ipairs({row.harvest,row.desired,row.bought,row.unmet,row.stock}) do text(headers[j+1][1],y,.0105,D.num(v)..' l',j==4 and v>0 and 'red' or 'white'); if j==5 and row.target then text(headers[j+1][1],y-.011,.009,D.num(row.target)..T(' l Ziel'),'muted') end end
            end
            U.button(u,.354,.155,.14,.030,T('< Neuer'),function() u.flowOffset=math.max(0,offset-10) end,false)
            U.button(u,.50,.155,.14,.030,T('Älter >'),function() u.flowOffset=math.min(maxOffset,offset+10) end,false)
            text(.66,.165,.010,#h..T(' gespeicherte Monate'),'muted')
            text(.342,.114,.0105,T('Historische Abrechnungen, keine rückwirkend erzeugten Daten.'),'muted'); return
        end
        text(.354,.502,.015,T('Warenbilanz · letzter abgeschlossener Monat'),'white',true)
        if not settled then
            paragraph(.354,.466,.525,W.ledgerApplies(s,n) and T('Erste Mengenabrechnung steht aus. Einen Spielmonat abwarten.') or T('Für diese Ware existiert noch keine vollständige Mengenbilanz. Preis- und Industrieindizes sind weiterhin verfügbar.'),.014,'muted',4)
            return
        end
        local gap=math.max(0,g.lastDesired-g.virtualSold-g.tradePlayer-(g.directConsumerUsed or 0)-(g.directIndustryUsed or 0)); local drawn=math.max(0,g.virtualBought-g.virtualSold-g.tradePlayer-(g.directConsumerUsed or 0)-(g.directIndustryUsed or 0))
        local rows={{T('Handelslager zu Beginn'),g.tradeOpening},{T('KI-Angebot / geliefert'),g.tradeOffer,g.virtualSold},{T('Spieler: Handel / direkt'),g.tradePlayer,(g.directConsumerReceived or 0)+(g.directIndustryReceived or 0)},{T('Bedarf / tatsächlich gedeckt'),g.lastDesired,g.virtualBought},{T('Lieferdefizit / aus Lager gedeckt'),gap,drawn},{T('Ungedeckter Bedarf'),g.virtualUnmet},{T('Abfluss aus der Region'),g.tradeExport},{T('Handelslager am Ende'),g.tradeStock},{T('Hoflager / Erzeugung'),g.farmStock,g.lastHarvest}}
        for i,r in ipairs(rows) do
            local y=.475-(i-1)*.0205
            text(.354,y,.012,r[1],'muted'); text(.59,y,.012,number(r[2],0,' l')..(r[3]~=nil and (' / '..number(r[3],0,' l')) or ''),i==6 and g.virtualUnmet>0 and 'red' or i==5 and gap>0 and 'amber' or 'white',true)
        end
        text(.354,.290,.013,T('Bedarfsdeckung: ')..number(g.lastDesired>0 and g.virtualBought/g.lastDesired*100 or 100,1,' %')..T('  ·  Handelsvorrat: ')..number(W.tradeCoverage(s,n),1,T(' Monate'))..T('  ·  Versorgungsdruck ')..string.format('%+.1f %%',(g.tradePressure-1)*100),g.virtualUnmet>0 and 'red' or (gap>0 or g.tradePressure>1.02) and 'amber' or 'green',true)
        line(.354,.275,.883,.275,'line')
        text(.354,.255,.014,T('Erwartete Warenströme'),'white',true)
        text(.354,.235,.010,T('Je Horizont Szenario mit mittlerem Preis · keine garantierten Mengen'),'muted')
        local headers={{.354,T('Monat')},{.435,T('Erzeugung')},{.525,T('KI-Lieferung')},{.615,T('Bedarf')},{.705,T('Fehlbedarf')},{.79,T('Handelslager')}}
        for _,h in ipairs(headers) do text(h[1],.215,.010,h[2],'muted',true) end
        for i,h in ipairs(horizon==6 and {1,3,6} or {1,math.floor(horizon/2),horizon}) do local q=f and f[h] and f[h].flow; local y=.195-(i-1)*.019
            text(.354,y,.010,'+'..h..T(' M.'),'white'); if q then
                for j,v in ipairs({q.harvest,q.sold,q.desired,q.unmet,q.stock}) do text(headers[j+1][1],y,.010,D.num(v)..' l',j==4 and v>0 and 'red' or 'white') end
            else text(.435,y,.010,T('Keine Prognose'),'muted') end
        end
        text(.342,.114,.0105,W.perishable[n] and (T('Versorgungsäquivalent, kein Frischmilchlager · virtuelle Erzeugungskapazität ')..D.num(g.farmProductionFactor*100)..' %') or n=='SILAGE' and (T('Virtuelle Erzeugungskapazität ')..D.num(g.farmProductionFactor*100)..T(' % · keine echten Bestände')) or g.stageIntervals>0 and (s.liveEnabled and T('12 laufende Intervalle · abgeschlossene Monatsbilanz.') or T('Ernte: 12 interne Intervalle · Abrechnung zum Monatswechsel.')) or T('Virtuelle Regionalmengen; echte Hoflager werden nicht verändert.'),'muted')
        return
    end
    plot(.342,.335,.553,.20,graph,s,u.range)
    rect(.342,.142,.27,.181,'panel'); rect(.625,.142,.27,.181,'panel')
    text(.353,.298,.016,T('Marktlage'),'white',true); text(.636,.298,.016,T('Warenströme'),'white',true)
    local rows={{T('Angebot / Bedarf (Index)'),s.balanceEnabled and (D.num(g.supply*100)..' / '..D.num(g.demand*100)..' %') or T('Modul aus')},{T('Lagerindex'),s.balanceEnabled and number(g.stock*100,0,' %') or '–'},{T('Vorratsreichweite'),number(W.coverage(s,n),1,T(' Monate'))},{T('Virtuelle Anbaufläche'),number(D.area(s,n),2,' ha')},{T('Ernte'),W.harvestDistance(s,n)==0 and T('Fenster offen') or number(W.harvestDistance(s,n),0,T(' Monaten'))}}
    if g.ledgerActive==1 and W.ledgerApplies(s,n) then if g.virtualReferenceUsed>0 then rows[1]={T('Angebot / Bedarf (Ref.)'),D.num(g.tradeOffer/g.virtualReferenceUsed*100)..' / '..D.num(g.lastDesired/g.virtualReferenceUsed*100)..' %'} end; rows[2]={T('Handelslager'),number(g.tradeStock,0,' l')}; rows[3]={T('Handelsvorrat'),number(W.tradeCoverage(s,n),1,T(' Monate'))}; rows[6]={T('KI-Hoflager'),number(g.farmStock,0,' l')} end
    local live=s.live and s.live.rows[n]
    if live then rows={{T('Handel live'),number(math.min(live.plan.capacity,live.stock+live.pending),0,' l')},{T('Ziellager'),number(live.plan.target,0,' l')},{T('Sicherheitsreserve'),number(live.plan.safety,0,' l')},{T('Virtuelle Anbaufläche'),number(D.area(s,n),2,' ha')},{T('Ernte'),W.harvestDistance(s,n)==0 and T('Fenster offen') or number(W.harvestDistance(s,n),0,T(' M.'))},{T('KI-/Fabriklager live'),number(live.farm,0,' l')}} end
    for i,r in ipairs(rows) do text(.353,.272-(i-1)*.024,.012,r[1],'muted'); text(.50,.272-(i-1)*.024,.012,clip(r[2],21),'white',true) end
    local settled=s.virtualEnabled and s.balanceEnabled and g.virtualMonth==s.month-1 and g.virtualMonth>=0
    local data={{T('KI Verkauf / Einkauf'),settled and (D.num(g.virtualSold)..' / '..D.num(g.virtualBought)..' l') or '–'},{T('Hoflager / Fehlbedarf'),settled and g.worldMonth==s.month-1 and (D.num(g.farmStock)..' / '..D.num(g.virtualUnmet)..' l') or '–'},{T('Reale Verkäufe'),number(g.sold,0,' l')},{T('Verkaufswert · zum Marktpreis'),Locale.money(g.paid,2)},{T('Vormonat · real'),number(g.lastSold,0,' l')..' / '..Locale.money(g.lastPaid)}}
    if settled and g.ledgerActive==1 and W.ledgerApplies(s,n) then data[1]={T('KI-Lieferung / Käufe'),D.num(g.virtualSold)..' / '..D.num(g.virtualBought)..' l'}; data[2]={T('Bedarf / ungedeckt'),D.num(g.lastDesired)..' / '..D.num(g.virtualUnmet)..' l'}; data[3]={T('Defizit / Lagerentnahme'),D.num(math.max(0,g.lastDesired-g.virtualSold-g.tradePlayer-(g.directConsumerUsed or 0)-(g.directIndustryUsed or 0)))..' / '..D.num(math.max(0,g.virtualBought-g.virtualSold-g.tradePlayer-(g.directConsumerUsed or 0)-(g.directIndustryUsed or 0)))..' l'}; data[4]={T('Reale Verkäufe'),number(g.sold,0,' l')}; data[5]={T('Verkaufswert · zum Marktpreis'),Locale.money(g.paid,2)}; data[6]={T('Vormonat · real'),number(g.lastSold,0,' l')..' / '..Locale.money(g.lastPaid)} end
    if live then data={{T('Lieferung / Verbrauch live'),D.num(live.sold)..' / '..D.num(live.bought)..' l'},{T('Bedarf / ungedeckt live'),D.num(live.demandSoFar)..' / '..D.num(live.unmet)..' l'},{T('Erzeugung live'),D.num(live.produced)..' l'},{T('Reale Verkäufe'),number(g.sold,0,' l')},{T('Verkaufswert · zum Marktpreis'),Locale.money(g.paid,2)},{T('Spielerzufluss live'),number(live.player+live.pending,0,' l')}} end
    for i,r in ipairs(data) do text(.636,.272-(i-1)*.023,.011,r[1],'muted'); text(.755,.272-(i-1)*.023,.011,clip(r[2],25),'white',true) end
    local _,_,effect=C.salesLines(s,n,Locale.isGerman());if live then effect=T('Live-Abrechnung: ')..s.live.slot..T('/12 · Versorgung ')..string.format('%+.1f %%',(L.pressure(live)-1)*100) end; text(.342,.114,.011,clip(W.news(s,n,Locale.isGerman()),56),'amber'); if s.industryEnabled and g.industryMonth==s.month then text(.64,.114,.0105,T('Industrie: Nachfrage ')..string.format(T('%+.1f Pp.'),g.industryDemand*100)..T(' / Angebot ')..string.format(T('%+.1f Pp.'),g.industrySupply*100),'muted') else text(.64,.114,.0105,clip(effect,48),'muted') end
end
function U.liveBalance(u,s,n)
    local q=s.live.rows[n];local total=math.min(q.plan.capacity,q.stock+q.pending);local status,c=U.stockStatus(total,q.plan.target,q.plan.safety)
    text(.354,.502,.016,T('Laufende Warenbilanz · ')..s.live.slot..T('/12 abgerechnet'),'white',true)
    text(.354,.468,.014,status,c,true)
    rect(.354,.426,.52,.021,'row');rect(.354,.426,.52*math.min(1,total/q.plan.capacity),.021,c)
    for _,v in ipairs({{q.plan.safety,'red'},{q.plan.target,'white'}}) do local x=.354+.52*v[1]/q.plan.capacity;line(x,.422,x,.451,v[2],.0018) end
    text(.354,.406,.011,T('Sicherheitsreserve (rot) · Zielbestand (weiß) · inkl. erfasster Zuflüsse'),'muted')
    local rows={{T('Handel zu Monatsbeginn'),q.opening},{T('Handel bereits abgerechnet'),q.stock},{T('Spielerlieferungen / noch zu verrechnen'),q.player+q.pending,q.pending},{T('Erzeugung / KI- oder Fabriklager'),q.produced,q.farm},{T('KI-Lieferung / Angebot'),q.sold,q.offered},{T('Endverbrauch geplant bisher / gedeckt'),q.consumerPlanSoFar,q.consumed},{T('Industriebedarf bisher / verbraucht'),q.inputPlanSoFar,q.used},{T('Gesamtbedarf bisher / ungedeckt'),q.demandSoFar,q.unmet},{T('Zielbestand / Sicherheit'),q.plan.target,q.plan.safety},{T('Regionaler Abfluss'),q.exports}}
    for i,r in ipairs(rows) do local y=.38-(i-1)*.021;text(.354,y,.012,r[1],'muted');text(.646,y,.012,number(r[2],0,' l')..(r[3]~=nil and ' / '..number(r[3],0,' l') or ''),'white',true) end
    if s.live.forage and s.live.forage.alloc[n] then
        text(.354,.17,.011,T('Gemeinsame Grasernte · Zuteilung ')..D.num(s.live.forage.alloc[n]/math.max(1,s.live.forage.pool)*100,1)..T(' % · Monatsplan ')..number(q.harvest,0,' l'),'amber',true)
        text(.354,.15,.010,T('Gras, Heu und Silage teilen einen regionalen Erntepool (Modell).'),'muted')
    else
    text(.354,.15,.011,T('Je Intervall: Bedarf, Erzeugung und Lieferungen. Spielerzuflüsse wirken beim Erfassen.'),'muted')
    end
end
function U.liveStorage(u,s,n,f)
    local q=s.live.rows[n];local a=q.plan;local total=math.min(a.capacity,q.stock+q.pending)
    local status,c=U.stockStatus(total,a.target,a.safety)
    text(.354,.502,.015,T('Lagerplanung · aktueller Monat / Livebestand'),'white',true)
    text(.354,.468,.017,status,c,true);text(.66,.468,.014,D.num(total/a.target*100,1)..T(' % des Ziels'),'white',true)
    rect(.354,.428,.52,.021,'row');rect(.354,.428,.52*math.min(1,total/a.capacity),.021,c)
    for _,v in ipairs({{a.safety,'red'},{a.target,'white'}}) do local x=.354+.52*v[1]/a.capacity;line(x,.424,x,.453,v[2],.0018) end
    text(.354,.407,.011,T('Sicherheit (rot) · Ziel (weiß) · Bestand inkl. neuer Zuflüsse'),'muted')
    local rows={{T('Verfügbarer Handelsbestand (inkl. Zufluss)'),total},{T('Zielbestand / Sicherheit'),a.target,a.safety},{T('Kapazität'),a.capacity},{T('Fehlmenge zum Ziel'),math.max(0,a.target-total)},{T('Geplanter Monatsbedarf / noch offen'),q.desired,math.max(0,q.desired-q.demandSoFar)},{T('Zusatzbestellung (Monatsplan)'),a.restock},{T('Einkaufsplan / noch nicht erfüllt'),a.procurement,math.max(0,a.procurement-q.sold-q.player-q.pending-(q.directConsumerUsed or 0)-(q.directIndustryUsed or 0))},{q.manufactured and T('Modellproduktion (Monatsplan)') or T('Erwartetes Angebot nächster Monat'),a.expected},{T('Hof- oder Fabriklager / Kapazität'),q.farm,q.farmCap},{T('Direktvorrat: Verbraucher / Industrie'),(q.directConsumerStock or 0)+(q.directConsumerPending or 0),(q.directIndustryStock or 0)+(q.directIndustryPending or 0)}}
    for i,r in ipairs(rows) do local y=.383-(i-1)*.021;text(.354,y,.012,r[1],'muted');text(.646,y,.012,number(r[2],0,' l')..(r[3]~=nil and ' / '..number(r[3],0,' l') or ''),'white',true) end
    local nextFlow=f and f[1] and f[1].flow;local trend=nextFlow and (nextFlow.stock/math.max(1,nextFlow.target)>total/a.target+.05 and T('Entspannung erwartet') or nextFlow.stock/math.max(1,nextFlow.target)<total/a.target-.05 and T('Anspannung erwartet') or T('Ähnliches Niveau erwartet')) or T('Keine Prognose')
    text(.354,.171,.011,T('Reichweite ')..number(total/math.max(1,q.desired),1,T(' M.'))..' · '..trend..T(' (Monatsende)'),c,true)
    text(.354,.149,.010,T('Monatsplan bleibt bis zur nächsten Planung bestehen. Zieldefizit ist kein akuter Fehlbedarf.'),'muted')
end
function U.planning(u,s,n,g,p,f,horizon)
    rect(.342,.142,.553,.425,'panel');text(.354,.536,.017,T('Strategische Betriebsplanung'),'white',true)
    for i,h in ipairs({6,12,24}) do U.button(u,.354+(i-1)*.068,.49,.063,.029,'+'..h..T(' M'),function() u.forecastHorizon=h end,horizon==h) end
    text(.58,.50,.011,T('Szenario, keine Preis- oder Ertragsgarantie.'),'muted')
    local sowIn,harvestIn,calendarSource=L.planning(s,n,u.manager.nativePlanting);local y=.455
    if sowIn then
        text(.354,y,.014,calendarSource=='native-planting' and T('Nächste Aussaat (Spielkalender)') or T('Nächste Aussaat (Modellkalender)'),'muted');text(.64,y,.014,sowIn==0 and T('Jetzt') or D.date(s.month+sowIn),'white',true)
        text(.354,y-.028,.014,(W.multiCrop(s,n) and W.multiCrop(s,n).source=='native-harvest') and T('Erntefenster (Spielkalender)') or T('Ernte nach Aussaat (Modell)'),'muted');text(.64,y-.028,.014,D.date(s.month+harvestIn),'white',true)
        text(.354,y-.056,.011,T('Karte, Feldzustand und Wachstumsoptionen im LS-Kalender prüfen.'),'muted');y=y-.087
    else local d=W.harvestDistance(s,n);text(.354,y,.014,d and (T('Nächstes Erntefenster (Modell): ')..D.date(s.month+d)) or T('Kontinuierliche Erzeugung / Verarbeitung'),'white',true);y=y-.038 end
    if f and p and p>0 then
        local best=1;for i=2,#f do if f[i].price>f[best].price then best=i end end;local nowBest=p>=f[best].price
        text(.354,y,.013,T('Bestes Fenster für vorhandene Ware'),'muted');text(.64,y,.013,nowBest and (T('Heute · ')..Locale.money(p)) or (D.date(f[best].month)..' · '..Locale.money(f[best].price)),'green',true)
        y=y-.029
        local i=harvestIn or math.min(3,#f);local r=f[i]
        text(.354,y,.013,sowIn and T('Preis bei möglicher Ernte') or T('Preis in drei Monaten'),'muted');text(.64,y,.013,r and Locale.money(r.price) or T('Horizont erweitern'),'white',true)
        y=y-.025;if r then text(.354,y,.011,T('Modellband: ')..Locale.moneyRange(r.low,r.high)..Locale.volumeUnit(),'muted') end;y=y-.026
        if sowIn and r then local bestHarvest=i;for j=i+1,#f do if f[j].price>f[bestHarvest].price then bestHarvest=j end end;text(.354,y,.011,T('Bestes Fenster ab Ernte: ')..D.date(f[bestHarvest].month)..' · '..Locale.money(f[bestHarvest].price),'green');y=y-.023 end
        local hint=f[best].price>p*1.08 and T('Vorhandene Ware: Einlagern kann sich lohnen, falls Lagerkosten und Liquidität es erlauben.') or T('Vorhandene Ware: Aktueller Verkauf kann gegenüber Lagerung attraktiv sein.')
        paragraph(.354,y,.52,hint,.013,'amber',3);y=y-.046
    else text(.354,y,.013,T('Prognose einschalten, um Verkaufsfenster zu vergleichen.'),'muted');y=y-.037 end
    local current=L.publicGood(s,n);if W.pendingNews(s,current) then text(.354,y,.012,T('Offenes Gerücht · Klärung ')..D.date(current.rumorDue)..' · '..D.num(current.rumorProbability*100)..T(' % Eintrittschance'),'amber',true);y=y-.025 end
    text(.354,.166,.011,T('Keine automatische Aussaat, kein Kauf und kein Liefervertrag.'),'muted')
end
function U.industryQuantity(u,s,n,g,q,p,f,label,v)
    if not q or not q.manufactured then q=nil end
    local made=q and q.produced or g.quantityMade;local plan=q and q.outputPlan or g.quantityPlan;local cap=q and s.live.capacity[n] or g.quantityCapacity
    metric(.342,.583,.17,T('Marktpreis'),Locale.money(p),'white');metric(.521,.583,.18,T('Erzeugung · ')..(q and 'live' or T('Vormonat')),number(made,0,' l'),'white',number(plan,0,' l')..T(' geplant'));metric(.710,.583,.185,T('Ausblick · 6 Monate'),label,changeColor(v and math.abs(v)>=3 and v or 0),v and string.format('%+.1f %% (Median)',v) or nil)
    local progress=q and s.live.slot/12 or 1;local ratio=plan*progress>0 and made/(plan*progress)*100 or 0
    text(.342,.55,.013,T('Modellkapazität ')..number(cap,0,T(' l/M.'))..T(' · Planerfüllung bisher ')..(progress>0 and number(ratio,0,' %') or T('noch offen')),progress==0 and 'muted' or ratio<80 and 'amber' or 'green',true)
    text(.342,.52,.012,T('ROHSTOFF'),'muted',true);text(.595,.52,.012,T('BEDARF BISHER'),'muted',true);text(.75,.52,.012,T('VERBRAUCHT'),'muted',true);line(.342,.51,.895,.51,'line')
    local details=q and q.inputDetail or g.quantityDetails or {};local names=L.keys(details)
    if q then local count=0;for _,r in ipairs(s.live.routes) do if r.out==n then count=count+1 end end;text(.342,.305,.011,count..T(' aktive Rezeptwege · Bedarf und Verbrauch je Zutat, nicht je Rezept'),'muted') end
    if q and #names==0 then text(.342,.48,.013,T('Noch kein Intervall abgerechnet.'),'muted') end
    local max=math.max(0,#names-5);u.inputOffset=math.min(max,u.inputOffset or 0)
    for i=u.inputOffset+1,math.min(#names,u.inputOffset+5) do local input=names[i];local d=details[input];local y=.469-(i-u.inputOffset-1)*.038;rect(.342,y,.553,.034,i%2==0 and 'row' or 'panel');U.button(u,.349,y+.002,.233,.03,D.title(input),function() U.select(u,input) end,false);text(.595,y+.011,.013,number(d.wanted,0,' l'));text(.75,y+.011,.013,number(d.used,0,' l'),d.used<d.wanted-.01 and 'amber' or 'green',true) end
    U.button(u,.342,.274,.13,.028,T('< Rohstoffe'),function() u.inputOffset=math.max(0,u.inputOffset-5) end,false);U.button(u,.48,.274,.13,.028,T('Rohstoffe >'),function() u.inputOffset=math.min(max,u.inputOffset+5) end,false)
    text(.342,.245,.011,(n=='MILK' or n=='GOATMILK' or n=='BUFFALOMILK' or n=='EGG') and T('Regionales Futtermodell · vereinfachte Ration, keine echten Stallbestände') or T('Virtuelle Mengen · Produktion nur bei verfügbaren Zutaten · keine Eingriffe in Spielerfabriken'),'muted')
    local out=D.downstream(s,n);text(.342,.218,.015,T('Weiterverarbeitung'),'white',true)
    for i=1,math.min(3,#out) do local k=out[i];U.button(u,.342+(i-1)*.184,.174,.175,.032,D.title(k),function() u.industryName=k;u.searchIndustry='';u.inputOffset=0 end,false) end
    if #out==0 then text(.342,.185,.013,T('Keine nachgelagerten Rezepte erkannt.'),'muted') end
    U.button(u,.665,.12,.23,.034,T('Warenmarkt öffnen'),function() U.select(u,n) end,false)
end
function U.news(u,s)
    heading(.105,.725,T('Agrarmarkt-Nachrichten'),T('Aktuell: laufende Ereignisse, offene Gerüchte und ungelesene Monatsanalysen'))
    local current=D.currentNews(s,u.manager.uiArchive); local filters={{'all',T('Alle')},{'event',T('Ereignisse')},{'analysis',T('Analysen')},{'rumor',T('Gerüchte')},{'active',T('Aktuell (')..#current..')'},{'history',T('Historie')}}
    for i,v in ipairs(filters) do U.button(u,.105+(i-1)*.13,.65,.12,.036,v[2],function() u.filter=v[1]; u.newsPage=0; u.newsSelected=nil; u.readDetail=nil end,u.filter==v[1]) end
    local a={}; local src=u.manager.uiArchive.news; if u.filter=='active' then a=current else for i=#src,1,-1 do local v=src[i]; if D.newsVisible(s,v,u.filter) then a[#a+1]=v end end end
    local per=7; local last=math.max(0,math.ceil(#a/per)-1); u.newsPage=math.max(0,math.min(last,u.newsPage)); local selectedIndex
    for i,n in ipairs(a) do if n==u.newsSelected then selectedIndex=i; break end end
    if selectedIndex and math.floor((selectedIndex-1)/per)~=u.newsPage then u.newsPage=math.floor((selectedIndex-1)/per) end
    if not selectedIndex and not (u.readDetail and u.readDetail==u.newsSelected) then u.newsSelected=a[u.newsPage*per+1] end
    text(.105,.615,.012,T('MELDUNGEN'),'muted',true); line(.105,.605,.365,.605,'line'); line(.382,.14,.382,.624,'line',.0007)
    for i=1,per do local n=a[u.newsPage*per+i]; if n then local y=.545-(i-1)*.058; local active=n==u.newsSelected
        U.button(u,.105,y,.26,.052,D.headline(n),function() u.newsSelected=n; u.newsDetail='article'; D.markRead(n); u.readDetail=n.read and n or nil end,active,i%2==0 and 'row' or 'panel')
        text(.114,y+.035,.010,newsLabel(n.kind)..' · '..D.date(n.month),active and 'black' or newsColor(n.kind))
        rect(.105,y,.0025,.052,newsColor(n.kind))
    end end
    U.button(u,.105,.12,.12,.035,T('< Neuer'),function() u.newsPage=math.max(0,u.newsPage-1); u.newsSelected=nil; u.readDetail=nil end,false); U.button(u,.235,.12,.13,.035,T('Älter >'),function() u.newsPage=math.min(last,u.newsPage+1); u.newsSelected=nil; u.readDetail=nil end,false); text(.105,.165,.011,(T('Seite %d / %d · %d Meldungen')):format(u.newsPage+1,last+1,#a),'muted')
    local n=u.newsSelected; if not n then text(.40,.55,.018,T('Keine Meldungen für diesen Filter.'),'muted'); return end
    local article=D.article(n); local x=.40; local width=.49
    local outcome=D.newsStatus(s,n); local tracking=D.impact(s,u.manager.uiArchive,n); local eventArticle=n.kind=='event' or n.kind=='rumor' or D.topic(n.message)=='expired' or D.topic(n.message)=='denied'
    if n.kind=='rumor' and (outcome=='confirmed' or outcome=='denied') then
        article.lead=(outcome=='confirmed' and T('Nachtrag: Die Vorwarnung hat sich bestätigt. ') or T('Nachtrag: Die Vorwarnung wurde widerlegt. '))..T('Der folgende Bericht dokumentiert die ursprüngliche Einschätzung.')
        article.outlook=outcome=='confirmed' and T('Die tatsächliche Marktreaktion und der aktuelle Ausblick stehen unter Preisausblick & Daten.') or T('Das angekündigte Ereignis ist ausgeblieben. Die übrigen Marktfaktoren können die Preise trotzdem verändern.')
    end
    if tracking.observed then article.outlook=article.outlook..(tracking.startKnown and T(' Seit Ereignisbeginn') or T(' Seit der ersten archivierten Meldung'))..T(' änderte sich der gemessene Marktpreis um ')..string.format('%+.1f %%',tracking.observed)..T('. Das ist die Gesamtbewegung, nicht allein die Wirkung des Ereignisses.') end
    if tracking.effect and eventArticle then
        local effectText=T('Der isolierte Modellvergleich der letzten erfassten Monatsabrechnung ergibt ')..string.format('%+.1f %%',tracking.effect)..T(' gegenüber einer Abrechnung ohne diese Störung.')
        article.impact=article.impact..' '..effectText
    elseif eventArticle and tracking.observed and outcome=='expired' then
        article.impact=article.impact..T(' Der isolierte Preiseffekt wurde für diese ältere Meldung nicht aufgezeichnet.')
    end
    if tracking.links and tracking.links~='' then local labels={}; for name in tracking.links:gmatch('[^,]+') do labels[#labels+1]=D.title(name); if #labels>=3 then break end end; article.impact=article.impact..T(' Mögliche Folgeprodukte: ')..table.concat(labels,', ')..'.' end
    local status=({active=T('Laufend'),pending=T('Offen'),confirmed=T('Bestätigt'),denied=T('Widerlegt'),expired=T('Beendet')})[D.newsStatus(s,n)]; text(x,.616,.012,newsLabel(n.kind)..' · '..D.date(n.month)..(status and ' · '..status or '')..(tracking.observed and (T(' · Gesamtpreis ')..string.format('%+.1f %%',tracking.observed)) or ''),newsColor(n.kind)); paragraph(x,.585,width,article.title,.020,'white',2,true)
    text(x,.532,.012,article.source,'amber',true)
    -- Two detail modes preserve readable article paragraphs on smaller screens.
    U.button(u,x,.482,.23,.032,T('Artikel'),function() u.newsDetail='article' end,u.newsDetail~='forecast')
    U.button(u,x+.245,.482,.245,.032,T('Preisausblick & Daten'),function() u.newsDetail='forecast' end,u.newsDetail=='forecast')
    local p=quote(u,n.name); local f=s.forecastEnabled and forecastFor(u,n.name,p) or nil
    if not eventArticle then article.today=D.analysisOutlook(s,n.name,f,p) end
    if u.newsDetail=='forecast' then
        if eventArticle then
            local function signed(v) return E.valid(v) and string.format('%+.1f %%',v) or T('Nicht aufgezeichnet') end
            local function measure(y,label,value,color) text(x,y,.012,label,'muted'); text(x+.29,y,.012,value,color or 'white',true) end
            text(x,.454,.015,T('Marktreaktion & historische Erwartung'),'white',true)
            measure(.429,tracking.startKnown and T('Gesamtpreis seit Ereignisbeginn') or T('Gesamtpreis seit erster Meldung'),signed(tracking.observed),changeColor(tracking.observed))
            measure(.405,tracking.effectMonth and (T('Isoliert · bis ')..D.date(tracking.effectMonth)) or T('Isolierter Effekt · letzte Abrechnung'),outcome=='denied' and T('Nicht eingetreten') or signed(tracking.effect),changeColor(tracking.effect))
            measure(.381,T('Ursprünglicher Ausblick +6 M.'),signed(tracking.forecast),changeColor(tracking.forecast))
            measure(.357,T('Abweichung Ist / Prognose +6 M.'),tracking.scored and signed(tracking.forecastError) or T('Noch nicht auswertbar'),'muted')
            text(x,.335,.011,tracking.peakEffect and (T('Stärkster isolierter Monat: ')..signed(tracking.peakEffect)..T(' · Monatswirkungen nicht addierbar.')) or T('Effekt: gleiche Abrechnung ohne dieses Ereignis; nicht addierbar.'),'muted')
            text(x,.311,.014,T('Warum kann sich der Preis anders entwickeln?'),'white',true)
            paragraph(x,.287,width,D.forecastExplanation(s,n.name,f,p),.012,'muted',3)
        else
            text(x,.454,.015,T('Daten zur Veröffentlichung'),'white',true)
            for i,fact in ipairs(article.facts) do if i<=3 then local yy=.429-(i-1)*.025; text(x,yy,.013,fact[1],'muted'); text(x+.245,yy,.013,fact[2],'white',true) end end
            line(x,.353,x+width,.353,'line',.0007); text(x,.334,.015,T('Warum kann sich der Preis anders entwickeln?'),'white',true)
            paragraph(x,.309,width,D.forecastExplanation(s,n.name,f,p),.013,'muted',7)
        end
    else
        articleBody(x,.455,width,article)
    end
    if u.newsDetail=='forecast' then
    rect(x,.163,width,.087,'panel'); text(x+.010,.231,.013,T('AKTUELLER MARKTAUSBLICK · heute'),'amber',true)
    if f and p and p>0 then text(x+.25,.231,.011,T('Modellband (+6 M.): ')..Locale.moneyRange(f[6].low,f[6].high),'muted'); for i,h in ipairs({1,3,6}) do local xx=x+.01+(i-1)*.162; local v=(f[h].price/p-1)*100; text(xx,.205,.012,'+'..h..T(' M. · ')..string.format('%+.1f %%',v),changeColor(v),true); text(xx,.182,.011,Locale.money(f[h].price),'white') end
    else text(x+.01,.192,.013,T('Keine aktuelle Prognose verfügbar.'),'muted') end
    elseif f and p and p>0 then local v=(f[6].price/p-1)*100; line(x,.172,x+width,.172,'line',.0007); text(x,.155,.012,T('Ab heute (+6 M.): ')..string.format('%+.1f %%',v)..T(' · Gesamtprognose, nicht Ereigniseffekt'),changeColor(v),true) end
    U.button(u,x,.12,.23,.033,T('Zum Warenmarkt'),function() U.select(u,n.name) end,false); text(x+.245,.13,.011,T('Erwartungen, keine Preisgarantie.'),'muted')
end
function U.farming(u,s)
    local rows,total,base=D.areaRows(s); heading(.105,.725,T('Regionale Landwirtschaft'),s.multiCrops and T('Modellverteilung · Feldmomentaufnahme und Fruchtrotation') or T('Virtuelle Flächenverteilung · keine Messung der tatsächlich bepflanzten Felder'))
    metric(.105,.583,.25,T('Erkannte Feldfläche'),number(s.fieldArea>0 and s.fieldArea or nil,2,' ha'),'white',T('Kartengrundlage')); metric(.372,.583,.25,T('Virtuell zugeteilt'),number(#rows>0 and total or nil,2,' ha'),'green'); metric(.639,.583,.256,s.multiCrops and T('Gras-/Restfläche') or T('Noch nicht modelliert'),number(base>0 and math.max(0,base-total) or nil,2,' ha'),'muted',base>0 and T('Bezugsfläche ')..D.num(base,2)..' ha' or T('Keine Kartenfläche'))
    if #rows==0 then text(.105,.52,.016,T('Virtuelle Landwirtschaft ist aus oder noch nicht verfügbar.'),'muted'); return end
    local denominator=math.max(total,base); local xx=.105; local width=.79
    for i,r in ipairs(rows) do local w=width*r.ha/denominator; rect(xx,.53,w,.032,palette[(i-1)%#palette+1]); xx=xx+w end; rect(xx,.53,math.max(0,.895-xx),.032,'line')
    text(.105,.492,.013,T('FRUCHT'),'muted',true); text(.33,.492,.013,T('FLÄCHE'),'muted',true); text(.45,.492,.013,T('ANTEIL'),'muted',true); text(.55,.492,.013,T('GRUNDERTRAG / HA'),'muted',true); text(.73,.492,.013,T('ERNTEPOTENZIAL'),'muted',true)
    local pageSize=4;local maxPage=math.max(0,math.ceil(#rows/pageSize)-1);u.farmPage=math.max(0,math.min(maxPage,u.farmPage or 0))
    if maxPage>0 then U.button(u,.105,.224,.095,.026,T('< Zurück'),function() u.farmPage=math.max(0,u.farmPage-1) end,false);U.button(u,.205,.224,.095,.026,T('Weiter >'),function() u.farmPage=math.min(maxPage,u.farmPage+1) end,false);text(.32,.23,.012,(T('Seite %d / %d')):format(u.farmPage+1,maxPage+1),'muted') end
    for i=u.farmPage*pageSize+1,math.min(#rows,(u.farmPage+1)*pageSize) do local r=rows[i];local y=.443-((i-1)%pageSize)*.045; rect(.105,y,.79,.04,'panel'); rect(.105,y,.005,.04,palette[(i-1)%#palette+1]); U.button(u,.118,y+.004,.20,.032,D.title(r.name),function() u.farmSelected=r.name end,u.farmSelected==r.name); text(.33,y+.013,.015,number(r.ha,2,' ha'),'white',true); text(.45,y+.013,.014,number(r.ha/denominator*100,1,' %')); text(.55,y+.013,.014,number(r.yield,0,' l')); text(.73,y+.013,.015,number(r.potential,0,' l')) end
    local a=u.manager.uiArchive.areas; u.farmSelected=u.farmSelected or rows[1].name
    local chosen; for _,r in ipairs(rows) do if r.name==u.farmSelected then chosen=r end end; chosen=chosen or rows[1]; u.farmSelected=chosen.name
    text(.105,.205,.016,D.title(chosen.name)..T(' · Flächenhistorie'),'white',true)
    local points,lo,hi={},nil,nil; for _,v in ipairs(a) do local ha=v.values[chosen.name]; if ha then points[#points+1]={month=v.month,ha=ha}; lo=lo and math.min(lo,ha) or ha; hi=hi and math.max(hi,ha) or ha end end
    if #points>1 then
        local first,last=points[1],points[#points]; local pad=math.max(.15,(hi-lo)*.15); lo=math.max(0,lo-pad); hi=hi+pad
        local prev; for _,v in ipairs(points) do local x=.13+(v.month-first.month)/math.max(1,last.month-first.month)*.37; local y=.145+(v.ha-lo)/(hi-lo)*.045; if prev and v.month==prev.month+1 then line(prev.x,prev.y,x,y,'green',.002) end; line(x-.0015,y,x+.0015,y,'green',.003); prev={x=x,y=y,month=v.month} end
        text(.105,.123,.010,D.date(first.month),'muted'); text(.42,.123,.010,D.date(last.month),'muted'); text(.55,.18,.015,string.format(T('%+.2f ha seit Beginn'),last.ha-first.ha),changeColor(last.ha-first.ha))
    else text(.105,.165,.014,T('Weitere Monatswerte werden automatisch gespeichert.'),'muted') end
    U.button(u,.72,.155,.175,.038,T('Warenmarkt öffnen'),function() U.select(u,chosen.name) end,false)
    text(.55,.125,.011,T('Erntepotenzial ohne Wetter und Krisen.'),'muted'); local h=W.harvestDistance(s,chosen.name); if h then text(.55,.204,.012,h==0 and T('Erntefenster: laufender Monat') or (T('Erntefenster in ')..h..T(' M.')),'amber') end
end
function U.industry(u,s)
    heading(.105,.725,T('Industrie & Produktionsketten'),T('Regionale Mengen und Rohstoffkosten'))
    local all={}; refreshCache(u); for _,n in ipairs(u.names) do if W.recipeMap(s,n) then all[#all+1]=n end end
    local names=U.filterNames(all,u.searchIndustry); searchBox(u,'searchIndustry',.105,.653,.214)
    if #names==0 then text(.105,.60,.015,T('Keine Treffer.'),'muted'); return end
    if not u.industryName then u.industryName=s.goods.FLOUR and 'FLOUR' or names[1]; for i,n in ipairs(names) do if n==u.industryName then u.industryOffset=math.floor((i-1)/10)*10; break end end end
    local found=false; for _,n in ipairs(names) do if n==u.industryName then found=true end end; if not found then u.industryName=names[1]; u.inputOffset=0 end
    local max=math.max(0,#names-10); u.industryOffset=math.max(0,math.min(max,u.industryOffset)); U.button(u,.105,.611,.103,.033,T('< Zurück'),function() u.industryOffset=math.max(0,u.industryOffset-10) end,false); U.button(u,.216,.611,.103,.033,T('Weiter >'),function() u.industryOffset=math.min(max,u.industryOffset+10) end,false)
    for i=u.industryOffset+1,math.min(#names,u.industryOffset+10) do local n=names[i]; U.button(u,.105,.568-(i-u.industryOffset-1)*.043,.214,.038,D.title(n),function() u.industryName=n; u.inputOffset=0 end,n==u.industryName,i%2==0 and 'row' or 'panel') end
    line(.33,.145,.33,.693,'line',.0007); text(.105,.125,.012,(T('Produkte %d–%d von %d')):format(u.industryOffset+1,math.min(#names,u.industryOffset+10),#names),'muted')
    local n=u.industryName; local g=s.goods[n]; local p=quote(u,n); local f=s.forecastEnabled and forecastFor(u,n,p) or nil; local label,v=direction(f,p)
    heading(.342,.725,D.title(n),L.mode(s,n)=='migration' and T('Übergangsmonat · bisheriges Modell') or (T('Produktanalyse · ')..Locale.priceUnit()))
    local q=s.live and s.live.rows[n]
    if (q and q.manufactured) or (g.quantityRef or 0)>0 and g.quantityMonth==s.month and s.liveEnabled then U.industryQuantity(u,s,n,g,q,p,f,label,v);return end
    metric(.342,.583,.17,T('Marktpreis'),Locale.money(p),'white'); metric(.521,.583,.18,T('Kosteneffekt'),s.chainsEnabled and string.format('%+.1f %%',(g.chainCost-1)*100) or T('Modul aus'),changeColor((g.chainCost-1)*100),T('Verzögert')); metric(.710,.583,.185,T('Ausblick · 6 Monate'),label,changeColor(v and math.abs(v)>=3 and v or 0),v and string.format('%+.1f %% (Median)',v) or nil)
    if s.industryEnabled and g.industryMonth==s.month and g.industryCapacity>0 then
        text(.342,.550,.013,T('Produktionsindex ')..D.num(g.industryActivity*100,0)..T(' %  ·  Rohstoffdeckung ')..D.num(g.industryAvailability*100,0)..T(' %  ·  Kapazität ')..D.num(g.industryCapacity*100,0)..' %','amber',true)
    else text(.342,.550,.014,L.mode(s,n)=='migration' and T('Mengenmodell wird zum Monatswechsel geprüft') or T('Nur Kostenmodell · keine aktive Mengenkette'),'white',true) end
    local inputs=D.drivers(s,n); local limit=math.max(0,#inputs-5); u.inputOffset=math.max(0,math.min(limit,u.inputOffset or 0))
    text(.342,.52,.011,T('ROHSTOFF'),'muted',true); text(.595,.52,.011,T('GEWICHT'),'muted',true); text(.733,.52,.011,T('MODELLIMPULS'),'muted',true); line(.342,.51,.895,.51,'line')
    for i=u.inputOffset+1,math.min(#inputs,u.inputOffset+5) do local r=inputs[i]; local y=.469-(i-u.inputOffset-1)*.038; rect(.342,y,.553,.034,i%2==0 and 'row' or 'panel'); U.button(u,.349,y+.002,.233,.030,D.title(r.name),function() if s.goods[r.name] and (not s.activeNames or s.activeNames[r.name]) then U.select(u,r.name) end end,false); text(.595,y+.011,.013,number(r.weight*100,1,' %')); text(.733,y+.011,.013,r.delta and string.format(T('%+.1f Pp.'),r.delta) or T('Keine Daten'),changeColor(r.delta),true) end
    U.button(u,.342,.274,.13,.028,T('< Rohstoffe'),function() u.inputOffset=math.max(0,u.inputOffset-5) end,false); U.button(u,.48,.274,.13,.028,T('Rohstoffe >'),function() u.inputOffset=math.min(limit,u.inputOffset+5) end,false)
    text(.342,.248,.011,T('Gewicht × Rohstoffabweichung; aktueller Zielimpuls, nicht realisierte Kostenänderung.'),'muted')
    if s.industryEnabled and g.industryMonth==s.month and g.industryCapacity>0 then text(.342,.235,.011,T('Angebotsimpuls ')..string.format(T('%+.1f Pp.'),g.industrySupply*100)..T(' · Auftragsindex ')..D.num(g.industryOrder*100,0)..' %','muted') end
    local out=D.downstream(s,n); text(.342,.218,.015,T('Weiterverarbeitung'),'white',true)
    if #out==0 then text(.342,.185,.013,T('Keine nachgelagerten Rezepte erkannt.'),'muted') else for i=1,math.min(3,#out) do local k=out[i]; U.button(u,.342+(i-1)*.184,.174,.175,.032,D.title(k),function() u.industryName=k; u.searchIndustry=''; u.industryOffset=0; for i,v in ipairs(all) do if v==k then u.industryOffset=math.floor((i-1)/10)*10; break end end; u.inputOffset=0 end,false) end; if #out>3 then text(.342,.152,.011,T('Weitere ')..(#out-3)..T(' Produkte über die Suche verfügbar.'),'muted') end end
    U.button(u,.665,.12,.23,.034,T('Warenmarkt öffnen'),function() U.select(u,n) end,false)
end
local settings={{'enabled',T('Dynamischer Markt'),T('Grundmodul · native Preise bei Aus'),'cmd'},{'balanceEnabled',T('Angebot und Nachfrage'),T('Regionale Lager- und Nachfrageindizes'),'balance'},{'virtualEnabled',T('Virtueller Handel'),T('Verkäufe und Einkäufe der Region'),'virtual'},{'worldEnabled',T('Virtuelle Landwirtschaft'),T('Ernten, Hoflager und Anbauflächen'),'world'},{'eventsEnabled',T('Wirtschaftskrisen'),T('Zufällige wirtschaftliche Ereignisse'),'world','events'},{'chainsEnabled',T('Produktionsketten'),T('Verzögerte Rohstoffkosteneffekte'),'world','chains'},{'forecastEnabled',T('Marktprognosen'),T('6, 12 oder 24 Monate im Warenmarkt'),'world','forecast'},{'salesImpactEnabled',T('Regionale Wirkung realer Verkäufe'),T('Erfasste Verkäufe fließen in die Warenbilanz'),'sales'},{'linksEnabled',T('Getreide-Substitution'),T('Ausweichen auf andere Getreidesorten'),'links'},{'industryEnabled',T('Industriepilot'),T('Verzögerte Aufträge und Auslastung (experimentell)'),'world','industry'},{'ledgerEnabled',T('Warenwirtschaft (Pilot)'),T('Handelslager in Litern, Fehlbedarf, Spielerlieferungen'),'world','ledger'},{'liveEnabled',T('Live-Mengenwirtschaft'),T('12 Spielzeitintervalle und Rezeptmengen'),'world','live'}}
function U.settings(u,s)
    heading(.105,.725,T('Living Economy – Einstellungen'),T('Änderungen werden mit dem Spielstand gespeichert. Alpha: nur Einzelspieler-Teststände.'))
    for i,v in ipairs(settings) do local y=.642-(i-1)*.041; rect(.105,y,.79,.041,'panel'); text(.118,y+.025,.016,v[2],'white',true); text(.118,y+.007,.012,v[3],'muted'); U.button(u,.755,y+.006,.13,.035,s[v[1]] and T('AKTIV') or T('AUS'),function() local m=u.manager; local nextMode=s[v[1]] and 'off' or 'on'; if v[5] then u.exportResult=m[v[4]](m,v[5],nextMode) else u.exportResult=m[v[4]](m,nextMode) end end,s[v[1]]) end
    text(.105,.128,.011,u.exportResult or T('Diagnosebericht lokal exportieren, ohne das Spiel zu verlassen.'),'muted'); U.button(u,.675,.115,.22,.034,T('Testbericht exportieren'),function() u.exportResult=u.manager:batchTest('report') end,false)
end
-- Separate contract search/filter state, independent of the market and industry tabs.
local contractCats={'all','crop','animal','intermediate','final','other'}
local contractCatLabels={all=T('Alle'),crop=T('Anbau'),animal=T('Tier/Futter'),intermediate=T('Zwischenprodukte'),final=T('Endprodukte'),other=T('Sonstige')}
local contractSorts={'gap','deadline','accept','name','value','premium','amount'}
local contractSortLabels={gap=T('Bedarf'),deadline=T('Lieferfrist'),accept=T('Annahmefrist'),name=T('Ware A–Z'),value=T('Auftragswert'),premium=T('Aufschlag'),amount=T('Menge')}
local contractStatuses={'all','active','completed','settled','expired','cancelled','historical','settling'}
local contractStatusLabels={all=T('Alle Status'),active=T('Offen'),completed=T('Abschlussbereit'),settled=T('Abgerechnet'),expired=T('Abgelaufen'),cancelled=T('Beendet'),historical=T('Alter Test'),settling=T('Prüfung nötig')}
local contractKindLabels={framework=Locale.isGerman() and 'Rahmenvertrag' or 'Framework contract',procurement=T('Beschaffung'),private=T('Privat/Gewerbe'),recurring=T('Ratenvertrag'),harvest=T('Erntevorkontrakt'),processing=T('Verarbeitung'),stock=T('Lagerauftrag'),emergency=T('Eilauftrag'),flex=T('Flexibel'),legacy=T('Altvertrag'),long=T('6 Monate'),annual=T('12 Monate')}
local sizeLabels={small=T('Klein'),medium=T('Mittel'),large=T('Groß'),farm=T('Hofgröße'),growth=T('Wachstum')}
local function contractLabel(C,c)
    local label=contractKindLabels[C.kind(c)] or T('Liefervertrag')
    if C.kind(c)=='emergency' then return label end
    if c.yieldTier and not c.offerId then return T('Ernte · ')..(sizeLabels[c.size] or '')..' / '..(c.yieldTier=='intensive' and T('Intensiv') or T('Basis')) end
    return c.size and sizeLabels[c.size] and (label..' · '..sizeLabels[c.size]) or label
end
local function cycle(list,current) for i,v in ipairs(list) do if v==current then return list[i%#list+1] end end;return list[1] end
local orderFilters={'all','harvest','procurement','private','emergency','recurring','framework','stockReady','farmReady','growth','large'}
local orderFilterLabels={framework=Locale.isGerman() and 'Rahmenverträge' or 'Framework contracts',all=T('Alle Aufträge'),harvest=T('Ernte'),procurement=T('Beschaffung'),private=T('Privat/Gewerbe'),emergency=T('Eilaufträge'),recurring=T('Ratenverträge'),stockReady=T('Aus Vorrat'),farmReady=T('Hof machbar'),growth=T('Wachstum'),large=T('Großaufträge')}
local receiverLabels={trade=T('Handelslager'),consumer=T('Direktverbrauch'),industry=T('Industriebestand')}
local feasibilityLabels={stock=T('Aus Vorrat'),farm=T('Hofpotenzial'),growth=T('Wachstum'),unknown=T('Erfüllbarkeit offen')}
-- Contract comparison prices are presentation-only. The original market
-- reference is retained for audits; it is not the current station quote.
local function comparisonMarket(c)
    if E.valid(c.currentMarket) and c.currentMarket>0 then return c.currentMarket end
    if not c.offerId and E.valid(c.market) and c.market>0 then return c.market end
end
local function contractWindow(c)
    local first,last=LEMarketContracts.start(c),c.deadline
    if first==last then return D.date(first) end
    if math.floor((first+2)/12)==math.floor((last+2)/12) then
        return D.months[first%12+1]..' – '..D.date(last)
    end
    return D.date(first)..' – '..D.date(last)
end
-- Explicit width budgets keep long mod-map station names and prices out
-- of the adjacent column. Font size is reduced only slightly, then clipped.
local function contractText(x,y,w,size,label,color,bold)
    local function width(v,sz)
        if type(getTextWidth)=='function' then return getTextWidth(sz,v) end
        return #v*sz*.34
    end
    label=tostring(label or '')
    if setTextBold then setTextBold(bold==true) end
    while size>.0105 and width(label,size)>w do size=math.max(.0105,size-.0005) end
    if width(label,size)>w then
        local n=#label
        repeat n=n-1 until n<=4 or width(clip(label,n),size)<=w
        label=clip(label,math.max(4,n))
    end
    text(x,y,size,label,color,bold)
end
local function orderFilter(c,f)
    if not f or f=='all' then return true end
    if f=='stockReady' then return c.feasibility=='stock' elseif f=='farmReady' then return c.feasibility=='farm' elseif f=='growth' then return c.feasibility=='growth' elseif f=='large' then return c.size=='large' or c.size=='growth' end
    return c.kind==f
end
function U.contractRows(s,source,query,category,sort,status,farm,filter)
    local out={};local C=LEMarketContracts;local q=fold(query)
    for i,c in ipairs(source) do
        if (not farm or c.farm==farm) and (not category or category=='all' or C.category(s,c.good)==category) and (not status or status=='all' or c.status==status) and orderFilter(c,filter) and (q=='' or fold(D.title(c.good)):find(q,1,true) or fold(c.good):find(q,1,true) or fold(c.station):find(q,1,true) or fold(c.buyer or ''):find(q,1,true) or fold(Locale.buyer(c.buyer,D.title) or ''):find(q,1,true)) then out[#out+1]={c=c,index=i} end
    end
    local function value(c)
        if sort=='deadline' then return -c.deadline elseif sort=='accept' then return -(c.acceptUntil or c.deadline) elseif sort=='value' then return c.amount*c.price elseif sort=='premium' then local p=comparisonMarket(c);if not p and c.status~='offer' and E.valid(c.market) and c.market>0 then p=c.market end;return p and c.price/p or 0 elseif sort=='amount' then return c.amount elseif sort=='name' then return 0 else return c.gap or 0 end
    end
    table.sort(out,function(a,b) local x,y=a.c,b.c;local v,w=value(x),value(y);if v~=w then return v>w end;local n,m=fold(D.title(x.good)),fold(D.title(y.good));if n~=m then return n<m end;if x.station~=y.station then return x.station<y.station end;return a.index<b.index end)
    return out
end
function U.contracts(u,s)
    local m=u.manager;local C=LEMarketContracts
    heading(.105,.725,T('Lieferverträge & Großaufträge'),T('Virtuelle Auftraggeber · feste Angebote · getrennte Warenströme'))
    if not m.contractOffers then return end
    local own=u.contractView=='own';local virtual=u.contractView=='virtual';local function reset() u.contractPage=0;u.contractItem=nil;u.offerItem=nil end
    U.button(u,.105,.647,.18,.036,T('Angebote'),function() u.contractView='offers';reset() end,not own and not virtual)
    U.button(u,.294,.647,.18,.036,T('Meine Verträge'),function() u.contractView='own';reset() end,own)
    U.button(u,.484,.647,.20,.036,T('Regional / KI'),function() u.contractView='virtual';reset() end,virtual)
    U.button(u,.695,.647,.20,.036,s.contractAuto==false and T('Freier Verkauf') or T('Automatik: An'),function() u.contractResult=m:contractCommand('toggle') end,s.contractAuto~=false)
    if virtual then
        text(.105,.595,.014,T('Virtuelle KI-Beschaffung · keine zusaetzlichen Warenbuchungen'),'muted')
        local plan=C.virtualPlan(s,s.live);local names={};for n in pairs(plan) do names[#names+1]=n end;table.sort(names)
        local pages=math.max(0,math.ceil(#names/7)-1);u.contractPage=math.max(0,math.min(u.contractPage or 0,pages));local off=u.contractPage*7
        for i=off+1,math.min(off+7,#names) do local n=names[i];local v=plan[n];local old=s.contractVirtual and s.contractVirtual[n];local y=.55-(i-off-1)*.051;rect(.105,y,.79,.045,'row');text(.115,y+.02,.014,D.title(n),'white');text(.37,y+.02,.012,D.num(v.delivered)..' / '..D.num(v.target)..' l','white');text(.68,y+.02,.011,old and (T('Erfüllt ')..old.success..T(' / offen ')..old.failed) or T('Noch keine Historie'),'muted') end
        U.button(u,.105,.17,.14,.032,T('< Zurück'),function()u.contractPage=math.max(0,u.contractPage-1)end,false);U.button(u,.255,.17,.14,.032,T('Weiter >'),function()u.contractPage=math.min(pages,u.contractPage+1)end,false);text(.42,.18,.012,T('Seite ')..(u.contractPage+1)..'/'..(pages+1),'muted');local b=s.contractBoard;if b then text(.105,.135,.011,T('Auftragsmarkt: KI uebernommen ')..b.taken..T(' · abgelaufen ')..b.expired,'muted') end;return
    end
    searchBox(u,'searchContracts',.105,.601,.292)
    U.button(u,.407,.601,.157,.033,contractCatLabels[u.contractCategory or 'all'],function() u.contractCategory=cycle(contractCats,u.contractCategory or 'all');reset() end,false)
    U.button(u,.574,.601,.153,.033,T('Sort.: ')..contractSortLabels[u.contractSort or 'gap'],function() u.contractSort=cycle(contractSorts,u.contractSort or 'gap');reset() end,false)
    if own then U.button(u,.737,.601,.158,.033,contractStatusLabels[u.contractStatus or 'all'],function() u.contractStatus=cycle(contractStatuses,u.contractStatus or 'all');reset() end,false) else U.button(u,.737,.601,.158,.033,orderFilterLabels[u.contractFilter or 'all'],function() u.contractFilter=cycle(orderFilters,u.contractFilter or 'all');reset() end,false) end
    local source=own and C.init(s) or m:contractOffers();local farm=own and m:contractFarm() or nil
    local list
    -- The public offer array is stable until a sale, acceptance or slot change.
    -- Avoid re-sorting up to 512 rows on every draw; own statuses are mutable.
    local cache=u.contractOfferListCache
    if not own and cache and cache.source==source and cache.query==u.searchContracts and cache.category==u.contractCategory and cache.sort==u.contractSort and cache.filter==u.contractFilter then list=cache.rows
    else
        list=U.contractRows(s,source,u.searchContracts,u.contractCategory,u.contractSort,own and u.contractStatus or nil,farm,not own and u.contractFilter or nil)
        if not own then u.contractOfferListCache={source=source,query=u.searchContracts,category=u.contractCategory,sort=u.contractSort,filter=u.contractFilter,rows=list} end
    end
    local pageSize=4;local maxPage=math.max(0,math.ceil(#list/pageSize)-1);u.contractPage=math.max(0,math.min(u.contractPage or 0,maxPage));local offset=u.contractPage*pageSize
    text(.105,.568,.012,T('WARE / AUFTRAGGEBER'),'muted',true);text(.49,.568,.012,T('MENGE / PREIS'),'muted',true);text(.70,.568,.012,own and T('LIEFERFENSTER / STATUS') or T('LIEFERFENSTER / ANNAHMEFRIST'),'muted',true)
    local selected=nil
    for i=offset+1,math.min(#list,offset+pageSize) do local entry=list[i];local c=entry.c;local y=.508-(i-offset-1)*.051
        local active=own and u.contractItem==c.id or (not own and u.offerItem and (c.offerId and u.offerItem.offerId==c.offerId or not c.offerId and u.offerItem.good==c.good and u.offerItem.station==c.station and C.kind(u.offerItem)==C.kind(c) and u.offerItem.size==c.size and u.offerItem.yieldTier==c.yieldTier and u.offerItem.amount==c.amount))
        if active then selected=c end
        rect(.105,y,.79,.047,i%2==0 and 'row' or 'panel');U.button(u,.11,y+.005,.35,.037,clip(D.title(c.good)..' · '..(Locale.buyer(c.buyer,D.title) or c.station),40),function() u.contractItem=own and c.id or nil;u.offerItem=not own and c or nil end,active)
        contractText(.49,y+.024,.201,.014,D.num(c.amount)..' l · '..Locale.money(c.price)..Locale.volumeUnit(),'white',true)
        local market=comparisonMarket(c)
        local delta=market and market>0 and (c.price/market-1)*100
        local comparison=market and (T('Markt aktuell: ')..Locale.money(market)..(delta and (' · '..(delta>=0 and '+' or '')..D.num(delta,1)..' %') or '')) or T('Markt aktuell: –')
        contractText(.49,y+.008,.201,.011,own and (D.num(c.delivered)..T(' l geliefert')) or comparison,'muted')
        contractText(.70,y+.025,.186,.011,contractWindow(c),'white')
        contractText(.70,y+.008,.186,.011,own and (c.status=='active' and s.month<C.start(c) and T('Noch nicht lieferbar') or (contractStatusLabels[c.status] or T('Status unbekannt'))) or (c.offerId and (T('Annahmefrist bis: ')..D.date(c.acceptUntil)) or contractLabel(C,c)),C.kind(c)=='emergency' and 'amber' or 'muted')
    end
    if #list==0 then text(.105,.50,.015,T('Keine passenden Verträge. Filter oder Suche ändern.'),'muted') end
    -- List, navigation, details and action bar occupy separate vertical bands.
    U.button(u,.105,.315,.14,.032,T('< Zurück'),function() u.contractPage=math.max(0,u.contractPage-1);u.offerItem=nil;u.contractItem=nil end,false)
    U.button(u,.255,.315,.14,.032,T('Weiter >'),function() u.contractPage=math.min(maxPage,u.contractPage+1);u.offerItem=nil;u.contractItem=nil end,false)
    text(.42,.326,.012,#list..T(' von ')..#source..T(' · Seite ')..(u.contractPage+1)..'/'..(maxPage+1),'muted')
    local c=selected
    if c then
        -- Two-column detail panel. Top .304, bottom .190; actions are below
        -- the panel (.145-.179) with a deliberate empty gap. No text overlays.
        rect(.105,.190,.79,.114,'panel')
        line(.505,.199,.505,.295,'line',.001)
        local function left(i,label,color,bold,size)
            contractText(.116,.282-(i-1)*.021,.377,size or .0115,label,color or 'muted',bold)
        end
        local function right(i,label,color,bold,size)
            contractText(.518,.282-(i-1)*.021,.365,size or .0115,label,color or 'muted',bold)
        end
        left(1,D.title(c.good)..' · '..(Locale.buyer(c.buyer,D.title) or c.station),'white',true,.014)
        left(2,contractLabel(C,c)..' · '..D.num(c.amount)..' l','white')
        left(3,T('Festwert: ')..Locale.money(c.amount*c.price/1000)..' · '..Locale.money(c.price)..Locale.volumeUnit(),'amber',true)
        left(4,T('Abgabe: ')..c.station,'white')
        left(5,T('Warenweg: ')..(c.channel=='wholesale' and T('Handelslager / Weiterhandel') or receiverLabels[c.receiver] or T('Handelslager (Altvertrag)')))
        if own then
            local net,penalty=C.invoice(c);local r=C.relation(s,c.farm,c.buyer or c.station)
            local expected=net or (c.status=='settled' and c.settlement or c.delivered*c.price/1000)
            right(1,T('Lieferung: ')..contractWindow(c),'white',true,.0125)
            right(2,T('Geliefert: ')..D.num(c.delivered)..' / '..D.num(c.amount)..' l')
            right(3,T('Offen: ')..D.num(math.max(0,c.amount-c.delivered))..' l · '..(contractStatusLabels[c.status] or T('Status unbekannt')),'white')
            local money=(c.status=='settled' and T('Gebucht: ') or T('Teilerlös: '))..Locale.money(expected,2)
            if c.financial==1 and (c.status=='settled' or penalty) then money=money..T(' · Strafe: ')..Locale.money(c.status=='settled' and c.penalty or penalty,2)
            else money=money..T(' · Vertrauen: ')..D.num(r.score) end
            right(4,money,'amber')
            if c.installments then right(5,T('Monatsrate: ')..D.num(c.amount/c.installments)..T(' l · jetzt offen: ')..D.num(C.due(c,s.month))..' l')
            elseif c.planHa and c.planYield then right(5,T('Planung: ')..D.num(c.planHa,2)..' ha · '..(c.yieldTier=='intensive' and T('Intensiv') or T('Basis'))..' · '..D.num(c.planYield)..' l/ha')
            elseif c.technicalHold==1 and c.status=='active' then right(5,T('Technischer Halt · straffrei kündbar'),'amber')
            elseif c.status=='historical' then right(5,T('Alte Testlieferung: keine nachträgliche Geldbuchung.'))
            end
            if c.status=='completed' or c.status=='expired' or c.status=='cancelled' then
                U.button(u,.105,.145,.27,.034,T('Vertrag abrechnen'),function() u.contractResult=m:contractCommand('settle',c.id) end,false)
            elseif c.status=='active' then
                local fee=c.technicalHold==1 and 0 or math.max(0,c.amount-c.delivered)*c.price/1000*.1
                local label=u.confirmCancel==c.id and (T('Bestätigen: ')..Locale.money(fee)..T(' Strafe')) or (c.technicalHold==1 and T('Kündigen (straffrei)') or T('Kündigen (Strafe ')..Locale.money(fee)..')')
                U.button(u,.105,.145,.31,.034,label,function() if u.confirmCancel==c.id then u.contractResult=m:contractCommand('cancel',c.id);u.confirmCancel=nil else u.confirmCancel=c.id end end,false)
            end
            if c.status=='active' and c.offerId then U.button(u,.43,.145,.21,.034,s.contractPriority==c.id and T('Priorität entfernen') or T('Lieferpriorität'),function()u.contractResult=m:contractCommand('priority',c.id)end,s.contractPriority==c.id) end
        else
            right(1,c.acceptUntil and (T('Annahmefrist bis: ')..D.date(c.acceptUntil)) or T('Angebot zur Annahme verfügbar'),'white',true,.0125)
            right(2,T('Lieferung: ')..contractWindow(c),'white',true)
            local market=comparisonMarket(c)
            local marketText=market and (T('Markt aktuell: ')..Locale.money(market)..Locale.volumeUnit()) or T('Markt aktuell: nicht verfügbar')
            if market then
                local delta=(c.price/market-1)*100
                marketText=marketText..T(' · Vertrag ')..(delta>=0 and '+' or '')..D.num(delta,1)..' %'
            end
            right(3,marketText,'muted')
            if c.offerId then
                local stock=c.stockKnown and (D.num(c.stockFree)..T(' l frei / ')..D.num(c.stockAmount)..T(' l erkannt')) or T('Vorrat unbekannt')
                right(4,(feasibilityLabels[c.feasibility] or T('Offen'))..' · '..stock)
                if c.planBaseHa then
                    right(5,T('Fläche: Basis ')..D.num(c.planBaseHa,2)..T(' / Intensiv ')..D.num(c.planIntensiveHa,2)..T(' ha · frei ')..D.num(c.freeArea,2)..' ha')
                elseif c.installments then
                    right(5,T('Monatsrate: ')..D.num(c.amount/c.installments)..' l · '..c.installments..T(' Monate'))
                elseif c.kind=='emergency' then
                    right(5,T('Akute Knappheit · Aufschlag bei Angebot +')..D.num((c.price/c.market-1)*100,1)..' %','amber')
                else
                    right(5,T('Annahme bindend · Lieferung auch aus Zukauf möglich'))
                end
            elseif c.planHa and c.ownedArea then
                right(4,T('Hof: ')..D.num(c.ownedArea,2)..T(' ha · frei: ')..D.num(c.freeArea,2)..' ha')
                right(5,T('Planung: ')..D.num(c.planHa,2)..' ha · '..(c.yieldTier=='intensive' and T('Intensiv') or T('Basis'))..' · '..D.num(c.planYield)..' l/ha')
            elseif C.kind(c)=='emergency' and c.crisisThreshold then
                right(4,T('Abgesichert: ')..D.num(c.crisisCovered)..' l')
                right(5,T('Notfallgrenze: ')..D.num(c.crisisThreshold)..' l','amber')
            else
                right(4,T('Freies regionales Budget: ')..D.num(c.gap)..' l')
                if c.farmCapacity then right(5,T('Hoflimit: ')..D.num(c.farmCapacity)..T(' l · frei: ')..D.num(c.farmFree)..' l')
                else right(5,T('Vertrauen: ')..D.num(C.relation(s,c.farm,c.station).score)) end
            end
            U.button(u,.105,.145,.25,.034,T('Vertrag annehmen'),function()
                local now=m:contractOffers(true)
                for i,o in ipairs(now) do
                    if (c.offerId and o.offerId==c.offerId or not c.offerId and o.good==c.good and o.station==c.station and o.created==c.created and o.amount==c.amount and o.kind==c.kind and o.size==c.size and o.yieldTier==c.yieldTier and C.start(o)==C.start(c) and o.deadline==c.deadline and math.abs(o.price-c.price)<.01) then
                        u.contractResult=m:contractCommand('accept',i);u.contractView='own';reset();u.contractItem=m.contractSelected;return
                    end
                end
                u.contractResult=T('Angebot geändert – bitte neu auswählen');u.offerItem=nil
            end,false)
            contractText(.371,.157,.266,.011,T('10 % Strafe auf Fehlmenge'),'muted')
        end
        if m.contractMapMark then
            local marked=m:contractMapIsMarked(c)
            U.button(u,.65,.145,.245,.034,marked and T('Markierung entfernen') or T('Auf Karte markieren'),function() local _,msg=m:contractMapMark(c,true);u.contractResult=msg end,marked)
        end
    else text(.105,.229,.013,T('Vertrag auswählen, um Lieferfenster, Festwert und Details anzuzeigen.'),'muted') end
    local failure=m.contractLastFailure
    local hint=own and c and failure and c.farm==failure.farm and c.station==failure.station and c.good==failure.good and failure.text
    local result=u.contractResult;local mapResult=result and (result:find(T('Kartenmarkierung'),1,true) or result:find(T('Markierung'),1,true) or result:find(T('Kartenpunkt'),1,true))
    text(.105,.12,.011,clip((mapResult and result) or hint or result or T('I: automatische Zuordnung. Passender LS25-Lieferauftrag hat Vorrang.'),105),hint and not mapResult and 'amber' or 'muted')
end
function U.draw(u)
    local m=u.manager; local s=m.state; if not s then return end
    if u.searchBinding and u.searchBinding:getContextName()~=searchContext then U.releaseSearch(u) end
    refreshCache(u); u.hits={}; text(.105,.838,.031,T('AGRARMARKT'),'white',true); text(.72,.841,.015,D.date(s.month),'muted'); rect(.092,.10,.816,.704,'bg')
    for i,n in ipairs(tabs) do local x=.105+(i-1)*.113; local active=u.tab==i; local idx=#u.hits+1
        if active then rect(x,.757,.108,.041,'lime') end
        if u.focus==idx then line(x,.757,x+.108,.757,'green',.002) end
        local font=.015
        local w=type(getTextWidth)=='function' and getTextWidth(font,n) or #n*font*.30
        while w>.096 and font>.0105 do font=font-.0005;w=type(getTextWidth)=='function' and getTextWidth(font,n) or #n*font*.30 end
        text(x+math.max(.006,(.108-w)/2),.772,font,n,active and 'black' or 'white',true)
        u.hits[idx]={x=x,y=.757,w=.108,h=.041,action=function() if u.tab==3 and i~=3 then u.newsSelected=nil; u.readDetail=nil end; u.tab=i; u.focus=i; U.releaseSearch(u) end}
    end
    line(.105,.748,.895,.748,'lime',.002)
    if not s.enabled and u.tab~=7 then heading(.105,.70,T('Living Economy ist deaktiviert'),T('Aktiviere den dynamischen Markt in den Einstellungen.')); U.button(u,.105,.61,.22,.043,T('Zu den Einstellungen'),function() u.tab=7 end,false)
    else ({U.overview,U.markets,U.news,U.farming,U.industry,U.contracts,U.settings})[u.tab](u,s) end
    if u.focus>#u.hits then u.focus=1 end
    text(.105,.102,.010,T('Maus: auswählen  ·  Tastatur: Pfeile + Enter  ·  Suche: Suchdialog öffnen'),'muted')
    setTextColor(1,1,1,1); if setTextBold then setTextBold(false) end
end
-- Native frame class is defined only inside the actual engine (mock tests can
-- exercise the rendering model separately). Insert our page after Prices.
local function ownPosition(list,elementOf,menu)
    if type(list)~='table' then return nil end
    local fallback
    for i,entry in ipairs(list) do
        local element=elementOf(entry)
        if element==menu.pageStatistics then return i+1 end
        if not fallback and (element==menu.pageSettings or element==menu.pageHelpLine) then fallback=i end
    end
    return fallback
end
local sameElement=function(v)return v end
local pageElement=function(v)return v.element end
local function moveOwn(list,elementOf,menu,frame)
    if type(list)~='table' then return end
    local current; for i,v in ipairs(list) do if elementOf(v)==frame then current=i;break end end
    if not current then return end
    local item=table.remove(list,current)
    local target=ownPosition(list,elementOf,menu)
    table.insert(list,target or math.min(current,#list+1),item)
end
local function positionOwnPage(menu,frame)
    local paging=menu.pagingElement
    local selected=type(paging.pages)=='table' and paging.pages[paging.currentPageIndex or 0]
    moveOwn(paging.elements,sameElement,menu,frame)
    moveOwn(paging.pages,pageElement,menu,frame)
    moveOwn(menu.pageFrames,sameElement,menu,frame)
    -- Preserve the currently selected page object, even if its array index moves.
    if selected then
        local mapping=0
        for i,page in ipairs(paging.pages) do
            if not page.disabled then mapping=mapping+1 end
            if page==selected then
                paging.currentPageIndex=i
                if not page.disabled then paging.currentPageMappingIndex=mapping end
                break
            end
        end
    end
end
local frameClass
function U.install(m,menu)
    if not menu or not TabbedMenuFrameElement or not Class or not g_gui or not (modDir or g_currentModDirectory) or not GuiUtils or not menu.pagingElement or type(menu.registerPage)~='function' or type(menu.addPageTab)~='function' or type(menu.rebuildTabList)~='function' then return false,'native GUI unavailable' end
    if menu.leAgrarMarketFrame then local f=menu.leAgrarMarketFrame; f.ui=U.new(m); f.leDrawFailed=false; m.marketFrame=f; positionOwnPage(menu,f); menu.pagingElement:updatePageMapping(); if menu.updatePages then menu:updatePages() else menu:rebuildTabList() end; report('REBOUND',T('Agrarmarkt')); return true end
    if not frameClass then
        local F={}; local mt=Class(F,TabbedMenuFrameElement); frameClass=F
        function F.new() return TabbedMenuFrameElement.new(nil,mt) end
        function F:onFrameOpen() TabbedMenuFrameElement.onFrameOpen(self); self.leOpen=true; if self.ui then self.ui.focus=self.ui.tab; self.ui.revision=nil end; report('OPEN',T('Agrarmarkt')) end
        function F:onFrameClose() self.leOpen=false; if self.ui then U.releaseSearch(self.ui); self.ui.readDetail=nil; self.ui.newsSelected=nil; self.ui.designDrop=nil; self.ui.designDropBounds=nil end; TabbedMenuFrameElement.onFrameClose(self) end
        function F:requestClose(...)
            U.releaseSearch(self.ui); if TabbedMenuFrameElement.requestClose then return TabbedMenuFrameElement.requestClose(self,...) end; return true
        end
        function F:draw(...)
            TabbedMenuFrameElement.draw(self,...)
            if not self.leOpen or not self.visible or not self.ui or self.leDrawFailed then return end
            if self.ui.manager.pumpForecastFrame then self.ui.manager:pumpForecastFrame() end
            local ok,err=pcall(U.draw,self.ui); if not ok then pcall(U.releaseSearch,self.ui); self.leDrawFailed=true; self.ui.manager.marketPageReady=false; report('DRAW_ERROR',tostring(err)); pcall(setTextColor,1,1,1,1); if setTextBold then pcall(setTextBold,false) end; pcall(renderText,.12,.65,.02,T('Agrarmarkt konnte nicht dargestellt werden. Details stehen wieder unter Preise.')) end
        end
        function F:mouseEvent(x,y,down,up,button,used,...)
            if not used and self.leOpen and self.visible and self.ui and not self.leDrawFailed and up and button==1 then local ok,result=pcall(U.click,self.ui,x,y); if ok and result then return true elseif not ok then report('ACTION_ERROR',tostring(result)) end end
            return TabbedMenuFrameElement.mouseEvent(self,x,y,down,up,button,used,...)
        end
        function F:keyEvent(unicode,sym,modifier,down,used,...)
            local u=self.ui; if self.leOpen and self.visible and u and u.designDrop and Input and sym==Input.KEY_esc then if down then u.designDrop=nil;u.designDropBounds=nil;u.focus=u.tab end;return true end; if self.leOpen and self.visible and u and u.searchFocus and Input then
                if sym==Input.KEY_return or sym==Input.KEY_KP_enter or sym==Input.KEY_esc then if down then u.searchEndKey=sym else U.releaseSearch(u) end; return true end
                if down then U.searchKey(u,unicode,sym,Input,modifier) end; return true
            end; if not used and down and self.leOpen and self.visible and u and Input and #u.hits>0 then
                if sym==Input.KEY_up or sym==Input.KEY_left then u.focus=(u.focus-2)%#u.hits+1; return true elseif sym==Input.KEY_down or sym==Input.KEY_right then u.focus=u.focus%#u.hits+1; return true elseif sym==Input.KEY_return then local h=u.hits[u.focus]; if h then local ok,err=pcall(h.action); if not ok then report('ACTION_ERROR',tostring(err)) else u.manager.uiRevision=(u.manager.uiRevision or 0)+1 end; return true end end
            end
            return TabbedMenuFrameElement.keyEvent(self,unicode,sym,modifier,down,used,...)
        end
    end
    local f=frameClass.new(); f.ui=U.new(m); m.marketFrame=f; local dir=modDir or g_currentModDirectory
    local priorFocus=FocusManager and FocusManager.currentGui; local loaded,gui=pcall(g_gui.loadGui,g_gui,dir..'gui/AgrarMarket.xml','leAgrarMarket',f,true); if priorFocus and FocusManager and FocusManager.setGui then pcall(FocusManager.setGui,FocusManager,priorFocus) end; if not loaded then return false,tostring(gui) end
    if not gui or not f.elements or not f.elements[1] then return false,'frame XML has no root' end
    f.name='leAgrarMarket'; f.elements[1].name='leAgrarMarket'; f.elements[1].title=T('Agrarmarkt'); f:setTitle(T('Agrarmarkt'))
    -- Controller fallback via documented TabbedMenu button actions. Only add
    -- the actions that the current engine exposes, preserve default Back.
    if f.setMenuButtonInfo and InputAction and InputAction.MENU_EXTRA_1 and InputAction.MENU_EXTRA_2 and InputAction.MENU_ACCEPT and InputAction.MENU_BACK and (not menu.menuButton or #menu.menuButton>=4) then
        local function step(delta) local u=f.ui; if u and not u.searchFocus and #u.hits>0 then u.focus=(u.focus-1+delta)%#u.hits+1 end end
        local function accept() local u=f.ui; local h=u and not u.searchFocus and u.hits[u.focus]; if h then local ok,err=pcall(h.action); if not ok then report('ACTION_ERROR',tostring(err)) else u.manager.uiRevision=(u.manager.uiRevision or 0)+1 end end end
        f:setMenuButtonInfo({{inputAction=InputAction.MENU_EXTRA_1,text=T('Fokus zurück'),callback=function() step(-1) end,showWhenPaused=true},{inputAction=InputAction.MENU_EXTRA_2,text=T('Fokus weiter'),callback=function() step(1) end,showWhenPaused=true},{inputAction=InputAction.MENU_ACCEPT,text=T('Auswählen'),callback=accept,showWhenPaused=true},{inputAction=InputAction.MENU_BACK}})
    end
    -- PagingElement:addElement attaches the controller and creates its page;
    -- registering it again through TabbedMenu:addPage would duplicate the entry.
    local iconUV=GuiUtils.getUVs({0,0,64,64},{64,64})
    local paging=menu.pagingElement; local added,registered=false,false
    local ok,err=pcall(function()
        paging:addElement(f); added=true
        -- Translation lookup can be mod-scoped. Give the new page its explicit title.
        for _,p in ipairs(paging.pages or {}) do if p.element==f then p.title=T('Agrarmarkt') end end
        menu:registerPage(f,ownPosition(menu.pageFrames,sameElement,menu),function() return f.ui~=nil and f.ui.manager.active and not f.ui.manager.failed and not f.leDrawFailed end); registered=true
        menu:addPageTab(f,dir..'gui/marketIcon.dds',iconUV)
        menu.leAgrarMarketFrame=f
        positionOwnPage(menu,f)
        if paging.updateAbsolutePosition then paging:updateAbsolutePosition() end
        paging:updatePageMapping(); if menu.updatePages then menu:updatePages() else menu:rebuildTabList(); if menu.setPageSelectorTitles then menu:setPageSelectorTitles() end end
    end)
    if not ok then
        f.ui=nil; menu.leAgrarMarketFrame=nil; m.marketFrame=nil
        -- Undo our own append only, without modifying vanilla page positions.
        if registered and menu.unregisterPage then pcall(menu.unregisterPage,menu,frameClass) end
        if added and paging.removeElement then pcall(paging.removeElement,paging,f) end
        if menu.updatePages then pcall(menu.updatePages,menu) else pcall(menu.rebuildTabList,menu) end
        return false,tostring(err)
    end
    report('REGISTERED',T('Agrarmarkt'),'7 sections'); return true
end
function U.detach(m)
    local f=m.marketFrame; if not f then return end; U.releaseSearch(f.ui); f.ui=nil; f.leOpen=false; m.marketFrame=nil; local menu=g_inGameMenu or (g_currentMission and g_currentMission.inGameMenu); if menu and menu.leAgrarMarketFrame==f and menu.updatePages then pcall(menu.updatePages,menu) end
    -- GIANTS menu lives across some mission transitions. Retain the single
    -- registered frame, whose predicate disables it while detached; rebind on load.
end
function U.open(m,name)
    local f=m.marketFrame; local menu=g_inGameMenu or (g_currentMission and g_currentMission.inGameMenu)
    if not f or not f.ui or not menu or not menu.pagingElement or not menu.pageSelector then return false end
    if name and m.activeNames[name] then U.select(f.ui,name) end
    local pageId=menu.pagingElement:getPageIdByElement(f); if not pageId then return false end
    local index=menu.pagingElement:getPageMappingIndex(pageId); if not index then return false end
    if menu.currentPage and menu.currentPage.requestClose and not menu.currentPage:requestClose() then return false end
    menu.pageSelector:setState(index,true); return true
end

-- Read-only rendering bridge. The native lifecycle, input, actions and
-- legacy renderer remain intact; the redesigned view consumes the same data.
U.designBridge={text=text,rect=rect,line=line,refreshCache=refreshCache,quote=quote,forecastFor=forecastFor,
    direction=direction,number=number,stateOf=stateOf,newsLabel=newsLabel,newsColor=newsColor,settings=settings,
    contractCats=contractCats,contractCatLabels=contractCatLabels,contractSorts=contractSorts,contractSortLabels=contractSortLabels,
    contractStatuses=contractStatuses,contractStatusLabels=contractStatusLabels,orderFilters=orderFilters,orderFilterLabels=orderFilterLabels,
    receiverLabels=receiverLabels,feasibilityLabels=feasibilityLabels,contractLabel=contractLabel,contractWindow=contractWindow,
    comparisonMarket=comparisonMarket,searchContext=searchContext,report=report}
