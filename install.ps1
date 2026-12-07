# Copies build outputs into the MO2 mods folder and enables nothing automatically.
$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$dest = "C:\Games\Modding\MO2 OSTIM v2\mods\GAMEPLAY - CUSTOM - Dynamic Warlords"

if (!(Test-Path (Split-Path $dest -Parent))) {
    throw "MO2 mods folder not found. Edit dest in install.ps1."
}

New-Item -ItemType Directory -Force -Path $dest | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $dest "Scripts") | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $dest "Seq") | Out-Null

Copy-Item (Join-Path $root "DynamicWarlords.esp") (Join-Path $dest "DynamicWarlords.esp") -Force
Copy-Item (Join-Path $root "Scripts\DW_Catalog.pex") (Join-Path $dest "Scripts\DW_Catalog.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_Records.pex") (Join-Path $dest "Scripts\DW_Records.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_Actor.pex") (Join-Path $dest "Scripts\DW_Actor.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_Head.pex") (Join-Path $dest "Scripts\DW_Head.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_Garrison.pex") (Join-Path $dest "Scripts\DW_Garrison.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_Scale.pex") (Join-Path $dest "Scripts\DW_Scale.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_Wake.pex") (Join-Path $dest "Scripts\DW_Wake.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_Ally.pex") (Join-Path $dest "Scripts\DW_Ally.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_Siege.pex") (Join-Path $dest "Scripts\DW_Siege.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_Fate.pex") (Join-Path $dest "Scripts\DW_Fate.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_Watch.pex") (Join-Path $dest "Scripts\DW_Watch.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_Muster.pex") (Join-Path $dest "Scripts\DW_Muster.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_Roster.pex") (Join-Path $dest "Scripts\DW_Roster.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_Company.pex") (Join-Path $dest "Scripts\DW_Company.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_MainController.pex") (Join-Path $dest "Scripts\DW_MainController.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_MCM.pex") (Join-Path $dest "Scripts\DW_MCM.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_PlayerAlias.pex") (Join-Path $dest "Scripts\DW_PlayerAlias.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_Hunt.pex") (Join-Path $dest "Scripts\DW_Hunt.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_Raid.pex") (Join-Path $dest "Scripts\DW_Raid.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_BossActor.pex") (Join-Path $dest "Scripts\DW_BossActor.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_GuardActor.pex") (Join-Path $dest "Scripts\DW_GuardActor.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_FateAlliance.pex") (Join-Path $dest "Scripts\DW_FateAlliance.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_FateServitude.pex") (Join-Path $dest "Scripts\DW_FateServitude.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_FateSlay.pex") (Join-Path $dest "Scripts\DW_FateSlay.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_Banner.pex") (Join-Path $dest "Scripts\DW_Banner.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_Token.pex") (Join-Path $dest "Scripts\DW_Token.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_CallEffect.pex") (Join-Path $dest "Scripts\DW_CallEffect.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_MusterEffect.pex") (Join-Path $dest "Scripts\DW_MusterEffect.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_Posts.pex") (Join-Path $dest "Scripts\DW_Posts.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_ContractEffect.pex") (Join-Path $dest "Scripts\DW_ContractEffect.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_ContractShop.pex") (Join-Path $dest "Scripts\DW_ContractShop.pex") -Force
Copy-Item (Join-Path $root "Scripts\DW_HirePost.pex") (Join-Path $dest "Scripts\DW_HirePost.pex") -Force
Copy-Item (Join-Path $root "Seq\DynamicWarlords.seq") (Join-Path $dest "Seq\DynamicWarlords.seq") -Force

$meta = @"
[General]
gameName=SkyrimSE
modid=0
version=0.1.0
newestVersion=
category=0
nexusFileStatus=1
installationFile=
repository=Nexus
ignoredVersion=
comments=Phase 0/1 Dynamic Warlords — Fort Greymoor loop
notes=
nexusDescription=
url=
hasCustomURL=false
lastNexusQuery=
lastModified=0
converted=false
validated=false
color=@Variant(\0\0\0\x43\0)
tracked=0

"@
Set-Content -Path (Join-Path $dest "meta.ini") -Value $meta -Encoding UTF8

$downloads = "C:\Games\Modding\MO2 OSTIM v2\downloads"
$zipName = "Dynamic Warlords 0.1.0.zip"
$zipPath = Join-Path $downloads $zipName
if (!(Test-Path $downloads)) {
    throw "MO2 downloads folder not found: $downloads"
}

