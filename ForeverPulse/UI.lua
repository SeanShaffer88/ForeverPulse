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
    text:SetTextColor(unpack(NS.Colors.textPrimary))
    text:SetText(value)
    return text
end

local function ApplyFontScale(frame, scale)
    if not frame then return end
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
            if region.GetObjectType and region:GetObjectType() == "FontString" then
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
            pixel:SetColorTexture(unpack(NS.Colors.textMuted))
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

local function ApplyGruvboxBackdrop(frame, bgColor, borderColor)
    if not frame.SetBackdrop then
        Mixin(frame, BackdropTemplateMixin)
    end
    frame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        tile = false,
        edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    frame:SetBackdropColor(unpack(bgColor or NS.Colors.bgPrimary))
    frame:SetBackdropBorderColor(unpack(borderColor or NS.Colors.border))
end

local function CreateStyledButton(parent, text, width, height, isCrimson)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width, height)
    local baseBg = isCrimson and NS.Colors.crimson or NS.Colors.bgSecondary
    local border = isCrimson and NS.Colors.crimsonHi or NS.Colors.border
    ApplyGruvboxBackdrop(btn, baseBg, border)

    local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("CENTER")
    label:SetWidth(math.max(24, width - 8))
    label:SetWordWrap(false)
    label:SetMaxLines(1)
    label:SetText(text)
    label:SetTextColor(unpack(NS.Colors.textPrimary))
    btn.label = label

    GuardedScript(btn, "OnEnter", function(self)
        if isCrimson then
            self:SetBackdropColor(unpack(NS.Colors.crimsonHi))
        else
            self:SetBackdropColor(unpack(NS.Colors.bgTertiary))
            self:SetBackdropBorderColor(unpack(NS.Colors.crimson))
        end
    end)
    GuardedScript(btn, "OnLeave", function(self)
        self:SetBackdropColor(unpack(baseBg))
        self:SetBackdropBorderColor(unpack(border))
    end)
    return btn
end

local function CreateKPICard(parent, title, width)
    local card = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    card:SetSize(width, 54)
    ApplyGruvboxBackdrop(card, NS.Colors.bgSecondary, NS.Colors.border)

    local accent = card:CreateTexture(nil, "ARTWORK")
    accent:SetPoint("TOPLEFT", 1, -1)
    accent:SetPoint("TOPRIGHT", -1, -1)
    accent:SetHeight(2)
    accent:SetColorTexture(unpack(NS.Colors.crimson))

    local titleFS = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    titleFS:SetPoint("TOPLEFT", 8, -7)
    titleFS:SetWidth(width - 16)
    titleFS:SetWordWrap(false)
    titleFS:SetMaxLines(1)
    titleFS:SetText(title)
    titleFS:SetTextColor(unpack(NS.Colors.textMuted))
    card.titleText = titleFS

    local valFS = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightMedium")
    valFS:SetPoint("BOTTOMLEFT", 8, 8)
    valFS:SetWidth(width - 16)
    valFS:SetWordWrap(false)
    valFS:SetMaxLines(1)
    valFS:SetText("--")
    valFS:SetTextColor(unpack(NS.Colors.textPrimary))

    card.valueText = valFS
    return card
end

