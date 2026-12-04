local failures = 0
local function equal(actual, expected, label)
    if actual ~= expected then
        failures = failures + 1
        io.stderr:write(label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual) .. "\n")
    end
end

local continentByArea = {[1]=100, [2]=200, [3]=100}
local FQD = {L={DUNGEON_SUFFIX="M", QUEST_CLICK="Open quest", DUNGEON_MAP_LIMITATION="Dungeon warning"},
    SUPPLIES_KEY="supplies", UNKNOWN_KEY="unknown", ZoneResolver={
    ParentArea=function(_, areaID) return areaID end,
    ContinentForArea=function(_, areaID) return continentByArea[areaID] end,
}}
assert(loadfile("ForeverQuestDestinations/Tracker.lua"))("ForeverQuestDestinations", FQD)
local helpers = FQD.Tracker._Test

equal(helpers.NormalizeFontSizeOffset(-2), 0, "font offset clamps low")
equal(helpers.NormalizeFontSizeOffset(2.9), 2, "font offset is integral")
equal(helpers.NormalizeFontSizeOffset(9), 4, "font offset clamps high")

equal(helpers.FormatAbbreviatedNumber(999), "999", "small XP remains exact")
equal(helpers.FormatAbbreviatedNumber(1250), "1.25k", "thousands are abbreviated")
equal(helpers.FormatAbbreviatedNumber(12500), "12.5k", "large thousands keep useful precision")
equal(helpers.FormatAbbreviatedNumber(2500000), "2.5m", "millions are abbreviated")
equal(helpers.FormatExactNumber(1234567), "1,234,567", "exact fallback groups digits")

equal(helpers.FormatRegionXP({xpKnownTotal=4200, xpQuestCount=3, xpUnknownCount=0, xpEstimatedCount=0}),
    "4.2k", "known regional XP")
equal(helpers.FormatRegionXP({xpKnownTotal=4200, xpQuestCount=3, xpUnknownCount=1, xpEstimatedCount=1}),
    "~4.2k+?", "partial estimated regional XP")
equal(helpers.FormatRegionXP({xpKnownTotal=0, xpQuestCount=2, xpUnknownCount=2, xpEstimatedCount=0}),
    "?", "all unknown is distinct from zero")
equal(helpers.FormatRegionXP({xpKnownTotal=0, xpQuestCount=2, xpUnknownCount=0, xpEstimatedCount=0}),
    "0", "known zero remains zero")
equal(helpers.FormatQuestRowText({level=33, title="Helcular", ready=false}, "Quest complete!"),
    "[33] Helcular", "pending quest has no completion marker")
equal(helpers.FormatQuestRowText({level=33, title="Helcular", ready=true}, "Quest complete!"),
    "[33] |cffffff00?|r Helcular\n|cff40ff40Quest complete!|r",
    "ready quest uses yellow question mark and green second line")
equal(helpers.FormatQuestRowText({level=40, title="Dungeon", ready=false, isDungeon=true, dungeonSuffix="M"},
    "Quest complete!"), "[40M] Dungeon", "pending dungeon quest uses localized Questie suffix")
equal(helpers.FormatQuestRowText({level=40, title="Dungeon", ready=true, isDungeon=true, dungeonSuffix="M"},
    "Quest complete!"), "[40M] |cffffff00?|r Dungeon\n|cff40ff40Quest complete!|r",
    "completed dungeon quest preserves localized suffix")