$stage = Join-Path $env:TEMP "DynamicWarlords-pack"
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Force -Path (Join-Path $stage "Scripts\Source") | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $stage "Seq") | Out-Null
Copy-Item (Join-Path $root "DynamicWarlords.esp") (Join-Path $stage "DynamicWarlords.esp")
Copy-Item (Join-Path $root "Scripts\DW_Catalog.pex") (Join-Path $stage "Scripts\DW_Catalog.pex")
Copy-Item (Join-Path $root "Scripts\DW_Records.pex") (Join-Path $stage "Scripts\DW_Records.pex")
Copy-Item (Join-Path $root "Scripts\DW_Actor.pex") (Join-Path $stage "Scripts\DW_Actor.pex")
Copy-Item (Join-Path $root "Scripts\DW_Head.pex") (Join-Path $stage "Scripts\DW_Head.pex")
Copy-Item (Join-Path $root "Scripts\DW_Garrison.pex") (Join-Path $stage "Scripts\DW_Garrison.pex")
Copy-Item (Join-Path $root "Scripts\DW_Scale.pex") (Join-Path $stage "Scripts\DW_Scale.pex")
Copy-Item (Join-Path $root "Scripts\DW_Wake.pex") (Join-Path $stage "Scripts\DW_Wake.pex")
Copy-Item (Join-Path $root "Scripts\DW_Ally.pex") (Join-Path $stage "Scripts\DW_Ally.pex")
Copy-Item (Join-Path $root "Scripts\DW_Siege.pex") (Join-Path $stage "Scripts\DW_Siege.pex")
Copy-Item (Join-Path $root "Scripts\DW_Fate.pex") (Join-Path $stage "Scripts\DW_Fate.pex")
Copy-Item (Join-Path $root "Scripts\DW_Watch.pex") (Join-Path $stage "Scripts\DW_Watch.pex")
Copy-Item (Join-Path $root "Scripts\DW_Muster.pex") (Join-Path $stage "Scripts\DW_Muster.pex")
Copy-Item (Join-Path $root "Scripts\DW_Roster.pex") (Join-Path $stage "Scripts\DW_Roster.pex")
Copy-Item (Join-Path $root "Scripts\DW_Company.pex") (Join-Path $stage "Scripts\DW_Company.pex")
Copy-Item (Join-Path $root "Scripts\DW_MainController.pex") (Join-Path $stage "Scripts\DW_MainController.pex")
Copy-Item (Join-Path $root "Scripts\DW_MCM.pex") (Join-Path $stage "Scripts\DW_MCM.pex")
Copy-Item (Join-Path $root "Scripts\DW_PlayerAlias.pex") (Join-Path $stage "Scripts\DW_PlayerAlias.pex")
Copy-Item (Join-Path $root "Scripts\DW_Hunt.pex") (Join-Path $stage "Scripts\DW_Hunt.pex")
Copy-Item (Join-Path $root "Scripts\DW_Raid.pex") (Join-Path $stage "Scripts\DW_Raid.pex")
Copy-Item (Join-Path $root "Scripts\DW_BossActor.pex") (Join-Path $stage "Scripts\DW_BossActor.pex")
Copy-Item (Join-Path $root "Scripts\DW_GuardActor.pex") (Join-Path $stage "Scripts\DW_GuardActor.pex")
Copy-Item (Join-Path $root "Scripts\DW_FateAlliance.pex") (Join-Path $stage "Scripts\DW_FateAlliance.pex")
Copy-Item (Join-Path $root "Scripts\DW_FateServitude.pex") (Join-Path $stage "Scripts\DW_FateServitude.pex")
Copy-Item (Join-Path $root "Scripts\DW_FateSlay.pex") (Join-Path $stage "Scripts\DW_FateSlay.pex")
Copy-Item (Join-Path $root "Scripts\DW_Banner.pex") (Join-Path $stage "Scripts\DW_Banner.pex")
Copy-Item (Join-Path $root "Scripts\DW_Token.pex") (Join-Path $stage "Scripts\DW_Token.pex")
Copy-Item (Join-Path $root "Scripts\DW_CallEffect.pex") (Join-Path $stage "Scripts\DW_CallEffect.pex")
Copy-Item (Join-Path $root "Scripts\DW_MusterEffect.pex") (Join-Path $stage "Scripts\DW_MusterEffect.pex")
Copy-Item (Join-Path $root "Scripts\DW_Posts.pex") (Join-Path $stage "Scripts\DW_Posts.pex")
Copy-Item (Join-Path $root "Scripts\DW_ContractEffect.pex") (Join-Path $stage "Scripts\DW_ContractEffect.pex")
Copy-Item (Join-Path $root "Scripts\DW_ContractShop.pex") (Join-Path $stage "Scripts\DW_ContractShop.pex")
Copy-Item (Join-Path $root "Scripts\DW_HirePost.pex") (Join-Path $stage "Scripts\DW_HirePost.pex")
Copy-Item (Join-Path $root "Scripts\Source\DW_Catalog.psc") (Join-Path $stage "Scripts\Source\DW_Catalog.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_Records.psc") (Join-Path $stage "Scripts\Source\DW_Records.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_Actor.psc") (Join-Path $stage "Scripts\Source\DW_Actor.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_Head.psc") (Join-Path $stage "Scripts\Source\DW_Head.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_Garrison.psc") (Join-Path $stage "Scripts\Source\DW_Garrison.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_Scale.psc") (Join-Path $stage "Scripts\Source\DW_Scale.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_Wake.psc") (Join-Path $stage "Scripts\Source\DW_Wake.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_Ally.psc") (Join-Path $stage "Scripts\Source\DW_Ally.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_Siege.psc") (Join-Path $stage "Scripts\Source\DW_Siege.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_Fate.psc") (Join-Path $stage "Scripts\Source\DW_Fate.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_Watch.psc") (Join-Path $stage "Scripts\Source\DW_Watch.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_Muster.psc") (Join-Path $stage "Scripts\Source\DW_Muster.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_Roster.psc") (Join-Path $stage "Scripts\Source\DW_Roster.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_Company.psc") (Join-Path $stage "Scripts\Source\DW_Company.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_MainController.psc") (Join-Path $stage "Scripts\Source\DW_MainController.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_MCM.psc") (Join-Path $stage "Scripts\Source\DW_MCM.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_PlayerAlias.psc") (Join-Path $stage "Scripts\Source\DW_PlayerAlias.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_Hunt.psc") (Join-Path $stage "Scripts\Source\DW_Hunt.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_Raid.psc") (Join-Path $stage "Scripts\Source\DW_Raid.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_BossActor.psc") (Join-Path $stage "Scripts\Source\DW_BossActor.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_GuardActor.psc") (Join-Path $stage "Scripts\Source\DW_GuardActor.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_FateAlliance.psc") (Join-Path $stage "Scripts\Source\DW_FateAlliance.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_FateServitude.psc") (Join-Path $stage "Scripts\Source\DW_FateServitude.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_FateSlay.psc") (Join-Path $stage "Scripts\Source\DW_FateSlay.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_Banner.psc") (Join-Path $stage "Scripts\Source\DW_Banner.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_Token.psc") (Join-Path $stage "Scripts\Source\DW_Token.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_CallEffect.psc") (Join-Path $stage "Scripts\Source\DW_CallEffect.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_MusterEffect.psc") (Join-Path $stage "Scripts\Source\DW_MusterEffect.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_Posts.psc") (Join-Path $stage "Scripts\Source\DW_Posts.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_ContractEffect.psc") (Join-Path $stage "Scripts\Source\DW_ContractEffect.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_ContractShop.psc") (Join-Path $stage "Scripts\Source\DW_ContractShop.psc")
Copy-Item (Join-Path $root "Scripts\Source\DW_HirePost.psc") (Join-Path $stage "Scripts\Source\DW_HirePost.psc")
Copy-Item (Join-Path $root "Seq\DynamicWarlords.seq") (Join-Path $stage "Seq\DynamicWarlords.seq")

if (Test-Path $zipPath) { Remove-Item $zipPath -Force }
Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.IO.Compression.ZipFile]::CreateFromDirectory($stage, $zipPath)
Remove-Item $stage -Recurse -Force

$dlMeta = @"
[General]
installed=false
uninstalled=false
"@
Set-Content -Path "$zipPath.meta" -Value $dlMeta -Encoding ASCII

Write-Host "Installed -> $dest"
Write-Host "Download  -> $zipPath"
Write-Host "In MO2: Downloads -> Dynamic Warlords 0.1.0.zip -> Install. Enable it, then use a new game or a save that never saw this plugin."
Get-ChildItem $dest -Recurse -File | Select-Object FullName, Length
