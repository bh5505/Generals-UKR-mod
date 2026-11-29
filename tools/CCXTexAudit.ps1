# CCXTexAudit.ps1 - batch audit of texture families: size, mean alpha, %flag-blue, %flag-yellow,
# %white-ish, %dark, and mean colour. Used to find what currently paints the CC and which slots are
# blank/flat (so a new motif actually reads instead of being buried under noise).
param(
  [Parameter(Mandatory=$true)][string]$Dir,
  [string]$Filter = 'ukr_*.tga'
)
$ErrorActionPreference = 'Stop'
. 'C:\Users\libby\Default Project\tools\DdsOps.ps1'
'{0,-30} {1,9} {2,6} {3,7} {4,7} {5,7} {6,7} {7,7}  {8}' -f 'texture', 'size', 'meanA', 'blue%', 'yell%', 'white%', 'dark%', 'mid%', 'meanRGB'
foreach ($f in (Get-ChildItem $Dir -Filter $Filter | Sort-Object Name)) {
  $r = ReadTga $f.FullName
  $w = $r.W; $h = $r.H; $px = $r.Px; $n = $px.Count
  $sa = 0; $sb = 0.0; $sy = 0.0; $sw = 0.0; $sd = 0.0; $sm = 0.0; $sr = 0.0; $sg = 0.0; $sbl = 0.0
  for ($i = 0; $i -lt $n; $i++) {
    $c = $px[$i]
    $a = ($c -shr 24) -band 0xFF
    $R = ($c -shr 16) -band 0xFF; $G = ($c -shr 8) -band 0xFF; $B = $c -band 0xFF
    $sa += $a; $sr += $R; $sg += $G; $sbl += $B
    $L = (0.299 * $R + 0.587 * $G + 0.114 * $B)
    if ($L -lt 60) { $sd++ } elseif ($L -gt 200) { $sw++ } else { $sm++ }
    # flag blue #0057B7 : hue dominance of blue over red, moderate luminance
    if ($B -gt ($R + 40) -and $B -gt 100 -and $G -lt 150) { $sb++ }
    # flag yellow #FFD700 : red+green high, blue low
    if ($R -gt 170 -and $G -gt 140 -and $B -lt 110) { $sy++ }
  }
  '{0,-30} {1,9} {2,6:N0} {3,7:N1} {4,7:N1} {5,7:N1} {6,7:N1} {7,7:N1}  ({8:N0},{9:N0},{10:N0})' -f `
    $f.Name, ('{0}x{1}' -f $w, $h), ($sa / $n), (100 * $sb / $n), (100 * $sy / $n), (100 * $sw / $n), (100 * $sd / $n), (100 * $sm / $n), ($sr / $n), ($sg / $n), ($sbl / $n)
}
