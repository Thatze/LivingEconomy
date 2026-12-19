-- Native train sell confirmation path, modelled from the documented API.
g_languageShort='en'
for _,v in ipairs({'MarketLocale','MarketEngine','WorldMarket','LiveMarket','MarketChart','MarketContracts','FarmEconomy','MarketUIData','AgrarMarketUI'})do dofile('scripts/'..v..'.lua')end
local E,W,L,C,F=LEMarketEngine,LEWorldMarket,LELiveMarket,LEMarketContracts,LEFarmEconomy
local M;function addModEventListener(v)M=v end;dofile('scripts/MarketIntegration.lua')
local function near(a,b)assert(math.abs(a-b)<.00001,tostring(a)..' vs '..tostring(b))end
ToolType={UNDEFINED=0,BALE=4};MoneyType={SOLD_PRODUCTS=1,MISSIONS=2};g_missionManager={missions={}}
local nativeMoney=0;local mission={isServer=true,environment={currentYear=1,currentPeriod=5},getFarmId=function()return 1 end,addMoney=function(_,v)nativeMoney=nativeMoney+v end};g_currentMission=mission
local function station(name)
    local st={isSellingPoint=true,acceptedFillTypes={[1]=true,[2]=true},totalReceived={[1]=0,[2]=0},totalPaid={[1]=0,[2]=0},getName=function()return name end}
    st.addFillLevelFromTool=function(self,farm,l,id,_,tool)
        self.totalReceived[id]=self.totalReceived[id]+l;local p=l*(id==1 and .8 or .5);self.totalPaid[id]=self.totalPaid[id]+p;mission:addMoney(p,farm,MoneyType.SOLD_PRODUCTS);return l
    end
    return st
end
local st,other=station('Erlengrat'),station('Other');mission.storageSystem={unloadingStations={st,other}}
local function wagon(units)return {getFillUnits=function()return units end,remove=function(_,i,l)units[i].fillLevel=units[i].fillLevel-l end}end
local a,b,c={fillLevel=600,fillType=1},{fillLevel=900,fillType=2},{fillLevel=700,fillType=1}
local train={isServer=true,spec_trainSystem={isRented=true,rentFarmId=1,sellingStation=st,railroadVehicles={wagon({a,b}),wagon({c})}}}
local function nativeSell(self)
    local sp=self.spec_trainSystem
    for _,v in ipairs(sp.railroadVehicles)do for i,u in ipairs(v:getFillUnits())do local l=sp.sellingStation:addFillLevelFromTool(sp.rentFarmId,u.fillLevel,u.fillType,nil,ToolType.UNDEFINED);v:remove(i,l)end end
    return 'native-return',42
end
train.sellGoods=nativeSell;mission.placeableSystem={placeables={train}}
M.state=L.fixture(71,4);F.enable(M.state);L.begin(M.state);M.ids={[1]='WHEAT',[2]='BARLEY'};M.salesCounters={};M.contractDirectExcluded={};M.contractHooks={};M.contractPalletHooks={};M.contractMissionNotice={};M:syncContractProbe();M:watchSales()
local function contract(id,good,amount,receiver,start,farm,stationName)
    local r={id=id,good=good,amount=amount,price=1000,financial=1,delivered=0,status='active',startMonth=start or 4,deadline=6,farm=farm or 1,station=stationName or 'Erlengrat',receiver=receiver,kind='procurement'};local list=C.init(M.state);list[#list+1]=r;return r
end
local x=contract(1,'WHEAT',1000,'trade');local y=contract(2,'BARLEY',600,'consumer');local future=contract(3,'WHEAT',800,'trade',5);local elsewhere=contract(4,'WHEAT',800,'trade',4,1,'Other');local someone=contract(5,'WHEAT',800,'trade',4,2)
local r,n=train:sellGoods();assert(r=='native-return' and n==42 and not M.contractTrainSource)
near(x.delivered,1000);near(y.delivered,600);near(future.delivered,0);near(elsewhere.delivered,0);near(someone.delivered,0);near(a.fillLevel+b.fillLevel+c.fillLevel,0);near(nativeMoney,390)
M:watchSales();near(M.state.goods.WHEAT.sold,1300);near(M.state.goods.BARLEY.sold,900);near(M.state.live.rows.BARLEY.directConsumerPending,600);near(M.state.live.rows.BARLEY.pending,300)
assert(C.settle(M.state,x,function(net)nativeMoney=nativeMoney+net;return true end));assert(C.settle(M.state,y,function(net)nativeMoney=nativeMoney+net;return true end));near(nativeMoney,1990)
assert(not C.settle(M.state,x,function()error('duplicate settlement')end))
print('PASS train multi-wagon/multi-good, matching station/farm/window, deferred payout, surplus and physical direct/market separation')
local z=contract(6,'WHEAT',1000,'trade');a.fillLevel=1000;g_missionManager.missions={{farmId=1,sellingStation=st,fillTypeIndex=1,type={name='harvestMission'}}};train:sellGoods();near(z.delivered,0);near(nativeMoney,2790)
g_missionManager.missions={};a.fillLevel=1000;M.state.contractAuto=false;train:sellGoods();near(z.delivered,0);near(nativeMoney,3590);M.state.contractAuto=true
-- Undefined tool type is not itself proof of a train delivery.
st:addFillLevelFromTool(1,100,1,nil,ToolType.UNDEFINED);near(z.delivered,0);near(nativeMoney,3670)
-- Unrented or differently rented trains retain native behaviour.
a.fillLevel=100;train.spec_trainSystem.isRented=false;train:sellGoods();near(z.delivered,0);near(nativeMoney,3750);train.spec_trainSystem.isRented=true
-- Native errors restore the context. Hooks are fully removable.
M:clearContractProbe();assert(train.sellGoods==nativeSell)
local failing=function()error('native failure')end;train.sellGoods=failing;M:syncContractProbe();assert(not pcall(train.sellGoods,train));assert(not M.contractTrainSource);M:clearContractProbe();assert(train.sellGoods==failing)
print('PASS vanilla mission priority, free sale, unrelated undefined path, rental validation, native error and cleanup')
