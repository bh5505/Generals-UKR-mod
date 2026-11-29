# R6-Compare.ps1 - rasterizer output vs generated output, measured at native size.
# Writes only into mod\work\renderer\.  Never reads a full-res texture into context.
param(
  [string]$OutDir = 'C:\Users\libby\Default Project\mod\work\renderer'
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $OutDir 'R6Images.cs'))) -ReferencedAssemblies @('System','System.Drawing','System.Core') -Language CSharp

$rasterDir = Join-Path $OutDir 'out'
$genDir    = Join-Path $OutDir 'gen'
$montDir   = Join-Path $OutDir 'montage'
New-Item -ItemType Directory -Force -Path $montDir | Out-Null

# subject -> generated file
$pairs = @(
  @{ name='T64';        gen='gen-T64.jpg';        what='T-64 MBT' }
  @{ name='T72';        gen='gen-T72.jpg';        what='T-72 + cope cage' }
  @{ name='CmdCenter';  gen='gen-CmdCenter.jpg';  what='Command Post' }
  @{ name='Rebel';      gen='gen-Rebel.jpg';      what='Rebel infantry' }
  @{ name='Pickup';     gen='gen-Pickup.jpg';     what='Technical pickup' }
)

$rows = @()
foreach ($p in $pairs) {
  $tga = Join-Path $rasterDir ($p.name + '_120.tga')
  if (-not (Test-Path $tga)) { Write-Host ('missing ' + $tga); continue }
  $genPath = Join-Path $genDir $p.gen
  if (-not (Test-Path $genPath)) { Write-Host ('missing ' + $genPath); continue }

  # --- raster, native sizes (already graded & delivered) ---
  $rw=0;$rh=0; $rpx120 = [R6Images]::ReadTgaTopDown($tga, [ref]$rw, [ref]$rh)
  $tga60 = Join-Path $rasterDir ($p.name + '_60.tga')
  $rw6=0;$rh6=0; $rpx60 = [R6Images]::ReadTgaTopDown($tga60, [ref]$rw6, [ref]$rh6)

  # --- generated, brought to the same two slots ---
  # Two routes, both measured, because the route IS the finding:
  #   squash = naive resize of the square 1024x1024 into 120x96 (distorts the subject)
  #   crop   = aspect-preserving centre crop to 1.25:1, then resize (what art direction would do)
  $gb = [R6Images]::LoadBitmap($genPath)
  $g120sq = [R6Images]::Resize($gb, 120, 96)
  $g60sq  = [R6Images]::Resize($gb, 60, 48)
  $crop = [R6Images]::CentreCrop($gb, 120.0 / 96.0)
  $g120 = [R6Images]::Resize($crop, 120, 96)
  $g60  = [R6Images]::Resize($crop, 60, 48)
  $gw=0;$gh=0; $gpx120 = [R6Images]::BitmapToRgba($g120, [ref]$gw, [ref]$gh)
  $gw6=0;$gh6=0; $gpx60 = [R6Images]::BitmapToRgba($g60, [ref]$gw6, [ref]$gh6)
  $gsw=0;$gsh=0; $gpx120sq = [R6Images]::BitmapToRgba($g120sq, [ref]$gsw, [ref]$gsh)

  $sr120 = [R6Images]::Measure($rpx120, 120, 96, 26)
  $sg120 = [R6Images]::Measure($gpx120, 120, 96, 26)
  $sg120sq = [R6Images]::Measure($gpx120sq, 120, 96, 26)
  $sr60  = [R6Images]::Measure($rpx60, 60, 48, 26)
  $sg60  = [R6Images]::Measure($gpx60, 60, 48, 26)

  $mr = [R6Images]::SubjectMask($rpx120, 120, 96, 26)
  $mg = [R6Images]::SubjectMask($gpx120, 120, 96, 26)
  $mgs = [R6Images]::SubjectMask($gpx120sq, 120, 96, 26)
  $iou  = [R6Images]::MaskIoU($mr, 120, 96, $mg,  120, 96, 96)
  $iouS = [R6Images]::MaskIoU($mr, 120, 96, $mgs, 120, 96, 96)

  $rows += [pscustomobject]@{
    subject = $p.name; what = $p.what
    raster_lum120 = [math]::Round($sr120.Lum,1); gen_lum120 = [math]::Round($sg120.Lum,1)
    raster_sat120 = [math]::Round($sr120.Sat,3); gen_sat120 = [math]::Round($sg120.Sat,3)
    raster_colours120 = $sr120.Colours; gen_colours120 = $sg120.Colours
    raster_edge120 = [math]::Round($sr120.EdgeWhole,1); gen_edge120 = [math]::Round($sg120.EdgeWhole,1)
    raster_silEdge120 = [math]::Round($sr120.EdgeSil,1); gen_silEdge120 = [math]::Round($sg120.EdgeSil,1)
    raster_cov = [math]::Round($sr120.SilCov,3); gen_cov = [math]::Round($sg120.SilCov,3)
    silhouetteIoU_crop = [math]::Round($iou,3)
    silhouetteIoU_squash = [math]::Round($iouS,3)
    raster_edge60 = [math]::Round($sr60.EdgeWhole,1); gen_edge60 = [math]::Round($sg60.EdgeWhole,1)
    raster_colours60 = $sr60.Colours; gen_colours60 = $sg60.Colours
  }
  Write-Host ('{0,-11} IoU crop={1,5:N3} squash={2,5:N3}  silEdge r={3,5:N1} g={4,5:N1}  cov r={5:N2} g={6:N2}  col60 r={7} g={8}' -f `
    $p.name, $iou, $iouS, $sr120.EdgeSil, $sg120.EdgeSil, $sr120.SilCov, $sg120.SilCov, $sr60.Colours, $sg60.Colours)
  $gb.Dispose(); $g120.Dispose(); $g60.Dispose(); $g120sq.Dispose(); $g60sq.Dispose(); $crop.Dispose()
}
$rows | Export-Csv -Path (Join-Path $OutDir 'compare.csv') -NoTypeInformation -Encoding ASCII

# ---- ONE montage, everything at native size (no upscaling anywhere) -------------------------
$pad = 10; $lblW = 96
$cw = 120; $ch = 96; $cw2 = 60; $ch2 = 48
$colGap = 14
$rowH = $ch + 26
$W = $lblW + $cw + $colGap + $cw + $colGap + $cw2 + $colGap + $cw2 + $pad
$H = 34 + $rows.Count * $rowH + $pad
$bmp = New-Object System.Drawing.Bitmap -ArgumentList $W, $H
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(28,30,26))
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit

[R6Images]::DrawLabel($g, 'NATIVE SIZE - NO UPSCALING   left pair = 120x96 (portrait)   right pair = 60x48 (button)', $pad, 8, 12, [System.Drawing.Color]::FromArgb(210,210,200))
$x0 = $lblW
$hy = 26
[R6Images]::DrawLabel($g, 'RASTER', $x0, $hy, 11, [System.Drawing.Color]::FromArgb(140,190,255))
[R6Images]::DrawLabel($g, 'GENERATED', $x0 + $cw + $colGap, $hy, 11, [System.Drawing.Color]::FromArgb(255,205,110))

$y = 44
foreach ($p in $pairs) {
  $tga = Join-Path $rasterDir ($p.name + '_120.tga'); if (-not (Test-Path $tga)) { continue }
  $genPath = Join-Path $genDir $p.gen; if (-not (Test-Path $genPath)) { continue }

  [R6Images]::DrawLabel($g, $p.name, $pad, $y + 34, 11, [System.Drawing.Color]::FromArgb(235,235,225))

  $rw=0;$rh=0; $rpx = [R6Images]::ReadTgaTopDown($tga, [ref]$rw, [ref]$rh)
  $bi = [R6Images]::RgbaToBitmap($rpx, 120, 96); $g.DrawImageUnscaled($bi, $x0, $y); $bi.Dispose()

  $gb2 = [R6Images]::LoadBitmap($genPath)
  $crop2 = [R6Images]::CentreCrop($gb2, 1.25)
  $g120d = [R6Images]::Resize($crop2, 120, 96); $g.DrawImageUnscaled($g120d, $x0 + $cw + $colGap, $y); $g120d.Dispose()

  $tga60 = Join-Path $rasterDir ($p.name + '_60.tga')
  $r6w=0;$r6h=0; $r6px = [R6Images]::ReadTgaTopDown($tga60, [ref]$r6w, [ref]$r6h)
  $b6 = [R6Images]::RgbaToBitmap($r6px, 60, 48); $g.DrawImageUnscaled($b6, $x0 + 2*$cw + 2*$colGap, $y + 24); $b6.Dispose()

  $g60d = [R6Images]::Resize($crop2, 60, 48); $g.DrawImageUnscaled($g60d, $x0 + 2*$cw + 2*$colGap + $cw2 + $colGap, $y + 24); $g60d.Dispose()
  $crop2.Dispose(); $gb2.Dispose()
  $y += $rowH
}
$g.Dispose()
$montPath = Join-Path $montDir 'R6-COMPARE-native.png'
$bmp.Save($montPath, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host ''
Write-Host ('montage -> ' + $montPath + '  (' + (Get-Item $montPath).Length + ' B)')
Write-Host ('compare -> ' + (Join-Path $OutDir 'compare.csv'))
