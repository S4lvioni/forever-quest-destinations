local _, FQD = ...
local Navigation = {}
FQD.Navigation = Navigation

-- Temporary evaluation mode: Questie owns every map marker. The former FQD
-- renderer remains loaded and testable, but navigation no longer invokes it.
Navigation.useNativeQuestieRendering = true

function Navigation:IsTomTomAvailable()
    return FQD.Database:IsTomTomAvailable()
end

function Navigation:UiMapForArea(areaID)
    return FQD.Database:UiMapForArea(areaID)
end

function Navigation:OpenArea(areaID)
    local uiMapID = self:UiMapForArea(areaID)
    if not uiMapID then return false, "location" end
    local opened = FQD.Database:OpenWorldMap(uiMapID)
    return opened, opened and nil or "blocked"
end

function Navigation:OpenRegion(areaID)
    if FQD.MapHighlight then FQD.MapHighlight:Clear() end
    FQD.Database:ClearQuestFocus()
    return self:OpenArea(areaID)
end

function Navigation:OpenQuestLog(quest)
    if not quest or not quest.id then return false, "location" end
    local opened = FQD.Database:OpenQuestLog(quest.id)
    return opened, opened and nil or "blocked"
end

local function objectivePoints(objective)
    if not objective then return {} end
    if objective.kind == "commercial" then
        -- Coordinates are cached, but the closest candidate is resolved again at the moment of navigation.
        local vendor = FQD.ZoneResolver:NearestVendor(objective.vendors, objective.itemID) or objective.nearestVendor
        objective.nearestVendor = vendor
        if vendor and type(vendor.areaID) == "number" and type(vendor.x) == "number" and type(vendor.y) == "number" then
            return {{areaID=vendor.areaID, x=vendor.x, y=vendor.y}}
        end
    end
    return objective.points or {}
end

