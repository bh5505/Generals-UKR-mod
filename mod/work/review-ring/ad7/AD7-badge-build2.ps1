# AD7-badge-build2.ps1 -- rebuild the lobby faction badge, drawing in DEVICE pixels with integer rects.
#
# Two traps avoided here, both of which produced black/grey output on the first attempt:
#  1. PixelOffsetMode.HighQuality shifts a scaled fill by one WHOLE source pixel.
#  2. `$g.FillRectangle($brush,-0.5,14.5,25,($H-14.5+0.5))` did not paint at all -- PS 5.1 breaks
#     mixed int/float arithmetic inside an argument list (documented in ukr-imagery). Precompute.
# Drawing without ScaleTransform and in integers sidesteps both.
param(
    [string]$Root = 'C:\Users\libby\Default Project',
    [ValidateSet('A', 'B', 'C')][string]$Candidate = 'B',
    [string]$OutDir
)
$ErrorActionPreference = 'Stop'
. (Join-Path $Root 'tools\DdsOps.ps1')
Add-Type -AssemblyName System.Drawing

$W = 24; $H = 22; $SS = 8
$DW = $W * $SS      # 192
$DH = $H * $SS      # 176
$BLUE = [System.Drawing.Color]::FromArgb(255, 0, 87, 183)
$YELLOW = [System.Drawing.Color]::FromArgb(255, 255, 215, 0)
$WHITE = [System.Drawing.Color]::FromArgb(255, 255, 255, 255)

$bmp = New-Object System.Drawing.Bitmap -ArgumentList $DW, $DH
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::None
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality

$bB = New-Object System.Drawing.SolidBrush -ArgumentList $BLUE
$bY = New-Object System.Drawing.SolidBrush -ArgumentList $YELLOW

# tryzub in DEVICE coords. cx = horizontal centre, top = top of glyph, hh = glyph height.
function Draw-Trident($gfx, [double]$cx, [double]$top, [double]$hh, $brush) {
    $u = $hh / 16.0
    $thick = 2.6 * $u     # stroke weight: must survive a 24px downsample
    # central prong
    $gfx.FillRectangle($brush, [float]($cx - $thick / 2.0), [float]($top + 3.0 * $u), [float]$thick, [float](9.0 * $u))
    $mid = New-Object System.Drawing.Drawing2D.GraphicsPath
    $mid.AddPolygon(@(
        [System.Drawing.PointF]::new([float]($cx - 2.2 * $u), [float]($top + 4.2 * $u)),
        [System.Drawing.PointF]::new([float]$cx, [float]$top),
        [System.Drawing.PointF]::new([float]($cx + 2.2 * $u), [float]($top + 4.2 * $u))))
    $gfx.FillPath($brush, $mid)
    $mid.Dispose()
    # side prongs + their barbs
    foreach ($s in @(-1, 1)) {
        $p = New-Object System.Drawing.Drawing2D.GraphicsPath
        $xa = $cx + $s * ($thick / 2.0)
        $xb = $cx + $s * (6.0 * $u)
        $xc = $cx + $s * (3.6 * $u)
        $xd = $cx + $s * (2.4 * $u)
        $p.AddPolygon(@(
            [System.Drawing.PointF]::new([float]$xa, [float]($top + 2.6 * $u)),
            [System.Drawing.PointF]::new([float]$xb, [float]($top + 2.6 * $u)),
            [System.Drawing.PointF]::new([float]$xb, [float]($top + 4.6 * $u)),
            [System.Drawing.PointF]::new([float]$xc, [float]($top + 4.6 * $u)),
            [System.Drawing.PointF]::new([float]$xc, [float]($top + 6.4 * $u)),
            [System.Drawing.PointF]::new([float]$xd, [float]($top + 6.4 * $u)),
            [System.Drawing.PointF]::new([float]$xd, [float]($top + 9.0 * $u)),
            [System.Drawing.PointF]::new([float]$xa, [float]($top + 9.0 * $u))))
        $gfx.FillPath($brush, $p)
        $p.Dispose()
    }
    # crossbar
    $barW = 9.6 * $u
    $gfx.FillRectangle($brush, [float]($cx - $barW / 2.0), [float]($top + 9.0 * $u), [float]$barW, [float](2.0 * $u))
    # pointed tail
    $tail = New-Object System.Drawing.Drawing2D.GraphicsPath
    $tail.AddPolygon(@(
        [System.Drawing.PointF]::new([float]($cx - 2.0 * $u), [float]($top + 11.0 * $u)),
        [System.Drawing.PointF]::new([float]($cx + 2.0 * $u), [float]($top + 11.0 * $u)),
        [System.Drawing.PointF]::new([float]$cx, [float]($top + 15.4 * $u))))
    $gfx.FillPath($brush, $tail)
    $tail.Dispose()
}

$g.Clear($BLUE)
# 50/50 flag split. At 22px tall the boundary sits on row 11 (rows 0..10 blue, 11..21 yellow);
# a 15/22 split is not a Ukrainian flag proportion and reads as "blue plate with a yellow footer".
$splitY = 11 * $SS
$bandH = $DH - $splitY

if ($Candidate -eq 'A') {
    # clean 2-band flag -- the only statement that survives 24x22
    $g.FillRectangle($bY, 0, $splitY, $DW, $bandH)
} elseif ($Candidate -eq 'B') {
    # flag + yellow tryzub in the blue field (shown for comparison, see report §2)
    $g.FillRectangle($bY, 0, $splitY, $DW, $bandH)
    $glyphTop = 0.6 * $SS
    $glyphH = 10.2 * $SS
    Draw-Trident $g ($DW / 2.0) $glyphTop $glyphH $bY
} else {
    # trident only, full height, blue field
    $glyphTop = 2.4 * $SS
    $glyphH = 17.2 * $SS
    Draw-Trident $g ($DW / 2.0) $glyphTop $glyphH $bY
}
$g.Dispose()

