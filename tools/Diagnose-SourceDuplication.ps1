# Diagnose-SourceDuplication.ps1
# Are the duplicated cells duplicated IN THE SOURCE ART, or introduced by packing?
# If the source PNGs are byte-identical, no packer can fix it - the art must be redrawn.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$stage = Join-Path $root 'mod\work\art\grok-final'

$groups = @(
  @('UkrPortrait_T72','UkrPortrait_TrophyTank','UkrPortrait_Abrams','UkrPortrait_T64'),
  @('UkrPortrait_CmdCenter','UkrPortrait_OfficersHouse','UkrPortrait_Shtab'),
  @('UkrPortrait_Saper','UkrPortrait_Strilets','UkrPortrait_Diversant','UkrPortrait_TrophyTeam'),
  @('UkrPortrait_Bober','UkrPortrait_ReconDrone','UkrPortrait_Liutyi'),
  @('UkrZelenskyPortrait192','UkrHromPortrait192','UkrMelnykPortrait192'),
  @('UkrSUHijacker','UkrSURebel','UkrSUSaboteur','UkrSUWorker'),
  @('UkrSABattleDrone','UkrSAScout','UkrSASpGunship','UkrSUGPS01'),
  @('UkrSAArtillery','UkrSUScudLauncher','UkrSUScudStorm','UkrSUInflatableHimars'),
  @('UkrSUMarauder','UkrSUScorpion','UkrSUInflatableT72'),
  @('ukr_sci_repair2','ukr_upg_salvage','ukr_upg_ap','ukr_upg_armour','ukr_upg_cbt','ukr_upg_fibre','ukr_upg_mig','ukr_unit_recon','ukr_unit_fpv')
)

'=== does each duplicate GROUP share ONE source image? ==='
$allIdentical = 0; $partial = 0; $distinct = 0
foreach ($g in $groups) {
  $seen = @{}
  $have = 0
  foreach ($n in $g) {
    $p = Join-Path $stage ($n + '.png')
    if (-not (Test-Path $p)) { continue }
    $have++
    $h = (Get-FileHash -LiteralPath $p -Algorithm MD5).Hash
    if (-not $seen.ContainsKey($h)) { $seen[$h] = @() }
    $seen[$h] += $n
  }
  if ($have -eq 0) { '   {0,-28} no source pngs' -f $g[0]; continue }
  $verdict = if ($seen.Count -eq 1) { 'ONE image for all'; $allIdentical++ }
             elseif ($seen.Count -eq $have) { 'all distinct in source'; $distinct++ }
             else { 'partly distinct'; $partial++ }
  '   {0,2} names -> {1,2} distinct source image(s)   {2}' -f $have, $seen.Count, $verdict
  if ($seen.Count -lt $have) {
    $seen.GetEnumerator() | Where-Object { $_.Value.Count -gt 1 } | ForEach-Object {
      '        {0}x same: {1}' -f $_.Value.Count, ($_.Value -join ' = ')
    }
  }
}
''
'   groups sharing ONE image : ' + $allIdentical
'   groups partly distinct   : ' + $partial
'   groups fully distinct    : ' + $distinct
''
'CONCLUSION: if a group is "ONE image for all", the defect is in the DELIVERED ART.'
'No packer, rename or grading step can fix it. It needs new drawings.'
