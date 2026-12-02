-- Exercises the real ObjectiveResolver and Grouping modules with Questie-shaped fixtures.
-- Run from the repository root with a Lua 5.1-compatible interpreter.
local failures = 0
local function equal(actual, expected, label)
    if actual ~= expected then
        failures = failures + 1
        io.stderr:write(label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual) .. "\n")
    end
end

ForeverQuestDestinationsDB = {commercialMinVendorRegions=2}
local FQD = {
    UNKNOWN_KEY="unknown", SUPPLIES_KEY="supplies",
    L={BUY_SUPPLIES="Buy supplies: %s", SUPPLIES="Shopping and supplies", UNKNOWN="Unknown"},
}

local sources = {
    [3712]={npcDrops={4142}, objectDrops={}, vendors={}},
    -- Forever correction: these vendors are deliberately recorded as npcDrops.
    [3713]={npcDrops={2381, 4897}, objectDrops={}, vendors={}},
}
local vendorNPCs = {[2381]=true, [4897]=true}
FQD.Database = {
    GetItemSourceSnapshot=function(_, id)
        if id == 3712 then return {{id=4142, type="monster", vendor=false}} end
        if id == 3713 then return {
            {id=2381, type="monster", vendor=true},
            {id=4897, type="monster", vendor=true},
        } end
        return {}
    end,
    QueryItem=function(_, id, field) return sources[id] and sources[id][field] end,
    IsVendorNPC=function(_, id) return vendorNPCs[id] == true end,
    GetQuestRewardXP=function() return {status="known", amount=1000, estimated=false} end,
}
local npcAreas = {
    [4142]={Hillsbrad=true}, [2381]={Stormwind=true}, [4897]={Ironforge=true},
    [9999]={Southshore=true},
}
FQD.ZoneResolver = {
    EntityAreas=function(_, kind, id) return npcAreas[id] or {} end,
    EntityPoints=function() return {} end,
    AreasFromSpawns=function() return {} end,
    PointsFromSpawns=function() return {} end,
    ParentArea=function(_, id) return id end,
    NearestWorldDistance=function() return nil end,
    NearestVendor=function(_, ids) return {id=ids[1], name="Vendor"} end,
    AreaName=function(_, id) return id end,
}

assert(loadfile("ForeverQuestDestinations/ObjectiveResolver.lua"))("ForeverQuestDestinations", FQD)
assert(loadfile("ForeverQuestDestinations/Grouping.lua"))("ForeverQuestDestinations", FQD)

local action = {Completed=false, Collected=1, Needed=1}
equal(FQD.ObjectiveResolver:IsPending(action), true, "unfinished 1/1 remains pending")

local quest = {
    name="Comforting Turtle Bisque", level=31, objectivesLoaded=true,
    IsComplete=function() return 0 end,
    Finisher={NPC={9999}, GameObject={}},
    Objectives={
        {Completed=true, Description="Turtle Meat: 10/10", Type="item", Id=3712},
        {Completed=false, Description="Soothing Spices: 0/1", Type="item", Id=3713},
    },
}
local resolved = FQD.Grouping:ResolveQuest(555, quest)
equal(resolved.commercialOnly, true, "commercial-only group")
equal(resolved.zones.supplies, true, "supplies destination")
equal(resolved.zones.Hillsbrad, nil, "completed turtle locations ignored")
equal(resolved.zones.Stormwind, nil, "vendor regions do not multiply groups")
local completedObjective, commercialObjective
for _, objective in ipairs(resolved.objectives) do
    if objective.id == 3712 then completedObjective = objective end
    if objective.id == 3713 then commercialObjective = objective end
end
equal(completedObjective and completedObjective.completed, true, "completed objective retained for green display")
equal(commercialObjective and commercialObjective.label, "Buy supplies: Soothing Spices: 0/1", "commercial label")

quest.Objectives[1].Completed = false
quest.Objectives[1].Description = "Turtle Meat: 9/10"
resolved = FQD.Grouping:ResolveQuest(555, quest)
equal(resolved.zones.Hillsbrad, true, "pending turtle location retained")
equal(resolved.zones.supplies, nil, "mixed quest is not supplies-only")
equal(resolved.zones.Stormwind, nil, "commercial objective never adds vendor zones")

quest.IsComplete = function() return 1 end
quest.Objectives[1].Completed = true
quest.Objectives[2].Completed = true
resolved = FQD.Grouping:ResolveQuest(555, quest)
equal(resolved.ready, true, "completed quest ready")
equal(resolved.zones.Southshore, true, "completed quest moves to turn-in")
equal(resolved.zones.Hillsbrad, nil, "completed source zone removed")
local builtGroups = FQD.Grouping:Build({[555]=quest})
equal(#builtGroups, 1, "ready quest builds one turn-in group")
equal(builtGroups[1].xpKnownTotal, 1000, "group XP is aggregated during grouping")
equal(builtGroups[1].xpQuestCount, 1, "quest contributes once per group")
equal(builtGroups[1].xpUnknownCount, 0, "known XP is not counted as unknown")

FQD.ZoneResolver.NearestWorldDistance = function(_, points)
    return points and points[1] and points[1].distance
end
local sortGroups = {
    {name="Three", quests={1,2,3}, points={{distance=300}}},
    {name="One", quests={1}, points={{distance=100}}},
    {name="Unknown", quests={1,2}, points={}},
}
FQD.Grouping:ApplySort(sortGroups, "count_asc")
equal(sortGroups[1].name, "One", "quest count ascending")
FQD.Grouping:ApplySort(sortGroups, "count_desc")
equal(sortGroups[1].name, "Three", "quest count descending")
FQD.Grouping:ApplySort(sortGroups, "distance_asc")
equal(sortGroups[1].name, "One", "nearest objective first")
equal(sortGroups[3].name, "Unknown", "unknown distance remains last ascending")
FQD.Grouping:ApplySort(sortGroups, "distance_desc")
equal(sortGroups[1].name, "Three", "farthest objective first")
equal(sortGroups[3].name, "Unknown", "unknown distance remains last descending")

local xpGroups = {
    {name="Known low", quests={1}, xpKnownTotal=100, xpQuestCount=1, xpUnknownCount=0},
    {name="Known high", quests={1}, xpKnownTotal=500, xpQuestCount=1, xpUnknownCount=0},
    {name="Unknown", quests={1}, xpKnownTotal=0, xpQuestCount=1, xpUnknownCount=1},
}
FQD.Grouping:ApplySort(xpGroups, "xp_asc")
equal(xpGroups[1].name, "Known low", "XP ascending")
equal(xpGroups[3].name, "Unknown", "unknown XP remains last ascending")
FQD.Grouping:ApplySort(xpGroups, "xp_desc")
equal(xpGroups[1].name, "Known high", "XP descending")
equal(xpGroups[3].name, "Unknown", "unknown XP remains last descending")

if failures > 0 then os.exit(1) end
print("commercial item integration tests: OK")
