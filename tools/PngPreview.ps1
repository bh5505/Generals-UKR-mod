param([string]$Tga, [string]$Png)
Add-Type -AssemblyName System.Drawing
. 'C:\Users\libby\Default Project\tools\DdsOps.ps1'
$r = ReadTga $Tga
$bmp = New-Object System.Drawing.Bitmap($r.W, $r.H)
for ($y = 0; $y -lt $r.H; $y++) {
  for ($x = 0; $x -lt $r.W; $x++) {
    $c = $r.Px[$y * $r.W + $x]
    $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(($c -shr 24) -band 0xFF, ($c -shr 16) -band 0xFF, ($c -shr 8) -band 0xFF, $c -band 0xFF))
  }
}
$bmp.Save($Png, [System.Drawing.Imaging.ImageFormat]::Png)
"saved $Png"
