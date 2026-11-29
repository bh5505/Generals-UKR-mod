# A12f-TgaCell.ps1 - measure ONE MappedImage cell of a shipped .tga, as numbers.
# Answers "is this button's art actually present, or is the cell empty?" without viewing it.
param(
  [Parameter(Mandatory=$true)][string]$Tga,
  [Parameter(Mandatory=$true)][string]$Coords,   # 'L,T,R,B'
  [int]$TextureWidth = 0                          # MappedImage TextureWidth (for scaling)
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$r = ReadTga $Tga
$w = $r.W; $h = $r.H; $px = $r.Px
$c = $Coords -split ',' | ForEach-Object { [int]$_ }
$l = $c[0]; $t = $c[1]; $rr = $c[2]; $bb = $c[3]
# MappedImage coords are in TextureWidth/TextureHeight space; scale to the real file when given.
$sx = 1.0; $sy = 1.0
if ($TextureWidth -gt 0 -and $TextureWidth -ne $w) { $sx = $w / [double]$TextureWidth; $sy = $h / [double]$TextureWidth }
$x0 = [int]($l * $sx); $x1 = [int]($rr * $sx); $y0 = [int]($t * $sy); $y1 = [int]($bb * $sy)
Write-Host ("file {0}  real {1}x{2}  declared {3}  mapped rect {4},{5}..{6},{7} -> px {8},{9}..{10},{11}" -f `
  (Split-Path $Tga -Leaf), $w, $h, $TextureWidth, $l, $t, $rr, $bb, $x0, $y0, $x1, $y1)
$rs = 0.0; $gs = 0.0; $bs = 0.0; $lum = 0.0; $spread = 0.0; $n = 0
$set = New-Object 'System.Collections.Generic.HashSet[int]'
$black = 0; $opaque = 0
for ($y = $y0; $y -lt $y1; $y++) {
  for ($x = $x0; $x -lt $x1; $x++) {
    if ($x -lt 0 -or $y -lt 0 -or $x -ge $w -or $y -ge $h) { continue }
    $p = $px[$y * $w + $x]
    $cr = ($p -shr 16) -band 0xFF; $cg = ($p -shr 8) -band 0xFF; $cb = $p -band 0xFF; $ca = ($p -shr 24) -band 0xFF
    $rs += $cr; $gs += $cg; $bs += $cb
    $lum += (0.299 * $cr + 0.587 * $cg + 0.114 * $cb)
    $mx = [Math]::Max($cr, [Math]::Max($cg, $cb)); $mn = [Math]::Min($cr, [Math]::Min($cg, $cb))
    $spread += ($mx - $mn)
    if ($ca -gt 8) { $opaque++ }
    if (($cr + $cg + $cb) -lt 30) { $black++ }
    [void]$set.Add($p)
    $n++
  }
}
if ($n -eq 0) { Write-Host 'CELL OUT OF RANGE'; exit 1 }
Write-Host ("CELL: {0} px  rgb({1},{2},{3})  lum={4:N1}  spread={5:N1}  distinctColours={6}  opaque={7:N1}%  nearBlack={8:N1}%" -f `
  $n, [int]($rs / $n), [int]($gs / $n), [int]($bs / $n), ($lum / $n), ($spread / $n), $set.Count, (100.0 * $opaque / $n), (100.0 * $black / $n))
$verdict = if ($set.Count -le 8 -or ($spread / $n) -lt 3) { 'EMPTY / FLAT - no real art in this cell' } else { 'HAS ART' }
Write-Host ("VERDICT: {0}" -f $verdict)
