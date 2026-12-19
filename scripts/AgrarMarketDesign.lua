-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2026 Living Economy contributors
-- Living Economy dashboard: 1600 x 900 design coordinates mapped to the
-- native page viewport; no new game state or simulation writes.
local U=LEAgrarMarketUI
local B=U.designBridge
local D,E,W,L,C,Chart,Locale=LEMarketUIData,LEMarketEngine,LEWorldMarket,LELiveMarket,LEMarketContracts,LEMarketChart,LEMarketLocale
local function T(de,en) if Locale.isGerman() then return de end;return en or Locale.t(de) end
local tabs={T('Übersicht'),T('Warenmärkte'),T('Nachrichten'),T('Landwirtschaft'),T('Industrie'),T('Verträge'),T('Einstellungen'),T('Mein Hof','My farm')}
local tabOrder={1,2,3,4,5,6,8,7}
local rawDraw,rawDetach,rawClick,rawSelect=U.draw,U.detach,U.click,U.select
function U.select(u,name) rawSelect(u,name);u.marketListInitialised=false end
local unpackV=table.unpack or unpack
local function hex(s) return {tonumber(s:sub(1,2),16)/255,tonumber(s:sub(3,4),16)/255,tonumber(s:sub(5,6),16)/255,1} end
local P={bg=hex('222222'),header=hex('222222'),panel=hex('292929'),panel2=hex('313131'),border=hex('404040'),white=hex('F2F2F2'),muted=hex('B8B8B8'),dim=hex('959595'),green=hex('C0E67D'),positive=hex('B6DF8A'),red=hex('F0A198'),amber=hex('EAC18A'),blue=hex('A4CBEE'),select=hex('2A3D2C'),selectBorder=hex('4B6842'),button=hex('343434'),buttonBorder=hex('505050'),black=hex('182312'),grid=hex('414141'),band=hex('44382D'),bandEdge=hex('8C6947'),chartGrid=hex('424242'),chartToday=hex('797979'),chartForecast=hex('E9B878'),tagAmber=hex('3A3123'),tagBlue=hex('23323A'),tagRed=hex('3B2825'),tagGreen=hex('293C27'),tagNeutral=hex('353535')}
local function co(v) return type(v)=='table' and v or P[v or 'white'] or P.white end
-- The native paging element can itself be inset. Fill the entire visible
-- menu canvas, reserving only the native tab rail and native controls.
-- Fallback dimensions correspond to the observed 2048 x 1152 FS25 menu.
local FALLBACK_LEFT,FALLBACK_BOTTOM=134/2048,42/1152
local X0,Y0,XS,YS=FALLBACK_LEFT,FALLBACK_BOTTOM,(1-FALLBACK_LEFT)/1600,(1-FALLBACK_BOTTOM)/900
local function borders(el)
    if type(el)~='table' then return end
    local x,y,r,t
    if type(el.getBorders)=='function' then
        local ok,a,b,c,d=pcall(el.getBorders,el);if ok then x,y,r,t=a,b,c,d end
    end
    if not (E.valid(x) and E.valid(y) and E.valid(r) and E.valid(t)) then
        local p,z=el.absPosition,el.absSize
        if type(p)=='table' and type(z)=='table' and E.valid(p[1]) and E.valid(p[2]) and E.valid(z[1]) and E.valid(z[2]) then x,y,r,t=p[1],p[2],p[1]+z[1],p[2]+z[2] end
    end
    if E.valid(x) and E.valid(y) and E.valid(r) and E.valid(t) and r>x and t>y and x>=-.05 and y>=-.05 and r<=1.05 and t<=1.05 then return x,y,r,t end
end
-- The native TabbedMenu exposes its actual buttons in menu.menuButton.
-- Walk their parents to find a wide bottom strip rather than reading a
-- page's padded bounds. Reject unrelated containers, even in modded menus.
local function nativeFooterTop(menu)
    if not menu then return end
    local best=nil
    local function consider(el)
        local x,y,r,t=borders(el)
        if x and y<=.025 and t>=.020 and t<=.12 and r-x>=.55 then
            best=math.max(best or 0,t)
        end
    end
    consider(menu.buttonBox);consider(menu.menuButtonBox);consider(menu.menuButtonBackground)
    if type(menu.menuButton)=='table' then
        for _,button in ipairs(menu.menuButton) do
            local el=type(button)=='table' and button.parent or nil
            for _=1,5 do
                if type(el)~='table' then break end
                consider(el);el=el.parent
            end
        end
    end
    return best
end
function U.designViewport(menu)
    local l,b,r,t=FALLBACK_LEFT,nativeFooterTop(menu) or FALLBACK_BOTTOM,1,1
    local x,y,x2,y2=borders(menu and menu.pagingElement)
    local havePaging=x and x2-x>=.60 and y2-y>=.55 and x>=.035 and x<=.26
    if havePaging then l=x end
    local function reserveNav(el)
        local a,c,d,e=borders(el)
        if not a then return end
        if a<=.035 and d>=.035 and d<=.26 and e-c>.36 then
            -- Use the rail edge, not its surrounding padding. A slightly
            -- wider list can include the protruding selected-tab indicator;
            -- the native paging edge is then the correct base of the rail.
            if not havePaging or d<l or d-l>.025 then l=d end
        elseif d-a>.5 and e-c<.18 then
            if c>.72 then t=math.min(t,c)
            elseif e<.24 then b=math.max(b,e) end
        end
    end
    reserveNav(menu and menu.pageSelector)
    reserveNav(menu and menu.pagingTabList)
    if r-l<.60 or t-b<.55 then l,b,r,t=FALLBACK_LEFT,FALLBACK_BOTTOM,1,1 end
    return l,b,r-l,t-b
end
local function viewport(u)
    local menu=g_inGameMenu or (g_currentMission and g_currentMission.inGameMenu)
    local x,y,w,h=U.designViewport(menu)
    X0,Y0,XS,YS=x,y,w/1600,h/900
    u.designViewport={x=x,y=y,w=w,h=h}
end
local function X(v)return X0+v*XS end
local function Y(v)return Y0+(900-v)*YS end
local function R(x,y,w,h,c) if w>0 and h>0 then B.rect(X(x),Y(y+h),w*XS,h*YS,co(c)) end end
local function ln(x,y,x2,y2,c,thick) B.line(X(x),Y(y),X(x2),Y(y2),co(c),(thick or 1)*YS) end
-- Screen-pixel-aligned icons, independent of texture loaders, fonts and the
-- engine's diagonal line rasterizer. Area-sample original rounded strokes,
-- merge adjacent equal-coverage pixels, and cache masks by physical size.
local glyphMasks={}
local glyphAnnounced=false
local function segmentDistance2(x,y,ax,ay,bx,by)
    local dx,dy=bx-ax,by-ay
    local t=math.max(0,math.min(1,((x-ax)*dx+(y-ay)*dy)/(dx*dx+dy*dy)))
    return (x-ax-t*dx)^2+(y-ay-t*dy)^2
