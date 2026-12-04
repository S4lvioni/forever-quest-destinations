local _, FQD = ...
local frame = CreateFrame("Frame")
local initialized, queued, retryElapsed = false, false, 0

function FQD:RequestRefresh()
    if not initialized then
        if FQD.Debug then FQD.Debug:Trace("refresh", "ignored: not initialized") end
        return
    end
    if queued then return end
    queued = true
    if FQD.Debug then FQD.Debug:Trace("refresh", "scheduled") end
    C_Timer.After(.25, function()
        queued = false
        if InCombatLockdown and InCombatLockdown() then
            FQD.Debug:Trace("refresh", "deferred: combat")
            return
        end
        local refreshStart = FQD.Profiler and FQD.Profiler.enabled and FQD.Profiler:Now() or 0
        FQD.Debug:Trace("refresh", "reading accepted quests")
        local ok, groups, quests = pcall(FQD.QuestProvider.Refresh, FQD.QuestProvider)
        if ok then
            local count = 0
            for _ in pairs(quests or {}) do count = count + 1 end
            FQD.Debug:Trace("refresh", string.format("resolved %d quests into %d groups", count, #(groups or {})))
            FQD.Tracker:Render(groups or {}, quests or {})
            if FQD.Profiler and FQD.Profiler.enabled then FQD.Profiler:Record("refresh total", FQD.Profiler:Now() - refreshStart) end
        else
            FQD.Debug:Error("refresh", groups)
        end
    end)
end

local function initialize()
    if initialized then return true end
    FQD:InitializeSettings()
    FQD.Profiler.enabled = ForeverQuestDestinationsDB.profileEnabled == true
    FQD.Tracker:Create()
    if not FQD.Debug.lastStage then FQD.Debug:Initialize() end
    local questieAvailable, questieStarted = FQD.Database:GetQuestieState()
    if not questieAvailable then
        FQD.Debug:Trace("initialize", "waiting: Questie global unavailable")
        FQD.Tracker:SetStatus("Aguardando o Questie carregar...")
        return false
    end
    if not questieStarted then
        FQD.Debug:Trace("initialize", "waiting: Questie.started is false")
        FQD.Tracker:SetStatus("Aguardando o Questie terminar a inicialização...")
        return false
    end
    FQD.Debug:Trace("initialize", "importing Questie modules")
    if not FQD.Database:Initialize() then
        FQD.Debug:Trace("initialize", "waiting: Questie modules unavailable")
        FQD.Tracker:SetStatus("Aguardando os dados do Questie...")
        return false
    end
    initialized = true
    FQD.Debug:Trace("initialize", "ready")
    FQD:RequestRefresh()
    return true
end

local function inspect(id)
    local quest = FQD.QuestProvider.quests[tonumber(id)]
    if not quest then FQD:Print(string.format(FQD.L.NO_QUEST, tonumber(id) or 0)); return end
    FQD:Print(string.format(FQD.L.INSPECT, quest.id) .. ": " .. quest.title)
    for _, objective in ipairs(quest.objectives) do
        local parts = {objective.kind or "location", objective.text or "?"}
        if objective.sourceMode then parts[#parts + 1] = "source=" .. objective.sourceMode end
        if objective.monsters then parts[#parts + 1] = "monsters=" .. tostring(#objective.monsters) end
        if objective.objects then parts[#parts + 1] = "objects=" .. tostring(#objective.objects) end
        if objective.vendors then parts[#parts + 1] = "vendors=" .. tostring(#objective.vendors) end
        if objective.vendorRegionCount then parts[#parts + 1] = "vendorRegions=" .. objective.vendorRegionCount end
        parts[#parts + 1] = "points=" .. tostring(#(objective.points or {}))
        if objective.kind == "commercial" then parts[#parts + 1] = "group=" .. FQD.L.SUPPLIES end
        for zone in pairs(objective.zones or {}) do parts[#parts + 1] = "zone=" .. FQD.ZoneResolver:AreaName(zone) end
        FQD:Print(" - " .. table.concat(parts, "; "))
    end
    if quest.ready then
        for zone in pairs(quest.zones) do FQD:Print(" - turn-in=" .. FQD.ZoneResolver:AreaName(zone)) end
    end
end

SLASH_FOREVERQUESTDESTINATIONS1 = "/fqd"
SlashCmdList.FOREVERQUESTDESTINATIONS = function(message)
    local command, argument = (message or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if command == "show" then FQD.Tracker:SetShown(true)
    elseif command == "hide" then FQD.Tracker:SetShown(false)
    elseif command == "toggle" or command == "" then FQD.Tracker:SetShown(not FQD.Tracker.frame:IsShown())
    elseif command == "refresh" then FQD:RequestRefresh()
    elseif command == "lock" then FQD.Tracker:SetLocked(true)
    elseif command == "unlock" then FQD.Tracker:SetLocked(false)
    elseif command == "width" then FQD.Tracker:SetWidth(argument)
    elseif command == "height" then FQD.Tracker:SetMaxHeight(argument)
    elseif command == "scale" then FQD.Tracker:SetScale(argument)
    elseif command == "opacity" then FQD.Tracker:SetOpacity(argument)
    elseif command == "expand" then FQD.Tracker:SetAllCollapsed(false)
    elseif command == "collapse" then FQD.Tracker:SetAllCollapsed(true)
    elseif command == "inspect" then inspect(argument)
    elseif command == "navstatus" then FQD.Debug:NavigationDump()
    elseif command == "profile" then
        if argument == "on" then FQD.Profiler:SetEnabled(true)
        elseif argument == "off" then FQD.Profiler:SetEnabled(false)
        elseif argument == "reset" then FQD.Profiler:Reset(); FQD:Print("Profiling resetado.")
        else FQD.Profiler:Report() end
    elseif command == "status" then
        FQD:Print(FQD.Debug.lastEntry or "Sem estado de debug nesta sessão.")
        local questieAvailable, questieStarted = FQD.Database:GetQuestieState()
        FQD:Print("initialized=" .. tostring(initialized) .. ", queued=" .. tostring(queued)
            .. ", Questie=" .. tostring(questieAvailable) .. ", Questie.started=" .. tostring(questieStarted))
    elseif command == "debug" then
        if argument == "on" then FQD.Debug:SetEnabled(true)
        elseif argument == "off" then FQD.Debug:SetEnabled(false)
        elseif argument == "dump" or argument == "" then FQD.Debug:Dump()
        elseif argument == "clear" then FQD.Debug:Clear()
        else FQD:Print("/fqd debug on|off|dump|clear") end
    else FQD:Print(FQD.L.COMMANDS) end
end

for _, event in ipairs({"ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_REGEN_ENABLED", "PLAYER_STOPPED_MOVING", "PLAYER_LEVEL_UP", "QUEST_DATA_LOAD_RESULT", "UNIT_AURA"}) do
    frame:RegisterEvent(event)
end
frame:SetScript("OnEvent", function(_, event, name, detail)
    if event == "ADDON_LOADED" and name == FQD.name then FQD:InitializeSettings() end
    if event == "ADDON_LOADED" and name ~= FQD.name then return end
    if event == "UNIT_AURA" and name ~= "player" then return end
    if event == "PLAYER_LEVEL_UP" or event == "UNIT_AURA" or event == "PLAYER_REGEN_ENABLED"
        or event == "ZONE_CHANGED_NEW_AREA" then
        FQD.Database:InvalidateQuestRewardXP()
    elseif event == "QUEST_DATA_LOAD_RESULT" then
        FQD.Database:InvalidateQuestRewardXP(tonumber(name), detail ~= true)
    end
    if not initialized then
        local ok, result = pcall(initialize)
        if not ok then FQD.Debug:Error("initialize", result) end
    elseif event == "PLAYER_STOPPED_MOVING" then
        if FQD.ZoneResolver:ShouldRefreshVendorSelection() then FQD:RequestRefresh() end
    elseif event == "ZONE_CHANGED" or event == "ZONE_CHANGED_INDOORS" then
        FQD.Tracker:RefreshGeographicContext()
    elseif event == "ZONE_CHANGED_NEW_AREA" then
        FQD.Tracker:RefreshGeographicContext()
        FQD:RequestRefresh()
    else FQD:RequestRefresh() end
end)

-- Questie does not expose a stable public "ready" event. Retry cheaply until its modules exist.
frame:SetScript("OnUpdate", function(_, elapsed)
    retryElapsed = retryElapsed + elapsed
    if retryElapsed < 1 then return end
    retryElapsed = 0
    if not initialized then
        local ok, result = pcall(initialize)
        if not ok then FQD.Debug:Error("initialize-retry", result) end
    end
end)

