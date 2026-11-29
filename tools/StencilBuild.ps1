# StencilBuild.ps1 - render every stencil cell at 120x96 (from a 4x canvas) and derive 60x48.
# Writes native TGAs into mod\work\ui\render\stencil\ as <Name>_120.tga and <Name>_60.tga.
param(
  [string]$OutDir = 'mod\work\ui\render\stencil',
  [string]$Only = ''
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'StencilIcons-More.ps1')

# ---------------------------------------------------------------- registry
# MappedImage name -> drawing function. Everything the four sheets reference.
$script:Registry = [ordered]@{
  # portraits / build cameo identities (both sheets share the art)
  'UkrPortrait_CmdCenter'     = 'Draw-CommandPost'
  'UkrCap_cc'                 = 'Draw-CommandPost'
  'UkrPortrait_Saper'         = 'Draw-Saper'
  'UkrCap_saper'              = 'Draw-Saper'
  'UkrPortrait_Strilets'      = 'Draw-Strilets'
  'UkrPortrait_Hranatometnyk' = 'Draw-Hranatometnyk'
  'UkrPortrait_Pidryvnyk'     = 'Draw-Pidryvnyk'
  'UkrPortrait_Diversant'     = 'Draw-Diversant'
  'UkrPortrait_TrophyTeam'    = 'Draw-TrophyTeam'
  'UkrPortrait_Volunteer'     = 'Draw-Volunteer'
  'UkrPortrait_Mobilisation'  = 'Draw-Mobilisation'
  # 'UkrPortrait_Sokol' is deliberately absent: the hero portrait is painted, not stencil.
  'UkrPortrait_Vesna'         = 'Draw-Vesna'
  'UkrPortrait_IglaPost'       = 'Draw-IglaPost'
  'UkrPortrait_Himars'        = 'Draw-HimarsBattery'
  'UkrPortrait_Barracks'      = 'Draw-Barracks'
  'UkrCap_kazarma'            = 'Draw-Barracks'
  'UkrPortrait_ArmourPlant'   = 'Draw-ArmourPlant'
  'UkrPortrait_AidDepot'      = 'Draw-AidDepot'
  'UkrCap_aid'                = 'Draw-AidDepot'
  'UkrPortrait_VolunteerCentre' = 'Draw-VolunteerCentre'
  'UkrPortrait_OfficersHouse' = 'Draw-OfficersHouse'
  'UkrPortrait_Pidpillia'     = 'Draw-TunnelNetwork'
  'UkrPortrait_ControlledMine' = 'Draw-ControlledMine'
  'UkrPortrait_Airfield'      = 'Draw-Airfield'
  'UkrPortrait_Patriot'       = 'Draw-PatriotBattery'
  'UkrPortrait_Shtab'         = 'Draw-Shtab'
  'UkrPortrait_T72'           = 'Draw-T72'
  'UkrPortrait_TrophyTank'    = 'Draw-TrophyTank'
  'UkrPortrait_Pickup'        = 'Draw-Technical'
  'UkrPortrait_Shilka'        = 'Draw-Shilka'
  'UkrPortrait_DemolitionTruck' = 'Draw-DemolitionTruck'
  'UkrPortrait_HimarsMobile'  = 'Draw-HimarsMobile'
  'UkrPortrait_Abrams'        = 'Draw-Abrams'
  'UkrPortrait_T64'           = 'Draw-T64'
  'UkrPortrait_MiG'           = 'Draw-MiG'
  'UkrPortrait_FPV'           = 'Draw-FPV'
  'UkrPortrait_Bober'         = 'Draw-Bober'
  'UkrPortrait_ReconDrone'    = 'Draw-ReconDrone'
  'UkrPortrait_Liutyi'        = 'Draw-Liutyi'
  'UkrPortrait_RebuildSite'   = 'Draw-RebuildSite'
  # unit build (60x48) cameos
  'UkrSUWorker'               = 'Draw-Saper'
  'UkrSURebel'                = 'Draw-Strilets'
  'UkrSURPG'                  = 'Draw-Hranatometnyk'
  'UkrSUTerrorist'            = 'Draw-Pidryvnyk'
  'UkrSUAngryMob'             = 'Draw-Mobilisation'
  'UkrSUHijacker'             = 'Draw-TrophyTeam'
  'UkrSUSaboteur'             = 'Draw-Diversant'
  'UkrSUScorpion'             = 'Draw-T72'
  'UkrSUTechnical'            = 'Draw-Technical'
  'UkrSUQuadCannon'           = 'Draw-Shilka'
  'UkrSUMarauder'             = 'Draw-TrophyTank'
  'UkrSUBombTruck'            = 'Draw-DemolitionTruck'
  'UkrSUScudLauncher'         = 'Draw-HimarsMobile'
  'UkrSAACommand'             = 'Draw-CommandPost'
  'UkrSUArmsDealer'           = 'Draw-ArmourPlant'
  'UkrSUBarracks'             = 'Draw-Barracks'
  'UkrSUBlackMarket'          = 'Draw-VolunteerCentre'
  'UkrSUPalace'               = 'Draw-OfficersHouse'
  'UkrSUSupplyCenter'         = 'Draw-AidDepot'
  'UkrSUTunnel'               = 'Draw-TunnelNetwork'
  'UkrSUStinger'              = 'Draw-IglaPost'
  'UkrSUHeadquarters'         = 'Draw-CommandPost'
  'UkrSUInflatableT72'        = 'Draw-T72'
  'UkrSUInflatableHimars'     = 'Draw-HimarsMobile'
  # science
  'ukr_sci_recon'             = 'Draw-Sci-Recon'
  'ukr_sci_repair'            = 'Draw-Sci-Repair'
  'ukr_sci_fpv'               = 'Draw-Sci-FPV'
  'ukr_sci_territorial'       = 'Draw-Sci-Territorial'
  'ukr_sci_salvage'           = 'Draw-Sci-Salvage'
  'ukr_sci_motorpool'         = 'Draw-Sci-MotorPool'
  'ukr_sci_relay'             = 'Draw-Sci-Relay'
  'ukr_sci_fibre'             = 'Draw-Sci-Fibre'
  'ukr_sci_artillery'         = 'Draw-Sci-Artillery'
  'ukr_sci_spg'               = 'Draw-Sci-SPG'
  'ukr_sci_ammo'              = 'Draw-Sci-Ammo'
  'ukr_sci_armour'            = 'Draw-Sci-Armour'
  'ukr_sci_ew'                = 'Draw-Sci-EW'
  'ukr_sci_counterbattery'    = 'Draw-Sci-CounterBattery'
  'ukr_sci_repair1'           = 'Draw-Sci-Repair1'
  'ukr_sci_repair2'           = 'Draw-Sci-Repair2'
  'ukr_sci_repair3'           = 'Draw-Sci-Repair3'
  'ukr_sci_himars'            = 'Draw-Sci-Himars'
  'ukr_sci_air'               = 'Draw-Sci-Air'
  'ukr_sci_deep2'             = 'Draw-Sci-Deep2'
  'ukr_sci_mobilise'          = 'Draw-Sci-Mobilise'
  # upgrades (both sheets)
  'ukr_upg_salvage'           = 'Draw-Upg-Salvage'
  'ukr_upg_ap'                = 'Draw-Upg-AP'
  'ukr_upg_armour'            = 'Draw-Upg-Armour'
  'ukr_upg_cbt'               = 'Draw-Upg-CBT'
  'ukr_upg_fibre'             = 'Draw-Upg-Fibre'
  'ukr_upg_mig'               = 'Draw-Upg-MiG'
  'ukr_act_repair'            = 'Draw-Act-Repair'
  'ukr_unit_recon'            = 'Draw-Unit-Recon'
  'ukr_unit_fpv'              = 'Draw-Unit-FPV'
  'ukr_upg2_coats'            = 'Draw-Upg2-Coats'
  'ukr_upg2_roofcages'        = 'Draw-Upg2-RoofCages'
  'ukr_upg2_netpaint'         = 'Draw-Upg2-NetPaint'
  'ukr_upg2_vehiclecages'     = 'Draw-Upg2-VehicleCages'
}


