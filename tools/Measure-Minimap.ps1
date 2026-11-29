# Measure-Minimap.ps1 - a numeric oracle for "does the AI own or move anything?"
#
# WHY THIS EXISTS
#   Eight test arms tonight varied the SkirmishScripts.scb (ours / retail / a 512-byte truncation) and none of
#   them could be told apart, because there was no way to answer "is the AI doing anything?" from a screenshot.
#   Frames showed the human's own base; fog of war hides the opponent; and "the match survived N seconds" does
#   not discriminate (one arm died at 7.1s and an identical arm survived 91s).
#
#   The minimap in the bottom-left ALREADY renders every player's blips in their player colour, through fog.
#   Counting coloured pixels in that box answers, numerically and without reading an image into a model:
#       - how many distinct player colours are present  (is another player even alive?)
#       - how many pixels each colour occupies          (how much does each own?)
#       - whether that changes between two captures     (is anything moving?)
#
# HOW TO USE
#   Take two captures a few seconds apart, then:
#     powershell -File tools\Measure-Minimap.ps1 -ShotA a.png -ShotB b.png
#   Output is a table of colour -> pixel count per shot, plus a verdict.
#
#   -Box lets you override the minimap rectangle as "x,y,w,h" if the UI scale changes.
#
# WHAT IT DOES NOT DO
#   It does not prove the AI will attack. It proves whether the AI *owns* something and whether that something
#   is *growing or moving*. That is the gap that made tonight unmeasurable, and it is worth closing first.
param(
  [Parameter(Mandatory=$true)][string]$ShotA,
  [string]$ShotB = '',
  [string]$Box = '',
  [int]$TopColours = 8,
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

# Default minimap rectangle at the 800x600 client this project pins with -xres/-yres.
# Measured from the stock control bar: the minimap sits inset at the bottom-left.
function Get-DefaultBox([int]$w, [int]$h) {
  # The zoomed tactical map is square. At 800x600 it occupies roughly the bottom-left 150x150 block,
  # inset a few pixels from the frame. Scaled proportionally if the client differs.
  $side = [int]([Math]::Min($w, $h) * 0.235)
  $x = [int]($w * 0.017)
  $y = $h - $side - [int]($h * 0.036)
  return [pscustomobject]@{ X = $x; Y = $y; W = $side; H = $side }
}

function Get-ColourCensus {
  param([string]$Path, [object]$Rect)
  if (-not (Test-Path $Path)) { throw "no such file: $Path" }
  $src = [System.Drawing.Bitmap]::FromFile((Resolve-Path $Path).Path)
  try {
    $x0 = [Math]::Max(0, $Rect.X); $y0 = [Math]::Max(0, $Rect.Y)
    $x1 = [Math]::Min($src.Width,  $Rect.X + $Rect.W)
    $y1 = [Math]::Min($src.Height, $Rect.Y + $Rect.H)
    $counts = @{}
    $total = 0
    for ($y = $y0; $y -lt $y1; $y++) {
      for ($x = $x0; $x -lt $x1; $x++) {
        $c = $src.GetPixel($x, $y)
        # quantise to 5 bits per channel: player colours survive, terrain noise collapses
        $key = '{0:X2}{1:X2}{2:X2}' -f ([int]($c.R -band 0xF8)), ([int]($c.G -band 0xF8)), ([int]($c.B -band 0xF8))
        if ($counts.ContainsKey($key)) { $counts[$key]++ } else { $counts[$key] = 1 }
        $total++
      }
    }
    return [pscustomobject]@{ Path = $Path; Total = $total; Counts = $counts; W = $src.Width; H = $src.Height }
  }
  finally { $src.Dispose() }
}

function Show-Census {
  param([object]$Census, [int]$Top)
  ''
  ('  {0}  ({1}x{2}, {3:N0} px in box)' -f (Split-Path $Census.Path -Leaf), $Census.W, $Census.H, $Census.Total)
  $ordered = $Census.Counts.GetEnumerator() | Sort-Object Value -Descending
  $shown = 0
  foreach ($e in $ordered) {
    if ($shown -ge $Top) { break }
    $pct = 100.0 * $e.Value / $Census.Total
    '     #{0}  {1,7:N0} px  {2,5:N1}%' -f $e.Key, $e.Value, $pct
    $shown++
  }
  $distinct = ($Census.Counts.Keys | Measure-Object).Count
  '     distinct quantised colours: {0}' -f $distinct
}

# ------------------------------------------------------------------------------------------------
if ($SelfTest) {
  # Build two synthetic images with a known coloured block, and prove the census finds it and that
  # a second image with MORE of that colour reports a larger count.
  $tmp = Join-Path $env:TEMP ('mm-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $tmp -Force | Out-Null
  $cases = 0
  $fail = New-Object System.Collections.Generic.List[string]
  try {
    $a = Join-Path $tmp 'a.png'; $b = Join-Path $tmp 'b.png'
    foreach ($pair in @(@($a, 20), @($b, 60))) {
      $bmp = New-Object System.Drawing.Bitmap(800, 600)
      $gr = [System.Drawing.Graphics]::FromImage($bmp)
      $gr.Clear([System.Drawing.Color]::FromArgb(20, 20, 20))
      $br = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(0, 220, 90))
      $gr.FillRectangle($br, 20, 450, $pair[1], $pair[1])
      $br.Dispose(); $gr.Dispose()
      $bmp.Save($pair[0], [System.Drawing.Imaging.ImageFormat]::Png)
      $bmp.Dispose()
    }
    $rect = [pscustomobject]@{ X = 10; Y = 440; W = 150; H = 150 }
    $ca = Get-ColourCensus -Path $a -Rect $rect
    $cb = Get-ColourCensus -Path $b -Rect $rect

    # The census quantises to 5 bits per channel, so DERIVE the expected key rather than hardcoding it.
    # (220 -> 216 = 0xD8, 90 -> 88 = 0x58, so the key is 00D858, not the 00DC58 I first guessed.)
    $wantKey = '{0:X2}{1:X2}{2:X2}' -f (0 -band 0xF8), (220 -band 0xF8), (90 -band 0xF8)

    # CASE 1: the planted block must be PRESENT and must be the largest non-background entry.
    # (It cannot be the single dominant colour: a 20x20 square inside a 150x150 box is 1.8% of the
    # area, so the background legitimately wins. My first version asserted the wrong thing and the
    # self-test caught it - which is what a self-test is for.)
    $topA = ($ca.Counts.GetEnumerator() | Where-Object { $_.Key -ne '101010' } |
             Sort-Object Value -Descending | Select-Object -First 1).Key
    if ($topA -eq $wantKey) { $cases++ } else { $fail.Add("CASE 1 largest non-background colour was $topA, expected $wantKey") }

    # CASE 2: the larger block must report MORE pixels of that colour
    if ($cb.Counts[$wantKey] -gt $ca.Counts[$wantKey]) { $cases++ }
    else { $fail.Add("CASE 2 larger block did not count more (a=$($ca.Counts[$wantKey]) b=$($cb.Counts[$wantKey]))") }

    # CASE 3: a blank region must report near-zero of that colour -> guards against a broken box
    $blank = [pscustomobject]@{ X = 400; Y = 100; W = 60; H = 60 }
    $cz = Get-ColourCensus -Path $a -Rect $blank
    if (-not $cz.Counts.ContainsKey($wantKey)) { $cases++ }
    else { $fail.Add("CASE 3 blank region wrongly reported the block colour") }
  }
  finally { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }

  '  self-test cases passed: ' + $cases + ' / 3'
  foreach ($f in $fail) { '  SELFTEST FAIL: ' + $f }
  if ($fail.Count -gt 0) { 'RESULT: FAIL - self-test did not fire'; exit 1 }
  'RESULT: PASS - self-test: census finds planted colour, scales with area, and ignores a blank region'
  exit 0
}

# ------------------------------------------------------------------------------------------------
$rectA = $null
$probe = [System.Drawing.Bitmap]::FromFile((Resolve-Path $ShotA).Path)
try { $rectA = Get-DefaultBox $probe.Width $probe.Height } finally { $probe.Dispose() }
if ($Box) {
  $p = $Box -split ','
  if ($p.Count -ne 4) { throw '-Box must be "x,y,w,h"' }
  $rectA = [pscustomobject]@{ X = [int]$p[0]; Y = [int]$p[1]; W = [int]$p[2]; H = [int]$p[3] }
}
'  minimap box: x={0} y={1} {2}x{3}' -f $rectA.X, $rectA.Y, $rectA.W, $rectA.H

$ca = Get-ColourCensus -Path $ShotA -Rect $rectA
Show-Census -Census $ca -Top $TopColours

if ($ShotB) {
  $cb = Get-ColourCensus -Path $ShotB -Rect $rectA
  Show-Census -Census $cb -Top $TopColours

  ''
  '  --- change between the two shots ---'
  $keys = New-Object 'System.Collections.Generic.HashSet[string]'
  foreach ($k in $ca.Counts.Keys) { [void]$keys.Add($k) }
  foreach ($k in $cb.Counts.Keys) { [void]$keys.Add($k) }
  $moved = 0
  foreach ($k in $keys) {
    $va = if ($ca.Counts.ContainsKey($k)) { $ca.Counts[$k] } else { 0 }
    $vb = if ($cb.Counts.ContainsKey($k)) { $cb.Counts[$k] } else { 0 }
    $d = $vb - $va
    if ([Math]::Abs($d) -ge 25) {
      '     #{0}  {1,7:N0} -> {2,7:N0}   ({3:+#,0;-#,0;0})' -f $k, $va, $vb, $d
      $moved++
    }
  }
  if ($moved -eq 0) { '     no colour changed by 25+ px: nothing visible moved in the minimap' }
  else { '     {0} colour(s) changed: something is moving or dying' -f $moved }
}

''
'RESULT: PASS - census complete'
