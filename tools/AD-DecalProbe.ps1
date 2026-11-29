# AD-DecalProbe.ps1 - dump the actual most-saturated blue/yellow pixels per cameo, so the mask
# thresholds are derived from the art instead of guessed.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot -Parent
$tex = Join-Path $root 'mod\uk\Art\Textures'
function ReadTgaTopDown([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] -bor ([int]$b[13] -shl 8); $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $bmp = New-Object System.Drawing.Bitmap($w, $h)
  for ($y = 0; $y -lt $h; $y++) { $row = $h - 1 - $y; $off = 18 + ($row * $w * 4)
    for ($x = 0; $x -lt $w; $x++) { $j = $off + ($x * 4)
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb([int]$b[$j+3],[int]$b[$j+2],[int]$b[$j+1],[int]$b[$j])) } }
  return $bmp
}

foreach ($f in 'ukr_port_t64.tga','ukr_port_t72.tga','ukr_port_abrams.tga','ukr_port_trophy.tga','ukr_port_cmdcenter.tga','ukr_port_shtab.tga') {
  $bmp = ReadTgaTopDown (Join-Path $tex $f)
  "===== $f ====="
  $best = New-Object 'System.Collections.Generic.List[object]'
  for ($y = 0; $y -lt 96; $y++) {
    for ($x = 0; $x -lt 120; $x++) {
      $c = $bmp.GetPixel($x, $y)
      $R=[int]$c.R;$G=[int]$c.G;$B=[int]$c.B
      $mx=[Math]::Max($R,[Math]::Max($G,$B)); $mn=[Math]::Min($R,[Math]::Min($G,$B))
      if ($mx -lt 30) { continue }
      $sat = ($mx-$mn)/[double]$mx
      $best.Add([pscustomobject]@{ X=$x; Y=$y; R=$R; G=$G; B=$B; Sat=$sat })
    }
  }
  # top 8 by saturation
  $top = $best | Sort-Object -Property Sat -Descending | Select-Object -First 8
  '  most saturated pixels:'
  foreach ($t in $top) { '    ({0,3},{1,2}) rgb=({2,3},{3,3},{4,3}) sat={5:N2}' -f $t.X,$t.Y,$t.R,$t.G,$t.B,$t.Sat }
  # how many pixels are 'bluish' at a loose threshold
  $nb = 0; $ny = 0
  foreach ($t in $best) {
    if (($t.B - $t.R) -gt 18 -and ($t.B - $t.G) -gt 8 -and $t.Sat -gt 0.30) { $nb++ }
    if (($t.R - $t.B) -gt 45 -and ($t.G - $t.B) -gt 32 -and $t.Sat -gt 0.40) { $ny++ }
  }
  "  loose blue px=$nb  loose yellow px=$ny  (of $($best.Count) lit px)"
  $bmp.Dispose(); ''
}