# ---- appended: the remaining build-button / support cells (A12f) ----------
$script:Registry['UkrSUArtilleryBarrage'] = 'Draw-ArtilleryBarrage'
$script:Registry['UkrSAArtillery'] = 'Draw-ArtilleryBarrage'
$script:Registry['UkrSABattleDrone'] = 'Draw-BattleDrone'
$script:Registry['UkrSARadarUpgrade'] = 'Draw-RadarUpgrade'
$script:Registry['UkrSAScout'] = 'Draw-ScoutDrone'
$script:Registry['UkrSASpGunship'] = 'Draw-Gunship'
$script:Registry['UkrSNBLKLotus2'] = 'Draw-BlackLotus'
$script:Registry['UkrSNInferno'] = 'Draw-InfernoCannon'
$script:Registry['UkrSNMig'] = 'Draw-MiG'
$script:Registry['UkrSSAnthraxBomb'] = 'Draw-ScudStorm'
$script:Registry['UkrSSAPShells'] = 'Draw-APShells'
$script:Registry['UkrSSCompositeArmor'] = 'Draw-CompositeArmor'
$script:Registry['UkrSSEMP'] = 'Draw-EMP'
$script:Registry['UkrSSGLAAmbush'] = 'Draw-Ambush'
$script:Registry['UkrSSHideBomb'] = 'Draw-HideBomb'
$script:Registry['UkrSSJunkRepair'] = 'Draw-JunkRepair'
$script:Registry['UkrSSMigArmor'] = 'Draw-MigArmor'
$script:Registry['UkrSSRadarVanScan'] = 'Draw-RadarVanScan'
$script:Registry['UkrSSRepair'] = 'Draw-RepairIcon'
$script:Registry['UkrSSScudStorm'] = 'Draw-ScudStorm'
$script:Registry['UkrSSSpySat'] = 'Draw-SpySat'
$script:Registry['UkrSUGPS01'] = 'Draw-GPS01'
$script:Registry['UkrSUJermanKell1'] = 'Draw-JarmenKell'
$script:Registry['UkrSUScudStorm'] = 'Draw-ScudStorm'
$script:Registry['UkrSUInflatableT72'] = 'Draw-T72'
$script:Registry['UkrSUInflatableHimars'] = 'Draw-HimarsMobile'
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$made = 0
$fails = @()
foreach ($name in $script:Registry.Keys) {
  if ($Only -and $name -notmatch $Only) { continue }
  $fn = $script:Registry[$name]
  if (-not (Get-Command $fn -ErrorAction SilentlyContinue)) { $fails += ($name + ' -> ' + $fn + ' (no such function)'); continue }
  try {
    $cv = New-Icon
    & $fn $cv
    $cv.g.Dispose()
    $buf = Get-StencilBuffer $cv
    $cv.bmp.Dispose()
    $b120 = Resize-Rgba $buf 120 96
    $b60 = Resize-Rgba $buf 60 48
    Write-Tga32 (Join-Path $OutDir ($name + '_120.tga')) $b120
    Write-Tga32 (Join-Path $OutDir ($name + '_60.tga')) $b60
    $made++
  } catch {
    $fails += ($name + ' -> ' + $fn + ' : ' + $_.Exception.Message)
  }
}
Write-Host ('cells drawn: ' + $made)
if ($fails.Count) { Write-Host ('FAILURES (' + $fails.Count + '):'); $fails | ForEach-Object { Write-Host ('  ' + $_) } }
