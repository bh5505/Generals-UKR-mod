Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'
$src = 'C:\Users\libby\Default Project\mod\artwork\_sources\emblems'
$work = Join-Path $src 'work'
New-Item -ItemType Directory -Force -Path $work | Out-Null

$p = Join-Path $src 'lesser_coa_1280.png'
$stream = [System.IO.File]::OpenRead($p)
$dec = New-Object System.Windows.Media.Imaging.PngBitmapDecoder($stream, [System.Windows.Media.Imaging.BitmapCreateOptions]::None, [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
$stream.Close()
$frame = $dec.Frames[0]
$conv = New-Object System.Windows.Media.Imaging.FormatConvertedBitmap($frame, [System.Windows.Media.PixelFormats]::Bgra32, $null, 0)
$W = $conv.PixelWidth; $H = $conv.PixelHeight
$buf = New-Object byte[] ($W * $H * 4)
$conv.CopyPixels($buf, $W * 4, 0)
Write-Host ("decoded {0}x{1}" -f $W, $H)

# Reference colors (measured from this render): yellow #FFD500, blue #005BBB
$yR = 255.0; $yG = 213.0; $yB = 0.0
$bR = 0.0;  $bG = 91.0;  $bB = 187.0

function YellowFrac([double]$r, [double]$g, [double]$b) {
    # solve a such that px = a*yellow + (1-a)*blue (per channel), average
    $vals = @()
    if ($yR - $bR -gt 8)  { $vals += ($r - $bR) / ($yR - $bR) }
    if ($yG - $bG -gt 8)  { $vals += ($g - $bG) / ($yG - $bG) }
    if ($yB - $bB -gt 8)  { $vals += ($b - $bB) / ($yB - $bB) }
    if ($vals.Count -eq 0) { return 0 }
    $s = 0.0
    foreach ($v in $vals) { $s += $v }
    $f = $s / $vals.Count
    if ($f -lt 0) { $f = 0 }
    if ($f -gt 1) { $f = 1 }
    return $f
}

# Extract trident alpha: yellow fraction of each pixel (yellow-on-blue blends)
$alpha = New-Object byte[] ($W * $H)
for ($y = 0; $y -lt $H; $y++) {
    $row = $y * $W
    for ($x = 0; $x -lt $W; $x++) {
        $o = ($row + $x) * 4
        $a = [int]$buf[$o + 3]
        if ($a -lt 8) { continue }
        # fast path: pure blue shield pixels have R near 0
        $r = [int]$buf[$o + 2]
        if ($r -lt 24) { continue }
        $f = YellowFrac ([double]$r) ([double]$buf[$o + 1]) ([double]$buf[$o])
        # threshold: only accept clearly yellow-ish to avoid blue-edge noise
        if ($f -lt 0.35) { continue }
        $a2 = [int]([math]::Round($f * $a))
        if ($a2 -lt 4) { continue }
        $alpha[$row + $x] = [byte]$a2
    }
}

# Remove the shield's yellow outline frame: flood-fill from image border through
# the yellow mask; everything reached is the frame ring (it is clipped at the
# top/left image edges). The trident is a separate interior component.
$mask = New-Object byte[] ($W * $H)
for ($i = 0; $i -lt ($W * $H); $i++) { if ($alpha[$i] -gt 0) { $mask[$i] = 1 } }
$q = New-Object System.Collections.Generic.Queue[int]
for ($x = 0; $x -lt $W; $x++) {
    if ($mask[$x] -gt 0) { $mask[$x] = 0; $q.Enqueue($x) }
    $o = ($H - 1) * $W + $x
    if ($mask[$o] -gt 0) { $mask[$o] = 0; $q.Enqueue($o) }
}
for ($y = 1; $y -lt ($H - 1); $y++) {
    $o = $y * $W
    if ($mask[$o] -gt 0) { $mask[$o] = 0; $q.Enqueue($o) }
    $o2 = $y * $W + $W - 1
    if ($mask[$o2] -gt 0) { $mask[$o2] = 0; $q.Enqueue($o2) }
}
$flooded = 0
while ($q.Count -gt 0) {
    $i = $q.Dequeue()
    $flooded++
    $px = $i % $W
    if ($px -gt 0)                       { $n = $i - 1; if ($mask[$n] -gt 0) { $mask[$n] = 0; $q.Enqueue($n) } }
    if ($px -lt ($W - 1))                { $n = $i + 1; if ($mask[$n] -gt 0) { $mask[$n] = 0; $q.Enqueue($n) } }
    if ($i -ge $W)                       { $n = $i - $W; if ($mask[$n] -gt 0) { $mask[$n] = 0; $q.Enqueue($n) } }
    if (($i + $W) -lt ($W * $H))         { $n = $i + $W; if ($mask[$n] -gt 0) { $mask[$n] = 0; $q.Enqueue($n) } }
}
Write-Host ("flooded frame pixels: {0}" -f $flooded)
# Zero out alpha where flooded
for ($i = 0; $i -lt ($W * $H); $i++) { if ($mask[$i] -eq 0) { $alpha[$i] = 0 } }

$x0 = $W; $y0 = $H; $x1 = -1; $y1 = -1
$visible = 0
for ($y = 0; $y -lt $H; $y++) {
    $row = $y * $W
    for ($x = 0; $x -lt $W; $x++) {
        if ($alpha[$row + $x] -gt 0) {
            $visible++
            if ($x -lt $x0) { $x0 = $x }
            if ($x -gt $x1) { $x1 = $x }
            if ($y -lt $y0) { $y0 = $y }
            if ($y -gt $y1) { $y1 = $y }
        }
    }
}
$bw = $x1 - $x0 + 1; $bh = $y1 - $y0 + 1
Write-Host ("trident bbox: x0={0} y0={1} size={2}x{3} visiblePx={4} fillOfBbox={5:P2} aspectWdivH={6:F4}" -f $x0, $y0, $bw, $bh, $visible, ($visible / ($bw * $bh)), ($bw / $bh))

# Symmetrize (max with mirrored) for perfect left-right symmetry
for ($y = 0; $y -lt $H; $y++) {
    $row = $y * $W
    for ($x = 0; $x -lt [int]($W / 2); $x++) {
        $a = $alpha[$row + $x]
        $b = $alpha[$row + ($W - 1 - $x)]
        if ($b -gt $a) { $alpha[$row + $x] = $b } else { $alpha[$row + ($W - 1 - $x)] = $a }
    }
}

# Recompute bbox after symmetrize
$x0 = $W; $y0 = $H; $x1 = -1; $y1 = -1; $visible = 0
for ($y = 0; $y -lt $H; $y++) {
    $row = $y * $W
    for ($x = 0; $x -lt $W; $x++) {
        if ($alpha[$row + $x] -gt 0) {
            $visible++
            if ($x -lt $x0) { $x0 = $x }
            if ($x -gt $x1) { $x1 = $x }
            if ($y -lt $y0) { $y0 = $y }
            if ($y -gt $y1) { $y1 = $y }
        }
    }
}
$bw = $x1 - $x0 + 1; $bh = $y1 - $y0 + 1
Write-Host ("sym bbox: x0={0} y0={1} size={2}x{3} visiblePx={4} fillOfBbox={5:P2} aspectWdivH={6:F4}" -f $x0, $y0, $bw, $bh, $visible, ($visible / ($bw * $bh)), ($bw / $bh))

# Build flat-color crop PNGs (premultiplied ARGB) via Marshal
function New-Crop([string]$path, [int]$r, [int]$g, [int]$b) {
    $bmp = New-Object System.Drawing.Bitmap $bw, $bh, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $rect = New-Object System.Drawing.Rectangle 0, 0, $bw, $bh
    $d = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::WriteOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $rowBuf = New-Object byte[] ($bw * 4)
    $base = $d.Scan0.ToInt64()
    for ($yy = 0; $yy -lt $bh; $yy++) {
        $srow = ($y0 + $yy) * $W + $x0
        for ($xx = 0; $xx -lt $bw; $xx++) {
            $a = $alpha[$srow + $xx]
            $i = $xx * 4
            $rowBuf[$i]   = [byte]([int]$b * $a / 255)
            $rowBuf[$i+1] = [byte]([int]$g * $a / 255)
            $rowBuf[$i+2] = [byte]([int]$r * $a / 255)
            $rowBuf[$i+3] = $a
        }
        $dest = [System.IntPtr]($base + [int64]$yy * $d.Stride)
        [System.Runtime.InteropServices.Marshal]::Copy($rowBuf, 0, $dest, ($bw * 4))
    }
    $bmp.UnlockBits($d)
    $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    Write-Host ("saved {0}" -f (Split-Path $path -Leaf))
}

New-Crop (Join-Path $work 'trident_crop_Y.png') 0xFF 0xD7 0x00
New-Crop (Join-Path $work 'trident_crop_B.png') 0xB7 0x57 0x00

$stats = @(
    ("srcW={0}" -f $W), ("srcH={0}" -f $H),
    ("bboxX0={0}" -f $x0), ("bboxY0={0}" -f $y0), ("bboxW={0}" -f $bw), ("bboxH={0}" -f $bh),
    ("visiblePx={0}" -f $visible), ("fillOfBbox={0:P4}" -f ($visible / ($bw * $bh))),
    ("aspectWdivH={0:F4}" -f ($bw / $bh)),
    ("source=lesser_coa_1280.png (official, yellow trident extracted from blue shield)")
)
Set-Content -Path (Join-Path $work 'stats.txt') -Value ($stats -join "`n") -Encoding ASCII
Write-Host 'stage A2 complete'
