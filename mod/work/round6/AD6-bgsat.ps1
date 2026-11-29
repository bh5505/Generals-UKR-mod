# AD6-bgsat.ps1 - background saturation per portrait (the 'busy backdrop' tell at 48px)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'
function ReadTgaTopDown([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] -bor ([int]$b[13] -shl 8); $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $bmp = New-Object System.Drawing.Bitmap($w, $h)
  for ($y = 0; $y -lt $h; $y++) { $row = $h - 1 - $y; $off = 18 + ($row * $w * 4)
    for ($x = 0; $x -lt $w; $x++) { $j = $off + ($x * 4)
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb([int]$b[$j+3],[int]$b[$j+2],[int]$b[$j+1],[int]$b[$j])) } }
  return $bmp
}
function Lum($c) { return 0.2126*$c.R + 0.7152*$c.G + 0.0722*$c.B }
function Sat($c) {
  $mx = [Math]::Max([int]$c.R,[Math]::Max([int]$c.G,[int]$c.B))
  $mn = [Math]::Min([int]$c.R,[Math]::Min([int]$c.G,[int]$c.B))
  if ($mx -eq 0) { return 0.0 }
  return ($mx-$mn)/[double]$mx
}
'{0,-26} {1,10} {2,10} {3,10} {4,10}' -f 'file','bgSat','bgLum','faceSat','bgBlueness'
foreach ($f in 'ZelenskyPortrait_192.tga','HromPortrait_192.tga','MelnykPortrait_192.tga') {
  $b = ReadTgaTopDown (Join-Path $root ('mod\uk\Art\Textures\' + $f))
  # background band: outside r=0.80 of the centred ellipse
  $bs=0.0;$bl=0.0;$bb=0.0;$n=0
  for ($y=0;$y -lt 192;$y++){ for ($x=0;$x -lt 192;$x++){
    $dx=($x-96.0)/96.0;$dy=($y-96.0)/96.0;$r=[Math]::Sqrt($dx*$dx+$dy*$dy)
    if ($r -lt 0.86) { continue }
    $c=$b.GetPixel($x,$y); $bs+=(Sat $c); $bl+=(Lum $c); $bb+=([int]$c.B - [int]$c.R); $n++ }}
  # face box
  $fs=0.0;$m=0
  for ($y=20;$y -lt 120;$y++){ for ($x=60;$x -lt 150;$x++){ $fs+=(Sat $b.GetPixel($x,$y)); $m++ }}
  '{0,-26} {1,10:N3} {2,10:N2} {3,10:N3} {4,10:N1}' -f $f, ($bs/$n), ($bl/$n), ($fs/$m), ($bb/$n)
  $b.Dispose()
}
