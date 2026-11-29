# AD-SciCellHash.ps1 - hash the actual pixels of each science cell and group identical art.
#
# AD-ScienceCells.ps1 showed nine cells with identical measurements; AD-SciCoordCollision.ps1
# proved their rects are all DISTINCT. So the duplication is in the ART, not the wiring: nine
# different places on the sheet hold the same picture. This hashes the real bytes to name them.
#
# ASCII only. Read-only.
param(
  [string]$Sheet = '',
  [string]$Ini = '',
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
if (-not $Sheet) { $Sheet = Join-Path $root 'mod\uk\Art\Textures\ukr_ui_sci60.tga' }
if (-not $Ini)   { $Ini   = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI' }

$bt = [System.IO.File]::ReadAllBytes($Sheet)
$sw = [int]$bt[12] -bor ([int]$bt[13] -shl 8)
$sh = [int]$bt[14] -bor ([int]$bt[15] -shl 8)
$div = [int]($bt[16] / 8)
$topDown = (($bt[17] -band 0x20) -ne 0)
$off = 18 + [int]$bt[0]

function Get-CellBytes([int]$l, [int]$t, [int]$r, [int]$b) {
  $w = $r - $l; $h = $b - $t
  $buf = [byte[]]::new($w * $h * 3)
  $i = 0
  for ($y = 0; $y -lt $h; $y++) {
    $sy = if ($topDown) { $t + $y } else { $sh - 1 - ($t + $y) }
    for ($x = 0; $x -lt $w; $x++) {
      $o = $off + ($sy * $sw + $l + $x) * $div
      $buf[$i] = $bt[$o]; $buf[$i + 1] = $bt[$o + 1]; $buf[$i + 2] = $bt[$o + 2]; $i += 3
    }
  }
  return $buf
}

function Get-Hash([byte[]]$bytes) {
  $md5 = [System.Security.Cryptography.MD5]::Create()
  return ([System.BitConverter]::ToString($md5.ComputeHash($bytes))).Replace('-', '')
}

if ($SelfTest) {
  '=== SELF-TEST: hashing must distinguish two different rects and match a rect to itself ==='
  $a = Get-CellBytes 1 1 61 49
  $b = Get-CellBytes 63 1 123 49
  $a2 = Get-CellBytes 1 1 61 49
  $ha = Get-Hash $a; $hb = Get-Hash $b; $ha2 = Get-Hash $a2
  '  same rect twice  : equal={0}' -f ($ha -eq $ha2)
  '  two different rects: differ={0}  ({1} vs {2})' -f ($ha -ne $hb), $ha.Substring(0, 8), $hb.Substring(0, 8)
  $ok = (($ha -eq $ha2) -and ($ha -ne $hb))
  'RESULT: ' + $(if ($ok) { 'PASS' } else { 'FAIL' })
  exit $(if ($ok) { 0 } else { 1 })
}

$lines = [System.IO.File]::ReadAllLines($Ini, [System.Text.Encoding]::UTF8)
$imgs = @(); $cur = $null
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)') { $cur = [pscustomobject]@{ Name = $matches[1]; Tex = ''; L = -1; T = 0; R = 0; B = 0 }; continue }
  if ($cur) {
    if ($lines[$i] -match '^\s*Texture\s*=\s*(\S+)') { $cur.Tex = $matches[1] }
    if ($lines[$i] -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.L = [int]$matches[1]; $cur.T = [int]$matches[2]; $cur.R = [int]$matches[3]; $cur.B = [int]$matches[4]
    }
    if ($lines[$i] -match '^\s*End\s*$') { if ($cur.L -ge 0) { $imgs += $cur }; $cur = $null }
  }
}

$mine = @($imgs | Where-Object { $_.Tex -eq (Split-Path $Sheet -Leaf) })
"sheet {0} {1}x{2}   cells {3}" -f (Split-Path $Sheet -Leaf), $sw, $sh, $mine.Count
$rows = @()
foreach ($m in $mine) {
  $h = Get-Hash (Get-CellBytes $m.L $m.T $m.R $m.B)
  $rows += [pscustomobject]@{ Name = $m.Name; Hash = $h; Rect = ('{0},{1}-{2},{3}' -f $m.L, $m.T, $m.R, $m.B) }
}
''
'=== cells grouped by identical art ==='
$dups = @($rows | Group-Object Hash | Where-Object { $_.Count -gt 1 } | Sort-Object { -$_.Count })
foreach ($g in $dups) {
  '  {0}x identical  {1}' -f $g.Count, $g.Group[0].Hash.Substring(0, 12)
  foreach ($m in $g.Group) { '        - {0,-24} rect {1}' -f $m.Name, $m.Rect }
}
''
'unique art: {0} of {1} cells   duplicate groups: {2}   cells wasted: {3}' -f `
  (@($rows | Group-Object Hash).Count), $rows.Count, $dups.Count, (($dups | ForEach-Object { $_.Count - 1 }) | Measure-Object -Sum).Sum
