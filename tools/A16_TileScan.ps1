# A16_TileScan.ps1 - slice a screenshot region on a 60x48 grid and classify each tile.
#
# WHY: every static gate says the science definitions are fine, yet the user sees black tiles.
# The disagreement can only be settled by measuring the drawn pixels. This reports, per grid cell,
# mean luminance / peak / variance so a "flat black well" is numerically distinguishable from
# "dark illustration" and from "chrome".
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [int]$X0=0,[int]$Y0=0,[int]$X1=0,[int]$Y1=0,
  [int]$TileW=60,[int]$TileH=48,
  [int]$PitchX=62,[int]$PitchY=50
)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$bmp=[System.Drawing.Bitmap]::FromFile((Resolve-Path $Path))
if($X1 -le 0){$X1=$bmp.Width-1}
if($Y1 -le 0){$Y1=$bmp.Height-1}
"file : $(Split-Path $Path -Leaf)  $($bmp.Width)x$($bmp.Height)"
"region: x=$X0..$X1  y=$Y0..$Y1   tile ${TileW}x${TileH} pitch ${PitchX}x${PitchY}"
''
'{0,-5} {1,-4} {2,-4} {3,8} {4,8} {5,6} {6,6}  {7}' -f 'idx','x','y','mean','peak','sd','%>90','verdict'
'-'*70
$i=0
for($y=$Y0;$y+$TileH-1 -le $Y1;$y+=$PitchY){
  for($x=$X0;$x+$TileW-1 -le $X1;$x+=$PitchX){
    $s=0.0;$s2=0.0;$n=0;$peak=0;$hi=0
    for($yy=$y;$yy -lt $y+$TileH;$yy++){
      for($xx=$x;$xx -lt $x+$TileW;$xx++){
        $c=$bmp.GetPixel($xx,$yy)
        $l=(0.299*$c.R+0.587*$c.G+0.114*$c.B)
        $s+=$l;$s2+=$l*$l;$n++
        if($l -gt $peak){$peak=$l}
        if($l -gt 90){$hi++}
      }
    }
    if($n -eq 0){continue}
    $mean=$s/$n; $sd=[Math]::Sqrt([Math]::Max(0,$s2/$n-$mean*$mean))
    $v=''
    if($mean -lt 26 -and $sd -lt 10){$v='FLAT BLACK'}
    elseif($peak -lt 60){$v='no ink'}
    elseif($sd -gt 45){$v='illustrated'}
    $i++
    '{0,-5} {1,-4} {2,-4} {3,8} {4,8} {5,6:N0} {6,6}  {7}' -f $i,$x,$y,[int]$mean,[int]$peak,$sd,[int]($hi*100/$n),$v
  }
}
$bmp.Dispose()
