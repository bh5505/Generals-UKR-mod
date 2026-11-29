# AD-VisibleDupes.ps1 - the invariant that actually matters to a player:
# do two cells that the player can SEE share the same pixels?
#
# Check-DuplicateCameos counts every DEFINED cell, visible or not. A drawing exposed under
# two names (one button, one unreferenced alias) is one picture a player sees once. That is
# a different thing from two buttons showing the same picture, and the difference decides
# whether a change is a regression.
#
# Reports:
#   VISIBLE-VISIBLE collisions  -> real player-facing defects
#   VISIBLE-ORPHAN collisions   -> aliasing; harmless on screen, inflates the gate count
#   ORPHAN-ORPHAN collisions    -> dead data
# Pure ASCII. Read-only.
param(
  [string]$AuditCsv = 'mod\work\review-ring\AD-final-audit.csv'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$rows = @(Import-Csv (Join-Path $root $AuditCsv))
$byHash = @{}
foreach ($r in $rows) {
  if (-not $byHash.ContainsKey($r.Hash)) { $byHash[$r.Hash] = @() }
  $byHash[$r.Hash] += $r
}
$vv = 0; $vo = 0; $oo = 0
$vvList = @()
foreach ($h in $byHash.Keys) {
  $g = @($byHash[$h])
  if ($g.Count -lt 2) { continue }
  $vis = @($g | Where-Object { $_.Visible -eq 'VISIBLE' })
  $or  = @($g | Where-Object { $_.Visible -ne 'VISIBLE' })
  if ($vis.Count -ge 2) {
    $vv++
    $vvList += ('{0}x: {1}' -f $vis.Count, (($vis | ForEach-Object { $_.Name }) -join ' = '))
  } elseif ($vis.Count -eq 1 -and $or.Count -ge 1) { $vo++ }
  else { $oo++ }
}
'=== visible-duplicate analysis ({0} cells, {1} distinct images) ===' -f $rows.Count, $byHash.Keys.Count
''
'  VISIBLE-VISIBLE collisions (real defects a player notices): {0}' -f $vv
foreach ($l in ($vvList | Sort-Object)) { '     {0}' -f $l }
''
'  VISIBLE-ORPHAN collisions (same drawing under 2 names; seen once): {0}' -f $vo
'  ORPHAN-ORPHAN collisions (dead data): {0}' -f $oo
''
$tot = @($rows | Where-Object { $_.Visible -eq 'VISIBLE' }).Count
'  visible cells: {0}   distinct visible images: {1}' -f $tot, @($rows | Where-Object { $_.Visible -eq 'VISIBLE' } | Group-Object Hash).Count
