local _, NS = ...

local mainFrame
local exportFrame
local selectedIndex = 1
local exportMode = "plain"
local fontSize = 12
local baseFonts = {}
local spellPage = 1
local displayedSession
local selectedView = "analysis"
local Native = {body={1,1,1,1}, muted={0.75,0.75,0.75,1}, heading={1,0.82,0,1}}
local nativeButtonFonts

local function GuardedScript(frame, event, callback)
    frame:SetScript(event, function(...) return NS.RuntimeGuard.Run("ui-render", callback, ...) end)
end

local function Text(parent, value, x, y, width, lines)
    local text = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    text:SetPoint("TOPLEFT", x, y)
    text:SetWidth(width)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(true)
    text:SetMaxLines(lines or 2)
    text:SetTextColor(unpack(Native.body))
    text:SetText(value)
    return text
end

local function ScaleNativeButtonFonts(scale)
    if not nativeButtonFonts or nativeButtonFonts.scale == scale then return end
    for _, role in ipairs(nativeButtonFonts) do role.font:SetFont(role.path, role.height * scale, role.flags) end
    nativeButtonFonts.scale = scale
end

local function ApplyFontScale(frame, scale)
    if not frame then return end
    ScaleNativeButtonFonts(scale)
    local isEditBox = frame.GetObjectType and frame:GetObjectType() == "EditBox"
    if isEditBox then
        local path, height, flags = frame:GetFont()
        if path and height then
            baseFonts[frame] = baseFonts[frame] or { path = path, height = height, flags = flags }
            local base = baseFonts[frame]
            frame:SetFont(base.path, base.height * scale, base.flags)
        end
    end
    if not isEditBox and frame.GetRegions then
        for _, region in ipairs({ frame:GetRegions() }) do
            if region.GetObjectType and region:GetObjectType() == "FontString" and not (frame.nativeButton and region == frame.label) then
                local path, height, flags = region:GetFont()
                if path and height then
                    baseFonts[region] = baseFonts[region] or { path = path, height = height, flags = flags }
                    local base = baseFonts[region]
                    region:SetFont(base.path, base.height * scale, base.flags)
                end
            end
        end
    end
    if frame.GetChildren then
        for _, child in ipairs({ frame:GetChildren() }) do
            ApplyFontScale(child, scale)
        end
    end
end

local function PersistSize(frame, widthKey, heightKey)
    ForeverPulseDB[widthKey] = math.floor(frame:GetWidth() + 0.5)
    ForeverPulseDB[heightKey] = math.floor(frame:GetHeight() + 0.5)
end

local function EnableResize(frame, minWidth, minHeight, widthKey, heightKey, onResize)
    local maxWidth = math.max(minWidth, UIParent:GetWidth() - 40)
    local maxHeight = math.max(minHeight, UIParent:GetHeight() - 40)
    local isResizing = false
    frame:SetResizable(true)
    frame:SetResizeBounds(minWidth, minHeight, maxWidth, maxHeight)
    frame:SetClampedToScreen(true)
    local function ValidSize(value, fallback, minimum, maximum)
        value = tonumber(value)
        if not value or value ~= value or value == math.huge or value == -math.huge then value = fallback end
        return math.max(minimum, math.min(value, maximum))
    end
    frame:SetSize(ValidSize(ForeverPulseDB[widthKey], minWidth, minWidth, maxWidth),
        ValidSize(ForeverPulseDB[heightKey], minHeight, minHeight, maxHeight))
    PersistSize(frame, widthKey, heightKey)

    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(18, 18)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetFrameLevel(frame:GetFrameLevel() + 10)
    grip:EnableMouse(true)
    -- Unrotated pixel strokes preserve diagonal rendering on this client.
    for i = 1, 3 do
        local length = i * 4
        for step = 0, length - 1 do
            local pixel = grip:CreateTexture(nil, "OVERLAY")
            pixel:SetColorTexture(unpack(Native.muted))
            pixel:SetSize(1, 1)
            pixel:SetPoint("BOTTOMLEFT", grip, "BOTTOMRIGHT", -length - 2 + step, 2 + step)
        end
    end
    GuardedScript(grip, "OnMouseDown", function(_, button)
        if button ~= "LeftButton" then return end
        isResizing = true
        frame:StartSizing("BOTTOMRIGHT", true)
    end)
    local function StopResize()
        if not isResizing then return end
        isResizing = false
        frame:StopMovingOrSizing()
        PersistSize(frame, widthKey, heightKey)
        if onResize then onResize() end
    end
    GuardedScript(grip, "OnMouseUp", function(_, button)
        if button == "LeftButton" then StopResize() end
    end)
    frame:HookScript("OnHide", function(...) NS.RuntimeGuard.Run("ui-render", StopResize, ...) end)

    GuardedScript(frame, "OnSizeChanged", function(self, width, height)
        if isResizing then
            local boundedWidth = math.max(minWidth, math.min(width, maxWidth))
            local boundedHeight = math.max(minHeight, math.min(height, maxHeight))
            if boundedWidth ~= width or boundedHeight ~= height then
                self:SetSize(boundedWidth, boundedHeight)
                return
            end
        end
        if onResize then onResize() end
    end)
    return grip
end

-- BACKDROP_DIALOG_32_32, pinned Forever Backdrop.lua: native assets, canonical geometry.
local function ApplyNativeBackdrop(frame)
    frame:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileEdge=true,tileSize=32,edgeSize=32,
        insets={left=11,right=12,top=12,bottom=11}})
end

