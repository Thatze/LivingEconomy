-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2026 Living Economy contributors
-- Run at package root: texlua tests/contract_map.lua
for _,name in ipairs({'MarketEngine','WorldMarket','LiveMarket','MarketChart','MarketContracts','MarketUIData','AgrarMarketUI'}) do dofile('scripts/'..name..'.lua') end
local m;function addModEventListener(v)m=v end;function addConsoleCommand()end;function removeConsoleCommand()end
dofile('scripts/MarketIntegration.lua');m:loadMap()
local function hotspot(x,z,kind) return {getWorldPosition=function()return x,z end,placeableType=kind} end
local a,b,load=hotspot(100,200,1),hotspot(-320,25,1),hotspot(-500,25,2)
local function station(n,owner) return {getName=function()return n end,isSellingPoint=true,owningPlaceable=owner} end
local st=station('Ballen Verkaufsstation',{getHotspot=function()return a end})
local st2=station('Mühle',{mapHotspots={load,b}})
local st3=station('Ohne Kartenpunkt',{})
PlaceableHotspot={TYPE={UNLOADING=1}}
local native=hotspot(500,500,1);local sets=0
local mission={getFarmId=function()return 1 end,currentMapTargetHotspot=native,storageSystem={unloadingStations={st,st2,st3}},setMapTargetHotspot=function(self,h)sets=sets+1;self.currentMapTargetHotspot=h end}
g_currentMission=mission
local function offer(n,g) return {station=n,good=g or 'STRAW',status='offer',amount=3000,price=70,market=65,gap=6000,created=16,startMonth=16,deadline=17,kind='harvest',farm=1} end
local o,p,missing=offer('Ballen Verkaufsstation'),offer('Mühle','WINTERWHEAT'),offer('Ohne Kartenpunkt','WHEAT')
assert(m:contractMapMark(o,false));assert(mission.currentMapTargetHotspot==a and sets==1 and m:contractMapIsMarked(o))
assert(m:contractMapMark(o,false));assert(sets==1)
assert(m:contractMapMark(p,true));assert(mission.currentMapTargetHotspot==b and sets==2 and not m:contractMapIsMarked(o))
assert(m:contractMapMark(p,true));assert(mission.currentMapTargetHotspot==nil and sets==3)
print('PASS: native marker set, repeat, switch, remove, multi-hotspot unloading selection')
mission.currentMapTargetHotspot=native;local previous=sets
assert(not m:contractMapMark(missing,true));assert(mission.currentMapTargetHotspot==native and sets==previous)
mission.storageSystem.unloadingStations[4]=station('Mühle',{getHotspot=function()return a end})
assert(not m:contractMapMark(p,false));assert(mission.currentMapTargetHotspot==native and sets==previous)
mission.storageSystem.unloadingStations[4]=nil
local old=mission.setMapTargetHotspot;mission.setMapTargetHotspot=function() error('unsupported') end
assert(not m:contractMapMark(o,false));assert(mission.currentMapTargetHotspot==native);mission.setMapTargetHotspot=old
assert(m:contractMapMark(o,false));mission.currentMapTargetHotspot=native;assert(not m:contractMapIsMarked(o));assert(m:contractMapMark(o,true));assert(mission.currentMapTargetHotspot==a)
print('PASS: missing/ambiguous station and API errors do not disturb other navigation; external target changes respected')
local s={enabled=true,month=16,live={slot=7,rows={}}};m.state=s;m.contractOffers=function()return {o,p,missing} end;m.syncContractProbe=function()end
assert(m:contractCommand('accept',2):find('Kartenmarkierung gesetzt',1,true));local c=LEMarketContracts.find(s,m.contractSelected);assert(c and c.good=='WINTERWHEAT' and c.delivered==0 and mission.currentMapTargetHotspot==b)
assert(m:contractCommand('accept',3):find('Vertrag angenommen',1,true));assert(LEMarketContracts.find(s,m.contractSelected).good=='WHEAT' and mission.currentMapTargetHotspot==b)
print('PASS: automatic acceptance marker, missing hotspot never prevents contract acceptance')
local U=LEAgrarMarketUI;function setTextColor()end;function setTextBold()end;function renderText()end;function drawFilledRect()end;function drawLine2D()end
local u=U.new(m);u.tab=7;u.contractView='own';u.contractItem=c.id
for _,view in ipairs({'own','offers'}) do
    u.contractView=view;u.offerItem=o;u.hits={};U.contracts(u,s)
    local hit;for i,a in ipairs(u.hits) do if a.x==.65 and a.y==.145 then hit=a end;for j=i+1,#u.hits do local b=u.hits[j];assert(not(math.min(a.x+a.w,b.x+b.w)-math.max(a.x,b.x)>1e-8 and math.min(a.y+a.h,b.y+b.h)-math.max(a.y,b.y)>1e-8),'overlap') end end
    assert(hit,'missing marker button');hit.action();assert(u.contractResult)
end
assert(mission.currentMapTargetHotspot==a)
print('PASS: selected offer and existing contract map button with non-overlapping hitboxes')
