# AD7-badge-build.ps1 -- rebuild ukr_ui_gameinfo.tga (the lobby / tooltip / side-icon faction badge).
#
# WHY: shipped asset measured 71.97% olive, 6.06% blue, 13.83% yellow, mean RGB (62,60,39).
# That is the GLA/sand palette DESIGN-LAW L1 and L3 forbid, and it is the FIRST pixels of the
# faction a player's friend sees in the lobby (EnabledImage + SideIconImage on all 4 templates).
# Neutral control: retail GLA's own badge is 58.33% yellow / 0% blue on the same 24x22 rect,
# so the olive is ours, not the control-bar frame.
#
# Writes 24x22, 32bpp, descriptor 0x08 (project convention), alpha 255 everywhere.
# Authoring path is 8x supersample -> HighQualityBicubic downsample (that is the render, not a review upscale).
param(
    [string]$Root = 'C:\Users\libby\Default Project',
    [ValidateSet('A', 'B', 'C')][string]$Candidate = 'B',
    [string]$OutDir
)
$ErrorActionPreference = 'Stop'
. (Join-Path $Root 'tools\DdsOps.ps1')
Add-Type -AssemblyName System.Drawing

$W = 24; $H = 22; $SS = 8
$BLUE = [System.Drawing.Color]::FromArgb(255, 0, 87, 183)     # #0057B7 official
$YELLOW = [System.Drawing.Color]::FromArgb(255, 255, 215, 0)  # #FFD700 official

function New-Canvas() {
    $bmp = New-Object System.Drawing.Bitmap -ArgumentList ($W * $SS), ($H * $SS)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.ScaleTransform($SS, $SS)
    return @{ bmp = $bmp; g = $g }
}

# bold, low-resolution-safe tryzub: three prongs, a crossbar, a tail. Drawn in CELL coordinates.
function Draw-BoldTrident($g, [double]$cx, [double]$top, [double]$height, $brush) {
    $u = $height / 16.0
    # central prong: shaft + point
    $g.FillRectangle($brush, [float]($cx - 1.15 * $u), [float]($top + 3.5 * $u), [float](2.3 * $u), [float](9.0 * $u))
    $mid = New-Object System.Drawing.Drawing2D.GraphicsPath
    $mid.AddPolygon(@(
        [System.Drawing.PointF]::new([float]($cx - 2.0 * $u), [float]($top + 4.5 * $u)),
        [System.Drawing.PointF]::new([float]$cx, [float]$top),
        [System.Drawing.PointF]::new([float]($cx + 2.0 * $u), [float]($top + 4.5 * $u))))
    $g.FillPath($brush, $mid)
    # side prongs (mirror)
    foreach ($s in @(-1, 1)) {
        $p = New-Object System.Drawing.Drawing2D.GraphicsPath
        $x0 = $cx + $s * 1.15 * $u
        $p.AddPolygon(@(
            [System.Drawing.PointF]::new([float]$x0, [float]($top + 3.0 * $u)),
            [System.Drawing.PointF]::new([float]($cx + $s * 5.6 * $u), [float]($top + 3.0 * $u)),
            [System.Drawing.PointF]::new([float]($cx + $s * 5.6 * $u), [float]($top + 4.6 * $u)),
            [System.Drawing.PointF]::new([float]($cx + $s * 3.4 * $u), [float]($top + 4.6 * $u)),
            [System.Drawing.PointF]::new([float]($cx + $s * 3.4 * $u), [float]($top + 6.2 * $u)),
            [System.Drawing.PointF]::new([float]($cx + $s * 2.5 * $u), [float]($top + 6.2 * $u)),
            [System.Drawing.PointF]::new([float]($cx + $s * 2.5 * $u), [float]($top + 9.0 * $u)),
            [System.Drawing.PointF]::new([float]($cx + $s * 1.15 * $u), [float]($top + 9.0 * $u))))
        $g.FillPath($brush, $p)
        $p.Dispose()
    }
    # crossbar + pointed tail
    $g.FillRectangle($brush, [float]($cx - 4.6 * $u), [float]($top + 9.0 * $u), [float](9.2 * $u), [float](1.6 * $u))
    $tail = New-Object System.Drawing.Drawing2D.GraphicsPath
    $tail.AddPolygon(@(
        [System.Drawing.PointF]::new([float]($cx - 1.6 * $u), [float]($top + 10.6 * $u)),
        [System.Drawing.PointF]::new([float]($cx + 1.6 * $u), [float]($top + 10.6 * $u)),
        [System.Drawing.PointF]::new([float]$cx, [float]($top + 14.5 * $u))))
    $g.FillPath($brush, $tail)
    $tail.Dispose()
    $mid.Dispose()
}

