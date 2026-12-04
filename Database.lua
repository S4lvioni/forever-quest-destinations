local _, FQD = ...
local Database = {}
FQD.Database = Database
FQD.QuestieAdapter = Database

local function safeCall(callback, ...)
    if type(callback) ~= "function" then return nil end
    local ok, value = pcall(callback, ...)
    if ok then return value end
end

function Database:Initialize()
    self.db = FQD:ImportQuestie("QuestieDB")
    self.zones = FQD:ImportQuestie("ZoneDB")
    self.trackerData = FQD:ImportQuestie("TrackerData")
    self.hbd = FQD:ImportQuestie("HBD")
    self.questieCompat = FQD:ImportQuestie("QuestieCompat")
    self.trackerUtils = FQD:ImportQuestie("TrackerUtils")
    self.mapIconVisibility = FQD:ImportQuestie("MapIconVisibility")
    self.questieLib = FQD:ImportQuestie("QuestieLib")
    self.questXP = FQD:ImportQuestie("QuestXP")
    self.rewardXPCache = self.rewardXPCache or {}
    self.questDataRequests = self.questDataRequests or {}
    if FQD.Debug then
        FQD.Debug:Trace("database", string.format("QuestieDB=%s, ZoneDB=%s, TrackerData=%s, Navigation=%s",
            tostring(self.db ~= nil), tostring(self.zones ~= nil), tostring(self.trackerData ~= nil),
            tostring(self.questieCompat ~= nil and self.trackerUtils ~= nil)))
    end
    return self.db and self.zones and self.trackerData
end

function Database:GetQuestieState()
    return Questie ~= nil, Questie and Questie.started == true or false
end

local function validXP(value)
    return type(value) == "number" and value == value and value >= 0
        and not (FQD.IsSecret and FQD:IsSecret(value))
end

function Database:InvalidateQuestRewardXP(questID, keepRequest)
    self.rewardXPCache = self.rewardXPCache or {}
    self.questDataRequests = self.questDataRequests or {}
    if type(questID) == "number" then
        self.rewardXPCache[questID] = nil
        if not keepRequest then self.questDataRequests[questID] = nil end
    else
        self.rewardXPCache = {}
        self.questDataRequests = {}
    end
end

function Database:GetQuestRewardXP(questID)
    if type(questID) ~= "number" then return {status="unknown"} end
    self.rewardXPCache = self.rewardXPCache or {}
    self.questDataRequests = self.questDataRequests or {}
    local playerLevel = UnitLevel and UnitLevel("player") or 0
    local cached = self.rewardXPCache[questID]
    if cached and cached.playerLevel == playerLevel then
        return {questID=questID, status=cached.status, amount=cached.amount, source=cached.source,
            estimated=cached.estimated, playerLevel=playerLevel}
    end

    local haveData
    if C_QuestLog and type(C_QuestLog.HaveQuestData) == "function" then
        local ok, value = pcall(C_QuestLog.HaveQuestData, questID)
        if ok then haveData = value == true end
    end
    if haveData == false and C_QuestLog and type(C_QuestLog.RequestLoadQuestByID) == "function" then
        local now = GetTime and GetTime() or 0
        if not self.questDataRequests[questID] or now - self.questDataRequests[questID] >= 10 then
            self.questDataRequests[questID] = now
            pcall(C_QuestLog.RequestLoadQuestByID, questID)
        end
        return {questID=questID, status="pending", playerLevel=playerLevel}
    end

    if type(GetQuestLogRewardXP) == "function" then
        local ok, amount = pcall(GetQuestLogRewardXP, questID)
        if ok and validXP(amount) and (amount > 0 or haveData == true) then
            local result = {questID=questID, status="known", amount=math.floor(amount), source="client",
                estimated=false, playerLevel=playerLevel}
            self.rewardXPCache[questID] = result
            return {questID=questID, status=result.status, amount=result.amount, source=result.source,
                estimated=result.estimated, playerLevel=playerLevel}
        end
    end

    local row = self.questXP and type(self.questXP.db) == "table" and self.questXP.db[questID]
    if type(row) == "table" and tonumber(row[1]) and tonumber(row[1]) > 0
        and tonumber(row[2]) and tonumber(row[2]) > 0
        and type(self.questXP.GetQuestLogRewardXP) == "function" then
        local ok, amount = pcall(self.questXP.GetQuestLogRewardXP, self.questXP, questID, false)
        if ok and validXP(amount) then
            local result = {questID=questID, status="known", amount=math.floor(amount), source="questie",
                estimated=true, playerLevel=playerLevel}
            self.rewardXPCache[questID] = result
            return {questID=questID, status=result.status, amount=result.amount, source=result.source,
                estimated=result.estimated, playerLevel=playerLevel}
        end
    end
    return {questID=questID, status="unknown", playerLevel=playerLevel}
