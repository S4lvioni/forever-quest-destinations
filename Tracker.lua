local _, FQD = ...
local Tracker = {
    pools={region={}, quest={}, objective={}},
    used={region=0, quest=0, objective=0},
    sourceGroups={}, sourceQuests={}, groups={}, quests={}, contentHeight=0, layoutRows={},
}
FQD.Tracker = Tracker

local HEADER_HEIGHT, PAD_X, PAD_BOTTOM = 25, 5, 5
local MIN_WIDTH, MIN_HEIGHT = 240, 90
local HEADER_ONLY_HEIGHT = 29
local ICON_NORMAL = {.72, .72, .72}
local ICON_HOVER = {1, .82, 0}

local function sortLabels()
    return {
        count_asc=FQD.L.SORT_COUNT_ASC,
        count_desc=FQD.L.SORT_COUNT_DESC,
        distance_asc=FQD.L.SORT_DISTANCE_ASC,
        distance_desc=FQD.L.SORT_DISTANCE_DESC,
        xp_asc=FQD.L.SORT_XP_ASC,
        xp_desc=FQD.L.SORT_XP_DESC,
    }
end

local function normalizedFontSizeOffset(value)
    value = math.floor(tonumber(value) or 0)
    return math.max(0, math.min(4, value))
end

local function formatExactNumber(value)
    value = math.max(0, math.floor(tonumber(value) or 0))
    if type(BreakUpLargeNumbers) == "function" then
        local ok, formatted = pcall(BreakUpLargeNumbers, value)
        if ok and type(formatted) == "string" then return formatted end
    end
    local text = tostring(value)
    while true do
        local formatted, changed = text:gsub("^(%d+)(%d%d%d)", "%1" .. (FQD.L.THOUSANDS_SEPARATOR or ",") .. "%2")
        text = formatted
        if changed == 0 then return text end
    end
end

local function formatAbbreviatedNumber(value)
    value = math.max(0, tonumber(value) or 0)
    local suffix, divisor
    if value >= 1000000 then suffix, divisor = "m", 1000000
    elseif value >= 1000 then suffix, divisor = "k", 1000
    else return tostring(math.floor(value + .5)) end
    local scaled = value / divisor
    local text = scaled >= 100 and string.format("%.0f", scaled)
        or scaled >= 10 and string.format("%.1f", scaled)
        or string.format("%.2f", scaled)
    text = text:gsub("(%..-)0+$", "%1"):gsub("%.$", "")
    if FQD.L.DECIMAL_SEPARATOR and FQD.L.DECIMAL_SEPARATOR ~= "." then
        text = text:gsub("%.", FQD.L.DECIMAL_SEPARATOR)
    end
    return text .. suffix
end

local function formatRegionXP(group)
    local questCount = math.max(0, tonumber(group and group.xpQuestCount) or 0)
    local unknown = math.max(0, tonumber(group and group.xpUnknownCount) or 0)
    local estimated = math.max(0, tonumber(group and group.xpEstimatedCount) or 0)
    if questCount > 0 and unknown >= questCount then return "?" end
    local text = formatAbbreviatedNumber(group and group.xpKnownTotal)
    if estimated > 0 then text = "~" .. text end
    if unknown > 0 then text = text .. "+?" end
    return text
end

local function buildQuestRegionCounts(groups)
    local counts = {}
    for _, group in ipairs(groups or {}) do
        local seen = {}
        for _, quest in ipairs(group.quests or {}) do
            local id = quest.id
            if id ~= nil and not seen[id] then
                seen[id] = true
                counts[id] = (counts[id] or 0) + 1
            end
        end
    end
    return counts
end

local function countSharedQuests(group, regionCounts)
    local count, seen = 0, {}
    for _, quest in ipairs(group and group.quests or {}) do
        local id = quest.id
        if id ~= nil and not seen[id] then
            seen[id] = true
            if (regionCounts and regionCounts[id] or 0) > 1 then count = count + 1 end
        end
    end
    return count
end

local validQuestFilters = {all=true, completed=true, pending=true}

local function normalizeQuestFilter(mode)
    return validQuestFilters[mode] and mode or "all"
end

local function questMatchesFilter(quest, mode)
    mode = normalizeQuestFilter(mode)
    if mode == "completed" then return quest and quest.ready == true end
    if mode == "pending" then return quest and quest.ready ~= true end
    return quest ~= nil
end

local function destinationMatchesContinent(groupKey, quest, currentContinent)
    if not currentContinent then return false end
    if type(groupKey) == "number" then
        return FQD.ZoneResolver:ContinentForArea(groupKey) == currentContinent
    end
    if groupKey ~= FQD.SUPPLIES_KEY then return false end
    for _, objective in ipairs(quest and quest.objectives or {}) do
        local vendor = objective.pending and objective.kind == "commercial" and objective.nearestVendor or nil
        if vendor and FQD.ZoneResolver:ContinentForArea(vendor.areaID) == currentContinent then return true end
    end
    return false
end

