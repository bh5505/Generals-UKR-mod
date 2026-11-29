# AD-native-crop.ps1 -- crop an exact rect from a TGA to PNG at native px, optional nearest upscale.
param(
  [string]$Tga,
  [int]$X, [int]$Y, [int]$W, [int]$H,
  [string]$Out,
  [int]$Scale = 1
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\tools\DdsOps.ps1"
Add-Type -AssemblyName System.Drawing
$img = ReadTga $Tga
$sw = $img.W; $px = $img.Px
$bmp = New-Object System.Drawing.Bitmap(($W * $Scale), ($H * $Scale))
for ($dy = 0; $dy -lt $H; $dy++) {
  for ($dx = 0; $dx -lt $W; $dx++) {
    $v = $px[($Y + $dy) * $sw + ($X + $dx)]
    $c = [System.Drawing.Color]::FromArgb(255, ($v -shr 16) -band 0xFF, ($v -shr 8) -band 0xFF, $v -band 0xFF)
    for ($sy = 0; $sy -lt $Scale; $sy++) {
      for ($sx = 0; $sx -lt $Scale; $sx++) { $bmp.SetPixel($dx * $Scale + $sx, $dy * $Scale + $sy, $c) }
    }
  }
}
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"wrote $Out  src ${W}x${H} at ($X,$Y) -> $($W*$Scale)x$($H*$Scale)"
