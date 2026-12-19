-- Isolated simulation + persistence tests; no FS25 runtime required.
g_languageShort='en'
for _,v in ipairs({'MarketLocale','MarketEngine','WorldMarket','LiveMarket','MarketChart','MarketContracts','FarmEconomy','MarketUIData'})do dofile('scripts/'..v..'.lua')end
local E,W,L,C,F=LEMarketEngine,LEWorldMarket,LELiveMarket,LEMarketContracts,LEFarmEconomy
local function near(a,b)assert(math.abs(a-b)<.01,tostring(a)..' vs '..tostring(b))end
-- Booking is idempotent and only actual cumulative deliveries earn installments.
local s=L.fixture(789,10);F.enable(s)
local c={id=1,kind='recurring',startMonth=10,deadline=12,installments=3,amount=3000,price=1000,financial=1,delivered=1000,status='active',farm=1,buyer='Dairy'}
local paid=0;local function book(v)paid=paid+v;return true end
assert(C.payRates(s,c,book));near(paid,1000);assert(not C.payRates(s,c,book))
s.month=11;c.delivered=2000;assert(C.payRates(s,c,book));near(paid,2000)
c.delivered=3000;s.month=12;c.status='completed';assert(not C.payRates(s,c,book));assert(C.settle(s,c,book));near(paid,3000);assert(not C.settle(s,c,book))
-- Framework minimum can settle; a failure only penalizes its contractual minimum.
local f={id=2,kind='framework',minAmount=600,amount=1000,price=1000,delivered=700,financial=1,status='active',farm=1,buyer='Dairy'}
near(C.invoice(f),700);assert(C.settle(s,f,book));near(paid,3700)
local fail={kind='framework',minAmount=600,amount=1000,price=1000,delivered=100,financial=1,status='cancelled'};local net,penalty=C.invoice(fail);near(net,50);near(penalty,50)
local r=C.relation(s,1,'Dairy');assert(r.success==2 and C.loyalty(s,1,'Dairy')==0);r.success=3;r.score=15;near(C.loyalty(s,1,'Dairy'),1.2);r.score=100;near(C.loyalty(s,1,'Dairy'),8)
-- Actual monthly order prices carry loyalty, never mutating a published offer.
local t=L.fixture(102,0);F.enable(t);L.begin(t);local st={getName=function()return 'Test' end,acceptedFillTypes={[1]=true},addFillLevelFromTool=function()end,getEffectiveFillTypePrice=function()return 1 end}
local function orders()return C.board.offers(t,{st},{[1]='WHEAT'},1,nil,nil,{ownedArea=10,yields={WHEAT=9000}},{WHEAT=50000})end
local offers=orders();assert(#offers>0);local o=offers[1];local fixed=o.price;local buyer=o.buyer;local r2=C.relation(t,1,buyer);t.contractRelations['1:'..buyer]=r2;r2.score=100;r2.success=20
near(C.loyalty(t,1,buyer),8);local same=C.board.find(t.contractBoard,o.offerId);near(same.price,fixed)
-- Immutable offers and cumulative settlement cannot be replayed.
local accepted=C.accept(t,o);assert(accepted and not C.accept(t,o));near(accepted.price,fixed)
-- Pure alerts only fire once until reset, and delivery reminder once per month.
local p=F.profile(t,1,'WHEAT');p.target=900;local quote=950;local count=0
local function notify(kind)if kind=='price' then count=count+1 end end
F.alerts(t,1,function()return quote end,notify);F.alerts(t,1,function()return quote end,notify);assert(count==1)
quote=800;F.alerts(t,1,function()return quote end,notify);quote=1000;F.alerts(t,1,function()return quote end,notify);assert(count==2)
local plan=F.plan(t,1,{farms={[1]={WHEAT=6000}},yields={WHEAT=9000}},{WHEAT=7000});assert(#plan>0)
local gross,cost,margin=F.economics('WHEAT',9000,750);near(gross,6750);near(cost,650);near(margin,6100)
-- Simulate actual delayed capacity changes and trade conservation.
local z=L.fixture(789,4);F.enable(z);z.business.MILK={factor=1.15,nextFactor=1.30,effective=z.month+1,capital=.5,streak=0,cooldown=30}
z.cropSignals={WHEAT=1.05};local fp=F.profile(z,1,'WHEAT');fp.hectares=2.5;fp.target=900;fp.newsMonth=2
local before=F.capacity(z,{out='MILK'});near(before,1.15);L.begin(z);L.progress(z,5);L.verify(z)
local xml={}
for _,k in ipairs({'Int','Float','String','Bool'})do _G['setXML'..k]=function(x,k,v)x[k]=v end;_G['getXML'..k]=function(x,k)return x[k]end end
function hasXMLProperty(x,k)return x[k]~=nil end
L.write(xml,z);F.write(xml,z);C.write(xml,z)
local restored=L.clone(z);restored.live=nil;restored.liveRestore=nil;restored.business=nil;restored.farmPlanning=nil;restored.cropSignals=nil;restored.businessStart=nil
L.read(xml,restored);F.read(xml,restored);L.restore(restored);L.verify(restored)
near(restored.live.rows.WHEAT.stock,z.live.rows.WHEAT.stock);near(restored.live.rows.MILK.imports,z.live.rows.MILK.imports)
near(F.profile(restored,1,'WHEAT').hectares,2.5);near(restored.cropSignals.WHEAT,1.05)
local snapshot=z.business.MILK.factor;assert(W.forecast(z,'WHEAT',750,6));near(z.business.MILK.factor,snapshot)
assert(E.advance(z,z.month+1));near(F.capacity(z,{out='MILK'}),1.30)
print('PASS installments, minimum settlement, loyalty, immutable offer, alerts, planning, forecast isolation, delayed expansion and mid-month replay')
-- Field assignment and save persistence, with legacy manual area migration.
do
    local z=L.fixture(321,4);F.enable(z);E.ensure(z,'OAT')
    local survey={farmFields={[1]={{id='14',ha=7.42,good='WHEAT',potential=66800},{id='2',ha=5.44,good='OAT'},{id='9',ha=2.1,assignable=false},{id='22',ha=1},{id='22',ha=2}},[2]={{id='88',ha=6}}},farmAreas={[1]=12.86},farms={[1]={WHEAT=66800}},yields={WHEAT=9000,OAT=5700}}
    local function row(s,n,sv)local a=F.plan(s,1,sv or survey,{WHEAT=10000,OAT=0});for _,v in ipairs(a)do if v.good==n then return v end end;error('missing '..n)end
    F.profile(z,1,'WHEAT').hectares=2.5
    near(row(z,'WHEAT').hectares,2.5)
    assert(#F.fields(survey,1)==2 and F.fields(survey,1)[1].id=='2')
    assert(not F.assignField(z,1,survey,'88','WHEAT'));assert(not F.assignField(z,1,survey,'22','OAT'));assert(not F.assignField(z,1,survey,'9','OAT'))
    assert(not F.assignField(z,1,survey,'2','MILK'))
    assert(F.assignField(z,1,survey,'14','WHEAT'));near(row(z,'WHEAT').hectares,7.42);assert(row(z,'WHEAT').assignedCount==1 and row(z,'WHEAT').manualArea==0)
    assert(F.assignField(z,1,survey,'2','WHEAT'));near(row(z,'WHEAT').hectares,12.86)
    assert(F.assignField(z,1,survey,'14','OAT'));near(row(z,'OAT').hectares,7.42);near(row(z,'WHEAT').hectares,5.44)
    assert(F.assignField(z,1,survey,'14','OAT'));assert(F.assignment(z,1,'14')==nil);near(row(z,'OAT').hectares,0)
    assert(F.assignField(z,1,survey,'14','OAT'));assert(F.assignment(z,2,'14')==nil)
    local reduced={farmFields={[1]={{id='2',ha=5.50}}},yields=survey.yields};near(row(z,'OAT',reduced).hectares,0);near(row(z,'WHEAT',reduced).hectares,5.50)
    assert(F.assignment(z,1,'14')=='OAT') -- do not erase a temporarily missing field.
    local save={};F.write(save,z);local restored=L.fixture(321,4);E.ensure(restored,'OAT');F.read(save,restored)
    near(row(restored,'WHEAT').hectares,5.44);near(row(restored,'OAT').hectares,7.42)
    assert(row(restored,'WHEAT').grown and row(restored,'OAT').grown)
    -- Existing save without fieldPlan records retains legacy manual hectares.
    local prev={};local old=L.fixture(321,4);F.enable(old);F.profile(old,1,'WHEAT').hectares=3.25;F.write(prev,old);F.read(prev,restored);near(row(restored,'WHEAT').hectares,3.25);assert(not F.assignment(restored,1,'2'))
    -- Batch used for margin sorting must match the existing market forecast.
    local requests={WHEAT={price=750,months=4},OAT={price=850,months=10}}
    z.forecastEnabled=true
    local prices=W.harvestPrices(z,requests)
    near(prices.WHEAT,W.forecast(z,'WHEAT',750,12)[4].price);near(prices.OAT,W.forecast(z,'OAT',850,12)[10].price)
    z.forecastEnabled=false;near(W.harvestPrices(z,requests).WHEAT,750)
    print('PASS field IDs, ownership/duplicate validation, legacy migration, reassignment, removal, acreage reconciliation, XML roundtrip, batch harvest-price parity')
end