end

function Database:GetQuest(id)
    return self.db and safeCall(self.db.GetQuest, id)
end

function Database:GetItem(id)
    if not self.db then return nil end
    return safeCall(self.db.GetItem, self.db, id)
end

-- Questie composes corrected drops, objects and faction-valid vendors in Item.Sources.
-- Return an owned, minimal snapshot so callers never retain or mutate Questie tables.
function Database:GetItemSourceSnapshot(id)
    local item = self:GetItem(id)
    local result = {}
    for _, source in pairs(type(item) == "table" and type(item.Sources) == "table" and item.Sources or {}) do
        local sourceID = type(source) == "table" and tonumber(source.Id) or nil
        local sourceType = type(source) == "table" and source.Type or nil
        if sourceID and (sourceType == "monster" or sourceType == "npc" or sourceType == "object") then
            result[#result + 1] = {
                id = sourceID,
                type = sourceType == "npc" and "monster" or sourceType,
                vendor = source.Vendor == true,
            }
        end
    end
    return result
end

function Database:GetNPC(id)
    if not self.db then return nil end
    return safeCall(self.db.GetNPC, self.db, id)
end

function Database:GetObject(id)
    if not self.db then return nil end
    return safeCall(self.db.GetObject, self.db, id)
end

function Database:QueryItem(id, field)
    if not self.db then return nil end
    local value = safeCall(self.db.QueryItemSingle, id, field)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, item in pairs(value) do copy[key] = item end
    return copy
end

