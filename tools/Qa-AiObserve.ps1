# Qa-AiObserve.ps1 - does the AI build, leave its base, and attack? Numeric only.
#
# WHY THIS EXISTS
#   Every prior attempt to answer "does the Ukraine AI do anything" used a guessed
#   minimap rectangle. QA-VERDICT-AI-LIVE.md section 4 records that A19-Drive mmfind
#   assumed x 0.5-12.5%, y 79.5-95.5% and reported "no cluster" even at a timestamp
#   where the human's own Command Center had to be inside it. A detector that cannot
#   find a subject you know is present is not a detector.
#
#   This tool uses the rectangle MEASURED from the shipped layout, not a guess:
#     mod\work\wndzh\Window\ControlBar.wnd  ->  NAME = "ControlBar.wnd:LeftHUD"
#     SCREENRECT = UPPERLEFT: 7 443, BOTTOMRIGHT: 174 595, CREATIONRESOLUTION 800 600
#   and the engine binds the radar to that window:
#     Generals.exe contains "RadarObject.ControlBar.wnd:LeftHUD"
#
# WHAT IT MEASURES (all numbers, no image ever read into a model context)
#   Per sample, inside the LeftHUD rect only:
#     * hardCyanPct  - the "no radar / outer shroud" colour. High => radar not up yet.
#     * bluePct      - Ukraine player-colour pixels (minimap object pixels).
#     * ukr / nonUkr - blue vs everything-not-cyan. These are PROXIES for "our stuff"
#                      vs "their stuff" on the radar, NOT object counts. A minimap
#                      cannot count units; it can only show that coloured pixels exist,
#                      grow, and move.
#     * centroid     - where the non-cyan mass sits, normalised 0..1 across the radar.
#                      A centroid that MOVES between samples is motion, which a static
#                      frame cannot fake.
#
# WHAT IT EXPLICITLY CANNOT DO (stated so nobody overreads it)
#   * It cannot name an object, so it cannot say "the AI built a Barracks".
#     Only the end-of-match score screen reports exact per-player Buildings/Units built.
#   * On a fogged map the radar shows only what either player can see, so an AI base
#     outside our vision may not appear at all. That is why the SOLD-BASE score-screen
#     pass is the load-bearing evidence and this is corroboration.
#
# Self-test (a check that has never failed is not a check):
#   -SelfTest injects a synthetic radar with a known blob and proves the centroid moves
#   when the blob moves, and that a hard-cyan-only rect scores zero.
param(
  [string]$Path,
  [string]$Tag = '',
  [string]$Rect = '7,443,174,595',
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

function Measure-Radar([System.Drawing.Bitmap]$b, [string]$rectSpec) {
  $v = @($rectSpec -split ',' | ForEach-Object { [double]$_ })
  $x0 = [int]$v[0]; $y0 = [int]$v[1]; $x1 = [int]$v[2]; $y1 = [int]$v[3]
  # The rect is authored in the 800x600 design space; scale to the live client.
  $sx = $b.Width / 800.0
  $sy = $b.Height / 600.0
  $x0 = [int]($x0 * $sx); $x1 = [int]($x1 * $sx)
  $y0 = [int]($y0 * $sy); $y1 = [int]($y1 * $sy)
  if ($x1 -le $x0 -or $y1 -le $y0) { throw "degenerate rect $rectSpec" }

  $nCyan = 0; $nBlue = 0; $nOther = 0; $n = 0
  $sumX = 0.0; $sumY = 0.0
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  for ($y = $y0; $y -lt $y1; $y += 1) {
    for ($x = $x0; $x -lt $x1; $x += 1) {
      if ($x -lt 0 -or $y -lt 0 -or $x -ge $b.Width -or $y -ge $b.Height) { continue }
      $p = $b.GetPixel($x, $y); $n++
      [void]$set.Add($p.ToArgb())
      # hard cyan: the radar's un-explored / offline fill. B and G high, R low.
      if ($p.B -gt 110 -and $p.G -gt 110 -and $p.R -lt 80 -and ([Math]::Abs($p.B - $p.G) -lt 70)) { $nCyan++; continue }
      if ($p.B -gt 80 -and $p.B -gt ($p.R + 30) -and $p.B -gt ($p.G + 10)) { $nBlue++; $sumX += $x; $sumY += $y; continue }
      $nOther++; $sumX += $x; $sumY += $y
    }
  }
  $mass = $nBlue + $nOther
  $cx = if ($mass) { ($sumX / $mass - $x0) / [double]($x1 - $x0) } else { -1 }
  $cy = if ($mass) { ($sumY / $mass - $y0) / [double]($y1 - $y0) } else { -1 }
  return [pscustomobject]@{
    N = $n
    CyanPct  = if ($n) { [Math]::Round(100.0 * $nCyan / $n, 2) } else { 0 }
    BluePct  = if ($n) { [Math]::Round(100.0 * $nBlue / $n, 2) } else { 0 }
    OtherPct = if ($n) { [Math]::Round(100.0 * $nOther / $n, 2) } else { 0 }
    Mass     = $mass
    Cx       = [Math]::Round($cx, 3)
    Cy       = [Math]::Round($cy, 3)
    Colours  = $set.Count
  }
}

if ($SelfTest) {
  $bad = 0
  # Case 1: radar full of hard cyan and nothing else -> Mass 0, centroid -1.
  $bit = New-Object System.Drawing.Bitmap(800, 600)
  $g = [System.Drawing.Graphics]::FromImage($bit)
  $g.Clear([System.Drawing.Color]::FromArgb(0, 160, 170))
  $g.Dispose()
  $r1 = Measure-Radar $bit '7,443,174,595'
  $ok1 = ($r1.Mass -eq 0 -and $r1.CyanPct -gt 95)
  if (-not $ok1) { $bad++ }
  Write-Host ("SELFTEST {0} cyan-only radar  mass={1} cyan={2}% (expect mass 0, cyan>95)" -f $(if($ok1){'OK  '}else{'FAIL'}), $r1.Mass, $r1.CyanPct)

  # Case 2: one blob in the LEFT half, then the SAME blob in the RIGHT half.
  # The centroid must move right. If it does not, the metric is blind.
  $g = [System.Drawing.Graphics]::FromImage($bit)
  $g.Clear([System.Drawing.Color]::FromArgb(0, 160, 170))
  $g.FillRectangle([System.Drawing.Brushes]::DarkBlue, 20, 470, 20, 20)
  $g.Dispose()
  $rL = Measure-Radar $bit '7,443,174,595'

  $bit2 = New-Object System.Drawing.Bitmap(800, 600)
  $g = [System.Drawing.Graphics]::FromImage($bit2)
  $g.Clear([System.Drawing.Color]::FromArgb(0, 160, 170))
  $g.FillRectangle([System.Drawing.Brushes]::DarkBlue, 140, 470, 20, 20)
  $g.Dispose()
  $rR = Measure-Radar $bit2 '7,443,174,595'
  $ok2 = ($rL.Cx -ge 0 -and $rR.Cx -ge 0 -and ($rR.Cx - $rL.Cx) -gt 0.3)
  if (-not $ok2) { $bad++ }
  Write-Host ("SELFTEST {0} blob moved L->R   cx {1} -> {2} (expect rise > 0.30)" -f $(if($ok2){'OK  '}else{'FAIL'}), $rL.Cx, $rR.Cx)

  $bit.Dispose(); $bit2.Dispose()
  if ($bad -eq 0) { Write-Host 'RESULT: SELFTEST PASS - the radar detector sees mass and sees motion'; exit 0 }
  Write-Host ("RESULT: SELFTEST FAIL - {0} injected case(s) not caught" -f $bad); exit 1
}

if (-not $Path) { Write-Host 'usage: Qa-AiObserve.ps1 -Path <png> [-Tag t] [-Rect x0,y0,x1,y1]'; exit 2 }
if (-not (Test-Path $Path)) { Write-Host "no such file: $Path"; exit 2 }

$img = [System.Drawing.Image]::FromFile((Resolve-Path $Path).Path)
$b = New-Object System.Drawing.Bitmap($img); $img.Dispose()
$r = Measure-Radar $b $Rect
$b.Dispose()
Write-Host ("{0,-38} {1,-18} radar: cyan={2,6}% blue={3,5}% other={4,5}% mass={5,6} centroid=({6},{7}) colours={8}" -f `
  (Split-Path $Path -Leaf), $Tag, $r.CyanPct, $r.BluePct, $r.OtherPct, $r.Mass, $r.Cx, $r.Cy, $r.Colours)
