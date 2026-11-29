# AD-dupclass.ps1 -- classify every duplicate group by what the player actually sees.
$ErrorActionPreference = 'Stop'

$audit = Import-Csv (Join-Path $PSScriptRoot 'AD-final-audit.csv')
$sci = Import-Csv (Join-Path $PSScriptRoot 'AD-sci-census.csv')

# build one flat record set: name, sheet, w, h, hash, refsCount, visible, refFiles
$recs = @()
foreach ($r in $audit) {
  $parts = $r.Size -split 'x'
  $recs += [pscustomobject]@{
    Name = $r.Name; Sheet = $r.Sheet; W = [int]$parts[0]; H = [int]$parts[1]
    Hash = $r.Hash; Colours = $r.Colours; Edge = $r.Edge
    Refs = [int]$r.RefCount; RefFiles = $r.Refs; Visible = $r.Visible
  }
}
foreach ($r in $sci) {
  if ($audit | Where-Object { $_.Name -eq $r.Name }) { continue }
  $w = [int]$r.R - [int]$r.L; $h = [int]$r.B - [int]$r.T
  $refc = 0; if ($r.Refs) { $refc = ($r.Refs -split ';').Count }
  $recs += [pscustomobject]@{
    Name = $r.Name; Sheet = $r.Sheet; W = $w; H = $h
    Hash = $r.Hash; Colours = $r.Colours; Edge = $r.Edge
    Refs = $refc; RefFiles = $r.Refs; Visible = $(if ($refc -gt 0) { 'VISIBLE' } else { 'ORPHAN' })
  }
}

# group by hash
$groups = $recs | Where-Object { $_.Name } | Group-Object Hash | Where-Object { $_.Count -gt 1 }

function RoleOf([string]$name, [int]$w, [int]$h, [string]$refs) {
  if ($w -eq 192) { return 'GENERAL-SELECT 192' }
  if ($name -match '^ukr_(sci|upg|unit|act)_') { return 'SCIENCE/UPGRADE ICON' }
  if ($name -match 'UkrCap_') { return 'BUILD BUTTON (construction)' }
  if ($w -ge 120) { return 'PORTRAIT (object panel + select)' }
  if ($refs -match 'UkraineCommandButton') { return 'BUILD BUTTON' }
  return 'BUTTON'
}

$n = 0
$totalCells = 0
foreach ($g in ($groups | Sort-Object Count -Descending)) {
  $n++
  $members = $g.Group
  $totalCells += $g.Count
  $live = ($members | Where-Object { $_.Visible -eq 'VISIBLE' }).Count
  $dead = ($members | Where-Object { $_.Visible -ne 'VISIBLE' }).Count
  $first = $members[0]
  $role = RoleOf $first.Name $first.W $first.H $first.RefFiles
  $seen = if ($live -gt 0) { 'ROBUSTLY' } else { 'NO' }
  "GROUP {0,2}  {1} cells ({2} live / {3} dead)   {4}x{5}   {6}   {7} colours  edge {8}" -f $n, $g.Count, $live, $dead, $first.W, $first.H, $role, $first.Colours, $first.Edge
  foreach ($m in ($members | Sort-Object Visible, Name)) {
    "     [{0,-7}] {1,-28} {2}" -f $m.Visible.Substring(0, [Math]::Min(7, $m.Visible.Length)), $m.Name, ($m.RefFiles -replace ';', ', ')
  }
}
""
"GROUPS=$n  CELLS=$totalCells  (user reported 17 groups / 54 cells)"
