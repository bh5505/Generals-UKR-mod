# r6-subjstat.ps1 - subject-only statistics using the renderer's OWN exact mask.
# Usage: give the colour cell and its mask cell (same size).
param(
  [Parameter(Mandatory=$true)][string]$Cell,
  [Parameter(Mandatory=$true)][string]$Mask
)
$ErrorActionPreference='Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not ('R6Img.Img' -as [type])) {
  Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
}
$c = [R6Img.Img]::Load((Resolve-Path $Cell).Path)
$m = [R6Img.Img]::Load((Resolve-Path $Mask).Path)
$W = $c.W; $H = $c.H
# normalise mask to coverage (handles the 2x-downsampled grey mask)
$cov = New-Object bool[] ($W*$H)
for ($i = 0; $i -lt ($W*$H); $i++) { $cov[$i] = ((($m.A[$i] -shr 16) -band 0xFF) -ge 128) }
$sc = 0; $s = 0.0; $s2 = 0.0; $bmin = 255.0; $bmax = 0.0
for ($i = 0; $i -lt ($W*$H); $i++) {
  $l = $c.Lum($i)
  if ($cov[$i]) { $sc++; $s += $l; $s2 += $l*$l; if ($l -lt $bmin) { $bmin = $l }; if ($l -gt $bmax) { $bmax = $l } }
}
$mean = 0.0; $sd = 0.0
if ($sc -gt 0) { $mean = $s/$sc; $v = $s2/$sc - $mean*$mean; if ($v -gt 0) { $sd = [Math]::Sqrt($v) } }
Write-Host ("CELL {0}" -f [IO.Path]::GetFileName($Cell))
Write-Host ("SUBJECT px {0} ({1:N1}% of frame)  lum mean {2:N1}  sd {3:N1}  min {4:N0}  max {5:N0}  dynamic range {6:N0}" -f $sc, (100.0*$sc/($W*$H)), $mean, $sd, $bmin, $bmax, ($bmax-$bmin))
