local _, NS = ...
local G = NS.RuntimeGuard
NS.Name, NS.Version, NS.MaxSessions = "ForeverPulse", "1.3.0-beta.1", 100
NS.Colors = {bgPrimary={0.10,0.09,0.08,0.98},bgSecondary={0.16,0.15,0.13,0.98},bgTertiary={0.22,0.20,0.18,0.98},
    border={0.38,0.35,0.30,1},textPrimary={0.92,0.88,0.79,1},textMuted={0.68,0.63,0.55,1},
    crimson={0.55,0.12,0.10,1},crimsonHi={0.80,0.18,0.14,1},green={0.60,0.74,0.33,1}}
local MAXCOUNT, MAXVALUE = 2147483647, 1e12
local gapReasons={ ["missing-api"]=true,restricted=true,["invalid-data"]=true,["api-error"]=true,
    clock=true,overflow=true,["context-reset"]=true }
local function Number(value, minimum, maximum, integer)
    if not G.Finite(value) or value<minimum or value>maximum or (integer and value~=math.floor(value)) then return nil end
    return value
end
NS.ValidNumber = Number

-- Validate UTF-8 rather than copying arbitrary byte sequences into JSON or UI labels.
function NS.SafeText(value, maxCharacters)
    if not G.IsReadable(value,"string") then return nil end
    if #value>maxCharacters*4 then return nil end
    local i,count=1,0
    while i<=#value do
        local a=value:byte(i)
        local length=1
        if a<32 or a==127 then return nil
        elseif a<128 then length=1
        elseif a>=194 and a<=223 then length=2
        elseif a>=224 and a<=239 then length=3
        elseif a>=240 and a<=244 then length=4
        else return nil end
        for offset=1,length-1 do
            local b=value:byte(i+offset)
            if not b or b<128 or b>191 then return nil end
        end
        local b=value:byte(i+1)
        if (a==224 and b<160) or (a==237 and b>159) or (a==240 and b<144) or (a==244 and b>143) then return nil end
        count=count+1;if count>maxCharacters then return nil end
        i=i+length
    end
    return value
end

local function Field(tableValue,key)
    if not G.IsReadable(tableValue,"table") then return nil end
    local value=tableValue[key]
    if not G.IsReadable(value) then return nil end
    return value
end
local function Quality(session)
    local q=Field(session,"quality")
    return {partial=Field(q,"partial")==true,omittedEvents=Number(Field(q,"omittedEvents"),0,MAXCOUNT,true) or 0,
        gaps=Number(Field(q,"gaps"),0,MAXCOUNT,true) or 0}
end
local function Event(row,duration,lastSequence,lastTime)
    if not G.IsReadable(row,"table") then return nil end
    local sequence=Number(Field(row,"sequence"),1,MAXCOUNT,true)
    local t=Number(Field(row,"t"),0,duration)
    local kind=NS.SafeText(Field(row,"kind"),16)
    if not sequence or sequence<=lastSequence or not t or t<lastTime then return nil end
    local copy={sequence=sequence,t=t,kind=kind}
    if kind=="cast" then
        local id,cost=Field(row,"spellId"),Field(row,"cost")
        copy.spellId=Number(id,1,MAXCOUNT,true);copy.cost=Number(cost,0,MAXVALUE)
        if (id~=nil and not copy.spellId) or (cost~=nil and copy.cost==nil) then return nil end
        copy.label=NS.SafeText(Field(row,"label"),128)
    elseif kind=="mana" then
        copy.value=Number(Field(row,"value"),0,MAXVALUE);copy.delta=Number(Field(row,"delta"),-MAXVALUE,MAXVALUE)
        local capacity=Field(row,"max");copy.max=Number(capacity,0.000001,MAXVALUE)
        if not copy.value or not copy.delta or (capacity~=nil and not copy.max) or (copy.max and copy.value>copy.max) then return nil end
    elseif kind=="fsr" then
        local active=Field(row,"active");if type(active)~="boolean" then return nil end;copy.active=active
    elseif kind=="gap" then
        local reason=Field(row,"reason");if type(reason)~="string" or not gapReasons[reason] then return nil end;copy.reason=reason
        local scope=Field(row,"scope")
        if scope==nil then scope="context" end
        if type(scope)~="string" or not ({mana=true,casts=true,clock=true,context=true,detail=true})[scope] then return nil end
        copy.scope=scope
    else return nil end
    return copy
