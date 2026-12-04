local failures = 0
local function equal(actual, expected, label)
    if actual ~= expected then
        failures = failures + 1
        io.stderr:write(label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual) .. "\n")
    end
end

local rawObjective = {
    Description="Target: 0/1", Completed=false, Collected=0, Needed=1,
    enrichment={Type="monster", Id=42, Coordinates={[7]={{20, 30}}}},
}
local rawItemObjective = {
    Description="Drop: 0/1", Completed=false, Collected=0, Needed=1,
    enrichment={Type="item", Id=1, spawnList={
        [42]={Spawns={[7]={{10, 20}, {11, 21}, {12, 22}, {13, 23}}}},
    }},
}
local rawQuest = {
    name="Adapter Quest", level=33, objectivesLoaded=true, completionState=0, isComplete=false,
    Objectives={rawObjective, rawItemObjective}, SpecialObjectives={},
    enrichment={Finisher={NPC={99}, GameObject={}}},
}
local rawNPC = {name="Vendor", spawns={[7]={{40, 50}}}, npcFlags=1}
local itemSources = {vendors={99}, npcDrops={42}, objectDrops={}}
local composedItem = {Sources={{Id=42, Type="monster"}, {Id=99, Type="monster", Vendor=true}}}
local openedMap, openedQuest, waypoint, visibility

Questie = {db={char={TrackerFocus=nil}}}

local modules = {
    QuestieDB={
        npcFlags={VENDOR=1},
        IsDungeonQuest=function(id) return id == 123 end,
        GetItem=function(_, id) return id == 1 and composedItem or nil end,
        GetNPC=function(_, id) return id == 99 and rawNPC or nil end,
        GetObject=function() return nil end,
        QueryItemSingle=function(id, field) return itemSources[field] end,
    },
    ZoneDB={
        GetParentZoneId=function(_, areaID) return areaID end,
        GetUiMapIdByAreaId=function(_, areaID) return areaID + 100 end,
    },
    TrackerData={Refresh=function() return {[123]=rawQuest} end},
    HBD={
        GetPlayerWorldPosition=function() return 1, 2, 3 end,
        GetWorldCoordinatesFromZone=function(_, x, y) return x, y, 3 end,
        GetZoneCoordinatesFromWorldInstance=function(_, x, y) return x, y end,
    },
    QuestieCompat={OpenWorldMap=function(uiMapID) openedMap=uiMapID; return true end},
    TrackerUtils={
        ShowQuestLog=function(_, quest) openedQuest=quest.Id end,
        FocusQuest=function(_, questID) Questie.db.char.TrackerFocus=questID; return true end,
        UnFocus=function() Questie.db.char.TrackerFocus=nil end,
        IsTomTomAvailable=function() return true end,
        SetTomTomTarget=function(_, title, areaID, x, y) waypoint={title,areaID,x,y} end,
    },
    MapIconVisibility={ToggleQuestNotes=function(showIcons) visibility=showIcons end},
    QuestieLib={GetQuestTypeSuffix=function(_, id) return id == 123 and "M" or "" end},
}

local FQD = {ImportQuestie=function(_, name) return modules[name] end}
assert(loadfile("ForeverQuestDestinations/Database.lua"))("ForeverQuestDestinations", FQD)
FQD.Database:Initialize()

