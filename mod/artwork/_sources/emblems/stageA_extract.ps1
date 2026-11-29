Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'
$src = 'C:\Users\libby\Default Project\mod\artwork\_sources\emblems'
$work = Join-Path $src 'work'
New-Item -ItemType Directory -Force -Path $work | Out-Null

$p = Join-Path $src 'test2.png'
$stream = [System.IO.File]::OpenRead($p)
$dec = New-Object System.Windows.Media.Imaging.PngBitmapDecoder($stream, [System.Windows.Media.Imaging.BitmapCreateOptions]::None, [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
$stream.Close()
$frame = $dec.Frames[0]
$W = $frame.PixelWidth; $H = $frame.PixelHeight
Write-Host ("frame: {0}x{1} fmt={2}" -f $W, $H, $frame.Format)
$buf = New-Object byte[] ($W * $H * 4)
$n = $frame.CopyPixels($buf, $W * 4, 0)
Write-Host ("copied bytes: {0}" -f $n)

$alpha = New-Object byte[] ($W * $H)
$distinct = @{}
for ($i = 0; $i -lt $W * $H; $i++) {
    $o = $i * 4
    $a = [int]$buf[$o + 3]
    $alpha[$i] = $a
    if ($a -gt 0) {
        $key = '{0:X2},{1:X2},{2:X2}' -f $buf[$o + 2], $buf[$o + 1], $buf[$o]
        if ($distinct.ContainsKey($key)) { $distinct[$key] += $a } else { $distinct[$key] = $a }
    }
}
Write-Host ("distinct RGB (weighted by alpha) among visible pixels: {0}" -f $distinct.Count)
$top = $distinct.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 8
foreach ($t in $top) { Write-Host ("  #{0} weightedA={1}" -f $t.Key, $t.Value) }

# Symmetrize: alpha = max(left, mirrored right)
for ($y = 0; $y -lt $H; $y++) {
    $row = $y * $W
    for ($x = 0; $x -lt [int]($W / 2); $x++) {
        $a = $alpha[$row + $x]
        $b = $alpha[$row + ($W - 1 - $x)]
        if ($b -gt $a) { $alpha[$row + $x] = $b } else { $alpha[$row + ($W - 1 - $x)] = $a }
    }
}

# Bounding box of alpha > 0
$x0 = $W; $y0 = $H; $x1 = -1; $y1 = -1
$visibleCount = 0
for ($y = 0; $y -lt $H; $y++) {
    $row = $y * $W
    for ($x = 0; $x -lt $W; $x++) {
        if ($alpha[$row + $x] -gt 0) {
            $visibleCount++
            if ($x -lt $x0) { $x0 = $x }
            if ($x -gt $x1) { $x1 = $x }
            if ($y -lt $y0) { $y0 = $y }
            if ($y -gt $y1) { $y1 = $y }
        }
    }
}
$bw = $x1 - $x0 + 1; $bh = $y1 - $y0 + 1
Write-Host ("bbox: x0={0} y0={1} x1={2} y1={3} size={4}x{5} visiblePx={6} fillOfBbox={7:P2}" -f $x0, $y0, $x1, $y1, $bw, $bh, $visibleCount, ($visibleCount / ($bw * $bh)))

# Save symmetrized crop as flat yellow and flat blue PNGs (premultiplied ARGB)
function New-Crop([string]$path, [int]$r, [int]$g, [int]$b) {
    $bmp = New-Object System.Drawing.Bitmap $bw, $bh, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $rect = New-Object System.Drawing.Rectangle 0, 0, $bw, $bh
    $d = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::WriteOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($yy = 0; $yy -lt $bh; $yy++) {
        $srow = ($y0 + $yy) * $W + $x0
        $drow = $yy * $d.Stride
        for ($xx = 0; $xx -lt $bw; $xx++) {
            $a = $alpha[$srow + $xx]
            $i = $drow + $xx * 4
            $d.Scan0[$i]   = [byte]([int]$b * $a / 255)
            $d.Scan0[$i+1] = [byte]([int]$g * $a / 255)
            $d.Scan0[$i+2] = [byte]([int]$r * $a / 255)
            $d.Scan0[$i+3] = $a
        }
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
    ("visiblePx={0}" -f $visibleCount), ("fillOfBbox={0:P4}" -f ($visibleCount / ($bw * $bh))),
    ("aspectWdivH={0:F4}" -f ($bw / $bh))
)
Set-Content -Path (Join-Path $work 'stats.txt') -Value ($stats -join "`n") -Encoding ASCII
Write-Host 'stage A complete'