local function LayoutSpellColumns(frame, spell, casts, spent, output, efficiency)
    -- Share the same fixed numeric columns between table headings and every row.
    local right = 8
    for _, column in ipairs({ { efficiency, 54 }, { output, 90 }, { spent, 74 }, { casts, 54 } }) do
        local text, width = column[1], column[2]
        text:ClearAllPoints()
        text:SetPoint("RIGHT", frame, "RIGHT", -right, 0)
        text:SetWidth(width)
        text:SetJustifyH("RIGHT")
        text:SetWordWrap(false)
        text:SetMaxLines(1)
        right = right + width + 6
    end
    spell:ClearAllPoints()
    spell:SetPoint("LEFT", frame, "LEFT", 8, 0)
    spell:SetWidth(math.max(80, frame:GetWidth() - right - 16))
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
    ApplyGruvboxBackdrop(exportFrame, NS.Colors.bgPrimary, NS.Colors.crimson)

    local header = CreateFrame("Frame", nil, exportFrame, "BackdropTemplate")
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(28)
    ApplyGruvboxBackdrop(header, NS.Colors.bgSecondary, NS.Colors.border)

    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("LEFT", 10, 0)
    title:SetPoint("RIGHT", header, "RIGHT", -38, 0)
    title:SetWordWrap(false)
    title:SetMaxLines(1)
    title:SetText("ForeverPulse — Session Export (Ctrl+C)")
    title:SetTextColor(unpack(NS.Colors.textPrimary))

    local closeBtn = CreateStyledButton(header, "X", 24, 20, true)
    closeBtn:SetPoint("RIGHT", -4, 0)
    GuardedScript(closeBtn, "OnClick", function() exportFrame:Hide() end)

    local btnPlain = CreateStyledButton(exportFrame, "Plain Text", 105, 24, false)
    btnPlain:SetPoint("TOPLEFT", 10, -36)
    local btnMd = CreateStyledButton(exportFrame, "Markdown", 105, 24, false)
    btnMd:SetPoint("LEFT", btnPlain, "RIGHT", 6, 0)
    local btnCsv = CreateStyledButton(exportFrame, "CSV", 76, 24, false)
    btnCsv:SetPoint("LEFT", btnMd, "RIGHT", 6, 0)

    local btnJson = CreateStyledButton(exportFrame, "JSON", 76, 24, false)
    btnJson:SetPoint("LEFT", btnCsv, "RIGHT", 6, 0)
    exportFrame.jsonButton = btnJson
    local scroll = CreateFrame("ScrollFrame", nil, exportFrame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -66)
    scroll:SetPoint("BOTTOMRIGHT", -30, 12)

    local editBox = CreateFrame("EditBox", nil, scroll)
    editBox:SetMultiLine(true)
    editBox:SetFontObject("ChatFontNormal")
    editBox:SetWidth(520)
    editBox:SetHeight(300)
    editBox:SetAutoFocus(false)
    editBox:SetTextColor(unpack(NS.Colors.textPrimary))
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
        if exportMode == "offline" then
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
    ApplyGruvboxBackdrop(mainFrame, NS.Colors.bgPrimary, NS.Colors.border)
    EnableResize(mainFrame, 560, 390, "width", "height", function()
        if mainFrame.Layout then mainFrame.Layout() end
    end)
    -- Escape registration occurs only after the complete frame is published.

    -- Top Header Bar
    local header = CreateFrame("Frame", nil, mainFrame, "BackdropTemplate")
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(30)
    ApplyGruvboxBackdrop(header, NS.Colors.bgSecondary, NS.Colors.border)

    local brand = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    brand:SetPoint("LEFT", 10, 0)
    brand:SetText("|cffcc241dFOREVER|r|cffebdbb2PULSE|r")
    brand:SetWordWrap(false)
    brand:SetMaxLines(1)

    local statusText = header:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    statusText:SetPoint("LEFT", brand, "RIGHT", 12, 0)
    mainFrame.statusText = statusText

    local closeBtn = CreateStyledButton(header, "X", 24, 20, true)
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
    ApplyGruvboxBackdrop(metaBar, NS.Colors.bgTertiary, NS.Colors.border)

    local metaText = metaBar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    metaText:SetPoint("LEFT", 8, 0)
    metaText:SetPoint("RIGHT", metaBar, "RIGHT", -8, 0)
    metaText:SetWordWrap(true)
    metaText:SetMaxLines(2)
    metaText:SetTextColor(unpack(NS.Colors.textPrimary))
    mainFrame.metaText = metaText
    mainFrame.metaBar = metaBar

    -- 4 KPI Cards Row
    local cardWidth = 130
    local gap = 6
    local kpiGain = CreateKPICard(mainFrame, "Gain/min", cardWidth)
    kpiGain:SetPoint("TOPLEFT", 10, -68)

    local kpiNet = CreateKPICard(mainFrame, "Net/min", cardWidth)
    kpiNet:SetPoint("LEFT", kpiGain, "RIGHT", gap, 0)

    local kpiFSR = CreateKPICard(mainFrame, "FSR", cardWidth)
    kpiFSR:SetPoint("LEFT", kpiNet, "RIGHT", gap, 0)

    local kpiWand = CreateKPICard(mainFrame, "Wand", cardWidth)
    kpiWand:SetPoint("LEFT", kpiFSR, "RIGHT", gap, 0)

    mainFrame.kpiGain = kpiGain
    mainFrame.kpiNet = kpiNet
    mainFrame.kpiFSR = kpiFSR
    mainFrame.kpiWand = kpiWand

    -- Table Header
    local tblHeader = CreateFrame("Frame", nil, mainFrame, "BackdropTemplate")
    tblHeader:SetPoint("TOPLEFT", 10, -130)
    tblHeader:SetPoint("TOPRIGHT", -10, -130)
    tblHeader:SetHeight(22)
    ApplyGruvboxBackdrop(tblHeader, NS.Colors.bgSecondary, NS.Colors.border)

    local hSpell = tblHeader:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hSpell:SetPoint("LEFT", 8, 0)
    hSpell:SetText("Spell & Rank")
    hSpell:SetTextColor(unpack(NS.Colors.textMuted))

    local hCasts = tblHeader:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hCasts:SetPoint("RIGHT", -185, 0)
    hCasts:SetText("Casts")
    hCasts:SetTextColor(unpack(NS.Colors.textMuted))

    local hCost = tblHeader:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hCost:SetPoint("RIGHT", -125, 0)
    hCost:SetText("Spent")
    hCost:SetTextColor(unpack(NS.Colors.textMuted))

    local hOut = tblHeader:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hOut:SetPoint("RIGHT", -65, 0)
    hOut:SetText("Output")
    hOut:SetTextColor(unpack(NS.Colors.textMuted))

    local hEff = tblHeader:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hEff:SetPoint("RIGHT", -8, 0)
    hEff:SetText("O/M")
    hEff:SetTextColor(unpack(NS.Colors.textMuted))

    -- Spell Rows Container
    local listFrame = CreateFrame("Frame", nil, mainFrame, "BackdropTemplate")
    listFrame:SetPoint("TOPLEFT", 10, -153)
    listFrame:SetPoint("BOTTOMRIGHT", -10, 42)
    ApplyGruvboxBackdrop(listFrame, NS.Colors.bgSecondary, NS.Colors.border)

    mainFrame.rows = {}
    for i = 1, 20 do
        local row = CreateFrame("Frame", nil, listFrame)
        row:SetPoint("TOPLEFT", 4, -4 - ((i - 1) * 23))
        row:SetPoint("TOPRIGHT", -4, -4 - ((i - 1) * 23))
        row:SetHeight(21)

        local bg = row:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.14, 0.14, 0.14, (i % 2 == 0) and 0.6 or 0.2)

        row.spell = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.spell:SetPoint("LEFT", 6, 0)
        row.spell:SetWidth(200)
        row.spell:SetJustifyH("LEFT")
        row.spell:SetWordWrap(true)
        row.spell:SetMaxLines(2)
        row.spell:SetTextColor(unpack(NS.Colors.textPrimary))

        row.casts = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.casts:SetPoint("RIGHT", -180, 0)
        row.casts:SetTextColor(unpack(NS.Colors.textPrimary))

        row.cost = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.cost:SetPoint("RIGHT", -120, 0)
        row.cost:SetTextColor(unpack(NS.Colors.textMuted))

        row.out = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.out:SetPoint("RIGHT", -60, 0)
        row.out:SetTextColor(unpack(NS.Colors.textPrimary))

        row.eff = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.eff:SetPoint("RIGHT", -6, 0)
        row.eff:SetTextColor(unpack(NS.Colors.green))

        row:Hide()
        mainFrame.rows[i] = row
    end

    local emptyHint = listFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    emptyHint:SetPoint("CENTER")
    emptyHint:SetText("Enter solo combat to track mana and casts. This client blocks damage-log access.")
    emptyHint:SetWordWrap(true)
    emptyHint:SetMaxLines(3)
    emptyHint:SetTextColor(unpack(NS.Colors.textMuted))
    mainFrame.emptyHint = emptyHint
    mainFrame.listFrame = listFrame
    mainFrame.tableHeader = tblHeader

    local btnSpellPrev = CreateStyledButton(mainFrame, "< Spells", 92, 26, false)
    btnSpellPrev:SetPoint("BOTTOMLEFT", 10, 82)
    GuardedScript(btnSpellPrev, "OnClick", function()
        spellPage = math.max(1, spellPage - 1)
        NS.RefreshUI()
    end)
    local btnSpellNext = CreateStyledButton(mainFrame, "Spells >", 92, 26, false)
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
    local btnPrev = CreateStyledButton(mainFrame, "Prev", 60, 26, false)
    btnPrev:SetPoint("BOTTOMLEFT", 10, 10)
    GuardedScript(btnPrev, "OnClick", function()
        if selectedIndex < NS.GetSessionCount() then
            selectedIndex = selectedIndex + 1
            NS.RefreshUI()
        end
    end)

    local btnNext = CreateStyledButton(mainFrame, "Next", 60, 26, false)
    btnNext:SetPoint("LEFT", btnPrev, "RIGHT", 4, 0)
    GuardedScript(btnNext, "OnClick", function()
        if selectedIndex > 1 then
            selectedIndex = selectedIndex - 1
            NS.RefreshUI()
        end
    end)

    local btnAuto = CreateStyledButton(mainFrame, "Auto: ON", 100, 26, false)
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
    fontLabel:SetTextColor(unpack(NS.Colors.textMuted))
    fontLabel:SetWidth(56)
    fontLabel:SetHeight(26)
    fontLabel:SetWordWrap(false)
    fontLabel:SetMaxLines(1)

    local fontSlider = CreateFrame("Slider", nil, mainFrame)
    fontSlider:SetPoint("LEFT", fontLabel, "RIGHT", 2, 0)
    fontSlider:SetSize(104, 18)
    fontSlider:SetOrientation("HORIZONTAL")
    fontSlider:SetMinMaxValues(10, 18)
    fontSlider:SetValueStep(1)
    fontSlider:SetObeyStepOnDrag(true)
    fontSlider:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
    local track = fontSlider:CreateTexture(nil, "BACKGROUND")
    track:SetColorTexture(unpack(NS.Colors.border))
    track:SetPoint("LEFT", 3, 0)
    track:SetPoint("RIGHT", -3, 0)
    track:SetHeight(3)
    local thumb = fontSlider:GetThumbTexture()
    thumb:SetSize(10, 14)
    thumb:SetVertexColor(unpack(NS.Colors.textPrimary))

    local fontValue = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fontValue:SetPoint("LEFT", fontSlider, "RIGHT", 4, 0)
    fontValue:SetWidth(40)
    fontValue:SetHeight(26)
    fontValue:SetWordWrap(false)
    fontValue:SetMaxLines(1)
    fontValue:SetJustifyH("LEFT")
    fontValue:SetTextColor(unpack(NS.Colors.textPrimary))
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

    local btnClear = CreateStyledButton(mainFrame, "Clear", 70, 26, false)
    btnClear:SetPoint("RIGHT", -106, 0)
    btnClear:SetPoint("BOTTOM", btnPrev, "BOTTOM", 0, 0)
    GuardedScript(btnClear, "OnClick", function() NS.ClearHistory() end)

    local btnExport = CreateStyledButton(mainFrame, "Export", 88, 26, true)
    btnExport:SetPoint("BOTTOMRIGHT", -10, 10)
    GuardedScript(btnExport, "OnClick", function()
        NS.ShowExportModal()
    end)

    mainFrame.historyControls[#mainFrame.historyControls + 1] = btnClear
    local tabs = {}
    for i, item in ipairs({{"analysis", "Analysis"}, {"spells", "Spells"}, {"alerts", "Alerts"}}) do
        local key = item[1]
        local button = CreateStyledButton(mainFrame, item[2], 106, 28, false)
        button:SetPoint("TOPLEFT", 10 + (i - 1) * 112, -36)
        GuardedScript(button, "OnClick", function() selectedView = key; NS.RefreshUI() end)
        tabs[key] = button
    end
    mainFrame.tabs = tabs
    local analysis = CreateFrame("Frame", nil, mainFrame)
    analysis:SetPoint("TOPLEFT", 10, -72)
    analysis:SetPoint("BOTTOMRIGHT", -10, 116)
    analysis.heading = Text(analysis, "Live Solo Outlook", 0, 0, 530, 1)
    analysis.pace = Text(analysis, "Recent Solo Pace", 0, -28, 255, 4)
    analysis.recovery = Text(analysis, "Stop Spending", 275, -28, 255, 4)
    analysis.pacing = Text(analysis, "Learning", 0, -126, 530, 2)
    analysis.quality = Text(analysis, "", 0, -178, 530, 1)
    mainFrame.analysis = analysis
    local alertStrip = Text(mainFrame, "", 10, -mainFrame:GetHeight() + 108, 530, 1)
    mainFrame.alertStrip = alertStrip
    local alerts = CreateFrame("Frame", nil, mainFrame)
    alerts:SetPoint("TOPLEFT", 10, -72)
    alerts:SetPoint("BOTTOMRIGHT", -10, 116)
    Text(alerts, "Local visual alerts", 0, 0, 530, 1)
    local enabled = CreateStyledButton(alerts, "Alerts: ON", 162, 28, false)
    enabled:SetPoint("TOPLEFT", 0, -28)
    local runwayToggle = CreateStyledButton(alerts, "Runway: OFF", 162, 28, false)
    runwayToggle:SetPoint("TOPLEFT", 178, -28)
    local fields = {}
    for i, field in ipairs({{"reservePercent", "Reserve %"}, {"readinessPercent", "Ready %"}, {"runwaySeconds", "Runway sec"}}) do
        local x = (i - 1) * 178
        Text(alerts, field[2], x, -65, 166, 1)
        local input = CreateFrame("EditBox", nil, alerts, "InputBoxTemplate")
        input:SetPoint("TOPLEFT", x + 6, -93)
        input:SetSize(150, 28)
        input:SetFontObject("ChatFontNormal")
        input:SetAutoFocus(false)
        fields[field[1]] = input
    end
    alerts.fields = fields
    alerts.message = Text(alerts, "Reserve + 10 must be at most readiness. Visual alerts only.", 0, -135, 530, 3)
    local draft = NS.GetAlertSettings()
    for key, input in pairs(fields) do input:SetText(tostring(draft[key])) end
    local function ToggleLabels()
        enabled.label:SetText("Alerts: " .. (draft.enabled and "ON" or "OFF"))
        runwayToggle.label:SetText("Runway: " .. (draft.runwayEnabled and "ON" or "OFF"))
    end
    GuardedScript(enabled, "OnClick", function() draft.enabled = not draft.enabled; ToggleLabels() end)
    GuardedScript(runwayToggle, "OnClick", function() draft.runwayEnabled = not draft.runwayEnabled; ToggleLabels() end)
    ToggleLabels()
    local apply = CreateStyledButton(alerts, "Apply", 110, 28, true)
    apply:SetPoint("TOPLEFT", 350, -28)
    GuardedScript(apply, "OnClick", function()
        local candidate = {enabled=draft.enabled, runwayEnabled=draft.runwayEnabled}
        for key, input in pairs(fields) do candidate[key] = tonumber(input:GetText()) end
        local ok, reason = NS.SetAlertSettings(candidate)
        alerts.message:SetText(ok and "Saved. Visual alerts use these local thresholds." or
            (reason == "invalid-order" and "Not saved: readiness must be at least reserve + 10." or "Not saved: enter whole numbers. Reserve 0-90, ready 10-100, runway 5-120."))
        if ok then draft = NS.GetAlertSettings() end
        NS.RefreshUI()
    end)
    alerts.apply = apply
    mainFrame.alerts = alerts
    local offline = CreateStyledButton(mainFrame, "Offline Review", 164, 26, false)
    offline:SetPoint("BOTTOMLEFT", 10, 10)
    GuardedScript(offline, "OnClick", function() exportMode = "offline"; NS.ShowExportModal() end)
    local diagnostics = CreateStyledButton(mainFrame, "Diagnostics", 142, 26, false)
    diagnostics:SetPoint("LEFT", offline, "RIGHT", 8, 0)
    GuardedScript(diagnostics, "OnClick", function() exportMode = "diagnostics"; NS.ShowExportModal() end)
    mainFrame.localControls = {offline, diagnostics}
    mainFrame.spellControls = {metaBar, kpiGain, kpiNet, kpiFSR, kpiWand, tblHeader, listFrame, btnSpellPrev, btnSpellNext, spellRange}

    mainFrame.Layout = function()
        brand:SetWidth(math.ceil(brand:GetUnboundedStringWidth()) + 4)
        LayoutSpellColumns(tblHeader, hSpell, hCasts, hCost, hOut, hEff)
        local cardWidth = (mainFrame:GetWidth() - 38) / 4
        kpiGain:SetWidth(cardWidth)
        kpiNet:SetWidth(cardWidth)
        kpiFSR:SetWidth(cardWidth)
        kpiWand:SetWidth(cardWidth)
        for _, card in ipairs({ kpiGain, kpiNet, kpiFSR, kpiWand }) do
            card.titleText:SetWidth(cardWidth - 16)
            card.valueText:SetWidth(cardWidth - 16)
        end
        kpiNet:ClearAllPoints()
        kpiNet:SetPoint("LEFT", kpiGain, "RIGHT", gap, 0)
        kpiFSR:ClearAllPoints()
        kpiFSR:SetPoint("LEFT", kpiNet, "RIGHT", gap, 0)
        kpiWand:ClearAllPoints()
        kpiWand:SetPoint("LEFT", kpiFSR, "RIGHT", gap, 0)

        local metaHeight = math.max(30, math.ceil(fontSize * 2.6))
        metaBar:SetHeight(metaHeight)
        local kpiTop = -(72 + metaHeight + 7)
        kpiGain:ClearAllPoints()
        kpiGain:SetPoint("TOPLEFT", 10, kpiTop)
        local headerTop = kpiTop - 62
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
            LayoutSpellColumns(row, row.spell, row.casts, row.cost, row.out, row.eff)
        end
        mainFrame.visibleRows = math.min(#mainFrame.rows, math.max(1, math.floor((listFrame:GetHeight() - 8) / rowHeight)))
        local bodyWidth = mainFrame:GetWidth() - 20
        local half = (bodyWidth - 16) / 2
        analysis.heading:SetWidth(bodyWidth)
        analysis.pace:SetWidth(half)
        analysis.recovery:ClearAllPoints()
        analysis.recovery:SetPoint("TOPLEFT", half + 16, -28)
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

    mainFrame.btnAuto.label:SetText("Auto: " .. (ForeverPulseDB.autoShowAfterCombat and "ON" or "OFF"))

    for key, tab in pairs(mainFrame.tabs) do
        tab:SetBackdropBorderColor(unpack(key == selectedView and NS.Colors.crimsonHi or NS.Colors.border))
    end
    local isSpells = selectedView == "spells"
    for _, frame in ipairs(mainFrame.spellControls) do if isSpells then frame:Show() else frame:Hide() end end
    for _, frame in ipairs(mainFrame.historyControls) do if isSpells then frame:Show() else frame:Hide() end end
    for _, frame in ipairs(mainFrame.localControls) do if isSpells then frame:Hide() else frame:Show() end end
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
                string.format("%.0f-%.0f sec", value.secondsLow, value.secondsHigh) or state
            return string.format("%s\n%s (to %d%%)\n%d samples / %.0fs\n%s", title, range, target,
                value.sampleCount or 0, value.windowSeconds or 0, snapshot.reason or value.reason or "Observed pace continues")
        end
        mainFrame.analysis.pace:SetText(Forecast("Recent Solo Pace", snapshot.pace, snapshot.reservePercent))
        mainFrame.analysis.recovery:SetText(Forecast("Stop Spending", snapshot.recovery, snapshot.readinessPercent))
        local pacing = snapshot.pacing
        mainFrame.analysis.pacing:SetText(string.format("Paid/min: %s | FSR-free: %s\nNear-reset spends: %s%s",
            pacing.castsPerMinute and string.format("%.1f", pacing.castsPerMinute) or "unavailable",
            pacing.fsrFreeSeconds and string.format("%.1fs", pacing.fsrFreeSeconds) or "unavailable",
            tostring(pacing.nearResetGaps or 0), pacing.partial and " | Partial coverage" or ""))
        mainFrame.analysis.quality:SetText(string.format("%s | As of %s | Empirical ranges",
            snapshot.reason or states[snapshot.state] or "Unavailable", snapshot.asOf and string.format("%.1fs", snapshot.asOf) or "unavailable"))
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
        mainFrame.kpiGain.valueText:SetText("--")
        mainFrame.kpiNet.valueText:SetText("--")
        mainFrame.kpiFSR.valueText:SetText("--")
        mainFrame.kpiWand.valueText:SetText("--")
        for _, row in ipairs(mainFrame.rows) do row:Hide() end
        mainFrame.emptyHint:Show()
        return
    end

    mainFrame.emptyHint:Hide()
    local m = NS.ComputeMetrics(session)
    local totalCount = NS.GetSessionCount()
    local badge = isLive and "[LIVE]" or string.format("[%d/%d]", math.min(selectedIndex, math.max(1, totalCount)), math.max(1, totalCount))

    mainFrame.metaText:SetText(string.format("%s %s | %s (%.1fs)", badge, session.target or "Target", session.zone or "Zone", m.duration))
    mainFrame.kpiGain.valueText:SetText(string.format("+%.0f", m.gainPerMin))
    mainFrame.kpiNet.valueText:SetText(string.format("%+.0f", m.netPerMin))
    mainFrame.kpiNet.valueText:SetTextColor(unpack(m.netPerMin >= 0 and NS.Colors.green or NS.Colors.crimsonHi))
    mainFrame.kpiFSR.valueText:SetText(string.format("%.0f%%", m.fsrPct))
    mainFrame.kpiWand.valueText:SetText(m.wandPct and string.format("%.0f%%", m.wandPct) or "N/A")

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
            local spent = (sp.actualSpent and sp.actualSpent > 0) and sp.actualSpent or ((sp.baseCost or 0) * sp.casts)
            local output = session.outputTracking and tostring(sp.estOutput or 0) or "N/A"
            local eff = session.outputTracking and spent > 0 and sp.estOutput > 0
                and string.format("%.2f", sp.estOutput / spent) or "N/A"
            row.spell:SetText(sp.label)
            row.casts:SetText(tostring(sp.casts))
            row.cost:SetText(sp.costKnown == false and "N/A" or tostring(spent))
            row.out:SetText(output)
            row.eff:SetText(eff)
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
