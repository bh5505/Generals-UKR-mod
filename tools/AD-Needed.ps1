# AD-Needed.ps1 - the final list of images that genuinely need illustration, with the exact
# justification for each. Applies the gate's own decoy allowlist so it does not count
# deliberate duplicates, and only counts cells a player can actually see.
# Pure ASCII. Read-only.
param(
  [string]$AuditCsv = 'mod\work\review-ring\AD-audit-final.csv',
  [string]$Out = 'mod\work\review-ring\AD-needed.csv'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$rows = @(Import-Csv (Join-Path $root $AuditCsv))

# the gate's own allowlist: a decoy is SUPPOSED to look like the real thing
$allowed = @(
  @('UkrSUScudLauncher','UkrSUInflatableHimars'),
  @('UkrSUScorpion','UkrSUInflatableT72'),
  @('UkrSUMarauder','UkrSUInflatableT72'),
  @('UkrSUMarauder','UkrSUScorpion')
)
function Test-Allowed([string]$a, [string]$b) {
  foreach ($p in $allowed) {
    if (($p[0] -eq $a -and $p[1] -eq $b) -or ($p[0] -eq $b -and $p[1] -eq $a)) { return $true }
  }
  return $false
}

$byHash = @{}
foreach ($r in $rows) {
  if (-not $byHash.ContainsKey($r.Hash)) { $byHash[$r.Hash] = @() }
  $byHash[$r.Hash] += $r
}

# Which cell KEEPS the existing picture when a group of visible cells share one.
# Chosen by SUBJECT FIT, not by reference count: the shipped picture in each group is a
# single specific drawing, so exactly one of the cells is the right home for it. Everything
# else in the group needs its own new drawing. Hand-assigned and justified, because a
# reference-count tiebreak silently gave the rifleman portrait to the trophy crew.
# EVERY member of a non-blank group must appear here (missing names were a bug: they fell
# through to "(unassigned)" and were double-counted).
$keeper = @{
  # a soldier with a rifle -> the irregular rifleman keeps it
  'UkrSURebel'            = 'UkrSURebel'
  'UkrSUWorker'           = 'UkrSURebel'
  'UkrSUSaboteur'         = 'UkrSURebel'
  'UkrSUHijacker'         = 'UkrSURebel'
  # the same soldier drawing again at 120x96 -> the rifleman portrait keeps it
  'UkrPortrait_Strilets'  = 'UkrPortrait_Strilets'
  'UkrPortrait_Diversant' = 'UkrPortrait_Strilets'
  'UkrPortrait_TrophyTeam'= 'UkrPortrait_Strilets'
  'UkrPortrait_Saper'     = 'UkrPortrait_Strilets'
  # a winged aircraft -> the fixed-wing recon drone keeps it (GPS01 is a ground relay, not an aircraft)
  'UkrSAScout'            = 'UkrSAScout'
  'UkrSASpGunship'        = 'UkrSAScout'
  'UkrSUGPS01'            = 'UkrSAScout'
  # a tank -> a tank keeps it
  'UkrPortrait_T72'       = 'UkrPortrait_T72'
  'UkrPortrait_T64'       = 'UkrPortrait_T72'
  'UkrPortrait_Abrams'    = 'UkrPortrait_T72'
  'UkrPortrait_TrophyTank'= 'UkrPortrait_T72'
  # a domed building with flag poles -> the command centre keeps it
  'UkrCap_cc_P'           = 'UkrCap_cc_P'
  'UkrPortrait_CmdCenter' = 'UkrCap_cc_P'
  'UkrPortrait_OfficersHouse' = 'UkrCap_cc_P'
  'UkrPortrait_Shtab'     = 'UkrCap_cc_P'
  # a long low barracks block -> the barracks portrait keeps it
  'UkrPortrait_Barracks'  = 'UkrPortrait_Barracks'
  'UkrCap_kazarma_P'      = 'UkrPortrait_Barracks'
  # a supply shed stacked with crates -> the aid depot portrait keeps it
  'UkrPortrait_AidDepot'  = 'UkrPortrait_AidDepot'
  'UkrCap_aid_P'          = 'UkrPortrait_AidDepot'
  # a winged loitering drone -> the Liutyi portrait keeps it (Bober and the recon drone differ)
  'UkrPortrait_Liutyi'    = 'UkrPortrait_Liutyi'
  'UkrPortrait_Bober'     = 'UkrPortrait_Liutyi'
  'UkrPortrait_ReconDrone'= 'UkrPortrait_Liutyi'
  # a cratered site with a hazard diamond -> the controlled-mine portrait keeps it
  'UkrPortrait_ControlledMine' = 'UkrPortrait_ControlledMine'
  'UkrPortrait_RebuildSite'    = 'UkrPortrait_ControlledMine'
  # a wheeled launcher with the pod elevated -> the static Himars portrait keeps it;
  # HimarsMobile, a launcher truck in a different configuration, needs its own drawing
  'UkrPortrait_Himars'    = 'UkrPortrait_Himars'
  'UkrPortrait_HimarsMobile' = 'UkrPortrait_Himars'
  # a figure with a raised arm / recruitment queue -> the mobilisation portrait keeps it
  'UkrPortrait_Mobilisation' = 'UkrPortrait_Mobilisation'
  'UkrPortrait_Volunteer'    = 'UkrPortrait_Mobilisation'
}

$need = @()
# (A) visible cells sharing pixels with another visible cell, after the decoy allowlist
$ga = 0
foreach ($h in $byHash.Keys) {
  $g = @($byHash[$h] | Where-Object { $_.Visible -eq 'VISIBLE' })
  if ($g.Count -lt 2) { continue }
  $names = @($g | ForEach-Object { $_.Name })
  $allAllowed = $true
  for ($i = 0; $i -lt $names.Count; $i++) {
    for ($j = $i + 1; $j -lt $names.Count; $j++) {
      if (-not (Test-Allowed $names[$i] $names[$j])) { $allAllowed = $false }
    }
  }
  if ($allAllowed) { continue }
  $ga++
  # A shared BLANK is not a picture anybody can keep: every visible member needs art.
  $isBlank = (@($g | Where-Object { $_.Class -eq 'BLANK' }).Count -eq $g.Count)
  foreach ($r in $g) {
    $keep = ''
    if (-not $isBlank) {
      if (-not $keeper.ContainsKey($r.Name)) { throw ("keeper map missing '{0}' - every member of a non-blank group must be assigned" -f $r.Name) }
      $keep = $keeper[$r.Name]
    }
    if (-not $isBlank -and $keep -eq $r.Name) { continue }   # this one keeps the existing drawing
    if ($isBlank) { $keep = '(nothing - the shared image is empty)' }
    $need += [pscustomobject]@{
      Reason=if ($isBlank) { 'visible blank' } else { 'visible duplicate' }
      Cell=$r.Name; Size=$r.Size; Sheet=$r.Sheet; Colours=$r.Colours
      SharesWith=$keep; Group=$ga
      Detail=if ($isBlank) { 'all {0} cells share one EMPTY backdrop' -f $g.Count }
             else { '{0} cells show one picture; it belongs to {1}' -f $g.Count, $keep }
    }
  }
}
# (B) visible cells that are blank
foreach ($r in $rows) {
  if ($r.Visible -ne 'VISIBLE') { continue }
  if ($r.Class -ne 'BLANK') { continue }
  if (@($need | Where-Object { $_.Cell -eq $r.Name }).Count -gt 0) { continue }
  $need += [pscustomobject]@{
    Reason='visible blank'; Cell=$r.Name; Size=$r.Size; Sheet=$r.Sheet
    Colours=$r.Colours; SharesWith=''; Group=0
    Detail='renders the bare backdrop - no drawing at all'
  }
}

$needFull = Join-Path $root $Out
$need | Export-Csv -Path $needFull -NoTypeInformation -Encoding ASCII

'=== images that genuinely need illustration ==='
''
foreach ($g in @($need | Group-Object Reason)) {
  '--- {0} ({1}) ---' -f $g.Name, $g.Count
  foreach ($r in ($g.Group | Sort-Object Size, Cell)) {
    '   {0,-28} {1,-7} {2,-24} cfg={3,5}  {4}' -f $r.Cell,$r.Size,$r.Sheet,$r.Colours,$r.Detail
  }
  ''
}
'TOTAL IMAGES NEEDED: {0}' -f $need.Count
''
'by size:'
foreach ($g in @($need | Group-Object Size)) { '   {0,-8} {1}' -f $g.Name, $g.Count }
''
'Note: the 10 rank badges and the 3 x 192px general portraits are ORPHANED (nothing displays'
'them), so they are NOT in this list even though they are duplicated. Making art for them'
'would improve nothing until something displays them.'
''
'CSV: {0}' -f $Out
