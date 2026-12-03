local _, NS = ...

-- Original ForeverPulse presentation helpers; MIT, see the repository LICENSE.
-- Inputs are sanitized ordinary snapshots. Import has no host or persistence effects.
local P = {}
NS.UIPresentation = P

local function Number(value, suffix)
    if type(value) ~= "number" then return "Unavailable" end
    return string.format(math.abs(value) >= 1000000 and "%.3g%s" or "%.1f%s", value, suffix or "")
end

function P.StatusText(snapshot)
    local cadence = snapshot.cadence
    if not cadence.sessionId then
        return "No active fight", "Enter solo combat to record casts."
    end
    local heading = string.format("This fight: %d casts | %s/min", cadence.castCount, Number(cadence.castsPerMinute))
    if cadence.state == "paused" or cadence.state == "unavailable" then
        return heading, "Some casts may be missing. See Help for coverage."
    end
    if snapshot.state == "paused" or snapshot.state == "unavailable" then
        return heading, "Casts recorded; mana unavailable on this client."
    end
    return heading, cadence.partial and "Cast detail is partial; intervals use intact observations." or
        "Observed intervals; rate uses the full fight."
end

function P.ResourceText(value, captureStatus, unit)
    if captureStatus ~= "complete" and captureStatus ~= "partial" then return "Unavailable" end
    if type(value) ~= "number" then return "Unavailable" end
    local text = Number(value, unit)
    return captureStatus == "partial" and ("Observed only: " .. text) or text
end

function P.BindThresholdKeys(inputs, callbacks)
    local guard = NS.RuntimeGuard
    local function Run(callback, ...) return guard.Run("ui-render", callback, ...) end
    local function Clear()
        for _, input in ipairs(inputs) do
            Run(function() input:ClearFocus() end)
        end
    end
    for index, item in ipairs(inputs) do
        -- Explicit bindings preserve the same callback target in Lua 5.1 and 5.3.
        local fieldIndex, input = index, item
        guard.Run("ui-init", function()
            input:SetScript("OnTabPressed", function()
                Run(function()
                    local backwards = false
                    if type(IsShiftKeyDown) == "function" then
                        local ok, result = Run(IsShiftKeyDown)
                        backwards = ok and guard.IsReadable(result, "boolean") and result == true
                    end
                    local nextIndex = ((fieldIndex - 1 + (backwards and -1 or 1)) % #inputs) + 1
                    Clear()
                    inputs[nextIndex]:SetFocus()
                end)
            end)
            input:SetScript("OnEnterPressed", function() Run(callbacks.save) end)
            input:SetScript("OnEscapePressed", function()
                Run(function() callbacks.restoreField(fieldIndex); input:ClearFocus() end)
            end)
        end)
    end
    return Clear
end
