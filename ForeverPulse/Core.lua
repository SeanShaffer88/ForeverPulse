local addonName, NS = ...

local defaults = {
    point = "CENTER",
    relativePoint = "CENTER",
    xOfs = 0,
    yOfs = 0,
    width = 580,
    height = 460,
    exportWidth = 600,
    exportHeight = 420,
    fontSize = 12,
    autoShowAfterCombat = true,
    sessions = {},
}

local eventFrame = CreateFrame("Frame")
local currentSession
local pendingCosts = {}
local lastPower
local lastManaSpendAt
local lastMetricAt
local lastWandHitAt
local lastCastSpell
local unmatchedLosses = {}
local FinishSession
local initialized = false

local function PlayerIsSolo()
    return not IsInGroup()
end

local function PlayerMana()
    return UnitPower("player", Enum.PowerType.Mana)
end

local function EnsureSpell(session, spellID, spellName)
    spellID = spellID or 0
    local key = tostring(spellID)
    local spell = session.spells[key]
    if not spell then
        spell = {
            id = spellID,
            label = spellName or ("Spell " .. key),
            casts = 0,
            baseCost = 0,
            actualSpent = 0,
            estOutput = 0,
        }
        session.spells[key] = spell
    elseif spellName and (not spell.label or spell.label == "") then
        spell.label = spellName
    end
    return spell
end

local function UpdateTimeMetrics(now)
    if not currentSession or not lastMetricAt then
        return
    end
    now = now or GetTime()
    if lastManaSpendAt then
        local fsrEnd = lastManaSpendAt + 5
        local overlap = math.max(0, math.min(now, fsrEnd) - math.max(lastMetricAt, lastManaSpendAt))
        currentSession.fsrSeconds = (currentSession.fsrSeconds or 0) + overlap
    end
    if lastWandHitAt then
        local wandEnd = lastWandHitAt + 1.5
        local overlap = math.max(0, math.min(now, wandEnd) - math.max(lastMetricAt, lastWandHitAt))
        currentSession.wandSeconds = (currentSession.wandSeconds or 0) + overlap
    end
    lastMetricAt = now
end

local function FlushLoss(loss)
    if loss.remaining > 0 then
        currentSession.manaSpent = currentSession.manaSpent + loss.remaining
        loss.remaining = 0
    end
end

local function StopGroupedSession()
    if not PlayerIsSolo() then
        if currentSession then FinishSession() end
        return true
    end
    return false
end

