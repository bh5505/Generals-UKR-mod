# AD-probe3.ps1 -- locate the roundel disc bbox in ukr_cb_logo.tga and factionpage
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\tools\DdsOps.ps1"

# script-scope results (nested functions do not reliably see enclosing vars in PS 5.1)
$script:BX0 = 0; $script:BY0 = 0; $script:BX1 = 0; $script:BY1 = 0; $script:BCNT = 0

function IsDisc([int]$v) {
  $b = $v -band 0xFF; $g = ($v -shr 8) -band 0xFF; $r = ($v -shr 16) -band 0xFF
  if (($b -gt 55) -and ($b -gt ($r + 22)) -and ($g -gt 30)) { return $true }
  if (($r -gt 110) -and ($g -gt 85) -and ($b -lt 95) -and ($r -gt ($b + 50))) { return $true }
  return $false
}

function DoBBox([string]$path, [int]$x0, [int]$y0, [int]$x1, [int]$y1) {
  $img = ReadTga $path
  $w = $img.W; $px = $img.Px
  $mnx = 99999; $mxx = -1; $mny = 99999; $mxy = -1; $cnt = 0
  for ($y = $y0; $y -lt $y1; $y++) {
    $row = $y * $w
    for ($x = $x0; $x -lt $x1; $x++) {
      if (IsDisc $px[$row + $x]) {
        $cnt++
        if ($x -lt $mnx) { $mnx = $x }
        if ($x -gt $mxx) { $mxx = $x }
        if ($y -lt $mny) { $mny = $y }
        if ($y -gt $mxy) { $mxy = $y }
      }
    }
  }
  $script:BX0 = $mnx; $script:BY0 = $mny; $script:BX1 = $mxx; $script:BY1 = $mxy; $script:BCNT = $cnt
}

$cb = Join-Path $PSScriptRoot '..\..\uk\Art\Textures\ukr_cb_logo.tga'
DoBBox $cb 0 0 256 128
$dw = $script:BX1 - $script:BX0 + 1
$dh = $script:BY1 - $script:BY0 + 1
"cb_logo: count=$($script:BCNT)  x=$($script:BX0)..$($script:BX1) w=$dw  y=$($script:BY0)..$($script:BY1) h=$dh"
"cb_logo centre = ({0},{1})" -f [int](($script:BX0 + $script:BX1) / 2), [int](($script:BY0 + $script:BY1) / 2)

$img = ReadTga $cb
$w = $img.W; $px = $img.Px
"cb_logo per-row extent:"
for ($y = $script:BY0; $y -le $script:BY1; $y++) {
  $rx0 = 99999; $rx1 = -1; $row = $y * $w
  for ($x = 0; $x -lt 256; $x++) {
    if (IsDisc $px[$row + $x]) { if ($x -lt $rx0) { $rx0 = $x }; if ($x -gt $rx1) { $rx1 = $x } }
  }
  if ($rx1 -ge 0) { "   y{0,-3} {1}..{2}  w={3}" -f $y, $rx0, $rx1, ($rx1 - $rx0 + 1) }
}

""
$fp = Join-Path $PSScriptRoot '..\..\uk\Art\Textures\ukr_ui_factionpage.tga'
DoBBox $fp 96 96 704 600
"factionpage crest: count=$($script:BCNT) x=$($script:BX0)..$($script:BX1) y=$($script:BY0)..$($script:BY1)"
"factionpage centre = ({0},{1})" -f [int](($script:BX0 + $script:BX1) / 2), [int](($script:BY0 + $script:BY1) / 2)
