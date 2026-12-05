param(
    [Parameter(Mandatory = $true)]
    [string]$ZipPath,

    [Parameter(Mandatory = $true)]
    [string]$ExpectedVersion
)

$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

Add-Type -AssemblyName System.IO.Compression.FileSystem
$resolvedZip = (Resolve-Path -LiteralPath $ZipPath).Path
$archive = [System.IO.Compression.ZipFile]::OpenRead($resolvedZip)

try {
    $entries = @($archive.Entries | ForEach-Object { $_.FullName.Replace('\', '/') })
    if ($entries.Count -eq 0) {
        throw "Distribution ZIP is empty."
    }

    $invalidRoot = @($entries | Where-Object {
        $_ -and -not $_.StartsWith('ForeverQuestDestinations/')
    })
    if ($invalidRoot.Count -gt 0) {
        throw "ZIP contains entries outside ForeverQuestDestinations/: $($invalidRoot -join ', ')"
    }

    $forbiddenPatterns = @(
        '^ForeverQuestDestinations/Tests(?:/|$)',
        '^ForeverQuestDestinations/\.github(?:/|$)',
        '^ForeverQuestDestinations/\.git(?:/|$)',
        '^ForeverQuestDestinations/\.git(?:attributes|ignore)$',
        '^ForeverQuestDestinations/\.pkgmeta$',
        '^ForeverQuestDestinations/PROJECT_CONTEXT\.md$',
        '^ForeverQuestDestinations/PUBLISHING\.md$'
    )
    foreach ($pattern in $forbiddenPatterns) {
        $forbidden = @($entries | Where-Object { $_ -match $pattern })
        if ($forbidden.Count -gt 0) {
            throw "ZIP contains forbidden development content: $($forbidden -join ', ')"
        }
    }

    $expectedFiles = @(
        'ForeverQuestDestinations/CHANGELOG.md',
        'ForeverQuestDestinations/Core.lua',
        'ForeverQuestDestinations/Database.lua',
        'ForeverQuestDestinations/Debug.lua',
        'ForeverQuestDestinations/Events.lua',
        'ForeverQuestDestinations/ForeverQuestDestinations.toc',
        'ForeverQuestDestinations/Grouping.lua',
        'ForeverQuestDestinations/LICENSE',
        'ForeverQuestDestinations/Locales/enUS.lua',
        'ForeverQuestDestinations/Locales/ptBR.lua',
        'ForeverQuestDestinations/MapHighlight.lua',
        'ForeverQuestDestinations/Navigation.lua',
        'ForeverQuestDestinations/ObjectiveAreaOverlay.lua',
        'ForeverQuestDestinations/ObjectiveAreaService.lua',
        'ForeverQuestDestinations/ObjectiveResolver.lua',
        'ForeverQuestDestinations/Profiler.lua',
        'ForeverQuestDestinations/QuestProvider.lua',
        'ForeverQuestDestinations/README.md',
        'ForeverQuestDestinations/THIRD_PARTY_NOTICES.md',
        'ForeverQuestDestinations/Tracker.lua',
        'ForeverQuestDestinations/ZoneResolver.lua'
    ) | Sort-Object
    $packagedFiles = @($archive.Entries | Where-Object { $_.Name } |
        ForEach-Object { $_.FullName.Replace('\', '/') } | Sort-Object)
    if (($packagedFiles -join "`n") -ne ($expectedFiles -join "`n")) {
        $unexpected = @($packagedFiles | Where-Object { $_ -notin $expectedFiles })
        $missing = @($expectedFiles | Where-Object { $_ -notin $packagedFiles })
        throw "ZIP file set differs from the distribution allowlist. Unexpected: $($unexpected -join ', '); missing: $($missing -join ', ')"
    }

    $tocEntry = $archive.Entries | Where-Object {
        $_.FullName.Replace('\', '/') -eq 'ForeverQuestDestinations/ForeverQuestDestinations.toc'
    }
    if (-not $tocEntry) {
        throw "Distribution ZIP does not contain the addon TOC at the expected path."
    }

    $reader = [System.IO.StreamReader]::new($tocEntry.Open())
    try {
        $toc = $reader.ReadToEnd()
    }
    finally {
        $reader.Dispose()
    }

    if ($toc -notmatch "(?m)^## Version:\s*$([regex]::Escape($ExpectedVersion))\s*$") {
        throw "Packaged TOC version does not match $ExpectedVersion."
    }
    if ($toc -notmatch '(?m)^## Interface:\s*16\d{3}\s*$') {
        throw "Packaged TOC is not marked for WoW Forever."
    }
    if ($toc -notmatch '(?m)^## Dependencies:\s*.*\bQuestie\b') {
        throw "Packaged TOC does not require Questie."
    }
}
finally {
    $archive.Dispose()
}

Write-Output "Distribution ZIP validated: $resolvedZip"

