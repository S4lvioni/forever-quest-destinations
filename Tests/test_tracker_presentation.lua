local failures = 0
local function equal(actual, expected, label)
    if actual ~= expected then
        failures = failures + 1
        io.stderr:write(label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual) .. "\n")
    end
end

local FQD = {L={}, SUPPLIES_KEY="supplies", ZoneResolver={
    ParentArea=function(_, areaID) return areaID end,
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

local groups = {
    {quests={{id=1}, {id=1}, {id=2}}},
    {quests={{id=1}, {id=3}}},
}
local counts = helpers.BuildQuestRegionCounts(groups)
equal(counts[1], 2, "quest shared across regions counted once per region")
equal(counts[2], 1, "single-region quest membership")
equal(helpers.CountSharedQuests(groups[1], counts), 1, "shared warning deduplicates quest rows")

local ready = {id=10, ready=true, rewardXPStatus="known", rewardXP=100,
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
equal(completedQuests[20], nil, "completed header model excludes pending quest")

local pendingGroups, pendingQuests = helpers.BuildFilteredModel(cachedGroups, "pending")
equal(#pendingGroups, 2, "pending filter preserves non-empty regions")
equal(#pendingGroups[1].quests, 1, "pending filter removes ready quest from mixed region")
equal(pendingGroups[1].xpUnknownCount, 1, "pending filter recalculates unknown XP")
equal(pendingGroups[2].xpKnownTotal, 300, "pending filter recalculates known XP")
equal(pendingGroups[2].xpEstimatedCount, 1, "pending filter recalculates estimated XP")
equal(pendingQuests[20], pending, "shared pending quest is unique in header model")
equal(pendingQuests[30], estimated, "second pending quest is visible")
equal(pendingQuests[10], nil, "pending header model excludes ready quest")

local allGroups, allQuests = helpers.BuildFilteredModel(cachedGroups, "invalid")
equal(#allGroups, 2, "invalid filter falls back to all")
equal(allQuests[10], ready, "all filter includes ready quest")
equal(allQuests[20], pending, "all filter includes pending quest")
equal(allGroups[1].points[1], cachedGroups[1].points[1], "all filter preserves current proximity points")

FQD.L.FILTER_ALL, FQD.L.FILTER_COMPLETED, FQD.L.FILTER_PENDING = "All", "Completed", "Pending"
FQD.L.FONT_SIZE_VALUE = "Size +%d"
ForeverQuestDestinationsDB = {locked=true, showRegionXP=true, fontSizeOffset=1,
    sortMode="count_desc", questFilter="completed"}
local filterRadios = {}
MenuUtil = {CreateContextMenu=function(_, initializer)
    local root = {}
    function root:CreateTitle() end
    function root:CreateButton() end
    function root:CreateDivider() end
    function root:CreateCheckbox() end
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

if failures > 0 then os.exit(1) end
print("tracker presentation tests passed")
