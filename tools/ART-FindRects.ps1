# ART-FindRects.ps1 - list MappedImages whose drawn size matches a target box.
param(
  [Parameter(Mandatory=$true)][string]$Ini,
  [int]$W = 80, [int]$H = 31, [int]$Tol = 3
)
$ErrorActionPreference = 'Stop'
$l = Get-Content $Ini
$cur = $null; $tex = $null; $tw=$null; $th=$null
for ($i=0;$i -lt $l.Count;$i++) {
  $t = $l[$i].Trim()
  if ($t -match '^MappedImage\s+(\S+)') { $cur = $Matches[1]; $tex=$null; continue }
  if ($t -match '^Texture\s*=\s*(\S+)') { $tex = $Matches[1] }
  if ($t -match '^TextureWidth\s*=\s*(\d+)') { $tw = [int]$Matches[1] }
  if ($t -match '^TextureHeight\s*=\s*(\d+)') { $th = [int]$Matches[1] }
  if ($t -match '^Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
    $l0=[int]$Matches[1]; $t0=[int]$Matches[2]; $r0=[int]$Matches[3]; $b0=[int]$Matches[4]
    $cw = $r0-$l0+1; $ch = $b0-$t0+1
    if ([Math]::Abs($cw-$W) -le $Tol -and [Math]::Abs($ch-$H) -le $Tol) {
      "  {0,-26} {1,-22} {2}x{3}  coords {4},{5}..{6},{7}   (line {8})" -f $cur,$tex,$cw,$ch,$l0,$t0,$r0,$b0,($i+1)
    }
  }
}
