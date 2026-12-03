local _, NS = ...

NS.Name = "ForeverPulse"
NS.MaxSessions = 100
NS.Colors = {
    bgPrimary = { 0.10, 0.09, 0.08, 0.98 },
    bgSecondary = { 0.16, 0.15, 0.13, 0.98 },
    bgTertiary = { 0.22, 0.20, 0.18, 0.98 },
    border = { 0.38, 0.35, 0.30, 1 },
    textPrimary = { 0.92, 0.88, 0.79, 1 },
    textMuted = { 0.68, 0.63, 0.55, 1 },
    crimson = { 0.55, 0.12, 0.10, 1 },
    crimsonHi = { 0.80, 0.18, 0.14, 1 },
    green = { 0.60, 0.74, 0.33, 1 },
}

local function FormatTime(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    local minutes = math.floor(seconds / 60)
    return string.format("%d:%02d", minutes, seconds % 60)
end

function NS.ComputeMetrics(session)
    local duration = session.duration
    if not duration or duration <= 0 then
        duration = math.max(0, (GetTime() or 0) - (session.startedAt or 0))
    end
    duration = math.max(duration, 1)
    local gained = session.manaGained or 0
    local spent = session.manaSpent or 0
    local output = session.totalOutput or 0
    return {
        duration = duration,
        gainPerMin = gained * 60 / duration,
        netPerMin = (gained - spent) * 60 / duration,
        fsrPct = math.min(100, (session.fsrSeconds or 0) * 100 / duration),
        wandPct = session.wandTracking and math.min(100, (session.wandSeconds or 0) * 100 / duration) or nil,
        totalOutput = session.outputTracking and output or nil,
        outputPerMin = session.outputTracking and output * 60 / duration or nil,
    }
end

local function SortedSpells(session)
    local rows = {}
    for _, spell in pairs(session.spells or {}) do
        rows[#rows + 1] = spell
    end
    table.sort(rows, function(a, b)
        if (a.casts or 0) ~= (b.casts or 0) then
            return (a.casts or 0) > (b.casts or 0)
        end
        return (a.label or "") < (b.label or "")
    end)
    return rows
end

local function SpellCost(spell)
    local actual = spell.actualSpent or 0
    if actual <= 0 then
        actual = (spell.baseCost or 0) * (spell.casts or 0)
    end
    return actual
end

function NS.FormatPlainText(session)
    if not session then
        return "ForeverPulse: no session selected."
    end
    local metrics = NS.ComputeMetrics(session)
    local outputSummary = metrics.totalOutput and string.format("Estimated output: %.0f", metrics.totalOutput)
        or "Estimated output: unavailable (combat log blocked by client)"
    local lines = {
        "ForeverPulse session",
        string.format("Target: %s | Zone: %s", session.target or "Unknown", session.zone or "Unknown"),
        string.format("Duration: %s | Mana gained: %.0f | Mana spent: %.0f",
            FormatTime(metrics.duration), session.manaGained or 0, session.manaSpent or 0),
        string.format("Gain/min: %.0f | Net/min: %+.0f | FSR: %.0f%% | Wand: %s",
            metrics.gainPerMin, metrics.netPerMin, metrics.fsrPct,
            metrics.wandPct and string.format("%.0f%%", metrics.wandPct) or "unavailable"),
        outputSummary,
        "",
        "Spell | Casts | Mana spent | Output | Output/mana",
    }
    for _, spell in ipairs(SortedSpells(session)) do
        local cost = SpellCost(spell)
        local output = session.outputTracking and string.format("%.0f", spell.estOutput or 0) or "unavailable"
        local efficiency = session.outputTracking and cost > 0
            and string.format("%.2f", (spell.estOutput or 0) / cost) or "unavailable"
        lines[#lines + 1] = string.format("%s | %d | %.0f | %s | %s",
            spell.label or "Unknown", spell.casts or 0, cost, output, efficiency)
    end
    return table.concat(lines, "\n")
end

function NS.FormatMarkdown(session)
    if not session then
        return "No session selected."
    end
    local metrics = NS.ComputeMetrics(session)
    local outputSummary = metrics.totalOutput and string.format("- **Estimated output:** %.0f", metrics.totalOutput)
        or "- **Estimated output:** unavailable (combat log blocked by client)"
    local lines = {
        "# ForeverPulse session",
        "",
        string.format("- **Target:** %s", session.target or "Unknown"),
        string.format("- **Zone:** %s", session.zone or "Unknown"),
        string.format("- **Duration:** %s", FormatTime(metrics.duration)),
        string.format("- **Mana gained / spent:** %.0f / %.0f", session.manaGained or 0, session.manaSpent or 0),
        string.format("- **Gain / net per minute:** %.0f / %+.0f", metrics.gainPerMin, metrics.netPerMin),
        string.format("- **Inside five-second rule:** %.0f%%", metrics.fsrPct),
        string.format("- **Wand uptime:** %s", metrics.wandPct and string.format("%.0f%%", metrics.wandPct) or "unavailable"),
        outputSummary,
        "",
        "| Spell | Casts | Mana spent | Output | Output/mana |",
        "|---|---:|---:|---:|---:|",
    }
    for _, spell in ipairs(SortedSpells(session)) do
        local cost = SpellCost(spell)
        local output = session.outputTracking and string.format("%.0f", spell.estOutput or 0) or "unavailable"
        local efficiency = session.outputTracking and cost > 0
            and string.format("%.2f", (spell.estOutput or 0) / cost) or "unavailable"
        local label = (spell.label or "Unknown"):gsub("|", "\\|")
        lines[#lines + 1] = string.format("| %s | %d | %.0f | %s | %s |",
            label, spell.casts or 0, cost, output, efficiency)
    end
    return table.concat(lines, "\n")
end

local function CSV(value)
    value = tostring(value or "")
    return '"' .. value:gsub('"', '""') .. '"'
end

function NS.FormatCSV(session)
    if not session then
        return "target,zone,duration_seconds,spell,casts,mana_spent,output,output_per_mana"
    end
    local lines = {
        "target,zone,duration_seconds,spell,casts,mana_spent,output,output_per_mana",
    }
    local metrics = NS.ComputeMetrics(session)
    for _, spell in ipairs(SortedSpells(session)) do
        local cost = SpellCost(spell)
        local output = session.outputTracking and string.format("%.0f", spell.estOutput or 0) or ""
        local efficiency = session.outputTracking and cost > 0
            and string.format("%.2f", (spell.estOutput or 0) / cost) or ""
        lines[#lines + 1] = table.concat({
            CSV(session.target), CSV(session.zone), string.format("%.1f", metrics.duration),
            CSV(spell.label), tostring(spell.casts or 0), string.format("%.0f", cost),
            output, efficiency,
        }, ",")
    end
    return table.concat(lines, "\n")
end
