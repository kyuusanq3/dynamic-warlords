# Builds DynamicWarlords.esp via Mutagen, then compiles Papyrus.
$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$proj = Join-Path $root "Build\DynamicWarlords.Build\DynamicWarlords.Build.csproj"

Write-Host "== Mutagen ESP =="
dotnet run --project $proj -c Debug
if ($LASTEXITCODE -ne 0) { throw "ESP build failed" }

Write-Host ""
Write-Host "== Papyrus =="
& (Join-Path $root "compile.ps1")
if ($LASTEXITCODE -ne 0) { throw "Papyrus compile failed" }

Write-Host ""
Write-Host "Build complete."
Write-Host "  ESP:     $(Join-Path $root 'DynamicWarlords.esp')"
Write-Host "  Scripts: $(Join-Path $root 'Scripts')"
Write-Host "  SEQ:     $(Join-Path $root 'Seq\DynamicWarlords.seq')"
