local mapInfoCalls, areaMapCalls = 0, 0
local maps = {
    [10]={mapID=10, mapType=2, parentMapID=947},
    [20]={mapID=20, mapType=2, parentMapID=947},
    [101]={mapID=101, mapType=3, parentMapID=10},
    [102]={mapID=102, mapType=4, parentMapID=101},
    [103]={mapID=103, mapType=5, parentMapID=102},
    [201]={mapID=201, mapType=3, parentMapID=20},
    [999]={mapID=999, mapType=3, parentMapID=0},
}

Enum = {UIMapType={Continent=2}}
C_Map = {
    GetMapInfo=function(uiMapID) mapInfoCalls = mapInfoCalls + 1; return maps[uiMapID] end,
    GetBestMapForUnit=function() return 103 end,
}

local FQD = {Database={
    UiMapForArea=function(_, areaID)
        areaMapCalls = areaMapCalls + 1
        return ({[1]=101, [2]=201, [3]=999})[areaID]
    end,
}}
assert(loadfile("ForeverQuestDestinations/ZoneResolver.lua"))("ForeverQuestDestinations", FQD)

assert(FQD.ZoneResolver:CurrentContinent() == 10,
    "dungeon and micro maps must resolve through parents to the geographic continent")
assert(FQD.ZoneResolver:ContinentForArea(1) == 10, "first area resolves to first continent")
local callsAfterFirstArea = areaMapCalls
assert(FQD.ZoneResolver:ContinentForArea(1) == 10, "area continent cache remains stable")
assert(areaMapCalls == callsAfterFirstArea, "cached area avoids repeated area-to-map queries")
assert(FQD.ZoneResolver:ContinentForArea(2) == 20, "second area resolves to second continent")
assert(FQD.ZoneResolver:ContinentForArea(3) == nil, "map without continent ancestry stays unknown")
assert(FQD.ZoneResolver:ContinentForUiMap(nil) == nil, "missing maps never receive a continent fallback")
assert(mapInfoCalls > 0, "map hierarchy API was consulted")

print("continent hierarchy tests: OK")
