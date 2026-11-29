# A12-AtlasSat.ps1 - read a 32-bit TGA and report saturation of named cells.
# Distinguishes "the shipped cameo art is greyscale" (ART defect) from "the game did not load
# the texture" (PACKAGING defect) - they have different fixes, so the distinction matters.
param(
  [Parameter(Mandatory=$true)][string]$Texture,
  [Parameter(Mandatory=$true)][string]$Cells
)
$ErrorActionPreference = 'Stop'

function Read-Tga([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  $type = $b[2]
  $w = [int]$b[12] + ([int]$b[13] -shl 8)
  $h = [int]$b[14] + ([int]$b[15] -shl 8)
  $bpp = $b[16]
  $desc = $b[17]
  $originTop = [bool]($desc -band 0x20)
  $off = 18
  if ($b[1] -ne 0) { $off += 256 * 4 }
  $div = [int]($bpp / 8)
  $px = New-Object 'int[]' ($w * $h)
  for ($fy = 0; $fy -lt $h; $fy++) {
    $ty = if ($originTop) { $fy } else { $h - 1 - $fy }
    $base = $off + $fy * $w * $div
    for ($x = 0; $x -lt $w; $x++) {
      $o = $base + $x * $div
      $px[$ty * $w + $x] = (($b[$o + 2]) -shl 16) -bor (($b[$o + 1]) -shl 8) -bor ($b[$o])
    }
  }
  return @{ W = $w; H = $h; Px = $px }
}

$r = Read-Tga $Texture
"atlas: $(Split-Path $Texture -Leaf)  $($r.W)x$($r.H)"
foreach ($c in ($Cells -split ';')) {
  $p = $c -split ':'
  if ($p.Count -ne 2) { continue }
  $nm = $p[0].Trim()
  $v = $p[1] -split ','
  if ($v.Count -ne 4) { continue }
  $x0 = [int]$v[0]; $y0 = [int]$v[1]; $x1 = [int]$v[2]; $y1 = [int]$v[3]
  $satS = 0.0; $n = 0; $lumS = 0.0
  for ($y = $y0; $y -lt $y1; $y++) {
    for ($x = $x0; $x -lt $x1; $x++) {
      $q = $r.Px[$y * $r.W + $x]
      $rr = ($q -shr 16) -band 0xFF; $gg = ($q -shr 8) -band 0xFF; $bb = $q -band 0xFF
      $mx = [Math]::Max($rr, [Math]::Max($gg, $bb))
      $mn = [Math]::Min($rr, [Math]::Min($gg, $bb))
      if ($mx -gt 18) { $satS += (($mx - $mn) / [double]$mx) }
      $lumS += (0.299 * $rr + 0.587 * $gg + 0.114 * $bb)
      $n++
    }
  }
  if ($n -eq 0) { continue }
  $sat = $satS / $n
  $verdict = if ($sat -ge 0.18) { 'COLOURED' } else { 'GREYSCALE' }
  "{0,-14} sat={1:N3} lum={2,3}  {3}" -f $nm, $sat, [int]($lumS / $n), $verdict
}