end
local function buildGlyphMask(name,n)
    local key=name..':'..n;local cached=glyphMasks[key];if cached then return cached end
    local point=name=='point';local chevron=name:find('chevron_',1,true)==1
    local direction=name:match('_(%a+)$') or 'right'
    local radius=math.max(.65,n*.043);local wing=n*.25
    local tip=chevron and n*.15 or n*.32
    local back=chevron and -n*.15 or n*.055
    local function inside(x,y)
        if point then return x*x+y*y<=(n*.38)^2 end
        -- Rotate a single canonical pointing-right outline in pixel space.
        if direction=='left' then x=-x elseif direction=='up' then x,y=-y,x elseif direction=='down' then x,y=y,-x end
        local rr=radius*radius
        if not chevron and segmentDistance2(x,y,-n*.32,0,tip,0)<=rr then return true end
        return segmentDistance2(x,y,back,-wing,tip,0)<=rr or segmentDistance2(x,y,tip,0,back,wing)<=rr
    end
    local rows={};local ss=4
    for y=0,n-1 do
        local runStart,runCoverage=0,0
        for x=0,n do
            local coverage=0
            if x<n then
                for sy=0,ss-1 do for sx=0,ss-1 do
                    if inside(x+(sx+.5)/ss-n/2,y+(sy+.5)/ss-n/2) then coverage=coverage+1 end
                end end
            end
            if coverage~=runCoverage then
                if runCoverage>0 then rows[#rows+1]={x=runStart,y=y,w=x-runStart,alpha=runCoverage/(ss*ss)} end
                runStart=x;runCoverage=coverage
            end
        end
    end
    glyphMasks[key]=rows;return rows
end
U.designGlyphMask=buildGlyphMask -- pure mask geometry, also used in regression tests
local function glyph(name,x,y,size,color)
    local sw,sh=g_screenWidth or 1920,g_screenHeight or 1080
    local n=math.max(5,math.min(64,math.floor(math.min(size*XS*sw,size*YS*sh)+.5)))
    local left=math.floor(X(x)*sw-n/2+.5);local bottom=math.floor(Y(y)*sh-n/2+.5)
    local c=co(color)
    if not glyphAnnounced then glyphAnnounced=true;B.report('GLYPH_RENDERER',type(drawFilledRect)=='function' and 'pixel-aligned filled rectangles' or 'pixel-aligned rectangle fallback','no textures or font glyphs') end
    for _,run in ipairs(buildGlyphMask(name,n)) do
        B.rect((left+run.x)/sw,(bottom+n-1-run.y)/sh,run.w/sw,1/sh,{c[1],c[2],c[3],(c[4] or 1)*run.alpha})
    end
    return true
end
local function releaseGlyphs()glyphMasks={};glyphAnnounced=false end
local function arrow(x,y,direction,size,color,chevron)
    glyph((chevron and 'chevron_' or 'arrow_')..direction,x,y,size,color)
end
-- Native text attributes are global. Never inherit another menu's vertical
-- alignment, wrap width, line height, width scale or clip rectangle.
local topAligned=false
local function resetText(top)
    if setTextAlignment and RenderText and RenderText.ALIGN_LEFT then setTextAlignment(RenderText.ALIGN_LEFT) end
    topAligned=top and type(setTextVerticalAlignment)=='function' and RenderText and RenderText.VERTICAL_ALIGN_TOP~=nil
    if type(setTextVerticalAlignment)=='function' and RenderText then
        local v=topAligned and RenderText.VERTICAL_ALIGN_TOP or RenderText.VERTICAL_ALIGN_BASELINE
        if v~=nil then setTextVerticalAlignment(v) end
    end
    if type(setTextWrapWidth)=='function' then setTextWrapWidth(0) end
    if type(setTextWidthScale)=='function' then setTextWidthScale(1) end
    if type(setTextLineHeightScale)=='function' then setTextLineHeightScale(RenderText and RenderText.DEFAULT_LINE_HEIGHT_SCALE or 1) end
    if type(setTextFirstLineIndentation)=='function' then setTextFirstLineIndentation(0) end
    if type(setTextLineBounds)=='function' then setTextLineBounds(0,0) end
    if type(setTextClipArea)=='function' then setTextClipArea(0,0,1,1) end
    if setTextBold then setTextBold(false) end
end
local function width(s,sz,b)
    if setTextBold then setTextBold(b==true) end
    if type(getTextWidth)=='function' then local w=getTextWidth(sz*YS,tostring(s or ''));if E.valid(w) and w>=0 then return w/XS end end
    return #tostring(s or '')*sz*.62
end
local function height(s,sz,b)
    if setTextBold then setTextBold(b==true) end
    if type(getTextHeight)=='function' then local h=getTextHeight(sz*YS,tostring(s or ''));if E.valid(h) and h>0 then return h/YS end end
    return sz
end
local function chop(s)
    local i=#s;while i>1 and s:byte(i)>=128 and s:byte(i)<192 do i=i-1 end
    return s:sub(1,i-1)
end
local function fit(s,sz,w,b,min,maxH)
    s=tostring(s or ''):gsub('[\r\n\t]',' ');w=w or math.huge
    min=min or math.min(sz,12)
    -- Fit real native font height as well as width. Tight rows can reduce a
    -- large value slightly instead of colliding with the neighbouring caption.
    while sz>min and (width(s,sz,b)>w or (maxH and height(s,sz,b)>maxH)) do sz=sz-1 end
    while sz>8 and maxH and height(s,sz,b)>maxH do sz=sz-1 end
    if width(s,sz,b)>w then
        local x=s;while #x>0 and width(x..'…',sz,b)>w do x=chop(x) end;s=#x>0 and x..'…' or ''
    end
    return s,sz
end
-- GIANTS may batch font and image draws separately from filled rectangles.
-- A popup painted last is therefore not sufficient to hide the table's text.
-- While a dropdown is open, defer the underlying foreground and submit only
-- elements outside the popup. This also covers labels drawn before its anchor.
local pendingForeground
local function overlaps(a,b)
    return a.x<b.x+b.w and a.x+a.w>b.x and a.y<b.y+b.h and a.y+a.h>b.y
end
local function flushForeground(popup)
    local queue=pendingForeground;pendingForeground=nil
    if not queue then return end
    for _,v in ipairs(queue) do if not popup or not overlaps(v,popup) then v.draw() end end
end
local function drawTextCell(x,y,s,sz,c,b,left,right,maxH)
    if type(setTextClipArea)=='function' then setTextClipArea(X(left),Y(y+maxH+1),X(right),Y(y-1)) end
    B.text(X(x),Y(topAligned and y or y+sz*.94),sz*YS,s,co(c),b)
    if type(setTextClipArea)=='function' then setTextClipArea(0,0,1,1) end
end
local function txt(x,y,s,sz,c,b,w,align,min,maxH)
    sz=sz or 15;maxH=maxH or sz+2
    -- Every label gets its own horizontal cell, including labels without an
    -- explicit width. The clip is defensive; the measured text fits before it.
    w=math.max(0,math.min(w or 1560-x,align=='right' and x or align=='center' and 2*math.min(x,1600-x) or 1600-x))
    local left=align=='right' and x-w or align=='center' and x-w/2 or x
    local right=left+w
    s,sz=fit(s,sz,math.max(0,w-4),b,min,maxH);local sw=width(s,sz,b)
    if s=='' then return end
    if align=='right' then x=x-sw-2 elseif align=='center' then x=x-sw/2 end
    if pendingForeground then
        -- Skip an entire intersecting label, including a small safety margin
        -- for glyph bearings. Never submit covered text even if native clipping
        -- is unavailable or the engine renders its font batch after rectangles.
        pendingForeground[#pendingForeground+1]={x=x-2,y=y-2,w=sw+4,h=math.max(maxH,height(s,sz,b))+4,
            draw=function()drawTextCell(x,y,s,sz,c,b,left,right,maxH)end}
    else drawTextCell(x,y,s,sz,c,b,left,right,maxH) end
end
-- Native center/middle alignment centers the key legend itself (including
-- the real glyph bearings), not an estimated top-left font rectangle.
local function keycapText(x,y,w,h,label)
    local value,sz=fit(label,12,w-8,true,10,h-6)
    if type(setTextAlignment)=='function' and type(setTextVerticalAlignment)=='function' and RenderText and RenderText.ALIGN_CENTER~=nil and RenderText.VERTICAL_ALIGN_MIDDLE~=nil then
        local c=co('white')
        setTextAlignment(RenderText.ALIGN_CENTER);setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
        if setTextBold then setTextBold(true) end;setTextColor(unpackV(c))
        if type(setTextClipArea)=='function' then setTextClipArea(X(x+2),Y(y+h-2),X(x+w-2),Y(y+2)) end
        renderText(X(x+w/2),Y(y+h/2),sz*YS,value)
        if type(setTextClipArea)=='function' then setTextClipArea(0,0,1,1) end
        setTextAlignment(RenderText.ALIGN_LEFT)
        local v=topAligned and RenderText.VERTICAL_ALIGN_TOP or RenderText.VERTICAL_ALIGN_BASELINE
        if v~=nil then setTextVerticalAlignment(v) end
        if setTextBold then setTextBold(false) end;setTextColor(1,1,1,1)
    else
        txt(x+w/2,y+(h-height(value,sz,true))/2,value,sz,'white',true,w-4,'center',sz,h-4)
    end
end
local function wrap(str,sz,w,b)
    local a,cur={},'';for word in tostring(str or ''):gmatch('%S+') do
        if width(word,sz,b)>w then
            if cur~='' then a[#a+1]=cur;cur='' end
            local piece=''
            -- Unbroken long map/mod identifiers are clipped here, not drawn outside.
            a[#a+1]=select(1,fit(word,sz,w,b,sz))
        else local n=cur=='' and word or cur..' '..word;if cur~='' and width(n,sz,b)>w then a[#a+1]=cur;cur=word else cur=n end end
    end;if cur~='' then a[#a+1]=cur end;return a
end
local function para(x,y,s,w,sz,c,b,maxLines)
    local a=wrap(s,sz,w,b);local count=math.min(#a,maxLines or #a)
    for i=1,count do local row=a[i];if i==count and count<#a then row=row..'…' end;txt(x,y+(i-1)*sz*1.35,row,sz,c,b,w,nil,sz) end
    return y+count*sz*1.35,#a
end
-- Stepped 8 px corner treatment is engine-native, with no GUI texture dependency.
-- Only the 3 outer strips per edge are drawn, not per-pixel rectangles.
local function rounded(x,y,w,h,fill,r)
    r=math.max(0,math.min(r or 7,w/2,h/2));if r<3 then R(x,y,w,h,fill);return end
    R(x,y+r,w,h-2*r,fill)
    local steps=3
    for i=0,steps-1 do local yoff=i*r/steps;local h1=r/steps;local dy=r-(yoff+h1/2);local inset=r-math.sqrt(math.max(0,r*r-dy*dy));R(x+inset,y+yoff,w-2*inset,h1,fill);R(x+inset,y+h-yoff-h1,w-2*inset,h1,fill) end
end
local function box(x,y,w,h,fill,border,r)
    r=r or 9
    if border then rounded(x,y,w,h,border,r);rounded(x+1,y+1,w-2,h-2,fill,math.max(0,r-1)) else rounded(x,y,w,h,fill,r) end
end
local function panel(x,y,w,h,fill) box(x,y,w,h,fill or 'panel','border',9) end
local function hit(u,x,y,w,h,fn)
    local i=#u.hits+1;u.hits[i]={x=X(x),y=Y(y+h),w=w*XS,h=h*YS,action=fn}
    if u.focus==i and not pendingForeground then ln(x+3,y+h-2,x+w-3,y+h-2,'green',2) end
    return i
end
local function btn(u,x,y,w,h,label,fn,style)
    if style=='primary' then box(x,y,w,h,'green','green',6)
    elseif style=='active' then box(x,y,w,h,'select','selectBorder',6)
    elseif style=='danger' then box(x,y,w,h,'tagRed','red',6)
    elseif style~='link' then box(x,y,w,h,'button','buttonBorder',6) end
    local color=style=='primary' and 'black' or (style=='active' or style=='link') and 'green' or style=='danger' and 'red' or 'white'
    local suffix=' →';local hasArrow=label:sub(-#suffix)==suffix
    if hasArrow then
        txt(x+(w-20)/2,y+(h-15)/2,label:sub(1,-#suffix-1),15,color,true,w-32,'center',12)
        arrow(x+w-16,y+h/2,'right',18,color,false)
    else txt(x+w/2,y+(h-15)/2,label,15,color,true,w-12,'center',12) end
    if fn then hit(u,x,y,w,h,fn) end
end
local function segment(u,x,y,entries,selected,total)
    box(x,y,total,38,'header','border',7)
    local gap=3;local w=(total-6-(#entries-1)*gap)/#entries
    for i,v in ipairs(entries) do local xx=x+3+(i-1)*(w+gap)
        if selected==v[1] then box(xx,y+3,w,32,'select',nil,4) end
        txt(xx+w/2,y+11,v[2],14,selected==v[1] and 'green' or 'muted',true,w-8,'center',12)
        hit(u,xx,y+3,w,32,v[3])
    end
end
local function tag(x,y,s,kind,maxW)
    local fill=kind=='amber' and 'tagAmber' or kind=='blue' and 'tagBlue' or kind=='red' and 'tagRed' or kind=='green' and 'tagGreen' or 'tagNeutral'
    local w=math.min(maxW or 350,width(s,12,false)+18);box(x,y,w,23,fill,'border',5)
    txt(x+9,y+5,s,12,kind or 'muted',false,w-18,nil,11);return w
end
local function pct(v) return E.valid(v) and ((v>0 and '+' or '')..D.num(v,1)..' %') or '–' end
local function change(v) return not E.valid(v) and 'muted' or v>.05 and 'positive' or v<-.05 and 'red' or 'muted' end
local function n(v,d,s) return B.number(v,d,s) end
local function litres(v) return n(v,0,' l') end
local function money(v,d) return Locale.money(v,d) end
local function ratio(a,b) return E.valid(a) and E.valid(b) and b>0 and a/b or nil end
local function pct0(v) return E.valid(v) and D.num(v*100,0)..' %' or '–' end
local function bar(x,y,w,v,c,h)
    h=h or 8;box(x,y,w,h,'grid',nil,4);if E.valid(v) and v>0 then box(x,y,w*math.min(1,v),h,c or 'green',nil,4) end
end
local function title(x,y,s,w) txt(x,y,s,18,'white',true,w or 1100) end
local function pagehead(titleS,sub)
    txt(40,165,titleS,30,'white',true,920,nil,20,33);txt(40,202,sub,14,'muted',false,900,nil,11,18)
end
local function metric(x,y,w,h,label,value,sub,c,subColor)
    panel(x,y,w,h)
    txt(x+17,y+12,label,13,'muted',false,w-34,nil,11,17)
    txt(x+17,y+32,value,29,c or 'white',true,w-34,nil,18,32)
    -- Keep at least 14 design units between caption and the bottom border,
    -- even with a tall native font. Reserve a separate cell below the KPI.
    if sub then txt(x+17,y+h-30,sub,13,subColor or 'muted',false,w-34,nil,11,16) end
end
local function metrics(x,y,w,items)
    local gap=14;local mw=(w-gap*(#items-1))/#items
    for i,v in ipairs(items) do metric(x+(i-1)*(mw+gap),y,mw,99,v[1],v[2],v[3],v[4],v[5]) end
end
local function kv(x,y,w,label,value,c,h)
    h=h or 32;ln(x,y+h-1,x+w,y+h-1,'border')
    txt(x,y+7,label,13,'muted',false,w*.51,nil,11)
    txt(x+w,y+7,value,14,c or 'white',true,w*.44,'right',11)
end
local function rows(x,y,w,items,h) for i,v in ipairs(items) do kv(x,y+(i-1)*(h or 32),w,v[1],v[2],v[3],h) end end
local function info(x,y,w,h,headline,body)
    box(x,y,w,h,'tagGreen','selectBorder',7);txt(x+14,y+11,headline,13,'green',true,w-28)
    if body then para(x+14,y+31,body,w-28,12,'muted',false,math.max(1,math.floor((h-34)/16))) end
end
local function pageNav(u,x,y,w,offset,total,per,fn)
    local pages=math.max(1,math.ceil(total/per));local page=math.floor(offset/per)+1
    txt(x,y+10,total==0 and T('Keine Treffer') or (D.num(offset+1)..'–'..D.num(math.min(total,offset+per))..' / '..D.num(total)),12,'muted',false,w-116)
    if pages>1 then
        local function pageButton(xx,direction,enabled,action)
            box(xx,y,44,32,'button','buttonBorder',6)
            arrow(xx+22,y+16,direction,20,enabled and 'white' or 'dim',true)
            if enabled then hit(u,xx,y,44,32,action) end
        end
        pageButton(x+w-104,'left',page>1,function()fn(math.max(0,offset-per)) end)
        pageButton(x+w-49,'right',page<pages,function()fn(math.min((pages-1)*per,offset+per))end)
    end
end
local function safeOffset(v,total,per)return math.max(0,math.min(math.floor((v or 0)/per)*per,math.max(0,math.ceil(total/per)-1)*per)) end
local function quote(u,n)return B.quote(u,n) end
local function forecast(u,s,n,p,h)return s.forecastEnabled and u.showForecast~=false and B.forecastFor(u,n,p,h or 6) or nil end
local function category(s,n)
    local cat=C.category(s,n);return B.contractCatLabels[cat] or T('Sonstige')
end
-- Icons are resolved from the actual native FillType registry (including
-- map/mod crops), not bundled/copies of proprietary game textures. Handles are
-- lazy, bounded by distinct texture paths and released on map unload.
local iconManager,iconPaths,icons=nil,{},{}
local function releaseIcons()
    if type(delete)=='function' then for _,id in pairs(icons) do if type(id)=='number' and id~=0 then pcall(delete,id) end end end
    icons={};iconPaths={};iconManager=nil
end
local function iconPath(name)
    if iconManager~=g_fillTypeManager then releaseIcons();iconManager=g_fillTypeManager end
    if iconPaths[name]~=nil then return iconPaths[name] or nil end
    local f=iconManager;local ft
    if f and type(f.getFillTypeByName)=='function' then local ok,result=pcall(f.getFillTypeByName,f,name);if ok then ft=result end end
    if type(ft)~='table' and f then for _,v in pairs(f.fillTypes or {}) do if v.name==name then ft=v;break end end end
    local path=type(ft)=='table' and ft.hudOverlayFilename or nil
    iconPaths[name]=type(path)=='string' and path~='' and path or false;return iconPaths[name] or nil
end
local function drawGoodIcon(name,x,y,size)
    local path=iconPath(name)
    if path and type(createImageOverlay)=='function' and type(renderOverlay)=='function' then
        if icons[path]==nil then local ok,id=pcall(createImageOverlay,path);icons[path]=ok and type(id)=='number' and id>0 and id or false end
        local id=icons[path]
        if id then local ar=(g_screenHeight or 1080)/(g_screenWidth or 1920)
            local w=math.min(size*XS,size*YS*ar);local h=w/ar;local px=x+(size-w/XS)/2;local py=y+(size-h/YS)/2
            local ok=pcall(renderOverlay,id,X(px),Y(py)-h,w,h);if ok then return end
            if type(delete)=='function' then pcall(delete,id) end;icons[path]=false
        end
    end
    -- Neutral fallback is deliberately not a guessed crop image.
    box(x+7,y+7,size-14,size-14,'grid','border',3)
end
local function goodIcon(name,x,y,size)
    if pendingForeground then
        pendingForeground[#pendingForeground+1]={x=x,y=y,w=size,h=size,draw=function()drawGoodIcon(name,x,y,size)end}
    else drawGoodIcon(name,x,y,size) end
end
function U.releaseDesignIcons() releaseIcons();releaseGlyphs() end
function U.detach(m) U.releaseDesignIcons();return rawDetach(m) end
-- Dropdowns are modal within this page. Their final geometry is shared by
-- foreground occlusion, panel drawing and hit testing.
local function dropdown(u,id,x,y,w,label,values,labels,current,fn,limitRight)
    box(x,y,w,38,'button','buttonBorder',6);txt(x+(w-20)/2,y+11,label,14,'white',true,w-34,'center',11);arrow(x+w-16,y+19,'down',15,'muted',true);hit(u,x,y,w,38,function()if u.designDrop==id then u.designDrop=nil else u.designDrop=id;u.designDropPage=1;u.focus=1 end end)
    if u.designDrop==id then u.designDropData={id=id,x=x,y=y+40,w=w,values=values,labels=labels,current=current,fn=fn,limitRight=limitRight} end
end
local function drawDropdown(u)
    local a=u.designDropData;if not a then flushForeground(nil);u.designDrop=nil;return end
    local limit=a.limitRight or 1560
    local w=math.max(a.w,230)
    -- Fit the longest localized option, also at compact aspect ratios.
    for _,v in ipairs(a.values)do w=math.max(w,math.ceil(width(a.labels[v] or tostring(v),14,true)+34))end
    w=math.min(w,limit-55);local x=math.min(a.x,limit-w);local h=34
    -- A large farm can have hundreds of fields. Keep the dropdown entirely
    -- within the viewport and its hit zones modal, including page navigation.
    local options={};local per=12;local paged=#a.values>14
    local pages=paged and math.ceil(#a.values/per) or 1
    local page=math.max(1,math.min(pages,u.designDropPage or 1));u.designDropPage=page
    if paged and page>1 then options[#options+1]={label=T('Vorherige Seite','Previous page')..' · '..(page-1)..'/'..pages,page=page-1}end
    local first=paged and (page-1)*per+1 or 1;local last=paged and math.min(#a.values,page*per) or #a.values
    for i=first,last do local v=a.values[i];options[#options+1]={value=v,label=a.labels[v] or tostring(v)}end
    if paged and page<pages then options[#options+1]={label=T('Nächste Seite','Next page')..' · '..(page+1)..'/'..pages,page=page+1}end
    local ph=#options*h+10;local y=math.min(a.y,820-ph)
    flushForeground({x=x,y=y,w=w,h=ph})
    box(x,y,w,ph,'header','selectBorder',7);u.hits={};u.focus=math.max(1,math.min(u.focus,#options))
    for i,opt in ipairs(options) do local yy=y+5+(i-1)*h;local selected=not opt.page and a.current==opt.value
        if selected then box(x+5,yy,w-10,h-2,'select',nil,4) end
        txt(x+13,yy+8,opt.label,14,selected and 'green' or opt.page and 'muted' or 'white',true,w-26)
        hit(u,x+4,yy,w-8,h,function()if opt.page then u.designDropPage=opt.page;u.focus=1 else u.designDrop=nil;u.focus=u.tab;a.fn(opt.value)end end)
    end
    u.designDropBounds={x=X(x),y=Y(y+ph),w=w*XS,h=ph*YS}
end
function U.click(u,x,y)
    if u.designDrop and u.designDropBounds then
        local b=u.designDropBounds
        if x<b.x or x>b.x+b.w or y<b.y or y>b.y+b.h then u.designDrop=nil;u.designDropBounds=nil;u.focus=u.tab;return true end
    end
    return rawClick(u,x,y)
end
local function search(u,field,x,y,w,placeholder)
    box(x,y,w,39,'header','buttonBorder',6)
    local value=u[field] or '';if u.searchFocus==field then local pos=u.cursor or #value+1;value=value:sub(1,pos-1)..'|'..value:sub(pos) end
    txt(x+12,y+11,value~='' and value or placeholder,14,value~='' and 'white' or 'dim',false,w-44)
    hit(u,x,y,w-35,39,function()U.beginSearch(u,field) end)
    if value~='' then txt(x+w-18,y+11,'×',16,'muted',true,20,'center');hit(u,x+w-35,y,35,39,function()U.releaseSearch(u);U.applySearch(u,field,'')end) end
end
local function marketSelect(u,name)
    U.select(u,name);u.marketListInitialised=false;u.planning=false;u.flowDetail=false;u.flowHistory=false;u.flowSupply=false
end
local function contractSearch(u,name)
    u.tab=6;u.contractView='offers';u.contractCategory='all';u.contractFilter='all';u.contractPage=0;u.offerItem=nil;U.applySearch(u,'searchContracts',D.title(name))
end
local function shell(u,s)
    R(0,0,1600,900,'bg');ln(0,82,1600,82,'border')
    box(40,19,43,43,'tagGreen','selectBorder',9)
    for i,h in ipairs({10,17,25}) do box(50+(i-1)*10,52-h,6,h,'green',nil,1) end
    txt(98,22,'Living Economy',23,'white',true,400);txt(98,50,T('AGRARMARKT','AGRICULTURAL MARKET'),12,'muted',false,400)
    txt(1164,25,D.date(s.month),17,'white',true,180)
    local mission=g_currentMission;local mi=mission and mission.missionInfo;local map=mi and (mi.mapTitle or mi.mapName)
    txt(1164,49,type(map)=='string' and map or T('Region','Region'),12,'muted',false,180)
    ln(1352,22,1352,61,'border');box(1373,28,8,8,s.enabled and 'green' or 'red',nil,4)
    txt(1390,24,s.enabled and T('Wirtschaft aktiv','Economy active') or T('Wirtschaft aus','Economy off'),16,'white',true,170)
    txt(1390,49,s.live and (T('Intervall','Interval')..' '..math.min(12,(s.live.slot or 0)+1)..' / 12') or T('Monatsmodell','Monthly model'),12,'muted',false,170)
    R(0,83,1600,59,'header');ln(0,142,1600,142,'border')
    local w=1520/#tabs
    for pos,i in ipairs(tabOrder) do local label=tabs[i];local xx=40+(pos-1)*w;txt(xx+w/2,104,label,17,u.tab==i and 'green' or 'muted',true,w-15,'center',13)
        if u.tab==i then R(xx+8,139,w-16,3,'green') end
        hit(u,xx,83,w,58,function()if u.tab==3 and i~=3 then u.newsSelected=nil;u.readDetail=nil end;u.tab=i;u.focus=pos;u.designDrop=nil;U.releaseSearch(u)end)
    end
    R(0,845,1600,55,'header');ln(0,845,1600,845,'border')
    local xx=40
    for _,v in ipairs({{'left','right',T('Navigation','Navigation')},{'up','down',T('Auswählen')},{'Enter',nil,T('Bestätigen','Confirm')}}) do
        local kw=v[2] and 56 or width(v[1],13,true)+17;box(xx,861,kw,24,'button','buttonBorder',4)
        if v[2] then arrow(xx+15,873,v[1],20,'white',true);arrow(xx+41,873,v[2],20,'white',true)
        else keycapText(xx,861,kw,24,v[1]) end
        txt(xx+kw+8,866,v[3],13,'muted');xx=xx+kw+width(v[3],13,false)+33
    end
    txt(1463,867,'Living Economy 0.5.8.3',12,'muted',false,450,'right')
    box(1481,861,36,24,'button','buttonBorder',4);txt(1499,866,'Esc',12,'white',true,36,'center');txt(1524,866,T('Zurück','Back'),12,'muted',false,70)
end
local function spark(g,x,y,w,h)
    local a=g.history or {};local count=math.min(#a,8);if count<2 then return end
    local lo,hi=math.huge,-math.huge;for i=#a-count+1,#a do lo=math.min(lo,a[i].price);hi=math.max(hi,a[i].price)end
    local range=math.max(hi-lo,1);local prev;local cl=a[#a].price>=a[#a-count+1].price and 'green' or 'red'
    for i=#a-count+1,#a do local xx=x+(i-(#a-count+1))/(count-1)*w;local yy=y+h-(a[i].price-lo)/range*h;if prev and a[i].month==prev.month+1 then ln(prev.x,prev.y,xx,yy,cl,1.8) end;prev={x=xx,y=yy,month=a[i].month} end
end
local function newsTag(kind)return kind=='event' and 'amber' or kind=='rumor' and 'blue' or 'muted' end
local function newsType(kind)return kind=='event' and T('Ereignis','Event') or kind=='rumor' and T('Gerücht','Rumor') or T('Analyse','Analysis') end
local function openStory(u,item)
    u.tab=3;u.filter='active';u.newsSelected=item;u.newsPage=0;u.newsDetail='article';u.articlePage=0;u.newsFacts=false;D.markRead(item);u.readDetail=item.read and item or nil
end
local function overview(u,s)
    pagehead(T('Regionale Wirtschaftslage'),T('Preisbewegungen, Marktsignale und Ereignisse im aktuellen Spielmonat','Price changes, market signals and events in the current game month'))
    btn(u,1313,172,247,38,T('Warenmärkte öffnen')..' →',function()u.tab=2;u.watchOnly=false end,'primary')
    local sectors={{T('Getreide'),{'WHEAT','BARLEY','OAT','MAIZE'}},{T('Milch'),{'MILK','BUFFALOMILK','GOATMILK'}},{T('Ölsaaten'),{'CANOLA','SUNFLOWER'}},{T('Lebensmittel'),{'FLOUR','BREAD','CHEESE','CAKE'}}}
    local m={};for _,v in ipairs(sectors) do local st,c=B.stateOf(s,v[2]);m[#m+1]={v[1],st,T('Regionale Versorgung','Regional supply'),c} end;metrics(40,226,1520,m)
    panel(40,342,840,484);panel(896,342,664,484)
    title(60,361,T('Monatliche Preisbewegungen','Monthly price movements'),470);txt(860,364,T('Gegenüber Vormonatsstichprobe','Versus previous monthly sample'),12,'muted',false,300,'right')
    local ups,downs={},{};for _,r in ipairs(D.leaders(s)) do if r.change>0 then ups[#ups+1]=r elseif r.change<0 then table.insert(downs,1,r)end end
    for j,list in ipairs({ups,downs}) do local x=60+(j-1)*409;arrow(x+8,413,j==1 and 'up' or 'down',13,j==1 and 'positive' or 'red',false);txt(x+20,404,j==1 and T('Größte Gewinner','Top gainers') or T('Größte Verlierer','Top losers'),15,j==1 and 'positive' or 'red',true,250);txt(x+390,407,T('Veränderung','Change'),12,'muted',false,105,'right');ln(x,431,x+390,431,'border')
        for i=1,math.min(5,#list) do local r=list[i];local y=439+(i-1)*50;goodIcon(r.name,x+3,y+8,27);txt(x+38,y+12,D.title(r.name),16,'white',true,147,nil,12,22);spark(s.goods[r.name],x+202,y+10,68,23);txt(x+389,y+12,pct(r.change),16,change(r.change),true,105,'right',12,22);ln(x,y+45,x+390,y+45,'border');hit(u,x,y,390,45,function()marketSelect(u,r.name)end) end
        if #list==0 then txt(x+3,452,T('Keine Daten'),15,'muted',false,380)end
    end
    ln(60,717,860,717,'border');title(60,739,T('Beobachtungsliste'),550);local watches=0;for _,g in pairs(s.goods)do if g.watch==1 then watches=watches+1 end end
    txt(60,767,D.num(watches)..' '..T('Waren unter Beobachtung','watched commodities'),13,'muted',false,540)
    btn(u,637,748,223,38,T('Beobachtete Waren','Watched commodities')..' →',function()u.tab=2;u.watchOnly=true;u.searchMarket='';u.offset=0 end)
    title(916,361,T('Aktuelle Schlagzeilen'),229);btn(u,1340,354,200,30,T('Alle Nachrichten')..' →',function()u.tab=3;u.filter='all';u.newsPage=0;u.newsSelected=nil end,'link')
    local src=D.currentNews(s,u.manager.uiArchive);if u.watchHeadlines then local a={};for _,v in ipairs(src)do if s.goods[v.name] and s.goods[v.name].watch==1 then a[#a+1]=v end end;src=a end
    for i=1,math.min(3,#src) do local a=src[i];local y=396+(i-1)*115;panel(916,y,624,103,'panel2');tag(931,y+12,newsType(a.kind),newsTag(a.kind),300);txt(1525,y+17,D.date(a.month),12,'muted',false,260,'right');para(931,y+40,D.headline(a),594,15,'white',true,2);local p=quote(u,a.name);local g=s.goods[a.name];local ch=g and U.currentChange(g,s.month,p);txt(931,y+81,D.title(a.name),12,'muted',false,400);txt(1525,y+79,pct(ch),14,change(ch),true,110,'right');hit(u,916,y,624,103,function()openStory(u,a)end) end
    if #src==0 then txt(931,410,T('Keine aktuellen ungelesenen Meldungen.'),15,'muted',false,590) end
    local scored,hits,err=D.forecastScore(u.manager.uiArchive);info(916,755,624,52,T('Prognoseprüfung','Forecast accuracy'),scored>0 and (D.num(hits)..' / '..D.num(scored)..T(' im Band · Abweichung ')..D.num(err,1)..' %') or T('Prognoseprüfung: noch keine abgeschlossenen 6-Monats-Prognosen.'))
    -- Existing watch-headline filter remains accessible.
    btn(u,1150,354,180,30,u.watchHeadlines and T('Nur beobachtet') or T('Alle Waren'),function()u.watchHeadlines=not u.watchHeadlines end,'link')
end
local function stock(s,name)
    local g=s.goods[name];local q=s.live and s.live.rows[name]
    if q then return math.min(q.plan.capacity,q.stock+q.pending),q.plan.target,q.plan.safety,q.plan.capacity,q.desired,q end
    if g.ledgerActive==1 and g.ledgerMonth==s.month-1 and W.ledgerApplies(s,name) then return g.tradeStock,g.tradeTargetLitres,g.tradeSafety,g.tradeCapacityLitres,g.tradeExpectedUse,nil end
end
local function listSide(u,s,names,industry)
    local field=industry and 'industryName' or 'selected';local off=industry and 'industryOffset' or 'offset';local per=8
    panel(40,226,310,600);title(56,244,industry and T('Produkte','Products') or T('Waren','Commodities'),150);txt(332,248,#names..' '..T('Treffer','results'),12,'muted',false,120,'right')
    search(u,industry and 'searchIndustry' or 'searchMarket',56,274,278,industry and T('Produkt suchen')..' …' or T('Ware suchen')..' …')
    if not industry then segment(u,56,323,{{false,T('Alle'),function()u.watchOnly=false;u.offset=0 end},{true,T('Beobachtet'),function()u.watchOnly=true;u.offset=0 end}},u.watchOnly==true,278) end
    local found;for i,name in ipairs(names) do if name==u[field] then found=i;break end end
    if not found then u[field]=names[1];found=1 end
    if industry and not u.designIndustryInit or not industry and not u.marketListInitialised then u[off]=math.floor((found-1)/per)*per;u.designIndustryInit=true;u.marketListInitialised=true end
    u[off]=safeOffset(u[off],#names,per)
    local ys=industry and 340 or 397;local rh=industry and 55 or 46
    txt(66,ys-24,industry and T('Produkt','Product') or T('Ware','Commodity'),12,'muted',false,150);txt(322,ys-24,Locale.priceUnit(),11,'muted',false,130,'right')
    for i=u[off]+1,math.min(#names,u[off]+per) do local name=names[i];local y=ys+(i-u[off]-1)*rh;local active=u[field]==name;local price=quote(u,name);local ch=U.currentChange(s.goods[name],s.month,price)
        if active then box(55,y,280,rh-3,'select','selectBorder',6) end
        goodIcon(name,65,y+8,28);txt(99,y+7,D.title(name),14,active and 'green' or 'white',true,141);txt(99,y+25,category(s,name),11,'muted',false,141)
        txt(322,y+7,Locale.money(price,0,false),14,'white',true,78,'right');txt(322,y+25,pct(ch),11,change(ch),false,78,'right')
        hit(u,55,y,280,rh-3,function()u[field]=name;u.inputOffset=0;u.flowOffset=0 end)
    end
    ln(56,785,334,785,'border');pageNav(u,56,789,278,u[off],#names,per,function(v)u[off]=v;u[field]=names[v+1] end)
    if #names==0 then txt(66,ys+5,T('Keine Treffer'),14,'muted',false,250)end
    return u[field]
end
-- Chart-specific colors are authored in display sRGB, then converted to
-- linear space just like filled rectangles. This keeps grid and bounds subtle.
local function plotLine(x,y,x2,y2,c,thickness)
    B.line(X(x),Y(y),X(x2),Y(y2),U.fillColor(co(c)),(thickness or 1)*YS)
end
local function plotPoint(x,y,size,color)
    glyph('point',x,y,size,color)
end
-- Preserve one continuous dash rhythm across segment/month boundaries.
local function dashedPath(points,dash,gap,color,thickness)
    local cycle=dash+gap;local phase=0
    for i=2,#points do
        local a,z=points[i-1],points[i];local dx,dy=z[1]-a[1],z[2]-a[2]
        local length=math.sqrt(dx*dx+dy*dy);local at=0
        while at<length-0.00001 do
            local on=phase<dash;local span=math.min(length-at,(on and dash or cycle)-phase)
            if span<0.00001 then phase=on and dash or 0
            else
                if on then plotLine(a[1]+dx*at/length,a[2]+dy*at/length,a[1]+dx*(at+span)/length,a[2]+dy*(at+span)/length,color,thickness) end
                at=at+span;phase=(phase+span)%cycle
                if cycle-phase<0.00001 then phase=0 elseif math.abs(phase-dash)<0.00001 then phase=dash end
            end
        end
    end
end
local function chart(x,y,w,h,graph,s,area)
    if not graph then txt(x+22,y+h/2,T('Noch keine historischen Messwerte verfügbar.'),15,'muted',false,w-44);return end
    local l,r,t,b=x+66,x+w-18,y+13,y+h-30
    local function px(m)return l+(m-graph.first)/math.max(1,graph.last-graph.first)*(r-l) end
    local function py(v)return b-(v-graph.low)/math.max(.00001,graph.high-graph.low)*(b-t) end
    local future=graph.forecast;local anchor=future and {month=s.month,price=graph.currentPrice,low=graph.currentPrice,high=graph.currentPrice}
    local mid,upper,lower={},{},{}
    if anchor then
        local prev=anchor;mid[1]={px(prev.month),py(prev.price)};upper[1]={px(prev.month),py(prev.high)};lower[1]={px(prev.month),py(prev.low)}
        -- Screen-aware narrow strips form the actual interpolated model band.
        -- Keep the rendering budget bounded even at 4K/ultrawide resolutions.
        local target=math.max(1/((g_screenWidth or 1920)*XS),(r-l)/850,1)
        for _,q in ipairs(future) do
            local x1,x2=px(prev.month),px(q.month);local count=math.max(1,math.ceil((x2-x1)/target));local strip=(x2-x1)/count
            for i=0,count-1 do
                local a=(i+.5)/count;local yy=py(prev.high+(q.high-prev.high)*a);local yy2=py(prev.low+(q.low-prev.low)*a)
                local sx=x1+strip*i;R(sx,yy,math.min(x2-sx,strip+.12),yy2-yy,'band')
            end
            mid[#mid+1]={x2,py(q.price)};upper[#upper+1]={x2,py(q.high)};lower[#lower+1]={x2,py(q.low)};prev=q
        end
    end
    -- The muted grid remains readable across the band, without overpowering it.
    for i=0,4 do local v=graph.low+(graph.high-graph.low)*i/4;local yy=py(v);plotLine(l,yy,r,yy,'chartGrid',1);txt(l-10,yy-6,area and D.num(v,1) or Locale.money(v,0,false),12,'muted',false,62,'right',10)end
    local step=math.max(1,math.ceil((graph.last-graph.first)/8));for m=graph.first,graph.last do if m==graph.last or m==s.month or ((m-graph.first)%step==0 and (area or math.abs(m-s.month)>=step*.8) and graph.last-m>=step*.65) then
        local xx=math.max(x+36,math.min(x+w-37,px(m)));txt(xx,b+10,m==s.month and not area and T('Heute') or D.months[m%12+1],11,'muted',false,73,'center',10) end end
    if anchor then
        for i=2,#upper do plotLine(upper[i-1][1],upper[i-1][2],upper[i][1],upper[i][2],'bandEdge',1);plotLine(lower[i-1][1],lower[i-1][2],lower[i][1],lower[i][2],'bandEdge',1) end
        dashedPath({{px(s.month),t},{px(s.month),b}},4,5,'chartToday',1)
        dashedPath(mid,9,6,'chartForecast',1.9)
    end
    local prev,today
    for _,p in ipairs(graph.points or {}) do
        if prev and p.month==prev.month+1 then plotLine(px(prev.month),py(prev.price),px(p.month),py(p.price),'green',2.2) end
        if p.live then today=p else plotPoint(px(p.month),py(p.price),6,'green') end
        prev=p
    end
    -- One centered marker, shared by historical line and forecast origin.
    if today then plotPoint(px(today.month),py(today.price),10,'green')
    elseif anchor then plotPoint(px(anchor.month),py(anchor.price),10,'green') end
end
local function changeText(ch)return E.valid(ch) and pct(ch)..' · '..T('zum Vormonat','vs. previous month') or T('Keine Vormonatsstichprobe')end
local function detailHeader(u,s,name,tab)
    goodIcon(name,371,231,36);txt(417,231,D.title(name),25,'white',true,650);txt(417,261,category(s,name)..' · '..(L.mode(s,name)=='estimated' and T('Geschätzte Mengenbilanz','Estimated volume balance') or L.mode(s,name)=='forage' and T('Gemeinsamer Futtermarkt','Shared forage market') or L.mode(s,name)=='migration' and T('Literbilanz ab nächstem Monat','Volume balance next month') or T('Regionaler Markt','Regional market')),13,'muted',false,670)
    segment(u,1124,232,{{'market',T('Marktlage'),function()u.planning=false;u.flowDetail=false end},{'balance',T('Warenbilanz','Balance'),function()u.planning=false;u.flowDetail=true;if u.flowLive==nil then u.flowLive=true end end},{'planning',T('Planung'),function()u.planning=true;u.flowDetail=false end}},tab,436)
end
local function horizonControl(u,x,y,w)
    local a={};for _,h in ipairs({6,12,24}) do a[#a+1]={h,'+'..h..' M',function()u.forecastHorizon=h end}end
    segment(u,x,y,a,u.forecastHorizon or 6,w)
end
local function statusFor(st,target,safety)
    if not E.valid(st) or not E.valid(target) or target<=0 then return '–','muted' end
    return U.stockStatus(st,target,safety or 0)
end
local function balance(u,s,name,g,f)
    local st,target,safety,cap,desired,q=stock(s,name);local status,col=statusFor(st,target,safety)
    metrics(370,286,1190,{{T('Handelslager'),litres(st),q and T('inkl. erfasster Zuflüsse','incl. recorded inflows') or T('Letzte Monatsabrechnung','Last monthly settlement')},{T('Dynamischer Zielbestand'),litres(target),T('Sicherheitsreserve')..' '..litres(safety)},{T('Versorgungsstatus','Supply status'),status,pct0(ratio(st,target))..' · '..T('Zielbestand','target'),col}})
    local mode=u.flowHistory and 'history' or u.flowSupply and 'stock' or u.flowLive and q and 'live' or 'month'
    local a={};for _,v in ipairs({{'live','Live'},{'month',T('Monat')},{'stock',T('Lager')},{'history',T('Verlauf')}})do if v[1]~='live' or q then a[#a+1]={v[1],v[2],function()u.flowLive=v[1]=='live';u.flowSupply=v[1]=='stock';u.flowHistory=v[1]=='history';u.flowOffset=0 end}end end
    title(370,398,mode=='live' and T('Laufende Warenbilanz','Live commodity balance') or mode=='stock' and T('Lagerplanung') or mode=='history' and T('Historische Warenströme','Historical commodity flows') or T('Letzter abgeschlossener Monat','Last settled month'),765);segment(u,1160,390,a,mode,400)
    if mode=='history' then
        panel(370,437,1190,389);local hist=g.tradeHistory or {};local off=safeOffset(u.flowOffset,#hist,8);u.flowOffset=off
        local cols={390,645,825,1005,1185,1538};local labels={T('Monat'),T('Erzeugung'),T('Bedarf'),T('Gedeckt'),T('Fehlbedarf'),T('Handelslager')};for i,l in ipairs(labels)do txt(cols[i],454,l,13,'muted',true,165,i==1 and 'left' or 'right')end
        for i=1,math.min(8,#hist-off)do local r=hist[#hist-off-i+1];local y=481+(i-1)*35;txt(cols[1],y,D.date(r.month),14,'white',true,180);for j,v in ipairs({r.harvest,r.desired,r.bought,r.unmet,r.stock})do txt(cols[j+1],y,litres(v),14,j==4 and v>0 and 'red' or 'white',false,165,'right')end;ln(390,y+28,1538,y+28,'border')end
        if #hist==0 then txt(390,494,T('Noch keine historischen Mengenbilanzen gespeichert.'),15,'muted')end;pageNav(u,390,786,1148,off,#hist,8,function(v)u.flowOffset=v end);return
    end
    if mode=='stock' then
        panel(370,437,1190,389)
        if not st or not target or target<=0 or not cap or cap<=0 then txt(390,462,T('Noch keine dynamische Lagerplanung verfügbar.','Dynamic stock planning is not available yet.'),16,'muted');return end
        title(388,455,T('Handelsbestand und Schwellenwerte','Trade stock and thresholds'))
        tag(1410,450,status,col,132)
        txt(388,500,litres(st),33,'white',true,450);txt(1542,521,T('Kapazität')..' '..litres(cap),14,'muted',false,430,'right')
        bar(388,555,1154,ratio(st,cap),'green',18)
        for i,v in ipairs({{safety,T('Sicherheitsreserve'),'red'},{target,T('Zielbestand','Target stock'),'white'}})do local mx=388+1154*math.max(0,math.min(1,v[1]/cap));ln(mx,547,mx,581,v[3],2);local tx=math.max(535,math.min(1395,mx));local yy=i==1 and 592 or 610;txt(tx,yy,v[2]..' · '..litres(v[1]),12,v[3],false,292,'center')end
        txt(388,592,'0 l',12,'muted');txt(1542,592,litres(cap),12,'muted',false,124,'right')
        local a=q and q.plan
        local left={{T('Fehlmenge zum Ziel'),litres(math.max(0,target-st)),'amber'},{T('Geplanter Monatsbedarf','Planned monthly demand'),litres(desired)},{T('Zusatzbestellung (Monatsplan)'),litres(a and a.restock or g.tradeRestockOrder)}}
        local right={{T('Einkaufsplan','Procurement plan'),litres(a and a.procurement or g.tradeProcurement)},{T('Erwartetes Angebot nächster Monat'),litres(a and a.expected or g.tradeExpectedDelivery)},{T('Vorratsreichweite'),n(ratio(st,desired),1,T(' Monate')),'green'}}
        if u.stockMore then
            left={{T('KI-Hoflager / Kapazität'),litres(q and q.farm or g.farmStock)..' / '..litres(q and q.farmCap or g.tradeFarmCapacity)},{T('Direktvorrat: Verbraucher / Industrie'),litres(q and ((q.directConsumerStock or 0)+(q.directConsumerPending or 0)) or g.directConsumerStock)..' / '..litres(q and ((q.directIndustryStock or 0)+(q.directIndustryPending or 0)) or g.directIndustryStock)},{T('Handelsüberschuss über Ziel'),litres(math.max(0,st-target))}}
            right={{T('Geplanter Monatsbedarf','Planned monthly demand'),litres(desired)},{T('Handelsbestand','Trade stock'),litres(st)},{T('Dynamischer Zielbestand'),litres(target)}}
        end
        rows(388,630,559,left,34);rows(983,630,559,right,34)
        box(388,758,1154,48,'tagGreen','selectBorder',7);txt(402,773,T('Zieldefizit ist kein akuter Fehlbedarf.','A stock target deficit is not an acute shortage.'),13,'green',true,831);btn(u,1330,766,198,32,u.stockMore and T('Übersicht') or T('Weitere Lagerdaten','More stock data'),function()u.stockMore=not u.stockMore end,'link');return
    end
    if mode=='month' then q=nil;local settled=g.ledgerActive==1 and g.ledgerMonth==s.month-1 and W.ledgerApplies(s,name)
        panel(370,437,1190,389);title(390,454,T('Warenbilanz · letzter abgeschlossener Monat'))
        if not settled then para(390,494,W.ledgerApplies(s,name) and T('Erste Mengenabrechnung steht aus. Einen Spielmonat abwarten.') or T('Für diese Ware existiert noch keine vollständige Mengenbilanz. Preis- und Industrieindizes sind weiterhin verfügbar.'),1130,16,'muted',false,4);return end
        local direct=(g.directConsumerUsed or 0)+(g.directIndustryUsed or 0)
        rows(390,485,557,{{T('Handelslager zu Beginn'),litres(g.tradeOpening)},{T('KI-Angebot / geliefert'),litres(g.tradeOffer)..' / '..litres(g.virtualSold)},{T('Spieler: Handel / direkt'),litres(g.tradePlayer)..' / '..litres((g.directConsumerReceived or 0)+(g.directIndustryReceived or 0))},{T('Bedarf / tatsächlich gedeckt'),litres(g.lastDesired)..' / '..litres(g.virtualBought)},{T('Ungedeckter Bedarf'),litres(g.virtualUnmet),g.virtualUnmet>0 and 'red' or 'green'},{T('Export / Import','Export / import'),litres(g.tradeExport)..' / '..litres(g.tradeImports or 0)},{T('Handelslager am Ende'),litres(g.tradeStock)},{T('Hoflager / Erzeugung'),litres(g.farmStock)..' / '..litres(g.lastHarvest)}},37)
        title(968,485,T('Erwartete Warenströme'));txt(968,512,T('Keine garantierten Mengen','No guaranteed quantities'),12,'muted')
        for i,h in ipairs({1,3,6})do local v=f and f[h] and f[h].flow;local y=544+(i-1)*69;txt(968,y,'+'..h..' M · '..(v and litres(v.stock) or '–'),16,'white',true,550);txt(968,y+23,T('Bedarf')..' '..litres(v and v.desired)..' · '..T('Fehlbedarf')..' '..litres(v and v.unmet),13,'muted',false,570)end
        txt(968,772,T('Direkt gedeckt','Directly fulfilled')..': '..litres(direct),13,'muted',false,560);return
    end
    panel(370,437,1190,207);title(387,450,T('Warenfluss','Commodity flow')..' · '..s.live.slot..' / 12 '..T('Intervalle','intervals'),780)
    txt(1543,453,T('Regionale Modellmengen','Regional model quantities'),12,'muted',false,360,'right')
    local directC=q.directConsumerUsed or 0;local directI=q.directIndustryUsed or 0
    local function node(x,y,w,lab,val)box(x,y,w,57,'panel2','buttonBorder',7);txt(x+13,y+8,lab,12,'muted',false,w-26);txt(x+13,y+27,litres(val),19,'white',true,w-26)end
    node(390,487,365,T('KI-Lieferungen','AI deliveries'),q.sold);node(390,553,365,T('Spielerlieferungen','Player deliveries'),q.player+q.pending)
    node(1100,487,440,T('Endverbrauch','Consumer usage'),math.max(0,q.consumed-directC));node(1100,553,440,T('Industrieverbrauch','Industrial usage'),math.max(0,q.used-directI))
    box(825,489,220,119,'select','selectBorder',7);txt(840,502,T('Zentrales Handelslager','Central trade stock'),12,'muted',false,190);txt(840,525,litres(st),24,'white',true,190);txt(840,558,T('Zielbestand','Target')..': '..litres(target),12,'muted',false,190);bar(840,584,190,ratio(st,target),col)
    arrow(790,546,'right',27,'green',false);arrow(1070,546,'right',27,'green',false)
    txt(387,625,T('Direktverbrauch getrennt','Direct usage separate')..': '..litres(directC)..' / '..litres(directI)..' · '..T('Offene Zuflüsse','Pending inflows')..': '..litres(q.pending),12,'muted',false,1150)
    panel(370,657,589,169);panel(971,657,589,169);title(387,672,T('Bestandsbewegung','Stock movement'));title(988,672,T('Bedarfsdeckung','Demand coverage'))
    rows(387,692,555,{{T('Bestand bei Monatsbeginn','Opening stock'),litres(q.opening)},{T('Lieferungen gesamt','Total deliveries'),litres(q.sold+q.player+q.pending)},{T('Verbrauch gesamt','Total usage'),litres(q.bought)},{T('Bestand aktuell','Current stock'),litres(st)}},31)
    rows(988,692,555,{{T('Bedarf bisher','Demand so far'),litres(q.demandSoFar)},{T('Gedeckt'),litres(q.bought),'green'},{T('Ungedeckter Bedarf'),litres(q.unmet),q.unmet>0 and 'red' or 'green'},{T('Regionaler Abfluss'),litres(q.exports)}},31)
end
local function planning(u,s,name,g,p,f)
    local sow,harv,source=L.planning(s,name,u.manager.nativePlanting);local best,after
    if f and #f>0 then for i,v in ipairs(f) do if not best or v.price>best.price then best=v end;if harv and i>=harv and (not after or v.price>after.price)then after=v end end end
    local h=harv and f and (harv>0 and f[harv] or {price=p,month=s.month,low=p,high=p})
    local peak=best and p and p>=best.price and {price=p,month=s.month} or best
    metrics(370,286,1190,{{T('Marktpreis heute','Market price today'),money(p),Locale.priceUnit()},{T('Bestes prognostiziertes Fenster','Best projected window'),money(peak and peak.price),peak and D.date(peak.month) or T('Keine Prognose'),'green'},{T('Preis bei nächster Ernte','Price at next harvest'),money(h and h.price),harv and D.date(s.month+harv) or T('Nicht zutreffend','Not applicable')}})
    panel(370,398,1190,315);title(388,414,T('Strategische Anbau- und Verkaufsplanung','Strategic crop and sales planning'),900);horizonControl(u,1313,405,230)
    txt(388,444,T('Preis-Szenario · abhängig von Ernte, Nachfrage und Marktbedingungen','Price scenario · dependent on harvest, demand and market conditions'),13,'muted',false,900)
    local graph
    if f and p and #f>0 then local lo,hi=p,p;for _,v in ipairs(f)do lo=math.min(lo,v.low);hi=math.max(hi,v.high)end;local pad=math.max((hi-lo)*.1,1);graph={first=s.month,last=f[#f].month,low=math.max(0,lo-pad),high=hi+pad,points={},forecast=f,currentPrice=p}end
    chart(388,469,1155,138,graph,s)
    local dist=W.harvestDistance(s,name);local cards={{T('Nächste Aussaat','Next planting'),sow and D.date(s.month+sow) or '–',source=='native-planting' and T('Spielkalender','Game calendar') or T('Modellkalender','Model calendar')},{T('Nächstes Erntefenster','Next harvest window'),harv and D.date(s.month+harv) or dist and D.date(s.month+dist) or '–',T('Nach Aussaat / Modell','After planting / model')},{T('Bestes Fenster ab Ernte','Best window after harvest'),after and D.date(after.month) or '–',after and money(after.price) or T('Horizont erweitern')}}
    for i,v in ipairs(cards)do local x=388+(i-1)*388;box(x,618,373,77,'panel2','buttonBorder',7);txt(x+12,627,v[1],12,'muted',false,349);txt(x+12,646,v[2],21,'white',true,349);txt(x+12,675,v[3],12,'muted',false,349)end
    panel(370,726,1190,100);title(388,741,T('Planungshinweis','Planning note'))
    local hint=best and p and best.price>p*1.08 and T('Vorhandene Ware: Einlagern kann sich lohnen, falls Lagerkosten und Liquidität es erlauben.') or best and T('Vorhandene Ware: Aktueller Verkauf kann gegenüber Lagerung attraktiv sein.') or T('Prognose einschalten, um Verkaufsfenster zu vergleichen.')
    para(388,770,hint..' '..T('Erwartungen, keine Preisgarantie.'),885,14,'muted',false,2);btn(u,1330,761,212,38,T('Passende Verträge','Matching contracts')..' →',function()contractSearch(u,name)end,'primary')
end
local function markets(u,s)
    pagehead(T('Warenmärkte'),T('Preise, Warenströme und Betriebsplanung je Ware','Prices, commodity flows and farm planning'))
    local names=U.filterNames(u.names,u.searchMarket);if u.watchOnly then local a={};for _,n in ipairs(names)do if s.goods[n].watch==1 then a[#a+1]=n end end;names=a end
    local name=listSide(u,s,names,false);if not name then return end;local g=s.goods[name];local p=quote(u,name);local h=u.forecastHorizon or 6;local f=forecast(u,s,name,p,h);local last=f and f[#f];local delta=last and p and p>0 and (last.price/p-1)*100;local ch=U.currentChange(g,s.month,p);local st,target,safety,cap,desired,q=stock(s,name)
    btn(u,1405,172,155,38,g.watch==1 and '★ '..T('Beobachtet') or '☆ '..T('Beobachten'),function()g.watch=g.watch==1 and 0 or 1 end,g.watch==1 and 'active' or nil)
    detailHeader(u,s,name,u.planning and 'planning' or u.flowDetail and 'balance' or 'market')
    if u.planning then planning(u,s,name,g,p,f);return end;if u.flowDetail then balance(u,s,name,g,f);return end
    local status,col=statusFor(st,target,safety)
    metrics(370,286,1190,{{T('Marktpreis')..' · '..Locale.priceUnit(),money(p),changeText(ch),'white',change(ch)},{T('Ausblick','Outlook')..' · +'..h..' '..T('Monate','months'),money(last and last.price),pct(delta)..' · '..T('Modellmedian','Model median'),change(delta)},{E.valid(st) and T('Regionaler Handelsbestand','Regional trade stock') or T('Lagerindex'),E.valid(st) and litres(st) or s.balanceEnabled and pct0(g.stock) or '–',E.valid(st) and pct0(ratio(st,target))..' · '..T('Zielbestand','target') or T('Index · keine Literbilanz','Index · no litre balance'),col}})
    panel(370,397,1190,276);title(387,411,T('Preisverlauf und Prognose','Price history and forecast'),630);local ranges={};for _,r in ipairs({3,12,36})do ranges[#ranges+1]={r,r..' M',function()u.range=r;if u.manager.chartRange then u.manager:chartRange(r)end end}end;segment(u,1042,406,ranges,u.range,218);horizonControl(u,1270,406,273)
    plotLine(389,458,410,458,'green',2.2);txt(418,451,T('Historie & heute','History & today'),12,'muted',false,128);dashedPath({{552,458},{573,458}},9,6,'chartForecast',1.9);txt(581,451,T('Prognose','Forecast'),12,'muted',false,80);box(675,452,16,11,'band','bandEdge',2);txt(699,451,T('Modellband','Model band'),12,'muted',false,130)
    btn(u,1323,444,220,27,(u.showForecast and (W.forecastPending(s) and not f and T('Berechnung läuft','Calculating') or T('Prognose an')) or T('Prognose aus'))..' · '..Locale.priceUnit(),function()u.showForecast=not u.showForecast end,'link')
    chart(387,475,1156,181,Chart.layout(g.history or {},s.month,f,p,u.range,true),s)
    panel(370,687,589,139);panel(971,687,589,139);title(387,703,T('Versorgung','Supply'),370);tag(780,700,status,col,161)
    txt(387,737,T('Zielbestand','Target stock')..' '..litres(target),13,'muted',false,440);txt(941,737,pct0(ratio(st,target)),14,'white',true,95,'right');bar(387,760,555,ratio(st,target),col);txt(387,786,T('Sicherheitsreserve')..' '..litres(safety),12,'muted',false,314);txt(941,786,n(ratio(st,desired),1,T(' Monate'))..' · '..T('Vorratsreichweite'),12,'muted',false,215,'right')
    title(988,703,T('Warenströme','Commodity flows'),380);btn(u,1385,697,157,30,T('Bilanz','Balance')..' →',function()u.flowDetail=true;u.flowLive=q~=nil end,'link')
    local values=q and {q.sold,q.player+q.pending,q.bought} or g.virtualMonth==s.month-1 and {g.virtualSold,g.tradePlayer,g.virtualBought} or {}
    for i,label in ipairs({T('KI-Lieferungen','AI deliveries'),T('Spielerzufluss','Player inflow'),T('Verbrauch','Usage')})do local x=988+(i-1)*190;txt(x,740,label,12,'muted',false,185);txt(x,760,litres(values[i]),19,'white',true,180)end
    txt(988,802,T('Reale Verkäufe')..' '..litres(g.sold)..' · '..money(g.paid,2)..' · '..T('Vormonat','Previous month')..' '..litres(g.lastSold),12,'muted',false,555)
end
local function news(u,s)
    local archive=u.manager.uiArchive;local cur=D.currentNews(s,archive)
    pagehead(T('Marktnachrichten','Market news'),T('Ereignisse, Gerüchte, Analysen und ihre wirtschaftlichen Folgen','Events, rumors, analyses and their economic effects'))
    local filters={};for _,v in ipairs({{'all',T('Alle')},{'active',T('Aktuell','Current')},{'event',T('Ereignisse')},{'rumor',T('Gerüchte')},{'analysis',T('Analysen')},{'history',T('Historie')}})do filters[#filters+1]={v[1],v[2],function()u.filter=v[1];u.newsPage=0;u.newsSelected=nil;u.readDetail=nil;u.articlePage=0 end}end
    segment(u,1004,172,filters,u.filter,556)
    local a={};if u.filter=='active' then a=cur else for i=#archive.news,1,-1 do local v=archive.news[i];if D.newsVisible(s,v,u.filter) then a[#a+1]=v end end end
    local offset=safeOffset((u.newsPage or 0)*5,#a,5);local visible=false;for i,v in ipairs(a)do if v==u.newsSelected then offset=math.floor((i-1)/5)*5;visible=true;break end end
    u.newsPage=offset/5;if not visible and u.readDetail~=u.newsSelected then u.newsSelected=a[offset+1] end;if not u.newsSelected then u.newsSelected=a[offset+1] end
    panel(40,226,390,600);title(56,244,T('Meldungen','Stories'),212);txt(412,248,#a..' '..T('Meldungen','stories'),12,'muted',false,120,'right')
    local labels={active=T('Laufend'),pending=T('Offen'),confirmed=T('Bestätigt'),denied=T('Widerlegt'),expired=T('Beendet')}
    for i=offset+1,math.min(#a,offset+5)do local v=a[i];local y=278+(i-offset-1)*99;local active=v==u.newsSelected;box(54,y,362,91,active and 'select' or 'panel',active and 'selectBorder' or 'border',7)
        tag(66,y+9,newsType(v.kind),newsTag(v.kind),150);txt(402,y+14,D.date(v.month),11,'muted',false,178,'right')
        para(66,y+37,D.headline(v),336,14,'white',true,2);txt(66,y+75,D.title(v.name)..' · '..(labels[D.newsStatus(s,v)] or ''),11,'muted',false,336)
        hit(u,54,y,362,91,function()u.newsSelected=v;u.newsDetail='article';u.articlePage=0;u.newsFacts=false;D.markRead(v);u.readDetail=v.read and v or nil end)
    end
    pageNav(u,56,789,356,offset,#a,5,function(v)u.newsPage=v/5;u.newsSelected=nil;u.readDetail=nil;u.articlePage=0 end)
    panel(446,226,1114,600);local v=u.newsSelected;if not v then txt(472,260,T('Keine Meldungen für diesen Filter.'),17,'muted');return end
    local article=D.article(v);local tracking=D.impact(s,archive,v);local outcome=D.newsStatus(s,v);local p=quote(u,v.name);local f=s.forecastEnabled and B.forecastFor(u,v.name,p,6)
    if v.kind=='rumor' and (outcome=='confirmed' or outcome=='denied')then article.lead=(outcome=='confirmed' and T('Nachtrag: Die Vorwarnung hat sich bestätigt. ') or T('Nachtrag: Die Vorwarnung wurde widerlegt. '))..T('Der folgende Bericht dokumentiert die ursprüngliche Einschätzung.') end
    if tracking.links and tracking.links~='' then local names={};for name in tracking.links:gmatch('[^,]+')do if #names<3 then names[#names+1]=D.title(name)end end;article.impact=article.impact..T(' Mögliche Folgeprodukte: ')..table.concat(names,', ')..'.' end
    local t=tag(472,246,newsType(v.kind),newsTag(v.kind));txt(484+t,251,D.date(v.month)..' · '..(labels[outcome] or ''),13,'muted',false,605)
    segment(u,1230,240,{{'article',T('Artikel'),function()u.newsDetail='article' end},{'forecast',T('Preisausblick & Daten'),function()u.newsDetail='forecast' end}},u.newsDetail=='forecast' and 'forecast' or 'article',304)
    para(472,292,article.title,1062,24,'white',true,2);txt(472,351,article.source..' · '..D.title(v.name),13,'muted',false,1062);ln(472,374,1534,374,'border')
    if u.newsDetail=='forecast' then
        local cards={{472,T('Marktreaktion','Market reaction'),{{T('Gesamtpreis seit erster Meldung'),pct(tracking.observed),change(tracking.observed)},{T('Isolierter Effekt · letzte Abrechnung'),outcome=='denied' and T('Nicht eingetreten') or pct(tracking.effect),'amber'},{T('Ursprünglicher Ausblick +6 M.'),pct(tracking.forecast)},{T('Abweichung Ist / Prognose +6 M.'),tracking.scored and pct(tracking.forecastError) or T('Noch nicht auswertbar')}}},{1012,T('Aktueller Marktausblick','Current outlook'),{{'+1 M',money(f and f[1] and f[1].price)},{'+3 M',money(f and f[3] and f[3].price)},{'+6 M',money(f and f[6] and f[6].price)},{T('Modellband','Model band')..' +6 M',f and f[6] and Locale.moneyRange(f[6].low,f[6].high) or '–'}}}}
        for _,c in ipairs(cards)do panel(c[1],388,522,225,'panel2');title(c[1]+17,406,c[2]);rows(c[1]+17,444,488,c[3],39)end
        info(472,629,1062,100,T('Einordnung','Context'),D.forecastExplanation(s,v.name,f,p))
        if u.newsFacts then panel(472,388,1062,341);title(489,405,T('Daten zur Veröffentlichung'));local ff=article.facts or {};rows(489,440,1028,ff,37) end
        btn(u,840,770,245,38,u.newsFacts and T('Preisausblick & Daten') or T('Daten zur Veröffentlichung'),function()u.newsFacts=not u.newsFacts end)
    else
        local lines={};local sections={{T('Was passiert?','What is happening?'),article.lead..' '..article.why},{T('Auswirkungen auf den Markt','Market impact'),article.impact},{T('Wie geht es weiter?','What happens next?'),article.outlook}}
        if v.kind=='analysis' then sections[#sections+1]={T('Heutiger Ausblick & Vermarktung'),D.analysisOutlook(s,v.name,f,p)}end
        for _,part in ipairs(sections)do lines[#lines+1]={part[1],true};for _,row in ipairs(wrap(part[2],15,716,false))do lines[#lines+1]={row,false}end;lines[#lines+1]={'',false} end
        local off=safeOffset((u.articlePage or 0)*15,#lines,15);u.articlePage=off/15
        for i=off+1,math.min(#lines,off+15)do local line=lines[i];txt(472,387+(i-off-1)*23,line[1],line[2] and 17 or 15,line[2] and 'white' or 'muted',line[2],716)end
        if #lines>15 then pageNav(u,472,738,716,off,#lines,15,function(o)u.articlePage=o/15 end)end
        ln(1220,386,1220,734,'border');txt(1240,389,T('PREISREAKTION','PRICE REACTION'),12,'muted',true,294);txt(1240,415,pct(tracking.observed),33,change(tracking.observed),true,294);para(1240,460,T('Gesamtpreis seit erster Meldung'),294,13,'muted',false,3)
        rows(1240,526,294,{{T('Isolierter Effekt','Isolated effect'),pct(tracking.effect),'amber'},{T('Aktueller Preis','Current price'),money(p)},{T('Bestand','Stock'),litres(s.goods[v.name] and stock(s,v.name))}},37)
        para(1240,650,T('Gesamtbewegung ist nicht gleich Ereigniswirkung.','Total price movement is not the isolated event effect.'),294,12,'muted',false,4)
    end
    txt(472,794,T('Erwartungen, keine Preisgarantie.'),13,'muted',false,600);btn(u,1326,770,208,38,T('Zum Warenmarkt')..' →',function()marketSelect(u,v.name)end,'primary')
end
local function farming(u,s)
    local a,total,base=D.areaRows(s);pagehead(T('Regionale Landwirtschaft'),T('Virtuelle Flächenverteilung auf Basis der Karten- und Fruchtdaten','Virtual acreage based on map and crop data'));tag(1429,180,T('Regionalmodell','Regional model'),nil,130)
    metrics(40,226,1520,{{T('Erkannte Feldfläche'),n((s.fieldArea or 0)>0 and s.fieldArea or nil,2,' ha'),T('Kartengrundlage')},{T('Virtuell zugeteilt'),n(#a>0 and total or nil,2,' ha'),pct0(ratio(total,base))..' · '..T('Bezugsfläche','Reference area'),'green'},{T('Gras-/Restfläche'),n(base>0 and math.max(0,base-total) or nil,2,' ha'),T('Nicht zugeteilt','Unallocated')}})
    panel(40,342,892,484);panel(948,342,612,484);title(58,361,T('Anbauflächen nach Frucht','Acreage by crop'),490);txt(914,365,T('Flächenanteile am Modell','Model area shares'),12,'muted',false,350,'right')
    if #a==0 then txt(58,422,T('Virtuelle Landwirtschaft ist aus oder noch nicht verfügbar.'),16,'muted',false,855);return end
    local denominator=math.max(base,total,1);local palette={hex('A4C36C'),hex('D7AD6B'),hex('9B9D65'),hex('7EB8AE'),hex('D4C15F'),hex('BD8C73'),hex('78A75D')};local xx=58
    for i,r in ipairs(a)do local w=856*r.ha/denominator;R(xx,395,math.max(0,w-2),16,palette[(i-1)%#palette+1]);xx=xx+w end;R(xx,395,math.max(0,914-xx),16,'grid')
    local cols={58,345,472,621,914};local labels={T('Frucht','Crop'),T('Fläche','Area'),T('Anteil','Share'),T('Grundertrag / ha','Base yield / ha'),T('Erntepotenzial','Harvest potential')}
    for i,v in ipairs(labels)do txt(cols[i],430,v,12,'muted',true,i==1 and 200 or 140,i==1 and 'left' or 'right')end;ln(58,455,914,455,'border')
    local chosen;for _,r in ipairs(a)do if r.name==u.farmSelected then chosen=r end end;chosen=chosen or a[1];u.farmSelected=chosen.name
    local off=safeOffset((u.farmPage or 0)*7,#a,7);u.farmPage=off/7
    for i=off+1,math.min(#a,off+7)do local r=a[i];local y=456+(i-off-1)*45;if r==chosen then R(58,y,856,44,'select');R(58,y,3,44,'green')end
        goodIcon(r.name,66,y+8,27);txt(99,y+13,D.title(r.name),15,'white',true,116)
        for j,v in ipairs({n(r.ha,1,' ha'),pct0(r.ha/denominator),litres(r.yield),litres(r.potential)})do txt(cols[j+1],y+13,v,14,'white',false,j==4 and 230 or 120,'right')end;ln(58,y+44,914,y+44,'border');hit(u,58,y,856,44,function()u.farmSelected=r.name end)
    end
    pageNav(u,58,789,856,off,#a,7,function(v)u.farmPage=v/7 end)
    title(966,361,D.title(chosen.name)..' · '..T('Flächenentwicklung','Acreage trend'),470);tag(1458,359,T('Virtuell','Virtual'),nil,100);txt(966,402,T('Aktuelle Zuteilung','Current allocation'),13,'muted');txt(966,422,n(chosen.ha,2,' ha'),30,'white',true,340)
    local points,lo,hi={},math.huge,-math.huge;for _,v in ipairs((u.manager.uiArchive or {}).areas or {})do local ha=v.values[chosen.name];if ha then points[#points+1]={month=v.month,price=ha};lo=math.min(lo,ha);hi=math.max(hi,ha)end end
    if #points>1 then local pad=math.max(.15,(hi-lo)*.15);chart(966,467,573,170,{points=points,first=points[1].month,last=points[#points].month,low=math.max(0,lo-pad),high=hi+pad},s,true);txt(1540,436,n(points[#points].price-points[1].price,2,' ha'),14,change(points[#points].price-points[1].price),true,250,'right')
    else para(966,500,T('Weitere Monatswerte werden automatisch gespeichert.'),550,14,'muted',false,3)end
    local dist=W.harvestDistance(s,chosen.name);rows(966,644,574,{{T('Nächstes Erntefenster','Next harvest window'),dist and D.date(s.month+dist) or '–'},{T('Grundpotenzial pro ha','Base potential per ha'),litres(chosen.yield)},{T('Mögliche Gesamternte','Potential harvest'),litres(chosen.potential)}},34)
    txt(966,789,T('Keine Messung tatsächlicher Feldbestände.','Not actual field measurements.'),12,'muted',false,390);btn(u,1372,773,170,38,T('Warenmarkt','Market')..' →',function()marketSelect(u,chosen.name)end,'primary')
end
local function industry(u,s)
    pagehead(T('Industrie und Produktionsketten','Industry and production chains'),T('Regionale Produktionsmengen, Rohstoffbedarf und nachgelagerte Waren','Regional production, input demand and downstream commodities'))
    local all={};for _,name in ipairs(u.names)do if W.recipeMap(s,name) then all[#all+1]=name end end
    if not u.industryName then u.industryName=s.goods.FLOUR and 'FLOUR' or all[1]end
    local name=listSide(u,s,U.filterNames(all,u.searchIndustry),true);if not name then return end
    local g=s.goods[name];local p=quote(u,name);local f=s.forecastEnabled and B.forecastFor(u,name,p,6);local label,delta=B.direction(f,p)
    local q=s.live and s.live.rows[name];if q and not q.manufactured then q=nil end
    local measured=q or (g.quantityRef or 0)>0 and g.quantityMonth==s.month and s.liveEnabled;local made=measured and (q and q.produced or g.quantityMade);local planned=measured and (q and q.outputPlan or g.quantityPlan);local cap=measured and (q and s.live.capacity[name] or g.quantityCapacity)
    goodIcon(name,371,231,36);txt(417,231,D.title(name),25,'white',true,820);txt(417,261,measured and T('Virtuelle regionale Produktion','Virtual regional production') or T('Nur Kostenmodell · keine aktive Mengenkette'),13,'muted',false,834);btn(u,1352,232,208,38,T('Warenmarkt öffnen')..' →',function()marketSelect(u,name)end)
    metrics(370,286,1190,{{T('Marktpreis')..' · '..Locale.priceUnit(),money(p),T('Aktueller Marktpreis','Current market price')},{measured and T('Erzeugung bisher','Production so far') or T('Kosteneffekt'),measured and litres(made) or pct((g.chainCost-1)*100),measured and litres(planned)..' · '..T('Monatsplan','Monthly plan') or T('Verzögert')},{T('Ausblick','Outlook')..' +6 M',pct(delta),label,change(delta)}})
    local inputs={};if measured then local details=q and q.inputDetail or g.quantityDetails or {};for _,k in ipairs(L.keys(details))do inputs[#inputs+1]={name=k,wanted=details[k].wanted,used=details[k].used}end else inputs=D.drivers(s,name)end
    local out=D.downstream(s,name)
    panel(370,397,1190,235);title(388,412,T('Produktionskette','Production chain'),780);txt(1542,416,measured and T('Modellierte Warenströme','Modeled flows') or T('Kostenmodell','Cost model'),12,'muted',false,350,'right')
    local function node(x,y,lab,val,sub,good,cb)box(x,y,345,72,'panel2','buttonBorder',7);txt(x+13,y+8,lab,12,'muted',false,319);if good then goodIcon(good,x+13,y+26,26) end;txt(x+(good and 45 or 13),y+27,val,20,'white',true,good and 285 or 319);txt(x+13,y+53,sub,12,'muted',false,319);if cb then hit(u,x,y,345,72,cb)end end
    for i=1,math.min(2,#inputs)do local v=inputs[i];node(390,451+(i-1)*85,T('Rohstoff','Input'),D.title(v.name),measured and litres(v.used)..' · '..T('Verbraucht','Used') or pct(v.delta)..' · '..T('Modellimpuls','Model effect'),v.name,s.goods[v.name] and function()marketSelect(u,v.name)end or nil)end
    if #inputs==0 then node(390,451,T('Rohstoffe','Inputs'),T('Keine Daten'),T('Noch kein Intervall abgerechnet.'),nil)end
    local st=stock(s,name);node(1195,451,T('Handelslager'),litres(st),D.title(name),name,function()marketSelect(u,name)end)
    local function downstream(k)u.industryName=k;u.searchIndustry='';u.designIndustryInit=false;u.inputOffset=0 end
    if out[1] then node(1195,536,T('Weiterverarbeitung'),D.title(out[1]),#out>1 and '+'..(#out-1)..' '..T('weitere Produkte','more products') or T('Nachgelagertes Produkt','Downstream product'),out[1],function()downstream(out[1])end)else node(1195,536,T('Weiterverarbeitung'),T('Keine Daten'),T('Keine nachgelagerten Rezepte erkannt.'))end
    box(816,473,296,109,'select','selectBorder',8);txt(832,486,T('Produktion','Production'),12,'muted');goodIcon(name,832,505,30);txt(870,505,D.title(name),25,'white',true,225);txt(832,537,measured and litres(made)..' / '..litres(planned) or T('Kosteneffekt')..' '..pct((g.chainCost-1)*100),12,'muted',false,263);bar(832,559,263,measured and ratio(made,planned) or ratio(g.industryActivity,1))
    arrow(777,517,'right',27,'green',false);arrow(1154,517,'right',27,'green',false)
    panel(370,646,1190,180);title(388,663,T('Rohstoffbilanz','Input balance'),480);txt(1542,667,measured and T('Modellkapazität ')..litres(cap)..'/M' or T('Gewicht × Rohstoffabweichung','Weight × input price deviation'),12,'muted',false,650,'right')
    local cols={388,944,1256,1542};for i,v in ipairs({T('Rohstoff','Input'),measured and T('Bedarf bisher','Demand so far') or T('Gewicht','Weight'),measured and T('Verbraucht','Used') or T('Modellimpuls','Model effect'),measured and T('Deckung','Coverage') or ''})do txt(cols[i],698,v,12,'muted',true,320,i==1 and 'left' or 'right')end
    ln(388,721,1542,721,'border');local off=safeOffset(u.inputOffset,#inputs,2);u.inputOffset=off
    for i=off+1,math.min(#inputs,off+2)do local r=inputs[i];local y=728+(i-off-1)*30;goodIcon(r.name,388,y,22);txt(417,y,D.title(r.name),14,'white',true,410);txt(944,y,measured and litres(r.wanted) or pct0(r.weight),14,'white',false,250,'right');txt(1256,y,measured and litres(r.used) or pct(r.delta),14,'white',false,250,'right');txt(1542,y,measured and pct0(ratio(r.used,r.wanted)) or '',14,'green',true,240,'right');if s.goods[r.name] then hit(u,388,y,1154,27,function()marketSelect(u,r.name)end)end end
    pageNav(u,388,789,1154,off,#inputs,2,function(o)u.inputOffset=o end)
end
local function contracts(u,s)
    local m=u.manager;pagehead(T('Lieferverträge und Großaufträge','Delivery contracts and bulk orders'),T('Vertragsangebote, Lieferfortschritt und Abrechnung','Contract offers, delivery progress and settlement'))
    txt(1540,202,T('Passender LS25-Lieferauftrag hat Vorrang.','Matching FS25 delivery missions take priority.'),12,'muted',false,610,'right')
    if not m.contractOffers then return end
    local own=u.contractView=='own';local virtual=u.contractView=='virtual'
    local function reset()u.contractPage=0;u.contractItem=nil;u.offerItem=nil;u.confirmCancel=nil end
    segment(u,40,226,{{'offers',T('Angebote'),function()u.contractView='offers';reset()end},{'own',T('Meine Verträge'),function()u.contractView='own';reset()end},{'virtual',T('Regional / KI'),function()u.contractView='virtual';reset()end}},u.contractView or 'offers',600)
    txt(1168,240,T('Liefermodus','Delivery mode'),13,'muted',false,155)
    btn(u,1337,226,223,38,s.contractAuto==false and T('Freier Verkauf') or T('Automatische Zuordnung','Automatic assignment'),function()u.contractResult=m:contractCommand('toggle')end,s.contractAuto~=false and 'primary' or nil)
    if virtual then
        local plan=C.virtualPlan(s,s.live);local names=L.keys(plan);local success,failed,delivered,target=0,0,0,0
        for _,n in ipairs(names)do delivered=delivered+plan[n].delivered;target=target+plan[n].target end
        for _,v in pairs(s.contractVirtual or {})do success=success+(v.success or 0);failed=failed+(v.failed or 0)end
        local board=s.contractBoard or {};metrics(40,280,1520,{{T('KI-Aufträge übernommen','AI orders taken'),D.num(board.taken or 0),T('Auftragsmarkt','Order market')},{T('Offene Beschaffung','Open procurement'),litres(math.max(0,target-delivered)),T('Regionale Bedarfe','Regional demand')},{T('Erfüllte Aufträge','Fulfilled orders'),D.num(success),T('Historie','History'),'green'},{T('Abgelaufene Aufträge','Expired offers'),D.num(board.expired or 0),T('Auftragsmarkt','Order market'),'amber'}})
        panel(40,396,1520,430);title(58,414,T('Virtuelle KI-Beschaffung','Virtual AI procurement'),950);txt(1540,418,T('Keine zusätzlichen Warenbuchungen','No additional goods transactions'),12,'muted',false,500,'right')
        for i,v in ipairs({{58,T('Ware','Commodity')},{497,T('Geliefert','Delivered')},{728,T('Zielmenge','Target')},{780,T('Erfüllung','Fulfilment')},{1540,T('Historie erfüllt / offen','History fulfilled / open')}})do txt(v[1],453,v[2],12,'muted',true,350,(i==1 or i==4) and 'left' or 'right')end;ln(58,475,1540,475,'border')
        local off=safeOffset((u.contractPage or 0)*7,#names,7);u.contractPage=off/7
        for i=off+1,math.min(#names,off+7)do local name=names[i];local v=plan[name];local old=s.contractVirtual and s.contractVirtual[name];local y=482+(i-off-1)*42;goodIcon(name,58,y+6,30);txt(96,y+10,D.title(name),15,'white',true,340);txt(497,y+10,litres(v.delivered),14,'white',false,190,'right');txt(728,y+10,litres(v.target),14,'white',false,200,'right');local r=ratio(v.delivered,v.target);bar(780,y+15,440,r,r and r<.75 and 'amber' or 'green');txt(1290,y+10,pct0(r),14,'green',true,65,'right');txt(1540,y+10,old and D.num(old.success)..' / '..D.num(old.failed) or '–',14,'white',false,230,'right');ln(58,y+41,1540,y+41,'border')end
        pageNav(u,58,791,1482,off,#names,7,function(v)u.contractPage=v/7 end);return
    end
    panel(40,280,930,546);panel(986,280,574,546)
    search(u,'searchContracts',54,294,310,T('Ware oder Auftraggeber suchen','Search commodity or buyer')..' …')
    dropdown(u,'contractCat',374,294,150,B.contractCatLabels[u.contractCategory or 'all'],B.contractCats,B.contractCatLabels,u.contractCategory or 'all',function(v)u.contractCategory=v;reset()end,954)
    local fl=own and B.contractStatusLabels or B.orderFilterLabels;local fv=own and (u.contractStatus or 'all') or (u.contractFilter or 'all')
    dropdown(u,'contractFilter',534,294,202,fl[fv],own and B.contractStatuses or B.orderFilters,fl,fv,function(v)if own then u.contractStatus=v else u.contractFilter=v end;reset()end,954)
    dropdown(u,'contractSort',746,294,208,T('Sort.: ')..B.contractSortLabels[u.contractSort or 'gap'],B.contractSorts,B.contractSortLabels,u.contractSort or 'gap',function(v)u.contractSort=v;reset()end,954)
    local source=own and C.init(s) or m:contractOffers();local farm=own and m:contractFarm() or nil;local list;local cache=u.contractOfferListCache
    if not own and cache and cache.source==source and cache.query==u.searchContracts and cache.category==u.contractCategory and cache.sort==u.contractSort and cache.filter==u.contractFilter then list=cache.rows
    else list=U.contractRows(s,source,u.searchContracts,u.contractCategory,u.contractSort,own and u.contractStatus or nil,farm,not own and u.contractFilter or nil);if not own then u.contractOfferListCache={source=source,query=u.searchContracts,category=u.contractCategory,sort=u.contractSort,filter=u.contractFilter,rows=list}end end
    local function same(c,o) return o and ((c.offerId and c.offerId==o.offerId) or not c.offerId and c.good==o.good and c.station==o.station and C.kind(c)==C.kind(o) and c.size==o.size and c.yieldTier==o.yieldTier and c.amount==o.amount)end
    local off=safeOffset((u.contractPage or 0)*6,#list,6);local selected
    for i,entry in ipairs(list)do local c=entry.c;if own and u.contractItem==c.id or not own and same(c,u.offerItem)then selected=c;off=math.floor((i-1)/6)*6;break end end
    u.contractPage=off/6;if not selected and list[off+1] then selected=list[off+1].c end
    local function buyer(c)return Locale.buyer(c.buyer,D.title) or c.station end
    local function status(c)return c.status=='active' and s.month<C.start(c) and T('Noch nicht lieferbar') or B.contractStatusLabels[c.status] or T('Status unbekannt') end
    txt(55,348,T('Ware / Auftraggeber','Commodity / buyer'),12,'muted',true,310);txt(486,348,T('Menge','Quantity'),12,'muted',true,126,'right')
    txt(746,348,own and T('Fortschritt','Progress') or T('Festpreis / Markt','Fixed / market'),12,'muted',true,210,'right');txt(765,348,own and T('Lieferfenster / Status','Delivery / status') or T('Lieferfenster / Frist','Delivery / deadline'),12,'muted',true,189);ln(55,370,954,370,'border')
    for i=off+1,math.min(#list,off+6)do local c=list[i].c;local y=371+(i-off-1)*68;local active=c==selected;if active then R(55,y,899,67,'select');R(55,y,3,67,'green')end
        goodIcon(c.good,66,y+9,29);txt(104,y+6,D.title(c.good),15,active and 'green' or 'white',true,257);txt(104,y+26,buyer(c),12,'muted',false,257);tag(104,y+42,B.contractLabel(C,c),C.kind(c)=='emergency' and 'amber' or C.kind(c)=='harvest' and 'blue' or nil,266)
        txt(486,y+15,litres(c.amount),14,'white',true,113,'right')
        local mk=B.comparisonMarket(c);local delta=mk and (c.price/mk-1)*100
        if own then local r=ratio(c.delivered,c.amount);txt(746,y+7,pct0(r),14,r and r>=1 and 'green' or 'white',true,190,'right');bar(590,y+29,156,r,'green');txt(746,y+43,litres(c.delivered),12,'muted',false,190,'right')
        else txt(746,y+12,money(c.price)..'  '..pct(delta),14,change(delta),true,246,'right');txt(746,y+36,T('Markt','Market')..' '..money(mk),12,'muted',false,235,'right')end
        txt(765,y+12,B.contractWindow(c),13,'white',true,189);txt(765,y+35,own and status(c) or c.acceptUntil and (T('Annahmefrist bis: ')..D.date(c.acceptUntil)) or B.contractLabel(C,c),11,own and c.status=='completed' and 'green' or 'muted',false,189,nil,10)
        ln(55,y+67,954,y+67,'border');hit(u,55,y,899,67,function()u.contractItem=own and c.id or nil;u.offerItem=not own and c or nil;u.confirmCancel=nil end)
    end
    if #list==0 then txt(66,400,T('Keine passenden Verträge. Filter oder Suche ändern.'),15,'muted',false,870)end
    pageNav(u,55,789,899,off,#list,6,function(v)u.contractPage=v/6;u.offerItem=nil;u.contractItem=nil end)
    local c=selected;if not c then txt(1004,310,T('Vertrag auswählen, um Lieferfenster, Festwert und Details anzuzeigen.'),15,'muted',false,538);return end
    -- Fixed contract prices are never changed by the comparison quote.
    local mk;if own then if s.goods[c.good] and m.quote then mk=quote(u,c.good)end else mk=B.comparisonMarket(c)end;local delta=mk and mk>0 and (c.price/mk-1)*100
    tag(1004,294,B.contractLabel(C,c),C.kind(c)=='emergency' and 'amber' or C.kind(c)=='harvest' and 'blue' or nil,355)
    txt(1542,302,own and status(c) or T('Vertragsangebot','Contract offer'),12,'muted',false,178,'right')
    goodIcon(c.good,1004,329,32);txt(1048,329,D.title(c.good)..' · '..litres(c.amount),24,'white',true,494);txt(1004,364,buyer(c),13,'muted',false,538)
    box(1004,385,538,79,'select','selectBorder',7);txt(1018,397,own and T('Vertragswert','Contract value') or T('Festwert bei Erfüllung','Fixed value on fulfilment'),12,'muted',false,252)
    txt(1018,421,money(c.amount*c.price/1000),25,'white',true,250);ln(1283,397,1283,452,'selectBorder');txt(1300,397,T('Festpreis','Fixed price')..' · '..Locale.priceUnit(),12,'muted',false,226);txt(1300,418,money(c.price)..Locale.volumeUnit(),19,'white',true,226);txt(1527,447,T('Markt aktuell: ')..money(mk)..' · '..pct(delta),11,'muted',false,226,'right')
    local detail={{T('Lieferfenster','Delivery window'),B.contractWindow(c)},{T('Abgabestelle','Delivery point'),c.station},{T('Warenweg','Commodity route'),c.channel=='wholesale' and T('Handelslager / Weiterhandel') or B.receiverLabels[c.receiver] or T('Handelslager (Altvertrag)')}}
    if not own then table.insert(detail,2,{T('Annahmefrist bis','Acceptance deadline'),c.acceptUntil and D.date(c.acceptUntil) or '–'})end
    rows(1004,475,538,detail,31)
    local result=u.contractResult
    local function mark()local _,msg=m:contractMapMark(c,true);u.contractResult=msg end
    if own then
        local net,penalty=C.invoice(c);local fee=c.technicalHold==1 and 0 or math.max(0,(c.minAmount or c.amount)-c.delivered)*c.price/1000*.1
        local r=ratio(c.delivered,c.amount);txt(1004,581,T('LIEFERFORTSCHRITT','DELIVERY PROGRESS'),12,'muted',true,400);txt(1542,581,pct0(r),14,'green',true,100,'right');bar(1004,608,538,r,'green',10)
        txt(1004,625,T('Geliefert','Delivered')..' '..litres(c.delivered),12,'muted',false,260);txt(1542,625,T('Offen')..' '..litres(math.max(0,c.amount-c.delivered)),12,'muted',false,260,'right')
        local expected=net or (c.status=='settled' and c.settlement or c.delivered*c.price/1000)
        rows(1004,649,538,{{c.status=='settled' and T('Gebucht','Booked') or T('Teilerlös','Partial proceeds'),money(expected,2)},{T('Strafe bei Kündigung','Cancellation penalty'),money(c.financial==1 and (c.status=='settled' and c.penalty or penalty or fee) or nil),'amber'}},30)
        if c.installments then txt(1004,715,T('Monatsrate: ')..litres(c.amount/c.installments)..' · '..T('Ausgezahlt: ','Paid: ')..money(c.ratePaid or 0),12,'muted',false,538)
        elseif c.minAmount then txt(1004,715,T('Mindestmenge: ','Minimum: ')..litres(c.minAmount),12,'muted',false,538)
        elseif c.technicalHold==1 then txt(1004,715,T('Technischer Halt · straffrei kündbar'),12,'amber',true,538)
        elseif c.status=='historical' then txt(1004,715,T('Alte Testlieferung: keine nachträgliche Geldbuchung.'),12,'muted',false,538)
        else local rel=C.relation(s,c.farm,c.buyer or c.station);txt(1004,715,T('Vertrauen: ')..D.num(rel.score),12,'muted',false,538)end
        if net~=nil then btn(u,1004,774,264,38,T('Vertrag abrechnen'),function()u.contractResult=m:contractCommand('settle',c.id)end,'primary')
        elseif c.status=='active' then
            btn(u,1004,734,264,29,u.confirmCancel==c.id and (T('Bestätigen: ')..money(fee)..' '..T('Strafe','penalty')) or (T('Vertrag kündigen','Cancel contract')..' · '..money(fee)),function()if u.confirmCancel==c.id then u.contractResult=m:contractCommand('cancel',c.id);u.confirmCancel=nil else u.confirmCancel=c.id end end,'danger')
            if c.offerId then btn(u,1004,774,264,38,s.contractPriority==c.id and T('Priorität entfernen') or T('Lieferpriorität'),function()u.contractResult=m:contractCommand('priority',c.id)end,'primary')end
        end
    else
        txt(1004,610,T('HOFPLANUNG','FARM PLANNING'),12,'muted',true,320);tag(1360,606,B.feasibilityLabels[c.feasibility] or T('Offen'),c.feasibility=='stock' and 'green' or nil,182)
        local d={{T('Erkannter / freier Vorrat','Detected / free stock'),c.stockKnown and (litres(c.stockAmount)..' / '..litres(c.stockFree)) or T('Vorrat unbekannt')}}
        if c.planBaseHa then d[#d+1]={T('Fläche: Basis / Intensiv','Area: base / intensive'),n(c.planBaseHa,2,' ha')..' / '..n(c.planIntensiveHa,2,' ha')};d[#d+1]={T('Hof frei','Farm available'),n(c.freeArea,2,' ha')}
        elseif c.minAmount then d[#d+1]={T('Mindestmenge','Minimum quantity'),litres(c.minAmount)}
        elseif c.installments then d[#d+1]={T('Monatsrate: '),litres(c.amount/c.installments)..' · '..c.installments..' '..T('Monate','months')}
        elseif c.planHa then d[#d+1]={T('Planung'),n(c.planHa,2,' ha')..' · '..litres(c.planYield)..'/ha'}
        else d[#d+1]={T('Freies regionales Budget: '),litres(c.gap)}end
        rows(1004,632,538,d,29);txt(1004,722,T('Treuebonus: ','Loyalty bonus: ')..pct(c.loyaltyPct or 0)..' · '..T('10 % Strafe auf Fehlmenge'),12,'muted',false,538)
        btn(u,1004,774,264,38,T('Vertrag annehmen'),function()
            for i,o in ipairs(m:contractOffers(true))do if c.offerId and o.offerId==c.offerId or not c.offerId and same(c,o) and o.created==c.created and C.start(o)==C.start(c) and o.deadline==c.deadline and math.abs(o.price-c.price)<.01 then u.contractResult=m:contractCommand('accept',i);u.contractView='own';reset();u.contractItem=m.contractSelected;return end end
            u.contractResult=T('Angebot geändert – bitte neu auswählen');u.offerItem=nil
        end,'primary')
    end
    if m.contractMapMark then local marked=m.contractMapIsMarked and m:contractMapIsMarked(c);btn(u,1280,774,262,38,marked and T('Markierung entfernen') or T('Auf Karte markieren'),mark,marked and 'active' or nil)end
    local failure=m.contractLastFailure;local hint=own and failure and c.farm==failure.farm and c.station==failure.station and c.good==failure.good and failure.text
    if result or hint then txt(655,242,hint or result,12,hint and 'amber' or 'muted',false,490) end
end
local function settings(u,s)
    pagehead(T('Einstellungen'),T('Änderungen werden mit dem Spielstand gespeichert','Changes are saved with the savegame'));tag(1395,179,T('Einzelspieler-Alpha','Singleplayer alpha'),'amber',165)
    local group={{T('Grundwirtschaft','Core economy'),{1,2,3,4,8,9}},{T('Erweiterte Simulation','Advanced simulation'),{5,6,7,10,11,12}}}
    for j,g in ipairs(group)do local x=40+(j-1)*768;panel(x,226,752,453);title(x+18,245,g[1],540);local count=0;for _,i in ipairs(g[2])do if s[B.settings[i][1]]then count=count+1 end end
        txt(x+734,249,count..' / 6 '..T('aktiv','active'),12,'green',false,150,'right');ln(x+18,277,x+734,277,'border')
        for k,i in ipairs(g[2])do local v=B.settings[i];local y=285+(k-1)*61;txt(x+18,y+8,v[2],16,'white',true,590);txt(x+18,y+31,v[3],13,'muted',false,590)
            txt(x+674,y+17,s[v[1]] and T('Aktiv','Active') or T('AUS'),12,s[v[1]] and 'green' or 'muted',false,79,'right');box(x+690,y+12,42,23,s[v[1]] and 'select' or 'grid',s[v[1]] and 'selectBorder' or 'border',11);box(x+(s[v[1]] and 711 or 693),y+15,17,17,s[v[1]] and 'green' or 'muted',nil,8)
            hit(u,x+18,y,716,57,function()local m=u.manager;local nextMode=s[v[1]] and 'off' or 'on';if v[5] then u.exportResult=m[v[4]](m,v[5],nextMode) else u.exportResult=m[v[4]](m,nextMode) end end);ln(x+18,y+57,x+734,y+57,'border')
        end
    end
    panel(40,694,1520,76);title(58,709,T('Support und Diagnose','Support and diagnostics'));txt(58,738,u.exportResult or T('Diagnosebericht lokal exportieren, ohne das Spiel zu verlassen.'),13,'muted',false,1220);btn(u,1313,713,229,38,T('Testbericht exportieren'),function()u.exportResult=u.manager:batchTest('report')end,'primary')
    box(40,785,1520,41,'tagAmber','buttonBorder',7);txt(55,798,T('Öffentliche Alpha · Kein freigegebener Multiplayer-Betrieb. Spielstand vor einem Update sichern.','Public alpha · Multiplayer not supported. Back up your savegame before updating.'),13,'amber',false,1250);txt(1540,798,'0.5.8.3',13,'amber',false,200,'right')
end
local function farmView(u,s)
    local F=LEFarmEconomy;local m=u.manager
    local data,survey,farm
    if m.farmSnapshot then data,survey,farm=m:farmSnapshot() else data,survey,farm=F.plan(s,1,{farms={},yields={}},{}),{farmAreas={},farmFields={}},1 end
    pagehead(T('Mein Hof','My farm'),T('Bestände, Ernteplanung, Liefertermine und Wirtschaftlichkeit','Inventory, crop planning, deliveries and profitability'))
    if not farm then txt(55,255,T('Kein eigener Hof erkannt','No owned farm detected'),17,'muted',true,700);return end
    local mode=u.farmMode or 'stock';local tabs={{'stock',T('Bestände','Inventory')},{'fields',T('Felder & Anbau','Fields & crops')},{'calendar',T('Lieferkalender','Delivery calendar')},{'profit',T('Rentabilität','Profitability')},{'companies',T('Unternehmen','Companies')},{'alerts',T('Alarme','Alerts')}}
    local entries={};for _,v in ipairs(tabs)do local k=v[1];entries[#entries+1]={k,v[2],function()u.farmMode=k;u.farmOffset=0;u.farmSelected=nil;u.designDrop=nil;U.releaseSearch(u)end}end
    segment(u,40,232,entries,mode,1520)
    local owned=survey.farmAreas and survey.farmAreas[farm]
    local planned=0;local proceeds=0;for _,r in ipairs(data)do planned=planned+r.hectares;proceeds=proceeds+r.value end
    metrics(40,284,1520,{{T('Hoffläche','Farm area'),n(owned,2,' ha'),T('Erkannte Feldfläche','Detected field area')},{T('Anbauplanung','Crop plan'),n(planned,2,' ha'),T('Nur Planung · keine Feldänderung','Planning only · no field changes'),owned and planned>owned+.001 and 'amber' or 'white'},{T('Offene Vertragswerte','Outstanding contract value'),money(proceeds),T('Maximalwert vor Vertragsstrafen','Maximum before penalties')}})
    panel(40,397,1520,429)
    local list={};local filtered=mode=='stock' or mode=='fields' or mode=='profit' or mode=='alerts'
    local per=filtered and 5 or 6;local ownFields=mode=='fields' and not u.farmCropPlan
    local prefix=ownFields and 'Fields' or mode=='fields' and 'Crops' or mode=='stock' and 'Stock' or mode=='profit' and 'Profit' or 'Alerts'
    local searchField='searchFarm'..prefix;local filterKey='farmFilter'..prefix;local sortKey='farmSort'..prefix
    local filter=u[filterKey] or (mode=='stock' and 'stock' or 'all')
    local sort=u[sortKey] or (mode=='alerts' and 'watched' or 'name')
    local function reset()u.farmOffset=0;u.designDrop=nil;U.releaseSearch(u)end
    local filterValues,filterLabels,sortValues,sortLabels
    if mode=='stock' then
        filterValues={'stock','all','free','reserved','harvest','empty','unknown'}
        filterLabels={stock=T('Ist-Bestand','In stock'),all=T('Alle Waren','All commodities'),free=T('Freier Vorrat','Available stock'),reserved=T('Vertraglich gebunden','Reserved for contracts'),harvest=T('Erntepotenzial','Harvest potential'),empty=T('Erkannt · leer','Detected · empty'),unknown=T('Vorrat unbekannt','Stock unknown')}
        sortValues={'name','stock','free','reserved','harvest'}
        sortLabels={name=T('Name A–Z','Name A–Z'),stock=T('Vorrat (abst.)','Stock (highest)'),free=T('Frei (abst.)','Available (highest)'),reserved=T('Gebunden (abst.)','Reserved (highest)'),harvest=T('Erntepotenzial (abst.)','Harvest potential (highest)')}
    elseif ownFields then
        filterValues={'all','assigned','unassigned','growing'};filterLabels={all=T('Alle eigenen Felder','All owned fields'),assigned=T('Zugewiesen','Assigned'),unassigned=T('Nicht zugewiesen','Unassigned'),growing=T('Mit Erntepotenzial','With harvest potential')}
        sortValues={'name','area','fruit','plan'};sortLabels={name=T('Feldnummer','Field number'),area=T('Fläche (abst.)','Area (highest)'),fruit=T('Aktuelle Frucht A–Z','Current crop A–Z'),plan=T('Geplante Frucht A–Z','Planned crop A–Z')}
    elseif mode=='fields' then
        filterValues={'all','planned','growing','unplanned'};filterLabels={all=T('Alle Feldfrüchte','All field crops'),planned=T('Geplante Früchte','Planned crops'),growing=T('Aktuell angebaut','Currently grown'),unplanned=T('Nicht geplant','Not planned')}
        sortValues={'name','area','yield','harvest'};sortLabels={name=T('Name A–Z','Name A–Z'),area=T('Planfläche (abst.)','Planned area (highest)'),yield=T('Ertrag/ha (abst.)','Yield/ha (highest)'),harvest=T('Nächste Ernte','Next harvest')}
    elseif mode=='profit' then
        filterValues={'all','planned','growing','stock','profitable','priced'};filterLabels={all=T('Alle Feldfrüchte','All field crops'),planned=T('Geplante Früchte','Planned crops'),growing=T('Aktuell angebaut','Currently grown'),stock=T('Im Lager','In stock'),profitable=T('Positiver Deckungsbeitrag','Positive margin'),priced=T('Mit Marktpreis','With market price')}
        sortValues={'name','margin','gross','price','yield','cost'};sortLabels={name=T('Name A–Z','Name A–Z'),margin=T('Deckungsbeitrag (abst.)','Margin (highest)'),gross=T('Erlös/ha (abst.)','Revenue/ha (highest)'),price=T('Preis (abst.)','Price (highest)'),yield=T('Ertrag/ha (abst.)','Yield/ha (highest)'),cost=T('Kosten/ha (aufst.)','Cost/ha (lowest)')}
    elseif mode=='alerts' then
        filterValues={'all','active','watched','target'};filterLabels={all=T('Alle Waren','All commodities'),active=T('Aktive Alarme','Active alerts'),watched=T('Beobachtete Waren','Watched commodities'),target=T('Mit Zielpreis','With price target')}
        sortValues={'watched','name','target'};sortLabels={watched=T('Aktive zuerst','Active first'),name=T('Name A–Z','Name A–Z'),target=T('Zielpreis (abst.)','Target price (highest)')}
    end
    if filtered then
        local fieldMode=mode=='fields'
        search(u,searchField,58,408,fieldMode and 390 or 602,ownFields and T('Feld oder Frucht suchen …','Search fields or crops …') or T('Ware suchen …','Search commodity …'))
        local fx=fieldMode and 460 or 674;local fw=fieldMode and 310 or 410;local sx=fx+fw+12;local sw=fieldMode and 465 or 446
        dropdown(u,'farmFilter'..prefix,fx,408,fw,filterLabels[filter] or filterLabels.all,filterValues,filterLabels,filter,function(v)u[filterKey]=v;reset()end,1542)
        dropdown(u,'farmSort'..prefix,sx,408,sw,sortLabels[sort] or sortLabels.name,sortValues,sortLabels,sort,function(v)u[sortKey]=v;reset()end,1542)
        if fieldMode then btn(u,1262,408,280,38,ownFields and T('Anbauplanung öffnen','Open crop plan') or T('Eigene Felder','Owned fields'),function()u.farmCropPlan=ownFields;reset()end,'primary')end
    end
    local function cropTitle(name)return name and D.title(name) or '' end
    local function stockFilter(r)
        if filter=='stock' then return (r.stock or 0)>0 elseif filter=='free' then return (r.free or 0)>0 elseif filter=='reserved' then return r.committed>0 elseif filter=='harvest' then return r.potential>0 elseif filter=='empty' then return r.stock==0 elseif filter=='unknown' then return r.stock==nil end
        return true
    end
    local function cropFilter(r)
        if filter=='planned' then return r.hectares>0 elseif filter=='growing' then return r.grown elseif filter=='unplanned' then return r.hectares<=0 elseif filter=='stock' then return (r.stock or 0)>0 end;return true
    end
    local function alertFilter(r)
        if filter=='active' then return r.watch or r.target>0 elseif filter=='watched' then return r.watch elseif filter=='target' then return r.target>0 end;return true
    end
    local function harvest(r)local _,h=L.planning(s,r.good,survey.sow);return h end
    if mode=='calendar' then
        for _,c in ipairs(C.init(s))do if c.farm==farm and (c.status=='active' or c.status=='completed' or c.status=='expired')then list[#list+1]=c end end
        table.sort(list,function(a,b)if a.deadline==b.deadline then return a.id<b.id end;return a.deadline<b.deadline end)
    elseif mode=='companies' then
        local seen={};for out,b in pairs(s.business or {})do local name=C.companyName(s,out);seen[name]=true;list[#list+1]={name=name,out=out,b=b,rel=C.relation(s,farm,name)}
            if b.foundedAt then local newName=C.foundedName(s,out);seen[newName]=true;list[#list+1]={name=newName,out=out,b=b,foundation=true,rel=C.relation(s,farm,newName)} end
        end
        for key,r in pairs(s.contractRelations or {})do local pre=tostring(farm)..':';if key:sub(1,#pre)==pre then local name=key:sub(#pre+1);if not seen[name]then list[#list+1]={name=name,rel=r}end end end
        table.sort(list,function(a,b)return a.name<b.name end)
    elseif ownFields then
        local validFields={};for _,r in ipairs(F.fields(survey,farm))do validFields[tostring(r.id)]=true end
        for _,r in ipairs(survey.farmFields and survey.farmFields[farm] or {}) do
            local assigned=validFields[tostring(r.id)] and F.assignment(s,farm,r.id) or nil
            if (filter=='all' or filter=='assigned' and assigned or filter=='unassigned' and not assigned or filter=='growing' and (r.potential or 0)>0) and U.matchesSearch(u[searchField],r.id,T('Feld ','Field ')..r.id,r.good,cropTitle(r.good),assigned,cropTitle(assigned)) then
                list[#list+1]={id=r.id,ha=r.ha,good=r.good,potential=r.potential,assigned=assigned}
            end
        end
        table.sort(list,function(a,b)local x,y
            if sort=='area' and a.ha~=b.ha then return a.ha>b.ha end
            if sort=='fruit' then x,y=cropTitle(a.good),cropTitle(b.good) elseif sort=='plan' then x,y=cropTitle(a.assigned),cropTitle(b.assigned)end
            if x and x~=y then return x<y end;local i,j=tonumber(a.id),tonumber(b.id);if i and j and i~=j then return i<j end;return tostring(a.id)<tostring(b.id)
        end)
    else
        for _,r in ipairs(data)do
            if U.matchesSearch(u[searchField],D.title(r.good),r.good) and (mode=='stock' and stockFilter(r) or (mode=='fields' or mode=='profit') and r.yield and r.yield>0 and cropFilter(r) or mode=='alerts' and alertFilter(r)) then list[#list+1]=r end
        end
        if mode=='profit' then
            -- Compute a single batch of projected harvest prices per UI revision
            -- and candidate set; sorting compares exactly the displayed values.
            local names={};for _,r in ipairs(list)do names[#names+1]=r.good end;table.sort(names)
            local key=tostring(m.uiRevision or 0)..':'..s.month..':'..tostring(s.forecastEnabled)..':'..table.concat(names,',')
            local cache=u.farmProfitCache
            if not cache or cache.key~=key then
                local requests={};for _,r in ipairs(list)do local v=quote(u,r.good);if v then requests[r.good]={price=v,months=harvest(r) or 6}end end
                cache={key=key,prices=W.harvestPrices(s,requests,m.asyncForecast)};u.farmProfitCache=cache
            end
            local out={};for _,r in ipairs(list)do r.future=cache.prices[r.good];r.gross,r.cost,r.margin=F.economics(r.good,r.yield,r.future);r.cost=r.cost or F.cost(r.good,r.yield)
                if (filter~='profitable' or r.margin and r.margin>0) and (filter~='priced' or r.future~=nil)then out[#out+1]=r end end;list=out
        elseif mode=='fields' then for _,r in ipairs(list)do r.harvest=harvest(r)end end
        local function value(r)
            if mode=='stock' then return ({stock=r.stock,free=r.free,reserved=r.committed,harvest=r.potential})[sort]
            elseif mode=='fields' then return ({area=r.hectares,yield=r.yield,harvest=r.harvest})[sort]
            elseif mode=='profit' then return ({margin=r.margin,gross=r.gross,price=r.future,yield=r.yield,cost=r.cost})[sort]
            elseif mode=='alerts' then if sort=='watched' then return (r.watch or r.target>0) and 1 or 0 elseif sort=='target' then return r.target end end
        end
        table.sort(list,function(a,b)
            local x,y=value(a),value(b)
            if x~=y then if x==nil then return false elseif y==nil then return true end;if sort=='cost' or mode=='fields' and sort=='harvest' then return x<y else return x>y end end
            local aa,bb=U.sortName(D.title(a.good)),U.sortName(D.title(b.good));if aa~=bb then return aa<bb end;return a.good<b.good
        end)
    end
    local top=filtered and 470 or 420;local start=filtered and 486 or 450;local line=filtered and 48 or 49
    local function hdr(x,v,w)txt(x,top,v,12,'muted',true,w)end
    if mode=='calendar' then hdr(58,T('WARE / KÄUFER','COMMODITY / BUYER'),350);hdr(520,T('LIEFERFENSTER','DELIVERY WINDOW'),330);hdr(875,T('JETZT / REST','DUE / REMAINING'),285);hdr(1230,T('AUSGEZAHLT','PAID'),200)
    elseif mode=='companies' then hdr(58,T('UNTERNEHMEN','COMPANY'),440);hdr(525,T('VERTRAUEN / BONUS','TRUST / BONUS'),275);hdr(825,T('KAPAZITÄT / AUSLASTUNG','CAPACITY / UTILISATION'),330);hdr(1190,T('ENTWICKLUNG','DEVELOPMENT'),350)
    elseif ownFields then hdr(58,T('FELD','FIELD'),220);hdr(290,T('FLÄCHE','AREA'),200);hdr(520,T('AKTUELLE FRUCHT','CURRENT CROP'),350);hdr(880,T('GEPLANTE FRUCHT','PLANNED CROP'),315);hdr(1200,T('ERNTEPOTENZIAL','HARVEST POTENTIAL'),330)
    elseif mode=='fields' then hdr(58,T('FRUCHT','CROP'),300);hdr(440,T('NOMINALER ERTRAG / HA','NOMINAL YIELD / HA'),420);hdr(875,T('GEPLANTE FLÄCHE','PLANNED AREA'),360);hdr(1190,T('FELDZUORDNUNG','FIELD ASSIGNMENT'),350)
    elseif mode=='profit' then hdr(58,T('FRUCHT','CROP'),300);hdr(440,s.forecastEnabled and T('PROGNOSEPREIS / ERTRAG','FORECAST PRICE / YIELD') or T('MARKTPREIS / ERTRAG','MARKET PRICE / YIELD'),320);hdr(830,T('ERLÖS / KOSTEN','REVENUE / COST'),350);hdr(1220,T('DECKUNGSBEITRAG / HA','MARGIN / HA'),320)
    elseif mode=='alerts' then hdr(58,T('WARE','COMMODITY'),340);hdr(465,T('MARKTPREIS','MARKET PRICE'),320);hdr(800,T('ZIELPREIS / 1.000 L','TARGET / 1,000 L'),430)
    else hdr(58,T('WARE','COMMODITY'),300);hdr(410,T('ERKANNTER VORRAT','DETECTED STOCK'),300);hdr(720,T('GEBUNDEN / FREI','RESERVED / FREE'),400);hdr(1180,T('ERNTEPOTENZIAL','HARVEST POTENTIAL'),360)end
    ln(58,start-3,1542,start-3,'border')
    local off=math.min(u.farmOffset or 0,math.max(0,math.floor((#list-1)/per)*per));u.farmOffset=off
    local function cell(x,y,v,w,c)txt(x,y,v,15,c or 'white',true,w,nil,11)end
    local assignFields=mode=='fields' and not ownFields and F.fields(survey,farm) or {}
    for i=1,math.min(per,#list-off)do local r=list[off+i];local y=start+(i-1)*line
        if mode=='calendar' then
            cell(58,y+4,D.title(r.good),420);txt(58,y+25,Locale.buyer(r.buyer or r.station,D.title),12,'muted',false,420)
            cell(520,y+12,B.contractWindow(r),340);cell(875,y+12,(s.month>=C.start(r) and s.month<=r.deadline and litres(C.requiredDue(r,s.month)) or '–')..' / '..litres(math.max(0,r.amount-r.delivered)),345)
            cell(1230,y+12,money((r.ratePaid or 0)+(r.status=='settled' and r.settlement or 0)),303,'green')
        elseif mode=='companies' then
            cell(58,y+4,Locale.buyer(r.name,D.title),445);if r.out then txt(58,y+25,D.title(r.out),12,'muted',false,435)end
            cell(525,y+12,D.num(r.rel.score)..' · +'..D.num(C.loyalty(s,farm,r.name),1)..' %',275,'green')
            local b=r.b
            if r.foundation then
                cell(825,y+12,pct0(F.foundedCapacity(s,r.out))..' / '..T('Gemeinsame Bilanz','Shared balance'),330)
                cell(1190,y+12,(b.foundedAt>s.month and T('Eröffnung: ','Opening: ') or T('Gegründet: ','Founded: '))..D.date(b.foundedAt),350,'green')
            else
                cell(825,y+12,b and (pct0(F.baseCapacity(s,r.out))..' / '..pct0(b.utilisation)) or '–',330)
                cell(1190,y+12,b and b.effective and b.effective>s.month and (pct0(b.nextFactor)..' · '..D.date(b.effective)) or T('Kein Ausbau geplant','No expansion planned'),350,b and b.effective and 'green' or 'muted')
            end
        elseif ownFields then
            cell(58,y+12,T('Feld ','Field ')..r.id,220);cell(290,y+12,n(r.ha,2,' ha'),210);cell(520,y+12,r.good and D.title(r.good) or '–',345);cell(880,y+12,r.assigned and D.title(r.assigned) or '–',305,r.assigned and 'green' or 'muted');cell(1200,y+12,litres(r.potential),330)
        else
            goodIcon(r.good,58,y+9,27);cell(94,y+12,D.title(r.good),290)
            if mode=='fields' then
                cell(440,y+4,litres(r.yield)..'/ha',420);txt(440,y+25,r.harvest and (T('Ernte: ','Harvest: ')..D.date(s.month+r.harvest)) or T('Erntefenster unbekannt','Harvest window unknown'),12,'muted',false,420)
                cell(875,y+4,n(r.hectares,2,' ha'),280,r.hectares>0 and 'green' or nil)
                txt(875,y+25,r.manualArea>0 and T('Manuelle Altplanung','Legacy manual plan') or r.assignedCount>0 and (T('Felder: ','Fields: ')..table.concat(r.assignedIds or {},', ')) or T('Keine Felder','No fields'),12,'muted',false,290)
                local values,labels={},{};local chosen
                if r.manualArea>0 then values[#values+1]='clearManual';labels.clearManual=T('Manuelle Fläche löschen','Clear manual acreage')end
                for _,f in ipairs(assignFields)do local id='field:'..tostring(f.id);local assigned=F.assignment(s,farm,f.id);values[#values+1]=id
                    local suffix=assigned==r.good and T(' · zugewiesen (entfernen)',' · assigned (remove)') or assigned and (T(' · ersetzen: ',' · replace: ')..D.title(assigned)) or ''
                    labels[id]=T('Feld ','Field ')..f.id..' · '..n(f.ha,2,' ha')..suffix
                    if assigned==r.good then chosen=id end
                end
                if #values>0 then
                    -- Each selection toggles the chosen field or reassigns it
                    -- from its previous planned crop. The total is recalculated.
                    dropdown(u,'farmAssign:'..r.good,1190,y+4,350,T('Feld zuweisen','Assign field'),values,labels,chosen,function(v)
                        if v=='clearManual' then F.profile(s,farm,r.good).hectares=0 else F.assignField(s,farm,survey,v:sub(7),r.good)end
                    end,1542)
                else txt(1190,y+13,T('Keine zuweisbaren Felder','No assignable fields'),14,'muted',false,350)end
            elseif mode=='profit' then
                cell(440,y+12,money(r.future)..' / '..litres(r.yield),380);cell(830,y+12,money(r.gross)..' / '..money(r.cost),365);cell(1220,y+12,money(r.margin),320,r.margin and (r.margin>0 and 'green' or 'amber') or 'muted')
            elseif mode=='alerts' then
                if r.watch then txt(94,y+29,T('Beobachtet','Watched'),10,'green',false,290)end;hit(u,58,y,355,47,function()s.goods[r.good].watch=r.watch and 0 or 1 end)
                local price=quote(u,r.good);cell(465,y+12,money(price),300);cell(800,y+12,r.target>0 and money(r.target) or T('Aus','Off'),230)
                btn(u,1050,y+6,140,32,'− 5 %',function()local p=F.profile(s,farm,r.good);p.target=math.max(0,(p.target>0 and p.target or price or 0)*.95);p.above=0 end)
                btn(u,1200,y+6,140,32,'+ 5 %',function()local p=F.profile(s,farm,r.good);p.target=(p.target>0 and p.target or price or 0)*1.05;p.above=0 end)
                btn(u,1350,y+6,190,32,T('Ziel löschen','Clear target'),function()local p=F.profile(s,farm,r.good);p.target=0;p.above=0 end)
            else
                cell(410,y+12,litres(r.stock),300);cell(720,y+12,litres(r.committed)..' / '..litres(r.free),410);cell(1180,y+12,litres(r.potential),360)
            end
        end
        ln(58,y+line-1,1542,y+line-1,'border')
    end
    if #list==0 then txt(58,start+16,mode=='profit' and W.forecastPending(s) and T('Prognose wird berechnet …','Calculating forecast …') or filtered and T('Keine Treffer · Suche oder Filter ändern.','No matches · change the search or filter.') or T('Keine Daten verfügbar','No data available'),15,'muted',false,900) end
    local note=mode=='profit' and W.forecastPending(s) and T('Prognose wird berechnet · übrige Menüs bleiben bedienbar.','Calculating forecast · other menus remain responsive.') or mode=='profit' and ((not s.forecastEnabled and T('Aktueller Marktpreis; direkte Standardkosten, ohne Pacht, Maschinen, Lohn oder Nebenprodukte.','Current market price; standard direct costs, excludes rent, machinery, labor and by-products.')) or T('Schätzung zum nächsten Erntefenster (sonst +6 M); direkte Standardkosten, ohne Pacht, Maschinen, Lohn oder Nebenprodukte.','Estimate for next harvest (otherwise +6m); standard direct costs, excludes rent, machinery, labor and by-products.')) or mode=='stock' and T('Erkannte Lager; lose Ballen, Fahrzeuge und unbekannte Lager sind nicht vollständig enthalten. Reservierung ist eine Planungsgröße.','Detected storage; loose bales, vehicles and unknown storage may be missing. Reservations are planning estimates.') or mode=='companies' and T('Virtuelle Firmen; neue Angebote enthalten bis zu 8 % Treuebonus. Ausbauten und Neugründungen mit Vorlauf.','Virtual companies; new offers include up to 8% loyalty bonus. Expansions and new businesses have lead times.') or mode=='fields' and T('Nur Planung: je Feld eine Frucht. Auswahl entfernt oder ersetzt die Zuordnung; erste Zuweisung ersetzt eine manuelle Altfläche.','Planning only: one crop per field. Selecting removes or replaces the assignment; first assignment replaces legacy manual acreage.') or mode=='calendar' and T('Monatsraten werden bei vollständiger Rate gebucht; letzte Rate bei Abschluss.','Completed monthly installments are paid; final installment at settlement.') or T('Zielpreis- und Liefererinnerungen erfolgen im Spiel.','Target-price and delivery reminders appear in game.')
    txt(58,757,note,12,'muted',false,1470);pageNav(u,58,787,1484,off,#list,per,function(v)u.farmOffset=v end)
end

local views={overview,markets,news,farming,industry,contracts,settings,farmView}
local function redesigned(u)
    local s=u.manager.state;if not s then return end;if u.searchBinding and u.searchBinding:getContextName()~=B.searchContext then U.releaseSearch(u)end
    viewport(u);resetText(true);B.refreshCache(u);u.hits={};u.designDropData=nil;u.designDropBounds=nil;pendingForeground=u.designDrop and {} or nil;shell(u,s)
    if not s.enabled and u.tab~=7 then pagehead(T('Living Economy ist deaktiviert'),T('Aktiviere den dynamischen Markt in den Einstellungen.'));btn(u,40,254,265,38,T('Zu den Einstellungen'),function()u.tab=7 end,'primary')
    else views[u.tab](u,s)end
    drawDropdown(u);if u.focus>#u.hits then u.focus=1 end
    setTextColor(1,1,1,1);resetText(false)
end
function U.draw(u)
    if not u.designFailed then local ok,err=pcall(redesigned,u);if ok then return end;u.designFailed=tostring(err);B.report('DESIGN_FALLBACK',u.designFailed)end
    -- A renderer/API mismatch must not stop the economy or native contract actions.
    pendingForeground=nil;u.designDrop=nil;u.designDropBounds=nil;resetText(false);if u.tab==8 then u.tab=1 end;return rawDraw(u)
end
