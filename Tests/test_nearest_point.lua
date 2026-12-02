local playerX, playerY, playerInstance = 0, 0, 1
local entityReads = 0
local FQD = {
    Database={
        GetPlayerWorldPosition=function() return playerX, playerY, playerInstance end,
        GetWorldCoordinates=function(_, x, y, mapID) return x, y, mapID == 3 and 2 or 1 end,
        UiMapForArea=function(_, areaID) return areaID end,
        ParentArea=function(_, areaID) return areaID end,
        GetEntitySnapshot=function(_, _, id)
            entityReads = entityReads + 1
            if id == 10 then return {name="Far", spawns={[2]={{80, 80}}}} end
            if id == 20 then return {name="Near", spawns={[1]={{10, 10}}}} end
            if id == 30 then return {name="Other continent", spawns={[3]={{1, 1}}}} end
        end,
    },
    L={UNKNOWN="Unknown", SUPPLIES="Supplies"},
    UNKNOWN_KEY="unknown", SUPPLIES_KEY="supplies",
}
C_Map = {GetAreaInfo=function(areaID) return tostring(areaID) end}

assert(loadfile("ForeverQuestDestinations/ZoneResolver.lua"))("ForeverQuestDestinations", FQD)

local far = {areaID=1, x=80, y=80}
local near = {areaID=1, x=10, y=10}
assert(FQD.ZoneResolver:NearestPoint({far, near}, 1) == near, "nearest cached point should win")
assert(FQD.ZoneResolver:NearestPoint({far, near}, 2) == nil, "group filter must reject other regions")
local vendor = FQD.ZoneResolver:NearestVendor({10, 20, 30}, 3713)
assert(vendor.id == 20, "nearest vendor must use world distance across maps in the same instance")
assert(vendor.distance ~= nil, "selected vendor should retain comparable distance")
local readsAfterFirst = entityReads
FQD.ZoneResolver:NearestVendor({30, 20, 10}, 3713)
assert(entityReads == readsAfterFirst, "vendor coordinates should be cached independently of source ordering")
playerX, playerY = 100, 100
assert(FQD.ZoneResolver:ShouldRefreshVendorSelection(50), "significant movement should request reevaluation")
assert(not FQD.ZoneResolver:ShouldRefreshVendorSelection(50), "movement anchor should prevent duplicate refresh")
print("nearest point tests: OK")