# FLATTEN onto an opaque canvas. GDI+ 32bppArgb bitmaps are PREMULTIPLIED, so scaling a yellow
# fill down against an alpha-0 border premultiplies toward black -- that is how the first attempt
# turned the yellow band into (0,0,0). Draw onto a known-opaque surface before sampling.
$flat = New-Object System.Drawing.Bitmap -ArgumentList $DW, $DH, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$fg = [System.Drawing.Graphics]::FromImage($flat)
$fg.Clear($WHITE)
$fg.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
$fg.DrawImageUnscaled($bmp, 0, 0)
$fg.Dispose()

# downsample 8x -> native 24x22, supersampled
$small = New-Object System.Drawing.Bitmap -ArgumentList $W, $H
$sg = [System.Drawing.Graphics]::FromImage($small)
$sg.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$sg.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
$sg.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
$srcRect = New-Object System.Drawing.Rectangle -ArgumentList 0, 0, $DW, $DH
$dstRect = New-Object System.Drawing.Rectangle -ArgumentList 0, 0, $W, $H
$sg.DrawImage($flat, $dstRect, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)
$sg.Dispose()

$px = New-Object 'int[]' ($W * $H)
for ($y = 0; $y -lt $H; $y++) {
    for ($x = 0; $x -lt $W; $x++) {
        $c = $small.GetPixel($x, $y)
        # [int] cast is MANDATORY: $c.G is a [byte], and a [byte] -shl 8 truncates to 0
        # (documented ukr-imagery trap -- it turns every colour into R,B with G=0).
        $rr = [int]$c.R; $gg = [int]$c.G; $bb = [int]$c.B
        $px[$y * $W + $x] = (255 -shl 24) -bor ($rr -shl 16) -bor ($gg -shl 8) -bor $bb
    }
}
$small.Dispose()
$bmp.Dispose()

if (-not $OutDir) { $OutDir = Join-Path $Root 'mod\work\review-ring\ad7\out' }
if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory -Path $OutDir -Force | Out-Null }
$outPath = Join-Path $OutDir ("badge-" + $Candidate + ".tga")
[void](WriteTga32 $outPath $W $H $px)

# --- verify as the game will read it -------------------------------------------------
$back = ReadTga $outPath
$bts = [System.IO.File]::ReadAllBytes($outPath)
$vw = [int]$bts[12] + ([int]$bts[13] -shl 8)
$vh = [int]$bts[14] + ([int]$bts[15] -shl 8)
"wrote $outPath"
"header: ${vw}x${vh} bpp $($bts[16]) desc 0x$($bts[17].ToString('X2')) bytes $($bts.Length)"
$topB = 0; $botY = 0
for ($x = 0; $x -lt $W; $x++) {
    $v = $back.Px[1 * $W + $x]
    if (($v -band 0xFF) -gt (($v -shr 16) -band 0xFF)) { $topB++ }
    $v2 = $back.Px[($H - 2) * $W + $x]
    if ((($v2 -shr 16) -band 0xFF) -gt ($v2 -band 0xFF) + 30) { $botY++ }
}
"orientation: row1 blue = $topB/$W ; row$($H-2) yellow = $botY/$W"
$blueN = 0; $yelN = 0; $oliN = 0; $greyN = 0
$set = New-Object 'System.Collections.Generic.HashSet[int]'
foreach ($v in $back.Px) {
    $r = ($v -shr 16) -band 0xFF; $gg = ($v -shr 8) -band 0xFF; $bb = $v -band 0xFF
    [void]$set.Add((($r -shl 16) -bor ($gg -shl 8)) -bor $bb)
    $mx = [Math]::Max($r, [Math]::Max($gg, $bb)); $mn = [Math]::Min($r, [Math]::Min($gg, $bb))
    $sat = if ($mx -eq 0) { 0.0 } else { ($mx - $mn) / [double]$mx }
    if ($sat -lt 0.18) { $greyN++; continue }
    if ($bb -gt ($r + 12) -and $bb -gt ($gg + 8)) { $blueN++; continue }
    if ($r -gt ($bb + 40) -and $gg -gt ($bb + 25)) { $yelN++; continue }
    if ([Math]::Abs($r - $gg) -lt 26 -and $bb -lt ($gg - 14)) { $oliN++; continue }
    $greyN++
}
$n = $W * $H
"palette: blue {0:P1}  yellow {1:P1}  olive {2:P1}  grey/other {3:P1}   distinct colours {4}" -f ($blueN / [double]$n), ($yelN / [double]$n), ($oliN / [double]$n), ($greyN / [double]$n), $set.Count
''
'ASCII (1 char/px):  B=blue  Y=yellow  .=grey  ?=other'
for ($y = 0; $y -lt $H; $y++) {
    $line = ''
    for ($x = 0; $x -lt $W; $x++) {
        $v = $back.Px[$y * $W + $x]
        $r = ($v -shr 16) -band 0xFF; $gg = ($v -shr 8) -band 0xFF; $bb = $v -band 0xFF
        $mx = [Math]::Max($r, [Math]::Max($gg, $bb)); $mn = [Math]::Min($r, [Math]::Min($gg, $bb))
        $sat = if ($mx -eq 0) { 0.0 } else { ($mx - $mn) / [double]$mx }
        if ($sat -lt 0.18) { $line += '.'; continue }
        if ($bb -gt ($r + 12) -and $bb -gt ($gg + 8)) { $line += 'B'; continue }
        if ($r -gt ($bb + 40) -and $gg -gt ($bb + 25)) { $line += 'Y'; continue }
        $line += '?'
    }
    $line
}
