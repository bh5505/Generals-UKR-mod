# CompareProbe.ps1 - decode one PNG with both WIC and GDI+ and print side-by-side probes
param([Parameter(Mandatory=$true)][string]$Path)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Drawing

# --- WIC (agent-verified pattern: PngBitmapDecoder over MemoryStream, OnLoad)
$rawBytes = [System.IO.File]::ReadAllBytes($Path)
$ms = New-Object System.IO.MemoryStream
$ms.Write($rawBytes, 0, $rawBytes.Length)
$ms.Position = 0
$bcOpt = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
$bcCreate = [System.Windows.Media.Imaging.BitmapCreateOptions]::DelayCreation
$dec = New-Object System.Windows.Media.Imaging.PngBitmapDecoder($ms, $bcCreate, $bcOpt)
$bmpW = $dec.Frames[0]
$w = $bmpW.PixelWidth; $h = $bmpW.PixelHeight
$fmt = [System.Windows.Media.PixelFormats]::Bgra32
$pal = $null
$conv = New-Object System.Windows.Media.Imaging.FormatConvertedBitmap($bmpW, $fmt, $pal, 0)
$conv.Freeze()
$lineBytes = $w * 4
$pxW = New-Object byte[] ($lineBytes * $h)
$conv.CopyPixels($pxW, $lineBytes, 0)
function Wp($x, $y) {
  $o = $y * $lineBytes + $x * 4
  "#{0:X2}{1:X2}{2:X2} a{3}" -f $pxW[$o + 2], $pxW[$o + 1], $pxW[$o], $pxW[$o + 3]
}
# --- GDI
$bmpG = [System.Drawing.Image]::FromFile($Path)
function Get-GdiPixel($x, $y) {
  $c = $bmpG.GetPixel($x, $y)
  "#{0:X2}{1:X2}{2:X2} a{3}" -f $c.R, $c.G, $c.B, $c.A
}
"FILE: $(Split-Path $Path -Leaf)  ${w}x${h}"
"  WIC  tl={0} center={1} tr={2} br={3}" -f (Wp 0 0), (Wp ([int]($w/2)) ([int]($h/2))), (Wp ($w-1) 0), (Wp ($w-1) ($h-1))
"  GDI  tl={0} center={1} tr={2} br={3}" -f (Get-GdiPixel 0 0), (Get-GdiPixel ([int]($w/2)) ([int]($h/2))), (Get-GdiPixel ($w-1) 0), (Get-GdiPixel ($w-1) ($h-1))
# WIC full alpha histogram
$a255 = 0; $a0 = 0; $aOther = 0
for ($i = 3; $i -lt $pxW.Length; $i += 4) {
  if ($pxW[$i] -eq 255) { $a255++ } elseif ($pxW[$i] -eq 0) { $a0++ } else { $aOther++ }
}
"WIC alpha: a255=$a255 a0=$a0 other=$aOther"
$bmpG.Dispose()
