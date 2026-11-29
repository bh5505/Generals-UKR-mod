Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName PresentationCore
$ErrorActionPreference = 'Stop'

function Read-Png([string]$p) {
    $stream = [System.IO.File]::OpenRead($p)
    $dec = New-Object System.Windows.Media.Imaging.PngBitmapDecoder($stream, [System.Windows.Media.Imaging.BitmapCreateOptions]::None, [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
    $stream.Close()
    $frame = $dec.Frames[0]
    $conv = New-Object System.Windows.Media.Imaging.FormatConvertedBitmap($frame, [System.Windows.Media.PixelFormats]::Bgra32, $null, 0)
    $w = $conv.PixelWidth; $h = $conv.PixelHeight
    $buf = New-Object byte[] ($w * $h * 4)
    $conv.CopyPixels($buf, $w * 4, 0)
    return ,@($w, $h, $buf)
}

foreach ($p in @(
    'C:\Users\libby\Default Project\mod\artwork\emblems\tryzub_yellow_256.png',
    'C:\Users\libby\Default Project\mod\artwork\_sources\emblems\work\trident_crop_Y.png'
)) {
    $res = Read-Png $p
    $W = $res[0]; $H = $res[1]; $buf = $res[2]
    $L = 0; $R = 0
    $x0 = $W; $x1 = -1
    for ($y = 0; $y -lt $H; $y += 2) {
        $row = $y * $W
        for ($x = 0; $x -lt $W; $x++) {
            $o = ($row + $x) * 4
            $a = [int]$buf[$o + 3]
            if ($a -le 0) { continue }
            if ($x -lt [int]($W / 2)) { $L++ } else { $R++ }
            if ($x -lt $x0) { $x0 = $x }
            if ($x -gt $x1) { $x1 = $x }
        }
    }
    Write-Host ("{0}: {1}x{2} L(sampled)={3} R(sampled)={4} x0={5} x1={6} midX={7}" -f $name, $W, $H, $L, $R, $x0, $x1, [int]($W / 2))
    # column profile: opaque count per 1/8 of width
    $cols = New-Object int[] 8
    for ($y = 0; $y -lt $H; $y += 2) {
        $row = $y * $W
        for ($x = 0; $x -lt $W; $x++) {
            if ($buf[($row + $x) * 4 + 3] -gt 0) { $cols[[int]($x / $W * 8)]++ }
        }
    }
    Write-Host ("  col profile (8 bands): {0}" -f (($cols | ForEach-Object { "{0}" -f $_ }) -join ' '))
}
