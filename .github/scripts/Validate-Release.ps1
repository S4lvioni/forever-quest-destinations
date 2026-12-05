param(
    [Parameter(Mandatory = $true)]
    [string]$Tag,

    [Parameter(Mandatory = $true)]
    [ValidateSet("alpha", "beta", "release")]
    [string]$ReleaseType,

    [Parameter(Mandatory = $true)]
    [string]$ChangelogOutput
)

$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

if ($Tag -notmatch '^v(?<Version>\d+\.\d+\.\d+)$') {
    throw "Invalid tag '$Tag'. Expected vX.Y.Z."
}
$version = $Matches.Version

$tocPath = Join-Path $PSScriptRoot "../../ForeverQuestDestinations.toc"
$tocPath = [System.IO.Path]::GetFullPath($tocPath)
$tocLines = Get-Content -LiteralPath $tocPath

function Get-TocMetadata {
    param([Parameter(Mandatory = $true)][string]$Name)

    $pattern = '^##\s*' + [regex]::Escape($Name) + ':\s*(?<Value>.+?)\s*$'
    $matches = @($tocLines | Where-Object { $_ -match $pattern } | ForEach-Object {
        [regex]::Match($_, $pattern).Groups['Value'].Value
    })
    if ($matches.Count -ne 1) {
        throw "The TOC must contain exactly one '$Name' metadata line."
    }
    return $matches[0]
}

$tocVersion = Get-TocMetadata -Name "Version"
if ($tocVersion -ne $version) {
    throw "Tag version '$version' does not match TOC version '$tocVersion'."
}

$interface = Get-TocMetadata -Name "Interface"
if ($interface -notmatch '^16\d{3}$') {
    throw "TOC Interface '$interface' is not a WoW Forever interface (16xxx)."
}

$dependencies = (Get-TocMetadata -Name "Dependencies") -split '[,\s]+' | Where-Object { $_ }
if ($dependencies -notcontains "Questie") {
    throw "Questie must remain a required TOC dependency."
}

$expectedTocFiles = @(
    "Locales\enUS.lua",
    "Locales\ptBR.lua",
    "Core.lua",
    "Debug.lua",
    "Profiler.lua",
    "Database.lua",
    "ZoneResolver.lua",
    "ObjectiveResolver.lua",
    "Grouping.lua",
    "QuestProvider.lua",
    "ObjectiveAreaService.lua",
    "ObjectiveAreaOverlay.lua",
    "MapHighlight.lua",
    "Navigation.lua",
    "Tracker.lua",
    "Events.lua"
)
$tocFiles = @($tocLines | ForEach-Object { $_.Trim() } | Where-Object {
    $_ -and -not $_.StartsWith('#')
})
if (($tocFiles -join "`n") -ne ($expectedTocFiles -join "`n")) {
    throw "The TOC file list or load order differs from the validated distribution order."
}
foreach ($relativePath in $tocFiles) {
    $filePath = Join-Path (Split-Path -Parent $tocPath) $relativePath
    if (-not (Test-Path -LiteralPath $filePath -PathType Leaf)) {
        throw "TOC entry does not exist: $relativePath"
    }
}

$changelogPath = Join-Path $PSScriptRoot "../../CHANGELOG.md"
$changelogPath = [System.IO.Path]::GetFullPath($changelogPath)
$changelogLines = Get-Content -LiteralPath $changelogPath
$headingPattern = '^##\s+' + [regex]::Escape($version) + '\s+-\s+\d{4}-\d{2}-\d{2}\s*$'
$headingIndexes = @(for ($index = 0; $index -lt $changelogLines.Count; $index++) {
    if ($changelogLines[$index] -match $headingPattern) { $index }
})
if ($headingIndexes.Count -ne 1) {
    throw "CHANGELOG.md must contain exactly one dated section for version $version."
}

$start = $headingIndexes[0]
$end = $changelogLines.Count
for ($index = $start + 1; $index -lt $changelogLines.Count; $index++) {
    if ($changelogLines[$index] -match '^##\s+') {
        $end = $index
        break
    }
}
$section = @($changelogLines[$start..($end - 1)])
if (-not ($section | Where-Object { $_ -match '^-\s+\S' })) {
    throw "The changelog section for $version must contain at least one bullet."
}

$outputDirectory = Split-Path -Parent $ChangelogOutput
if ($outputDirectory) {
    New-Item -ItemType Directory -Path $outputDirectory -Force | Out-Null
}
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
[System.IO.File]::WriteAllText($ChangelogOutput, (($section -join "`n").TrimEnd() + "`n"), $utf8NoBom)
$resolvedChangelog = [System.IO.Path]::GetFullPath($ChangelogOutput)

$major = [int]$interface.Substring(0, 1)
$minor = [int]$interface.Substring(1, 2)
$patch = [int]$interface.Substring(3, 2)
$gameVersion = "$major.$minor.$patch"

if ($env:GITHUB_OUTPUT) {
    @(
        "version=$version"
        "interface=$interface"
        "game_version=$gameVersion"
        "release_type=$ReleaseType"
        "changelog_path=$resolvedChangelog"
    ) | Out-File -FilePath $env:GITHUB_OUTPUT -Append -Encoding utf8
}

Write-Output "Release metadata validated: $Tag ($ReleaseType), Forever $gameVersion, Questie required."