local function CreateNativeButton(parent, text, width, height)
    local btn = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    btn:SetSize(width, height)
    -- Three bounded addon-owned roles preserve native colors and state behavior.
    -- Never mutate shared GameFont objects or scale the owned label a second time.
    if not nativeButtonFonts then
        local roles = {{"Normal",btn:GetNormalFontObject()}, {"Highlight",btn:GetHighlightFontObject()}, {"Disabled",btn:GetDisabledFontObject()}}
        local staged = {}
        for index, item in ipairs(roles) do
            local name = "ForeverPulseNativeButton" .. item[1]
            local font = _G[name] or CreateFont(name)
            font:CopyFontObject(item[2])
            local path, height, flags = item[2]:GetFont()
            staged[index] = {font=font,path=path,height=height,flags=flags}
        end
        nativeButtonFonts = staged
    end
    btn:SetNormalFontObject(nativeButtonFonts[1].font)
    btn:SetHighlightFontObject(nativeButtonFonts[2].font)
    btn:SetDisabledFontObject(nativeButtonFonts[3].font)
    btn:SetText(text)
    local label = btn:GetFontString()
    label:SetWidth(math.max(24,width-8)); label:SetWordWrap(false); label:SetMaxLines(1)
    btn.label, btn.nativeButton = label, true
    return btn
end

local function CreateNativeClose(parent)
    local btn = CreateFrame("Button", nil, parent, "UIPanelCloseButton")
    btn:ClearAllPoints(); btn:SetSize(28,28)
    return btn
end

local function LayoutSpellColumns(frame, spell, casts, cost)
    local right = 8
    for _, column in ipairs({{cost, 128}, {casts, 72}}) do
        local text, width = column[1], column[2]
        text:ClearAllPoints(); text:SetPoint("RIGHT", frame, "RIGHT", -right, 0)
        text:SetWidth(width); text:SetJustifyH("RIGHT"); text:SetWordWrap(false); text:SetMaxLines(1)
        right = right + width + 8
    end
    spell:ClearAllPoints(); spell:SetPoint("LEFT", frame, "LEFT", 8, 0)
    spell:SetWidth(math.max(100, frame:GetWidth() - right - 16))
end