local quests = FQD.Database:GetAcceptedQuests()
local quest = quests[123]
equal(quest.id, 123, "quest id normalized")
equal(quest.source, nil, "raw quest reference not retained")
equal(quest.enrichment, nil, "quest enrichment not retained")
equal(quest.Objectives[1].Type, "monster", "objective type normalized")
equal(quest.Objectives[1].Id, 42, "objective id normalized")
equal(quest.Objectives[1].enrichment, nil, "objective enrichment not retained")
equal(#quest.Objectives[2].ResolvedCoordinates[7], 4, "resolved Questie spawnList is normalized")
equal(quest.Finisher.NPC[1], 99, "finisher ids copied")
equal(quest.isDungeon, true, "dungeon classification copied from QuestieDB")
equal(quest.dungeonSuffix, "M", "localized Questie dungeon suffix copied")
equal(FQD.Database:GetDungeonQuestInfo(124), false, "common quest is not classified as dungeon")

quest.Objectives[1].Coordinates[7][1][1] = 88
equal(rawObjective.enrichment.Coordinates[7][1][1], 20, "objective coordinates do not share storage")
quest.Objectives[2].ResolvedCoordinates[7][1][1] = 77
equal(rawItemObjective.enrichment.spawnList[42].Spawns[7][1][1], 10, "resolved spawnList does not share storage")
quest.Finisher.NPC[1] = 77
equal(rawQuest.enrichment.Finisher.NPC[1], 99, "finisher list does not share storage")

local entity = FQD.Database:GetEntitySnapshot("monster", 99)
entity.spawns[7][1][1] = 66
equal(rawNPC.spawns[7][1][1], 40, "entity coordinates do not share storage")
local vendors = FQD.Database:QueryItem(1, "vendors")
vendors[1] = 55
equal(itemSources.vendors[1], 99, "item source list does not share storage")
local composedSources = FQD.Database:GetItemSourceSnapshot(1)
equal(#composedSources, 2, "composed item sources copied")
local composedVendor
for _, source in ipairs(composedSources) do if source.id == 99 then composedVendor = source end end
equal(composedVendor and composedVendor.vendor, true, "composed vendor identity retained")
composedSources[1].id = 77
equal(composedItem.Sources[1].Id, 42, "composed sources do not share storage")

equal(FQD.Database:OpenWorldMap(107), true, "map adapter opens")
equal(openedMap, 107, "map id forwarded")
equal(FQD.Database:OpenQuestLog(123), true, "quest log adapter opens")
equal(openedQuest, 123, "quest id forwarded in owned table")
equal(FQD.Database:SelectQuestFocus(123), true, "native quest focus selected")
equal(FQD.Database:GetFocusedQuestID(), 123, "focus is read from Questie state")
equal(visibility, false, "focused visibility delegated to Questie")
equal(FQD.Database:ToggleQuestFocus(123), true, "native quest focus toggled")
equal(FQD.Database:GetFocusedQuestID(), nil, "toggle clears Questie-owned focus")
equal(visibility, true, "unfocused visibility delegated to Questie")
equal(FQD.Database:SetTomTomTarget("Target", 7, 20, 30), true, "TomTom adapter delegates")
equal(waypoint[2], 7, "TomTom area forwarded")

ForeverQuestDestinationsDB = {commercialMinVendorRegions=2, sortMode="count_desc"}
FQD.UNKNOWN_KEY, FQD.SUPPLIES_KEY = "unknown", "supplies"
FQD.L = {
    UNKNOWN="Unknown", SUPPLIES="Supplies", BUY_SUPPLIES="Buy supplies: %s",
    OBJECTIVE="Objective", TOMTOM_UNAVAILABLE="TomTom unavailable", NAV_NO_LOCATION="No location",
}
C_Map = {GetAreaInfo=function(areaID) return tostring(areaID) end}
assert(loadfile("ForeverQuestDestinations/ZoneResolver.lua"))("ForeverQuestDestinations", FQD)
assert(loadfile("ForeverQuestDestinations/ObjectiveResolver.lua"))("ForeverQuestDestinations", FQD)
assert(loadfile("ForeverQuestDestinations/Grouping.lua"))("ForeverQuestDestinations", FQD)
assert(loadfile("ForeverQuestDestinations/Navigation.lua"))("ForeverQuestDestinations", FQD)
local _, resolvedQuests = FQD.Grouping:Build(quests)
equal(resolvedQuests[123].id, 123, "normalized quest survives grouping")
equal(resolvedQuests[123].source, nil, "grouped quest retains no Questie object")
equal(resolvedQuests[123].isDungeon, true, "dungeon classification survives grouping")
equal(resolvedQuests[123].dungeonSuffix, "M", "dungeon suffix survives grouping")
equal(#resolvedQuests[123].objectives[2].points >= 4, true, "resolved item spawns survive and merge with fallback sources")
equal(FQD.Navigation:OpenQuestLog(resolvedQuests[123]), true, "grouped quest opens through id-only adapter")
equal(openedQuest, 123, "group-to-navigation flow forwards quest id")

if failures > 0 then os.exit(1) end
print("Questie adapter isolation tests: OK")
