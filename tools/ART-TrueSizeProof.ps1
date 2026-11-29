# ART-TrueSizeProof.ps1 - show a cell at exactly the size it is drawn on screen, then magnify
# with NEAREST NEIGHBOUR so the viewer sees the real pixels, not a resampled guess.
param(
  [Parameter(Mandatory=$true)][string]$File,
  [Parameter(Mandatory=$true)][string]$Rect,
  [string]$Out = 'C:\Users\libby\Default Project\mod\work\art-star\truesize.png',
  [int]$Zoom = 10,
  [switch]$FakeBar
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$b=[IO.File]::ReadAllBytes($File)
$W=([int]$b[12] -bor ([int]$b[13] -shl 8)); $H=([int]$b[14] -bor ([int]$b[15] -shl 8))
$off=18+[int]$b[0]; $top=[bool]([int]$b[17] -band 0x20)
$r=$Rect -split ','; $x0=[int]$r[0];$y0=[int]$r[1];$x1=[int]$r[2];$y1=[int]$r[3]
$cw=$x1-$x0+1; $ch=$y1-$y0+1
# destination: 1:1 strip on top, magnified strip below
$pad=6
$dw = $cw + 2*$pad
$dh = $ch + 2*$pad + $ch*2 + $pad
$bmp = New-Object System.Drawing.Bitmap $dw, $dh
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255,18,20,24))
function Px([int]$x,[int]$y){ $row= if($top){$y}else{$H-1-$y}; $o=$off+($row*$W+$x)*4
  return ,@([int]$b[$o+2],[int]$b[$o+1],[int]$b[$o]) }
# 1:1 copy
for($y=0;$y -lt $ch;$y++){ for($x=0;$x -lt $cw;$x++){ $c=Px ($x0+$x) ($y0+$y)
  $bmp.SetPixel($pad+$x,$pad+$y,[System.Drawing.Color]::FromArgb(255,$c[0],$c[1],$c[2])) } }
# fake command-bar context: a very dark strip behind, 1:1, so the logo's weight can be judged
if($FakeBar){
  for($y=0;$y -lt $ch;$y++){ for($x=0;$x -lt $cw;$x++){
    for($zy=0;$zy -lt 2;$zy++){ for($zx=0;$zx -lt 2;$zx++){
      $c=Px ($x0+$x) ($y0+$y)
      $bmp.SetPixel($pad+$x*2+$zx, $pad+$ch*2+$pad+$y*2+$zy, [System.Drawing.Color]::FromArgb(255,$c[0],$c[1],$c[2])) } } } }
}
$g.Dispose()
$bmp.Save($Out,[System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Output ("{0} -> {1}  cell 1:1 = {2}x{3} px, canvas {4}x{5}" -f (Split-Path $File -Leaf),$Out,$cw,$ch,$dw,$dh)