local function BuildExportModal()
    local updateExportLayout
    -- Publish the shared frame only after every construction step succeeds.
    local exportFrame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    exportFrame:Hide()
    exportFrame:SetPoint("CENTER")
    exportFrame:SetFrameStrata("DIALOG")
    exportFrame:EnableMouse(true)
    exportFrame:SetMovable(true)
    exportFrame:RegisterForDrag("LeftButton")
    GuardedScript(exportFrame, "OnDragStart", exportFrame.StartMoving)
    GuardedScript(exportFrame, "OnDragStop", exportFrame.StopMovingOrSizing)
    EnableResize(exportFrame, 440, 300, "exportWidth", "exportHeight", function()
        if updateExportLayout then updateExportLayout() end
    end)
    ApplyNativeBackdrop(exportFrame)

    local header = CreateFrame("Frame", nil, exportFrame, "BackdropTemplate")
    header:SetPoint("TOPLEFT", 12, -8)
    header:SetPoint("TOPRIGHT", -12, -8)
    header:SetHeight(28)

    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("LEFT", 10, 0)
    title:SetPoint("RIGHT", header, "RIGHT", -38, 0)
    title:SetWordWrap(false)
    title:SetMaxLines(1)
    title:SetText("ForeverPulse - Copy (Ctrl+C)")
    exportFrame.title = title
    title:SetTextColor(unpack(Native.heading))

    local closeBtn = CreateNativeClose(header)
    closeBtn:SetPoint("RIGHT", -4, 0)
    GuardedScript(closeBtn, "OnClick", function() exportFrame:Hide() end)

    local btnPlain = CreateNativeButton(exportFrame, "Plain Text", 105, 24, false)
    btnPlain:SetPoint("TOPLEFT", 14, -42)
    local btnMd = CreateNativeButton(exportFrame, "Markdown", 105, 24, false)
    btnMd:SetPoint("LEFT", btnPlain, "RIGHT", 6, 0)
    local btnCsv = CreateNativeButton(exportFrame, "CSV", 76, 24, false)
    btnCsv:SetPoint("LEFT", btnMd, "RIGHT", 6, 0)

    local btnJson = CreateNativeButton(exportFrame, "JSON", 76, 24, false)
    btnJson:SetPoint("LEFT", btnCsv, "RIGHT", 6, 0)
    exportFrame.jsonButton = btnJson
    local scroll = CreateFrame("ScrollFrame", nil, exportFrame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 14, -74)
    scroll:SetPoint("BOTTOMRIGHT", -34, 14)

    local editBox = CreateFrame("EditBox", nil, scroll)
    editBox:SetMultiLine(true)
    editBox:SetFontObject("ChatFontNormal")
    editBox:SetWidth(520)
    editBox:SetHeight(300)
    editBox:SetAutoFocus(false)
    editBox:SetTextColor(unpack(Native.body))
    GuardedScript(editBox, "OnEscapePressed", function() exportFrame:Hide() end)
    scroll:SetScrollChild(editBox)
    exportFrame.editBox = editBox

    updateExportLayout = function()
        local width = math.max(180, scroll:GetWidth() - 8)
        editBox:SetWidth(width)
        local text = editBox:GetText() or ""
        local _, size = editBox:GetFont()
        size = size or fontSize
        local charsPerLine = math.max(20, math.floor(width / (size * 0.58)))
        local visualLines = 0
        for line in (text .. "\n"):gmatch("(.-)\n") do
            visualLines = visualLines + math.max(1, math.ceil(#line / charsPerLine))
        end
        editBox:SetHeight(math.max(scroll:GetHeight(), visualLines * size * 1.4 + 20))
    end
    exportFrame.Layout = updateExportLayout

    local function Populate()
        local session = NS.GetDisplayedSession and NS.GetDisplayedSession()
        local text = ""
        title:SetText(exportMode == "help" and "ForeverPulse - Help" or
            (exportMode == "diagnostics" and "ForeverPulse - Diagnostics" or "ForeverPulse - Copy (Ctrl+C)"))
        if exportMode == "help" then
            text = "ForeverPulse help\n\nOverview shows this fight's observed casts and sampled intervals. Casts/min uses the full fight duration; it is not DPS or rotation advice. No active fight means a fresh empty cadence view. CASTS ONLY means casts continue while mana is unavailable.\n\nSpells: Older/Newer changes the selected fight. Spell cost comes from the spell API. It is not measured mana spent. Known costs use qualified recorded subtotals only; unavailable cost is not free. Older records lack resource coverage provenance. Partial resource values are observed-only. Full-session resource rates and FSR percent require complete coverage. Damage, output-per-mana, per-spell actual spending and wand uptime remain unavailable.\n\nAlerts: Reserve 0-90%; next fight 10-100%, at least 10 points above reserve; time left 5-120 seconds. Alerts are visual only. Tab and Shift+Tab move between fields. Enter saves with the same validation as Save alerts. Escape restores only that field's last saved value and clears focus. Switching panels or hiding clears focus without saving. Unsaved drafts stay editable.\n\nResource times assume recent readable conditions continue; they are not guarantees. Missing or restricted mana pauses resource forecasts and alerts. Copy exports manually with Ctrl+C. Offline Review opens instructions for the standalone local HTML; nothing is uploaded."
        elseif exportMode == "offline" then
            text = "Offline Review: open ForeverPulse-Offline.html from the release files in your browser. Export JSON here, press Ctrl+C, save it as a local .json file, then import it in Offline Review. All analysis runs locally. No server is required.\n\nSession exports contain bounded local observations rather than a complete damage combat log. Gear and stat comparisons require comparable stored dummy benchmarks."
        elseif exportMode == "diagnostics" then
            local snapshot = NS.GetDiagnosticsSnapshot()
            local lines = {"ForeverPulse diagnostics (fixed codes only)"}
            for _, entry in ipairs(snapshot.entries) do
                lines[#lines + 1] = string.format("%s | %s | count %d | last %s", entry.operation, entry.reason, entry.count, entry.lastAt and string.format("%.1fs", entry.lastAt) or "unavailable")
            end
            lines[#lines + 1] = "Omitted: " .. tostring(snapshot.omitted)
            text = table.concat(lines, "\n")
        elseif exportMode == "json" then
            local reason
            text, reason = NS.ExportSessionJSON(session)
            text = text or ("Export unavailable: " .. (reason or "export-error"))
        elseif exportMode == "markdown" then
            text = NS.FormatMarkdown(session)
        elseif exportMode == "csv" then
            text = NS.FormatCSV(session)
        else
            text = NS.FormatPlainText(session)
        end
        editBox:SetText(text)
        updateExportLayout()
        editBox:HighlightText()
        editBox:SetFocus()
    end

    GuardedScript(btnPlain, "OnClick", function() exportMode = "plain"; Populate() end)
    GuardedScript(btnMd, "OnClick", function() exportMode = "markdown"; Populate() end)
    GuardedScript(btnCsv, "OnClick", function() exportMode = "csv"; Populate() end)

    GuardedScript(btnJson, "OnClick", function() exportMode = "json"; Populate() end)
    exportFrame.Populate = Populate
    ApplyFontScale(exportFrame, fontSize / 12)
    updateExportLayout()
    exportFrame:Hide()
    return exportFrame
end

function NS.GetDisplayedSession()
    local liveSession, isLive = NS.GetActiveOrLatestSession()
    if isLive then
        return liveSession, true
    end
    return NS.GetSessionSnapshot(selectedIndex), false
end

local function ShowExportModal()
    if not exportFrame then
        local candidate = BuildExportModal()
        exportFrame = candidate
        _G.ForeverPulseExportFrame = candidate
        table.insert(UISpecialFrames, "ForeverPulseExportFrame")
    end
    exportFrame:Show()
    exportFrame.Layout()
    exportFrame.Populate()
end

local function BuildOverview(mainFrame)
    local analysis = CreateFrame("Frame", nil, mainFrame)
    analysis:SetPoint("TOPLEFT", 10, -72)
    analysis:SetPoint("BOTTOMRIGHT", -10, 116)
    analysis.heading = Text(analysis, "No active fight", 0, 0, 530, 1)
    analysis.cadence = Text(analysis, "", 0, -50, 530, 1)
    analysis.intervals = Text(analysis, "Enter solo combat to record casts.", 0, -26, 530, 1)
    analysis.pace = Text(analysis, "Recent Solo Pace", 0, -82, 255, 3)
    analysis.recovery = Text(analysis, "Stop Spending", 275, -82, 255, 3)
    analysis.pacing = Text(analysis, "Learning", 0, -148, 530, 1)
    analysis.quality = Text(analysis, "", 0, -178, 530, 1)
    analysis.heading:SetTextColor(unpack(Native.heading))
    mainFrame.analysis = analysis
    return analysis
end

local function BuildAlerts(mainFrame)
    local alerts = CreateFrame("Frame", nil, mainFrame)
    alerts:SetPoint("TOPLEFT", 10, -72); alerts:SetPoint("BOTTOMRIGHT", -10, 116)
    Text(alerts, "Local visual alerts - no sounds", 0, 0, 530, 1)
    local enabled = CreateNativeButton(alerts, "Visual: ON", 162, 28, false)
    enabled:SetPoint("TOPLEFT", 0, -28)
    local runwayToggle = CreateNativeButton(alerts, "Time left: OFF", 162, 28, false)
    runwayToggle:SetPoint("TOPLEFT", 178, -28)
    local fields, ordered, labels, boxes = {}, {}, {}, {}
    local definitions = {{"reservePercent", "Reserve (%)", 0, 90}, {"readinessPercent", "Next fight (%)", 10, 100}, {"runwaySeconds", "Time left (sec)", 5, 120}}
    for index, definition in ipairs(definitions) do
        local fieldIndex, item = index, definition
        local x = (fieldIndex - 1) * 178
        labels[fieldIndex] = Text(alerts, item[2], x, -65, 172, 1)
        local box = CreateFrame("Frame", nil, alerts, "BackdropTemplate")
        box:SetPoint("TOPLEFT", x, -93); box:SetSize(162, 28)
        local input = CreateFrame("EditBox", nil, box, "InputBoxTemplate")
        input:SetPoint("TOPLEFT", 6, -3); input:SetSize(150, 22)
        input:SetFontObject("ChatFontNormal"); input:SetAutoFocus(false)
        input:SetTextColor(unpack(Native.body))
        fields[item[1]], ordered[fieldIndex], boxes[fieldIndex] = input, input, box
        GuardedScript(input, "OnEditFocusGained", function()
            labels[fieldIndex]:SetText("> " .. item[2])
        end)
        GuardedScript(input, "OnEditFocusLost", function()
            labels[fieldIndex]:SetText(item[2])
        end)
    end
    alerts.fields, alerts.inputs, alerts.fieldLabels = fields, ordered, labels
    alerts.message = Text(alerts, "Saved", 0, -135, 530, 2)
    Text(alerts, "Next fight must be 10 points above reserve. See Help.", 0, -181, 530, 1)
    local saved, draft, restoring = NS.GetAlertSettings(), NS.GetAlertSettings(), false
    local function Changed()
        if draft.enabled ~= saved.enabled or draft.runwayEnabled ~= saved.runwayEnabled then return true end
        for _, item in ipairs(definitions) do if fields[item[1]]:GetText() ~= tostring(saved[item[1]]) then return true end end
        return false
    end
    local function DirtyText()
        if not restoring then alerts.message:SetText(Changed() and "Unsaved changes" or "Saved") end
    end
    local function ToggleLabels()
        enabled:SetText("Visual: " .. (draft.enabled and "ON" or "OFF"))
        runwayToggle:SetText("Time left: " .. (draft.runwayEnabled and "ON" or "OFF"))
    end
    for _, item in ipairs(definitions) do fields[item[1]]:SetText(tostring(saved[item[1]])) end
    for _, input in ipairs(ordered) do GuardedScript(input, "OnTextChanged", DirtyText) end
    GuardedScript(enabled, "OnClick", function() draft.enabled = not draft.enabled; ToggleLabels(); DirtyText() end)
    GuardedScript(runwayToggle, "OnClick", function() draft.runwayEnabled = not draft.runwayEnabled; ToggleLabels(); DirtyText() end)
    ToggleLabels()
    local function ErrorAt(index, text)
        alerts.message:SetText("Not saved: " .. text)
        if alerts.ClearFocus then alerts.ClearFocus() end
        NS.RuntimeGuard.Run("ui-render", function() ordered[index]:SetFocus() end)
    end
    local function Save()
        local candidate = {enabled=draft.enabled, runwayEnabled=draft.runwayEnabled}
        for index, item in ipairs(definitions) do
            local value = tonumber(fields[item[1]]:GetText())
            if not value or value ~= value or value == math.huge or value == -math.huge or value % 1 ~= 0 or value < item[3] or value > item[4] then
                ErrorAt(index, item[2] .. " needs a whole number " .. item[3] .. "-" .. item[4] .. "."); return
            end
            candidate[item[1]] = value
        end
        if candidate.readinessPercent < candidate.reservePercent + 10 then
            ErrorAt(2, "Next-fight target is too low.\nUse at least " .. (candidate.reservePercent + 10) .. ", or lower reserve."); return
        end
        local ok = NS.SetAlertSettings(candidate)
        if not ok then ErrorAt(1, "Settings could not be saved. See Diagnostics."); return end
        saved, draft = NS.GetAlertSettings(), NS.GetAlertSettings()
        restoring = true
        for _, item in ipairs(definitions) do fields[item[1]]:SetText(tostring(saved[item[1]])) end
        restoring = false; ToggleLabels(); alerts.message:SetText("Saved")
        NS.RefreshUI()
    end
    local function Restore(index)
        local key = definitions[index][1]
        fields[key]:SetText(tostring(saved[key])); DirtyText()
    end
    alerts.ClearFocus = NS.UIPresentation.BindThresholdKeys(ordered, {save=Save, restoreField=Restore})
    local apply = CreateNativeButton(alerts, "Save alerts", 164, 26, true)
    apply:SetPoint("BOTTOMLEFT", mainFrame, "BOTTOMLEFT", 14, 12)
    GuardedScript(apply, "OnClick", Save)
    alerts.apply = apply
    mainFrame.alerts = alerts
    alerts:HookScript("OnHide", function() NS.RuntimeGuard.Run("ui-render", alerts.ClearFocus) end)
    mainFrame:HookScript("OnHide", function() NS.RuntimeGuard.Run("ui-render", alerts.ClearFocus) end)
    return alerts
end

local function BuildMainFrame()
    local mainFrame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    mainFrame:Hide()
    mainFrame:SetPoint(ForeverPulseDB.point, UIParent, ForeverPulseDB.relativePoint, ForeverPulseDB.xOfs, ForeverPulseDB.yOfs)
    mainFrame:SetFrameStrata("MEDIUM")
    mainFrame:EnableMouse(true)
    mainFrame:SetMovable(true)
    mainFrame:RegisterForDrag("LeftButton")
    GuardedScript(mainFrame, "OnDragStart", mainFrame.StartMoving)
    GuardedScript(mainFrame, "OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, xOfs, yOfs = self:GetPoint()
        ForeverPulseDB.point = point
        ForeverPulseDB.relativePoint = relPoint
        ForeverPulseDB.xOfs = xOfs
        ForeverPulseDB.yOfs = yOfs
    end)
    ApplyNativeBackdrop(mainFrame)
    EnableResize(mainFrame, 560, 390, "width", "height", function()
        if mainFrame.Layout then mainFrame.Layout() end
    end)
    -- Escape registration occurs only after the complete frame is published.

    -- Top Header Bar
    local header = CreateFrame("Frame", nil, mainFrame, "BackdropTemplate")
    header:SetPoint("TOPLEFT", 12, -8)
    header:SetPoint("TOPRIGHT", -12, -8)
    header:SetHeight(30)

    local brand = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    brand:SetPoint("LEFT", 10, 0)
    brand:SetText("ForeverPulse")
    brand:SetTextColor(unpack(Native.heading))
    brand:SetWordWrap(false)
    brand:SetMaxLines(1)

    local statusText = header:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    statusText:SetPoint("LEFT", brand, "RIGHT", 12, 0)
    mainFrame.statusText = statusText

    local closeBtn = CreateNativeClose(header)
    closeBtn:SetPoint("RIGHT", -5, 0)
    GuardedScript(closeBtn, "OnClick", function() mainFrame:Hide() end)
    statusText:SetPoint("RIGHT", closeBtn, "LEFT", -8, 0)
    statusText:SetWordWrap(false)
    statusText:SetMaxLines(1)
    statusText:SetJustifyH("RIGHT")

    -- Session Meta Subheader
    local metaBar = CreateFrame("Frame", nil, mainFrame, "BackdropTemplate")
    metaBar:SetPoint("TOPLEFT", 10, -72)
    metaBar:SetPoint("TOPRIGHT", -10, -72)
    metaBar:SetHeight(24)

    local metaText = metaBar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    metaText:SetPoint("LEFT", 8, 0)
    metaText:SetPoint("RIGHT", metaBar, "RIGHT", -8, 0)
    metaText:SetWordWrap(true)
    metaText:SetMaxLines(2)
    metaText:SetTextColor(unpack(Native.body))
    mainFrame.metaText = metaText
    mainFrame.metaBar = metaBar

    local resourceSummary = Text(mainFrame, "Resources unavailable", 10, -126, 530, 2)
    local costExplanation = Text(mainFrame, "Spell cost is not measured mana spent. See Help.", 10, -172, 530, 1)
    mainFrame.resourceSummary = resourceSummary
    mainFrame.costExplanation = costExplanation

    -- Table Header
    local tblHeader = CreateFrame("Frame", nil, mainFrame, "BackdropTemplate")
    tblHeader:SetPoint("TOPLEFT", 10, -130)
    tblHeader:SetPoint("TOPRIGHT", -10, -130)
    tblHeader:SetHeight(22)

    local hSpell = tblHeader:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hSpell:SetPoint("LEFT", 8, 0)
    hSpell:SetText("Spell")
    hSpell:SetTextColor(unpack(Native.heading))

    local hCasts = tblHeader:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hCasts:SetPoint("RIGHT", -185, 0)
    hCasts:SetText("Casts")
    hCasts:SetTextColor(unpack(Native.heading))

    local hCost = tblHeader:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hCost:SetPoint("RIGHT", -125, 0)
    hCost:SetText("Known cost")
    hCost:SetTextColor(unpack(Native.heading))

    -- Spell Rows Container
    local listFrame = CreateFrame("Frame", nil, mainFrame, "BackdropTemplate")
    listFrame:SetPoint("TOPLEFT", 10, -153)
    listFrame:SetPoint("BOTTOMRIGHT", -10, 42)

    mainFrame.rows = {}
    for i = 1, 20 do
        local row = CreateFrame("Frame", nil, listFrame)
        row:SetPoint("TOPLEFT", 4, -4 - ((i - 1) * 23))
        row:SetPoint("TOPRIGHT", -4, -4 - ((i - 1) * 23))
        row:SetHeight(21)

        row.spell = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.spell:SetPoint("LEFT", 6, 0)
        row.spell:SetWidth(200)
        row.spell:SetJustifyH("LEFT")
        row.spell:SetWordWrap(true)
        row.spell:SetMaxLines(2)
        row.spell:SetTextColor(unpack(Native.body))

        row.casts = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.casts:SetPoint("RIGHT", -180, 0)
        row.casts:SetTextColor(unpack(Native.body))

        row.cost = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.cost:SetPoint("RIGHT", -120, 0)
        row.cost:SetTextColor(unpack(Native.muted))

        row:Hide()
        mainFrame.rows[i] = row
    end

    local emptyHint = listFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    emptyHint:SetPoint("CENTER")
    emptyHint:SetText("No saved fights yet. Enter solo combat to record casts.")
    emptyHint:SetWordWrap(true)
    emptyHint:SetMaxLines(3)
    emptyHint:SetTextColor(unpack(Native.muted))
    mainFrame.emptyHint = emptyHint
    mainFrame.listFrame = listFrame
    mainFrame.tableHeader = tblHeader

    local btnSpellPrev = CreateNativeButton(mainFrame, "< Spells", 92, 26, false)
    btnSpellPrev:SetPoint("BOTTOMLEFT", 10, 82)
    GuardedScript(btnSpellPrev, "OnClick", function()
        spellPage = math.max(1, spellPage - 1)
        NS.RefreshUI()
    end)
    local btnSpellNext = CreateNativeButton(mainFrame, "Spells >", 92, 26, false)
    btnSpellNext:SetPoint("BOTTOMRIGHT", -10, 82)
    GuardedScript(btnSpellNext, "OnClick", function()
        spellPage = spellPage + 1
        NS.RefreshUI()
    end)
    local spellRange = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    spellRange:SetPoint("LEFT", btnSpellPrev, "RIGHT", 8, 0)
    spellRange:SetPoint("RIGHT", btnSpellNext, "LEFT", -8, 0)
    spellRange:SetJustifyH("CENTER")
    mainFrame.btnSpellPrev = btnSpellPrev
    mainFrame.btnSpellNext = btnSpellNext
    mainFrame.spellRange = spellRange

    -- Footer Bar
    local btnPrev = CreateNativeButton(mainFrame, "Older", 84, 26, false)
    btnPrev:SetPoint("BOTTOMLEFT", 14, 12)
    GuardedScript(btnPrev, "OnClick", function()
        if selectedIndex < NS.GetSessionCount() then
            selectedIndex = selectedIndex + 1
            NS.RefreshUI()
        end
    end)

    local btnNext = CreateNativeButton(mainFrame, "Newer", 84, 26, false)
    btnNext:SetPoint("LEFT", btnPrev, "RIGHT", 4, 0)
    GuardedScript(btnNext, "OnClick", function()
        if selectedIndex > 1 then
            selectedIndex = selectedIndex - 1
            NS.RefreshUI()
        end
    end)

    local btnAuto = CreateNativeButton(mainFrame, "Auto: ON", 100, 26, false)
    btnAuto:SetPoint("LEFT", btnNext, "RIGHT", 8, 0)
    GuardedScript(btnAuto, "OnClick", function()
        ForeverPulseDB.autoShowAfterCombat = not ForeverPulseDB.autoShowAfterCombat
        NS.RefreshUI()
    end)
    mainFrame.btnAuto = btnAuto
    mainFrame.historyControls = {btnPrev, btnNext, btnAuto}

    local fontLabel = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fontLabel:SetPoint("BOTTOMLEFT", mainFrame, "BOTTOM", -104, 46)
    fontLabel:SetText("Font")
    fontLabel:SetTextColor(unpack(Native.muted))
    fontLabel:SetWidth(56)
    fontLabel:SetHeight(26)
    fontLabel:SetWordWrap(false)
    fontLabel:SetMaxLines(1)

    local fontSlider = CreateFrame("Slider", nil, mainFrame, "UISliderTemplate")
    fontSlider:SetPoint("LEFT", fontLabel, "RIGHT", 2, 0)
    fontSlider:SetSize(104, 18)
    fontSlider:SetOrientation("HORIZONTAL")
    fontSlider:SetMinMaxValues(10, 18)
    fontSlider:SetValueStep(1)
    fontSlider:SetObeyStepOnDrag(true)
    local fontValue = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fontValue:SetPoint("LEFT", fontSlider, "RIGHT", 4, 0)
    fontValue:SetWidth(40)
    fontValue:SetHeight(26)
    fontValue:SetWordWrap(false)
    fontValue:SetMaxLines(1)
    fontValue:SetJustifyH("LEFT")
    fontValue:SetTextColor(unpack(Native.body))
    GuardedScript(fontSlider, "OnValueChanged", function(self, value)
        local stepped = math.floor(value + 0.5)
        if stepped ~= value then
            self:SetValue(stepped)
            return
        end
        spellPage = 1
        fontSize = stepped
        ForeverPulseDB.fontSize = stepped
        fontValue:SetText(tostring(stepped))
        ApplyFontScale(mainFrame, fontSize / 12)
        if exportFrame then ApplyFontScale(exportFrame, fontSize / 12) end
        if mainFrame.Layout then mainFrame.Layout() end
        NS.RefreshUI()
        if exportFrame and exportFrame:IsShown() then
            exportFrame.Layout()
            exportFrame.Populate()
        end
    end)
    mainFrame.fontSlider = fontSlider

    local btnClear = CreateNativeButton(mainFrame, "Clear", 62, 26, false)
    btnClear:SetPoint("RIGHT", -174, 0)
    btnClear:SetPoint("BOTTOM", btnPrev, "BOTTOM", 0, 0)
    GuardedScript(btnClear, "OnClick", function() NS.ClearHistory() end)

    local btnExport = CreateNativeButton(mainFrame, "Copy / Export", 156, 26, true)
    btnExport:SetPoint("BOTTOMRIGHT", -14, 12)
    GuardedScript(btnExport, "OnClick", function()
        NS.ShowExportModal()
    end)

    mainFrame.historyControls[#mainFrame.historyControls + 1] = btnClear
    local tabs = {}
    for i, item in ipairs({{"analysis", "Overview"}, {"spells", "Spells"}, {"alerts", "Alerts"}}) do
        local key = item[1]
        local button = CreateNativeButton(mainFrame, item[2], 134, 28, false)
        button:SetPoint("TOPLEFT", 14 + (i - 1) * 140, -42)
        GuardedScript(button, "OnClick", function()
            if mainFrame.alerts and mainFrame.alerts.ClearFocus then mainFrame.alerts.ClearFocus() end
            selectedView = key; NS.RefreshUI()
        end)
        tabs[key] = button
    end
    mainFrame.tabs = tabs
    local analysis = BuildOverview(mainFrame)
    local alertStrip = Text(mainFrame, "", 10, -mainFrame:GetHeight() + 108, 530, 1)
    mainFrame.alertStrip = alertStrip
    local alerts = BuildAlerts(mainFrame)
    local offline = CreateNativeButton(mainFrame, "Offline Review", 164, 26, false)
    offline:SetPoint("BOTTOMLEFT", 14, 12)
    GuardedScript(offline, "OnClick", function() exportMode = "offline"; NS.ShowExportModal() end)
    local diagnostics = CreateNativeButton(mainFrame, "Diagnostics", 142, 26, false)
    diagnostics:SetPoint("LEFT", offline, "RIGHT", 8, 0)
    GuardedScript(diagnostics, "OnClick", function() exportMode = "diagnostics"; NS.ShowExportModal() end)
    local help = CreateNativeButton(mainFrame, "Help", 84, 26, false)
    help:SetPoint("BOTTOMRIGHT", -10, 46)
    GuardedScript(help, "OnClick", function() exportMode = "help"; NS.ShowExportModal() end)
    mainFrame.help = help
    mainFrame.offlineReview = offline
    mainFrame.localControls = {offline, diagnostics}
    mainFrame.spellControls = {metaBar, resourceSummary, costExplanation, tblHeader, listFrame, btnSpellPrev, btnSpellNext, spellRange}

    mainFrame.Layout = function()
        brand:SetWidth(math.ceil(brand:GetUnboundedStringWidth()) + 4)
        LayoutSpellColumns(tblHeader, hSpell, hCasts, hCost)
        local metaHeight = math.max(30, math.ceil(fontSize * 2.6))
        metaBar:SetHeight(metaHeight)
        local resourceTop = -(72 + metaHeight + 7)
        resourceSummary:ClearAllPoints(); resourceSummary:SetPoint("TOPLEFT", 10, resourceTop)
        resourceSummary:SetWidth(mainFrame:GetWidth() - 20)
        costExplanation:ClearAllPoints(); costExplanation:SetPoint("TOPLEFT", 10, resourceTop - math.ceil(fontSize * 2.5))
        costExplanation:SetWidth(mainFrame:GetWidth() - 20)
        local headerTop = resourceTop - math.ceil(fontSize * 4.3)
        local headerHeight = math.max(24, fontSize * 1.5)
        tblHeader:SetHeight(headerHeight)
        tblHeader:ClearAllPoints()
        tblHeader:SetPoint("TOPLEFT", 10, headerTop)
        tblHeader:SetPoint("TOPRIGHT", -10, headerTop)
        listFrame:ClearAllPoints()
        listFrame:SetPoint("TOPLEFT", 10, headerTop - headerHeight - 1)
        listFrame:SetPoint("BOTTOMRIGHT", -10, 116)

        local rowHeight = math.max(24, math.floor(fontSize * 2.2 + 0.5))
        for i, row in ipairs(mainFrame.rows) do
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 4, -4 - ((i - 1) * rowHeight))
            row:SetPoint("TOPRIGHT", -4, -4 - ((i - 1) * rowHeight))
            row:SetHeight(rowHeight)
            LayoutSpellColumns(row, row.spell, row.casts, row.cost)
        end
        mainFrame.visibleRows = math.min(#mainFrame.rows, math.max(1, math.floor((listFrame:GetHeight() - 8) / rowHeight)))
        local bodyWidth = mainFrame:GetWidth() - 20
        local half = (bodyWidth - 16) / 2
        analysis.heading:SetWidth(bodyWidth)
        analysis.cadence:SetWidth(bodyWidth)
        analysis.intervals:SetWidth(bodyWidth)
        analysis.pace:SetWidth(half)
        analysis.recovery:ClearAllPoints()
        analysis.recovery:SetPoint("TOPLEFT", half + 16, -82)
        analysis.recovery:SetWidth(half)
        analysis.pacing:SetWidth(bodyWidth)
        analysis.quality:SetWidth(bodyWidth)
        alertStrip:ClearAllPoints()
        alertStrip:SetPoint("BOTTOMLEFT", 10, 82)
        alertStrip:SetWidth(bodyWidth)
        emptyHint:SetWidth(math.max(120, listFrame:GetWidth() - 32))
        emptyHint:SetHeight(math.max(52, fontSize * 5))
        if NS.RefreshUI then NS.RefreshUI() end
    end

    fontSize = math.max(10, math.min(18, tonumber(ForeverPulseDB.fontSize) or 12))
    ForeverPulseDB.fontSize = fontSize
    ApplyFontScale(mainFrame, fontSize / 12)
    fontSlider:SetValue(fontSize)
    fontValue:SetText(tostring(fontSize))
    mainFrame.Layout()
    mainFrame:Hide()
    return mainFrame
end

function NS.InitUI()
    return NS.RuntimeGuard.Run("ui-init", function()
        if mainFrame then return end
        local candidate = BuildMainFrame()
        mainFrame = candidate
        _G.ForeverPulseMainFrame = candidate
        table.insert(UISpecialFrames, "ForeverPulseMainFrame")
        NS.RefreshUI()
    end)
end

local function RefreshUI()
    if not mainFrame then return end

    local statusLabel, statusColor = NS.GetTrackerStatus()
    mainFrame.statusText:SetText(statusLabel)
    mainFrame.statusText:SetTextColor(unpack(statusColor))

    mainFrame.btnAuto:SetText("Auto: " .. (ForeverPulseDB.autoShowAfterCombat and "ON" or "OFF"))

    for key, tab in pairs(mainFrame.tabs) do
        local label = key == "analysis" and "Overview" or (key == "spells" and "Spells" or "Alerts")
        tab:SetText(key == selectedView and ("[" .. label .. "]") or label)
        tab:SetButtonState(key == selectedView and "PUSHED" or "NORMAL", key == selectedView)
    end
    local isSpells = selectedView == "spells"
    for _, frame in ipairs(mainFrame.spellControls) do if isSpells then frame:Show() else frame:Hide() end end
    for _, frame in ipairs(mainFrame.historyControls) do if isSpells then frame:Show() else frame:Hide() end end
    for _, frame in ipairs(mainFrame.localControls) do if isSpells then frame:Hide() else frame:Show() end end
    if selectedView == "alerts" then mainFrame.offlineReview:Hide() end
    if selectedView == "analysis" then mainFrame.analysis:Show() else mainFrame.analysis:Hide() end
    if selectedView == "alerts" then mainFrame.alerts:Show() else mainFrame.alerts:Hide() end
    mainFrame.alertStrip:SetText("")
    if not isSpells then
        local snapshot = NS.GetAnalysisSnapshot()
        local states = {learning="Learning",ready="Ready",paused="Paused",unavailable="Unavailable"}
        local function Forecast(title, value, target)
            local blocked = snapshot.state == "paused" or snapshot.state == "unavailable"
            local state = states[blocked and snapshot.state or value.state] or "Unavailable"
            local range = not blocked and value.state == "ready" and value.secondsLow and value.secondsHigh and
                string.format("%.0f-%.0f sec", value.secondsLow, value.secondsHigh) or "Time unavailable"
            local detail = blocked and "Mana is unavailable" or
                (value.state == "ready" and string.format("%d%% | %d samples / %.0fs", target, value.sampleCount or 0, value.windowSeconds or 0) or "Need more readable observations")
            return string.format("%s\n%s\n%s", title, range, detail)
        end
        mainFrame.analysis.pace:SetText(Forecast("Mana reserve", snapshot.pace, snapshot.reservePercent))
        mainFrame.analysis.recovery:SetText(Forecast("Next-fight target", snapshot.recovery, snapshot.readinessPercent))
        local cadence = snapshot.cadence
        local heading, explanation = NS.UIPresentation.StatusText(snapshot)
        mainFrame.analysis.heading:SetText(heading)
        local function Metric(value, unit)
            return value ~= nil and string.format("%.1f%s", value, unit or "") or "Unavailable"
        end
        if not cadence.sessionId then
            mainFrame.analysis.cadence:SetText("")
            mainFrame.analysis.intervals:SetText(explanation)
        else
            mainFrame.analysis.cadence:SetText(explanation)
            mainFrame.analysis.intervals:SetText(string.format("%d intervals%s | median %s | longest %s", cadence.intervalCount,
                cadence.partial and " (partial)" or "", Metric(cadence.medianInterval, "s"), Metric(cadence.longestInterval, "s")))
        end
        local pacing = snapshot.pacing
        if snapshot.state == "paused" or snapshot.state == "unavailable" then
            mainFrame.analysis.pacing:SetText("Resource alerts stay quiet while mana is unknown.")
        else
            mainFrame.analysis.pacing:SetText(string.format("Paid/min %s | FSR-free %s | Near reset %s",
                Metric(pacing.castsPerMinute), Metric(pacing.fsrFreeSeconds, "s"), tostring(pacing.nearResetGaps or 0)))
        end
        mainFrame.analysis.quality:SetText(string.format("As of %s | %s", Metric(snapshot.asOf,"s"),
            (snapshot.state == "paused" or snapshot.state == "unavailable") and "Resource alerts silent" or "Mana ranges conditional"))
        if snapshot.state ~= "paused" and snapshot.state ~= "unavailable" then
            local labels = {}
            for _, alert in ipairs(snapshot.alerts or {}) do labels[#labels + 1] = alert.text end
            mainFrame.alertStrip:SetText(table.concat(labels, " | "))
        end
        return
    end
    local session, isLive = NS.GetDisplayedSession()
    local sessionKey = session and (session.id or session) or nil
    if sessionKey ~= displayedSession then spellPage = 1; displayedSession = sessionKey end
    if not session then
        spellPage = 1
        mainFrame.spellRange:SetText("Spells 0 of 0")
        mainFrame.btnSpellPrev:SetEnabled(false)
        mainFrame.btnSpellNext:SetEnabled(false)
        mainFrame.metaText:SetText("No recorded solo sessions yet.")
        mainFrame.resourceSummary:SetText("No resource observations yet.")
        for _, row in ipairs(mainFrame.rows) do row:Hide() end
        mainFrame.emptyHint:Show()
        return
    end

    mainFrame.emptyHint:Hide()
    local totalCount = NS.GetSessionCount()
    local badge = isLive and "[LIVE]" or string.format("[%d/%d]", math.min(selectedIndex, math.max(1, totalCount)), math.max(1, totalCount))

    local cadence = NS.Analytics.SummarizeCadence(session)
    local function Metric(value, unit)
        return value ~= nil and string.format("%.1f%s", value, unit or "") or "N/A"
    end
    local capture = session.capture or {casts="legacy",costs="legacy",mana="legacy",fsr="legacy"}
    local qualifier = cadence.partial and " (partial)" or ""
    mainFrame.metaText:SetText(string.format("%s %s | %.1fs | %d casts %s/min\n%d intervals | median %s | longest %s%s",
        isLive and "This fight" or "Selected fight", badge, cadence.duration, cadence.castCount,
        Metric(cadence.castsPerMinute), cadence.intervalCount, Metric(cadence.medianInterval,"s"), Metric(cadence.longestInterval,"s"), qualifier))
    local presentation = NS.UIPresentation
    local costTotal = session.knownSpellCostTotal ~= nil and
        ((capture.costs == "complete" and "" or ">=") .. string.format("%.0f",session.knownSpellCostTotal)) or "Unavailable"
    if capture.mana == "legacy" or capture.fsr == "legacy" then
        mainFrame.resourceSummary:SetText("Older record: resource coverage was not recorded.\nKnown cost total: " .. costTotal)
    else
        local manaText = "Mana Unavailable"
        if capture.mana == "complete" or capture.mana == "partial" then
            manaText = string.format("Mana +%s / -%s%s", Metric(session.manaGained), Metric(session.manaSpent),
                capture.mana == "partial" and " (observed only)" or "")
        end
        mainFrame.resourceSummary:SetText(string.format("%s\nFSR %s | Known cost total %s", manaText,
            presentation.ResourceText(session.fsrSeconds,capture.fsr,"s"), costTotal))
    end

    local sorted = {}
    for _, sp in pairs(session.spells or {}) do
        table.insert(sorted, sp)
    end
    table.sort(sorted, function(a, b)
        if a.casts ~= b.casts then return a.casts > b.casts end
        return a.label < b.label
    end)

    local pageSize = mainFrame.visibleRows or #mainFrame.rows
    local pages = math.max(1, math.ceil(#sorted / pageSize))
    spellPage = math.max(1, math.min(spellPage, pages))
    local offset = (spellPage - 1) * pageSize
    mainFrame.spellRange:SetText(#sorted == 0 and "Spells 0 of 0" or
        string.format("Spells %d-%d of %d", offset + 1, math.min(offset + pageSize, #sorted), #sorted))
    mainFrame.btnSpellPrev:SetEnabled(spellPage > 1)
    mainFrame.btnSpellNext:SetEnabled(spellPage < pages)
    for i, row in ipairs(mainFrame.rows) do
        local sp = sorted[offset + i]
        if sp and i <= (mainFrame.visibleRows or #mainFrame.rows) then
            row.spell:SetText(sp.label)
            row.casts:SetText(tostring(sp.casts))
            local declared = sp.declaredCostTotal
            row.cost:SetText(declared ~= nil and
                ((sp.costKnown and "" or ">=") .. string.format("%.0f",declared)) or "Unavailable")
            row:Show()
        else
            row:Hide()
        end
    end
end

function NS.RefreshUI()
    local ok, reason = NS.RuntimeGuard.Run("ui-render", RefreshUI)
    if not ok and mainFrame then
        NS.RuntimeGuard.Run("ui-render", function() mainFrame.alertStrip:SetText(""); mainFrame.statusText:SetText("UI unavailable; see diagnostics") end)
    end
    return ok, reason
end

function NS.ShowUI(index)
    if index then selectedIndex = index; selectedView = "spells" end
    if mainFrame then
        mainFrame:Show()
        NS.RefreshUI()
    end
end

function NS.HideUI()
    if mainFrame then
        mainFrame:Hide()
    end
end

function NS.ResetSessionSelection()
    spellPage = 1
    selectedIndex = 1
end

function NS.ToggleUI()
    if not mainFrame then return end
    if mainFrame:IsShown() then
        mainFrame:Hide()
    else
        selectedIndex = 1
        mainFrame:Show()
        NS.RefreshUI()
    end
end
local ShowUI, HideUI, ToggleUI = NS.ShowUI, NS.HideUI, NS.ToggleUI
function NS.ShowExportModal() return NS.RuntimeGuard.Run("ui-export", ShowExportModal) end
function NS.ShowUI(...) return NS.RuntimeGuard.Run("ui-show", ShowUI, ...) end
function NS.HideUI(...) return NS.RuntimeGuard.Run("ui-show", HideUI, ...) end
function NS.ToggleUI(...) return NS.RuntimeGuard.Run("ui-show", ToggleUI, ...) end