end

local function CaptureQuality(session)
    local source=Field(session,"capture")
    if type(source)~="table" then source=Field(Field(session,"quality"),"capture") end
    local statuses={complete=true,partial=true,unavailable=true,legacy=true}
    local capture={}
    for _,key in ipairs({"casts","costs","mana","fsr"}) do
        local value=Field(source,key)
        capture[key]=type(value)=="string" and statuses[value] and value or "legacy"
    end
    return capture
end

function NS.CaptureSession(session, now)
    if not G.IsReadable(session,"table") then return nil end
    local duration=Number(Field(session,"duration"),0,604800)
    local started=Number(Field(session,"startedAt"),0,1e12)
    local live=Field(session,"_live")==true
    if live and started then
        if not Number(now,started,started+604800) then return nil end
        duration=now-started
    end
    if not duration then return nil end
    local copy={_live=live,id=NS.SafeText(Field(session,"id"),64) or "selected-session",duration=duration,
        startedAt=started,target=NS.SafeText(Field(session,"target"),128) or "Solo combat",
        zone=NS.SafeText(Field(session,"zone"),128) or "Unknown",quality=Quality(session),spells={},events={},
        manaGained=Number(Field(session,"manaGained"),0,MAXVALUE),manaSpent=Number(Field(session,"manaSpent"),0,MAXVALUE),
        fsrSeconds=Number(Field(session,"fsrSeconds"),0,604800),castCount=Number(Field(session,"castCount"),0,MAXCOUNT,true),
        capture=CaptureQuality(session),
        knownSpellCostTotal=Number(Field(session,"knownSpellCostTotal"),0,MAXVALUE),
        unknownCostCasts=Number(Field(session,"unknownCostCasts"),0,MAXCOUNT,true),
        outputTracking=false,wandTracking=false,totalOutput=0,wandSeconds=0}
    local manaObserved=Field(session,"_manaObserved")
    local fsrObserved=Field(session,"_fsrObserved")
    copy._manaObserved=manaObserved==true or (manaObserved==nil and copy.capture.mana~="unavailable" and copy.capture.mana~="legacy" and copy.manaGained~=nil and copy.manaSpent~=nil)
    copy._fsrObserved=fsrObserved==true or (fsrObserved==nil and copy.capture.fsr~="unavailable" and copy.capture.fsr~="legacy" and copy.fsrSeconds~=nil)
    if copy.capture.mana~="legacy" and (copy.capture.mana=="unavailable" or not copy._manaObserved) then copy.manaGained,copy.manaSpent=nil,nil end
    if copy.capture.fsr~="legacy" and (copy.capture.fsr=="unavailable" or not copy._fsrObserved) then copy.fsrSeconds=nil end
    for _,status in pairs(copy.capture) do if status~="complete" then copy.quality.partial=true end end
    if not copy.id:match("^fp%-%d+%-%d+$") and not copy.id:match("^legacy%-%d+$") then copy.id="selected-session" end
    if copy.fsrSeconds~=nil then copy.fsrSeconds=math.min(duration,copy.fsrSeconds) end
    local spells=Field(session,"spells")
    local count,totalCasts=0,0
    if type(spells)=="table" then
        for _,row in pairs(spells) do
            count=count+1;if count>128 then copy.quality.partial=true;break end
            if G.IsReadable(row,"table") then
                local casts=Number(Field(row,"casts"),0,MAXCOUNT,true)
                if casts then
                    local id=Number(Field(row,"id"),1,MAXCOUNT,true)
                    local key=id and tostring(id) or "unknown-"..count
                    local known=Field(row,"costKnown")
                    local base=Number(Field(row,"baseCost"),0,MAXVALUE)
                    copy.spells[key]={id=id,label=NS.SafeText(Field(row,"label"),128) or "Unknown spell",casts=casts,
                        baseCost=base,actualSpent=Number(Field(row,"actualSpent"),0,MAXVALUE),
                        declaredCostTotal=Number(Field(row,"declaredCostTotal"),0,MAXVALUE),
                        costKnown=known==true or (known==nil and base~=nil),estOutput=0}
                    totalCasts=math.min(MAXCOUNT,totalCasts+casts)
                else copy.quality.partial=true end
            else copy.quality.partial=true end
        end
    elseif spells~=nil then copy.quality.partial=true end
    copy.castCount=copy.castCount or totalCasts
    local events=Field(session,"events")
    if type(events)=="table" then
        local lastSequence,lastTime=0,0
        for i=1,513 do
            local row=events[i]
            if not G.IsReadable(row) then copy.quality.partial=true;copy.quality.gaps=math.min(MAXCOUNT,copy.quality.gaps+1);copy.quality.omittedEvents=math.min(MAXCOUNT,copy.quality.omittedEvents+1);break end
            if row==nil then break end
            if i>512 then copy.quality.partial=true;copy.quality.omittedEvents=math.min(MAXCOUNT,copy.quality.omittedEvents+1);break end
            local event=Event(row,duration,lastSequence,lastTime)
            if event then copy.events[#copy.events+1]=event;lastSequence,lastTime=event.sequence,event.t
            else copy.quality.partial=true;copy.quality.gaps=math.min(MAXCOUNT,copy.quality.gaps+1);copy.quality.omittedEvents=math.min(MAXCOUNT,copy.quality.omittedEvents+1);break end
        end
    else copy.quality.partial=true end
    local eventKnown,eventCount,spellKnown,spellCount=0,0,0,0
    for _,event in ipairs(copy.events) do
        if event.kind=="cast" and event.cost~=nil then eventKnown=math.min(MAXVALUE,eventKnown+event.cost);eventCount=eventCount+1 end
    end
    for _,spell in pairs(copy.spells) do
        if spell.declaredCostTotal~=nil then
            spellKnown=math.min(MAXVALUE,spellKnown+spell.declaredCostTotal)
            if spell.costKnown then spellCount=math.min(MAXCOUNT,spellCount+spell.casts) end
        end
    end
    if copy.knownSpellCostTotal==nil then copy.knownSpellCostTotal=math.max(eventKnown,spellKnown) end
    if copy.unknownCostCasts==nil then copy.unknownCostCasts=math.max(0,copy.castCount-math.max(eventCount,spellCount)) end
    copy.unknownCostCasts=math.min(copy.castCount,copy.unknownCostCasts)
    if copy.unknownCostCasts>0 and copy.capture.costs=="complete" then copy.capture.costs="partial";copy.quality.partial=true end
    if copy.quality.gaps>0 or copy.quality.omittedEvents>0 then copy.quality.partial=true end
    return copy
end

local defaults={enabled=true,reservePercent=20,readinessPercent=80,runwaySeconds=15,runwayEnabled=false}
local settings={enabled=true,reservePercent=20,readinessPercent=80,runwaySeconds=15,runwayEnabled=false}
function NS.GetAlertSettings()
    local copy={};for key,value in pairs(settings) do copy[key]=value end;return copy
end
function NS.SetAlertSettings(value)
    if not G.IsReadable(value,"table") then return false,"restricted" end
    for key in pairs(value) do
        if not G.IsReadable(key,"string") then return false,"restricted" end
        if defaults[key]==nil then return false,"invalid-key" end
    end
    local staged={}
    for key,default in pairs(defaults) do
        local item=value[key]
        if not G.IsReadable(item) then return false,"restricted" end
        if type(item)~=type(default) then return false,"invalid-type" end
        staged[key]=item
    end
    if not Number(staged.reservePercent,0,90,true) or not Number(staged.readinessPercent,10,100,true)
        or not Number(staged.runwaySeconds,5,120,true) then return false,"invalid-range" end
    if staged.readinessPercent<staged.reservePercent+10 then return false,"invalid-order" end
    settings=staged
    if G.IsReadable(ForeverPulseDB,"table") then ForeverPulseDB.alertSettings=NS.GetAlertSettings() end
    return true
end
function NS.LoadAlertSettings(value)
    local ok=NS.SetAlertSettings(value)
    if not ok then settings={};for key,item in pairs(defaults) do settings[key]=item end end
end

local function CurrentTime()
    local now=G.ReadNumber("clock",GetTime)
    return now and now>=0 and now or nil
end
function NS.ComputeMetrics(session)
    session=NS.CaptureSession(session,CurrentTime())
    if not session then return {duration=0} end
    local result={duration=session.duration,wandPct=nil,totalOutput=nil,outputPerMin=nil}
    if session.duration>0 and session.capture.mana=="complete" and session.manaGained~=nil and session.manaSpent~=nil then
        result.gainPerMin=session.manaGained*60/session.duration
        result.netPerMin=(session.manaGained-session.manaSpent)*60/session.duration
        if not G.Finite(result.gainPerMin) then result.gainPerMin=nil end
        if not G.Finite(result.netPerMin) then result.netPerMin=nil end
    end
    if session.duration>0 and session.capture.fsr=="complete" and session.fsrSeconds~=nil then result.fsrPct=math.min(100,session.fsrSeconds*100/session.duration) end
    return result
end
local function SortedSpells(session)
    local rows={};for _,row in pairs(session.spells) do rows[#rows+1]=row end
    table.sort(rows,function(a,b) if a.casts~=b.casts then return a.casts>b.casts end;return a.label<b.label end)
    return rows
end
local function Cost(spell) return spell.costKnown and spell.declaredCostTotal~=nil and string.format("%.0f",spell.declaredCostTotal) or "unknown" end
local function Time(seconds) return string.format("%d:%02d",math.floor(seconds/60),math.floor(seconds)%60) end
local function Resource(session,key,dimension)
    local status=session.capture[dimension]
    local value=session[key]
    if status=="complete" and value~=nil then return string.format("%.0f",value) end
    if status=="partial" and value~=nil then return string.format("%.0f (observed subtotal)",value) end
    if status=="legacy" and value~=nil then return string.format("unavailable (legacy stored %.0f, unqualified)",value) end
    return "unavailable ("..status..")"
end
local function Metric(value,format) return value~=nil and string.format(format,value) or "unavailable" end
function NS.FormatPlainText(session)
    session=NS.CaptureSession(session,CurrentTime());if not session then return "ForeverPulse: no session selected." end
    local m=NS.ComputeMetrics(session)
    local lines={"ForeverPulse session",string.format("Target: %s | Zone: %s",session.target,session.zone),
        string.format("Duration: %s | Casts: %d",Time(session.duration),session.castCount),
        "Actual mana gained: "..Resource(session,"manaGained","mana").." | Actual mana spent: "..Resource(session,"manaSpent","mana"),
        "Gain/min: "..Metric(m.gainPerMin,"%.0f").." | Net/min: "..Metric(m.netPerMin,"%+.0f").." | FSR: "..Metric(m.fsrPct,"%.0f%%"),
        "FSR seconds: "..Resource(session,"fsrSeconds","fsr"),
        string.format("Known declared spell cost: %.0f | Unknown-cost casts: %d | Cost evidence: %s",session.knownSpellCostTotal,session.unknownCostCasts,session.capture.costs),
        "Declared spell costs are not actual mana spent. Legacy cost subtotals are lower-bound evidence.",
        "Estimated output: unavailable (combat log blocked by client)","", "Spell | Casts | Declared cost | Actual spent | Output"}
    for _,spell in ipairs(SortedSpells(session)) do lines[#lines+1]=string.format("%s | %d | %s | unavailable | unavailable",spell.label,spell.casts,Cost(spell)) end
    return table.concat(lines,"\n")
end
function NS.FormatMarkdown(session)
    session=NS.CaptureSession(session,CurrentTime());if not session then return "No session selected." end
    local m=NS.ComputeMetrics(session)
    local lines={"# ForeverPulse session","",string.format("- **Duration / casts:** %s / %d",Time(session.duration),session.castCount),
        "- **Actual mana gained:** "..Resource(session,"manaGained","mana"),"- **Actual mana spent:** "..Resource(session,"manaSpent","mana"),
        "- **Gain / net per minute:** "..Metric(m.gainPerMin,"%.0f").." / "..Metric(m.netPerMin,"%+.0f"),
        "- **FSR percent / seconds:** "..Metric(m.fsrPct,"%.0f%%").." / "..Resource(session,"fsrSeconds","fsr"),
        string.format("- **Known declared spell cost:** %.0f (%s evidence; not actual mana)",session.knownSpellCostTotal,session.capture.costs),
        string.format("- **Unknown-cost casts:** %d",session.unknownCostCasts),"", "| Spell | Casts | Declared cost | Actual spent | Output |","|---|---:|---:|---:|---:|"}
    for _,spell in ipairs(SortedSpells(session)) do lines[#lines+1]=string.format("| %s | %d | %s | unavailable | unavailable |",spell.label:gsub("|","\\|"),spell.casts,Cost(spell)) end
    return table.concat(lines,"\n")
end
local function CSV(value)
    if value:match("^%s*[=+%-@]") then value="'"..value end
    return '"'..value:gsub('"','""')..'"'
end
function NS.FormatCSV(session)
    local lines={"target,zone,duration_seconds,spell,casts,declared_spell_cost,session_actual_mana_gained,session_actual_mana_spent,session_fsr_seconds,capture_mana,capture_fsr,unknown_cost_casts"}
    session=NS.CaptureSession(session,CurrentTime());if not session then return lines[1] end
    local function Amount(key,dimension)
        if session.capture[dimension]~="complete" and session.capture[dimension]~="partial" then return "" end
        return session[key]~=nil and string.format("%.0f",session[key]) or ""
    end
    local rows=SortedSpells(session)
    if #rows==0 then rows={{label="",casts=0,costKnown=false}} end
    for _,spell in ipairs(rows) do lines[#lines+1]=table.concat({CSV(session.target),CSV(session.zone),string.format("%.1f",session.duration),
        CSV(spell.label),tostring(spell.casts),spell.costKnown and spell.declaredCostTotal~=nil and string.format("%.0f",spell.declaredCostTotal) or "",
        Amount("manaGained","mana"),Amount("manaSpent","mana"),Amount("fsrSeconds","fsr"),session.capture.mana,session.capture.fsr,tostring(session.unknownCostCasts)},",") end
    return table.concat(lines,"\n")
end

local function JSONString(value)
    return '"'..value:gsub('[%z\1-\31\\"]',function(c)
        if c=='"' then return '\\"' elseif c=='\\' then return '\\\\' end
        return string.format('\\u%04x',c:byte())
    end)..'"'
end
local function JSONNumber(value) return value==nil and "null" or string.format("%.17g",value):gsub(",",".") end
local function JSONEvent(e)
    local fields={'"sequence":'..JSONNumber(e.sequence),'"t":'..JSONNumber(e.t),'"kind":'..JSONString(e.kind)}
    if e.kind=="cast" then
        fields[#fields+1]='"spellId":'..JSONNumber(e.spellId);fields[#fields+1]='"cost":'..JSONNumber(e.cost)
        if e.label then fields[#fields+1]='"label":'..JSONString(e.label) end
    elseif e.kind=="mana" then
        fields[#fields+1]='"value":'..JSONNumber(e.value);fields[#fields+1]='"delta":'..JSONNumber(e.delta)
        if e.max then fields[#fields+1]='"max":'..JSONNumber(e.max) end
    elseif e.kind=="fsr" then fields[#fields+1]='"active":'..tostring(e.active)
    else fields[#fields+1]='"reason":'..JSONString(e.reason);fields[#fields+1]='"scope":'..JSONString(e.scope) end
    return "{"..table.concat(fields,",").."}"
end
function NS.ExportSessionJSON(session)
    local ok,result,reason=G.Run("export",function()
        local copy
        if not G.IsReadable(session) then return nil,"restricted" end
        if session~=nil then
            if type(session)~="table" then return nil,"invalid-session" end
            copy=NS.CaptureSession(session,CurrentTime());if not copy then return nil,"invalid-session" end
        end
        local client={}
        if type(NS.GetClientIdentity)=="function" then
            local identityOK,identity=G.Run("identity",NS.GetClientIdentity)
            if identityOK and G.IsReadable(identity,"table") then client=identity end
        end
        local version=NS.SafeText(Field(client,"version"),64)
        local build=NS.SafeText(Field(client,"build"),64)
        local interface=Number(Field(client,"interface"),1,MAXCOUNT,true)
        local lua=NS.SafeText(Field(client,"lua"),64)
        local sessions={}
        if copy then
            local function ResourceNumber(key,dimension)
                local status=copy.capture[dimension]
                if status~="complete" and status~="partial" then return "null" end
                return JSONNumber(copy[key])
            end
            local events={};for _,event in ipairs(copy.events) do events[#events+1]=JSONEvent(event) end
            sessions[1]='{"id":'..JSONString(copy.id)..',"duration":'..JSONNumber(copy.duration)..',"summary":{"manaGained":'..ResourceNumber("manaGained","mana")..
                ',"manaSpent":'..ResourceNumber("manaSpent","mana")..',"fsrSeconds":'..ResourceNumber("fsrSeconds","fsr")..',"castCount":'..JSONNumber(copy.castCount)..',"knownSpellCostTotal":'..JSONNumber(copy.knownSpellCostTotal)..',"unknownCostCasts":'..JSONNumber(copy.unknownCostCasts)..
                '},"events":['..table.concat(events,",")..'],"quality":{"partial":'..tostring(copy.quality.partial)..',"omittedEvents":'..JSONNumber(copy.quality.omittedEvents)..',"gaps":'..JSONNumber(copy.quality.gaps)..',"capture":{"casts":'..JSONString(copy.capture.casts)..',"costs":'..JSONString(copy.capture.costs)..',"mana":'..JSONString(copy.capture.mana)..',"fsr":'..JSONString(copy.capture.fsr)..'}}}'
        end
        local text='{"format":"ForeverPulseCombatLog","schemaVersion":2,"addonVersion":'..JSONString(NS.Version)..
            ',"client":{"version":'..(version and JSONString(version) or "null")..',"build":'..(build and JSONString(build) or "null")..
            ',"interface":'..JSONNumber(interface)..',"lua":'..(lua and JSONString(lua) or "null")..'},"sessions":['..table.concat(sessions,",")..
            '],"assumptions":["Readable local mana and cast observations only; no damage or DPS inference.","Declared spell costs are separate from actual observed resource subtotals; legacy evidence is unqualified."]}'
        if #text>2097152 then return nil,"too-large" end
        return text
    end)
    if not ok then return nil,"export-error" end
    return result,reason
end
