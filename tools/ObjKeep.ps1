# ObjKeep.ps1 - keep a chosen subset of Object blocks at the NEW (v0.3) revision and
# revert every other block to the OLD (v0.2, booting) revision.
#
# Semantics: f(S) = S at v0.3, everything else at v0.2.
#   f(all 48) = CRASHED   (measured)
#   f({})     = BOOTED    (measured)
# so a binary search for a minimal crashing S finds the culprit block(s).
param(
  [Parameter(Mandatory=$true)][string]$Keep,
  [Parameter(Mandatory=$true)][string]$Tag,
  [int]$Reps = 1,
  [int]$TimeoutSec = 70
)
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$Keep = @($Keep | ForEach-Object { $_ -split ',' } | Where-Object { $_ } | ForEach-Object { $_.Trim() })

$all = @(
  'Ukr_Bober','Ukr_GLAHoleBase','Ukr_GAVehicleQuadCannon','Ukr_Melnik_GLAInfantryWorker',
  'Ukr_AmericaTankAbrams','Ukr_GALightTank','Ukr_SpyDrone','Ukr_GLABarracks',
  'Ukr_Zel_GLAHoleBase','Ukr_GLAInfantryWorker','Ukr_GATankScorpion','Ukr_Hrom_GLAHoleBase',
  'Ukr_Zel_UkraineCommandCenter','Ukr_ChinaJetMIG','Ukr_GLAStingerSite','Ukr_Airfield',
  'Ukr_GLATunnelNetwork','Ukr_Melnik_UkraineCommandCenter','Ukr_Vesna','Ukr_PatriotBattery',
  'Ukr_GLACommandCenter','Ukr_GLAInfantryRebel','Ukr_GLAInfantryHijacker','Ukr_HimarsBattery',
  'Ukr_StormVolunteer','Ukr_GLAInfantrySaboteur','Ukr_Liutyi','Ukr_GAVehicleBombTruck',
  'Ukr_GATankMarauder','Ukr_Zel_GLAInfantryWorker','Ukr_GLABlackMarket','Ukr_Hrom_GLAArmsDealer',
  'Ukr_Hrom_UkraineCommandCenter','Ukr_Sokol','Ukr_GLAInfantryRPGTrooper','Ukr_Zel_GLAArmsDealer',
  'Ukr_GAVehicleTechnical','Ukr_GLADemoTrap','Ukr_GLAInfantryTerrorist','Ukr_Melnik_GLABarracks',
  'Ukr_GLAArmsDealer','Ukr_Melnik_GLAHoleBase','Ukr_GAVehicleHimarsTruck','Ukr_GLAPalace',
  'Ukr_GLASupplyStash','Ukr_Shtab','Ukr_FPVDrone','Ukr_Hrom_GLAInfantryWorker'
)

$revert = @($all | Where-Object { $Keep -notcontains $_ })
$ini = Join-Path $w "mod\work\keep-$Tag.ini"
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\BlockSplice.ps1') -Blocks ($revert -join ',') -Out $ini | Out-Null
$o = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\ObjTest.ps1') -Ini $ini -Tag $Tag -Reps $Reps -TimeoutSec $TimeoutSec 2>&1
$o | Select-Object -Last 1
