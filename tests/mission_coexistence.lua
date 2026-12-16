-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2026 Living Economy contributors
-- Run from package root: texlua tests/mission_coexistence.lua
local function near(a,b) assert(math.abs(a-b)<.00001,tostring(a)..' != '..tostring(b)) end
for _,name in ipairs({'MarketEngine','WorldMarket','LiveMarket','MarketChart','MarketContracts','MarketUIData','AgrarMarketUI'}) do dofile('scripts/'..name..'.lua') end
local C=LEMarketContracts
local m;function addModEventListener(v)m=v end;function addConsoleCommand()end;function removeConsoleCommand()end
dofile('scripts/MarketIntegration.lua');m:loadMap()
local function station(name)
    return {getName=function()return name end,isSellingPoint=true,acceptedFillTypes={[1]=true,[2]=true},totalReceived={[1]=0,[2]=0},totalPaid={[1]=0,[2]=0}}
end
local st,other=station('Ballen Verkaufsstation'),station('Andere Stelle')
local state={enabled=true,month=16,live={slot=7,rows={}}};m.state=state;m.ids={[1]='STRAW',[2]='WHEAT'}
local cash=0;local notifications={};MoneyType={SOLD_PRODUCTS=1,MISSIONS=2};ToolType={BALE=7};FSBaseMission={INGAME_NOTIFICATION_INFO=1}
g_currentMission={getFarmId=function()return 1 end,environment={currentYear=2,currentPeriod=5,currentHour=12},storageSystem={unloadingStations={st,other}},isServer=true,addMoney=function(self,a,farm,kind) cash=cash+a end,addIngameNotification=function(self,kind,msg) notifications[#notifications+1]=msg end}
local nativeMoney=g_currentMission.addMoney
local mutate
local function native(self,farm,l,id)
    self.totalReceived[id]=self.totalReceived[id]+l;self.totalPaid[id]=self.totalPaid[id]+l*.065
    if mutate then mutate(l) end
    g_currentMission:addMoney(l*.065,farm,MoneyType.SOLD_PRODUCTS,true,true);return l,'native'
end
st.addFillLevelFromTool=native;other.addFillLevelFromTool=native
local function offer(g,amt) return {station='Ballen Verkaufsstation',good=g,status='offer',amount=amt,price=70.19361970963782,market=65,gap=amt*2,created=16,startMonth=16,deadline=17,kind='harvest',farm=1} end
local c=C.accept(state,offer('STRAW',3000));assert(c)
local missions={};g_missionManager={getMissions=function() return missions end}
local function mission(name,station,fill,farm,running)
    return {type={name=name},sellingStation=station,fillTypeIndex=fill,farmId=farm or 1,getIsRunning=function()return running~=false end,getWasStarted=function()return true end}
end
local function check(clear,reason)
    local a,b=m:contractMissionClear(1,st,1);assert(a==clear,tostring(a)..' '..tostring(b));if reason then assert(b==reason,b) end
end
for _,name in ipairs({'fertilizeMission','plowMission','sowMission','herbicideMission','limeMission','cultivateMission','weedMission','mulcherMission','rollerMission'}) do missions={mission(name)};check(true) end
missions={mission('harvestMission',st,2)};check(true)
missions={mission('harvestMission',other,1)};check(true)
missions={mission('baleMission',st,1,2)};check(true)
missions={mission('baleMission',st,1,1,false)};check(true)
missions={mission('baleMission',st,1)};check(false,'matching-delivery:baleMission')
missions={mission('baleCollectMission',st,1)};check(false,'matching-delivery:baleCollectMission')
missions={mission('universalMission')};check(false,'uncertain-delivery:universalMission')
missions={mission('fertilizeMission',st,1)};check(false,'matching-delivery:fertilizeMission')
g_missionManager={missions={mission('plowMission')}};check(true)
g_missionManager={getMissions=function()error('not available')end,missions={mission('plowMission')}};check(true)
g_missionManager={};check(false,'mission-list-unavailable');g_missionManager=nil;check(false,'mission-api-unavailable')
print('PASS: farm, running state, 9 fieldwork types, fill type, station, Additional Contracts, unknown delivery, manager API fallback')
g_missionManager={getMissions=function()return missions end};m:syncContractProbe()
local function bale(l,id) local a,b=st:addFillLevelFromTool(1,l,id or 1,nil,ToolType.BALE);near(a,l);assert(b=='native');assert(g_currentMission.addMoney==nativeMoney) end
missions={mission('baleMission',st,1)};bale(1000);near(c.delivered,0);near(cash,65);assert(#notifications==1);bale(1000);near(c.delivered,0);near(cash,130);assert(#notifications==1)
-- Even if a third-party mission has an alternate fill mapping, do not divert
-- when its deposit counter changes during a supposedly unrelated native sale.
local alias=mission('baleCollectMission',st,2);alias.depositedLiters=0;missions={alias};mutate=function(l)alias.depositedLiters=alias.depositedLiters+l end
bale(1000);near(c.delivered,0);near(cash,195);near(alias.depositedLiters,1000);assert(c.technicalHold~=1);mutate=nil
-- Reproduce the Illschwang straw contract while unrelated jobs remain active.
missions={mission('fertilizeMission'),mission('harvestMission',st,2),mission('baleCollectMission',other,1)}
bale(1000);near(c.delivered,1000);near(cash,195)
bale(4000);near(c.delivered,3000);near(cash,325);near(c.withheld,195);assert(c.status=='completed');assert(m.contractLastFailure==nil)
local expected=math.floor(3000*c.price/1000*100+.5)/100;assert(m:contractCommand('settle',c.id):find('Abgerechnet'));near(cash,325+expected);m:contractCommand('settle',c.id);near(cash,325+expected)
assert(c.status=='settled');m:clearContractProbe();assert(st.addFillLevelFromTool==native)
print('PASS: native priority, alias counter guard, concurrent straw bale delivery, surplus, exact settlement, no double payment, notification deduplication')

-- Expanded fill-type indices must not alias each other at a shared station.
m.ids={[256]='STRAW',[1023]='WHEAT'}
for _,id in ipairs({256,1023}) do st.acceptedFillTypes[id]=true;st.totalReceived[id]=0;st.totalPaid[id]=0 end
local highStraw=assert(C.accept(state,offer('STRAW',2000)))
local highWheat=assert(C.accept(state,offer('WHEAT',3000)))
missions={mission('harvestMission',st,1023)}
m:syncContractProbe()
local startCash=cash
bale(1000,256);near(highStraw.delivered,1000);near(highWheat.delivered,0);near(cash,startCash)
bale(1000,1023);near(highStraw.delivered,1000);near(highWheat.delivered,0);near(cash,startCash+65)
missions={}
bale(4000,1023);near(highWheat.delivered,3000);near(highStraw.delivered,1000);near(cash,startCash+130)
bale(1000,256);near(highStraw.delivered,2000);near(cash,startCash+130)
assert(highWheat.status=='completed' and highStraw.status=='completed')
local function settle(c) assert(m:contractCommand('settle',c.id):find('Abgerechnet')) end
settle(highWheat);settle(highStraw)
local function fixed(c) return math.floor(c.amount*c.price/1000*100+.5)/100 end
near(cash,startCash+130+fixed(highWheat)+fixed(highStraw))
m:clearContractProbe();assert(st.addFillLevelFromTool==native)
print('PASS: fill type indices 256 and 1023 at one station, native mission priority, no cross-assignment, surplus and exact fixed-price settlement')
