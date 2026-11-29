param(
  [string]$Path = 'C:\Users\libby\Default Project\mod\work\starfix\ukr_cb_logo.orig.tga',
  [int]$X0 = 40, [int]$Y0 = 28, [int]$X1 = 100, [int]$Y1 = 84,
  [int]$Zoom = 10,
  [string]$Out = 'C:\Users\libby\Default Project\mod\work\starfix\crop.png'
)
$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
Add-Type -AssemblyName System.Drawing
$img = ReadTga $Path
$cw = $X1-$X0+1; $ch = $Y1-$Y0+1
$bmp = New-Object System.Drawing.Bitmap ($cw*$Zoom),($ch*$Zoom)
$g=[System.Drawing.Graphics]::FromImage($bmp)
$g.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
for($y=0;$y -lt $ch;$y++){for($x=0;$x -lt $cw;$x++){
  $p=$img.Px[($Y0+$y)*$img.W+($X0+$x)]
  $c=[System.Drawing.Color]::FromArgb(255,(($p -shr 16)-band 0xFF),(($p -shr 8)-band 0xFF),($p -band 0xFF))
  $br=New-Object System.Drawing.SolidBrush $c
  $g.FillRectangle($br,($x*$Zoom),($y*$Zoom),$Zoom,$Zoom)
  $br.Dispose()
}}
$g.Dispose()
$bmp.Save($Out,[System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Output ("$Out  ${cw}x${ch} at ${Zoom}x  bytes $((Get-Item $Out).Length)")
