g_languageShort='en'
for _,v in ipairs({'MarketLocale','MarketEngine','WorldMarket','LiveMarket','MarketChart','MarketContracts','FarmEconomy'})do dofile('scripts/'..v..'.lua')end
local E,W,L,F=LEMarketEngine,LEWorldMarket,LELiveMarket,LEFarmEconomy
local function model(seed)
    local s=L.fixture(seed,0);s.fieldArea=320;s.eventsEnabled=true;F.enable(s);return s
end
local reduced,recovered,peakSum,maxWait=0,0,0,0
for seed=1,20 do
    local control=model(seed*1057);local shock=model(seed*1057)
    local crop=W.crops.WHEAT;local first=12
    for m in pairs(crop.harvest)do first=math.min(first,m)end
    for m=0,first-1 do E.advance(control,m+1);E.advance(shock,m+1)end
    -- Fresh controlled crisis. Clear coincidental pre-existing wheat events in both arms.
    for _,s in ipairs({control,shock})do local g=s.goods.WHEAT;g.eventCode=0;g.event2Code=0 end
    assert(W.startEvent(shock,'WHEAT',shock.goods.WHEAT,first,1,.55,4))
    local ending=shock.goods.WHEAT.eventUntil;local lost,base=0,0;local peak=0;local wait
    for m=first,ending+12 do
        for _,s in ipairs({control,shock})do L.begin(s);L.progress(s,12);L.verify(s)end
        local a,b=control.live.rows.WHEAT,shock.live.rows.WHEAT
        if m<ending then base=base+a.produced;lost=lost+(a.produced-b.produced)end
        local pa=E.effective(control.goods.WHEAT,m,360,true,true)*L.pressure(a)/E.pressure(control.goods.WHEAT)
        local pb=E.effective(shock.goods.WHEAT,m,360,true,true)*L.pressure(b)/E.pressure(shock.goods.WHEAT)
        peak=math.max(peak,math.abs(pb/pa-1))
        if m>=ending and not wait and math.abs(pb/pa-1)<=.10 and b.unmet<=b.desired*.05 then wait=m-ending end
        E.advance(control,m+1);E.advance(shock,m+1)
    end
    if lost>base*.02 then reduced=reduced+1 end
    if wait then recovered=recovered+1;maxWait=math.max(maxWait,wait)end
    peakSum=peakSum+peak
end
print(('Paired crisis scenarios: 20; measurable production reduction: %d; recovery within 12 months (price within 10%% of paired control and unmet demand <=5%%): %d; max observed recovery %d months; mean peak price deviation %.1f%%'):format(reduced,recovered,maxWait,peakSum/20*100))