$cv = New-Canvas
$g = $cv.g
$bBlue = New-Object System.Drawing.SolidBrush -ArgumentList $BLUE
$bYellow = New-Object System.Drawing.SolidBrush -ArgumentList $YELLOW

# NOTE: with PixelOffsetMode.HighQuality the fill edges land on half-pixel boundaries and the
# result is offset by one WHOLE source pixel (8 device px at SS=8). That is exactly the
# "flat-column frame artefact" the brief lists. Round the rects and fill one pixel past the
# boundary so the boundary itself is covered.
if ($Candidate -eq 'A') {
    # pure flag, 11/11 split
    $g.FillRectangle($bBlue, -0.5, -0.5, ($W + 1), 11.5)
    $g.FillRectangle($bYellow, -0.5, 10.5, ($W + 1), ($H - 10.5 + 0.5))
} elseif ($Candidate -eq 'B') {
    # flag with a bold yellow tryzub in the blue field; yellow band across the bottom
    $g.FillRectangle($bBlue, -0.5, -0.5, ($W + 1), 15.5)
    $g.FillRectangle($bYellow, -0.5, 14.5, ($W + 1), ($H - 14.5 + 0.5))
    Draw-BoldTrident $g 12.0 1.6 12.4 $bYellow
} else {
    # roundel: blue field, yellow trident (matches the shipped CC face decal)
    $g.Clear($BLUE)
    Draw-BoldTrident $g 12.0 3.0 15.0 $bYellow
}
$g.Dispose()

# downsample 8x -> native, exact 24x22
$small = New-Object System.Drawing.Bitmap -ArgumentList $W, $H
$sg = [System.Drawing.Graphics]::FromImage($small)
$sg.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$sg.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
$sg.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
$sg.DrawImage($cv.bmp, (New-Object System.Drawing.Rectangle(0, 0, $W, $H)), 0, 0, ($W * $SS), ($H * $SS), [System.Drawing.GraphicsUnit]::Pixel)
$sg.Dispose()

$px = New-Object 'int[]' ($W * $H)
for ($y = 0; $y -lt $H; $y++) {
    for ($x = 0; $x -lt $W; $x++) {
        $c = $small.GetPixel($x, $y)
        $px[$y * $W + $x] = (255 -shl 24) -bor ($c.R -shl 16) -bor ($c.G -shl 8) -bor $c.B
    }
}
$small.Dispose()
$cv.bmp.Dispose()

if (-not $OutDir) { $OutDir = Join-Path $Root 'mod\work\review-ring\ad7\out' }
if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory -Path $OutDir -Force | Out-Null }
$outPath = Join-Path $OutDir ("badge-" + $Candidate + ".tga")
[void](WriteTga32 $outPath $W $H $px)
"wrote $outPath"

# verify: re-read and prove orientation + palette
$back = ReadTga $outPath
$topBlue = 0; $botYellow = 0
for ($x = 0; $x -lt $W; $x++) {
    $v = $back.Px[2 * $W + $x]
    if (($v -band 0xFF) -gt (($v -shr 16) -band 0xFF)) { $topBlue++ }
    $v2 = $back.Px[($H - 3) * $W + $x]
    if ((($v2 -shr 16) -band 0xFF) -gt ($v2 -band 0xFF)) { $botYellow++ }
}
"verify: row2 blueish = $topBlue/$W   row($($H-3)) yellowish = $botYellow/$W"
''
'ASCII (native 1 char/px):'
$legend = @{ }
for ($y = 0; $y -lt $H; $y++) {
    $line = ''
    for ($x = 0; $x -lt $W; $x++) {
        $v = $back.Px[$y * $W + $x]
        $r = ($v -shr 16) -band 0xFF; $g2 = ($v -shr 8) -band 0xFF; $b = $v -band 0xFF
        $mx = [Math]::Max($r, [Math]::Max($g2, $b)); $mn = [Math]::Min($r, [Math]::Min($g2, $b))
        $sat = if ($mx -eq 0) { 0.0 } else { ($mx - $mn) / [double]$mx }
        if ($sat -lt 0.20) { $line += '.'; continue }
        if ($b -gt ($r + 12) -and $b -gt ($g2 + 8)) { $line += 'B'; continue }
        if ($r -gt ($b + 40) -and $g2 -gt ($b + 25)) { $line += 'Y'; continue }
        $line += '?'
    }
    $line
}
