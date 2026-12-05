param(
    [string]$LuaCommand = "lua5.1",
    [string]$LuacCommand = "luac5.1"
)

$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

$addonRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot "../.."))

if (-not (Get-Command $LuaCommand -ErrorAction SilentlyContinue)) {
    throw "Lua interpreter not found: $LuaCommand"
}
if (-not (Get-Command $LuacCommand -ErrorAction SilentlyContinue)) {
    throw "Lua compiler not found: $LuacCommand"
}

$luaFiles = @(Get-ChildItem -LiteralPath $addonRoot -Recurse -File -Filter "*.lua" |
    Where-Object { $_.FullName -notlike "*$([System.IO.Path]::DirectorySeparatorChar).release$([System.IO.Path]::DirectorySeparatorChar)*" } |
    Sort-Object FullName)
foreach ($file in $luaFiles) {
    & $LuacCommand -p $file.FullName
    if ($LASTEXITCODE -ne 0) {
        throw "Lua syntax validation failed: $($file.FullName)"
    }
}
Write-Output "Lua syntax checks passed: $($luaFiles.Count) files."

$fixtures = @(Get-ChildItem -LiteralPath (Join-Path $addonRoot "Tests") -File -Filter "test_*.lua" |
    Sort-Object Name)
$fixtureRoot = Join-Path ([System.IO.Path]::GetTempPath()) "fqd-fixtures-$PID"
$fixtureAddon = Join-Path $fixtureRoot "ForeverQuestDestinations"
New-Item -ItemType Directory -Path $fixtureRoot -Force | Out-Null
New-Item -ItemType SymbolicLink -Path $fixtureAddon -Target $addonRoot | Out-Null

try {
    Push-Location $fixtureRoot
    try {
        foreach ($fixture in $fixtures) {
            & $LuaCommand $fixture.FullName
            if ($LASTEXITCODE -ne 0) {
                throw "Lua fixture failed: $($fixture.Name)"
            }
        }
    }
    finally {
        Pop-Location
    }
}
finally {
    if (Test-Path -LiteralPath $fixtureAddon) {
        Remove-Item -LiteralPath $fixtureAddon -Force
    }
    Remove-Item -LiteralPath $fixtureRoot -Force
}

& (Join-Path $addonRoot "Tests/test_questie_isolation.ps1")
if ($LASTEXITCODE -ne 0) {
    throw "Questie static isolation checks failed."
}

Write-Output "All automated fixtures passed: $($fixtures.Count) Lua fixtures and the static isolation check."

