-- Isolated native-renderer contract tests; no FS25 engine required.
g_languageShort=(arg and arg[1]) or 'de'
g_currentModDirectory='mock/'
for _,name in ipairs({'MarketLocale','MarketEngine','WorldMarket','LiveMarket','MarketChart','MarketContracts','FarmEconomy','MarketUIData','AgrarMarketUI','AgrarMarketDesign'})do dofile('scripts/'..name..'.lua')end
local E,W,L,D,C,U=LEMarketEngine,LEWorldMarket,LELiveMarket,LEMarketUIData,LEMarketContracts,LEAgrarMarketUI
local s=L.fixture(921,20);s.forecastEnabled=true;s.eventsEnabled=true;s.fieldArea=320
for _,n in ipairs({'OAT','MAIZE','CANOLA','WINTERWHEAT','POTATO','SILAGE','DRYGRASS_WINDROW','PEA','LONG_MULTIFRUIT_ID'})do E.ensure(s,n)end
local archive=D.new()
local prices={WHEAT=764,BARLEY=742,OAT=871,MAIZE=631,CANOLA=1480,MILK=1300,FLOUR=1050,BREAD=2100,CAKE=5400,WINTERWHEAT=780,POTATO=395,SILAGE=297,DRYGRASS_WINDROW=245}
for m=21,25 do
    assert(E.advance(s,m));for n,g in pairs(s.goods)do local p=prices[n] or 700;g.history[#g.history+1]={month=m,price=p*(1+(m-25)*.008)} end
    D.capture(s,archive)
end
L.begin(s);L.progress(s,7);L.verify(s);D.captureLive(s,archive)
s.goods.OAT.history[#s.goods.OAT.history].price=805 -- deliberately different from today's live quote (871)
s.goods.PEA.history={{month=s.month-1,price=1000},{month=s.month,price=969}}
s.goods.LONG_MULTIFRUIT_ID.history={{month=s.month-1,price=1000},{month=s.month,price=950}}
-- Test native HUD overlay lookup, caching, missing icon fallback, and release.
local made,deleted,rendered=0,0,0;g_screenWidth,g_screenHeight=1920,1080
g_fillTypeManager={fillTypes={}}
for n in pairs(s.goods) do if n~='UNSUPPORTED' then g_fillTypeManager.fillTypes[#g_fillTypeManager.fillTypes+1]={name=n,title=n=='LONG_MULTIFRUIT_ID' and 'Sehr langer Multifruit Warenname / Very Long Commodity Name' or nil,hudOverlayFilename='mock/'..n..'.dds'}end end
function g_fillTypeManager:getFillTypeByName(name)for _,v in ipairs(self.fillTypes)do if v.name==name then return v end end end
local paths,colors,overlayList={},{},{};local emitOverlay
function createImageOverlay(path)assert(path:find('mock/',1,true) and not path:find('gui/glyphs/',1,true),'icons must not depend on glyph textures');made=made+1;paths[made]=path;return made end
function setOverlayColor(id,r,g,b,a)assert(paths[id]);colors[id]={r,g,b,a} end
function renderOverlay(id,x,y,w,h)
    assert(id>0 and w>0 and h>0);rendered=rendered+1
    overlayList[#overlayList+1]={path=paths[id],x=x+w/2,y=y+h/2,w=w,h=h,color=colors[id]}
    if emitOverlay then emitOverlay(paths[id],x,y,w,h,colors[id]) end
end
function delete(id)assert(paths[id]);paths[id]=nil;colors[id]=nil;deleted=deleted+1 end
local offers={}
for i,n in ipairs({'WHEAT','OAT','BARLEY','POTATO','FLOUR','MILK','SILAGE'})do offers[i]={created=s.month,startMonth=s.month,deadline=s.month+1,acceptUntil=s.month+1,farm=1,station='Grain Mill · Test Destination With Very Long Name',good=n,status='offer',amount=45000+i*5000,price=1000+i*10,market=900,currentMarket=900,gap=20000,kind='procurement',size='medium',offerId='test'..i,buyer='Landhandel Test',receiver='trade',stockKnown=true,stockAmount=90554,stockFree=90554,feasibility='stock',planBaseHa=8,planIntensiveHa=5,freeArea=13.14}end
local own=C.accept(s,{created=s.month,deadline=s.month+1,farm=1,station='Grain Mill',good='WHEAT',status='offer',amount=1000,price=1000,market=900,gap=2000});assert(own)
local ui;local actions={};local m={state=s,uiArchive=archive,quote=function(_,n)return prices[n] or 700 end,contractOffers=function()return offers end,contractFarm=function()return 1 end,
    contractCommand=function(self,mode,id)actions[#actions+1]={mode,id};if mode=='accept' then self.contractSelected=own.id end;return 'OK' end,
    contractMapIsMarked=function()return false end,contractMapMark=function(_,c,toggle)actions[#actions+1]={'mark',c.good};return true,'OK' end,chartRange=function()end,
    batchTest=function()actions[#actions+1]={'report'};return 'OK' end,cmd=function()actions[#actions+1]={'cmd'};return 'OK' end}
ui=U.new(m)
local ops,labels={},{ };local cc={1,1,1,1};local bold=false
local scenario=arg and arg[3] or 'standard'
if scenario=='standard' then g_inGameMenu={pagingElement={absPosition={.092,.07},absSize={.892,.87}},pageSelector={absPosition={0,.07},absSize={.085,.87}}}
elseif scenario=='wide' then g_screenWidth,g_screenHeight=3440,1440;g_inGameMenu={pagingElement={getBorders=function()return .072,.061,.990,.949 end},pageSelector={absPosition={0,.061},absSize={.066,.888}}}
elseif scenario=='compact' then g_screenWidth,g_screenHeight=1280,1024;g_inGameMenu={pagingElement={absPosition={.112,.10},absSize={.87,.80}},pageSelector={absPosition={0,.10},absSize={.105,.80}}}
elseif scenario=='screenshot' then
    g_screenWidth,g_screenHeight=2048,1152
    local strip={absPosition={0,0},absSize={1,42/1152},parent={absPosition={0,0},absSize={1,1}}}
    local inner={absPosition={.62,.005},absSize={.36,.026},parent=strip}
    g_inGameMenu={pagingElement={absPosition={134/2048,63/1152},absSize={(2039-134)/2048,(1089-52)/1152}},pagingTabList={absPosition={0,42/1152},absSize={150/2048,1110/1152}},menuButton={{parent=inner}}}
elseif scenario=='fallback' then g_inGameMenu=nil
else error('unknown scenario '..scenario)end
local function near(a,b) return math.abs(a-b)<.000001 end
local expectedLeft=({standard=.085,wide=.066,compact=.105,screenshot=134/2048,fallback=134/2048})[scenario]
local expectedBottom=42/1152
local vl,vb,vw,vh=U.designViewport(g_inGameMenu)
assert(near(vl,expectedLeft) and near(vb,expectedBottom) and near(vl+vw,1) and near(vb+vh,1),'external viewport gutter: '..scenario)
-- Separate footer/rail validation: varied native footer scale, horizontal
-- menus and bogus parent containers must not reintroduce an arbitrary margin.
local function element(x,y,w,h)return {absPosition={x,y},absSize={w,h}}end
local footer={absPosition={0,0},absSize={1,.052},parent=element(0,0,1,1)}
local l,b,w,h=U.designViewport({pagingElement=element(.09,.08,.88,.86),pagingTabList=element(0,.052,.09,.948),menuButton={{parent=footer}}})
assert(near(l,.09) and near(b,.052) and near(l+w,1) and near(b+h,1),'native control strip not respected')
l,b,w,h=U.designViewport({pagingElement=element(.09,.08,.88,.80),pageSelector=element(0,.88,1,.12)})
assert(near(b+h,.88) and near(l+w,1),'native horizontal navigation not respected')
local function checkXY(x,y)
    local l,b,w,h=U.designViewport(g_inGameMenu);local e=.001
    assert(type(x)=='number' and x==x and x>=l-e and x<=l+w+e and y>=b-e and y<=b+h+e,('out of bounds: %s %s (%s)'):format(x,y,scenario))
end
local vertical,alignment,wrapWidth,widthScale,clipBox
local canvasCount=0
local strokes={}
local pixelRects={}
RenderText={ALIGN_LEFT=0,ALIGN_CENTER=1,VERTICAL_ALIGN_TOP=1,VERTICAL_ALIGN_BASELINE=2,VERTICAL_ALIGN_MIDDLE=3,DEFAULT_LINE_HEIGHT_SCALE=1}
function setTextAlignment(v)assert(v==RenderText.ALIGN_LEFT or v==RenderText.ALIGN_CENTER);alignment=v end
function setTextVerticalAlignment(v)vertical=v end
function setTextWrapWidth(v)wrapWidth=v end
function setTextWidthScale(v)widthScale=v end
function setTextLineHeightScale(v)assert(v==1)end
function setTextFirstLineIndentation(v)assert(v==0)end
function setTextLineBounds(a,b)assert(a==0 and b==0)end
function setTextClipArea(a,b,c,d)assert(a<=c and b<=d);clipBox={a,b,c,d}end
local function emit(kind,...)local a={kind,...};for i,v in ipairs(a)do a[i]=tostring(v):gsub('[\t\n\r]',' ')end;ops[#ops+1]=table.concat(a,'\t')end
emitOverlay=function(path,x,y,w,h,c) if path:find('gui/glyphs/',1,true) and c then emit('o',x,y,w,h,c[1],c[2],c[3],c[4],path) end end
function setTextColor(...)cc={...}end
function setTextBold(v)bold=v end
function getTextWidth(size,t)
    local sum=0
    for _,v in utf8.codes(t)do
        local c=utf8.char(v);sum=sum+(c:match('[ilI1%.:, ]') and .30 or c:match('[WMmw]') and .86 or .59)
    end
    return sum*size*(g_screenHeight/g_screenWidth)*(bold and 1.10 or 1)
end
function getTextHeight(size,t)return size*(scenario=='compact' and 1.28 or 1.15)end
function renderText(x,y,size,t)
    checkXY(x,y);assert(type(t)=='string');assert(size>0)
    for _,glyph in ipairs({'‹','›','←','→','↑','↓'}) do assert(not t:find(glyph,1,true),'directional icon still uses a font glyph: '..t) end
    assert(wrapWidth==0 and widthScale==1,'inherited text renderer state')
    local w,h=getTextWidth(size,t),getTextHeight(size,t)
    if t=='Enter' and RenderText.VERTICAL_ALIGN_MIDDLE~=nil then
        assert(alignment==RenderText.ALIGN_CENTER and vertical==RenderText.VERTICAL_ALIGN_MIDDLE,'Enter must use native middle/center alignment')
        -- The normalized drawing origin is exactly the keycap center. Resolve
        -- to the visual top-left for the same overlap and clipping checks.
        local nav=LEMarketLocale.isGerman() and 'Navigation' or 'Navigation';local selectLabel=LEMarketLocale.isGerman() and 'Auswählen' or 'Select'
        local wasBold=bold;bold=false;local wn=getTextWidth(13*vh/900,nav)*1600/vw;local ws=getTextWidth(13*vh/900,selectLabel)*1600/vw;bold=true
        local kw=getTextWidth(13*vh/900,'Enter')*1600/vw+17;bold=wasBold
        local expected=40+56+wn+33+56+ws+33+kw/2
        assert(near(x,vl+expected*vw/1600) and near(y,vb+(900-873)*vh/900),'Enter key legend is not centered')
        x=x-w/2;y=y+h/2
    else assert(alignment==RenderText.ALIGN_LEFT and vertical==RenderText.VERTICAL_ALIGN_TOP,'inherited text renderer state') end
    checkXY(x+w,y-h);assert(clipBox and x>=clipBox[1]-.00001 and x+w<=clipBox[3]+.00001 and y<=clipBox[4]+.00001 and y-h>=clipBox[2]-.00001,'text clipped: '..t)
    labels[#labels+1]={x=x,y=y-h,w=w,h=h,t=t}
    emit('t',x,y,size,bold and 1 or 0,cc[1],cc[2],cc[3],t)
end
function drawFilledRect(x,y,w,h,r,g,b,a)
    checkXY(x,y);checkXY(x+w,y+h);assert(w>0 and h>0)
    if near(x,vl) and near(y,vb) and near(w,vw) and near(h,vh) then
        local gray=U.fillColor({34/255,34/255,34/255,1})[1]
        assert(near(r,gray) and near(g,gray) and near(b,gray) and a==1,'canvas must be opaque native-style gray');canvasCount=canvasCount+1
    end
    local sw,sh=g_screenWidth,g_screenHeight
    local function round(v)return math.floor(v+.5)end
    if near(h*sh,1) and near(x*sw,round(x*sw)) and near(y*sh,round(y*sh)) and near(w*sw,round(w*sw)) then
        local key=round(x*sw)..':'..round(y*sh)..':'..round(w*sw)
        local runs=pixelRects[key] or {};runs[#runs+1]={r=r,g=g,b=b,a=a};pixelRects[key]=runs
    end
    emit('r',x,y,w,h,r,g,b,a)
end
function drawLine2D(x,y,x2,y2,thick,r,g,b,a)checkXY(x,y);checkXY(x2,y2);strokes[#strokes+1]={x=(x-vl)*1600/vw,y=900-(y-vb)*900/vh,x2=(x2-vl)*1600/vw,y2=900-(y2-vb)*900/vh,r=r,g=g,b=b};emit('l',x,y,x2,y2,thick,r,g,b,a)end
local target=arg and arg[2];if target=='' then target=nil end;local count=0
local function draw(name,fn)
    fn();ops={};labels={};strokes={};overlayList={};pixelRects={};canvasCount=0;vertical=99;wrapWidth=.05;widthScale=2;U.draw(ui);assert(not ui.designFailed,name..': '..tostring(ui.designFailed));assert(#ui.hits>=(ui.designDrop and 1 or 7));assert(#ops>30);assert(canvasCount==1,'missing full-canvas background: '..name);count=count+1
    assert(vertical==RenderText.VERTICAL_ALIGN_BASELINE and alignment==RenderText.ALIGN_LEFT and wrapWidth==0 and widthScale==1,'renderer not restored')
    for i,a in ipairs(labels)do for j=i+1,#labels do local b=labels[j];local dx=math.min(a.x+a.w,b.x+b.w)-math.max(a.x,b.x);local dy=math.min(a.y+a.h,b.y+b.h)-math.max(a.y,b.y);assert(dx<=.001 or dy<=.001,'OVERLAP '..scenario..' '..name..' | '..a.t..' | '..b.t) end end
    -- Shared KPI captions on every view must retain 14 design units of
    -- measurable clearance to the lower card edge (including taller fonts).
    local metricTop=({['01_overview']=226,['02_market']=286,['03_live']=286,['04_planning']=286,['07_farming']=226,['08_industry']=286,['11_virtual']=280})[name]
    if metricTop then
        local baselineCount=0
        for _,a in ipairs(labels) do
            local top=900-(a.y+a.h-vb)*900/vh;local bottom=900-(a.y-vb)*900/vh
            local x=(a.x-vl)*1600/vw
            if top>=metricTop+65 and top<metricTop+95 and (metricTop==286 and x>=370 or metricTop~=286) then
                assert(bottom<=metricTop+99-14+.00001,'KPI caption too close to bottom: '..name..' '..a.t);baselineCount=baselineCount+1
            end
        end
        if name=='08_industry' or name=='01_overview' then assert(baselineCount>=3,'missing KPI captions in '..name) end
    end
    if name=='01_overview' then
        local vp=ui.designViewport;assert(vp.w*vp.h>.816*.755,'dashboard did not grow');local captions=0;for _,a in ipairs(labels)do if a.t=='Regionale Versorgung' or a.t=='Regional supply' then captions=captions+1 end end;assert(captions==4,'sector captions missing or clipped')
        local pea,number;for _,a in ipairs(labels)do if a.t==D.title('PEA') then pea=a;break end end
        if pea then for _,a in ipairs(labels)do if (a.t=='-3,1 %' or a.t=='-3.1 %') and math.abs(a.y-pea.y)<.003 and a.x>pea.x then number=a;break end end end
        assert(pea and number and pea.x+pea.w<number.x,'pea and value not separated')
    end
    if target then local f=assert(io.open(target..'/'..name..'.tsv','w'));f:write(table.concat(ops,'\n'));f:close()end
    print('PASS '..g_languageShort..' UI '..name..' ('..#ui.hits..' hit zones)')
end
-- Check mask geometry separately from rendering: left/right mirroring,
-- vertical rotation and coverage fractions for real screen sizes.
local function maskGrid(name,n)
    local grid={};for y=0,n-1 do grid[y]={};for x=0,n-1 do grid[y][x]=0 end end
    local partial=false;local total=0
    for _,v in ipairs(U.designGlyphMask(name,n))do
        assert(v.alpha>0 and v.alpha<=1 and v.x>=0 and v.x+v.w<=n and v.y>=0 and v.y<n)
        if v.alpha<1 then partial=true end
        for x=v.x,v.x+v.w-1 do assert(grid[v.y][x]==0);grid[v.y][x]=v.alpha;total=total+v.alpha end
    end
    assert(partial and total>0 and total<n*n*.65,'mask lacks antialias coverage or too solid: '..name)
    return grid
end
for _,n in ipairs({11,20,37})do
    local r=maskGrid('chevron_right',n);local l=maskGrid('chevron_left',n);local up=maskGrid('chevron_up',n);local down=maskGrid('chevron_down',n)
    for y=0,n-1 do for x=0,n-1 do
        assert(near(l[y][x],r[y][n-1-x]) and near(up[y][x],r[x][n-1-y]) and near(down[y][x],r[n-1-x][y]),'direction mask mirror/rotation mismatch')
    end end
    maskGrid('arrow_right',n);maskGrid('point',n)
end
local function verifyGlyph(name,cx,cy,size,color)
    local sw,sh=g_screenWidth,g_screenHeight
    local n=math.max(5,math.min(64,math.floor(math.min(size*vw/1600*sw,size*vh/900*sh)+.5)))
    local left=math.floor((vl+cx*vw/1600)*sw-n/2+.5);local bottom=math.floor((vb+(900-cy)*vh/900)*sh-n/2+.5)
    for _,run in ipairs(U.designGlyphMask(name,n))do
        local key=(left+run.x)..':'..(bottom+n-1-run.y)..':'..run.w;local matched=0
        for _,r in ipairs(pixelRects[key] or {})do if near(r.r,color[1]) and near(r.g,color[2]) and near(r.b,color[3]) and near(r.a,run.alpha) then matched=matched+1 end end
        assert(matched==1,'missing or duplicate pixel-aligned glyph span: '..name..' '..key)
    end
end
local white=U.fillColor({242/255,242/255,242/255,1})
draw('01_overview',function()ui.tab=1 end)
verifyGlyph('chevron_left',55,873,20,white);verifyGlyph('chevron_right',81,873,20,white)
draw('02_market',function()ui.tab=2;ui.selected='OAT';ui.marketListInitialised=false end)
-- Verify the common live origin: both line endpoints match before raster
-- rounding, and a single centered point mask is drawn on that coordinate.
local raw=s.goods.OAT.history[#s.goods.OAT.history].price
assert(raw==805 and prices.OAT==871)
local chartFirst=math.max(0,s.month-ui.range+1);local chartLast=s.month+(ui.forecastHorizon or 6)
local todayX=453+(s.month-chartFirst)/math.max(1,chartLast-chartFirst)*(1525-453)
local green=U.fillColor({192/255,230/255,125/255,1});local amber=U.fillColor({233/255,184/255,120/255,1})
local historyY,forecastY
for _,v in ipairs(strokes) do
    if near(v.x2,todayX) and near(v.r,green[1]) and near(v.g,green[2]) then historyY=v.y2 end
    if near(v.x,todayX) and near(v.r,amber[1]) and near(v.g,amber[2]) then forecastY=v.y end
end
assert(historyY and forecastY and near(historyY,forecastY),'forecast and history do not share the live endpoint')
verifyGlyph('point',todayX,historyY,10,green)
assert(s.goods.OAT.history[#s.goods.OAT.history].price==raw,'chart mutated stored history')
local function verifyChevron(cx,cy,direction,enabled)
    local value=enabled and 242/255 or 149/255;verifyGlyph('chevron_'..direction,cx,cy,20,U.fillColor({value,value,value,1}))
end
local function goPage(x,y)local v=ui.designViewport;return U.click(ui,v.x+x*v.w/1600,v.y+(900-y)*v.h/900)end
ui.offset=0;ui.marketListInitialised=true;strokes={};overlayList={};pixelRects={};U.draw(ui)
assert(not ui.designFailed);verifyChevron(252,805,'left',false);verifyChevron(307,805,'right',true)
assert(not goPage(252,805) and ui.offset==0,'disabled previous page must not respond')
assert(goPage(307,805) and ui.offset==8,'next arrow click failed')
strokes={};overlayList={};pixelRects={};U.draw(ui);assert(not ui.designFailed);verifyChevron(252,805,'left',true)
assert(goPage(252,805) and ui.offset==0,'previous arrow click failed')
ui.selected='OAT';ui.marketListInitialised=false

local first=made;U.draw(ui);assert(made==first,'overlay handles should be cached')
draw('03_live',function()ui.selected='WHEAT';ui.flowDetail=true;ui.flowLive=true end)
draw('04_planning',function()ui.flowDetail=false;ui.planning=true end)
draw('05_news',function()ui.tab=3;ui.newsDetail='article' end)
draw('06_news_data',function()ui.newsDetail='forecast' end)
draw('07_farming',function()ui.tab=4;ui.farmSelected='WHEAT' end)
draw('08_industry',function()ui.tab=5;ui.industryName='FLOUR' end)
draw('09_offers',function()ui.tab=6;ui.contractView='offers';ui.offerItem=offers[2]end)
local function click(x,y)local v=ui.designViewport;assert(U.click(ui,v.x+x*v.w/1600,v.y+(900-y)*v.h/900))end
-- The engine can draw all submitted font/overlay commands on top of filled
-- rectangles, so inspect actual foreground submissions rather than hoping
-- a later opaque rectangle hides an earlier label.
local B=U.designBridge
local function intersects(a,b,margin)
    margin=margin or 0
    return a.x<b.x+b.w+margin and a.x+a.w>b.x-margin and a.y<b.y+b.h+margin and a.y+a.h>b.y-margin
end
local function verifyPopup(name,id,x,values,optionLabels,field)
    ui[field]='all';if field=='contractSort' then ui[field]='gap' end
    labels={};overlayList={};U.draw(ui);assert(not ui.designFailed)
    local before=labels
    click(x,312)
    draw(name,function()assert(ui.designDrop==id)end)
    local bounds=assert(ui.designDropBounds);assert(#ui.hits==#values)
    assert(bounds.x+bounds.w<=vl+954*vw/1600+.000001,'popup overlaps contract detail panel')
    local found={}
    for _,a in ipairs(labels)do
        if intersects(a,bounds) then
            assert(a.x>=bounds.x and a.x+a.w<=bounds.x+bounds.w and a.y>=bounds.y and a.y+a.h<=bounds.y+bounds.h,'text cuts across popup edge: '..a.t)
            found[#found+1]=a.t
        end
    end
    assert(#found==#values,'foreground bleed: expected '..#values..' popup labels, got '..#found)
    for i,v in ipairs(values)do assert(found[i]==optionLabels[v], 'unexpected popup text: '..tostring(found[i])) end
    for _,a in ipairs(overlayList)do assert(not intersects({x=a.x-a.w/2,y=a.y-a.h/2,w=a.w,h=a.h},bounds),'icon bleeds through popup')end
    local obscured=0
    for _,prior in ipairs(before)do
        if intersects(prior,bounds) then obscured=obscured+1
        elseif not intersects(prior,bounds,8*math.max(vw/1600,vh/900)) then
            local still=false
            for _,a in ipairs(labels)do if a.t==prior.t and near(a.x,prior.x) and near(a.y,prior.y) then still=true;break end end
            assert(still,'uncovered table label removed: '..prior.t)
        end
    end
    assert(obscured>0,'popup test must exercise actual underlying labels')
    -- Clicking outside dismisses the modal without acting on the underlying view.
    local previousTab=ui.tab;local previousActions=#actions
    click(20,180);assert(not ui.designDrop and ui.tab==previousTab and #actions==previousActions)
    labels={};U.draw(ui);assert(not ui.designFailed and not ui.designDropBounds)
    assert(#labels==#before,'underlying table did not recover after dismissal')
    -- Reopen and choose a different option. Only the dropdown hit zones work.
    click(x,312);labels={};U.draw(ui)
    local h=ui.hits[2];assert(h and U.click(ui,h.x+h.w/2,h.y+h.h/2))
    assert(ui[field]==values[2] and not ui.designDrop and #actions==previousActions,'dropdown selection failed')
    ui[field]=field=='contractSort' and 'gap' or 'all';labels={};U.draw(ui);assert(not ui.designFailed)
end
verifyPopup('09a_offer_category','contractCat',450,B.contractCats,B.contractCatLabels,'contractCategory')
verifyPopup('09b_offer_type','contractFilter',630,B.orderFilters,B.orderFilterLabels,'contractFilter')
verifyPopup('09c_offer_sort','contractSort',850,B.contractSorts,B.contractSortLabels,'contractSort')
ui.offerItem=offers[2];U.draw(ui)
click(1400,794);assert(actions[#actions][1]=='mark')
click(1150,794);assert(actions[#actions][1]=='accept' and ui.contractView=='own')
draw('10_own',function()ui.tab=6;ui.contractView='own';ui.contractItem=own.id end)
verifyPopup('10a_own_category','contractCat',450,B.contractCats,B.contractCatLabels,'contractCategory')
verifyPopup('10b_own_status','contractFilter',630,B.contractStatuses,B.contractStatusLabels,'contractStatus')
verifyPopup('10c_own_sort','contractSort',850,B.contractSorts,B.contractSortLabels,'contractSort')

draw('11_virtual',function()ui.contractView='virtual' end)
draw('12_settings',function()ui.tab=7 end)
click(1420,735);assert(actions[#actions][1]=='report')
LEFarmEconomy.enable(s)
s.business={MILK={factor=1.15,utilisation=.72,margin=.1,effective=s.month+6,nextFactor=1.30}}
local F=LEFarmEconomy
local farmSurvey={farmAreas={[1]=28.13},farmFields={[1]={{id='14',ha=7.42,good='WHEAT',potential=66800},{id='2',ha=5.44,good='OAT',potential=31008}}},farms={[1]={WHEAT=66800,OAT=31008}},yields={WHEAT=9000,OAT=5700}}
-- Force a field dropdown beyond a single page.
for i=30,46 do farmSurvey.farmFields[1][#farmSurvey.farmFields[1]+1]={id=tostring(i),ha=.6}end
ui.manager.farmSnapshot=function()return F.plan(s,1,farmSurvey,{WHEAT=90000,OAT=15000,BARLEY=0,MILK=228}),farmSurvey,1 end
local function hasLabel(v)for _,a in ipairs(labels)do if a.t==v then return true end end;return false end
for _,mode in ipairs({'stock','fields','calendar','profit','companies','alerts'})do draw('27_farm_'..mode,function()ui.tab=8;ui.farmMode=mode;ui.farmOffset=0 end)end
draw('28_stock_default',function()ui.farmMode='stock';ui.farmOffset=0 end)
assert(hasLabel(D.title('WHEAT')) and hasLabel(D.title('OAT')) and hasLabel(D.title('MILK')) and not hasLabel(D.title('BARLEY')))
click(880,427);draw('28a_stock_filter_popup',function()assert(ui.designDrop=='farmFilterStock')end)
assert(#ui.hits==7);local h=ui.hits[6];assert(U.click(ui,h.x+h.w/2,h.y+h.h/2));assert(ui.farmFilterStock=='empty')
draw('28b_stock_empty',function()end);assert(hasLabel(D.title('BARLEY')) and not hasLabel(D.title('WHEAT')))
ui.farmFilterStock='stock'
click(1330,427);draw('28c_stock_sort_popup',function()assert(ui.designDrop=='farmSortStock')end)
h=ui.hits[2];assert(U.click(ui,h.x+h.w/2,h.y+h.h/2));assert(ui.farmSortStock=='stock')
draw('28d_stock_order',function()end);local wheat,oat;for _,a in ipairs(labels)do if a.t==D.title('WHEAT') then wheat=a.y elseif a.t==D.title('OAT')then oat=a.y end end;assert(wheat and oat and wheat>oat,'inventory did not sort descending')
draw('28e_stock_search',function()ui.farmOffset=15;assert(U.applySearch(ui,'searchFarmStock','MILK'));assert(ui.farmOffset==0)end)
assert(hasLabel(D.title('MILK')) and not hasLabel(D.title('WHEAT')))
draw('28f_fields_search',function()ui.farmMode='fields';ui.farmCropPlan=false;assert(U.applySearch(ui,'searchFarmFields','14'))end)
assert(hasLabel(D.title('WHEAT')) and not hasLabel(D.title('OAT')))
draw('28g_crop_search',function()ui.farmCropPlan=true;assert(U.applySearch(ui,'searchFarmCrops','WHEAT'))end)
assert(hasLabel(D.title('WHEAT')) and not hasLabel(D.title('OAT')))
click(1350,509);draw('28h_field_popup_page1',function()assert(ui.designDrop=='farmAssign:WHEAT')end)
assert(#ui.hits==13,'field popup must paginate')
h=ui.hits[#ui.hits];assert(U.click(ui,h.x+h.w/2,h.y+h.h/2))
draw('28i_field_popup_page2',function()assert(ui.designDropPage==2 and ui.designDrop=='farmAssign:WHEAT')end)
h=ui.hits[1];assert(U.click(ui,h.x+h.w/2,h.y+h.h/2))
draw('28j_field_popup_back',function()assert(ui.designDropPage==1)end)
h=ui.hits[2];assert(U.click(ui,h.x+h.w/2,h.y+h.h/2));assert(F.assignment(s,1,'14')=='WHEAT')
draw('28k_assigned_crop_area',function()end);assert(hasLabel(D.num(7.42,2)..' ha'),'assigned field surface missing')
draw('28l_crop_oat',function()assert(U.applySearch(ui,'searchFarmCrops','OAT'))end)
click(1350,509);draw('28m_reassign_popup',function()assert(ui.designDrop=='farmAssign:OAT')end)
h=ui.hits[2];assert(U.click(ui,h.x+h.w/2,h.y+h.h/2));assert(F.assignment(s,1,'14')=='OAT')
draw('28n_field_actual_and_planned',function()ui.farmCropPlan=false;ui.farmOffset=0 end);assert(hasLabel(D.title('OAT')) and hasLabel(D.title('WHEAT')))
draw('28o_profit_search',function()ui.farmMode='profit';assert(U.applySearch(ui,'searchFarmProfit','WHEAT'))end);assert(hasLabel(D.title('WHEAT')) and not hasLabel(D.title('OAT')))
draw('28p_profit_plan_filter',function()assert(U.applySearch(ui,'searchFarmProfit',''));ui.farmFilterProfit='planned';ui.farmSortProfit='margin' end);assert(hasLabel(D.title('OAT')) and not hasLabel(D.title('WHEAT')))
draw('28q_alert_search',function()ui.farmMode='alerts';assert(U.applySearch(ui,'searchFarmAlerts','OAT'))end);assert(hasLabel(D.title('OAT')) and not hasLabel(D.title('WHEAT')))
local was=s.goods.OAT.watch
click(160,512);assert(s.goods.OAT.watch~=(was or 0))
draw('28r_alert_after_toggle',function()ui.farmFilterAlerts='watched'end);assert(hasLabel(D.title('OAT')))
-- Empty search is reset and no other tab shares the query.
draw('28s_alert_no_matches',function()assert(U.applySearch(ui,'searchFarmAlerts','__NOT_A_COMMODITY__'))end);assert(not hasLabel(D.title('OAT')))
-- New company status and pending forecast render without overlaps.
s.business.MILK.foundedAt=s.month+5
draw('29_foundation_planned',function()ui.farmMode='companies';ui.farmOffset=0 end)
assert(hasLabel(LEMarketLocale.buyer(C.foundedName(s,'MILK'),D.title)))
s.business.MILK.foundedAt=s.month
draw('29a_foundation_open',function()end)
W.cancelForecast(s);m.asyncForecast=true;m.uiRevision=(m.uiRevision or 0)+1
ui.farmProfitCache=nil
draw('29b_forecast_pending',function()ui.tab=2;ui.selected='OAT';ui.flowDetail=false;ui.planning=false;ui.showForecast=true;ui.forecastHorizon=24 end)
assert(W.forecastPending(s))
draw('29c_profit_pending',function()ui.tab=8;ui.farmMode='profit';ui.farmOffset=0;ui.farmFilterProfit='all' end)
W.cancelForecast(s);m.asyncForecast=false;m.uiRevision=m.uiRevision+1
s.businessStart=nil;s.business=nil
draw('13_storage',function()ui.tab=2;ui.selected='WHEAT';ui.planning=false;ui.flowDetail=true;ui.flowLive=false;ui.flowSupply=true end)
draw('14_month',function()ui.flowSupply=false;ui.flowLive=false end)
draw('15_history',function()ui.flowHistory=true end)
draw('16_no_results',function()ui.tab=2;U.applySearch(ui,'searchMarket','NOT_AVAILABLE_XYZ')end)
draw('17_disabled',function()s.enabled=false;ui.tab=1 end)
draw('18_disabled_settings',function()ui.tab=7 end)
s.enabled=true
local fresh=E.new(0,123,false);fresh.enabled=true;E.ensure(fresh,'UNSUPPORTED');fresh.fieldArea=0
local oldM=ui.manager;ui=U.new({state=fresh,uiArchive=D.new(),quote=function()return nil end,contractOffers=function()return {}end,contractFarm=function()return 1 end})
draw('19_first_load_overview',function()ui.tab=1 end)
draw('20_first_load_index',function()ui.tab=2;ui.selected='UNSUPPORTED' end)
draw('21_first_load_balance',function()ui.flowDetail=true;ui.flowLive=true end)
draw('22_first_load_planning',function()ui.flowDetail=false;ui.planning=true end)
draw('23_first_load_news',function()ui.tab=3 end)
draw('24_first_load_farm',function()ui.tab=4 end)
draw('25_first_load_industry',function()ui.tab=5 end)
draw('26_first_load_contracts',function()ui.tab=6 end)
local savedTint=setOverlayColor;setOverlayColor=nil;ui.tab=1;U.draw(ui);assert(not ui.designFailed,'texture-independent icon rendering failed');setOverlayColor=savedTint
assert(rendered>0 and made>0);U.releaseDesignIcons();assert(deleted==made)
print('Passed '..count..' UI designs plus supersampled pixel icons, shared chart origin, KPI clearance, icon cache, dropdown occlusion/actions, contract actions and export ('..g_languageShort..', '..scenario..')')
