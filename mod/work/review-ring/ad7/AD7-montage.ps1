# AD7-montage.ps1 -- ONE contact sheet, every cell at NATIVE size, 1:1, no scaling anywhere.
# Cells are cut straight out of the shipped atlases using the MappedImage rects, so what is in
# this PNG is exactly the pixels the game samples. Nothing is enlarged.
param([string]$Root = 'C:\Users\libby\Default Project', [string]$Out)
$ErrorActionPreference = 'Stop'
. (Join-Path $Root 'tools\DdsOps.ps1')
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
$texDir = Join-Path $Root 'mod\uk\Art\Textures'

# ---- rects from the live INI (the authority), and the INI's own Texture= per cell ----
$ini = Join-Path $Root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$rects = @{}
$cur = $null
foreach ($ln in [System.IO.File]::ReadAllLines($ini)) {
    if ($ln -match '^\s*MappedImage\s+(\S+)') { $cur = $matches[1]; $rects[$cur] = @{ Tex = ''; L = 0; T = 0; R = 0; B = 0 }; continue }
    if ($cur) {
        if ($ln -match '^\s*Texture\s*=\s*(\S+)') { $rects[$cur].Tex = $matches[1] }
        if ($ln -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
            $rects[$cur].L = [int]$matches[1]; $rects[$cur].T = [int]$matches[2]
            $rects[$cur].R = [int]$matches[3]; $rects[$cur].B = [int]$matches[4]
        }
        if ($ln -match '^\s*End\s*$') { $cur = $null }
    }
}

$imgCache = @{}
function Get-Cell([string]$cell) {
    if (-not $rects.ContainsKey($cell)) { return $null }
    $rc = $rects[$cell]
    if ($imgCache.ContainsKey($rc.Tex)) { $im = $imgCache[$rc.Tex] }
    else {
        $p = Join-Path $texDir $rc.Tex
        if (-not (Test-Path $p)) { return $null }
        $bts = [System.IO.File]::ReadAllBytes($p)
        $im = @{ Px = (ReadTga $p).Px; W = [int]$bts[12] + ([int]$bts[13] -shl 8); H = [int]$bts[14] + ([int]$bts[15] -shl 8); Top = [bool]($bts[17] -band 0x20) }
        $imgCache[$rc.Tex] = $im
    }
    $x0 = $rc.L; $y0 = $rc.T; $x1 = $rc.R; $y1 = $rc.B
    if ($x1 -le 0 -and $y1 -le 0) { $x0 = 0; $y0 = 0; $x1 = $im.W; $y1 = $im.H }
    $cw = $x1 - $x0; $ch = $y1 - $y0
    $bmp = New-Object System.Drawing.Bitmap -ArgumentList $cw, $ch, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($yy = 0; $yy -lt $ch; $yy++) {
        $sy = if ($im.Top) { $y0 + $yy } else { $im.H - 1 - ($y0 + $yy) }
        for ($xx = 0; $xx -lt $cw; $xx++) {
            $v = $im.Px[$sy * $im.W + ($x0 + $xx)]
            $a = ($v -shr 24) -band 0xFF
            $r = ($v -shr 16) -band 0xFF; $g = ($v -shr 8) -band 0xFF; $b = $v -band 0xFF
            $bmp.SetPixel($xx, $yy, [System.Drawing.Color]::FromArgb($a, $r, $g, $b))
        }
    }
    return @{ bmp = $bmp; w = $cw; h = $ch }
}
function Get-TgaFile([string]$path) {
    $bts = [System.IO.File]::ReadAllBytes($path)
    $w = [int]$bts[12] + ([int]$bts[13] -shl 8); $h = [int]$bts[14] + ([int]$bts[15] -shl 8)
    $px = (ReadTga $path).Px
    $bmp = New-Object System.Drawing.Bitmap -ArgumentList $w, $h, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $h; $y++) {
        for ($x = 0; $x -lt $w; $x++) {
            $v = $px[$y * $w + $x]
            $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb((($v -shr 24) -band 0xFF), (($v -shr 16) -band 0xFF), (($v -shr 8) -band 0xFF), ($v -band 0xFF)))
        }
    }
    return @{ bmp = $bmp; w = $w; h = $h }
}