local function RecordUnmatchedManaLoss(amount, now)
    if amount <= 0 or not currentSession then return end
    -- Preserve the observed spend timestamp; deferred reconciliation must not move it.
    UpdateTimeMetrics(now)
    lastManaSpendAt = now
    local loss = { remaining = amount, at = now }
    unmatchedLosses[#unmatchedLosses + 1] = loss
    local session = currentSession
    if C_Timer and C_Timer.After then
        C_Timer.After(0.4, function()
            if currentSession ~= session or StopGroupedSession() then return end
            FlushLoss(loss)
            for i = #unmatchedLosses, 1, -1 do
                if unmatchedLosses[i] == loss then table.remove(unmatchedLosses, i) end
            end
            if NS.RefreshUI then NS.RefreshUI() end
        end)
    end
end

local function StartSession()
    if currentSession or not PlayerIsSolo() then
        return
    end
    local now = GetTime()
    currentSession = {
        startedAt = now,
        startedUnix = time(),
        target = UnitName("target") or "Unknown",
        zone = GetRealZoneText() or GetZoneText() or "Unknown",
        duration = 0,
        manaGained = 0,
        manaSpent = 0,
        fsrSeconds = 0,
        wandSeconds = 0,
        totalOutput = 0,
        outputTracking = false,
        wandTracking = false,
        spells = {},
    }
    pendingCosts = {}
    lastManaSpendAt = nil
    lastWandHitAt = nil
    lastCastSpell = nil
    unmatchedLosses = {}
    lastMetricAt = now
    lastPower = PlayerMana()
    NS.currentSession = currentSession
    if NS.RefreshUI then
        NS.RefreshUI()
    end
end

FinishSession = function()
    if not currentSession then
        return
    end
    local now = GetTime()
    UpdateTimeMetrics(now)
    for _, loss in ipairs(unmatchedLosses) do FlushLoss(loss) end
    unmatchedLosses = {}
    currentSession.duration = math.max(1, now - currentSession.startedAt)
    currentSession.finishedUnix = time()
    table.insert(ForeverPulseDB.sessions, 1, currentSession)
    while #ForeverPulseDB.sessions > NS.MaxSessions do
        table.remove(ForeverPulseDB.sessions)
    end
    currentSession = nil
    NS.currentSession = nil
    pendingCosts = {}
    if NS.ResetSessionSelection then
        NS.ResetSessionSelection()
    end
    lastPower = PlayerMana()
    lastCastSpell = nil
    if NS.RefreshUI then
        NS.RefreshUI()
    end
    if ForeverPulseDB.autoShowAfterCombat and NS.ShowUI then
        NS.ShowUI(1)
    end
end

local function GetManaCost(spellID)
    if not spellID then
        return 0
    end
    local costs
    if C_Spell and C_Spell.GetSpellPowerCost then
        costs = C_Spell.GetSpellPowerCost(spellID)
    elseif GetSpellPowerCost then
        costs = GetSpellPowerCost(spellID)
    end
    if type(costs) ~= "table" then
        return 0
    end
    local manaType = Enum and Enum.PowerType and Enum.PowerType.Mana or 0
    local total = 0
    for _, cost in ipairs(costs) do
        if cost.type == manaType then
            total = total + (cost.cost or cost.minCost or 0)
        end
    end
    return math.max(0, total)
end

local function RecordSpellCast(spellID, spellName)
    if not currentSession then
        return
    end
    local now = GetTime()
    UpdateTimeMetrics(now)
    local spell = EnsureSpell(currentSession, spellID, spellName)
    spell.casts = spell.casts + 1
    lastCastSpell = spell
    local cost = GetManaCost(spellID)
    local unobserved = cost
    local matched = false
    for i = #unmatchedLosses, 1, -1 do
        if unmatchedLosses[i].at + 0.4 < now then
            FlushLoss(unmatchedLosses[i])
            table.remove(unmatchedLosses, i)
        end
    end
    for _, loss in ipairs(unmatchedLosses) do
        local consumed = math.min(unobserved, loss.remaining)
        loss.remaining = loss.remaining - consumed
        unobserved = unobserved - consumed
        if consumed > 0 then matched = true end
        if unobserved <= 0 then break end
    end
    if cost > 0 then
        spell.baseCost = cost
        spell.actualSpent = spell.actualSpent + cost
        currentSession.manaSpent = currentSession.manaSpent + cost
        -- A preceding partial match anchors the cast to its observed loss timestamp.
        if not matched then lastManaSpendAt = now end
        for i = #pendingCosts, 1, -1 do
            if pendingCosts[i].expires < now then
                table.remove(pendingCosts, i)
            end
        end
        if unobserved > 0 then
            pendingCosts[#pendingCosts + 1] = {
                remaining = unobserved,
                expires = now + 2,
            }
        end
    end
end

local function AccountManaChange(delta)
    if not currentSession or delta == 0 then
        return
    end
    if delta > 0 then
        currentSession.manaGained = currentSession.manaGained + delta
        return
    end

    local remaining = -delta
    local now = GetTime()
    for i = 1, #pendingCosts do
        local pending = pendingCosts[i]
        if pending and pending.expires >= now and pending.remaining > 0 then
            local absorbed = math.min(remaining, pending.remaining)
            pending.remaining = pending.remaining - absorbed
            remaining = remaining - absorbed
            if remaining <= 0 then
                break
            end
        end
    end
    if remaining > 0 then
        RecordUnmatchedManaLoss(remaining, now)
    end
end

local function HandlePowerUpdate(unit, powerType)
    if StopGroupedSession() then return end
    if unit ~= "player" or (powerType and powerType ~= "MANA") then
        return
    end
    local mana = PlayerMana()
    if lastPower and currentSession then
        AccountManaChange(mana - lastPower)
    end
    lastPower = mana
    if NS.RefreshUI then
        NS.RefreshUI()
    end
end

local function HandleSpellcast(unit, _, spellID)
    if StopGroupedSession() then return end
    if unit ~= "player" or not currentSession then
        return
    end
    local spellName
    if C_Spell and C_Spell.GetSpellName then
        spellName = C_Spell.GetSpellName(spellID)
    end
    RecordSpellCast(spellID, spellName)
    if NS.RefreshUI then NS.RefreshUI() end
end

function NS.GetActiveOrLatestSession()
    if currentSession then
        return currentSession, true
    end
    if ForeverPulseDB and ForeverPulseDB.sessions and ForeverPulseDB.sessions[1] then
        return ForeverPulseDB.sessions[1], false
    end
    return nil, false
end

function NS.GetTrackerStatus()
    if currentSession then
        return "TRACKING SOLO COMBAT", NS.Colors.green
    end
    return "READY", NS.Colors.textMuted
end

function NS.ResetCurrentSession()
    currentSession = nil
    NS.currentSession = nil
    pendingCosts = {}
    unmatchedLosses = {}
    lastPower = PlayerMana()
    lastManaSpendAt = nil
    lastWandHitAt = nil
    lastMetricAt = nil
    lastCastSpell = nil
end

local function ClearHistory()
    ForeverPulseDB.sessions = {}
    local wasTracking = currentSession ~= nil
    NS.ResetCurrentSession()
    if wasTracking then
        StartSession()
    end
    if NS.ResetSessionSelection then
        NS.ResetSessionSelection()
    end
    if NS.RefreshUI then
        NS.RefreshUI()
    end
end

if StaticPopupDialogs then
    StaticPopupDialogs.FOREVERPULSE_CONFIRM_CLEAR = {
        text = "Delete all ForeverPulse history and the live session?",
        button1 = ACCEPT,
        button2 = CANCEL,
        OnAccept = ClearHistory,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
    }
end

function NS.ClearHistory()
    if StaticPopup_Show then
        StaticPopup_Show("FOREVERPULSE_CONFIRM_CLEAR")
    else
        ClearHistory()
    end
end

local function Initialize()
    ForeverPulseDB = ForeverPulseDB or {}
    for key, value in pairs(defaults) do
        if ForeverPulseDB[key] == nil then
            if type(value) == "table" then
                ForeverPulseDB[key] = {}
            else
                ForeverPulseDB[key] = value
            end
        end
    end
    if type(ForeverPulseDB.sessions) ~= "table" then
        ForeverPulseDB.sessions = {}
    end
    initialized = true
    NS.InitUI()
    lastPower = PlayerMana()
    if UnitAffectingCombat("player") then
        StartSession()
    end
end

eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:RegisterEvent("UNIT_POWER_UPDATE")
eventFrame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
eventFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
eventFrame:SetScript("OnEvent", function(_, event, ...)
    if event ~= "PLAYER_LOGIN" and not initialized then return end
    if event == "PLAYER_LOGIN" then
        Initialize()
    elseif event == "PLAYER_REGEN_DISABLED" then
        StartSession()
    elseif event == "PLAYER_REGEN_ENABLED" then
        FinishSession()
    elseif event == "GROUP_ROSTER_UPDATE" then
        if not StopGroupedSession() and not currentSession and UnitAffectingCombat("player") then
            StartSession()
        end
    elseif event == "UNIT_POWER_UPDATE" then
        HandlePowerUpdate(...)
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        HandleSpellcast(...)
    end
end)

SLASH_FOREVERPULSE1 = "/fp"
SLASH_FOREVERPULSE2 = "/foreverpulse"
SlashCmdList.FOREVERPULSE = function(message)
    message = (message or ""):lower():match("^%s*(.-)%s*$")
    if message == "clear" then
        NS.ClearHistory()
    elseif message == "export" then
        NS.ShowExportModal()
    elseif message == "hide" then
        if NS.HideUI then NS.HideUI() end
    else
        NS.ToggleUI()
    end
end
