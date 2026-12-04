local _, FQD = ...
local Grouping = {}
FQD.Grouping = Grouping

local function append(target, source)
    for _, value in ipairs(source or {}) do target[#target + 1] = value end
end

local function addGroup(groups, key, quest)
    local group = groups[key]
    if not group then
        group = {key=key, name=FQD.ZoneResolver:AreaName(key), quests={}, seen={}, points={},
            xpKnownTotal=0, xpUnknownCount=0, xpEstimatedCount=0, xpQuestCount=0, sharedQuestCount=0}
        groups[key] = group
    end
    if not group.seen[quest.id] then
        group.seen[quest.id] = true
        group.quests[#group.quests + 1] = quest
        group.xpQuestCount = group.xpQuestCount + 1
        if quest.rewardXPStatus == "known" and type(quest.rewardXP) == "number" then
            group.xpKnownTotal = group.xpKnownTotal + quest.rewardXP
            if quest.rewardXPEstimated then group.xpEstimatedCount = group.xpEstimatedCount + 1 end
        else
            group.xpUnknownCount = group.xpUnknownCount + 1
        end
        if (quest.regionCount or 0) > 1 then group.sharedQuestCount = group.sharedQuestCount + 1 end
        for _, objective in ipairs(quest.objectives or {}) do
            if objective.pending then
                if key == FQD.SUPPLIES_KEY and objective.kind == "commercial" and objective.nearestVendor then
                    group.points[#group.points + 1] = objective.nearestVendor
                end
                for _, point in ipairs(objective.points or {}) do
                    if FQD.ZoneResolver:ParentArea(point.areaID) == key then
                        group.points[#group.points + 1] = point
                    end
                end
            end
        end
    end
end

function Grouping:ApplySort(groups, mode)
    mode = mode or "count_desc"
    local distanceMode = mode == "distance_asc" or mode == "distance_desc"
    if distanceMode then
        for _, group in ipairs(groups or {}) do
            group.distance = FQD.ZoneResolver:NearestWorldDistance(group.points)
        end
    end
    table.sort(groups, function(a, b)
        if mode == "count_asc" and #a.quests ~= #b.quests then return #a.quests < #b.quests end
        if mode == "count_desc" and #a.quests ~= #b.quests then return #a.quests > #b.quests end
        if distanceMode then
            if a.distance ~= nil and b.distance == nil then return true end
            if a.distance == nil and b.distance ~= nil then return false end
            if a.distance ~= nil and b.distance ~= nil and a.distance ~= b.distance then
                if mode == "distance_asc" then return a.distance < b.distance end
                return a.distance > b.distance
            end
        end
        if mode == "xp_asc" or mode == "xp_desc" then
            local aKnown = (a.xpQuestCount or 0) > (a.xpUnknownCount or 0)
            local bKnown = (b.xpQuestCount or 0) > (b.xpUnknownCount or 0)
            if aKnown ~= bKnown then return aKnown end
            local aXP, bXP = a.xpKnownTotal or 0, b.xpKnownTotal or 0
            if aXP ~= bXP then
                if mode == "xp_asc" then return aXP < bXP end
                return aXP > bXP
            end
        end
        return a.name < b.name
    end)
    return groups
end

local function addFinisherData(resolved, quest)
    local finisher = quest.Finisher or {}
    for _, npcID in pairs(finisher.NPC or {}) do
        for areaID in pairs(FQD.ZoneResolver:EntityAreas("monster", npcID)) do resolved.zones[areaID] = true end
        append(resolved.finisherPoints, FQD.ZoneResolver:EntityPoints("monster", npcID))
    end
    for _, objectID in pairs(finisher.GameObject or {}) do
        for areaID in pairs(FQD.ZoneResolver:EntityAreas("object", objectID)) do resolved.zones[areaID] = true end
        append(resolved.finisherPoints, FQD.ZoneResolver:EntityPoints("object", objectID))
    end
end

function Grouping:ResolveQuest(id, quest)
    local reward = FQD.Database and FQD.Database.GetQuestRewardXP
        and FQD.Database:GetQuestRewardXP(id) or {status="unknown"}
    local resolved = {
        id=id,
        title=quest.name or quest.title or (C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id)) or tostring(id),
        level=quest.level or quest.questLevel,
        isDungeon=quest.isDungeon == true, dungeonSuffix=quest.dungeonSuffix,
        objectives={}, zones={}, finisherPoints={}, commercialOnly=false, ready=false,
        rewardXP=reward.amount, rewardXPStatus=reward.status or "unknown", rewardXPEstimated=reward.estimated == true,
    }
    local state = quest.completionState
    if state == nil and type(quest.IsComplete) == "function" then state = quest:IsComplete() end
    local questComplete = state == 1 or quest.isComplete == true
    local pending, commercial = 0, 0
    if not questComplete then
        for _, objective in pairs(quest.Objectives or {}) do
            local item = FQD.ObjectiveResolver:Resolve(objective)
            if item.pending then
                pending = pending + 1
                if item.kind == "commercial" then commercial = commercial + 1
                else for areaID in pairs(item.zones or {}) do resolved.zones[areaID] = true end end
            end
            resolved.objectives[#resolved.objectives + 1] = item
        end
        for _, objective in pairs(quest.SpecialObjectives or {}) do
            local item = FQD.ObjectiveResolver:Resolve(objective)
            if item.pending then
                pending = pending + 1
                if item.kind == "commercial" then commercial = commercial + 1
                else for areaID in pairs(item.zones or {}) do resolved.zones[areaID] = true end end
            end
            resolved.objectives[#resolved.objectives + 1] = item
        end
    end
    -- No pending objective means the mission belongs exclusively to its turn-in destination.
    if questComplete or (pending == 0 and quest.objectivesLoaded ~= false) then
        resolved.ready = true
        addFinisherData(resolved, quest)
    elseif pending == 0 then
        resolved.zones[FQD.UNKNOWN_KEY] = true
    elseif pending == commercial then
        resolved.commercialOnly = true
        resolved.zones = {[FQD.SUPPLIES_KEY]=true}
    elseif not next(resolved.zones) then
        resolved.zones[FQD.UNKNOWN_KEY] = true
    end
    if not next(resolved.zones) then resolved.zones[FQD.UNKNOWN_KEY] = true end
    resolved.regionCount = 0
    for _ in pairs(resolved.zones) do resolved.regionCount = resolved.regionCount + 1 end
    return resolved
end

function Grouping:Build(quests)
    local groups, unique, resolvedList = {}, {}, {}
    local profiler = FQD.Profiler and FQD.Profiler.enabled and FQD.Profiler or nil
    local resolutionStart = profiler and profiler:Now() or 0
    for id, quest in pairs(quests or {}) do
        local resolved = self:ResolveQuest(id, quest)
        unique[id] = resolved
        resolvedList[#resolvedList + 1] = resolved
    end
    if profiler then profiler:Record("objective resolution", profiler:Now() - resolutionStart) end

    local groupingStart = profiler and profiler:Now() or 0
    for _, resolved in ipairs(resolvedList) do
        for areaID in pairs(resolved.zones) do addGroup(groups, areaID, resolved) end
    end
    if profiler then profiler:Record("grouping", profiler:Now() - groupingStart) end

    local sortingStart = profiler and profiler:Now() or 0
    local ordered = {}
    for _, group in pairs(groups) do
        group.seen = nil
        table.sort(group.quests, function(a, b)
            if a.ready ~= b.ready then return a.ready end
            if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end
            return a.title < b.title
        end)
        ordered[#ordered + 1] = group
    end
    self:ApplySort(ordered, ForeverQuestDestinationsDB and ForeverQuestDestinationsDB.sortMode)
    if profiler then profiler:Record("sorting", profiler:Now() - sortingStart) end
    return ordered, unique
end

