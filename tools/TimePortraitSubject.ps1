# TimePortraitSubject.ps1 - micro-benchmark: how long does ONE portrait take?
# Why: the first full build of BuildUkrPortraits.ps1 did not finish in 10 minutes. Before changing
# anything else, measure where the time actually goes, per stage, on one representative subject.
param(
  [string]$BaseDir = 'C:\Users\libby\Default Project\mod\work\ui\base'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'UiCameo.ps1')

$sw0 = [System.Diagnostics.Stopwatch]::StartNew()
$img = CLoadBase $BaseDir 'SUUserInterface512_003.tga' 245 197 365 293
$t1 = $sw0.ElapsedMilliseconds; "load      120x96 : $t1 ms"

$sw = [System.Diagnostics.Stopwatch]::StartNew(); $null = CGrade $img
"grade     (+busy)  : $($sw.ElapsedMilliseconds) ms"

$sw.Restart(); CVignette $img 0.16
"vignette          : $($sw.ElapsedMilliseconds) ms"

$sw.Restart()
$bm = CBusyMap $img
"CBusyMap full     : $($sw.ElapsedMilliseconds) ms"

$sw.Restart()
$gh = [Math]::Round(96 * 0.44)
$gw = [int][Math]::Round($gh * 0.61)
$spot = CFindSpot $img $bm ([int]$gw + 2) ([int]$gh + 2) 'hw' 'LL'
"CFindSpot full    : $($sw.ElapsedMilliseconds) ms  (glyph ${gw}x${gh})"

$sw.Restart(); UTridentAny $img ($spot.X + 20) ($spot.Y + 20) ([int]$gh) (UArgb 240 255 215 0)
"UTridentAny       : $($sw.ElapsedMilliseconds) ms"

$sw.Restart(); CGrain $img 2.0 17
"grain             : $($sw.ElapsedMilliseconds) ms"

# the half-res marking path
$sw.Restart()
$small = UImg 60 48 0
for ($y = 0; $y -lt 48; $y++) { for ($x = 0; $x -lt 60; $x++) { $small.Px[$y*60+$x] = $img.Px[($y*2)*120 + ($x*2)] } }
$bmS = CBusyMap $small
"halfres build+bm  : $($sw.ElapsedMilliseconds) ms"
$sw.Restart()
$cs = [Math]::Round(48 * 0.24)
$null = CFindSpot $small $bmS ([int]$cs + 2) ([int]$cs + 2) 'hw' 'UR'
"CFindSpot halfres : $($sw.ElapsedMilliseconds) ms"
''
"TOTAL measured    : $($sw0.ElapsedMilliseconds) ms"
