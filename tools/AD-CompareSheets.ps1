# AD-CompareSheets.ps1 - compare two ukr_ui_sci60.tga sheets cell by cell, using the rects
# from the MappedImage INI. Tells us exactly which cells differ, so a repair can splice ONLY
# the damaged cells and leave working art byte-identical.
# Pure ASCII. Read-only.
param(
  [string]$A = 'mod\uk\Art\Textures\ukr_ui_sci60.tga',
  [string]$B = 'C:\Users\libby\AppData\Local\Temp\opencode\ad-scirepro\ukr_ui_sci60.tga',
  [string]$IniPath = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
function Read-Plane([string]$p) {
  $b = [IO.File]::ReadAllBytes($p)
  return @{
    W = [int]$b[12] + 256*[int]$b[13]
    H = [int]$b[14] + 256*[int]$b[15]
    D = [int]($b[16]/8)
    Top = [bool]($b[17] -band 0x20)
    Off = $(if ($b[1] -ne 0) { 18 + $b[0]*4 } else { 18 })
    B = $b
  }
}
$pa = Read-Plane (Join-Path $root $A)
$pb = Read-Plane $B
'A: {0}x{1}' -f $pa.W,$pa.H
'B: {0}x{1}' -f $pb.W,$pb.H

$rects = @{}; $order = @()
$cur = $null
foreach ($line in [IO.File]::ReadLines((Join-Path $root $IniPath))) {
  if ($line -match '^\s*MappedImage\s+(\S+)') { $cur = @{ n=$Matches[1]; tex=''; l=0;t=0;r=0;b=0 }; continue }
  if ($cur) {
    if ($line -match '^\s*Texture\s*=\s*(\S+)') { $cur.tex = $Matches[1] }
    elseif ($line -match 'Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.l=[int]$Matches[1]; $cur.t=[int]$Matches[2]; $cur.r=[int]$Matches[3]; $cur.b=[int]$Matches[4]
    }
    elseif ($line -match '^\s*End\s*$') { $rects[$cur.n] = $cur; $order += $cur.n; $cur = $null }
  }
}

function Get-CellBytes($pl, [int]$l, [int]$t, [int]$r, [int]$b) {
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  $ms = New-Object System.IO.MemoryStream
  for ($yy = $t; $yy -lt $b; $yy++) {
    $sy = if ($pl.Top) { $yy } else { $pl.H-1-$yy }
    for ($xx = $l; $xx -lt $r; $xx++) {
      $o = $pl.Off + (($sy*$pl.W)+$xx)*$pl.D
      $ms.WriteByte($pl.B[$o]); $ms.WriteByte($pl.B[$o+1]); $ms.WriteByte($pl.B[$o+2])
      [void]$set.Add((([int]$pl.B[$o+2] -shl 16) -bor ([int]$pl.B[$o+1] -shl 8) -bor [int]$pl.B[$o]))
    }
  }
  $arr = $ms.ToArray(); $ms.Dispose()
  $md5 = [System.BitConverter]::ToString(
    [System.Security.Cryptography.MD5]::Create().ComputeHash($arr)).Replace('-','')
  return @{ Hash=$md5; Colours=$set.Count }
}

''
'  {0,-24} {1,8} {2,8}  {3}' -f 'cell','A cfg','B cfg','status'
$same = 0; $diff = 0
foreach ($n in $order) {
  $im = $rects[$n]
  if ($im.tex -ne 'ukr_ui_sci60.tga') { continue }
  $ca = Get-CellBytes $pa $im.l $im.t $im.r $im.b
  $cb = Get-CellBytes $pb $im.l $im.t $im.r $im.b
  $st = 'identical'
  if ($ca.Hash -ne $cb.Hash) { $st = 'DIFFERS'; $diff++ } else { $same++ }
  '  {0,-24} {1,8} {2,8}  {3}' -f $n, $ca.Colours, $cb.Colours, $st
}
''
'identical: {0}   differs: {1}' -f $same, $diff
