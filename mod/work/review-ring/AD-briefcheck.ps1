# AD-briefcheck.ps1 -- for every filename named in GROK-BRIEF-ROUND5, find its ACTUAL
# MappedImage rect size and sheet, and the size the brief tells the artist to draw.
$ErrorActionPreference = 'Stop'

$audit = Import-Csv (Join-Path $PSScriptRoot 'AD-final-audit.csv')
$sci = Import-Csv (Join-Path $PSScriptRoot 'AD-sci-census.csv')

# assemble a name -> (sheet, W, H, Refs, Visible) lookup
$lookup = @{}
foreach ($r in $audit) {
  if (-not $lookup.ContainsKey($r.Name)) { $lookup[$r.Name] = $r }
}
foreach ($r in $sci) {
  if (-not $lookup.ContainsKey($r.Name)) {
    $w = [int]$r.R - [int]$r.L
    $h = [int]$r.B - [int]$r.T
    $lookup[$r.Name] = [pscustomobject]@{
      Name = $r.Name; Sheet = 'ukr_ui_sci60.tga'; Size = ("{0}x{1}" -f $w, $h)
      L = $r.L; T = $r.T; Refs = $r.Refs; Visible = if ($r.Refs) { 'VISIBLE' } else { 'ORPHAN' }
      Colours = $r.Colours
    }
  }
}

# brief groups: name -> size the brief demands
$brief = @(
  @('ukr_sci_repair2', '60x48', 'G1 sci'),
  @('ukr_upg_salvage', '60x48', 'G1 sci'),
  @('ukr_upg_ap', '60x48', 'G1 sci'),
  @('ukr_upg_armour', '60x48', 'G1 sci'),
  @('ukr_upg_cbt', '60x48', 'G1 sci'),
  @('ukr_upg_fibre', '60x48', 'G1 sci'),
  @('ukr_upg_mig', '60x48', 'G1 sci'),
  @('ukr_unit_recon', '60x48', 'G1 sci'),
  @('ukr_unit_fpv', '60x48', 'G1 sci'),
  @('UkrSUHijacker', '60x48', 'G2 inf'),
  @('UkrSURebel', '60x48', 'G2 inf'),
  @('UkrSUSaboteur', '60x48', 'G2 inf'),
  @('UkrSUWorker', '60x48', 'G2 inf'),
  @('UkrPortrait_T72', '60x48', 'G3 tank'),
  @('UkrPortrait_TrophyTank', '60x48', 'G3 tank'),
  @('UkrPortrait_Abrams', '60x48', 'G3 tank'),
  @('UkrPortrait_T64', '60x48', 'G3 tank'),
  @('UkrPortrait_CmdCenter', '60x48', 'G4 bldg'),
  @('UkrPortrait_OfficersHouse', '60x48', 'G4 bldg'),
  @('UkrPortrait_Shtab', '60x48', 'G4 bldg'),
  @('UkrCap_cc_P', '60x48', 'G4 bldg'),
  @('UkrSABattleDrone', '60x48', 'G5 drone'),
  @('UkrSAScout', '60x48', 'G5 drone'),
  @('UkrSASpGunship', '60x48', 'G5 drone'),
  @('UkrSUGPS01', '60x48', 'G5 drone'),
  @('UkrSAArtillery', '60x48', 'G6 arty'),
  @('UkrSUScudLauncher', '60x48', 'G6 arty'),
  @('UkrSUScudStorm', '60x48', 'G6 arty'),
  @('ZelenskyPortrait_192', '192x192', 'G7 gen'),
  @('HromPortrait_192', '192x192', 'G7 gen'),
  @('MelnykPortrait_192', '192x192', 'G7 gen'),
  @('UkrPortrait_ControlledMine', '60x48', 'G8 pair'),
  @('UkrPortrait_RebuildSite', '60x48', 'G8 pair'),
  @('UkrPortrait_AidDepot', '60x48', 'G8 pair'),
  @('UkrCap_aid_P', '60x48', 'G8 pair'),
  @('UkrSNMig', '60x48', 'G8 pair'),
  @('UkrSSMigArmor', '60x48', 'G8 pair'),
  @('UkrSUHeadquarters', '60x48', 'G8 pair'),
  @('UkrSUPalace', '60x48', 'G8 pair'),
  @('UkrPortrait_Barracks', '60x48', 'G8 pair'),
  @('UkrCap_kazarma_P', '60x48', 'G8 pair'),
  @('UkrPortrait_Saper', '60x48', 'G8 pair'),
  @('UkrPortrait_Strilets', '60x48', 'G8 pair'),
  @('UkrPortrait_Diversant', '60x48', 'G8 pair'),
  @('UkrPortrait_TrophyTeam', '60x48', 'G8 pair'),
  @('UkrPortrait_Bober', '60x48', 'G8 pair'),
  @('UkrPortrait_ReconDrone', '60x48', 'G8 pair'),
  @('UkrPortrait_Liutyi', '60x48', 'G8 pair'),
  @('UkrPortrait_Himars', '60x48', 'G8 pair'),
  @('UkrPortrait_HimarsMobile', '60x48', 'G8 pair'),
  @('UkrPortrait_Volunteer', '60x48', 'G8 pair'),
  @('UkrPortrait_Mobilisation', '60x48', 'G8 pair'),
  @('ukr_sci_repair', '60x48', 'G8 pair'),
  @('ukr_act_repair', '60x48', 'G8 pair')
)

"{0,-28} {1,-10} {2,-10} {3,-10} {4,-22} {5}" -f 'NAME', 'BRIEF ASK', 'ACTUAL', 'MATCH', 'SHEET', 'STATUS'
"-" * 118
$mismatch = 0
$missing = 0
foreach ($b in $brief) {
  $n = $b[0]; $ask = $b[1]
  if (-not $lookup.ContainsKey($n)) {
    "{0,-28} {1,-10} {2,-10} {3,-10} {4,-22} {5}" -f $n, $ask, '--', '?', 'not in census', 'NOT FOUND'
    $missing++
    continue
  }
  $r = $lookup[$n]
  $act = $r.Size
  $ok = if ($act -eq $ask) { 'ok' } else { 'SIZE MISMATCH' }
  if ($ok -ne 'ok') { $mismatch++ }
  $vis = if ($r.PSObject.Properties.Name -contains 'Visible') { $r.Visible } else { '?' }
  "{0,-28} {1,-10} {2,-10} {3,-10} {4,-22} {5}" -f $n, $ask, $act, $ok, $r.Sheet, $vis
}
""
"SUMMARY: subjects=$($brief.Count)  size-mismatches=$mismatch  not-found=$missing"
