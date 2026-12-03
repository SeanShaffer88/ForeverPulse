local _, NS = ...

-- Pure, bounded analytics. Every input is an already sanitized ordinary value.
local Analytics = {}
NS.Analytics = Analytics
local Model = {}
Model.__index = Model
local function Finite(n) return type(n)=="number" and n==n and n>-math.huge and n<math.huge end
local function Empty(reason)
    return {state="learning",reason=reason or "insufficient-samples",windowSeconds=0,sampleCount=0}
end
local function RateRange(rates)
    local low, high, total = math.huge, 0, 0
    for _, rate in ipairs(rates) do low=math.min(low,rate);high=math.max(high,rate);total=total+rate end
    if #rates==0 or low<=0 or high>low*1.5 then return nil end
    return low, high, total/#rates
end

function Analytics.New()
    return setmetatable({buckets={},recovery={},pendingRecovery=0,lastRecoveryAt=nil,paidCastCount=0,nearResetGaps=0,observedSeconds=0,
        fsrFreeSeconds=0,partial=false,alerts={},generation=0},Model)
end

function Model:Reset(now, reason)
    self.buckets, self.recovery, self.alerts = {}, {}, {}
    self.pendingRecovery,self.lastRecoveryAt=0,nil
    self.lastAt,self.lastMana,self.maxMana,self.lastSpend,self.lastPaidAt,self.coverageAt=nil,nil,nil,nil,nil,nil
    self.asOf,self.validUntil=nil,nil
    self.reason=reason or "context-reset"
    self.paidCastCount,self.nearResetGaps,self.observedSeconds,self.fsrFreeSeconds=0,0,0,0
    self.sampleCount,self.partial,self.generation=0,true,self.generation+1
end

function Model:PaidCast(now)
    self.lastPaidAt=now
    self.paidCastCount=math.min(2147483647,self.paidCastCount+1)
end

local function AdvanceFreeCoverage(self,now)
    if self.lastAt and now>=self.lastAt and now-self.lastAt<=6 then
        local from=self.coverageAt or self.lastAt
        if now>=from then
            local freeStart=math.max(from,(self.lastSpend or -5)+5)
            self.fsrFreeSeconds=math.min(604800,self.fsrFreeSeconds+math.max(0,now-freeStart))
            self.coverageAt=now
        end
    end
end

function Model:Spend(now, paid)
    if not Finite(now) then return end
    AdvanceFreeCoverage(self,now)
    if self.lastSpend then
        local gap=now-self.lastSpend
        if gap>=4 and gap<5 then self.nearResetGaps=math.min(2147483647,self.nearResetGaps+1) end
    end
    if paid then self:PaidCast(now) end
    self.lastSpend=now
    self.recovery={};self.pendingRecovery,self.lastRecoveryAt=0,nil
end

local function AddBucket(self, start, finish, delta)
    local cursor=start
    while cursor<finish do
        local index=math.floor(cursor/5)
        local stop=math.min(finish,(index+1)*5)
        local slot=index%8+1
        local bucket=self.buckets[slot]
        if not bucket or bucket.index~=index then bucket={index=index,delta=0,coverage=0};self.buckets[slot]=bucket end
        local span=stop-cursor
        bucket.coverage=math.min(5,bucket.coverage+span)
        bucket.delta=bucket.delta+delta*span/(finish-start)
        cursor=stop
    end
end

