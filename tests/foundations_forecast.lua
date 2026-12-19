-- Foundation commissioning, shared procurement, save persistence and exact
-- forecast continuation/async parity. No native engine needed.
g_languageShort='en'
for _,v in ipairs({'MarketLocale','MarketEngine','WorldMarket','LiveMarket','MarketChart','MarketContracts','FarmEconomy','MarketUIData'})do dofile('scripts/'..v..'.lua')end
local E,W,L,C,F=LEMarketEngine,LEWorldMarket,LELiveMarket,LEMarketContracts,LEFarmEconomy
local function near(a,b,tol)assert(E.valid(a) and E.valid(b) and math.abs(a-b)<(tol or math.max(.00001,math.abs(b)*1e-8)),tostring(a)..' vs '..tostring(b))end
local s=L.fixture(61,1);F.enable(s)
local function viable(out)
    local raw=s.goods.WHEAT;raw.factor=.65;raw.ledgerActive=0;raw.stock=1.6;raw.demand=.6;raw.supply=1.5
    local g=s.goods[out];g.factor=1.65;g.ledgerActive=0;g.stock=.4;g.demand=1.5;g.supply=.6
    return {routes={{out=out,capacity=10000,made=7500,planned=7500,inputs={WHEAT=2}}},rows={[out]={sold=7500,desired=12000,unmet=1500,stock=100,plan={safety=2000}},WHEAT={stock=60000,unmet=0,desired=30000,plan={safety=5000}}}}
end
for month=1,12 do s.month=month;F.closeMonth(s,viable('FLOUR'));if month<12 then assert(not s.business.FLOUR.foundedAt)end end
local b=s.business.FLOUR;assert(b.foundedAt==19);near(F.foundedCapacity(s,'FLOUR'),0);assert(s.foundationCooldown==18)
local name=C.foundedName(s,'FLOUR');assert(name~=C.companyName(s,'FLOUR'));assert(LEMarketLocale.buyer(name,LEMarketUIData.title):find('New business',1,true))
-- Opening adds only 20% of nominal physical capacity, on its own date.
s.month=18;near(F.foundedCapacity(s,'FLOUR'),0);s.month=19;near(F.foundedCapacity(s,'FLOUR'),.20);near(F.capacity(s,{out='FLOUR'}),F.baseCapacity(s,'FLOUR')+.20)
L.configure(s);local l=L.begin(s);L.progress(s,12);L.verify(s)
local reference=L.fixture(61,19);F.enable(reference);reference.business=L.clone(s.business);reference.business.FLOUR.foundedAt=nil;local old=L.begin(reference)
assert(l.capacity.FLOUR>old.capacity.FLOUR);near(l.capacity.FLOUR/old.capacity.FLOUR,F.capacity(s,{out='FLOUR'})/F.baseCapacity(s,'FLOUR'))
-- Keep identity and date stable; do not schedule again later.
local original=s.business.FLOUR.foundedAt;for m=20,50 do s.month=m;F.closeMonth(s,viable('FLOUR'))end;assert(s.business.FLOUR.foundedAt==original)
-- Old save format compatible; new records roundtrip without altering base factor.
local xml={};for _,k in ipairs({'Int','Float','String','Bool'})do _G['setXML'..k]=function(x,k,v)x[k]=v end;_G['getXML'..k]=function(x,k)return x[k]end end;function hasXMLProperty(x,k)return x[k]~=nil end
F.write(xml,s);local loaded=L.fixture(61,50);F.read(xml,loaded);near(F.foundedCapacity(loaded,'FLOUR'),.2);assert(C.foundedName(loaded,'FLOUR')==name and loaded.business.FLOUR.foundedAt==original)
-- Launch/ongoing procurement uses the same regional slots and real input routes.
local z=L.fixture(41,8);F.enable(z);z.business.FLOUR={factor=1,foundedAt=8,capital=.2};L.begin(z)
local st={getName=function()return 'Test' end,acceptedFillTypes={[1]=true},addFillLevelFromTool=function()end,getEffectiveFillTypePrice=function()return 1 end}
local orders=C.board.offers(z,{st},{[1]='WHEAT'},1,nil,nil,{ownedArea=10,yields={WHEAT=9000}},{WHEAT=50000});local found
for _,o in ipairs(orders)do if o.calendarSource=='foundation' then assert(o.receiver=='industry' and o.receiverOut=='FLOUR' and o.buyer==C.foundedName(z,'FLOUR'));found=o end end
assert(found,'commissioned plant offer missing');local count=#orders;near(#C.board.offers(z,{st},{[1]='WHEAT'},1,nil,nil,{ownedArea=10},{WHEAT=50000}),count)
local accepted=C.accept(z,found);assert(accepted and not C.accept(z,found));assert(accepted.buyer==C.foundedName(z,'FLOUR'))
print('PASS 12-month qualification, commissioning delay, shared capacity, identity, persistence, real-input purchasing and offer replay guard')
-- Forecasts remain identical whether computed in one batch or extended.
local function scenario()local a=L.fixture(683,4);F.enable(a);a.forecastEnabled=true;a.business.FLOUR={factor=1,foundedAt=7,capital=.1};L.begin(a);L.progress(a,3);L.verify(a);return a end
local a,b=scenario(),scenario();local reference=W.forecast(a,'WHEAT',745,24);local six=W.forecast(b,'WHEAT',745,6);local twelve=W.forecast(b,'WHEAT',745,12);local ext=W.forecast(b,'WHEAT',745,24)
for i,r in ipairs(reference)do for _,k in ipairs({'price','low','high','pressure','base','chain','residual','coverage'})do if r[k] then near(r[k],ext[i][k],1e-7)end end;if i<=6 then near(six[i].price,r.price,1e-7)end;if i<=12 then near(twelve[i].price,r.price,1e-7)end end
local c=scenario();assert(W.forecast(c,'WHEAT',745,6,true)==nil and W.forecastPending(c));local work=0;while W.forecastPending(c)do local _,err=W.pumpForecast(c,24);assert(not err,err);work=work+1;assert(work<100)end
local got=W.forecast(c,'WHEAT',745,6,true);assert(got);near(got[6].price,reference[6].price,1e-7)
local oldFactor=c.business.FLOUR.factor;F.profile(c,1,'WHEAT').target=1234;c.contractRelations={['1:Test']={score=40}};c.goods.WHEAT.watch=1
assert(W.forecast(c,'WHEAT',745,6,true),'planning and relationships invalidated model cache');near(c.business.FLOUR.factor,oldFactor)
assert(W.forecast(c,'WHEAT',745,12,true)==nil);c.goods.WHEAT.factor=c.goods.WHEAT.factor+.01
while W.forecastPending(c)do local _,err=W.pumpForecast(c,24);assert(not err,err)end
assert(W.forecast(c,'WHEAT',745,12,true)==nil,'stale job committed');W.cancelForecast(c);assert(not W.forecastPending(c))
print('PASS exact 6/12/24 continuation, async result parity, irrelevant UI cache changes, stale job rejection, forecast isolation')
