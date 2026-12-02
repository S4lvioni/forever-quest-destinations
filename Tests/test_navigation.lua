local failures = 0
local function equal(actual, expected, label)
    if actual ~= expected then
        failures = failures + 1
        io.stderr:write(label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual) .. "\n")
    end
end

local openedMap, shownQuest, waypoint, focusedQuest, cleared, highlightCalls
local FQD = {
    L={OBJECTIVE="Objective", TOMTOM_UNAVAILABLE="TomTom unavailable", NAV_NO_LOCATION="No location"},
    Database={
        UiMapForArea=function(_, areaID) return type(areaID) == "number" and areaID + 1000 or nil end,
        OpenWorldMap=function(_, uiMapID) openedMap = uiMapID; return true end,
        IsTomTomAvailable=function() return true end,
        OpenQuestLog=function(_, questID) shownQuest = questID; return true end,
        SelectQuestFocus=function(_, questID) focusedQuest = questID; return type(questID) == "number" end,
        ToggleQuestFocus=function(_, questID)
            if focusedQuest == questID then focusedQuest = nil else focusedQuest = questID end
            return type(questID) == "number"
        end,
        ClearQuestFocus=function() focusedQuest = nil; return true end,
        SetTomTomTarget=function(_, title, areaID, x, y) waypoint = {title, areaID, x, y}; return true end,
    },
    ZoneResolver={NearestPoint=function(_, points, groupKey)
        for _, point in ipairs(points or {}) do
            if groupKey == nil or point.group == groupKey then return point end
        end
    end, ParentArea=function(_, areaID) return areaID end,
        NearestVendor=function(_, _, itemID)
            if itemID == 3713 then return {id=77, areaID=9, x=55, y=66} end
        end,
    },
    MapHighlight={
        Select=function(_, points, mapID, metadata)
            highlightCalls = (highlightCalls or 0) + 1
            return points and next(points) ~= nil
        end,
        Clear=function() cleared = true end,
    },
    Print=function() end,
}

assert(loadfile("ForeverQuestDestinations/Navigation.lua"))("ForeverQuestDestinations", FQD)

equal(FQD.Navigation:OpenArea(42), true, "area map opens")
equal(openedMap, 1042, "area maps through ZoneDB")
equal(FQD.Navigation:OpenArea("supplies"), false, "synthetic group has no invented map")

equal(FQD.Navigation:OpenQuestLog({id=77}), true, "quest log delegates to adapter")
equal(shownQuest, 77, "quest log keeps accepted quest identity")
equal(FQD.Navigation:OpenQuestOnGroup({id=77}, 51), true, "quest map opens in group context")
equal(openedMap, 1051, "quest map uses clicked group")
equal(focusedQuest, 77, "quest map delegates selection to native Questie focus")
equal(highlightCalls, nil, "quest map does not invoke the FQD renderer")
equal(FQD.Navigation:OpenQuestOnGroup({id=77}, 51), true, "repeated quest selection succeeds")
equal(focusedQuest, nil, "repeated quest selection delegates native deselection")

local objective = {pending=true, text="Target", points={
    {areaID=1, x=10, y=20, group=1}, {areaID=2, x=30, y=40, group=2},
    {areaID=2, x=35, y=45, group=2},
}}
local quest = {id=77, title="Quest", objectives={objective}, finisherPoints={}}
equal(FQD.Navigation:OpenObjective(quest, objective, 2), true, "objective map opens")
equal(openedMap, 1002, "objective uses clicked group point")
equal(focusedQuest, 77, "objective selection focuses its quest natively")
equal(highlightCalls, nil, "objective navigation does not invoke the FQD renderer")

equal(FQD.Navigation:SetObjectiveWaypoint(quest, objective, 1), true, "TomTom waypoint created")
equal(waypoint[2], 1, "waypoint keeps real area")
equal(waypoint[3], 10, "waypoint keeps cached x")
equal(waypoint[4], 20, "waypoint keeps cached y")

local commercial = {pending=true, kind="commercial", itemID=3713, vendors={77}, nearestVendor={areaID=8, x=1, y=2}}
local commercialQuest = {id=91, title="Supplies", objectives={commercial}, finisherPoints={}}
local commercialDestination = FQD.Navigation:ResolveDestination(commercialQuest, commercial, "supplies")
equal(commercialDestination.point.areaID, 9, "commercial navigation uses cached vendor")
equal(FQD.Navigation:OpenObjective(commercialQuest, commercial, "supplies"), true, "commercial vendor map opens")
equal(openedMap, 1009, "commercial objective opens vendor area")

local completed = {pending=false, completed=true, text="Done", points={{areaID=1, x=1, y=1, group=1}}}
local otherRegion = {pending=true, text="Other", points={{areaID=3, x=60, y=70, group=3}}}
local fallbackQuest = {title="Fallback", objectives={completed, objective, otherRegion}, finisherPoints={}}
local fallback = FQD.Navigation:ResolveDestination(fallbackQuest, completed, 2)
equal(fallback.objective, objective, "completed objective falls back inside clicked region")
equal(fallback.fallback, true, "completed objective reports fallback")

local missing = {pending=true, text="Missing", points={}}
fallbackQuest.objectives = {missing, otherRegion}
fallback = FQD.Navigation:ResolveDestination(fallbackQuest, missing, 2)
equal(fallback.objective, otherRegion, "missing objective falls back to another valid region")

local delivery = {areaID=8, x=44, y=55, group=8}
local readyQuest = {id=88, title="Ready", ready=true, objectives={completed}, finisherPoints={delivery}}
fallback = FQD.Navigation:ResolveDestination(readyQuest, completed, 8)
equal(fallback.kind, "finisher", "all completed objectives fall back to finisher")
equal(fallback.point, delivery, "finisher uses cached delivery point")
equal(FQD.Navigation:OpenQuest(readyQuest, 8), true, "ready quest title opens its delivery map")
equal(openedMap, 1008, "ready quest title preserves the clicked delivery region")
equal(focusedQuest, 88, "ready quest delegates finisher rendering to Questie focus")
equal(highlightCalls, nil, "ready quest does not invoke the FQD renderer")

FQD.Navigation:OpenRegion(4)
equal(cleared, true, "region navigation clears previous highlight")
equal(focusedQuest, nil, "region-only navigation clears native Questie focus")

if failures > 0 then os.exit(1) end
print("navigation integration tests: OK")