function Model:Observe(now, mana, capacity)
    if not Finite(now) or not Finite(mana) or not Finite(capacity) or capacity<=0 or mana<0 or mana>capacity then
        self:Reset(now,"invalid-data");return false
    end
    if self.lastAt and (now<self.lastAt or now-self.lastAt>6 or capacity~=self.maxMana) then
        self:Reset(now,now<self.lastAt and "clock" or (capacity~=self.maxMana and "context-reset" or "stale"))
    end
    if self.lastAt and now>self.lastAt then
        local dt,delta=now-self.lastAt,mana-self.lastMana
        AddBucket(self,self.lastAt,now,delta)
        self.observedSeconds=math.min(604800,self.observedSeconds+dt)
        AdvanceFreeCoverage(self,now)
        if delta>0 and (not self.lastSpend or self.lastAt>=self.lastSpend+5) and mana<capacity and self.lastMana<capacity then
            local span=dt+(self.pendingRecovery or 0)
            local rate=delta/span
            if delta<=capacity*0.15 and rate<=capacity*0.05 then
                self.recovery[#self.recovery+1]={rate=rate,dt=span,at=now}
                if #self.recovery>8 then table.remove(self.recovery,1) end
                self.pendingRecovery,self.lastRecoveryAt=0,now
            else self.recovery={};self.pendingRecovery,self.lastRecoveryAt=0,nil end
        elseif delta==0 and (not self.lastSpend or self.lastAt>=self.lastSpend+5) and mana<capacity and self.lastMana<capacity then
            self.pendingRecovery=math.min(40,(self.pendingRecovery or 0)+dt)
        elseif delta<0 or mana>=capacity then
            self.recovery={};self.pendingRecovery,self.lastRecoveryAt=0,nil
        end
    end
    self.sampleCount=math.min(2147483647,(self.sampleCount or 0)+1)
    self.lastAt,self.lastMana,self.maxMana,self.coverageAt=now,mana,capacity,now
    self.asOf,self.validUntil,self.reason=now,now+6,nil
    return true
end

local function Alert(self, id, condition, recovered, text, now, available)
    local state=self.alerts[id]
    if not available then self.alerts[id]=nil;return nil end
    if not state then self.alerts[id]={armed=not condition,active=false,lastFire=-1000};return nil end
    if recovered then state.armed=true;state.active=false end
    if condition and state.armed and now-state.lastFire>=15 then
        state.active=true;state.armed=false;state.lastFire=now
    end
    if state.active and condition then return {id=id,text=text} end
end

function Model:Snapshot(now, settings)
    local valid=Finite(now) and self.lastAt and now>=self.lastAt and now-self.lastAt<=6
    local state=valid and ((self.sampleCount or 0)>=2 and "ready" or "learning") or "paused"
    local reason=not valid and (self.reason or "stale") or nil
    local freeSeconds
    if not self.partial and self.observedSeconds>0 then freeSeconds=self.fsrFreeSeconds end
    local snapshot={state=state,reason=reason,scope="continuous-solo",mana=valid and self.lastMana or nil,
        maxMana=valid and self.maxMana or nil,asOf=self.asOf,validUntil=self.validUntil,
        reservePercent=settings.reservePercent,readinessPercent=settings.readinessPercent,
        pace=Empty(),recovery=Empty(),alerts={},pacing={paidCastCount=self.paidCastCount,
            observedSeconds=self.observedSeconds,nearResetGaps=self.nearResetGaps,partial=self.partial,
            fsrFreeSeconds=freeSeconds}}
    if self.observedSeconds>0 then snapshot.pacing.castsPerMinute=self.paidCastCount*60/self.observedSeconds end
    if not valid then
        snapshot.pace.state,snapshot.recovery.state="paused","paused"
        snapshot.pace.reason,snapshot.recovery.reason=reason,reason
        self.alerts={};return snapshot
    end
    local rates={}
    local current=math.floor(now/5)
    for index=math.max(0,current-8),current-1 do
        local bucket=self.buckets[index%8+1]
        if bucket and bucket.index==index and bucket.coverage>=4.999999 then rates[#rates+1]=-bucket.delta/5 end
    end
    snapshot.pace.sampleCount,snapshot.pace.windowSeconds=#rates,#rates*5
    if #rates>=3 then
        local low,high=RateRange(rates)
        if low then
            local remaining=self.lastMana-self.maxMana*settings.reservePercent/100
            if remaining>0 then snapshot.pace.state="ready";snapshot.pace.reason=nil
                snapshot.pace.secondsLow=remaining/high;snapshot.pace.secondsHigh=remaining/low
            else snapshot.pace.reason="at-reserve" end
        else snapshot.pace.reason="unstable-rate" end
    end
    local recoveryRates,span={},0
    for _,sample in ipairs(self.recovery) do
        if now-sample.at<=40 then recoveryRates[#recoveryRates+1]=sample.rate;span=span+sample.dt end
    end
    local pending=self.pendingRecovery or 0
    snapshot.recovery.sampleCount,snapshot.recovery.windowSeconds=#recoveryRates,span+pending
    if not self.lastRecoveryAt or now-self.lastRecoveryAt>6 then
        snapshot.recovery.reason="no-recent-recovery"
    elseif #recoveryRates>=3 and span>=6 then
        local low,high=RateRange(recoveryRates)
        if low then
            local coverage=span/(span+pending)
            low,high=low*coverage,high*coverage
        end
        local needed=self.maxMana*settings.readinessPercent/100-self.lastMana
        if low and needed>0 then snapshot.recovery.state="ready";snapshot.recovery.reason=nil
            snapshot.recovery.secondsLow=needed/high;snapshot.recovery.secondsHigh=needed/low
        elseif needed<=0 then snapshot.recovery.reason="at-target" else snapshot.recovery.reason="unstable-rate" end
    end
    local percent=self.lastMana*100/self.maxMana
    local available=settings.enabled and state=="ready"
    local reserve=Alert(self,"reserve",percent<=settings.reservePercent,percent>=settings.reservePercent+3,
        "Mana reserve reached",now,available)
    local runway=Alert(self,"runway",snapshot.pace.state=="ready" and snapshot.pace.secondsLow<=settings.runwaySeconds,
        snapshot.pace.state~="ready" or snapshot.pace.secondsLow>=settings.runwaySeconds+3,"Recent solo pace: short runway",now,
        available and settings.runwayEnabled and snapshot.pace.state=="ready")
    local readiness=Alert(self,"readiness",percent>=settings.readinessPercent,percent<=settings.readinessPercent-3,
        "Next-pull mana target reached",now,available)
    for _,alert in ipairs({reserve or false,runway or false,readiness or false}) do
        if alert then snapshot.alerts[#snapshot.alerts+1]=alert end
    end
    return snapshot
end


-- Pure session cadence: resource-only gaps never erase a readable cast chain.
function Analytics.SummarizeCadence(session)
    local result={scope="session",state="learning",reason="no-active-session",sessionId=nil,
        castCount=0,duration=0,castsPerMinute=nil,intervalCount=0,medianInterval=nil,longestInterval=nil,partial=false}
    if type(session)~="table" then return result end
    local summary=type(session.summary)=="table" and session.summary or session
    local duration,count=session.duration,summary.castCount
    if not Finite(duration) or duration<0 or duration>604800 or not Finite(count) or count<0 or count>2147483647 or count~=math.floor(count) then
        result.state,result.reason,result.partial="unavailable","invalid-data",true;return result
    end
    result.duration,result.castCount=duration,count
    if type(session.id)=="string" and #session.id<=64 then result.sessionId=session.id end
    local quality=type(session.quality)=="table" and session.quality or {}
    local capture=type(session.capture)=="table" and session.capture or (type(quality.capture)=="table" and quality.capture or {})
    result.partial=capture.casts~="complete" or (Finite(quality.omittedEvents) and quality.omittedEvents>0) or false
    local intervals,previous,recorded,tailGap={},nil,0,nil
    local events=type(session.events)=="table" and session.events or {}
    for i=1,math.min(#events,512) do
        local event=events[i]
        if type(event)~="table" then previous=nil;result.partial=true
        elseif event.kind=="gap" and event.scope~="mana" then
            previous=nil;result.partial=true;tailGap=type(event.reason)=="string" and event.reason or "context-reset"
        elseif event.kind=="cast" then
            local at=event.t
            if Finite(at) and at>=0 and at<=duration and (previous==nil or at>=previous) then
                recorded=recorded+1
                if previous~=nil then intervals[#intervals+1]=at-previous end
                previous,tailGap=at,nil
            else previous=nil;result.partial=true end
        end
    end
    if recorded<count then result.partial=true end
    result.intervalCount=#intervals
    if #intervals>0 then
        table.sort(intervals)
        local middle=math.floor((#intervals+1)/2)
        result.medianInterval=#intervals%2==1 and intervals[middle] or (intervals[middle]+intervals[middle+1])/2
        result.longestInterval=intervals[#intervals]
    end
    if duration>0 then
        local rate=count*60/duration
        if Finite(rate) then result.castsPerMinute=rate end
    end
    if tailGap then result.state,result.reason="paused",tailGap
    elseif capture.casts=="unavailable" and count==0 then result.state,result.reason="unavailable","no-readable-casts"
    elseif duration==0 then result.reason="zero-duration"
    elseif count==0 then result.reason="no-casts"
    elseif result.castsPerMinute then result.state,result.reason="ready",nil
    else result.state,result.reason="unavailable","invalid-data" end
    return result
end
