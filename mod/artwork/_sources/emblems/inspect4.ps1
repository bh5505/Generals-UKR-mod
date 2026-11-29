Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName PresentationCore
$ErrorActionPreference = 'Stop'
$p = 'C:\Users\libby\Default Project\mod\artwork\_sources\emblems\lesser_coa_1280.png'
$stream = [System.IO.File]::OpenRead($p)
$dec = New-Object System.Windows.Media.Imaging.PngBitmapDecoder($stream, [System.Windows.Media.Imaging.BitmapCreateOptions]::None, [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
$stream.Close()
$frame = $dec.Frames[0]
Write-Host ("orig fmt: {0} {1}x{2}" -f $frame.Format, $frame.PixelWidth, $frame.PixelHeight)
$conv = New-Object System.Windows.Media.Imaging.FormatConvertedBitmap($frame, [System.Windows.Media.PixelFormats]::Bgra32, $null, 0)
$W = $conv.PixelWidth; $H = $conv.PixelHeight
$buf = New-Object byte[] ($W * $H * 4)
$conv.CopyPixels($buf, $W * 4, 0)

$distinct = @{}
$hist = @{}
$x0 = $W; $y0 = $H; $x1 = -1; $y1 = -1
$opaque = 0
for ($y = 0; $y -lt $H; $y++) {
    for ($x = 0; $x -lt $W; $x++) {
        $o = ($y * $W + $x) * 4
        $a = [int]$buf[$o + 3]
        $bin = [int]($a / 32) * 32
        if ($hist.ContainsKey($bin)) { $hist[$bin]++ } else { $hist[$bin] = 1 }
        if ($a -ge 250) {
            $opaque++
            if ($x -lt $x0) { $x0 = $x }
            if ($x -gt $x1) { $x1 = $x }
            if ($y -lt $y0) { $y0 = $y }
            if ($y -gt $y1) { $y1 = $y }
            $key = '{0:X2},{1:X2},{2:X2}' -f $buf[$o + 2], $buf[$o + 1], $buf[$o]
            if ($distinct.ContainsKey($key)) { $distinct[$key]++ } else { $distinct[$key] = 1 }
        }
    }
}
Write-Host ("opaque(>=250): {0} bbox: x0={1} y0={2} x1={3} y1={4} size={5}x{6}" -f $opaque, $x0, $y0, $x1, $y1, ($x1 - $x0 + 1), ($y1 - $y0 + 1))
Write-Host "distinct opaque colors (top 12):"
$distinct.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 12 | ForEach-Object { Write-Host ("  #{0} x {1}" -f $_.Key, $_.Value) }
Write-Host "alpha histogram (bucket -> count):"
$hist.GetEnumerator() | Sort-Object {[int]$_.Key} | ForEach-Object { Write-Host ("  a~{0}: {1}" -f $_.Key, $_.Value) }
