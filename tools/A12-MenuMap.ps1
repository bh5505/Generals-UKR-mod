# A12-MenuMap.ps1 - snapshot each main-menu state and report a cheap fingerprint, so I can see
# which screen I am on WITHOUT reading an image. Prints mean RGB of the top-left title region and
# of the right-hand button column, plus distinct-colour count. Credits has a bright photo
# background; the shell menu is dark; the lobby is a dark panel.
param(
  [Parameter(Mandatory=$true)][string]$Path
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$img = [System.Drawing.Bitmap]::FromFile($Path)
function Mean([int]$x0, [int]$y0, [int]$x1, [int]$y1) {
  $r = 0; $g = 0; $b = 0; $n = 0
  for ($y = $y0; $y -lt $y1; $y += 3) {
    for ($x = $x0; $x -lt $x1; $x += 3) {
      $c = $img.GetPixel($x, $y); $r += $c.R; $g += $c.G; $b += $c.B; $n++
    }
  }
  if ($n -eq 0) { return '0,0,0' }
  return ('{0},{1},{2}' -f [int]($r / $n), [int]($g / $n), [int]($b / $n))
}
$W = $img.Width; $H = $img.Height
$set = New-Object 'System.Collections.Generic.HashSet[int]'
for ($y = 0; $y -lt $H; $y += 7) { for ($x = 0; $x -lt $W; $x += 7) { [void]$set.Add($img.GetPixel($x, $y).ToArgb()) } }
"file     : $(Split-Path $Path -Leaf)  ${W}x${H}"
"colours  : $($set.Count)"
"topleft  : $(Mean 0 0 ([int]($W*0.35)) ([int]($H*0.15)))"
"midleft  : $(Mean 0 ([int]($H*0.35)) ([int]($W*0.30)) ([int]($H*0.65)))"
"rightcol : $(Mean ([int]($W*0.72)) ([int]($H*0.10)) ([int]($W*0.99)) ([int]($H*0.60)))"
"ctlbar   : $(Mean 0 ([int]($H*0.82)) $W $H)"
$img.Dispose()