# ---- the rows, all native ---------------------------------------------------
$rows = @(
    @{ Title = 'A. LOBBY BADGE 24x22  GameinfoUkr  (EnabledImage + SideIconImage, all 4 templates)'; Items = @(
        @{ Label = 'BEFORE  olive 72% B6% Y14%'; Cell = 'GameinfoUkr'; Tga = (Join-Path $texDir 'ukr_ui_gameinfo.tga') },
        @{ Label = 'AFTER   blue 50% Yel 50%'; Cell = $null; Tga = (Join-Path $Root 'mod\work\review-ring\ad7\out\badge-A.tga') }
    ) }
    @{ Title = 'B. 120x96 PORTRAIT CELLS  (native)'; Items = @(
        @{ Label = 'Pidpillia  WORKER slot7'; Cell = 'UkrPortrait_Pidpillia'; Tga = $null },
        @{ Label = 'Sokol'; Cell = 'UkrPortrait_Sokol'; Tga = $null },
        @{ Label = 'Vesna'; Cell = 'UkrPortrait_Vesna'; Tga = $null },
        @{ Label = 'MiG'; Cell = 'UkrPortrait_MiG'; Tga = $null },
        @{ Label = 'Patriot'; Cell = 'UkrPortrait_Patriot'; Tga = $null },
        @{ Label = 'AidDepot  reference'; Cell = 'UkrPortrait_AidDepot'; Tga = $null }
    ) }
    @{ Title = 'C. 60x48 BUTTON CELLS - clipped / off-centre  (native)'; Items = @(
        @{ Label = 'SpySat'; Cell = 'UkrSSSpySat'; Tga = $null },
        @{ Label = 'GLAAmbush/DroneSwarm'; Cell = 'UkrSSGLAAmbush'; Tga = $null },
        @{ Label = 'JermanKell1 Sokol'; Cell = 'UkrSUJermanKell1'; Tga = $null },
        @{ Label = 'BLKLotus2'; Cell = 'UkrSNBLKLotus2'; Tga = $null },
        @{ Label = 'SSRepair'; Cell = 'UkrSSRepair'; Tga = $null },
        @{ Label = 'CompositeArmor'; Cell = 'UkrSSCompositeArmor'; Tga = $null },
        @{ Label = 'RadarVanScan'; Cell = 'UkrSSRadarVanScan'; Tga = $null },
        @{ Label = 'APShells'; Cell = 'UkrSSAPShells'; Tga = $null }
    ) }
    @{ Title = 'D. 60x48 CONTROLS  (well-framed, native)'; Items = @(
        @{ Label = 'Barracks  ref'; Cell = 'UkrSUBarracks'; Tga = $null },
        @{ Label = 'Tab/AACommand ref'; Cell = 'UkrSAACommand'; Tga = $null },
        @{ Label = 'Stinger ref'; Cell = 'UkrSUStinger'; Tga = $null },
        @{ Label = 'QuadCannon ref'; Cell = 'UkrSUQuadCannon'; Tga = $null }
    ) }
)

$padX = 10; $padY = 6; $labelH = 22; $titleH = 16
$fMeas = New-Object System.Drawing.Font -ArgumentList 'Consolas', 7
$maxW = 0
foreach ($rw in $rows) {
    $w = $padX
    foreach ($it in $rw.Items) {
        $c = if ($it.Tga) { Get-TgaFile $it.Tga } else { Get-Cell $it.Cell }
        $it.Img = $c
        # reserve enough room for the label so captions never collide
        $lw = [System.Windows.Forms.TextRenderer]::MeasureText($it.Label, $fMeas).Width
        $it.ColW = [Math]::Max($c.w, [int]$lw) + 4
        $w += $it.ColW + $padX
    }
    $rw.W = $w
    if ($w -gt $maxW) { $maxW = $w }
}
$totalH = $padY
foreach ($rw in $rows) {
    $mh = 0
    foreach ($it in $rw.Items) { if ($it.Img.h -gt $mh) { $mh = $it.Img.h } }
    $rw.MaxH = $mh
    $totalH += $titleH + $mh + $labelH + $padY
}

$sheet = New-Object System.Drawing.Bitmap -ArgumentList $maxW, $totalH, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$sg = [System.Drawing.Graphics]::FromImage($sheet)
$sg.Clear([System.Drawing.Color]::FromArgb(255, 20, 22, 26))
$sg.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$sg.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$sg.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
$fTitle = New-Object System.Drawing.Font -ArgumentList 'Consolas', 9, ([System.Drawing.FontStyle]::Bold)
$fLab = New-Object System.Drawing.Font -ArgumentList 'Consolas', 7
$brTitle = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 255, 214, 0))
$brLab = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 200, 205, 200))
$penBox = New-Object System.Drawing.Pen -ArgumentList ([System.Drawing.Color]::FromArgb(255, 80, 88, 100)), 1

$yOff = $padY
foreach ($rw in $rows) {
    $sg.DrawString($rw.Title, $fTitle, $brTitle, [float]$padX, [float]$yOff)
    $xOff = $padX
    $imgY = $yOff + $titleH
    foreach ($it in $rw.Items) {
        $bx = New-Object System.Drawing.Rectangle -ArgumentList $xOff, $imgY, $it.Img.w, $it.Img.h
        $sg.DrawImageUnscaled($it.Img.bmp, $xOff, $imgY)
        $sg.DrawRectangle($penBox, $bx)
        $sg.DrawString($it.Label, $fLab, $brLab, [float]$xOff, [float]($imgY + $it.Img.h + 3))
        $xOff += $it.ColW + $padX
    }
    $yOff += $titleH + $rw.MaxH + $labelH + $padY
}
$sg.Dispose()
if (-not $Out) { $Out = Join-Path $Root 'mod\work\review-ring\ad7\AD7-ROUND7-MONTAGE.png' }
$sheet.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$len = (Get-Item $Out).Length
"montage -> {0}" -f $Out
"{0}x{1} px, {2} bytes ({3:N1} KB)" -f $sheet.Width, $sheet.Height, $len, ($len / 1024.0)
$sheet.Dispose()
