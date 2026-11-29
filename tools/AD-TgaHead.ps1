# AD-TgaHead.ps1 - dump TGA header fields properly (my earlier reader assumed 32bpp type-2).
param([string]$Path)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Path)
"file            : $Path"
"bytes           : $($b.Length)"
$idLen = [int]$b[0]; $cmap = [int]$b[1]; $imgType = [int]$b[2]
$cmapFirst = [int]$b[3] -bor ([int]$b[4] -shl 8)
$cmapLen = [int]$b[5] -bor ([int]$b[6] -shl 8)
$cmapDepth = [int]$b[7]
$xOff = [int]$b[8] -bor ([int]$b[9] -shl 8)
$yOff = [int]$b[10] -bor ([int]$b[11] -shl 8)
$w = [int]$b[12] -bor ([int]$b[13] -shl 8)
$h = [int]$b[14] -bor ([int]$b[15] -shl 8)
$bpp = [int]$b[16]; $desc = [int]$b[17]
"idLength        : $idLen"
"colorMapType    : $cmap"
"imageType       : $imgType   (2=uncompressed truecolour, 10=RLE truecolour, 1/9=paletted)"
"colorMap first  : $cmapFirst"
"colorMap length : $cmapLen"
"colorMap depth  : $cmapDepth"
"x/y origin      : $xOff / $yOff"
"width x height  : ${w} x ${h}"
"bitsPerPixel    : $bpp"
"descriptor      : 0x$('{0:X2}' -f $desc)  (alphaBits=$((($desc -shr 0) -band 0xF)); yOriginTop=$((($desc -shr 5) -band 1)))"
$dataOff = 18 + $idLen
if ($cmap -ne 0) { $dataOff += [int][Math]::Ceiling($cmapLen * $cmapDepth / 8.0) }
"pixel data at   : $dataOff"
"first 24 data bytes: " + (($b[$dataOff..($dataOff+23)] | ForEach-Object { '{0:X2}' -f $_ }) -join ' ')
