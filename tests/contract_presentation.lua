-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2026 Living Economy contributors
-- Contract UI presentation and station-specific live comparison quotes.
for _,n in ipairs({'MarketEngine','WorldMarket','LiveMarket','MarketContracts','MarketChart','MarketUIData','AgrarMarketUI'}) do dofile('scripts/'..n..'.lua') end
local C,B,E,U=LEMarketContracts,LEMarketContracts.board,LEMarketEngine,LEAgrarMarketUI
local D=LEMarketUIData
local function near(a,b) assert(math.abs(a-b)<.001,tostring(a)..' != '..tostring(b)) end
local function station(name,price)
    return {getName=function() return name end,price=price,isSellingPoint=true,acceptedFillTypes={[1]=true},addFillLevelFromTool=function()end,getEffectiveFillTypePrice=function(self)return self.price end}
end
local a,b=station('Bäckerei Brunner',.384),station('Landhandel Nord',.500)
local q={stock=700000,plan={target=800000,safety=200000},ref=500000,desired=400000,offer=0,sold=0,pending=0,player=0,farm=0,consumer=300000,inputWanted=0}
local s={enabled=true,month=18,live={slot=0,rows={POTATO=q},routes={}},goods={}}
local ctx={ownedArea=13.14,yields={POTATO=41000},harvest={POTATO={5,6}},sow={POTATO={1,2}}}
local ids={[1]='POTATO'}
local function offers()return B.offers(s,{a,b},ids,1,nil,nil,ctx,{POTATO=0})end
local rows=offers()
local order;for _,o in ipairs(rows) do if o.kind=='harvest' and o.size=='large' then order=o end end
assert(order and order.amount>0)
assert(order.created==18 and order.acceptUntil==19 and order.startMonth==29 and order.deadline==30)
assert(D.date(order.acceptUntil)=='Okt · Jahr 2' and D.date(order.startMonth)=='Aug · Jahr 3' and D.date(order.deadline)=='Sep · Jahr 3')
local originalPrice,marketAtCreation,oid=order.price,order.market,order.offerId
local current=order.station==a:getName() and a.price*1000 or b.price*1000;near(order.currentMarket,current)
a.price=.491;b.price=.621
rows=offers();for _,o in ipairs(rows) do
    near(o.currentMarket,o.station==a:getName() and 491 or 621)
    if o.offerId==oid then order=o;near(order.price,originalPrice);near(order.market,marketAtCreation) end
