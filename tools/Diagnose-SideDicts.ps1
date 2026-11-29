# Diagnose-SideDicts.ps1
# Decisive comparison: what keys does a STOCK skirmish side dict carry, versus the ones our
# patcher appends? A missing key (e.g. playerIsSkirmish) changes how the player is created,
# and a player that is never created owns no objects -> defeated on frame 1 -> instant win.
#
# This re-uses PatchMapSides.ps1's own reader by dot-sourcing it is not possible (it runs as a
# script), so we re-implement the minimal Dict reader here against the SidesList payload.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression | Out-Null

function Read-Int32([byte[]]$b, [ref]$p) { $v = [BitConverter]::ToInt32($b, $p.Value); $p.Value += 4; return $v }
function Read-Byte([byte[]]$b, [ref]$p) { $v = $b[$p.Value]; $p.Value += 1; return $v }

$f = 'C:\Users\libby\Default Project\mod\uk\Maps\Alpine Assault\Alpine Assault.map'
$b = [System.IO.File]::ReadAllBytes($f)

# --- locate SidesList chunk ---
$p = 0
$magic = [BitConverter]::ToInt32($b, 0)
$p = 4
$count = Read-Int32 $b ([ref]$p)
$toc = @()
for ($i=0; $i -lt $count; $i++) {
  $id = Read-Int32 $b ([ref]$p)
  $ver = Read-Int32 $b ([ref]$p)
  $data = Read-Int32 $b ([ref]$p)
  $size = Read-Int32 $b ([ref]$p)
  $toc += [pscustomobject]@{ Id=$id; Ver=$ver; Data=$data; Size=$size }
}
$sl = $toc | Where-Object { $_.Id -eq 7 } | Select-Object -First 1
if (-not $sl) { 'SidesList chunk (id 7) not found; ids are: ' + (($toc | ForEach-Object { $_.Id }) -join ','); exit 1 }

$ptr = $sl.Data
$nSides = Read-Int32 $b ([ref]$ptr)

function Read-Dict([byte[]]$b, [ref]$p) {
  $n = Read-Int32 $b ([ref]$p)
  $pairs = @()
  for ($k=0; $k -lt $n; $k++) {
    $dt = Read-Byte $b ([ref]$p)
    $key = Read-Int32 $b ([ref]$p)
    switch ($dt) {
      0 { $len = Read-Int32 $b ([ref]$p); $s=[System.Text.Encoding]::ASCII.GetString($b,$p.Value,$len); $p.Value+=$len; $pairs += [pscustomobject]@{Type='ASCII';Key=$key;Value=$s} }
      1 { $v = Read-Int32 $b ([ref]$p); $pairs += [pscustomobject]@{Type='INT';Key=$key;Value=$v} }
      2 { $v = Read-Byte $b ([ref]$p); $pairs += [pscustomobject]@{Type='BOOL';Key=$key;Value=$v} }
      3 { $v = [BitConverter]::ToSingle($b, $p.Value); $p.Value += 4; $pairs += [pscustomobject]@{Type='REAL';Key=$key;Value=$v} }
      4 { $len = Read-Int32 $b ([ref]$p); $s=[System.Text.Encoding]::Unicode.GetString($b,$p.Value,$len); $p.Value+=$len; $pairs += [pscustomobject]@{Type='UNICODE';Key=$key;Value=$s} }
      default { throw ("unknown dict type $dt at $($p.Value)") }
    }
  }
  return $pairs
}

'=== SidesList: ' + $nSides + ' sides ==='
for ($i=0; $i -lt $nSides; $i++) {
  $dict = Read-Dict $b ([ref]$ptr)
  $blc = Read-Int32 $b ([ref]$ptr)
  for ($j=0; $j -lt $blc; $j++) {
    $nl = Read-Int32 $b ([ref]$ptr); $ptr += $nl
    $nl = Read-Int32 $b ([ref]$ptr); $ptr += $nl
    $ptr += 16; $ptr += 4; $ptr += 1
  }
  $name = ($dict | Where-Object Key -eq 0 | ForEach-Object Value)
  $keys = ($dict | ForEach-Object { $_.Type }) -join ','
  '   [{0,2}] {1,-34} keys({2}) = {3}' -f $i, $name, $dict.Count, $keys
}
