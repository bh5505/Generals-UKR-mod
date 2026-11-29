# A12-AtlasAlpha.ps1 - report ALPHA coverage plus RGB stats for named atlas cells.
# A cameo cell that is mostly alpha=0 renders as nothing; a cell that is opaque but near-black
# renders as a black/grey square. Those are different defects, so measure alpha explicitly.
param(
  [Parameter(Mandatory=$true)][string]$Texture,
  [Parameter(Mandatory=$true)][string]$Cells
)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Texture)
$w = [int]$b[12] + ([int]$b[13] -shl 8)
$h = [int]$b[14] + ([int]$b[15] -shl 8)
$bpp = [int]$b[16]; $desc = $b[17]
$originTop = [bool]($desc -band 0x20)
$off = 18; if ($b[1] -ne 0) { $off += 256 * 4 }
$div = [int]($bpp / 8)
"texture $(Split-Path $Texture -Leaf) ${w}x${h} bpp=$bpp"
foreach ($c in ($Cells -split ';')) {
  $p = $c -split ':' ; if ($p.Count -ne 2) { continue }
  $nm = $p[0].Trim(); $v = $p[1] -split ','; if ($v.Count -ne 4) { continue }
  $x0 = [int]$v[0]; $y0 = [int]$v[1]; $x1 = [int]$v[2]; $y1 = [int]$v[3]
  $n = 0; $opaque = 0; $lumS = 0.0; $satS = 0.0
  for ($y = $y0; $y -lt $y1; $y++) {
    $fy = if ($originTop) { $y } else { $h - 1 - $y }
    for ($x = $x0; $x -lt $x1; $x++) {
      $o = $off + ($fy * $w + $x) * $div
      $bb = [int]$b[$o]; $gg = [int]$b[$o + 1]; $rr = [int]$b[$o + 2]
      $aa = if ($div -eq 4) { [int]$b[$o + 3] } else { 255 }
      if ($aa -gt 16) { $opaque++ }
      $mx = [Math]::Max($rr, [Math]::Max($gg, $bb)); $mn = [Math]::Min($rr, [Math]::Min($gg, $bb))
      if ($mx -gt 18) { $satS += (($mx - $mn) / [double]$mx) }
      $lumS += (0.299 * $rr + 0.587 * $gg + 0.114 * $bb)
      $n++
    }
  }
  if ($n -eq 0) { continue }
  $cov = 100.0 * $opaque / $n
  "{0,-14} alphaCov={1,5:N1}%  lum={2,3}  sat={3:N3}" -f $nm, $cov, [int]($lumS / $n), ($satS / $n)
}