end
assert(B.find(s.contractBoard,order.offerId).currentMarket==nil)
print('PASS: station-specific current price updates independently of frozen offer, dates and amount; no snapshot mutation')
-- The premium sort uses the current comparison, not the historic quote.
local x={good='POTATO',station='A',price=400,market=333,currentMarket=800,amount=100,farm=1,status='offer',offerId=901}
local y={good='POTATO',station='B',price=400,market=800,currentMarket=200,amount=100,farm=1,status='offer',offerId=902}
local sorted=U.contractRows(s,{x,y},'','all','premium',nil,1,'all')
assert(sorted[1].c==y)
print('PASS: contract premium sorting follows current station quote')
-- Record normalized render calls including actual text widths approximated
-- conservatively. Every selected detail string must stay inside its column,
-- outside every action hit region and vertically clear of adjacent lines.
g_fillTypeManager={fillTypes={{name='POTATO',title='Kartoffeln'}}}
local rendered,rects,lines,bold,tc={},{},{},false,nil
function setTextColor(...)tc={...}end
function setTextBold(v)bold=v end
function getTextWidth(size,t)return utf8.len(t)*size*(bold and .39 or .36)end
function renderText(x,y,size,t)rendered[#rendered+1]={x=x,y=y,size=size,t=t,w=getTextWidth(size,t),bold=bold,color=tc}end
function drawFilledRect(x,y,w,h,...)rects[#rects+1]={x=x,y=y,w=w,h=h,color={...}}end
function drawLine2D(x,y,X,Y,w,...)lines[#lines+1]={x=x,y=y,X=X,Y=Y,w=w,color={...}}end
local m={state=s,contractFarm=function()return 1 end,contractOffers=offers,contractCommand=function()return 'OK' end,contractMapMark=function()return true,'OK' end,contractMapIsMarked=function()return false end}
local u=U.new(m);u.tab=6;u.contractView='offers';u.searchContracts='Kartoffeln';u.offerItem=order;u.contractSort='amount'
local function reset()rendered={};rects={};lines={};u.hits={}end
local function check()
    local details={}
    for _,v in ipairs(rendered) do
        if v.y>=.195 and v.y<=.283 then
            assert(v.x>=.116 and (v.x<.505 and v.x+v.w<=.5 or v.x>=.518 and v.x+v.w<=.89),'detail outside column: '..v.t)
            for _,h in ipairs(u.hits) do
                local overlap=math.min(v.x+v.w,h.x+h.w)-math.max(v.x,h.x)>1e-8 and math.min(v.y+v.size,h.y+h.h)-math.max(v.y-.003,h.y)>1e-8
                assert(not overlap,'text overlaps button: '..v.t)
            end
            details[#details+1]=v
        end
    end
    for i,v in ipairs(details) do for j=i+1,#details do local r=details[j];assert(not(math.min(v.x+v.w,r.x+r.w)-math.max(v.x,r.x)>1e-8 and math.min(v.y+v.size,r.y+r.size)-math.max(v.y-.003,r.y-.003)>1e-8),'details overlap') end end
    assert(#details>=8)
end
local function has(prefix,needle)
    for _,v in ipairs(rendered) do if v.t:find(prefix,1,true) and (not needle or v.t:find(needle,1,true)) then return true end end
end
reset();U.contracts(u,s);check()
assert(has('Annahmefrist bis:','Okt · Jahr 2') and has('Lieferung:','Aug – Sep · Jahr 3'))
assert(has('Markt aktuell:',D.num(order.currentMarket)) and has('Festwert:',D.num(order.amount*order.price/1000)))
assert(has('Fläche: Basis') and has('Hofpotenzial') and has('10 % Strafe'))
-- Optional normalized drawing capture for a visual check outside the game.
if arg[1] then
    local f=assert(io.open(arg[1],'w'))
    for _,v in ipairs(rects) do f:write(string.format('R\t%.5f\t%.5f\t%.5f\t%.5f\t%.4f\t%.4f\t%.4f\n',v.x,v.y,v.w,v.h,v.color[1],v.color[2],v.color[3])) end
    for _,v in ipairs(lines) do f:write(string.format('L\t%.5f\t%.5f\t%.5f\t%.5f\t%.4f\t%.4f\t%.4f\t%.4f\n',v.x,v.y,v.X,v.Y,v.w,v.color[1],v.color[2],v.color[3])) end
    for _,v in ipairs(rendered) do f:write(string.format('T\t%.5f\t%.5f\t%.5f\t%d\t%.4f\t%.4f\t%.4f\t%s\n',v.x,v.y,v.size,v.bold and 1 or 0,v.color[1],v.color[2],v.color[3],v.t)) end
    f:close()
end
print('PASS: selected harvest offer: distinct validity and delivery dates, live quote, plan estimate, penalty and non-overlapping text/actions')
local c=assert(C.accept(s,order));assert(c.currentMarket==nil and c.market==marketAtCreation);near(c.price,originalPrice)
u.contractView='own';u.contractItem=c.id;c.technicalHold=1
reset();U.contracts(u,s);check();assert(has('Kündigen (straffrei)') and has('Lieferpriorität'))
c.technicalHold=0;c.status='completed';c.delivered=c.amount
reset();U.contracts(u,s);check();assert(has('Vertrag abrechnen') and has('Strafe:'))
print('PASS: own active/technical hold and completed contracts preserve details, priority, settlement and map action separation')
