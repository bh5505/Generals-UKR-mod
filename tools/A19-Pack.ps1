# A19-Pack.ps1 - A-19 packer. Takes a manifest of (name, class, capture, subject rect), crops the
# subject out of a game capture, resamples to the class size (60x48 cameo / 120x96 portrait),
# grades it to the retail UI targets, packs the cells into 512x512 TGA sheets and emits the
# MappedImage blocks + the old->new fragment lines.
#
# GRADING TARGETS (measured from the retail cameo set by B-02, tools\UiGradeMeasure.ps1):
#   cameo 60x48 : mean L 130.4, saturation 0.307, SD 64.1
# Our captures are in-game world pixels (meanLum ~58-64 full-frame), so a subject crop is usually
# DARKER than retail; the grader scales each cell's RGB by targetL/measuredL (clamped 0.8..2.5)
# and never touches hue.
#
# MANIFEST (TSV, one row per cell, # comments allowed):
#   name<TAB>class<TAB>capture.png<TAB>x,y,w,h
# where x,y,w,h is the subject rect IN THE CAPTURE (world view pixels).
#
# Output:
#   mod\uk\Art\Textures\ukr_shot_btn.tga      (cameo sheet, 8x8 grid of 60x48, 62px pitch)
#   mod\uk\Art\Textures\ukr_shot_port.tga     (portrait sheet, 4x5 grid of 120x96, 124/100 pitch)
#   mod\work\ui\A19-mappedimages.ini          (MappedImage blocks)
#   mod\work\ui\A19-fragment.txt              (old -> new replacement lines)
#   mod\work\ui\A19-grades.tsv                (per-cell grade report)
param(
  [string]$Manifest = 'mod\work\ui\A19-manifest.tsv',
  [string]$OutDir = 'mod\work\ui',
  [string]$TexDir = 'mod\uk\Art\Textures',
  [double]$TargetL = 130.4
)
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
Set-Location $w
Add-Type -AssemblyName System.Drawing

$rows = @()
foreach ($ln in (Get-Content $Manifest)) {
  if (-not $ln.Trim() -or $ln.Trim().StartsWith('#')) { continue }
  $f = $ln -split "`t"
  if ($f.Count -lt 4) { throw "bad manifest row: $ln" }
  $rect = $f[3] -split ','
  $rows += [pscustomobject]@{
    Name = $f[0]; Class = $f[1]; Capture = $f[2]
    X = [int]$rect[0]; Y = [int]$rect[1]; W = [int]$rect[2]; H = [int]$rect[3]
  }
}
if ($rows.Count -eq 0) { throw 'manifest empty' }
"manifest rows: $($rows.Count)"

$cw = 62; $ch = 50           # cameo pitch (60x48 + 2px gutter), origin (1,1)
$pw = 124; $ph = 100         # portrait pitch (120x96 + 4px gutter), origin (1,1)

$btn = New-Object System.Drawing.Bitmap(512, 512)
$por = New-Object System.Drawing.Bitmap(512, 512)
$btnIdx = 0; $porIdx = 0
$report = New-Object System.Collections.Generic.List[string]
$report.Add("name`tclass`tcell`tmeasuredL`tmeasuredS`tmeasuredSD`tscale`tfinalL`tfinalS`tfinalSD")

function Get-Grade([System.Drawing.Bitmap]$c) {
  $lum = 0.0; $sat = 0.0; $n = 0; $lum2 = 0.0
  for ($y = 0; $y -lt $c.Height; $y++) {
    for ($x = 0; $x -lt $c.Width; $x++) {
      $q = $c.GetPixel($x, $y)
      $l = 0.299*$q.R + 0.587*$q.G + 0.114*$q.B
      $mx = [Math]::Max($q.R, [Math]::Max($q.G, $q.B)); $mn = [Math]::Min($q.R, [Math]::Min($q.G, $q.B))
      $lum += $l; $lum2 += $l*$l; $sat += $(if ($mx) { ($mx-$mn)/$mx } else { 0 }); $n++
    }
  }
  $mean = $lum / $n
  return @{ L = $mean; S = $sat / $n; SD = [Math]::Sqrt([Math]::Max(0, $lum2/$n - $mean*$mean)) }
}