local function copySpawns(spawns)
    local copy = {}
    for areaID, coordinates in pairs(type(spawns) == "table" and spawns or {}) do
        if type(areaID) == "number" and type(coordinates) == "table" then
            local area = {}
            for _, coordinate in pairs(coordinates) do
                if type(coordinate) == "table" and type(coordinate[1]) == "number" and type(coordinate[2]) == "number" then
                    area[#area + 1] = {coordinate[1], coordinate[2]}
                end
            end
            if #area > 0 then copy[areaID] = area end
        end
    end
    return copy
end

local function copyResolvedSpawns(spawnList)
    local merged = {}
    for _, spawnData in pairs(type(spawnList) == "table" and spawnList or {}) do
        local spawns = type(spawnData) == "table" and (spawnData.Spawns or spawnData.spawns) or nil
        for areaID, coordinates in pairs(type(spawns) == "table" and spawns or {}) do
            if type(areaID) == "number" then
                merged[areaID] = merged[areaID] or {}
                for _, coordinate in pairs(type(coordinates) == "table" and coordinates or {}) do
                    if type(coordinate) == "table" and type(coordinate[1]) == "number" and type(coordinate[2]) == "number" then
                        merged[areaID][#merged[areaID] + 1] = {coordinate[1], coordinate[2]}
                    end
                end
            end
        end
    end
    return merged
end

local function copyValues(values)
    local copy = {}
    for key, value in pairs(type(values) == "table" and values or {}) do copy[key] = value end
    return copy
end

local function normalizeObjective(objective)
    local original = type(objective.enrichment) == "table" and objective.enrichment or objective
    return {
        Type = original.Type or objective.Type or objective.type,
        Id = original.Id or objective.Id,
        IdList = copyValues(original.IdList),
        Coordinates = copySpawns(original.Coordinates),
        ResolvedCoordinates = copyResolvedSpawns(original.spawnList or objective.spawnList),
        Description = objective.Description or objective.text or original.Text or "?",
        Completed = objective.Completed,
        isCompleted = objective.isCompleted,
        Finished = objective.Finished,
        finished = objective.finished,
        Collected = objective.Collected,
        Needed = objective.Needed,
        numFulfilled = objective.numFulfilled,
        numRequired = objective.numRequired,
    }
end

local function normalizeQuest(id, quest, isDungeon, dungeonSuffix)
    local original = type(quest.enrichment) == "table" and quest.enrichment or quest
    local completionState
    if type(quest.IsComplete) == "function" then
        local ok, value = pcall(quest.IsComplete, quest)
        if ok then completionState = value end
    end
    completionState = completionState or quest.completionState
    local snapshot = {
        id = id,
        name = quest.name or quest.title,
        level = quest.level or quest.questLevel,
        objectivesLoaded = quest.objectivesLoaded,
        completionState = completionState,
        isComplete = quest.isComplete == true,
        isDungeon = isDungeon == true,
        dungeonSuffix = dungeonSuffix,
        Objectives = {},
        SpecialObjectives = {},
        Finisher = {NPC={}, GameObject={}},
    }
    for _, objective in ipairs(quest.Objectives or {}) do
        snapshot.Objectives[#snapshot.Objectives + 1] = normalizeObjective(objective)
    end
    for _, objective in pairs(quest.SpecialObjectives or {}) do
        snapshot.SpecialObjectives[#snapshot.SpecialObjectives + 1] = normalizeObjective(objective)
    end
    local finisher = original.Finisher or quest.Finisher or {}
    snapshot.Finisher.NPC = copyValues(finisher.NPC)
    snapshot.Finisher.GameObject = copyValues(finisher.GameObject)
    return snapshot
end

function Database:GetDungeonQuestInfo(questID)
    if type(questID) ~= "number" or not self.db or type(self.db.IsDungeonQuest) ~= "function" then
        return false, nil
    end
    local ok, isDungeon = pcall(self.db.IsDungeonQuest, questID)
    if not ok or isDungeon ~= true then return false, nil end
    local suffix = FQD.L and FQD.L.DUNGEON_SUFFIX or "D"
    if self.questieLib and type(self.questieLib.GetQuestTypeSuffix) == "function" then
        local suffixOK, questieSuffix = pcall(self.questieLib.GetQuestTypeSuffix, self.questieLib, questID)
        if suffixOK and type(questieSuffix) == "string" and questieSuffix ~= "" then suffix = questieSuffix end
    end
    return true, suffix
end

function Database:GetEntitySnapshot(kind, id)
    local entity
    if kind == "monster" or kind == "npc" then entity = self:GetNPC(id)
    elseif kind == "object" then entity = self:GetObject(id) end
    if type(entity) ~= "table" then return nil end
    return {
        id = id,
        name = entity.name or entity.Name,
        spawns = copySpawns(entity.spawns or entity.Spawns),
    }
end

function Database:ParentArea(areaID)
    if type(areaID) ~= "number" then return nil end
    if not self.zones or type(self.zones.GetParentZoneId) ~= "function" then return areaID end
    local ok, parent = pcall(self.zones.GetParentZoneId, self.zones, areaID)
    return ok and parent or areaID
end

function Database:UiMapForArea(areaID)
    if type(areaID) ~= "number" or not self.zones or type(self.zones.GetUiMapIdByAreaId) ~= "function" then return nil end
    local ok, uiMapID = pcall(self.zones.GetUiMapIdByAreaId, self.zones, areaID)
    return ok and uiMapID or nil
end

function Database:GetPlayerWorldPosition()
    if not self.hbd or type(self.hbd.GetPlayerWorldPosition) ~= "function" then return nil end
    local ok, x, y, instance = pcall(self.hbd.GetPlayerWorldPosition, self.hbd)
    if ok then return x, y, instance end
end

function Database:GetWorldCoordinates(x, y, uiMapID)
    if not self.hbd or type(self.hbd.GetWorldCoordinatesFromZone) ~= "function" then return nil end
    local ok, worldX, worldY, instance = pcall(self.hbd.GetWorldCoordinatesFromZone, self.hbd, x, y, uiMapID)
    if ok then return worldX, worldY, instance end
end

function Database:GetMapCoordinates(worldX, worldY, instance, uiMapID)
    if not self.hbd or type(self.hbd.GetZoneCoordinatesFromWorldInstance) ~= "function" then return nil end
    local ok, x, y = pcall(self.hbd.GetZoneCoordinatesFromWorldInstance, self.hbd,
        worldX, worldY, instance, uiMapID, true)
    if ok then return x, y end
end

function Database:OpenWorldMap(uiMapID)
    if not self.questieCompat or type(self.questieCompat.OpenWorldMap) ~= "function" then return false end
    local ok, opened = pcall(self.questieCompat.OpenWorldMap, uiMapID)
    return ok and opened ~= false
end

-- Quest focus is owned entirely by Questie. The FQD only requests transitions
-- through this adapter and never mirrors the selected quest in its own state.
function Database:GetFocusedQuestID()
    local character = Questie and Questie.db and Questie.db.char
    return character and tonumber(character.TrackerFocus) or nil
end

function Database:RefreshQuestIconVisibility(showIcons)
    local callback = self.mapIconVisibility and self.mapIconVisibility.ToggleQuestNotes
    if type(callback) ~= "function" then return false end
    return pcall(callback, showIcons)
end

function Database:SelectQuestFocus(questID)
    if type(questID) ~= "number" or not self.trackerUtils
        or type(self.trackerUtils.FocusQuest) ~= "function" then return false end
    if self:GetFocusedQuestID() ~= questID then
        local ok, focused = pcall(self.trackerUtils.FocusQuest, self.trackerUtils, questID)
        if not ok or focused ~= true then return false end
    end
    return self:RefreshQuestIconVisibility(false)
end

function Database:ClearQuestFocus()
    if not self:GetFocusedQuestID() then return true end
    if not self.trackerUtils or type(self.trackerUtils.UnFocus) ~= "function" then return false end
    local ok = pcall(self.trackerUtils.UnFocus, self.trackerUtils)
    if not ok then return false end
    return self:RefreshQuestIconVisibility(true)
end

function Database:ToggleQuestFocus(questID)
    if type(questID) ~= "number" then return false, false end
    if self:GetFocusedQuestID() == questID then
        return self:ClearQuestFocus(), false
    end
    local focused = self:SelectQuestFocus(questID)
    return focused, focused
end

function Database:OpenQuestLog(questID)
    if not self.trackerUtils or type(self.trackerUtils.ShowQuestLog) ~= "function" then return false end
    if InCombatLockdown and InCombatLockdown() then return false end
    if Questie and Questie.IsForever and InputUtil and InputUtil.IsGamepadUIEnabled
        and InputUtil.IsGamepadUIEnabled() then return false end
    local ok, opened = pcall(self.trackerUtils.ShowQuestLog, self.trackerUtils, {Id=questID})
    return ok and opened ~= false
end

function Database:GetTrackerFontSettings(kind, fallbackSize)
    local profile = Questie and Questie.db and Questie.db.profile
    return profile and profile["trackerFont" .. kind] or nil,
        profile and profile["trackerFontSize" .. kind] or fallbackSize,
        profile and profile.trackerFontOutline or "OUTLINE"
end

function Database:IsTomTomAvailable()
    if self.trackerUtils and type(self.trackerUtils.IsTomTomAvailable) == "function" then
        local ok, available = pcall(self.trackerUtils.IsTomTomAvailable)
        return ok and available == true
    end
    return TomTom ~= nil and type(TomTom.AddWaypoint) == "function"
end

function Database:SetTomTomTarget(title, areaID, x, y)
    if not self.trackerUtils or type(self.trackerUtils.SetTomTomTarget) ~= "function" then return false end
    local ok = pcall(self.trackerUtils.SetTomTomTarget, self.trackerUtils, title, areaID, x, y)
    return ok
end

function Database:IsVendorNPC(id)
    local npc = self:GetNPC(id)
    if not npc then return false end
    local flags = npc.npcFlags or npc.flags
    local vendorFlag = self.db and self.db.npcFlags and self.db.npcFlags.VENDOR
    if type(flags) == "number" and type(vendorFlag) == "number" then
        if bit and bit.band then return bit.band(flags, vendorFlag) == vendorFlag end
        if bit32 and bit32.band then return bit32.band(flags, vendorFlag) == vendorFlag end
    end
    return false
end

function Database:GetAcceptedQuests()
    if not self.trackerData then return {} end
    local ok, refreshResult = pcall(self.trackerData.Refresh)
    if not ok then error("TrackerData.Refresh failed: " .. tostring(refreshResult), 2) end
    local quests = refreshResult
    if type(quests) ~= "table" then
        local readOK, readResult = pcall(self.trackerData.GetQuests)
        if not readOK then error("TrackerData.GetQuests failed: " .. tostring(readResult), 2) end
        quests = readResult
    end
    local snapshots = {}
    for id, quest in pairs(type(quests) == "table" and quests or {}) do
        if type(quest) == "table" then
            local numericID = tonumber(id) or id
            local isDungeon, dungeonSuffix = self:GetDungeonQuestInfo(numericID)
            snapshots[id] = normalizeQuest(id, quest, isDungeon, dungeonSuffix)
        end
    end
    if FQD.Debug then
        local count = 0
        for _ in pairs(snapshots) do count = count + 1 end
        FQD.Debug:Trace("database", "accepted quest records=" .. count)
    end
    return snapshots
end

