# AD-BandCrop.ps1 - detect and remove the generator's frame/pillar artifact.
#
# MEASURED CAUSE (not a guess): the image model returns a 1280x720 canvas whose OUTER columns sit at
# a flat lum ~14.3 while the interior sits at ~7-14, with a sharp step at a specific column. Example
# UkrSUSaboteur.jpg: flat 14.2-14.7 for x 0..290, step of 9.29 lum at x=291, interior 6.9-14.5, then
# back to 14.3 at x>=1024. That frame survives a centre cover-crop and reads as a seam at the cell edge.
#
# RULE: step > 3.0 lum in the column profile of the TOP 15% of rows (pure background for these
# compositions). Crop to the interior side of the first such step from the left and the last from the
# right. Refuse if the result would keep less than 45% or more than 99% of the width - that either
# means no band (fine, keep everything) or that the rule misfired (loud, not silent).
param(
  [string]$MapFile = '',   # lines: <name>|<srcPath>  -> writes <name>.crop.png into -OutDir
  [string]$OutDir = 'mod\work\round7\cropped',
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot -Parent

function Get-Lum($c) { return 0.2126 * $c.R + 0.7152 * $c.G + 0.0722 * $c.B }

function Find-Interior($bmp, [double]$StepThresh = 3.0, [double]$TopFrac = 0.15) {
  $w = $bmp.Width; $h = $bmp.Height
  $y1 = [int]($h * $TopFrac)
  if ($y1 -lt 4) { $y1 = 4 }
  $col = [double[]]::new($w)
  for ($x = 0; $x -lt $w; $x++) {
    $s = 0.0; $n = 0
    for ($y = 0; $y -lt $y1; $y++) { $s += (Get-Lum $bmp.GetPixel($x, $y)); $n++ }
    $col[$x] = $s / $n
  }
  $left = 0; $right = $w - 1
  # first significant step in the left third
  for ($x = 1; $x -lt [int]($w * 0.40); $x++) {
    if ([Math]::Abs($col[$x] - $col[$x - 1]) -gt $StepThresh) { $left = $x; break }
  }
  # last significant step in the right third
  for ($x = $w - 1; $x -ge [int]($w * 0.60); $x--) {
    if ([Math]::Abs($col[$x] - $col[$x - 1]) -gt $StepThresh) { $right = $x - 1; break }
  }
  return @{ Left = $left; Right = $right; Width = ($right - $left + 1); Col = $col }
}

function New-InteriorCrop($bmp, $interior) {
  $w = $interior.Width
  $h = $bmp.Height
  $out = New-Object System.Drawing.Bitmap($w, $h)
  $g = [System.Drawing.Graphics]::FromImage($out)
  $g.DrawImage($bmp, (New-Object System.Drawing.Rectangle(0, 0, $w, $h)), (New-Object System.Drawing.Rectangle($interior.Left, 0, $w, $h)), [System.Drawing.GraphicsUnit]::Pixel)
  $g.Dispose()
  return $out
}

if ($SelfTest) {
  '=== SELF-TEST ==='
  # synthetic: flat-bright pillars, dark interior with a soft gradient
  $b = New-Object System.Drawing.Bitmap(400, 100)
  for ($y = 0; $y -lt 100; $y++) { for ($x = 0; $x -lt 400; $x++) {
      if ($x -lt 60 -or $x -ge 340) { $v = 60 } else { $v = 20 + [int]($x / 20) }
      $b.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $v, $v, $v)) } }
  $inr = Find-Interior $b
  '  synthetic : left={0} right={1} width={2} (expect 60..339, 280)' -f $inr.Left, $inr.Right, $inr.Width
  $okA = ($inr.Left -eq 60 -and $inr.Right -eq 339)
  # clean plate: no steps -> keep everything
  $c = New-Object System.Drawing.Bitmap(400, 100)
  for ($y = 0; $y -lt 100; $y++) { for ($x = 0; $x -lt 400; $x++) { $b2 = 10 + [int]($x / 40); $c.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $b2, $b2, $b2)) } }
  $inc = Find-Interior $c
  '  clean     : left={0} right={1} width={2} (expect 0..399, 400)' -f $inc.Left, $inc.Right, $inc.Width
  $okB = ($inc.Left -eq 0 -and $inc.Right -eq 399)
  # the crop must actually drop the pillar columns
  $crop = New-InteriorCrop $b $inr
  '  crop      : {0}x{1} (expect 280x100)' -f $crop.Width, $crop.Height
  $edgeL = Get-Lum $crop.GetPixel(0, 0)
  '  first column lum after crop = {0:N1} (expect ~20, not 60)' -f $edgeL
  $okC = ($crop.Width -eq 280 -and $edgeL -lt 30)
  $b.Dispose(); $c.Dispose(); $crop.Dispose()
  $ok = $okA -and $okB -and $okC
  'RESULT: ' + $(if ($ok) { 'PASS' } else { 'FAIL' })
  exit $(if ($ok) { 0 } else { 1 })
}

'=== AD-BandCrop ==='
if (-not $MapFile -or -not (Test-Path $MapFile)) { 'ABORT: -MapFile required'; exit 1 }
New-Item -ItemType Directory -Force (Join-Path $root $OutDir) | Out-Null
'{0,-22} {1,6} {2,6} {3,6} {4,8} {5}' -f 'name', 'width', 'left', 'right', 'kept%', 'verdict'
$fail = 0
foreach ($ln in [System.IO.File]::ReadAllLines($MapFile)) {
  if ($ln -match '^\s*$') { continue }
  $parts = $ln -split '\|'
  $name = $parts[0].Trim(); $src = $parts[1].Trim()
  $srcFull = if ([System.IO.Path]::IsPathRooted($src)) { $src } else { Join-Path $root $src }
  if (-not (Test-Path $srcFull)) { "ABORT: missing $srcFull"; exit 1 }
  $bmp = New-Object System.Drawing.Bitmap($srcFull)
  $inr = Find-Interior $bmp
  $kept = 100.0 * $inr.Width / $bmp.Width
  $v = 'keep'
  if ($kept -lt 45.0) { $v = 'REFUSED (kept <45% - rule misfired)'; $fail++ }
  elseif ($kept -lt 99.0) { $v = ('cropped ' + $inr.Left + '..' + $inr.Right) }
  '{0,-22} {1,6} {2,6} {3,6} {4,7:N1}%  {5}' -f $name, $bmp.Width, $inr.Left, $inr.Right, $kept, $v
  if ($kept -lt 45.0) { $bmp.Dispose(); continue }
  $crop = New-InteriorCrop $bmp $inr
  $outP = Join-Path (Join-Path $root $OutDir) ($name + '.crop.png')
  $crop.Save($outP, [System.Drawing.Imaging.ImageFormat]::Png)
  $crop.Dispose(); $bmp.Dispose()
}
''
if ($fail -gt 0) { "RESULT: FAIL ($fail refused)"; exit 1 }
'RESULT: OK'