equal(#helpers.QuestInteractionLines({isDungeon=false}), 1, "common quest has no dungeon tooltip warning")
local dungeonLines = helpers.QuestInteractionLines({isDungeon=true})
equal(#dungeonLines, 2, "dungeon quest adds tooltip warning")
equal(dungeonLines[2], "Dungeon warning", "dungeon tooltip explains map limitation")
equal(helpers.ResizedAnchorX("TOPLEFT", 20, 100), 20, "left anchor remains fixed during width resize")
equal(helpers.ResizedAnchorX("TOPRIGHT", -40, 100), 60, "right anchor preserves the visible left edge")
equal(helpers.ResizedAnchorX("TOP", 10, 100), 60, "center anchor preserves the visible left edge")
equal(helpers.ResizedAnchorX("BOTTOMRIGHT", -25, -80), -105, "shrinking preserves the left edge for right anchor")

local groups = {
    {quests={{id=1}, {id=1}, {id=2}}},
    {quests={{id=1}, {id=3}}},
}
local counts = helpers.BuildQuestRegionCounts(groups)
equal(counts[1], 2, "quest shared across regions counted once per region")
equal(counts[2], 1, "single-region quest membership")
equal(helpers.CountSharedQuests(groups[1], counts), 1, "shared warning deduplicates quest rows")

local ready = {id=10, ready=true, isDungeon=true, dungeonSuffix="M", rewardXPStatus="known", rewardXP=100,
    finisherPoints={{areaID=1, x=10, y=20}}}
local pending = {id=20, ready=false, rewardXPStatus="unknown", objectives={{pending=true,
    points={{areaID=1, x=30, y=40}, {areaID=2, x=50, y=60}}}}}
local estimated = {id=30, ready=false, rewardXPStatus="known", rewardXP=300,
    rewardXPEstimated=true, objectives={{pending=true, points={{areaID=2, x=70, y=80}}}}}
local cachedGroups = {
    {key=1, name="One", quests={ready, pending}, points={{areaID=1, x=90, y=90}}},
    {key=2, name="Two", quests={pending, estimated}},
}
local completedGroups, completedQuests = helpers.BuildFilteredModel(cachedGroups, "completed")
equal(#completedGroups, 1, "completed filter hides empty regions")
equal(#completedGroups[1].quests, 1, "completed filter keeps only ready quests")
equal(completedGroups[1].xpKnownTotal, 100, "completed filter recalculates regional XP")
equal(completedGroups[1].points[1], ready.finisherPoints[1], "completed filter uses cached turn-in point")
equal(completedQuests[10], ready, "completed header model contains visible unique quest")
equal(completedQuests[10].isDungeon, true, "completed filter preserves dungeon classification")
equal(completedQuests[20], nil, "completed header model excludes pending quest")

local pendingGroups, pendingQuests = helpers.BuildFilteredModel(cachedGroups, "pending")
equal(#pendingGroups, 2, "pending filter preserves non-empty regions")
equal(#pendingGroups[1].quests, 1, "pending filter removes ready quest from mixed region")
equal(pendingGroups[1].xpUnknownCount, 1, "pending filter recalculates unknown XP")
equal(pendingGroups[2].xpKnownTotal, 300, "pending filter recalculates known XP")
equal(pendingGroups[2].xpEstimatedCount, 1, "pending filter recalculates estimated XP")
equal(pendingQuests[20], pending, "shared pending quest is unique in header model")
equal(pendingQuests[20].isDungeon, nil, "pending filter keeps common quest unclassified")
equal(pendingQuests[30], estimated, "second pending quest is visible")
equal(pendingQuests[10], nil, "pending header model excludes ready quest")

local allGroups, allQuests = helpers.BuildFilteredModel(cachedGroups, "invalid")
equal(#allGroups, 2, "invalid filter falls back to all")
equal(allQuests[10], ready, "all filter includes ready quest")
equal(allQuests[20], pending, "all filter includes pending quest")
equal(allGroups[1].points[1], cachedGroups[1].points[1], "all filter preserves current proximity points")

local shared = {id=40, ready=false, rewardXPStatus="known", rewardXP=200,
    objectives={{pending=true, points={{areaID=1, x=10, y=10}, {areaID=2, x=20, y=20}}}}}
local otherContinent = {id=50, ready=false, rewardXPStatus="known", rewardXP=300,
    objectives={{pending=true, points={{areaID=2, x=30, y=30}}}}}
local unknown = {id=60, ready=false, rewardXPStatus="known", rewardXP=400, objectives={{pending=true}}}
local supplies = {id=70, ready=false, rewardXPStatus="known", rewardXP=500,
    objectives={{pending=true, kind="commercial", nearestVendor={areaID=3, x=40, y=40}},
        {pending=true, kind="commercial", nearestVendor={areaID=2, x=50, y=50}}}}
local geographicGroups = {
    {key=1, name="One", quests={ready, shared}},
    {key=2, name="Two", quests={shared, otherContinent}},
    {key=FQD.UNKNOWN_KEY, name="Unknown", quests={unknown}},
    {key=FQD.SUPPLIES_KEY, name="Supplies", quests={supplies}},
}
local combinations = {
    {"all", false, nil, 4, 5},
    {"completed", false, nil, 1, 1},
    {"pending", false, nil, 4, 4},
    {"all", true, 100, 2, 3},
    {"completed", true, 100, 1, 1},
    {"pending", true, 100, 2, 2},
}
for _, combination in ipairs(combinations) do
    local filteredGroups, filteredQuests = helpers.BuildFilteredModel(geographicGroups,
        combination[1], combination[2], combination[3])
    local unique = 0
    for _ in pairs(filteredQuests) do unique = unique + 1 end
    equal(#filteredGroups, combination[4], combination[1] .. " geographic group combination")
    equal(unique, combination[5], combination[1] .. " geographic quest combination")
end
local easternGroups, easternQuests = helpers.BuildFilteredModel(geographicGroups, "all", true, 200)
equal(#easternGroups, 2, "continent change rebuilds visible destinations from cache")
equal(easternGroups[1].key, 2, "continent change selects the other destination region")
equal(easternGroups[1].xpKnownTotal, 500, "continent change recalculates XP without duplicate quest rows")
equal(easternQuests[40], shared, "multi-continent quest remains visible in matching destination")
equal(easternQuests[70], supplies, "commercial quest remains visible when it has a destination on the new continent")
equal(#easternGroups[2].points, 1, "commercial destination points are filtered after continent change")
equal(easternGroups[2].points[1].areaID, 2, "commercial destination on the new continent is selected")
local currentGroups = helpers.BuildFilteredModel(geographicGroups, "all", true, 100)
equal(#currentGroups[2].points, 1, "commercial proximity keeps only current-continent vendor destinations")
equal(currentGroups[2].points[1].areaID, 3, "commercial current-continent vendor point is preserved")
equal(helpers.DestinationMatchesContinent(FQD.UNKNOWN_KEY, unknown, 100), false,
    "unknown destinations never fall back to current continent")

FQD.L.FILTER_ALL, FQD.L.FILTER_COMPLETED, FQD.L.FILTER_PENDING = "All", "Completed", "Pending"
FQD.L.FONT_SIZE_VALUE = "Size +%d"
FQD.L.CURRENT_CONTINENT_ONLY = "Current continent only"
ForeverQuestDestinationsDB = {locked=true, showRegionXP=true, fontSizeOffset=1,
    sortMode="count_desc", questFilter="completed", currentContinentOnly=true}
local filterRadios, continentCheckbox = {}, nil
MenuUtil = {CreateContextMenu=function(_, initializer)
    local root = {}
    function root:CreateTitle() end
    function root:CreateButton() end
    function root:CreateDivider() end
    function root:CreateCheckbox(label, selected)
        if label == "Current continent only" then continentCheckbox = selected end
    end
    function root:CreateRadio(label, selected)
        if label == "All" or label == "Completed" or label == "Pending" then
            filterRadios[#filterRadios + 1] = {label=label, selected=selected}
        end
    end
    initializer(nil, root)
end}
FQD.Tracker:OpenSettingsMenu({})
equal(#filterRadios, 3, "settings menu exposes three exclusive quest filters")
equal(filterRadios[1].selected(), false, "all filter radio is inactive")
equal(filterRadios[2].selected(), true, "completed filter radio shows active state")
equal(filterRadios[3].selected(), false, "pending filter radio is inactive")
equal(type(continentCheckbox), "function", "settings menu exposes geographic checkbox")
equal(continentCheckbox(), true, "geographic checkbox shows persisted active state")

local refreshCalls, renderReason = 0, nil
FQD.Tracker.RefreshFilteredModel = function() refreshCalls = refreshCalls + 1 end
FQD.Tracker.RenderCached = function(_, reason) renderReason = reason end
FQD.Tracker:SetCurrentContinentOnly(false)
equal(ForeverQuestDestinationsDB.currentContinentOnly, false, "geographic preference is persisted immediately")
equal(refreshCalls, 1, "geographic toggle rebuilds only the cached presentation model")
equal(renderReason, "continent-filter", "geographic toggle renders immediately")
FQD.Tracker:RefreshGeographicContext()
equal(refreshCalls, 1, "continent events do no work while geographic filter is disabled")
ForeverQuestDestinationsDB.currentContinentOnly = true
FQD.Tracker:RefreshGeographicContext()
equal(refreshCalls, 2, "continent events rebuild cached presentation while enabled")
equal(renderReason, "continent-change", "continent event renders the updated view")

if failures > 0 then os.exit(1) end
print("tracker presentation tests passed")
