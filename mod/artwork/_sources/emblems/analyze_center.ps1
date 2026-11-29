Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName PresentationCore
$ErrorActionPreference = 'Stop'
$p = 'C:\Users\libby\Default Project\mod\artwork\_sources\emblems\work\trident_crop_Y.png'
$stream = [System.IO.File]::OpenRead($p)
$dec = New-Object System.Windows.Media.Imaging.PngBitmapDecoder($stream, [System.Windows.Media.Imaging.BitmapCreateOptions]::None, [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
$stream.Close()
$frame = $dec.Frames[0]
$conv = New-Object System.Windows.Media.Imaging.FormatConvertedBitmap($frame, [System.Windows.Media.PixelFormats]::Bgra32, $null, 0)
$W = $conv.PixelWidth; $H = $conv.PixelHeight
$buf = New-Object byte[] ($W * $H * 4)
$conv.CopyPixels($buf, $W * 4, 0)
Write-Host ("crop: {0}x{1}" -f $W, $H)

function AAt([int]$x, [int]$y) { return [int]$buf[($y * $W + $x) * 4 + 3] }

# Center column: yellow runs
$cx = [int]($W / 2)
$runs = @()
$inRun = $false
$start = 0
for ($y = 0; $y -lt $H; $y++) {
    $a = AAt $cx $y
    if ($a -ge 250 -and -not $inRun) { $inRun = $true; $start = $y }
    if (($a -lt 250 -or $y -eq ($H - 1)) -and $inRun) {
        $end = if ($a -ge 250) { $y } else { $y - 1 }
        $runs += ("{0}..{1} (len {2})" -f $start, $end, ($end - $start + 1))
        $inRun = $false
    }
}
Write-Host "center-column yellow runs:"
$runs | ForEach-Object { Write-Host ("  {0}" -f $_) }

# Center pixel + blocks
$cy = [int]($H / 2)
Write-Host ("center pixel ({0},{1}) alpha={2}" -f $cx, $cy, (AAt $cx $cy))
foreach ($half in @(2, 4, 8, 16)) {
    $solid = 0; $tot = 0
    for ($y = $cy - $half; $y -le ($cy + $half); $y++) {
        for ($x = $cx - $half; $x -le ($cx + $half); $x++) {
            $tot++
            if (AAt $x $y -ge 250) { $solid++ }
        }
    }
    Write-Host ("central block (+-{0}): solid={1}/{2} = {3:P1}" -f $half, $solid, $tot, ($solid / $tot))
}

# Where is the longest solid run?
$best = 0; $bestY = 0
foreach ($s in $runs) {
    if ($s -match '\(len (\d+)\)') {
        $len = [int]$matches[1]
        if ($len -gt $best) { $best = $len; $bestY = [int]$s.Split('.')[0] }
    }
}
Write-Host ("longest run len={0} starts y={1} (center of run y={2})" -f $best, $bestY, ($bestY + [int]($best / 2)))
Write-Host ("bbox center y={0}" -f $cy)
