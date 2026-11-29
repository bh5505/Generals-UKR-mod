Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'
$work = 'C:\Users\libby\Default Project\mod\artwork\_sources\emblems\work'

$p = Join-Path $work 'trident_crop_Y.png'
$stream = [System.IO.File]::OpenRead($p)
$dec = New-Object System.Windows.Media.Imaging.PngBitmapDecoder($stream, [System.Windows.Media.Imaging.BitmapCreateOptions]::None, [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
$stream.Close()
$frame = $dec.Frames[0]
$conv = New-Object System.Windows.Media.Imaging.FormatConvertedBitmap($frame, [System.Windows.Media.PixelFormats]::Bgra32, $null, 0)
$W = $conv.PixelWidth; $H = $conv.PixelHeight
$buf = New-Object byte[] ($W * $H * 4)
$conv.CopyPixels($buf, $W * 4, 0)
Write-Host ("yellow crop: {0}x{1}" -f $W, $H)

$bmp = New-Object System.Drawing.Bitmap $W, $H, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$d = $bmp.LockBits((New-Object System.Drawing.Rectangle 0,0,$W,$H), [System.Drawing.Imaging.ImageLockMode]::WriteOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$base = $d.Scan0.ToInt64()
$rowBuf = New-Object byte[] ($W * 4)
$r = 0x00; $g = 0x57; $b = 0xB7
for ($yy = 0; $yy -lt $H; $yy++) {
    $srow = $yy * $W
    for ($xx = 0; $xx -lt $W; $xx++) {
        $o = ($srow + $xx) * 4
        $a = [byte]$buf[$o + 3]
        $i = $xx * 4
        $rowBuf[$i]   = [byte]([int]$b * $a / 255)
        $rowBuf[$i+1] = [byte]([int]$g * $a / 255)
        $rowBuf[$i+2] = [byte]([int]$r * $a / 255)
        $rowBuf[$i+3] = $a
    }
    $dest = [System.IntPtr]($base + [int64]$yy * $d.Stride)
    [System.Runtime.InteropServices.Marshal]::Copy($rowBuf, 0, $dest, ($W * 4))
}
$bmp.UnlockBits($d)
$bmp.Save((Join-Path $work 'trident_crop_B.png'), [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host 'blue crop regenerated (#0057B7, same alpha as yellow crop)'