local function appendViewPoint(group, point)
    if type(point) ~= "table" or type(point.areaID) ~= "number" then return end
    if type(group.key) == "number" and FQD.ZoneResolver:ParentArea(point.areaID) ~= group.key then return end
    group.points[#group.points + 1] = point
end

local function addVisibleQuest(group, quest, currentContinentOnly, currentContinent)
    group.quests[#group.quests + 1] = quest
    group.xpQuestCount = group.xpQuestCount + 1
    if quest.rewardXPStatus == "known" and type(quest.rewardXP) == "number" then
        group.xpKnownTotal = group.xpKnownTotal + quest.rewardXP
        if quest.rewardXPEstimated then group.xpEstimatedCount = group.xpEstimatedCount + 1 end
    else
        group.xpUnknownCount = group.xpUnknownCount + 1
    end
    if quest.ready then
        for _, point in ipairs(quest.finisherPoints or {}) do appendViewPoint(group, point) end
        return
    end
    for _, objective in ipairs(quest.objectives or {}) do
        if objective.pending then
            if group.key == FQD.SUPPLIES_KEY and objective.kind == "commercial" then
                local vendor = objective.nearestVendor
                if not currentContinentOnly
                    or vendor and FQD.ZoneResolver:ContinentForArea(vendor.areaID) == currentContinent then
                    appendViewPoint(group, vendor)
                end
            end
            if type(group.key) == "number" then
                for _, point in ipairs(objective.points or {}) do appendViewPoint(group, point) end
            end
        end
    end
end

local function buildFilteredModel(groups, mode, currentContinentOnly, currentContinent)
    mode = normalizeQuestFilter(mode)
    local visibleGroups, visibleQuests = {}, {}
    for _, source in ipairs(groups or {}) do
        local group = {key=source.key, name=source.name, quests={}, points={},
            xpKnownTotal=0, xpUnknownCount=0, xpEstimatedCount=0, xpQuestCount=0, sharedQuestCount=0}
        for _, quest in ipairs(source.quests or {}) do
            if questMatchesFilter(quest, mode)
                and (not currentContinentOnly or destinationMatchesContinent(source.key, quest, currentContinent)) then
                addVisibleQuest(group, quest, currentContinentOnly, currentContinent)
                if quest.id ~= nil then visibleQuests[quest.id] = quest end
            end
        end
        if mode == "all" and not currentContinentOnly then
            group.points = {}
            for _, point in ipairs(source.points or {}) do group.points[#group.points + 1] = point end
        end
        if #group.quests > 0 then visibleGroups[#visibleGroups + 1] = group end
    end
    return visibleGroups, visibleQuests
end

local function formatQuestRowText(quest, completeLabel)
    local ready = quest and quest.ready and "|cffffff00?|r " or ""
    local level = tostring(quest and quest.level or "?")
    if quest and quest.isDungeon then level = level .. tostring(quest.dungeonSuffix or FQD.L.DUNGEON_SUFFIX) end
    local text = string.format("[%s] %s%s", level, ready,
        quest and quest.title or "?")
    if quest and quest.ready then
        text = text .. "\n|cff40ff40" .. (completeLabel or "") .. "|r"
    end
    return text
end

local function questInteractionLines(quest)
    local lines = {FQD.L.QUEST_CLICK}
    if quest and quest.isDungeon then lines[#lines + 1] = FQD.L.DUNGEON_MAP_LIMITATION end
    return lines
end

local function resizedAnchorX(point, x, widthDelta)
    point = tostring(point or "")
    x = tonumber(x) or 0
    if point:find("RIGHT", 1, true) then return x + widthDelta end
    if not point:find("LEFT", 1, true) then return x + widthDelta / 2 end
    return x
end

Tracker._Test = {
    NormalizeFontSizeOffset=normalizedFontSizeOffset,
    FormatExactNumber=formatExactNumber,
    FormatAbbreviatedNumber=formatAbbreviatedNumber,
    FormatRegionXP=formatRegionXP,
    BuildQuestRegionCounts=buildQuestRegionCounts,
    CountSharedQuests=countSharedQuests,
    NormalizeQuestFilter=normalizeQuestFilter,
    QuestMatchesFilter=questMatchesFilter,
    DestinationMatchesContinent=destinationMatchesContinent,
    BuildFilteredModel=buildFilteredModel,
    FormatQuestRowText=formatQuestRowText,
    QuestInteractionLines=questInteractionLines,
    ResizedAnchorX=resizedAnchorX,
}

local function now()
    return FQD.Profiler and FQD.Profiler.enabled and FQD.Profiler:Now() or 0
end

local function questieFont(kind, fallback, fallbackSize)
    local name, size, outline = FQD.Database:GetTrackerFontSettings(kind, fallbackSize)
    local media = LibStub and LibStub("LibSharedMedia-3.0", true)
    local path = media and name and media:Fetch("font", name, true)
    if not path then path = (fallback or GameFontHighlightSmall):GetFont() end
    return path, size, outline
end

local function styleFont(fontString, kind, fallback, fallbackSize, sizeOffset)
    local path, size, outline = questieFont(kind, fallback, fallbackSize)
    size = math.max(1, (tonumber(size) or fallbackSize) + (sizeOffset or 0))
    fontString:SetFont(path, size, outline)
    fontString:SetShadowColor(0, 0, 0, 1)
    fontString:SetShadowOffset(1, -1)
    return size
end

local function setTooltip(row)
    row:SetScript("OnEnter", function(self)
        if self.navButton and self.navAvailable then self.navButton:Show() end
        if not self.fullText then return end
        local width = self.text:GetWidth() or 0
        local unbounded = self.text.GetUnboundedStringWidth and self.text:GetUnboundedStringWidth() or 0
        if self.interactionLines or self.forceTooltip or unbounded > width + 1 or self.text:GetNumLines() > 1 then
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetText(self.fullText, 1, 1, 1, true)
            for _, line in ipairs(self.interactionLines or {}) do
                GameTooltip:AddLine(line, .8, .8, .8, true)
            end
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", function(self)
        if self.navButton then
            local navButton = self.navButton
            C_Timer.After(0, function()
                if not self:IsMouseOver() and not navButton:IsMouseOver() then navButton:Hide() end
            end)
        end
        GameTooltip:Hide()
    end)
end

local function createMapButton(row)
    local button = CreateFrame("Button", nil, row)
    button:SetSize(17, 17)
    button:SetPoint("RIGHT", row, "RIGHT", -1, 0)
    button:RegisterForClicks("LeftButtonUp")
    button.icon = button:CreateTexture(nil, "OVERLAY")
    button.icon:SetSize(13, 13)
    button.icon:SetPoint("CENTER")
    local atlasAvailable = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("Waypoint-MapPin-ChatIcon")
    local atlasApplied = atlasAvailable and button.icon.SetAtlas
        and pcall(button.icon.SetAtlas, button.icon, "Waypoint-MapPin-ChatIcon", false)
    if not atlasApplied then button.icon:SetTexture("Interface\\Minimap\\UI-Minimap-WorldMapSquare") end
    if button.icon.SetDesaturated then button.icon:SetDesaturated(true) end
    button.icon:SetVertexColor(.78, .78, .78)
    button:SetScript("OnEnter", function(self)
        self:Show()
        self.icon:SetVertexColor(1, .82, 0)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(row.navTooltip or FQD.L.MAP_REGION, 1, .82, 0)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function(self)
        self.icon:SetVertexColor(.78, .78, .78)
        if not row:IsMouseOver() then self:Hide() end
        GameTooltip:Hide()
    end)
    button:Hide()
    return button
end

local function createRow(kind, parent)
    local row = CreateFrame("Button", nil, parent)
    row.kind = kind
    row:RegisterForClicks("LeftButtonUp")
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.text:SetJustifyH("LEFT")
    row.text:SetJustifyV("TOP")
    row.text:SetWordWrap(kind ~= "region")
    if row.text.SetNonSpaceWrap then row.text:SetNonSpaceWrap(false) end
    row.text:SetPoint("TOPLEFT", 0, 0)
    row.text:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    if kind == "region" then
        row.toggle = row:CreateTexture(nil, "OVERLAY")
        row.toggle:SetSize(13, 13)
        row.toggle:SetPoint("LEFT", row, "LEFT", 0, 0)
        row.text:ClearAllPoints()
        row.text:SetPoint("TOPLEFT", row, "TOPLEFT", 15, 0)
        row.text:SetPoint("RIGHT", row, "RIGHT", -1, 0)
    end
    if kind == "region" or kind == "quest" then
        row.navButton = createMapButton(row)
        row.text:SetPoint("RIGHT", row, "RIGHT", -20, 0)
    end
    setTooltip(row)
    return row
end

local function acquire(kind)
    local index = Tracker.used[kind] + 1
    Tracker.used[kind] = index
    local row = Tracker.pools[kind][index]
    if not row then
        row = createRow(kind, Tracker.content)
        Tracker.pools[kind][index] = row
    end
    row:Show()
    row:ClearAllPoints()
    row:SetScript("OnClick", nil)
    row.fullText, row.forceTooltip, row.interactionLines = nil, nil, nil
    row.navAvailable, row.navTooltip = nil, nil
    if row.navButton then
        row.navButton:Hide()
        row.navButton:SetScript("OnClick", nil)
    end
    return row
end

local function releaseUnused()
    for kind, pool in pairs(Tracker.pools) do
        for index = Tracker.used[kind] + 1, #pool do
            local row = pool[index]
            row:Hide()
            row:SetScript("OnClick", nil)
            row.fullText = nil
        end
    end
end

local function difficultyColor(level)
    if not level or FQD:IsSecret(level) then return 1, .82, 0 end
    if type(GetQuestDifficultyColor) == "function" then
        local ok, color = pcall(GetQuestDifficultyColor, level)
        if ok and type(color) == "table" then return color.r or 1, color.g or 1, color.b or 1 end
    end
    local delta = level - (UnitLevel and UnitLevel("player") or level)
    if delta >= 5 then return 1, .1, .1 end
    if delta >= 3 then return 1, .5, .25 end
    if delta >= -2 then return 1, 1, 0 end
    if delta >= -5 then return .25, .75, .25 end
    return .55, .55, .55
end

local function questCapacity()
    if C_QuestLog and type(C_QuestLog.GetMaxNumQuestsCanAccept) == "function" then
        local ok, value = pcall(C_QuestLog.GetMaxNumQuestsCanAccept)
        if ok and type(value) == "number" then return value end
    end
    return "?"
end

local function countQuests(quests)
    local count = 0
    for _ in pairs(quests or {}) do count = count + 1 end
    return count
end

local function showButtonTooltip(button, text, detail)
    GameTooltip:SetOwner(button, "ANCHOR_LEFT")
    GameTooltip:SetText(text, 1, .82, 0)
    if detail then GameTooltip:AddLine(detail, .8, .8, .8, true) end
    GameTooltip:Show()
end

local function setIconColor(button, color)
    if button.icon then button.icon:SetVertexColor(unpack(color)) end
    for _, part in ipairs(button.iconParts or {}) do
        if part.SetColorTexture then part:SetColorTexture(color[1], color[2], color[3], 1)
        else part:SetVertexColor(unpack(color)) end
    end
end

local function createHeaderButton(parent, tooltip)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(20, 20)
    button:RegisterForClicks("LeftButtonUp")
    button:SetScript("OnEnter", function(self)
        setIconColor(self, ICON_HOVER)
        tooltip(self)
    end)
    button:SetScript("OnLeave", function(self)
        setIconColor(self, ICON_NORMAL)
        GameTooltip:Hide()
    end)
    return button
end

local function createChevronButton(parent, tooltip)
    local button = createHeaderButton(parent, tooltip)
    button.iconParts = {}
    for index = 1, 2 do
        local stroke = button:CreateLine(nil, "OVERLAY")
        stroke:SetThickness(2)
        stroke:SetBlendMode("ADD")
        button.iconParts[index] = stroke
    end
    setIconColor(button, ICON_NORMAL)
    return button
end

local function setChevronCollapsed(button, collapsed)
    -- Both states use the same 14x7 geometry and center; only the vertical direction changes.
    local edgeY, apexY = collapsed and 3 or -3, collapsed and -4 or 4
    button.iconParts[1]:SetStartPoint("CENTER", button, -7, edgeY)
    button.iconParts[1]:SetEndPoint("CENTER", button, 0, apexY)
    button.iconParts[2]:SetStartPoint("CENTER", button, 0, apexY)
    button.iconParts[2]:SetEndPoint("CENTER", button, 7, edgeY)
end

local function createSettingsButton(parent, tooltip)
    local button = createHeaderButton(parent, tooltip)
    button.icon = button:CreateTexture(nil, "OVERLAY")
    button.icon:SetSize(16, 16)
    button.icon:SetPoint("CENTER")
    local atlasApplied = button.icon.SetAtlas and pcall(button.icon.SetAtlas, button.icon, "OptionsIcon-Brown", false)
    local hasVisual = button.icon:GetTexture() or (button.icon.GetAtlas and button.icon:GetAtlas())
    if not atlasApplied or not hasVisual then button.icon:SetTexture("Interface\\Buttons\\UI-OptionsButton") end
    if button.icon.SetDesaturated then button.icon:SetDesaturated(true) end
    setIconColor(button, ICON_NORMAL)
    return button
end

function Tracker:ApplyAppearance()
    if not self.frame then return end
    local db = ForeverQuestDestinationsDB
    local alpha = db.locked and 0 or db.backgroundOpacity
    self.surface:SetBackdropColor(0, 0, 0, alpha)
    self.surface:SetBackdropBorderColor(.65, .65, .65, db.locked and 0 or math.min(1, alpha + .3))
    self.sizer:SetShown(not db.locked)
    self.frame:EnableMouse(not db.locked)
    self.surface:EnableMouse(not db.locked)
    -- Child rows remain interactive even when the parent is click-through for movement.
    self.scrollFrame:EnableMouse(true)
end

function Tracker:Create()
    if self.frame then return end
    local db = ForeverQuestDestinationsDB
    local template = BackdropTemplateMixin and "BackdropTemplate" or nil
    local frame = CreateFrame("Frame", "ForeverQuestDestinationsFrame", UIParent)
    frame:SetSize(db.width, HEADER_ONLY_HEIGHT)
    frame:SetPoint(db.point, UIParent, db.relativePoint, db.x, db.y)
    frame:SetScale(db.scale)
    frame:SetClampedToScreen(true)
    frame:SetFrameStrata("MEDIUM")
    frame:SetMovable(true)

    local surface = CreateFrame("Frame", nil, frame, template)
    surface:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    surface:SetSize(db.width, MIN_HEIGHT)
    surface:SetFrameLevel(frame:GetFrameLevel())
    surface:SetResizable(true)
    if surface.SetResizeBounds then
        local screenHeight = GetScreenHeight and GetScreenHeight() or db.maxHeight
        surface:SetResizeBounds(MIN_WIDTH, HEADER_ONLY_HEIGHT, 650, math.max(MIN_HEIGHT, screenHeight))
    end
    surface:SetBackdrop({
        bgFile="Interface\\Buttons\\WHITE8X8",
        edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",
        tile=true, edgeSize=12,
        insets={left=3,right=3,top=3,bottom=3},
    })
    local function startMoving()
        if not ForeverQuestDestinationsDB.locked and not InCombatLockdown() then frame:StartMoving() end
    end
    local function stopMoving()
        frame:StopMovingOrSizing()
        local point, _, relativePoint, x, y = frame:GetPoint()
        db.point, db.relativePoint, db.x, db.y = point, relativePoint, x, y
    end
    frame:RegisterForDrag("LeftButton")
    surface:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", startMoving)
    surface:SetScript("OnDragStart", startMoving)
    frame:SetScript("OnDragStop", stopMoving)
    surface:SetScript("OnDragStop", stopMoving)

    local header = CreateFrame("Frame", nil, surface)
    header:SetPoint("TOPLEFT", surface, "TOPLEFT", 0, 0)
    header:SetPoint("TOPRIGHT", surface, "TOPRIGHT", 0, 0)
    header:SetHeight(HEADER_ONLY_HEIGHT)

    frame.title = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    frame.title:SetPoint("LEFT", header, "LEFT", 7, 0)
    frame.title:SetJustifyH("LEFT")
    styleFont(frame.title, "Header", GameFontNormal, 13)
    frame.title:SetTextColor(1, .82, 0)

    frame.contentButton = createChevronButton(header, function(self)
        showButtonTooltip(self, ForeverQuestDestinationsDB.contentCollapsed and FQD.L.EXPAND_CONTENT or FQD.L.COLLAPSE_CONTENT)
    end)
    frame.contentButton:SetPoint("LEFT", frame.title, "RIGHT", 5, 0)
    frame.contentButton:SetScript("OnClick", function() Tracker:ToggleContentCollapsed() end)

    frame.settingsButton = createSettingsButton(header, function(self)
        local labels = sortLabels()
        showButtonTooltip(self, FQD.L.SETTINGS,
            string.format(FQD.L.SORT_ACTIVE, labels[ForeverQuestDestinationsDB.sortMode] or "?"))
    end)
    frame.settingsButton:SetPoint("LEFT", frame.contentButton, "RIGHT", 5, 0)
    frame.settingsButton:SetScript("OnClick", function(self) Tracker:OpenSettingsMenu(self) end)

    local scroll = CreateFrame("ScrollFrame", "ForeverQuestDestinationsScrollFrame", surface, "ScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", PAD_X, -HEADER_HEIGHT)
    scroll:SetPoint("BOTTOMRIGHT", -PAD_X - 16, PAD_BOTTOM)
    scroll:EnableMouseWheel(true)
    local content = CreateFrame("Frame", "ForeverQuestDestinationsScrollChild", scroll)
    content:SetSize(math.max(1, db.width - 2 * PAD_X - 16), 1)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local range = self:GetVerticalScrollRange()
        local target = math.max(0, math.min(range, self:GetVerticalScroll() - delta * 28))
        self:SetVerticalScroll(target)
    end)

    local sizer = CreateFrame("Button", nil, surface)
    sizer:SetSize(18, 18)
    sizer:SetPoint("BOTTOMRIGHT", -1, 1)
    sizer.texture = sizer:CreateTexture(nil, "OVERLAY")
    sizer.texture:SetAllPoints()
    sizer.texture:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    sizer:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    sizer:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" and not db.locked and not InCombatLockdown() then surface:StartSizing("BOTTOMRIGHT") end
    end)
    sizer:SetScript("OnMouseUp", function()
        surface:StopMovingOrSizing()
        local oldWidth = frame:GetWidth()
        local newWidth = math.floor(surface:GetWidth() + .5)
        local point, relativeTo, relativePoint, x, y = frame:GetPoint()
        local adjustedX = resizedAnchorX(point, x, newWidth - oldWidth)
        frame:ClearAllPoints()
        frame:SetPoint(point, relativeTo or UIParent, relativePoint, adjustedX, y)
        db.point, db.relativePoint, db.x, db.y = point, relativePoint, adjustedX, y
        db.width = newWidth
        db.maxHeight = math.max(MIN_HEIGHT, math.floor(surface:GetHeight() + .5))
        Tracker:ResizeLayout()
    end)

    self.frame, self.surface, self.header, self.scrollFrame, self.content, self.sizer = frame, surface, header, scroll, content, sizer
    if db.contentCollapsed then
        setChevronCollapsed(frame.contentButton, true)
        scroll:Hide()
        surface:SetHeight(HEADER_ONLY_HEIGHT)
    else
        setChevronCollapsed(frame.contentButton, false)
    end
    self:ApplyAppearance()
    self:SetStatus(FQD.L.QUESTIE_WAIT)
    if not db.shown then frame:Hide() end
end

function Tracker:SetStatus(message, isError)
    self:Create()
    self.frame.title:SetText(message or "")
    self.frame.title:SetTextColor(isError and 1 or 1, isError and .25 or .82, isError and .25 or 0)
end

function Tracker:SetModel(groups, quests)
    self.sourceGroups, self.sourceQuests = groups or {}, quests or {}
    self:RefreshFilteredModel()
    self:RenderCached("data")
end

function Tracker:RefreshFilteredModel()
    local currentContinentOnly = ForeverQuestDestinationsDB
        and ForeverQuestDestinationsDB.currentContinentOnly == true
    local currentContinent = currentContinentOnly and FQD.ZoneResolver:CurrentContinent() or nil
    self.groups, self.quests = buildFilteredModel(self.sourceGroups,
        ForeverQuestDestinationsDB and ForeverQuestDestinationsDB.questFilter,
        currentContinentOnly, currentContinent)
    if FQD.Grouping then
        FQD.Grouping:ApplySort(self.groups, ForeverQuestDestinationsDB and ForeverQuestDestinationsDB.sortMode)
    end
    self.questRegionCounts = buildQuestRegionCounts(self.groups)
end

local function placeRow(row, y, indent, width)
    row:SetPoint("TOPLEFT", Tracker.content, "TOPLEFT", indent, -y)
    row:SetWidth(math.max(20, width - indent))
    local reserved = (row.kind == "region" and 15 or 0) + (row.navButton and 20 or 0)
    row.text:SetWidth(math.max(20, row:GetWidth() - reserved))
    local height = math.max(row.baseHeight or 14, math.ceil(row.text:GetStringHeight() or 0))
    row:SetHeight(height)
    return height
end

local function rememberRow(row, y, indent, width, gap)
    row.layoutIndent, row.layoutGap = indent, gap
    Tracker.layoutRows[#Tracker.layoutRows + 1] = row
    return placeRow(row, y, indent, width)
end

function Tracker:ResizeLayout()
    local width = math.max(MIN_WIDTH, ForeverQuestDestinationsDB.width)
    local contentWidth = width - 2 * PAD_X - 16
    self.content:SetWidth(contentWidth)
    local y = 0
    for _, row in ipairs(self.layoutRows or {}) do
        local height = placeRow(row, y, row.layoutIndent or 0, contentWidth)
        y = y + height + (row.layoutGap or 0)
    end
    self.contentHeight = math.max(1, y)
    self.content:SetHeight(self.contentHeight)
    local contentCollapsed = ForeverQuestDestinationsDB.contentCollapsed == true
    local desired = HEADER_HEIGHT + self.contentHeight + PAD_BOTTOM
    local actual = contentCollapsed and HEADER_ONLY_HEIGHT
        or math.max(MIN_HEIGHT, math.min(ForeverQuestDestinationsDB.maxHeight, desired))
    self.frame:SetWidth(width)
    self.surface:SetWidth(width)
    self.surface:SetHeight(actual)
    self.scrollFrame:SetVerticalScroll(math.min(self.scrollFrame:GetVerticalScroll(), self.scrollFrame:GetVerticalScrollRange()))
    local overflow = not contentCollapsed and desired > actual
    if self.scrollFrame.ScrollBar then self.scrollFrame.ScrollBar:SetShown(overflow) end
    self:ApplyAppearance()
end

function Tracker:RenderCached(reason)
    self:Create()
    local totalStart = now()
    local frameStart = now()
    self.used.region, self.used.quest, self.used.objective = 0, 0, 0
    self.layoutRows = {}
    local width = math.max(MIN_WIDTH, ForeverQuestDestinationsDB.width)
    local contentWidth = width - 2 * PAD_X - 16
    self.content:SetWidth(contentWidth)
    local y = 0

    local maxQuests = questCapacity()
    self.frame.title:SetText(string.format("%s: %d/%s", FQD.L.SHORT_NAME, countQuests(self.quests), tostring(maxQuests)))
    self.frame.title:SetTextColor(1, .82, 0)

    local contentCollapsed = ForeverQuestDestinationsDB.contentCollapsed == true
    local tomTomAvailable = FQD.Navigation:IsTomTomAvailable()
    setChevronCollapsed(self.frame.contentButton, contentCollapsed)
    self.scrollFrame:SetShown(not contentCollapsed)

    for _, group in ipairs(contentCollapsed and {} or self.groups) do
        local currentGroup = group
        local groupKey = currentGroup.key
        local collapsed = ForeverQuestDestinationsDB.collapsed[group.key] == true
        local header = acquire("region")
        header.baseHeight = styleFont(header.text, "Zone", GameFontHighlight, 12) + 2
        header.toggle:SetTexture(collapsed and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
        local regionXP = ""
        if ForeverQuestDestinationsDB.showRegionXP ~= false then
            regionXP = string.format("  |cffa970ff%s XP|r", formatRegionXP(group))
        end
        header.text:SetText(string.format("|cffffffff%s|r  |cff999999%d|r%s", group.name, #group.quests, regionXP))
        header.fullText = group.name .. " (" .. #group.quests .. ")"
        header.interactionLines = {FQD.L.REGION_CLICK}
        if ForeverQuestDestinationsDB.showRegionXP ~= false then
            header.interactionLines[#header.interactionLines + 1] = string.format(FQD.L.REGION_XP_EXACT,
                formatExactNumber(group.xpKnownTotal))
            header.interactionLines[#header.interactionLines + 1] = FQD.L.REGION_XP_POTENTIAL
            local shared = countSharedQuests(group, self.questRegionCounts)
            if shared > 0 then
                header.interactionLines[#header.interactionLines + 1] = string.format(FQD.L.REGION_XP_SHARED, shared)
            end
            if (group.xpEstimatedCount or 0) > 0 then
                header.interactionLines[#header.interactionLines + 1] = string.format(FQD.L.REGION_XP_ESTIMATED,
                    group.xpEstimatedCount)
            end
            if (group.xpUnknownCount or 0) > 0 then
                header.interactionLines[#header.interactionLines + 1] = string.format(FQD.L.REGION_XP_UNKNOWN,
                    group.xpUnknownCount)
            end
        end
        header.navAvailable = type(groupKey) == "number"
        header.navTooltip = FQD.L.MAP_REGION
        header.navButton:SetScript("OnClick", function()
            local opened, failure = FQD.Navigation:OpenRegion(groupKey)
            if not opened then FQD.Navigation:NotifyFailure(failure) end
        end)
        header:SetScript("OnClick", function()
            local clickStart = now()
            ForeverQuestDestinationsDB.collapsed[groupKey] = not collapsed
            Tracker:RenderCached("collapse")
            if FQD.Profiler then FQD.Profiler:Record("expand/collapse total", now() - clickStart) end
        end)
        local height = rememberRow(header, y, 0, contentWidth, 2)
        y = y + height + 2

        if not collapsed then
            for _, quest in ipairs(group.quests) do
                local currentQuest = quest
                local row = acquire("quest")
                local fontOffset = normalizedFontSizeOffset(ForeverQuestDestinationsDB.fontSizeOffset)
                row.baseHeight = styleFont(row.text, "Quest", GameFontHighlightSmall, 12, fontOffset) + 1
                local r, g, b = difficultyColor(quest.level)
                row.text:SetTextColor(r, g, b)
                local text = formatQuestRowText(quest, FQD.L.QUEST_COMPLETE)
                row.text:SetText(text)
                row.fullText = quest.title .. (quest.ready and " - " .. FQD.L.TURN_IN or "")
                row.interactionLines = questInteractionLines(quest)
                row.navAvailable = type(groupKey) == "number"
                row.navTooltip = FQD.L.MAP_QUEST
                row:SetScript("OnClick", function()
                    local opened, failure = FQD.Navigation:OpenQuest(currentQuest, groupKey)
                    if not opened then FQD.Navigation:NotifyFailure(failure) end
                end)
                row.navButton:SetScript("OnClick", function()
                    local opened, failure = FQD.Navigation:OpenQuestOnGroup(currentQuest, groupKey)
                    if not opened then FQD.Navigation:NotifyFailure(failure) end
                end)
                local objectives = quest.objectives or {}
                local questGap = #objectives > 0 and 1 or 3
                local questHeight = rememberRow(row, y, 15, contentWidth, questGap)
                y = y + questHeight + (#objectives > 0 and 1 or 3)

                for objectiveIndex, objective in ipairs(objectives) do
                    local currentObjective = objective
                    local objectiveRow = acquire("objective")
                    objectiveRow.baseHeight = styleFont(objectiveRow.text, "Objective", GameFontHighlightSmall, 11, fontOffset)
                    local text = objective.label or objective.text or "?"
                    if objective.kind == "commercial" and objective.nearestVendor and objective.nearestVendor.name then
                        text = text .. " (" .. string.format(FQD.L.NEAREST_VENDOR, objective.nearestVendor.name) .. ")"
                    end
                    objectiveRow.text:SetText(text)
                    if objective.completed then objectiveRow.text:SetTextColor(.25, 1, .25)
                    else objectiveRow.text:SetTextColor(.86, .86, .86) end
                    objectiveRow.fullText = text
                    objectiveRow.interactionLines = {FQD.L.OBJECTIVE_CLICK, FQD.L.OBJECTIVE_FALLBACK}
                    if tomTomAvailable then
                        objectiveRow.interactionLines[#objectiveRow.interactionLines + 1] = FQD.L.OBJECTIVE_CTRL_CLICK
                    end
                    objectiveRow:SetScript("OnClick", function()
                        local ok, failure, destination
                        if IsControlKeyDown and IsControlKeyDown() then
                            ok, failure, destination = FQD.Navigation:SetObjectiveWaypoint(currentQuest, currentObjective, groupKey)
                        else
                            ok, failure, destination = FQD.Navigation:OpenObjective(currentQuest, currentObjective, groupKey)
                        end
                        if not ok then FQD.Navigation:NotifyFailure(failure or "location")
                        else FQD.Navigation:NotifyFallback(destination) end
                    end)
                    local objectiveGap = objectiveIndex == #objectives and 3 or 1
                    local objectiveHeight = rememberRow(objectiveRow, y, 31, contentWidth, objectiveGap)
                    y = y + objectiveHeight + objectiveGap
                end
            end
        end
    end
    releaseUnused()
    if FQD.Profiler then FQD.Profiler:Record("frame update", now() - frameStart) end

    local layoutStart = now()
    self.contentHeight = math.max(1, y)
    self.content:SetHeight(self.contentHeight)
    local desired = HEADER_HEIGHT + self.contentHeight + PAD_BOTTOM
    local actual = contentCollapsed and HEADER_ONLY_HEIGHT
        or math.max(MIN_HEIGHT, math.min(ForeverQuestDestinationsDB.maxHeight, desired))
    self.frame:SetWidth(width)
    self.surface:SetWidth(width)
    self.surface:SetHeight(actual)
    self.scrollFrame:SetVerticalScroll(math.min(self.scrollFrame:GetVerticalScroll(), self.scrollFrame:GetVerticalScrollRange()))
    local overflow = not contentCollapsed and desired > actual
    if self.scrollFrame.ScrollBar then self.scrollFrame.ScrollBar:SetShown(overflow) end
    self:ApplyAppearance()
    if FQD.Profiler then
        FQD.Profiler:Record("layout", now() - layoutStart)
        FQD.Profiler:Record(reason == "collapse" and "expand/collapse render" or "render total", now() - totalStart)
    end
end

function Tracker:Render(groups, quests)
    self:SetModel(groups, quests)
end

function Tracker:SetLocked(locked)
    ForeverQuestDestinationsDB.locked = locked == true
    self:ApplyAppearance()
end

function Tracker:SetShown(shown)
    self:Create()
    ForeverQuestDestinationsDB.shown = shown
    self.frame:SetShown(shown)
end

function Tracker:SetWidth(width)
    ForeverQuestDestinationsDB.width = math.max(MIN_WIDTH, math.min(650, tonumber(width) or 330))
    self:RenderCached("width")
end

function Tracker:SetMaxHeight(height)
    ForeverQuestDestinationsDB.maxHeight = math.max(MIN_HEIGHT, math.min(GetScreenHeight(), tonumber(height) or 520))
    self:RenderCached("height")
end

function Tracker:SetScale(scale)
    ForeverQuestDestinationsDB.scale = math.max(.5, math.min(2, tonumber(scale) or 1))
    self.frame:SetScale(ForeverQuestDestinationsDB.scale)
end

function Tracker:SetOpacity(alpha)
    ForeverQuestDestinationsDB.backgroundOpacity = math.max(0, math.min(1, tonumber(alpha) or .55))
    self:ApplyAppearance()
end

function Tracker:SetAllCollapsed(collapsed)
    local started = now()
    for _, group in ipairs(self.groups) do
        ForeverQuestDestinationsDB.collapsed[group.key] = collapsed == true or nil
    end
    self:RenderCached(collapsed and "collapse" or "expand")
    if FQD.Profiler then FQD.Profiler:Record("expand/collapse all total", now() - started) end
end

function Tracker:SetContentCollapsed(collapsed)
    ForeverQuestDestinationsDB.contentCollapsed = collapsed == true
    self:RenderCached("content-collapse")
end

function Tracker:ToggleContentCollapsed()
    self:SetContentCollapsed(not ForeverQuestDestinationsDB.contentCollapsed)
end

function Tracker:SetSortMode(mode)
    local labels = sortLabels()
    if not labels[mode] then return end
    ForeverQuestDestinationsDB.sortMode = mode
    FQD.Grouping:ApplySort(self.groups, mode)
    self:RenderCached("sort")
end

function Tracker:SetShowRegionXP(shown)
    ForeverQuestDestinationsDB.showRegionXP = shown == true
    self:RenderCached("region-xp")
end

function Tracker:SetFontSizeOffset(offset)
    ForeverQuestDestinationsDB.fontSizeOffset = normalizedFontSizeOffset(offset)
    self:RenderCached("font-size")
end

function Tracker:SetQuestFilter(mode)
    mode = normalizeQuestFilter(mode)
    ForeverQuestDestinationsDB.questFilter = mode
    self:RefreshFilteredModel()
    self:RenderCached("filter")
end

function Tracker:SetCurrentContinentOnly(enabled)
    ForeverQuestDestinationsDB.currentContinentOnly = enabled == true
    self:RefreshFilteredModel()
    self:RenderCached("continent-filter")
end

function Tracker:RefreshGeographicContext()
    if not ForeverQuestDestinationsDB.currentContinentOnly then return end
    self:RefreshFilteredModel()
    self:RenderCached("continent-change")
end

function Tracker:OpenSettingsMenu(owner)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then
        FQD:Print("MenuUtil indisponível neste cliente.")
        return
    end
    local labels = sortLabels()
    local order = {"count_asc", "count_desc", "distance_asc", "distance_desc", "xp_asc", "xp_desc"}
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle(FQD.L.SETTINGS)
        root:CreateButton(ForeverQuestDestinationsDB.locked and FQD.L.UNLOCK_POSITION or FQD.L.LOCK_POSITION, function()
            Tracker:SetLocked(not ForeverQuestDestinationsDB.locked)
        end)
        root:CreateDivider()
        root:CreateTitle(FQD.L.REGIONS)
        root:CreateButton(FQD.L.EXPAND_ALL, function() Tracker:SetAllCollapsed(false) end)
        root:CreateButton(FQD.L.COLLAPSE_ALL, function() Tracker:SetAllCollapsed(true) end)
        root:CreateDivider()
        root:CreateTitle(FQD.L.DISPLAY)
        if root.CreateCheckbox then
            root:CreateCheckbox(FQD.L.SHOW_REGION_XP, function()
                return ForeverQuestDestinationsDB.showRegionXP ~= false
            end, function()
                Tracker:SetShowRegionXP(ForeverQuestDestinationsDB.showRegionXP == false)
            end)
        else
            root:CreateButton(ForeverQuestDestinationsDB.showRegionXP ~= false
                and FQD.L.HIDE_REGION_XP or FQD.L.SHOW_REGION_XP, function()
                Tracker:SetShowRegionXP(ForeverQuestDestinationsDB.showRegionXP == false)
            end)
        end
        if root.CreateCheckbox then
            root:CreateCheckbox(FQD.L.CURRENT_CONTINENT_ONLY, function()
                return ForeverQuestDestinationsDB.currentContinentOnly == true
            end, function()
                Tracker:SetCurrentContinentOnly(ForeverQuestDestinationsDB.currentContinentOnly ~= true)
            end)
        else
            root:CreateButton(FQD.L.CURRENT_CONTINENT_ONLY, function()
                Tracker:SetCurrentContinentOnly(ForeverQuestDestinationsDB.currentContinentOnly ~= true)
            end)
        end
        root:CreateTitle(FQD.L.FONT_SIZE)
        for offset = 0, 4 do
            local selectedOffset = offset
            root:CreateRadio(string.format(FQD.L.FONT_SIZE_VALUE, selectedOffset), function()
                return normalizedFontSizeOffset(ForeverQuestDestinationsDB.fontSizeOffset) == selectedOffset
            end, function()
                Tracker:SetFontSizeOffset(selectedOffset)
            end)
        end
        root:CreateDivider()
        root:CreateTitle(FQD.L.FILTER_QUESTS)
        local filters = {
            {mode="all", label=FQD.L.FILTER_ALL},
            {mode="completed", label=FQD.L.FILTER_COMPLETED},
            {mode="pending", label=FQD.L.FILTER_PENDING},
        }
        for _, filter in ipairs(filters) do
            local selectedFilter = filter
            root:CreateRadio(selectedFilter.label, function()
                return normalizeQuestFilter(ForeverQuestDestinationsDB.questFilter) == selectedFilter.mode
            end, function()
                Tracker:SetQuestFilter(selectedFilter.mode)
            end)
        end
        root:CreateDivider()
        root:CreateTitle(FQD.L.SORT_TITLE)
        for _, mode in ipairs(order) do
            local selectedMode = mode
            root:CreateRadio(labels[selectedMode], function()
                return ForeverQuestDestinationsDB.sortMode == selectedMode
            end, function()
                Tracker:SetSortMode(selectedMode)
            end)
        end
        root:CreateDivider()
        root:CreateButton(FQD.L.HIDE_TRACKER, function() Tracker:SetShown(false) end)
    end)
end
