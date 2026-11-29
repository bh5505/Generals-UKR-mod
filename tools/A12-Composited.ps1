# A12-Composited.ps1 - is an in-game grey icon the ATLAS ART itself (composited over black)?
# Take the atlas cell's RGB, composite it over a black background (what the UI does when a texture
# is drawn without its alpha channel), and compare with the brightness actually rendered on screen.
#   atlas-composited-over-black is bright  -> the ART is fine, the GAME is not drawing it (engine/load)
#   atlas-composited-over-black is black   -> the cells really are black in the file (art generation bug)
param(
  [Parameter(Mandatory=$true)][string]$Texture,
  [Parameter(Mandatory=$true)][string]$Cells
)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Texture)
$w = [int]$b[12] + ([int]$b[13] -shl 8)
$h = [int]$b[14] + ([int]$b[15] -shl 8)
$bpp = [int]$b[16]; $desc = [int]$b[17]
$originTop = [bool]($desc -band 0x20)
$off = 18; if ($b[1] -ne 0) { $off += 256 * 4 }
$div = [int]($bpp / 8)
"texture $(Split-Path $Texture -Leaf) ${w}x${h} bpp=$bpp originTop=$originTop"
"cell                 lumRGB  lumOverBlack  opaque%"
foreach ($c in ($Cells -split ';')) {
  $p = $c -split ':'; if ($p.Count -ne 2) { continue }
  $nm = $p[0].Trim(); $v = $p[1] -split ','; if ($v.Count -ne 4) { continue }
  $x0 = [int]$v[0]; $y0 = [int]$v[1]; $x1 = [int]$v[2]; $y1 = [int]$v[3]
  $n = 0; $lum = 0.0; $lumA = 0.0; $op = 0
  for ($y = $y0; $y -lt $y1; $y++) {
    $fy = if ($originTop) { $y } else { $h - 1 - $y }
    for ($x = $x0; $x -lt $x1; $x++) {
      $o = $off + ($fy * $w + $x) * $div
      $bb = [int]$b[$o]; $gg = [int]$b[$o + 1]; $rr = [int]$b[$o + 2]
      $aa = if ($div -eq 4) { [int]$b[$o + 3] } else { 255 }
      $lum += (0.299 * $rr + 0.587 * $gg + 0.114 * $bb)
      # premultiplied-style composite over black = rgb * alpha
      $lumA += (0.299 * $rr * $aa / 255.0 + 0.587 * $gg * $aa / 255.0 + 0.114 * $bb * $aa / 255.0)
      if ($aa -gt 16) { $op++ }
      $n++
    }
  }
  if ($n -eq 0) { continue }
  "{0,-20} {1,5}  {2,11:N0}  {3,6:N1}%" -f $nm, [int]($lum / $n), ($lumA / $n), (100.0 * $op / $n)
}
