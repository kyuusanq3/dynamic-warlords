# Compiles Dynamic Warlords Papyrus sources into Scripts\*.pex
$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$skyrim = "C:\Games\Steam\steamapps\common\Skyrim Special Edition"
$compiler = Join-Path $skyrim "Papyrus Compiler\PapyrusCompiler.exe"
$flags = Join-Path $skyrim "Data\Source\Scripts\TESV_Papyrus_Flags.flg"
$vanillaSrc = Join-Path $skyrim "Data\Source\Scripts"
$skseSrc = Join-Path $skyrim "Data\Scripts\Source"
$ourSrc = Join-Path $root "Scripts\Source"
$outDir = Join-Path $root "Scripts"

if (!(Test-Path $compiler)) { throw "PapyrusCompiler not found at $compiler" }
if (!(Test-Path $flags)) { throw "Flags file not found at $flags" }

New-Item -ItemType Directory -Force -Path $outDir | Out-Null

# SKSE scripts override vanilla when both define the same type.
$importDir = Join-Path $root "Scripts\Import"
# Game.GetDifficulty() exists in the game, but the shipped Game.psc never declares it.
$generated = Join-Path $importDir "Generated"
New-Item -ItemType Directory -Force -Path $generated | Out-Null
$gameSrc = Join-Path $skseSrc "Game.psc"
$gameText = [System.IO.File]::ReadAllText($gameSrc)
if ($gameText -notmatch "Function GetDifficulty\(") {
    if (-not $gameText.EndsWith("`n")) { $gameText += "`r`n" }
    $gameText += "`r`n; 0 Novice, 1 Apprentice, 2 Adept, 3 Expert, 4 Master, 5 Legendary.`r`nint Function GetDifficulty() native global`r`n"
}
[System.IO.File]::WriteAllText((Join-Path $generated "Game.psc"), $gameText)
$po3 = "C:\Games\Modding\MO2 OSTIM v2\mods\CORE - powerofthree's Papyrus Extender\Source\scripts"
if (!(Test-Path (Join-Path $po3 "PO3_SKSEFunctions.psc"))) {
    throw "PO3_SKSEFunctions.psc not found at $po3"
}
$imports = @($importDir, $generated, $ourSrc, $po3, $skseSrc, $vanillaSrc) -join ";"

$scripts = @(
    "DW_Catalog.psc",
    "DW_Records.psc",
    "DW_Actor.psc",
    "DW_Head.psc",
    "DW_Garrison.psc",
    "DW_Scale.psc",
    "DW_Wake.psc",
    "DW_Ally.psc",
    "DW_Siege.psc",
    "DW_Fate.psc",
    "DW_Watch.psc",
    "DW_Muster.psc",
    "DW_Roster.psc",
    "DW_Company.psc",
    "DW_MainController.psc",
    "DW_MCM.psc",
    "DW_PlayerAlias.psc",
    "DW_Hunt.psc",
    "DW_Raid.psc",
    "DW_BossActor.psc",
    "DW_GuardActor.psc",
    "DW_FateAlliance.psc",
    "DW_FateServitude.psc",
    "DW_FateSlay.psc",
    "DW_Banner.psc",
    "DW_Token.psc",
    "DW_CallEffect.psc",
    "DW_MusterEffect.psc",
    "DW_Posts.psc",
    "DW_ContractEffect.psc",
    "DW_ContractShop.psc",
    "DW_HirePost.psc"
)

foreach ($name in $scripts) {
    $path = Join-Path $ourSrc $name
    Write-Host "Compiling $name ..."
    & $compiler $path "-f=$flags" "-i=$imports" "-o=$outDir"
    if ($LASTEXITCODE -ne 0) {
        throw "Compile failed for $name (exit $LASTEXITCODE)"
    }
}

Write-Host "OK -> $outDir"
Get-ChildItem $outDir -Filter "*.pex" | Select-Object Name, Length, LastWriteTime
