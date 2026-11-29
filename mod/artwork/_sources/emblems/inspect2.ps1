Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'
$src = 'C:\Users\libby\Default Project\mod\artwork\_sources\emblems'

# 1. Peek at the error files
foreach ($f in @('test1.png','test3.png')) {
    $p = Join-Path $src $f
    if (Test-Path $p) {
        $bytes = [System.IO.File]::ReadAllBytes($p)
        $head = [System.Text.Encoding]::ASCII.GetString($bytes, 0, [Math]::Min(200, $bytes.Length))
        Write-Host ("{0} head: {1}" -f $f, $head)
    }
}

# 2. Re-check test2.png: raw signature + distinct color count
$p = Join-Path $src 'test2.png'
$bytes = [System.IO.File]::ReadAllBytes($p)
Write-Host ("test2 sig: {0:X2} {1:X2} {2:X2} {3:X2} {4:X2} {5:X2} {6:X2} {7:X2}" -f $bytes[0],$bytes[1],$bytes[2],$bytes[3],$bytes[4],$bytes[5],$bytes[6],$bytes[7])
$bmp = [System.Drawing.Bitmap]::FromFile($p)
Write-Host ("test2 size: {0}x{1} pxformat: {2}" -f $bmp.Width, $bmp.Height, $bmp.PixelFormat)
$rect = New-Object System.Drawing.Rectangle 0,0,$bmp.Width,$bmp.Height
$bmpData = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$w = $bmp.Width; $h = $bmp.Height; $stride = $bmpData.Stride
$distinct = @{}
$maxA = 0
for ($y = 0; $y -lt $h; $y += 2) {
    $row = $y * $stride
    for ($x = 0; $x -lt $w; $x += 2) {
        $i = $row + $x*4
        $a = [int][byte]$bmpData.Scan0[$i+3]
        if ($a -gt $maxA) { $maxA = $a }
        if ($a -gt 8) {
            $key = '{0:X2},{1:X2},{2:X2}' -f [int][byte]$bmpData.Scan0[$i+2],[int][byte]$bmpData.Scan0[$i+1],[int][byte]$bmpData.Scan0[$i]
            if ($distinct.ContainsKey($key)) { $distinct[$key]++ } else { $distinct[$key] = 1 }
        }
    }
}
$bmp.UnlockBits($bmpData)
$bmp.Dispose()
Write-Host ("test2 maxAlpha: {0}" -f $maxA)
Write-Host ("test2 distinct colors (sampled, a>8): {0}" -f $distinct.Count)
$top = $distinct.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 8
foreach ($t in $top) { Write-Host ("  #{0} x {1}" -f $t.Key, $t.Value) }
