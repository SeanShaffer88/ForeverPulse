local _, NS = ...
local G, Number = NS.RuntimeGuard, NS.ValidNumber
local MAXCOUNT, MAXVALUE, MAXQUEUE = 2147483647, 1e12, 128
local defaults={point="CENTER",relativePoint="CENTER",xOfs=0,yOfs=0,width=580,height=460,
    exportWidth=600,exportHeight=420,fontSize=12,autoShowAfterCombat=true}
local model=NS.Analytics.New()
local eventFrame, currentSession, initialized
local pendingCosts, unmatchedLosses = {}, {}
local lastPower,lastCapacity,lastClock,lastManaSpendAt,lastMetricAt,lastRawSpendAt,lastSampleAt
local contextReason,soloKnown,fsrActive=nil,false,false
local generation,expiryScheduled,fsrScheduled,drainScheduled=0,false,false,false
local FinishSession, Observe, Invalidate, Partial
local sessionCounter=0
local function UI(operation, callback, ...)
    if type(callback)=="function" then G.Run(operation,callback,...) end
end
local function Clock()
    local now,reason=G.ReadNumber("clock",GetTime)
    if not now or now<0 or now>MAXVALUE then return nil,reason or "clock" end
    if lastClock and now<lastClock then
        local previous=lastClock
        lastClock=now
        if currentSession and FinishSession then
            Partial("clock",previous,"clock")
            currentSession.capture.mana=currentSession._manaObserved and "partial" or "unavailable"
            currentSession.capture.fsr=currentSession._fsrObserved and "partial" or "unavailable"
            FinishSession(previous)
        end
        return nil,"clock"
    end
    lastClock=now;return now
end
local function ReadBoolean(operation,callback,...)
    local ok,value=G.Run(operation,callback,...)
    if not ok then return nil,value end
    if not G.IsReadable(value,"boolean") then G.Record(operation,"restricted");return nil,"restricted" end
    return value
