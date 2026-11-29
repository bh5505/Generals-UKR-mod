# Diagnose-SidesDelta.ps1 - compare a STOCK map's SidesList against our patched one.
# Suspicion: the patcher grew the side count to 16, which is exactly MAX_PLAYER_COUNT.
# If the PlayerList then has no room for the neutral player, the last sides (our Ukraine
# ones) can be dropped -> the AI owns nothing -> defeated on frame 1 -> instant "you win".
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'

function Get-Sides([string]$map) {
  $o = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'tools\PatchMapSides.ps1') -Dump -InMap $map 2>&1
  $names = @()
  foreach ($line in $o) {
    if ($line -match '^\s*\[\d+\]\s+(\S*)\s+faction=(\S*)') { $names += $matches[1] }
  }
  return $names
}

$stock = Join-Path $root 'mod\work\maptest\Maps\BarrenBadlands\BarrenBadlands.map'
$ours  = Join-Path $root 'mod\uk\Maps\Alpine Assault\Alpine Assault.map'

$s = Get-Sides $stock
$u = Get-Sides $ours
'=== STOCK (' + $s.Count + ' sides) ==='
$s | ForEach-Object { '   ' + $(if ($_ -eq '') { '<empty>' } else { $_ }) }
''
'=== OURS (' + $u.Count + ' sides) ==='
$u | ForEach-Object { '   ' + $(if ($_ -eq '') { '<empty>' } else { $_ }) }
''
'=== DELTA ==='
$removed = $s | Where-Object { $_ -ne '' -and $u -notcontains $_ }
$added   = $u | Where-Object { $_ -ne '' -and $s -notcontains $_ }
'   removed from stock: ' + (($removed | ForEach-Object { $_ }) -join ', ')
'   added by patch:     ' + (($added   | ForEach-Object { $_ }) -join ', ')
''
'   MAX_PLAYER_COUNT = 16'
'   ours has ' + $u.Count + ' sides; the neutral player also needs a slot.'
