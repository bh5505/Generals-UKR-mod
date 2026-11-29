# ART-WhiteStarBox.ps1 - pin the exact box, palette and star geometry of the
# white-star-on-blue badge seen at the right of the Command Bar.
param(
  [Parameter(Mandatory=$true)][string]$File,
  [int]$X0 = 700, [int]$Y0 = 410, [int]$X1 = 800, [int]$Y1 = 470
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$bmp = [System.Drawing.Bitmap]::FromFile((Resolve-Path $File))
$W=$bmp.Width; $H=$bmp.Height
$rect = New-Object System.Drawing.Rectangle 0,0,$W,$H
$d = $bmp.LockBits($rect,[System.Drawing.Imaging.ImageLockMode]::ReadOnly,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$rb = $d.Stride; $buf = New-Object 'byte[]' ($rb*$H)
[System.Runtime.InteropServices.Marshal]::Copy($d.Scan0,$buf,0,$buf.Length)
$bmp.UnlockBits($d); $bmp.Dispose()

function Px([int]$x,[int]$y) { $o=$y*$rb+$x*4; return @([int]$buf[$o+2],[int]$buf[$o+1],[int]$buf[$o]) }
"region ($X0,$Y0)..($X1,$Y1)"
# exact colour histogram in region
$hist=@{}
for($y=$Y0;$y -le $Y1;$y++){ for($x=$X0;$x -le $X1;$x++){ $c=Px $x $y
  $k="{0:X2}{1:X2}{2:X2}" -f $c[0],$c[1],$c[2]
  if($hist.ContainsKey($k)){$hist[$k]++}else{$hist[$k]=1} } }
"top colours:"
$hist.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 12 | ForEach-Object { "  {0,6} #{1}" -f $_.Value,$_.Key }

# locate the badge: a blue field run. blue = b > r+40 and b>90
"blue field pixels bbox:"
$bx0=$W;$bx1=-1;$by0=$H;$by1=-1;$n=0
for($y=$Y0;$y -le $Y1;$y++){ for($x=$X0;$x -le $X1;$x++){ $c=Px $x $y
  if (($c[2]-$c[0]) -gt 45 -and $c[2] -gt 80) { $n++; if($x -lt $bx0){$bx0=$x}; if($x -gt $bx1){$bx1=$x}; if($y -lt $by0){$by0=$y}; if($y -gt $by1){$by1=$y} } } }
"  $n px  bbox ($bx0,$by0)..($bx1,$by1) = $($bx1-$bx0+1)x$($by1-$by0+1)"

# white pixels (the star) bbox
$wx0=$W;$wx1=-1;$wy0=$H;$wy1=-1;$wn=0
for($y=$Y0;$y -le $Y1;$y++){ for($x=$X0;$x -le $X1;$x++){ $c=Px $x $y
  if ($c[0] -ge 200 -and $c[1] -ge 200 -and $c[2] -ge 200) { $wn++; if($x -lt $wx0){$wx0=$x}; if($x -gt $wx1){$wx1=$x}; if($y -lt $wy0){$wy0=$y}; if($y -gt $wy1){$wy1=$y} } } }
"  WHITE $wn px  bbox ($wx0,$wy0)..($wx1,$wy1) = $($wx1-$wx0+1)x$($wy1-$wy0+1)"

# per-row white width profile across the star -> distinguishes 5-point star
"white width per row (relative to white top):"
for($y=$wy0;$y -le $wy1;$y++){
  $c0=-1;$c1=-1
  for($x=$wx0;$x -le $wx1;$x++){ $c=Px $x $y; if($c[0] -ge 200 -and $c[1] -ge 200 -and $c[2] -ge 200){ if($c0 -lt 0){$c0=$x}; $c1=$x } }
  $w = if($c0 -ge 0){$c1-$c0+1}else{0}
  "  y={0} x {1}..{2}  w={3}" -f $y,$c0,$c1,$w
}
