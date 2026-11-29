Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName PresentationCore
$ErrorActionPreference = 'Stop'
$p = 'C:\Users\libby\Default Project\mod\artwork\_sources\emblems\test2.png'
$bytes = [System.IO.File]::ReadAllBytes($p)
function BE32i([byte[]]$b, [int]$o) { return ([int]$b[$o]*16777216 + [int]$b[$o+1]*65536 + [int]$b[$o+2]*256 + [int]$b[$o+3]) }
Write-Host ("IHDR: width={0} height={1} bitdepth={2} colortype={3} compression={4} filter={5} interlace={6}" -f (BE32i $bytes 16), (BE32i $bytes 20), $bytes[24], $bytes[25], $bytes[26], $bytes[27], $bytes[28])
# enumerate chunks
$o = 8
$chunkCount = 0
while ($o -lt $bytes.Length -and $chunkCount -lt 40) {
    $len = BE32i $bytes $o
    $type = [System.Text.Encoding]::ASCII.GetString($bytes, $o+4, 4)
    Write-Host ("chunk {0} len={1}" -f $type, $len)
    $o += 12 + $len
    $chunkCount++
    if ($type -eq 'IEND') { break }
}

# WIC decode
$stream = [System.IO.File]::OpenRead($p)
$dec = New-Object System.Windows.Media.Imaging.PngBitmapDecoder($stream, [System.Windows.Media.Imaging.BitmapCreateOptions]::PreservePixelFormat, [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
$stream.Close()
$frame = $dec.Frames[0]
Write-Host ("WIC frame: {0}x{1} format={2}" -f $frame.PixelWidth, $frame.PixelHeight, $frame.Format)
$pix = $frame.CopyPixels([System.Windows.Media.Int32Rect]::Empty, 0, 0)
Write-Host ("CopyPixels bytes: {0}" -f $pix.Length)
# Assume BGRA (32bpp) layout
$w2 = $frame.PixelWidth; $stride2 = $w2*4
$maxA = 0; $opaque = 0; $colors = @{}
for ($y = 0; $y -lt $frame.PixelHeight; $y += 2) {
    $row = $y * $stride2
    for ($x = 0; $x -lt $w2; $x += 2) {
        $i = $row + $x*4
        $a = [int]$pix[$i+3]
        if ($a -gt $maxA) { $maxA = $a }
        if ($a -gt 8) {
            $opaque++
            $key = '{0:X2},{1:X2},{2:X2}' -f $pix[$i+2], $pix[$i+1], $pix[$i]
            if ($colors.ContainsKey($key)) { $colors[$key]++ } else { $colors[$key] = 1 }
        }
    }
}
Write-Host ("WIC: maxAlpha={0} opaqueSamples={1} distinctColors={2}" -f $maxA, $opaque, $colors.Count)
$top = $colors.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 10
foreach ($t in $top) { Write-Host ("  #{0} x {1}" -f $t.Key, $t.Value) }
