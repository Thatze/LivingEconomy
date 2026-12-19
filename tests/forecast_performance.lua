-- Repeatable synthetic benchmark, not an engine/frame-time measurement.
g_languageShort='en'
for _,v in ipairs({'MarketLocale','MarketEngine','WorldMarket','LiveMarket','MarketChart','MarketContracts','FarmEconomy','MarketUIData'})do dofile('scripts/'..v..'.lua')end
local E,W,L,F=LEMarketEngine,LEWorldMarket,LELiveMarket,LEFarmEconomy
local function build()
    local s=L.fixture(81,4);F.enable(s);s.forecastEnabled=true;s.eventsEnabled=true;s.fieldArea=320;s.activeNames={}
    for _,n in ipairs({'WHEAT','BARLEY','OAT','MAIZE','CANOLA','MILK','FLOUR','BREAD','CAKE','GRASS_WINDROW','DRYGRASS_WINDROW','SILAGE','SILAGE_GRASS'})do E.ensure(s,n);s.activeNames[n]=true end
    for i=1,100 do local n='NICHE_'..i;E.ensure(s,n);s.activeNames[n]=true end
    L.begin(s);L.progress(s,3);return s
end
local s=build();local clock=os.clock;local t=clock();local f=W.forecast(s,'WHEAT',745,6);print(('6M initial CPU seconds %.3f, markets %d'):format(clock()-t,#L.keys(s.live.rows)))
t=clock();local f12=W.forecast(s,'WHEAT',745,12);print(('6 -> 12M additional CPU seconds %.3f'):format(clock()-t))
t=clock();assert(not W.forecast(s,'WHEAT',745,24,true));local prep=clock()-t;local max,steps,total=0,0,0
while W.forecastPending(s)do local start=clock();local _,err=W.pumpForecast(s,1);assert(not err,err);local elapsed=clock()-start;max=math.max(max,elapsed);total=total+elapsed;steps=steps+1 end
print(('12 -> 24M async CPU seconds %.3f; prep %.3f; %d steps, mean %.3f ms, max %.3f ms'):format(total,prep,steps,total/steps*1000,max*1000))
t=clock();local result=W.forecast(s,'WHEAT',745,24,true);print(('cached 24M CPU seconds %.4f'):format(clock()-t));assert(result and math.abs(result[6].price-f[6].price)<.00001 and math.abs(result[12].price-f12[12].price)<.00001)
t=clock();local direct=W.forecast(build(),'WHEAT',745,24);print(('cold 24M CPU seconds %.3f'):format(clock()-t));for i=1,24 do assert(math.abs(direct[i].price-result[i].price)<.00001)end
