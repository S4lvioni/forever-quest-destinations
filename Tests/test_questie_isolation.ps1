$ErrorActionPreference = "Stop"

$addonRoot = Split-Path -Parent $PSScriptRoot
$productionFiles = @(
    "Core.lua", "Debug.lua", "Profiler.lua", "Database.lua", "ZoneResolver.lua",
    "ObjectiveResolver.lua", "Grouping.lua", "QuestProvider.lua", "ObjectiveAreaService.lua",
    "ObjectiveAreaOverlay.lua", "MapHighlight.lua",
    "Navigation.lua", "Tracker.lua", "Events.lua"
)
$forbiddenEverywhere = @(
    "HBDPins", "worldmapProvider", "pinPools", "AddDataProvider", "AcquirePin",
    "AddWorldMapIcon", "RemoveWorldMapIcon", "MapIconTooltip", "QuestieMap"
)
$rawAdapterAccess = @(
    "FQD.Database.hbd", "FQD.Database.zones", "FQD.Database.trackerUtils",
    "FQD.Database.questieCompat", "FQD.Database.mapIconVisibility", "FQD.Database.trackerData",
    "quest.source", "mapObjective"
)

foreach ($fileName in $productionFiles) {
    $source = Get-Content -LiteralPath (Join-Path $addonRoot $fileName) -Raw
    foreach ($token in $forbiddenEverywhere) {
        if ($source.Contains($token)) {
            throw "$fileName contains forbidden external map contract: $token"
        }
    }
    if ($fileName -ne "Database.lua") {
        foreach ($token in $rawAdapterAccess) {
            if ($source.Contains($token)) {
                throw "$fileName bypasses QuestieAdapter: $token"
            }
        }
    }
}

Write-Output "Questie static isolation checks: OK"
