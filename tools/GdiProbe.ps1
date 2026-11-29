# GdiProbe.ps1 - same probes via GDI+ (the decoder PngToTga.ps1 currently uses)
param([Parameter(Mandatory=$true)][string]$Path)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$bmp = [System.Drawing.Image]::FromFile($Path)
$w = $bmp.Width; $h = $bmp.Height
function P($x, $y) {
  $c = $bmp.GetPixel($x, $y)
  "#{0:X2}{1:X2}{2:X2} a{3}" -f $c.R, $c.G, $c.B, $c.A
}
"GDI $w x $h"
"tl(0,0)={0}  center={1}  tr={2}  bl={3}  br={4}" -f (P 0 0), (P ([int]($w/2)) ([int]($h/2))), (P ($w-1) 0), (P 0 ($h-1)), (P ($w-1) ($h-1))
$a255 = 0; $a0 = 0; $aOther = 0
$step = 8
for ($y = 0; $y -lt $h; $y += $step) {
  for ($x = 0; $x -lt $w; $x += $step) {
    $a = $bmp.GetPixel($x, $y).A
    if ($a -eq 255) { $a255++ } elseif ($a -eq 0) { $a0++ } else { $aOther++ }
  }
}
"alpha (sampled step 8): a255=$a255 a0=$a0 other=$aOther"
$bmp.Dispose()
