Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName PresentationCore
$ErrorActionPreference = 'Stop'
$p = 'C:\Users\libby\Default Project\mod\artwork\emblems\roundel_256.png'
$stream = [System.IO.File]::OpenRead($p)
$dec = New-Object System.Windows.Media.Imaging.PngBitmapDecoder($stream, [System.Windows.Media.Imaging.BitmapCreateOptions]::None, [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
$stream.Close()
$frame = $dec.Frames[0]
$conv = New-Object System.Windows.Media.Imaging.FormatConvertedBitmap($frame, [System.Windows.Media.PixelFormats]::Bgra32, $null, 0)
$W = $conv.PixelWidth; $H = $conv.PixelHeight
$buf = New-Object byte[] ($W * $H * 4)
$conv.CopyPixels($buf, $W * 4, 0)
$cx = [int]($W / 2); $cy = [int]($H / 2)
Write-Host "17x17 block at center (Y=yellow B=blue .=other):"
for ($y = $cy - 8; $y -le $cy + 8; $y++) {
    $line = ''
    for ($x = $cx - 8; $x -le $cx + 8; $x++) {
        $o = ($y * $W + $x) * 4
        $a = [int]$buf[$o + 3]
        $r = [int]$buf[$o + 2]; $g = [int]$buf[$o + 1]; $b = [int]$buf[$o]
        if ($r -ge 200 -and $g -ge 150 -and $b -le 120) { $line += 'Y' }
        elseif ($b -ge 120 -and $r -le 120) { $line += 'B' }
        else { $line += '.' }
    }
    Write-Host $line
}
# detail: list non-Y cells with color+alpha
Write-Host "non-yellow cells in block:"
for ($y = $cy - 8; $y -le $cy + 8; $y++) {
    for ($x = $cx - 8; $x -le $cx + 8; $x++) {
        $o = ($y * $W + $x) * 4
        $a = [int]$buf[$o + 3]
        $r = [int]$buf[$o + 2]; $g = [int]$buf[$o + 1]; $b = [int]$buf[$o]
        if (-not ($r -ge 200 -and $g -ge 150 -and $b -le 120)) {
            Write-Host ("  ({0},{1}) #{2:X2}{3:X2}{4:X2} a{5}" -f ($x - $cx), ($y - $cy), $r, $g, $b, $a)
        }
    }
}
# Also: where is the trident horizontally? opaque runs along the center row
Write-Host "center-row opaque runs:"
$y = $cy
$run = $false; $s = 0
for ($x = 0; $x -lt $W; $x++) {
    $o = ($y * $W + $x) * 4
    $a = [int]$buf[$o + 3]
    if ($a -gt 0 -and -not $run) { $run = $true; $s = $x }
    if ($a -le 0 -and $run) { $run = $false; Write-Host ("  {0}..{1}" -f $s, ($x - 1)) }
}
if ($run) { Write-Host ("  {0}..{1}" -f $s, ($W - 1)) }