local function pendingObjectives(quest)
    local result = {}
    for _, objective in ipairs(quest and quest.objectives or {}) do
        if objective.pending then result[#result + 1] = objective end
    end
    return result
end

local function pointInGroup(point, groupKey)
    if type(groupKey) ~= "number" then return true end
    return point.areaID == groupKey or FQD.ZoneResolver:ParentArea(point.areaID) == groupKey
end

local function pointsInGroup(objective, groupKey)
    local all, grouped = objectivePoints(objective), {}
    for _, point in ipairs(all) do
        if pointInGroup(point, groupKey) then grouped[#grouped + 1] = point end
    end
    return #grouped > 0 and grouped or all
end

local function objectiveTitle(objective)
    return objective and (objective.label or objective.text)
end

function Navigation:NearestObjectiveDestination(objectives, groupKey)
    local points, owners = {}, {}
    for _, objective in ipairs(objectives or {}) do
        for _, point in ipairs(objectivePoints(objective)) do
            if type(point.areaID) == "number" and type(point.x) == "number" and type(point.y) == "number" then
                points[#points + 1] = point
                owners[point] = objective
            end
        end
    end
    local point = FQD.ZoneResolver:NearestPoint(points, groupKey)
    return point and {point=point, objective=owners[point], kind="objective"} or nil
end

function Navigation:ResolveDestination(quest, clickedObjective, groupKey)
    local pending = pendingObjectives(quest)
    if clickedObjective and clickedObjective.pending then
        local own = self:NearestObjectiveDestination({clickedObjective}, groupKey)
            or self:NearestObjectiveDestination({clickedObjective})
        if own then own.fallback = false; return own end
    end
    local fallback = self:NearestObjectiveDestination(pending, groupKey)
        or self:NearestObjectiveDestination(pending)
    if fallback then fallback.fallback = clickedObjective ~= nil; return fallback end
    if #pending == 0 then
        local point = FQD.ZoneResolver:NearestPoint(quest and quest.finisherPoints, groupKey)
            or FQD.ZoneResolver:NearestPoint(quest and quest.finisherPoints)
        if point then return {point=point, kind="finisher", fallback=clickedObjective ~= nil} end
    end
    return nil
end

function Navigation:QuestHighlightPoints(quest, groupKey)
    local points, seen = {}, {}
    for _, objective in ipairs(pendingObjectives(quest)) do
        for _, point in ipairs(pointsInGroup(objective, groupKey)) do
            if pointInGroup(point, groupKey) then
                local key = string.format("%s:%.3f:%.3f", tostring(point.areaID), point.x, point.y)
                if not seen[key] then seen[key] = true; points[#points + 1] = point end
            end
        end
    end
    if #points == 0 and quest and quest.ready then
        local finisher = FQD.ZoneResolver:NearestPoint(quest.finisherPoints, groupKey)
            or FQD.ZoneResolver:NearestPoint(quest.finisherPoints)
        if finisher then points[1] = finisher end
    end
    return points
end

function Navigation:Highlight(points, areaID, metadata)
    if self.useNativeQuestieRendering then return false end
    local mapID = self:UiMapForArea(areaID)
    if FQD.MapHighlight then return FQD.MapHighlight:Select(points, mapID, metadata) end
    return false
end

function Navigation:QuestHighlightMetadata(quest, groupKey)
    local pending = pendingObjectives(quest)
    return {
        questTitle=quest and quest.title,
        objectiveTitle=#pending == 1 and objectiveTitle(pending[1]) or nil,
        forceHalo=#pending == 0,
    }
end

function Navigation:OpenQuestOnGroup(quest, groupKey)
    local opened, failure = self:OpenArea(groupKey)
    if not opened then return false, failure end
    if FQD.MapHighlight then FQD.MapHighlight:Clear() end
    local focused = FQD.Database:SelectQuestFocus(quest and quest.id)
    if not focused then return false, "focus" end
    return true
end

function Navigation:OpenQuest(quest, groupKey)
    local opened, failure = self:OpenQuestLog(quest)
    if not opened then return false, failure end
    if type(groupKey) == "number" then
        local mapOpened, mapFailure = self:OpenArea(groupKey)
        if not mapOpened then return false, mapFailure end
        if FQD.MapHighlight then FQD.MapHighlight:Clear() end
        local focused = FQD.Database:SelectQuestFocus(quest and quest.id)
        if not focused then return false, "focus" end
    end
    return true
end

function Navigation:OpenObjective(quest, objective, groupKey)
    local destination = self:ResolveDestination(quest, objective, groupKey)
    if not destination then return false, "location" end
    local point = destination.point
    local targetArea = point.areaID
    if type(groupKey) == "number" and FQD.ZoneResolver:ParentArea(point.areaID) == groupKey then
        targetArea = groupKey
    end
    local opened, failure = self:OpenArea(targetArea)
    if not opened then return false, failure end
    local selected = destination.objective or objective
    if FQD.Debug then
        FQD.Debug:Navigation("objective", {quest=quest and quest.id, objective=selected and selected.id,
            group=groupKey, targetArea=targetArea, kind=destination.kind, renderer="questie"})
    end
    if FQD.MapHighlight then FQD.MapHighlight:Clear() end
    if not FQD.Database:SelectQuestFocus(quest and quest.id) then return false, "focus" end
    return true, nil, destination
end

function Navigation:SetObjectiveWaypoint(quest, objective, groupKey)
    if not self:IsTomTomAvailable() then return false, "tomtom" end
    local destination = self:ResolveDestination(quest, objective, groupKey)
    if not destination then return false, "location" end
    local point = destination.point
    local selected = destination.objective or objective
    local title = selected and (selected.label or selected.text) or quest and quest.title or FQD.L.OBJECTIVE
    if FQD.Database:SetTomTomTarget(title, point.areaID, point.x, point.y) then
        return true, nil, destination
    end
    return false, "location"
end

function Navigation:NotifyFallback(destination)
    if destination and destination.fallback then FQD:Print(FQD.L.NAV_FALLBACK) end
end

function Navigation:NotifyFailure(reason)
    if reason == "tomtom" then FQD:Print(FQD.L.TOMTOM_UNAVAILABLE)
    elseif reason == "focus" then FQD:Print(FQD.L.NAV_FOCUS_UNAVAILABLE)
    elseif reason == "blocked" then FQD:Print(FQD.L.NAV_BLOCKED)
    else FQD:Print(FQD.L.NAV_NO_LOCATION) end
end
