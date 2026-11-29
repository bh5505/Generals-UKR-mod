# alpha-probe.ps1 - does the PNG carry a usable alpha channel? ASCII only.
param([Parameter(Mandatory=$true)][string]$Path)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$bm = [System.Drawing.Bitmap]::FromFile((Resolve-Path $Path).Path)
Write-Host ("pixelformat: " + $bm.PixelFormat)
$n = $bm.Width * $bm.Height
$hist = New-Object int[] 256
$opaque = 0; $trans = 0; $part = 0
for ($y = 0; $y -lt $bm.Height; $y++) {
  for ($x = 0; $x -lt $bm.Width; $x++) {
    $c = $bm.GetPixel($x, $y)
    $hist[$c.A]++
    if ($c.A -ge 250) { $opaque++ } elseif ($c.A -le 5) { $trans++ } else { $part++ }
  }
}
Write-Host ("size {0}x{1}  opaque {2}  transparent {3}  partial {4}" -f $bm.Width, $bm.Height, $opaque, $trans, $part)
$bm.Dispose()
