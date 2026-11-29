# crop_zoom.ps1 - crop regions at 6x nearest-neighbour for eyeball confirmation.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$ROOT='C:\Users\libby\Default Project'
$src=[System.Drawing.Bitmap]::FromFile((Join-Path $ROOT 'mod\work\qa\captures\round7\r7-24-inmatch-unit-select.png'))

function CropZoom([string]$name,[int]$x0,[int]$y0,[int]$cw,[int]$ch,[int]$z){
  $dst=New-Object System.Drawing.Bitmap -ArgumentList ($cw*$z),($ch*$z)
  $g=[System.Drawing.Graphics]::FromImage($dst)
  $g.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
  $g.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::Half
  $g.DrawImage($src,(New-Object System.Drawing.Rectangle -ArgumentList 0,0,($cw*$z),($ch*$z)),
               (New-Object System.Drawing.Rectangle -ArgumentList $x0,$y0,$cw,$ch),
               [System.Drawing.GraphicsUnit]::Pixel)
  $g.Dispose()
  $p=Join-Path $ROOT ("mod\work\artdir\" + $name)
  $dst.Save($p,[System.Drawing.Imaging.ImageFormat]::Png); $dst.Dispose()
  "$name  $((Get-Item $p).Length) bytes  ${cw}x${ch} -> $($cw*$z)x$($ch*$z)"
}
CropZoom 'z1_topright.png' 700 400 100 80 6
