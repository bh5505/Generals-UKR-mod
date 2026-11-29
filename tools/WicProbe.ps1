# WicProbe.ps1 - decode a PNG with WIC (the agent-verified decoder) and print probe pixels.
# Compare against GdiProbe.ps1 output to detect decoder disagreement.
param([Parameter(Mandatory=$true)][string]$Path)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
$dec = [System.Windows.Media.Imaging.PngBitmapDecoder]
$bmp = [System.Windows.Media.Imaging.BitmapFrame]::CreateDecodeFromFile($Path, $null, $true, $false)
$w = $bmp.PixelWidth; $h = $bmp.PixelHeight
$conv = New-Object System.Windows.Media.Imaging.FormatConvertedBitmap($bmp, [System.Windows.Media.PixelFormats]::Bgra32, [System.Windows.Media.ColorConvertCode]::new(), 0)
$conv.Freeze()
$lineBytes = $w * 4
$px = New-Object byte[] ($lineBytes * $h)
$conv.CopyPixels($px, $lineBytes, 0)
function P($x, $y) {
  $o = $y * $lineBytes + $x * 4
  "#{0:X2}{1:X2}{2:X2} a{3}" -f $px[$o + 2], $px[$o + 1], $px[$o], $px[$o + 3]
}
"WIC $w x $h"
"tl(0,0)={0}  center={1}  tr({2},0)={3}  bl(0,{4})={5}  br({6},{7})={8}" -f (P 0 0), (P ([int]($w/2)) ([int]($h/2))), ($w-1), (P ($w-1) 0), ($h-1), (P 0 ($h-1)), ($w-1), ($h-1), (P ($w-1) ($h-1))
# alpha histogram summary
$tot = $w * $h; $a255 = 0; $a0 = 0; $aOther = 0
for ($i = 3; $i -lt $px.Length; $i += 4) {
  if ($px[$i] -eq 255) { $a255++ } elseif ($px[$i] -eq 0) { $a0++ } else { $aOther++ }
}
"alpha: a255=$a255 a0=$a0 other=$aOther (of $tot)"
