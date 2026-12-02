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
$imports = @($importDir, $ourSrc, $skseSrc, $vanillaSrc) -join ";"

$scripts = @(
    "DW_MainController.psc",
    "DW_MCM.psc",
    "DW_PlayerAlias.psc",
    "DW_Hunt.psc",
    "DW_BossActor.psc"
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
