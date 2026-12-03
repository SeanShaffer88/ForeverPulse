-- Dedicated API-fault, continuous-analysis and canonical-export regression suite.
local root=assert(arg[1])
local checks=0
local function Equal(actual,expected,label)
    assert(actual==expected,label..': expected '..tostring(expected)..', got '..tostring(actual))
    checks=checks+1;print('PASS '..label)
end
local function Near(actual,expected,label)
    assert(type(actual)=='number' and math.abs(actual-expected)<1e-6,label)
    checks=checks+1;print('PASS '..label)
end
local function Fresh(options)
    options=options or {}
    local now,mana,capacity,grouped,combat=0,1000,1000,false,false
    local timers,handler,registered={},nil,{}
    local hidden,hiddenTables=setmetatable({},{__mode='k'}),setmetatable({},{__mode='k'})
    local faults={}
    local env=setmetatable({}, {__index=_G})
    env._G=env
    env.unpack=table.unpack or unpack -- Lua5.1 client global, supplied by the Lua5.3 mock host.
    env.issecretvalue=function(value) if faults.predicate then error('private predicate error') end;return hidden[value]==true end
    env.issecrettable=function(value) return hiddenTables[value]==true end
    env.GetTime=function() if faults.clock then error('private clock value') end;return now end
    env.UnitPower=function() if faults.power then error('private power value') end;return mana end
    env.UnitPowerMax=function() if faults.capacity then error('private capacity value') end;return capacity end
    env.IsInGroup=function() if faults.group then error('private group value') end;return grouped end
    env.UnitAffectingCombat=function() return combat end
    env.GetRealZoneText=function() return 'Synthetic zone' end
    env.GetBuildInfo=function() return 'fixture-client','71139','fixture-date',16001 end
    env.C_Spell={GetSpellPowerCost=function() if faults.cost then error('private cost value') end;return {{type=0,cost=100}} end,
        GetSpellName=function() if faults.name then error('private name value') end;return 'Synthetic spell' end}
    env.C_Timer={After=function(delay,callback) if faults.timer then error('private timer value') end;timers[#timers+1]={at=now+delay,callback=callback} end}
    env.SlashCmdList={};env.StaticPopupDialogs={};env.ACCEPT='Yes';env.CANCEL='No'
    env.CreateFrame=function()
        return {RegisterEvent=function(_,name) registered[name]=true end,SetScript=function(_,name,callback) if name=='OnEvent' then handler=callback end end}
    end
    env.ForeverPulseDB=options.saved
    local NS={InitUI=function() if options.uiInitError then error('private UI init') end end,
        RefreshUI=function() if faults.render then error('private UI render') end end,ShowUI=function() end}
    for _,file in ipairs({'Safety.lua','Data.lua','Analytics.lua','Core.lua'}) do assert(loadfile(root..'/'..file,'t',env))('ForeverPulse',NS) end
    local x={NS=NS,env=env,faults=faults}
    function x:event(event,...) if registered[event] then handler(nil,event,...) end end
    function x:at(t) now=t end
    function x:advance(t)
        local limit=0
        while true do
            table.sort(timers,function(a,b)return a.at<b.at end)
            if not timers[1] or timers[1].at>t then break end
            local timer=table.remove(timers,1);now=timer.at;timer.callback();limit=limit+1;assert(limit<10000,'timer runaway')
        end
        now=t
    end
    function x:power(value) mana=value;self:event('UNIT_POWER_UPDATE','player','MANA') end
    function x:capacity(value) capacity=value;self:event('UNIT_MAXPOWER','player','MANA') end
    function x:start() combat=true;self:event('PLAYER_REGEN_DISABLED') end
    function x:finish() combat=false;self:event('PLAYER_REGEN_ENABLED');return NS.GetSessionSnapshot(1) end
    function x:cast(id) self:event('UNIT_SPELLCAST_SUCCEEDED','player','cast',id or 1) end
    function x:group(value) grouped=value;self:event('GROUP_ROSTER_UPDATE') end
    function x:session() local session,live=NS.GetActiveOrLatestSession();return live and session or nil end
    function x:pending() return #timers end
    function x:secret(tableOnly)
        local value=setmetatable({}, {__index=function()error('secret indexed')end,__tostring=function()error('secret formatted')end,
            __add=function()error('secret arithmetic')end,__lt=function()error('secret compared')end,__eq=function()error('secret compared')end})
        if tableOnly then hiddenTables[value]=true else hidden[value]=true end
        return value
    end
    x:event('PLAYER_LOGIN')
    return x
end

local x=Fresh({uiInitError=true})
x:start();x:at(1);x:cast();x:power(900);x:at(2);local s=x:finish()
Equal(s.manaSpent,100,'UI initialization error cannot block tracking/history')
x=Fresh();x:start();x.faults.render=true;x:at(1);x:cast();x:power(900);x:at(2);s=x:finish()
Equal(s.manaSpent,100,'UI rendering error cannot block history commit')
local diagnostics=x.NS.GetDiagnosticsSnapshot();Equal(#diagnostics.entries>0,true,'UI fault records fixed-code diagnostics')
for _,row in ipairs(diagnostics.entries) do Equal(row.reason:find('private',1,true),nil,'diagnostic omits raw exception') end

x=Fresh();x:start();x:at(1);x:power(960);x.faults.power=true;x:at(1.1);x:power(500)
x.faults.power=false;x:at(2);x:power(400);x:at(3);s=x:finish()
Equal(s.manaSpent,40,'API gap flushes validated loss and never bridges missing mana delta')
Equal(s.quality.partial,true,'power failure marks summary partial')
x=Fresh();x:start();x:at(1);x:power(x:secret());x:at(2);x:power(500);s=x:finish()
Equal(s.manaSpent,0,'secret power value not compared or counted across gap')
x=Fresh();x:start();x:at(1);x:power(0/0);x:at(2);x:power(500);s=x:finish()
Equal(s.manaSpent,0,'NaN power forces rebaseline')
x=Fresh();x:start();x:at(1);x:capacity('bad');x:at(2);x:capacity(2000);x:power(700);s=x:finish()
Equal(s.quality.partial,true,'invalid capacity isolates resource continuity')
x=Fresh();x:start();x.faults.cost=true;x:at(1);x:cast();x:power(900);x:at(2);s=x:finish()
Equal(s.spells['1'].costKnown,false,'missing cost is unknown rather than free')
Equal(s.manaSpent,100,'readable raw loss survives cost API error')
local json=x.NS.ExportSessionJSON(s)
Equal(json:find('"cost":null',1,true)~=nil,true,'unknown cast cost serializes null')
Equal(json:find('private',1,true),nil,'export excludes exception text')
x=Fresh();x:start();x.env.C_Spell=setmetatable({}, {__index=function()error('namespace fault')end});x:at(1);x:cast();x:power(900);x:at(2);s=x:finish()
Equal(s.castCount,1,'throwing cost/name namespace cannot discard successful cast')
Equal(s.manaSpent,100,'throwing spell namespace leaves power accounting alive')
x=Fresh();x:start();x.env.C_Spell.GetSpellPowerCost=function()return x:secret(true)end;x:at(1);x:cast();s=x:finish()
Equal(s.spells['1'].costKnown,false,'secret spell-cost table is never indexed')
x=Fresh();x:start();x.env.C_Spell.GetSpellPowerCost=function()return {{type=0,cost=x:secret()}}end;x:at(1);x:cast();s=x:finish()
Equal(s.spells['1'].costKnown,false,'secret nested cost is never added')
x=Fresh();x:start();x.faults.predicate=true;x:at(1);x:power(900);x.faults.predicate=false;x:at(2);x:power(800);s=x:finish()
Equal(s.quality.partial,true,'predicate failure cannot assume unrestricted data')

x=Fresh();x:start();x:at(1);x:power(960);x.NS.ResetCurrentSession();x:start();x:advance(1.4)
Equal(x:session().manaSpent,0,'shared stale drain never mutates replacement session with old loss')
x=Fresh();x:start();x.faults.timer=true;x:at(1);x:power(900);x.faults.timer=false;x:at(2);s=x:finish()
Equal(s.manaSpent,100,'throwing timer still flushes bounded loss at completion')
x=Fresh();x:start();local maxPending=x:pending()
for i=1,1800 do
    x:at(i/100000);x:power(1000-i/10000);x:cast(i)
    if i%600==0 and i<1800 then x.NS.ResetCurrentSession();x:start() end
    maxPending=math.max(maxPending,x:pending())
end
Equal(maxPending<=3,true,'event flood retains at most drain expiry and FSR callbacks across resets')
s=x:session();Equal(#s.events<=512,true,'event detail is bounded512')
Equal(s.quality.partial,true,'flood overflow declares partial coverage')
for _,op in ipairs({'clock','group','combat','power','capacity','cost','spell-name','target','zone','identity','timer','event','initialize','ui-init','ui-render','ui-show','ui-export','settings','export','snapshot','history','analytics','spell-event','power-event','context','log'}) do
 for _,reason in ipairs({'missing-api','restricted','invalid-data','api-error','clock','overflow','context-reset'}) do x.NS.RuntimeGuard.Record(op,reason) end
end
diagnostics=x.NS.GetDiagnosticsSnapshot();Equal(#diagnostics.entries,32,'diagnostic distinct-code cap32');Equal(diagnostics.omitted>0,true,'diagnostic overflow counts omitted entries')
x:advance(10);Equal(x:pending(),0,'one-shot work stops when stale with no idle loop')

x=Fresh();x:at(100);x:power(900);x:start();x:at(10);x:power(800);x:at(11);x:power(700);x:at(12);x:power(690)
local afterClock=x.NS.GetAnalysisSnapshot()
Equal(afterClock.state,'ready','backward clock recovers on a fresh increasing baseline')
Equal(afterClock.mana,690,'clock recovery exposes only new readable mana')
Equal(x:finish().manaSpent,10,'clock discontinuity never bridges old resource delta')
x=Fresh();x:at(5);x:power(900)
Near(x.NS.GetAnalysisSnapshot().pacing.fsrFreeSeconds,5,'spend at interval end preserves preceding FSR-free coverage')
local boundary=x.NS.Analytics.New();boundary:Observe(0,1000,1000);boundary:Spend(0,true);boundary:Spend(3,false);boundary:Spend(4.5,true)
Equal(boundary.nearResetGaps,0,'intervening raw spend resets paid-cast near-reset gap')
for _,powerFirst in ipairs({true,false}) do
    x=Fresh();x:start();x:cast();x:power(900)
    x:at(4.5)
    if powerFirst then x:power(800);x:at(4.6);x:cast()
    else x:cast();x:at(4.6);x:power(800) end
    Equal(x.NS.GetAnalysisSnapshot().pacing.nearResetGaps,1,'near-reset spend counted once in event order '..tostring(powerFirst))
end
local valid={duration=2,manaGained=10,manaSpent=20,fsrSeconds=1,castCount=1,spells={a={id=1,label='Preserved',casts=1,baseCost=20,actualSpent=20}},events={}}
x=Fresh({saved={sessions={valid,false,valid},width=600,unrelated='keep'}})
Equal(x.NS.GetSessionCount(),2,'malformed saved history preserves other valid sessions')
Equal(x.env.ForeverPulseDB.unrelated,'keep','initialization preserves unrelated saved settings')
for i=1,20 do x:at(i);x:start();x:at(i+0.1);x:cast();x:finish() end
Equal(#x.env.ForeverPulseDB.sessions[17].events,0,'only newest16sessions retain event detail')
Equal(x.env.ForeverPulseDB.sessions[17].quality.partial,true,'aggregate-only old sessions declare missing detail')
local snapshot=x.NS.GetSessionSnapshot(1);snapshot.manaSpent=999999
Equal(x.NS.GetSessionSnapshot(1).manaSpent~=999999,true,'history getter never exposes mutable internals')
local before=x.NS.GetAlertSettings();local bad=x.NS.GetAlertSettings();bad.reservePercent=90;bad.readinessPercent=80
local accepted,reason=x.NS.SetAlertSettings(bad);Equal(accepted,false,'conflicting alert settings rejected atomically');Equal(reason,'invalid-order','alert conflict reason fixed')
Equal(x.NS.GetAlertSettings().reservePercent,before.reservePercent,'rejected settings retain previous copy')

local model=x.NS.Analytics.New();local settings=x.NS.GetAlertSettings()
Equal(model:Snapshot(0,settings).pacing.fsrFreeSeconds,nil,'unobserved FSR-free coverage stays unknown')
model:Observe(0,1000,1000)
Equal(model:Snapshot(0,settings).pacing.fsrFreeSeconds,nil,'one baseline sample has no invented FSR-free seconds')
model:Spend(0,false);model:Observe(1,1000,1000)
Equal(model:Snapshot(1,settings).pacing.fsrFreeSeconds,0,'covered active FSR can truthfully report zero free seconds')
model:Reset(2,'restricted')
Equal(model:Snapshot(2,settings).pacing.fsrFreeSeconds,nil,'restricted reset hides missing FSR-free coverage')
model:Observe(3,1000,1000);model:Observe(4,1000,1000)
Equal(model:Snapshot(4,settings).pacing.fsrFreeSeconds,nil,'partial coverage never escapes as a fabricated zero')
model=x.NS.Analytics.New()

model:Observe(0,1000,1000)
for t=1,4 do model:Observe(t,1000-t*10,1000) end
local view=model:Snapshot(4,settings)
Equal(view.pace.state,'learning','short fights do not fabricate pace forecast')
model:Spend(1,true);model:Spend(5.5,true);view=model:Snapshot(5.5,settings)
Equal(view.pacing.paidCastCount,2,'short-fight paid cadence available while learning')
Equal(view.pacing.nearResetGaps,1,'near-reset gaps counted without optimality claim')
for t=5,20 do model:Observe(t,1000-t*10,1000) end
view=model:Snapshot(20,settings);Equal(view.pace.state,'ready','continuous15secondstable drain produces recent solo pace')
Near(view.pace.secondsLow,60,'runway drains toward20percentreserve')
Equal(view.pace.windowSeconds>=15 and view.pace.windowSeconds<=40,true,'pace window explicitly15to40seconds')
view=model:Snapshot(27,settings);Equal(view.pace.state,'paused','stale observation suppresses forecast')
Equal(#view.alerts,0,'stale analysis suppresses visual alerts')
model:Observe(28,790,1000);Equal(model:Snapshot(28,settings).pace.state,'learning','postgap sample restarts baseline')
model=x.NS.Analytics.New();model:Observe(0,200,1000)
for t=2,8,2 do model:Observe(t,200+t*10,1000) end
view=model:Snapshot(8,settings);Equal(view.recovery.state,'ready','threeeligibleintervals spanning6seconds learn recovery')
Near(view.recovery.secondsLow,52,'recovery estimates80percenttarget not20percentreserve')
model:Spend(8,false);Equal(model:Snapshot(8,settings).recovery.state,'learning','new spend invalidates recovery samples')
local ticked=x.NS.Analytics.New();ticked:Observe(0,400,1000);ticked:Observe(2,420,1000);ticked:Observe(4,440,1000);ticked:Observe(6,460,1000)
Near(ticked:Snapshot(6,settings).recovery.secondsLow,34,'recovery baseline includes6seconds for60mana')
ticked:Observe(6,460,1000)
Near(ticked:Snapshot(6,settings).recovery.secondsLow,34,'same-time duplicate does not reset recovery')
ticked:Observe(8,460,1000)
Near(ticked:Snapshot(8,settings).recovery.secondsLow,340/7.5,'zero gain elapsed reduces observed recovery rate')
ticked:Observe(10,480,1000)
Equal(ticked:Snapshot(10,settings).recovery.state,'learning','next positive gain includes preceding zero elapsed')
local stopped=x.NS.Analytics.New();stopped:Observe(0,400,1000);stopped:Observe(2,420,1000);stopped:Observe(4,440,1000);stopped:Observe(6,460,1000)
for t=7,13 do stopped:Observe(t,460,1000) end
Equal(stopped:Snapshot(13,settings).recovery.state,'learning','fresh zero samples cannot keep old positive recovery forecast alive')
Equal(stopped:Snapshot(13,settings).recovery.reason,'no-recent-recovery','recovery without recent gain has fixed learning reason')
model=x.NS.Analytics.New();model:Observe(0,100,1000);model:Observe(2,900,1000);model:Observe(4,920,1000);model:Observe(6,940,1000)
Equal(model:Snapshot(6,settings).recovery.state,'learning','conspicuous recovery spike is not extrapolated')
model=x.NS.Analytics.New();model:Observe(0,300,1000);model:Observe(1,300,1000);model:Snapshot(1,settings)
model:Observe(2,190,1000);view=model:Snapshot(2,settings);Equal(#view.alerts,1,'reserve alert fires on observed threshold edge')
model:Observe(3,240,1000);model:Snapshot(3,settings);model:Observe(4,190,1000);view=model:Snapshot(4,settings)
Equal(#view.alerts,0,'reserve edge cooldown prevents immediate repeat')
for t=5,17 do model:Observe(t,240,1000);model:Snapshot(t,settings) end
model:Observe(18,190,1000);view=model:Snapshot(18,settings);Equal(#view.alerts,1,'hysteresis and cooldown permit later fresh edge')

x=Fresh();x:start();x:at(1);x:cast();x:power(900);x:at(2);s=x:finish()
json=assert(x.NS.ExportSessionJSON(s));Equal(json:find('"schemaVersion":1',1,true)~=nil,true,'canonical JSON declares schema1')
Equal(json:find('"kind":"cast"',1,true)~=nil,true,'canonical JSON includes sanitized cast detail')
Equal(json:find('"kind":"mana"',1,true)~=nil,true,'canonical JSON includes observed mana detail')
Equal(json:find('"client":',1,true)~=nil,true,'canonical JSON contains guarded client identity')
local empty=assert(x.NS.ExportSessionJSON(nil));Equal(empty:find('"sessions":[]',1,true)~=nil,true,'nil selected session exports empty sessions')
local secret=x:secret();local text,why=x.NS.ExportSessionJSON(secret);Equal(text,nil,'restricted session rejected before serialization');Equal(why,'restricted','restricted export fixed reason')
local invalid={duration=0/0};text,why=x.NS.ExportSessionJSON(invalid);Equal(text,nil,'nonfinite session rejected')
s.spells['1'].label='Quote " \\ café';s.events[1].label='Quote " \\ café'
json=assert(x.NS.ExportSessionJSON(s));Equal(json:find('caf',1,true)~=nil,true,'valid UTF8 label preserved')
Equal(json:find('\\"',1,true)~=nil,true,'JSON quotes escaped')
s.events[1].label=string.char(255);json=assert(x.NS.ExportSessionJSON(s));Equal(json:find(string.char(255),1,true),nil,'invalid UTF8 never emitted')
local hostile={duration=1,manaGained=0,manaSpent=0,fsrSeconds=0,spells={a={label='=HYPERLINK("https://invalid")',casts=1,baseCost=0,actualSpent=0}},events={},zone=' +SUM(1,2)',target='@cmd'}
local csv=x.NS.FormatCSV(hostile)
Equal(csv:find("'=HYPERLINK",1,true)~=nil,true,'CSV neutralizes spell formula prefix')
Equal(csv:find("' +SUM",1,true)~=nil,true,'CSV neutralizes whitespace-prefixed zone formula')
Equal(csv:find("'@cmd",1,true)~=nil,true,'CSV neutralizes target formula prefix')
-- Public marker lets the offline suite import an actual addon-produced record.
print('EXPORT_FIXTURE:'..assert(x.NS.ExportSessionJSON(s)))
print(string.format('PASS %d dedicated core/analysis assertions; synthetic mocks only.',checks))
