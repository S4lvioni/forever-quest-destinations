local _, FQD = ...
local ZoneResolver = {}
FQD.ZoneResolver = ZoneResolver
ZoneResolver.vendorCandidateCache = {}
ZoneResolver.continentByUiMap = {}
ZoneResolver.continentByArea = {}

local function continentMapType()
    return Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2
end

function ZoneResolver:ContinentForUiMap(uiMapID)
    uiMapID = tonumber(uiMapID)
    if not uiMapID then return nil end
    if self.continentByUiMap[uiMapID] then return self.continentByUiMap[uiMapID] end
    if not C_Map or type(C_Map.GetMapInfo) ~= "function" then return nil end
    local current, visited, path = uiMapID, {}, {}
    while current and current ~= 0 and not visited[current] do
        visited[current] = true
        path[#path + 1] = current
        local ok, info = pcall(C_Map.GetMapInfo, current)
        if not ok or type(info) ~= "table" then return nil end
        if info.mapType == continentMapType() then
            local continent = tonumber(info.mapID) or current
            for _, mapID in ipairs(path) do self.continentByUiMap[mapID] = continent end
            return continent
        end
        local parent = tonumber(info.parentMapID)
        if not parent or parent == current then return nil end
        current = parent
    end
    return nil
end

function ZoneResolver:CurrentContinent()
    if not C_Map or type(C_Map.GetBestMapForUnit) ~= "function" then return nil end
    local ok, uiMapID = pcall(C_Map.GetBestMapForUnit, "player")
    if not ok then return nil end
    return self:ContinentForUiMap(uiMapID)
end

function ZoneResolver:ContinentForArea(areaID)
    areaID = tonumber(areaID)
    if not areaID then return nil end
    if self.continentByArea[areaID] then return self.continentByArea[areaID] end
    local continent = self:ContinentForUiMap(FQD.Database:UiMapForArea(areaID))
    if continent then self.continentByArea[areaID] = continent end
    return continent
end

local function addArea(result, areaID)
    areaID = tonumber(areaID)
    if not areaID then return end
    local parent = FQD.Database:ParentArea(areaID) or areaID
    result[parent] = true
end

function ZoneResolver:ParentArea(areaID)
    local result = {}
    addArea(result, areaID)
    return next(result)
end

function ZoneResolver:AreasFromSpawns(spawns)
    local result = {}
    if type(spawns) ~= "table" then return result end
    for areaID, coordinates in pairs(spawns) do
        if type(areaID) == "number" and type(coordinates) == "table" and next(coordinates) then
            addArea(result, areaID)
        end
    end
    return result
end

function ZoneResolver:AreasFromEntity(entity)
    return self:AreasFromSpawns(entity and (entity.spawns or entity.Spawns))
end

function ZoneResolver:PointsFromSpawns(spawns)
    local points = {}
    if type(spawns) ~= "table" then return points end
    for areaID, coordinates in pairs(spawns) do
        if type(areaID) == "number" and type(coordinates) == "table" then
            for _, coordinate in pairs(coordinates) do
                if type(coordinate) == "table" and type(coordinate[1]) == "number" and type(coordinate[2]) == "number" then
                    points[#points + 1] = {areaID=areaID, x=coordinate[1], y=coordinate[2]}
                end
            end
        end
    end
    return points
end

function ZoneResolver:EntityPoints(kind, id)
    local entity = FQD.Database:GetEntitySnapshot(kind, id)
    return self:PointsFromSpawns(entity and entity.spawns)
end

local function nearestWorldPoint(points)
    local playerX, playerY, playerInstance = FQD.Database:GetPlayerWorldPosition()
    if not (playerX and playerY and playerInstance) then return nil, nil end
    local bestDistance, bestPoint
    for _, point in ipairs(points or {}) do
        local mapID = FQD.Database:UiMapForArea(point.areaID)
        if mapID then
            local x, y, instance = FQD.Database:GetWorldCoordinates(point.x / 100, point.y / 100, mapID)
            if x and y and instance == playerInstance then
                local distance = math.sqrt((x - playerX) ^ 2 + (y - playerY) ^ 2)
                if not bestDistance or distance < bestDistance then
                    bestDistance, bestPoint = distance, point
                end
            end
        end
    end
    return bestDistance, bestPoint
end

function ZoneResolver:NearestWorldDistance(points)
    return nearestWorldPoint(points)
end

function ZoneResolver:NearestPoint(points, groupKey)
    local candidates = {}
    for _, point in ipairs(points or {}) do
        if type(point.areaID) == "number" and type(point.x) == "number" and type(point.y) == "number"
            and (type(groupKey) ~= "number" or self:ParentArea(point.areaID) == groupKey) then
            candidates[#candidates + 1] = point
        end
    end
    local _, nearest = nearestWorldPoint(candidates)
    return nearest or candidates[1]
end

function ZoneResolver:AreaName(areaID)
    if areaID == FQD.UNKNOWN_KEY then return FQD.L.UNKNOWN end
    if areaID == FQD.SUPPLIES_KEY then return FQD.L.SUPPLIES end
    if C_Map and type(C_Map.GetAreaInfo) == "function" then
        local ok, name = pcall(C_Map.GetAreaInfo, areaID)
        if ok and name and name ~= "" then return name end
    end
    return tostring(areaID)
end

function ZoneResolver:EntityAreas(kind, id)
    local entity = FQD.Database:GetEntitySnapshot(kind, id)
    return self:AreasFromEntity(entity)
end

local function vendorCacheKey(vendorIDs)
    local ids = {}
    for _, npcID in ipairs(type(vendorIDs) == "table" and vendorIDs or {}) do
        if type(npcID) == "number" then ids[#ids + 1] = npcID end
    end
    table.sort(ids)
    return table.concat(ids, ","), ids
end

function ZoneResolver:GetVendorCandidates(vendorIDs)
    local key, ids = vendorCacheKey(vendorIDs)
    if key == "" then return {}, {"no vendor IDs"} end
    if self.vendorCandidateCache[key] then return self.vendorCandidateCache[key].candidates, self.vendorCandidateCache[key].reasons end
    local candidates, reasons = {}, {}
    for _, npcID in ipairs(ids) do
        local npc = FQD.Database:GetEntitySnapshot("monster", npcID)
        if not npc then
            reasons[#reasons + 1] = tostring(npcID) .. ": missing NPC data"
        else
            local found = false
            for areaID, coordinates in pairs(npc.spawns or {}) do
                local mapID = FQD.Database:UiMapForArea(areaID)
                for _, coordinate in ipairs(coordinates or {}) do
                    local x, y = coordinate[1], coordinate[2]
                    if mapID and type(x) == "number" and type(y) == "number" then
                        found = true
                        candidates[#candidates + 1] = {
                            id=npcID, name=npc.name, areaID=areaID, mapID=mapID, x=x, y=y,
                        }
                    end
                end
            end
            if not found then reasons[#reasons + 1] = tostring(npcID) .. ": no usable coordinates" end
        end
    end
    self.vendorCandidateCache[key] = {candidates=candidates, reasons=reasons}
    return candidates, reasons
end

local function traceVendor(itemID, candidates, reasons, selected)
    if not (ForeverQuestDestinationsDB and ForeverQuestDestinationsDB.debug and FQD.Debug) then return end
    FQD.Debug:Trace("vendor", "item=" .. tostring(itemID) .. ", candidates=" .. tostring(#candidates))
    for _, candidate in ipairs(candidates) do
        FQD.Debug:Trace("vendor", string.format("npc=%s %s area=%s map=%s x=%.2f y=%.2f distance=%s exclusion=%s",
            tostring(candidate.id), tostring(candidate.name), tostring(candidate.areaID), tostring(candidate.mapID),
            candidate.x, candidate.y, candidate.distance and string.format("%.1f", candidate.distance) or "n/a",
            tostring(candidate.exclusion or "none")))
    end
    for _, reason in ipairs(reasons) do FQD.Debug:Trace("vendor", "excluded=" .. reason) end
    FQD.Debug:Trace("vendor", "selected=" .. (selected and (tostring(selected.id) .. " " .. tostring(selected.name)) or "none"))
end

function ZoneResolver:NearestVendor(vendorIDs, itemID)
    local sourceCandidates, reasons = self:GetVendorCandidates(vendorIDs)
    local candidates = {}
    local playerX, playerY, playerInstance = FQD.Database:GetPlayerWorldPosition()
    local best, bestDistance, fallback
    for _, source in ipairs(sourceCandidates) do
        local candidate = {
            id=source.id, name=source.name, areaID=source.areaID, mapID=source.mapID, x=source.x, y=source.y,
        }
        candidates[#candidates + 1] = candidate
        fallback = fallback or candidate
        local worldX, worldY, instance = FQD.Database:GetWorldCoordinates(source.x / 100, source.y / 100, source.mapID)
        if not (worldX and worldY and instance) then
            candidate.exclusion = "world conversion unavailable"
        elseif not (playerX and playerY and playerInstance) then
            candidate.exclusion = "player position unavailable"
        elseif instance ~= playerInstance then
            candidate.exclusion = "different instance"
        else
            candidate.distance = math.sqrt((worldX - playerX) ^ 2 + (worldY - playerY) ^ 2)
            if not bestDistance or candidate.distance < bestDistance then
                best, bestDistance = candidate, candidate.distance
            end
        end
    end
    if playerX and playerY and playerInstance then
        self.vendorPlayerAnchor = {x=playerX, y=playerY, instance=playerInstance}
    end
    local selected = best or fallback
    traceVendor(itemID, candidates, reasons, selected)
    return selected
end

function ZoneResolver:ShouldRefreshVendorSelection(threshold)
    local anchor = self.vendorPlayerAnchor
    if not anchor then return false end
    local x, y, instance = FQD.Database:GetPlayerWorldPosition()
    if not (x and y and instance) then return false end
    local changed = instance ~= anchor.instance
        or math.sqrt((x - anchor.x) ^ 2 + (y - anchor.y) ^ 2) >= (tonumber(threshold) or 500)
    if changed then self.vendorPlayerAnchor = {x=x, y=y, instance=instance} end
    return changed
end

