local _, NS = ...

-- No frames, timers, API work or background activity starts at module import.
local Guard = {}
NS.RuntimeGuard = Guard
local LIMIT = 2147483647
local entries, byKey, omitted = {}, {}, 0
local operations = {}
for _, name in ipairs({"guard","clock","group","combat","power","capacity","cost","spell-name","target","zone",
    "identity","timer","event","initialize","ui-init","ui-render","ui-show","ui-export","settings","export",
    "snapshot","history","analytics","spell-event","power-event","context","log"}) do operations[name] = true end
local reasons = { ["missing-api"]=true, restricted=true, ["invalid-data"]=true, ["api-error"]=true,
    clock=true, overflow=true, ["context-reset"]=true, ["invalid-type"]=true, ["invalid-range"]=true,
    ["invalid-session"]=true, ["export-error"]=true, ["too-large"]=true }

function Guard.IsReadable(value, expectedType)
    if type(issecretvalue) ~= "function" or type(issecrettable) ~= "function" then return false end
    local ok, secret = pcall(issecretvalue, value)
    if not ok or type(secret) ~= "boolean" or secret then return false end
    local kind = type(value)
    if kind == "table" then
        local tableOK, secretTable = pcall(issecrettable, value)
        if not tableOK or type(secretTable) ~= "boolean" or secretTable then return false end
    end
    return expectedType == nil or kind == expectedType
end

function Guard.Finite(value)
    return Guard.IsReadable(value, "number") and value == value and value > -math.huge and value < math.huge
end

local function DiagnosticTime()
    if type(GetTime) ~= "function" then return nil end
    local ok, value = pcall(GetTime)
    if ok and Guard.Finite(value) and value >= 0 then return value end
end

function Guard.Record(operation, reason)
    operation = Guard.IsReadable(operation,"string") and operations[operation] and operation or "guard"
    reason = Guard.IsReadable(reason,"string") and reasons[reason] and reason or "invalid-data"
    local key = operation .. ":" .. reason
    local row = byKey[key]
    if row then
        row.count = math.min(LIMIT, row.count + 1)
        row.lastAt = DiagnosticTime()
    elseif #entries < 32 then
        row = { operation=operation, reason=reason, count=1, lastAt=DiagnosticTime() }
        entries[#entries+1], byKey[key] = row, row
    else
        omitted = math.min(LIMIT, omitted + 1)
    end
end

local function Pack(...) return { n=select("#", ...), ... } end
function Guard.Run(operation, callback, ...)
    if type(callback) ~= "function" then Guard.Record(operation,"missing-api"); return false,"missing-api" end
    local results = Pack(pcall(callback, ...))
    if not results[1] then Guard.Record(operation,"api-error"); return false,"api-error" end
    return true, unpack(results, 2, results.n)
end

function Guard.ReadNumber(operation, callback, ...)
    local ok, value = Guard.Run(operation, callback, ...)
    if not ok then return nil,value end
    if not Guard.IsReadable(value) then Guard.Record(operation,"restricted"); return nil,"restricted" end
    if not Guard.Finite(value) then Guard.Record(operation,"invalid-data"); return nil,"invalid-data" end
    return value
end

function NS.GetDiagnosticsSnapshot()
    local copy = { entries={}, omitted=omitted }
    for i, row in ipairs(entries) do
        copy.entries[i] = { operation=row.operation, reason=row.reason, count=row.count, lastAt=row.lastAt }
    end
    return copy
end
