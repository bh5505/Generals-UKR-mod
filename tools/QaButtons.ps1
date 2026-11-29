# QaButtons.ps1 - find the blue-bordered UI buttons numerically and print their centres.
#
# WHY: this project has repeatedly lost hours to hard-coded menu coordinates that were true
# once (CAPTURE-PROTOCOL 3.3 gave y=633/119/... ; the measured rows were 134/174/213/254/294/334
# and y=294 is SKIRMISH on one pane and BACK on another). Guessing a y is the bug. So: measure
# the border rectangles from the pixels and print every candidate button centre.
#
# METHOD: the Generals UI draws each list button as a rounded rect with a bright blue border
# (measured ~ rgb(0,120,215)) over a near-black fill. We scan one vertical line through the
# middle of the button column and record rows where the pixel is "button border blue", then
# group consecutive rows into runs. A run of 2-6 px = the border of one button; the gap between
# runs is the button's interior. We report each button's top and bottom edge and its centre.
#
# -SelfTest injects a synthetic image with two known rectangles and asserts the detector
# reports exactly those two centres, so "the check fired" is provable, not assumed.
param(
  [string]$Path = '',
  [double]$X = 0.80,          # fraction of width for the scan column
  [int]$MinRun = 2,
  [int]$MaxRun = 14,
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

function Test-BorderBlue($c) {
  # bright UI border blue: strongly blue, moderate green, low red
  return ($c.B -gt 150 -and $c.G -gt 60 -and $c.G -lt 200 -and $c.R -lt 90)
}

function Find-Buttons([System.Drawing.Bitmap]$b, [double]$xf) {
  $x = [int]($b.Width * $xf)
  if ($x -lt 0 -or $x -ge $b.Width) { throw "scan column $x outside image" }
  $runs = New-Object System.Collections.ArrayList
  $in = $false; $start = 0
  for ($y = 0; $y -lt $b.Height; $y++) {
    $hit = Test-BorderBlue ($b.GetPixel($x, $y))
    if ($hit -and -not $in) { $in = $true; $start = $y }
    elseif (-not $hit -and $in) {
      $in = $false; [void]$runs.Add(@($start, ($y - 1)))
    }
  }
  if ($in) { [void]$runs.Add(@($start, ($b.Height - 1))) }
  $out = New-Object System.Collections.ArrayList
  for ($i = 0; $i -lt $runs.Count - 1; $i++) {
    # consecutive border runs bound one button: top border, then interior, then bottom border
    $top = $runs[$i]; $bot = $runs[$i + 1]
    $topH = $top[1] - $top[0] + 1
    $botH = $bot[1] - $bot[0] + 1
    $gap = $bot[0] - $top[1]
    if ($topH -ge $MinRun -and $topH -le $MaxRun -and $botH -ge $MinRun -and $botH -le $MaxRun -and $gap -ge 8) {
      [void]$out.Add([pscustomobject]@{
        Top = $top[0]; Bottom = $bot[1]; CentreY = [int](($top[0] + $bot[1]) / 2)
      })
      $i++
    }
  }
  return ,$out
}

if ($SelfTest) {
  # synthetic: near-black canvas with two border-blue rectangles at known y bands
  $b = New-Object System.Drawing.Bitmap(800, 600)
  $g = [System.Drawing.Graphics]::FromImage($b)
  $g.Clear([System.Drawing.Color]::FromArgb(0, 0, 0))
  $blue = [System.Drawing.Color]::FromArgb(10, 120, 215)
  $pen = New-Object System.Drawing.Pen($blue, 2)
  # expected centres 150 and 350
  $g.DrawRectangle($pen, 560, 138, 200, 24)
  $g.DrawRectangle($pen, 560, 338, 200, 24)
  $g.Dispose()
  $found = Find-Buttons $b 0.80
  $b.Dispose()
  $centres = @($found | ForEach-Object { $_.CentreY })
  "SELFTEST centres found: " + ($centres -join ',')
  $ok = ($centres.Count -eq 2 -and [Math]::Abs($centres[0] - 150) -le 3 -and [Math]::Abs($centres[1] - 350) -le 3)
  # inject a broken case: the same detection must NOT fire on a plain canvas
  $b2 = New-Object System.Drawing.Bitmap(800, 600)
  $g2 = [System.Drawing.Graphics]::FromImage($b2); $g2.Clear([System.Drawing.Color]::FromArgb(0, 0, 0)); $g2.Dispose()
  $none = Find-Buttons $b2 0.80
  $b2.Dispose()
  "SELFTEST plain-canvas buttons found: " + @($none).Count
  $negOk = (@($none).Count -eq 0)
  if ($ok -and $negOk) { "RESULT: PASS - detector finds exactly the injected centres and nothing on a blank frame"; exit 0 }
  "RESULT: FAIL - detector is wrong (positive=$ok negative=$negOk)"; exit 1
}

if (-not $Path) { throw '-Path required (or -SelfTest)' }
$img = [System.Drawing.Bitmap]::FromFile((Resolve-Path $Path).Path)
$found = Find-Buttons $img $X
$img.Dispose()
"scan x={0}% of {1}" -f ([int]($X * 100)), (Split-Path $Path -Leaf)
if ($found.Count -eq 0) { "no buttons detected"; exit 1 }
foreach ($f in $found) { "  button top={0,3} bottom={1,3} centreY={2,3}" -f $f.Top, $f.Bottom, $f.CentreY }
"count: $($found.Count)"