end
local function Log(kind, now, fields)
    if not currentSession then return end
    local s=currentSession
    s.sequence=math.min(MAXCOUNT,s.sequence+1)
    if #s.events>=512 then s.quality.partial=true;s.quality.omittedEvents=math.min(MAXCOUNT,s.quality.omittedEvents+1);return end
    local event={kind=kind,t=math.max(0,math.min(604800,now-s.startedAt)),sequence=s.sequence}
    for key,value in pairs(fields or {}) do event[key]=value end
    s.events[#s.events+1]=event
end
Partial=function(reason,now,scope,state)
    scope=scope or "detail"
    state=state or "partial"
    if scope=="mana" or scope=="clock" or scope=="context" then model.partial=true end
    if currentSession then
        local session=currentSession
        session.quality.partial=true
        if scope=="casts" or scope=="clock" or scope=="context" then
            session.capture.casts=session.castCount>0 and "partial" or "unavailable"
        end
        if scope=="mana" or scope=="clock" or scope=="context" then
            session.capture.mana=session._manaObserved and "partial" or "unavailable"
            session.capture.fsr=session._fsrObserved and "partial" or "unavailable"
        end
        local key=scope..":"..state..":"..reason
        if session._gapStates[scope]~=key then
            session._gapStates[scope]=key
            session.quality.gaps=math.min(MAXCOUNT,session.quality.gaps+1)
            Log("gap",now or lastClock or session.startedAt,{reason=reason,scope=scope})
        end
    end
end
local function AddTotal(key,amount)
    if not currentSession then return end
    local value=currentSession[key]+amount
    if value>MAXVALUE then currentSession.quality.partial=true;currentSession.capture.mana="partial";G.Record("history","overflow") end
    currentSession[key]=math.min(MAXVALUE,value)
end
local function Advance(now)
    if not currentSession or not lastMetricAt then return end
    if lastManaSpendAt then
        local finish=lastManaSpendAt+5
        local overlap=math.max(0,math.min(now,finish)-math.max(lastMetricAt,lastManaSpendAt))
        if currentSession._fsrObserved then currentSession.fsrSeconds=math.min(604800,currentSession.fsrSeconds+overlap) end
        if fsrActive and now>=finish then fsrActive=false;Log("fsr",finish,{active=false}) end
    end
    lastMetricAt=now
end
local function SafeTimer(delay,callback)
    local ok,scheduled=G.Run("timer",function()
        if not G.IsReadable(C_Timer,"table") then G.Record("timer","missing-api");return false end
        local after=C_Timer.After
        if not G.IsReadable(after,"function") then G.Record("timer","missing-api");return false end
        return G.Run("timer",after,delay,function() G.Run("timer",callback) end)
    end)
    return ok and scheduled==true
end

local function ScheduleFSR(now)
    if fsrScheduled or not lastManaSpendAt then return end
    fsrScheduled=true
    local due=lastManaSpendAt+5
    if not SafeTimer(math.max(0,due-now),function()
        fsrScheduled=false
        local at,reason=Clock()
        if not at then Invalidate(reason or "clock",lastClock,"clock");return end
        Advance(at)
        if lastManaSpendAt and at<lastManaSpendAt+5 then ScheduleFSR(at) end
        UI("ui-render",NS.RefreshUI)
    end) then fsrScheduled=false end
end
local function RegisterSpend(now)
    Advance(now)
    lastManaSpendAt,lastRawSpendAt=now,now
    model:Spend(now,false)
    if currentSession and lastPower~=nil and not fsrActive then fsrActive=true;Log("fsr",now,{active=true}) end
    ScheduleFSR(now)
end
local function ClearQueues()
    pendingCosts,unmatchedLosses={},{}
end
Invalidate=function(reason,now,scope)
    reason=({["missing-api"]=true,restricted=true,["invalid-data"]=true,["api-error"]=true,clock=true,overflow=true,["context-reset"]=true})[reason] and reason or "invalid-data"
    scope=scope or (reason=="clock" and "clock" or "mana")
    if currentSession then
        currentSession.capture.mana=currentSession._manaObserved and "partial" or "unavailable"
        currentSession.capture.fsr=currentSession._fsrObserved and "partial" or "unavailable"
    end
    Partial(reason,now,scope,"unavailable")
    contextReason=reason
    for _,loss in ipairs(unmatchedLosses) do
        if loss.session==currentSession and loss.remaining>0 then AddTotal("manaSpent",loss.remaining) end
    end
    lastPower,lastCapacity,lastManaSpendAt,lastRawSpendAt,lastSampleAt=nil,nil,nil,nil,nil
    generation=generation+1;ClearQueues()
    lastMetricAt=now
    fsrActive=false
    model:Reset(now,reason)
end
local function FlushLoss(loss)
    if loss.remaining>0 and loss.session==currentSession then AddTotal("manaSpent",loss.remaining) end
    loss.remaining=0
end
local function FlushDue(now,all)
    for i=#unmatchedLosses,1,-1 do
        local loss=unmatchedLosses[i]
        if all or now>=loss.at+0.4 then FlushLoss(loss);table.remove(unmatchedLosses,i) end
    end
    for i=#pendingCosts,1,-1 do if all or pendingCosts[i].expires<now or pendingCosts[i].remaining<=0 then table.remove(pendingCosts,i) end end
end
local function ScheduleDrain(now)
    if drainScheduled or #unmatchedLosses==0 then return end
    drainScheduled=true
    local due=unmatchedLosses[1].at+0.4
    if not SafeTimer(math.max(0,due-now),function()
        drainScheduled=false
        local at,reason=Clock();if not at then Invalidate(reason or "clock",lastClock,"clock");return end
        local grouped,groupReason=ReadBoolean("group",IsInGroup)
        if grouped==nil then Invalidate(groupReason,at,"context");return end
        if grouped then if currentSession then Partial("context-reset",at,"context");FinishSession(at) end;Invalidate("context-reset",at,"context");return end
        FlushDue(at,false)
        ScheduleDrain(at)
        UI("ui-render",NS.RefreshUI)
    end) then drainScheduled=false;Partial("missing-api",now,"mana") end
end
local function QueueLoss(amount,now)
    if #unmatchedLosses>=MAXQUEUE then Invalidate("overflow",now);AddTotal("manaSpent",amount);return end
    unmatchedLosses[#unmatchedLosses+1]={remaining=amount,at=now,session=currentSession}
    ScheduleDrain(now)
end

local function ScheduleExpiry(now)
    if expiryScheduled then return end
    expiryScheduled=true
    local due=(model.asOf or now)+6.01
    if not SafeTimer(math.max(0,due-now),function()
        expiryScheduled=false
        local at=Clock()
        if not at then Invalidate("clock",lastClock,"clock");return end
        if model.asOf and at>model.asOf+6 then Invalidate("context-reset",at);model.reason="stale";UI("ui-render",NS.RefreshUI)
        elseif model.asOf then ScheduleExpiry(at) end
    end) then expiryScheduled=false end
end

function NS.GetClientIdentity()
    local identity={}
    local ok,version,build,_,interface=G.Run("identity",GetBuildInfo)
    if ok then
        identity.version=NS.SafeText(version,64)
        if G.IsReadable(build,"string") then identity.build=NS.SafeText(build,64)
        elseif Number(build,0,MAXCOUNT,true) then identity.build=tostring(build) end
        identity.interface=Number(interface,1,MAXCOUNT,true)
    end
    identity.lua=NS.SafeText(_VERSION,64)
    return identity
end
local function ManaSample()
    local mana,reason=G.ReadNumber("power",UnitPower,"player",0)
    if mana==nil then return nil,nil,reason end
    local capacity,capacityReason=G.ReadNumber("capacity",UnitPowerMax,"player",0)
    if capacity==nil then return nil,nil,capacityReason end
    if not Number(mana,0,MAXVALUE) or not Number(capacity,0.000001,MAXVALUE) or mana>capacity then return nil,nil,"invalid-data" end
    return mana,capacity
end
local function Context(now)
    local grouped,reason=ReadBoolean("group",IsInGroup)
    if grouped==nil then Invalidate(reason,now,"context");soloKnown=false;return false end
    if grouped then
        if currentSession then Partial("context-reset",now,"context");FinishSession(now) end
        if soloKnown or contextReason~="context-reset" then Invalidate("context-reset",now,"context") end
        soloKnown=false;return false
    end
    soloKnown=true;return true
end
local function StartSession(now)
    if currentSession or not soloKnown then return end
    sessionCounter=math.min(MAXCOUNT,sessionCounter+1)
    ForeverPulseDB.nextSessionId=sessionCounter
    currentSession={_live=true,id="fp-"..math.floor(now*1000).."-"..sessionCounter,startedAt=now,duration=0,target="Solo combat",zone="Unknown",
        manaGained=0,manaSpent=0,fsrSeconds=0,castCount=0,spells={},events={},sequence=0,
        knownSpellCostTotal=0,unknownCostCasts=0,_knownCostCasts=0,_gapStates={},
        capture={casts="complete",costs="complete",mana=contextReason and "unavailable" or "complete",fsr=contextReason and "unavailable" or "complete"},
        _manaObserved=lastPower~=nil and contextReason==nil,_fsrObserved=lastPower~=nil and contextReason==nil,
        quality={partial=contextReason~=nil,omittedEvents=0,gaps=0},outputTracking=false,wandTracking=false,totalOutput=0,wandSeconds=0}
    local zoneOK,zone=G.Run("zone",GetRealZoneText)
    if zoneOK then currentSession.zone=NS.SafeText(zone,128) or "Unknown" end
    lastMetricAt=now
    if contextReason then Partial(contextReason,now,"mana","unavailable") end
    fsrActive=lastManaSpendAt~=nil and now<lastManaSpendAt+5 and lastPower~=nil
    if fsrActive then Log("fsr",now,{active=true}) end
    UI("ui-render",NS.RefreshUI)
end
FinishSession=function(now)
    if not currentSession then return end
    Advance(now);FlushDue(now,true)
    currentSession.duration=math.max(0,math.min(604800,now-currentSession.startedAt))
    currentSession._live=false
    local completed=NS.CaptureSession(currentSession,now)
    if completed then
        table.insert(ForeverPulseDB.sessions,1,completed)
        while #ForeverPulseDB.sessions>100 do table.remove(ForeverPulseDB.sessions) end
        for i=17,#ForeverPulseDB.sessions do
            local older=ForeverPulseDB.sessions[i]
            older.events={};older.quality.partial=true
        end
    else G.Record("history","invalid-data") end
    currentSession=nil;lastMetricAt=nil;fsrActive=false;ClearQueues()
    UI("ui-render",NS.ResetSessionSelection)
    UI("ui-render",NS.RefreshUI)
    if ForeverPulseDB.autoShowAfterCombat then UI("ui-show",NS.ShowUI,1) end
end
Observe=function(now)
    local mana,capacity,reason=ManaSample()
    if mana==nil then Invalidate(reason or "invalid-data",now);return false end
    if (lastSampleAt and now-lastSampleAt>6) or (lastCapacity and lastCapacity~=capacity) then Invalidate("context-reset",now) end
    if currentSession then
        currentSession._gapStates.mana=nil
        if currentSession.capture.mana=="unavailable" then currentSession.capture.mana="partial" end
        if currentSession.capture.fsr=="unavailable" then currentSession.capture.fsr="partial" end
        if lastPower~=nil and lastSampleAt and now>lastSampleAt then currentSession._manaObserved,currentSession._fsrObserved=true,true end
    end
    if lastPower==nil then lastMetricAt=now end
    Advance(now)
    model:Observe(now,mana,capacity)
    if lastPower~=nil then
        local delta=mana-lastPower
        if delta~=0 then Log("mana",now,{value=mana,delta=delta,max=capacity}) end
        if delta>0 then AddTotal("manaGained",delta)
        elseif delta<0 then
            local remaining=-delta
            for _,credit in ipairs(pendingCosts) do
                if credit.expires>=now and credit.remaining>0 then
                    local consumed=math.min(remaining,credit.remaining)
                    credit.remaining=credit.remaining-consumed;remaining=remaining-consumed
                    AddTotal("manaSpent",consumed)
                    if remaining<=0 then break end
                end
            end
            if remaining>0 then RegisterSpend(now);QueueLoss(remaining,now) end
        end
    end
    lastPower,lastCapacity,lastSampleAt,contextReason=mana,capacity,now,nil
    ScheduleExpiry(now)
    return true
end
local function Cost(spellID)
    if not spellID then return nil,"invalid-data" end
    local callback
    if G.IsReadable(C_Spell,"table") then
        local candidate=C_Spell.GetSpellPowerCost
        if G.IsReadable(candidate,"function") then callback=candidate end
    end
    if not callback and G.IsReadable(GetSpellPowerCost,"function") then callback=GetSpellPowerCost end
    local ok,costs=G.Run("cost",callback,spellID)
    if not ok then return nil,costs end
    if not G.IsReadable(costs,"table") then G.Record("cost","restricted");return nil,"restricted" end
    local total=0
    for i=1,33 do
        local row=costs[i]
        if not G.IsReadable(row) then G.Record("cost","restricted");return nil,"restricted" end
        if row==nil then return total end
        if i>32 or type(row)~="table" then G.Record("cost","invalid-data");return nil,"invalid-data" end
        local kind=row.type
        if not G.IsReadable(kind,"number") then G.Record("cost","restricted");return nil,"restricted" end
        if kind==0 then
            local value=row.cost
            if not G.IsReadable(value) then G.Record("cost","restricted");return nil,"restricted" end
            if value==nil then value=row.minCost end
            local amount=Number(value,0,MAXVALUE)
            if amount==nil or total+amount>MAXVALUE then G.Record("cost","invalid-data");return nil,"invalid-data" end
            total=total+amount
        end
    end
end
local function SpellName(spellID)
    if G.IsReadable(C_Spell,"table") then
        local callback=C_Spell.GetSpellName
        if G.IsReadable(callback,"function") then
            local ok,value=G.Run("spell-name",callback,spellID)
            if ok then return NS.SafeText(value,128) end
        end
    end
end
local function Cast(now,spellID)
    local costOK,cost,reason=G.Run("cost",Cost,spellID)
    if not costOK then reason=cost;cost=nil end
    local nameOK,name=false,nil
    if spellID then nameOK,name=G.Run("spell-name",SpellName,spellID) end
    local label=(nameOK and name) or (spellID and "Spell "..spellID or "Unknown spell")
    Advance(now);FlushDue(now,false)
    local unobserved=cost or 0
    local matched=false
    for _,loss in ipairs(unmatchedLosses) do
        if now-loss.at<=0.4 then
            local consumed=math.min(unobserved,loss.remaining)
            loss.remaining=loss.remaining-consumed;unobserved=unobserved-consumed
            if consumed>0 then
                matched=true
                if loss.session==currentSession then AddTotal("manaSpent",consumed) end
            end
            if unobserved<=0 then break end
        end
    end
    if currentSession then
        if currentSession.castCount>=MAXCOUNT then currentSession.capture.casts="partial";currentSession.quality.partial=true;G.Record("event","overflow") end
        currentSession.castCount=math.min(MAXCOUNT,currentSession.castCount+1)
        currentSession._gapStates.casts=nil
        if currentSession.capture.casts=="unavailable" then currentSession.capture.casts="partial" end
        if not spellID then currentSession.capture.casts="partial";currentSession.quality.partial=true end
        if cost~=nil then
            local declared=currentSession.knownSpellCostTotal+cost
            if declared>MAXVALUE then currentSession.capture.costs="partial";currentSession.quality.partial=true;G.Record("cost","overflow") end
            currentSession.knownSpellCostTotal=math.min(MAXVALUE,declared)
            currentSession._knownCostCasts=math.min(MAXCOUNT,currentSession._knownCostCasts+1)
        else
            if currentSession.unknownCostCasts>=MAXCOUNT then G.Record("cost","overflow") end
            currentSession.unknownCostCasts=math.min(MAXCOUNT,currentSession.unknownCostCasts+1)
            currentSession.quality.partial=true
        end
        if currentSession.unknownCostCasts>0 then currentSession.capture.costs=currentSession._knownCostCasts>0 and "partial" or "unavailable" end
        Log("cast",now,{spellId=spellID,cost=cost,label=label})
        local key=spellID and tostring(spellID) or "unknown"
        local spell=currentSession.spells[key]
        if not spell then
            local count=0;for _ in pairs(currentSession.spells) do count=count+1 end
            if count<128 then spell={id=spellID,label=label,casts=0,baseCost=cost,actualSpent=nil,declaredCostTotal=0,costKnown=cost~=nil,estOutput=0};currentSession.spells[key]=spell
            else Partial("overflow",now);G.Record("history","overflow") end
        end
        if spell then
            spell.casts=math.min(MAXCOUNT,spell.casts+1)
            if cost==nil then spell.costKnown=false else spell.baseCost=cost;spell.declaredCostTotal=math.min(MAXVALUE,spell.declaredCostTotal+cost) end
        end
    end
    if cost==nil then G.Record("cost",reason or "missing-api")
    elseif cost>0 then
        model:PaidCast(now)
        if not matched and not (lastRawSpendAt and now-lastRawSpendAt<=0.4) then RegisterSpend(now) end
        if unobserved>0 then
            if #pendingCosts>=MAXQUEUE then Invalidate("overflow",now)
            else pendingCosts[#pendingCosts+1]={remaining=unobserved,expires=now+2} end
        end
    end
end

function NS.GetAnalysisSnapshot()
    local now,reason=Clock()
    if not now then
        local copy=model:Snapshot(lastClock or 0,NS.GetAlertSettings())
        copy.state,copy.reason,copy.mana,copy.maxMana="paused",reason or "clock",nil,nil
        copy.pace.state,copy.recovery.state="paused","paused"
        copy.pace.secondsLow,copy.pace.secondsHigh,copy.recovery.secondsLow,copy.recovery.secondsHigh=nil,nil,nil,nil
        copy.alerts={}
        copy.cadence=NS.Analytics.SummarizeCadence(currentSession and NS.CaptureSession(currentSession,lastClock) or nil)
        return copy
    end
    local copy=model:Snapshot(now,NS.GetAlertSettings())
    copy.cadence=NS.Analytics.SummarizeCadence(currentSession and NS.CaptureSession(currentSession,now) or nil)
    return copy
end
function NS.GetSessionCount()
    if not initialized or not G.IsReadable(ForeverPulseDB,"table") then return 0 end
    local sessions=ForeverPulseDB.sessions
    if not G.IsReadable(sessions,"table") then return 0 end
    return math.min(100,#sessions)
end
function NS.GetSessionSnapshot(index)
    index=Number(index,1,100,true)
    if not index or NS.GetSessionCount()<index then return nil end
    local sessions=ForeverPulseDB.sessions
    return NS.CaptureSession(sessions[index],Clock())
end
function NS.GetActiveOrLatestSession()
    local now=Clock()
    if currentSession then
        local copy=NS.CaptureSession(currentSession,now)
        if copy and copy.fsrSeconds~=nil and now and lastMetricAt and lastManaSpendAt then
            copy.fsrSeconds=math.min(copy.duration,copy.fsrSeconds+math.max(0,math.min(now,lastManaSpendAt+5)-math.max(lastMetricAt,lastManaSpendAt)))
        end
        return copy,true
    end
    if NS.GetSessionCount()>0 then return NS.GetSessionSnapshot(1),false end
    return nil,false
end
function NS.GetTrackerStatus()
    if currentSession and currentSession._gapStates.casts then return "CAST CAPTURE PAUSED",NS.Colors.textMuted end
    if contextReason then return currentSession and "CASTS ONLY" or "PAUSED",NS.Colors.textMuted end
    return currentSession and "TRACKING SOLO COMBAT" or "READY",currentSession and NS.Colors.green or NS.Colors.textMuted
end
function NS.ResetCurrentSession()
    currentSession=nil;lastMetricAt=nil;fsrActive=false
    generation=generation+1;ClearQueues()
    -- A user history reset does not erase readable continuous solo learning.
end
local function ClearHistory()
    ForeverPulseDB.sessions={}
    local wasTracking=currentSession~=nil
    NS.ResetCurrentSession()
    local now=Clock()
    if wasTracking and now and Context(now) then StartSession(now) end
    UI("ui-render",NS.ResetSessionSelection);UI("ui-render",NS.RefreshUI)
end
function NS.ClearHistory()
    if type(StaticPopup_Show)=="function" then G.Run("ui-show",StaticPopup_Show,"FOREVERPULSE_CONFIRM_CLEAR") end
end
local function Initialize()
    if not G.IsReadable(ForeverPulseDB) then G.Record("history","restricted");model:Reset(lastClock,"restricted");return end
    local saved=type(ForeverPulseDB)=="table" and ForeverPulseDB or {}
    local history={}
    if G.IsReadable(saved.sessions,"table") then
        for i=1,1000 do
            local entry=saved.sessions[i]
            if not G.IsReadable(entry) then G.Record("history","restricted")
            elseif entry==nil then break
            else
                local copy=NS.CaptureSession(entry,nil)
                if copy then
                    if copy.id=="selected-session" then copy.id="legacy-"..i end
                    if #history<100 then history[#history+1]=copy end
                else G.Record("history","invalid-data") end
            end
        end
    end
    for key,value in pairs(defaults) do
        local old=saved[key]
        if not G.IsReadable(old) or type(old)~=type(value) or (type(value)=="number" and not G.Finite(old)) then saved[key]=value end
    end
    for i=17,#history do history[i].events={};history[i].quality.partial=true end
    local points={CENTER=true,TOP=true,BOTTOM=true,LEFT=true,RIGHT=true,TOPLEFT=true,TOPRIGHT=true,BOTTOMLEFT=true,BOTTOMRIGHT=true}
    if not points[saved.point] then saved.point="CENTER" end
    if not points[saved.relativePoint] then saved.relativePoint="CENTER" end
    saved.sessions=history
    ForeverPulseDB=saved
    NS.LoadAlertSettings(saved.alertSettings)
    sessionCounter=Number(saved.nextSessionId,0,MAXCOUNT,true) or 0
    initialized=true
    local now,reason=Clock()
    if now and Context(now) then
        Observe(now)
        local combat=ReadBoolean("combat",UnitAffectingCombat,"player")
        if combat then StartSession(now) end
    else Invalidate(reason or "context-reset",lastClock,now and "context" or "clock") end
    UI("ui-init",NS.InitUI)
end
local function Handle(event,...)
    if not G.IsReadable(event,"string") then Invalidate("restricted",lastClock,"context");return end
    if event=="PLAYER_LOGIN" then Initialize();return end
    if not initialized then return end
    local now,reason=Clock()
    if not now then Invalidate(reason or "clock",lastClock,"clock");return end
    if event=="PLAYER_REGEN_ENABLED" then
        if Context(now) then Observe(now) end
        FinishSession(now)
    elseif event=="GROUP_ROSTER_UPDATE" then
        if Context(now) then
            Observe(now)
            local combat=ReadBoolean("combat",UnitAffectingCombat,"player")
            if combat then StartSession(now) end
        end
    elseif event=="PLAYER_REGEN_DISABLED" then
        if Context(now) then Observe(now);StartSession(now) end
    elseif event=="UNIT_POWER_UPDATE" or event=="UNIT_MAXPOWER" then
        local unit,powerType=...
        if not G.IsReadable(unit,"string") or not G.IsReadable(powerType) then Invalidate("restricted",now);return end
        if unit~="player" or (powerType~=nil and powerType~="MANA") then return end
        if Context(now) then
            Observe(now)
            if not currentSession and ReadBoolean("combat",UnitAffectingCombat,"player") then StartSession(now) end
        end
    elseif event=="UNIT_SPELLCAST_SUCCEEDED" then
        local unit,_,id=...
        if not G.IsReadable(unit,"string") then Partial("restricted",now,"casts","unavailable");return end
        if unit~="player" or not Context(now) then return end
        if not G.IsReadable(id) then id=nil else id=Number(id,1,MAXCOUNT,true) end
        Cast(now,id)
    end
    UI("ui-render",NS.RefreshUI)
end

-- Each independently recoverable operation contains its own failure; UI never owns tracking initialization.
local setupOK,frame=G.Run("initialize",CreateFrame,"Frame")
if setupOK and G.IsReadable(frame) and (type(frame)=="table" or type(frame)=="userdata") then eventFrame=frame end
if eventFrame then
    local registered=G.Run("initialize",function()
        for _,event in ipairs({"PLAYER_LOGIN","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","UNIT_POWER_UPDATE","UNIT_MAXPOWER","UNIT_SPELLCAST_SUCCEEDED","GROUP_ROSTER_UPDATE"}) do eventFrame:RegisterEvent(event) end
        eventFrame:SetScript("OnEvent",function(_,event,...)
            local ok,reason=G.Run("event",Handle,event,...)
            if not ok then Invalidate(reason or "api-error",lastClock,"context") end
        end)
    end)
end
if G.IsReadable(StaticPopupDialogs,"table") then
    StaticPopupDialogs.FOREVERPULSE_CONFIRM_CLEAR={text="Delete all ForeverPulse history and the live session?",button1=ACCEPT,button2=CANCEL,
        OnAccept=function() G.Run("history",ClearHistory) end,timeout=0,whileDead=true,hideOnEscape=true,preferredIndex=3}
end
SLASH_FOREVERPULSE1,SLASH_FOREVERPULSE2="/fp","/foreverpulse"
if G.IsReadable(SlashCmdList,"table") then
    SlashCmdList.FOREVERPULSE=function(message)
        if not G.IsReadable(message,"string") then return end
        message=message:lower():match("^%s*(.-)%s*$")
        if message=="clear" then NS.ClearHistory()
        elseif message=="export" then UI("ui-export",NS.ShowExportModal)
        elseif message=="hide" then UI("ui-show",NS.HideUI)
        else UI("ui-show",NS.ToggleUI) end
    end
end
