$ErrorActionPreference='Stop'
$w = 'C:\Users\libby\Default Project'
. (Join-Path $w 'tools\UiArt.ps1')
. (Join-Path $w 'tools\DdsOps.ps1')

# Reproduce A19-Chrome.ps1's logo emblem call exactly:
#   UTrident $logoImg 70 58 64 (UArgb 52 0 87 183) 'A'
$img = UImg 256 128 0
UTrident $img 70 58 64 (UArgb 255 0 87 183) 'A'
$c=0; for($i=0;$i -lt $img.Px.Length;$i++){ if((($img.Px[$i] -shr 24) -band 0xFF) -gt 128){ $c++ } }
Write-Output "UTrident h=64 at (70,58): $c solid px"

# bbox
$x0=999;$x1=-1;$y0=999;$y1=-1
for($y=0;$y -lt 128;$y++){for($x=0;$x -lt 256;$x++){
  if((($img.Px[$y*256+$x] -shr 24) -band 0xFF) -gt 128){ if($x -lt $x0){$x0=$x};if($x -gt $x1){$x1=$x};if($y -lt $y0){$y0=$y};if($y -gt $y1){$y1=$y} } }}
Write-Output ("bbox x[{0}..{1}] y[{2}..{3}] = {4}x{5}" -f $x0,$x1,$y0,$y1,($x1-$x0+1),($y1-$y0+1))

# ascii
Write-Output ""
for($y=$y0-1;$y -le $y1+1;$y++){
  $s=''
  for($x=$x0-2;$x -le $x1+2;$x++){
    if($x -lt 0 -or $x -ge 256 -or $y -lt 0 -or $y -ge 128){ $s+=' '; continue }
    $a=($img.Px[$y*256+$x] -shr 24) -band 0xFF
    $s += if($a -gt 200){'#'} elseif($a -gt 128){'+'} elseif($a -gt 0){'.'} else {' '}
  }
  Write-Output $s
}
