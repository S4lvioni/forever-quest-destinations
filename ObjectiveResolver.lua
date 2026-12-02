local _, FQD = ...
local ObjectiveResolver = {}
FQD.ObjectiveResolver = ObjectiveResolver

local function merge(target, source)
    for key in pairs(source or {}) do target[key] = true end
end

local function list(value)
    return type(value) == "table" and value or {}
end

local function append(target, source)
    for _, value in ipairs(source or {}) do target[#target + 1] = value end
end

function ObjectiveResolver:IsPending(objective)
    if not objective then return false end
    -- Finished is authoritative on Forever for action objectives that temporarily report 1/1.
    if objective.Completed ~= nil then return objective.Completed ~= true end
    if objective.isCompleted ~= nil then return objective.isCompleted ~= true end
    if objective.Finished ~= nil then return objective.Finished ~= true end
    if objective.finished ~= nil then return objective.finished ~= true end
    local needed = tonumber(objective.Needed or objective.numRequired)
    local collected = tonumber(objective.Collected or objective.numFulfilled)
    return not (needed and needed > 0 and collected and collected >= needed)
end

function ObjectiveResolver:ItemSources(itemID)
    local vendorSet, monsterSet, objectSet = {}, {}, {}
    local vendors, monsters, objects = {}, {}, {}
    local composed = FQD.Database.GetItemSourceSnapshot and FQD.Database:GetItemSourceSnapshot(itemID) or {}
    if #composed > 0 then
        for _, source in ipairs(composed) do
            if source.type == "object" then
                if not objectSet[source.id] then objectSet[source.id] = true; objects[#objects + 1] = source.id end
            elseif source.vendor then
                if not vendorSet[source.id] then vendorSet[source.id] = true; vendors[#vendors + 1] = source.id end
            elseif not monsterSet[source.id] then
                monsterSet[source.id] = true; monsters[#monsters + 1] = source.id
            end
        end
        return vendors, monsters, objects, "questie-composed"
    end

    -- Compatibility fallback for Questie variants without Item.Sources.
    for _, npcID in pairs(list(FQD.Database:QueryItem(itemID, "vendors"))) do
        if not vendorSet[npcID] then vendorSet[npcID] = true; vendors[#vendors + 1] = npcID end
    end
    for _, npcID in pairs(list(FQD.Database:QueryItem(itemID, "npcDrops"))) do
        if FQD.Database:IsVendorNPC(npcID) then
            if not vendorSet[npcID] then vendorSet[npcID] = true; vendors[#vendors + 1] = npcID end
        elseif not monsterSet[npcID] then
            monsterSet[npcID] = true; monsters[#monsters + 1] = npcID
        end
    end
    for _, objectID in pairs(list(FQD.Database:QueryItem(itemID, "objectDrops"))) do
        if not objectSet[objectID] then objectSet[objectID] = true; objects[#objects + 1] = objectID end
    end
    return vendors, monsters, objects, "raw-fallback"
end

function ObjectiveResolver:ClassifyItem(itemID)
    local vendors, monsters, objects, sourceMode = self:ItemSources(itemID)
    local vendorAreas = {}
    for _, npcID in ipairs(vendors) do
        merge(vendorAreas, FQD.ZoneResolver:EntityAreas("monster", npcID))
    end
    local vendorRegionCount = 0
    for _ in pairs(vendorAreas) do vendorRegionCount = vendorRegionCount + 1 end
    local minRegions = ForeverQuestDestinationsDB and ForeverQuestDestinationsDB.commercialMinVendorRegions or 2
    local commercial = #vendors > 0 and vendorRegionCount >= minRegions
    -- A broadly sold commodity remains commercial even if the DB contains incidental drops.
    return {
        kind = commercial and "commercial" or "location",
        itemID = itemID,
        vendors = vendors,
        monsters = monsters,
        objects = objects,
        vendorAreas = vendorAreas,
        vendorRegionCount = vendorRegionCount,
        sourceMode = sourceMode,
    }
end

function ObjectiveResolver:Resolve(objective)
    local kind = objective.Type or objective.type
    local id = objective.Id
    local text = objective.Description or objective.text or objective.Text or "?"
    if not self:IsPending(objective) then
        return {pending=false, completed=true, ignored=true, reason="completed", type=kind, id=id, text=text}
    end
    local result = {
        pending = true,
        type = kind,
        id = id,
        text = text,
        zones = {},
        points = {},
    }
    if kind == "item" and id then
        local classification = self:ClassifyItem(id)
        for key, value in pairs(classification) do result[key] = value end
        if result.kind == "commercial" then
            result.label = string.format(FQD.L.BUY_SUPPLIES, result.text)
            result.nearestVendor = FQD.ZoneResolver:NearestVendor(result.vendors, result.itemID)
            return result
        end
        -- Questie already resolves corrected item sources into spawnList. Prefer that normalized copy so
        -- faction fixes and composed drop tables are not reconstructed differently by the FQD.
        if type(objective.ResolvedCoordinates) == "table" and next(objective.ResolvedCoordinates) then
            merge(result.zones, FQD.ZoneResolver:AreasFromSpawns(objective.ResolvedCoordinates))
            append(result.points, FQD.ZoneResolver:PointsFromSpawns(objective.ResolvedCoordinates))
        end
        for _, npcID in ipairs(result.monsters) do
            merge(result.zones, FQD.ZoneResolver:EntityAreas("monster", npcID))
            append(result.points, FQD.ZoneResolver:EntityPoints("monster", npcID))
        end
        for _, objectID in ipairs(result.objects) do
            merge(result.zones, FQD.ZoneResolver:EntityAreas("object", objectID))
            append(result.points, FQD.ZoneResolver:EntityPoints("object", objectID))
        end
        -- A non-common vendor is a specific valid source and may define a destination.
        for _, npcID in ipairs(result.vendors) do
            merge(result.zones, FQD.ZoneResolver:EntityAreas("monster", npcID))
            append(result.points, FQD.ZoneResolver:EntityPoints("monster", npcID))
        end
    elseif kind == "monster" or kind == "npc" then
        merge(result.zones, FQD.ZoneResolver:EntityAreas("monster", id))
        append(result.points, FQD.ZoneResolver:EntityPoints("monster", id))
    elseif kind == "object" then
        merge(result.zones, FQD.ZoneResolver:EntityAreas("object", id))
        append(result.points, FQD.ZoneResolver:EntityPoints("object", id))
    elseif kind == "killcredit" and objective.IdList then
        for _, npcID in pairs(objective.IdList) do
            merge(result.zones, FQD.ZoneResolver:EntityAreas("monster", npcID))
            append(result.points, FQD.ZoneResolver:EntityPoints("monster", npcID))
        end
    elseif type(objective.Coordinates) == "table" then
        merge(result.zones, FQD.ZoneResolver:AreasFromSpawns(objective.Coordinates))
        append(result.points, FQD.ZoneResolver:PointsFromSpawns(objective.Coordinates))
    end
    return result
end