foreach ($r in $rows) {
  $src = [System.Drawing.Image]::FromFile((Join-Path $w $r.Capture))
  $crop = New-Object System.Drawing.Bitmap($r.W, $r.H)
  $g = [System.Drawing.Graphics]::FromImage($crop)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.DrawImage($src, (New-Object System.Drawing.Rectangle(0,0,$r.W,$r.H)), (New-Object System.Drawing.Rectangle($r.X,$r.Y,$r.W,$r.H)), [System.Drawing.GraphicsUnit]::Pixel)
  $g.Dispose()

  $isPort = ($r.Class -eq 'portrait')
  $tw = if ($isPort) { 120 } else { 60 }
  $th = if ($isPort) { 96 } else { 48 }
  $cell = New-Object System.Drawing.Bitmap($tw, $th)
  $g2 = [System.Drawing.Graphics]::FromImage($cell)
  $g2.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g2.DrawImage($crop, (New-Object System.Drawing.Rectangle(0,0,$tw,$th)), (New-Object System.Drawing.Rectangle(0,0,$r.W,$r.H)), [System.Drawing.GraphicsUnit]::Pixel)
  $g2.Dispose(); $crop.Dispose()

  $gr = Get-Grade $cell
  $scale = [Math]::Round([Math]::Min(2.5, [Math]::Max(0.8, $TargetL / [Math]::Max(8, $gr.L))), 3)
  # grade: scale RGB channels, keep hue
  for ($y = 0; $y -lt $th; $y++) {
    for ($x = 0; $x -lt $tw; $x++) {
      $q = $cell.GetPixel($x, $y)
      $nr = [Math]::Min(255, [int]($q.R * $scale))
      $ng = [Math]::Min(255, [int]($q.G * $scale))
      $nb = [Math]::Min(255, [int]($q.B * $scale))
      $cell.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $nr, $ng, $nb))
    }
  }
  $gr2 = Get-Grade $cell

  if ($isPort) {
    if ($porIdx -ge 20) { throw 'portrait sheet full (20 cells)' }
    $cx = 1 + ($porIdx % 4) * $pw; $cy = 1 + [int]($porIdx / 4) * $ph
    $g3 = [System.Drawing.Graphics]::FromImage($por)
    $g3.DrawImage($cell, $cx, $cy, $tw, $th); $g3.Dispose()
    $cellName = "ukr_shot_port.tga L:$cx T:$cy R:$($cx+$tw) B:$($cy+$th)"
    $porIdx++
  } else {
    if ($btnIdx -ge 64) { throw 'cameo sheet full (64 cells)' }
    $cx = 1 + ($btnIdx % 8) * $cw; $cy = 1 + [int]($btnIdx / 8) * $ch
    $g3 = [System.Drawing.Graphics]::FromImage($btn)
    $g3.DrawImage($cell, $cx, $cy, $tw, $th); $g3.Dispose()
    $cellName = "ukr_shot_btn.tga L:$cx T:$cy R:$($cx+$tw) B:$($cy+$th)"
    $btnIdx++
  }
  $report.Add("$($r.Name)`t$($r.Class)`t$cellName`t$([Math]::Round($gr.L,1))`t$([Math]::Round($gr.S,3))`t$([Math]::Round($gr.SD,1))`t$scale`t$([Math]::Round($gr2.L,1))`t$([Math]::Round($gr2.S,3))`t$([Math]::Round($gr2.SD,1))")
  $cell.Dispose()
  $src.Dispose()
}

New-Item -ItemType Directory -Force (Join-Path $w $OutDir) | Out-Null
New-Item -ItemType Directory -Force (Join-Path $w $TexDir) | Out-Null
$report | Set-Content -Path (Join-Path $w "$OutDir\A19-grades.tsv") -Encoding ASCII
"packed: $btnIdx cameos, $porIdx portraits"
# GDI+ has no TGA encoder - save PNG then convert with the project's PngToTga.
$btnPng = Join-Path $w "$OutDir\ukr_shot_btn.png"
$porPng = Join-Path $w "$OutDir\ukr_shot_port.png"
$btn.Save($btnPng, [System.Drawing.Imaging.ImageFormat]::Png)
$por.Save($porPng, [System.Drawing.Imaging.ImageFormat]::Png)
$btn.Dispose(); $por.Dispose()
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\PngToTga.ps1') -Png $btnPng -Tga (Join-Path $w "$TexDir\ukr_shot_btn.tga")
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\PngToTga.ps1') -Png $porPng -Tga (Join-Path $w "$TexDir\ukr_shot_port.tga")

# ---- emit MappedImage blocks + fragment (names derived from the manifest row order) ----
$ini = New-Object System.Collections.Generic.List[string]
$frag = New-Object System.Collections.Generic.List[string]
$btnIdx = 0; $porIdx = 0
foreach ($r in $rows) {
  $isPort = ($r.Class -eq 'portrait')
  if ($isPort) {
    $imgName = 'UkrShotP_' + $r.Name
    $cx = 1 + ($porIdx % 4) * $pw; $cy = 1 + [int]($porIdx / 4) * $ph
    $porIdx++
    $ini.Add("MappedImage $imgName"); $ini.Add('  Texture = ukr_shot_port.tga')
    $ini.Add('  TextureWidth = 512'); $ini.Add('  TextureHeight = 512')
    $ini.Add("  Coords = Left:$cx Top:$cy Right:$($cx+120) Bottom:$($cy+96)")
    $ini.Add('  Status = NONE'); $ini.Add('End'); $ini.Add('')
  } else {
    $imgName = 'UkrShotB_' + $r.Name
    $cx = 1 + ($btnIdx % 8) * $cw; $cy = 1 + [int]($btnIdx / 8) * $ch
    $btnIdx++
    $ini.Add("MappedImage $imgName"); $ini.Add('  Texture = ukr_shot_btn.tga')
    $ini.Add('  TextureWidth = 512'); $ini.Add('  TextureHeight = 512')
    $ini.Add("  Coords = Left:$cx Top:$cy Right:$($cx+60) Bottom:$($cy+48)")
    $ini.Add('  Status = NONE'); $ini.Add('End'); $ini.Add('')
  }
}
$ini | Set-Content -Path (Join-Path $w "$OutDir\A19-mappedimages.ini") -Encoding ASCII
"mappedimage blocks: $($ini.Count)"
