# ART-CellMap.ps1 - coarse colour-class map + per-row margin colours for one cell rect.
param(
  [Parameter(Mandatory=$true)][string]$File,
  [Parameter(Mandatory=$true)][string]$Rect,   # x0,y0,x1,y1
  [int]$Step = 2
)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($File)
$W = ([int]$b[12] -bor ([int]$b[13] -shl 8)); $H = ([int]$b[14] -bor ([int]$b[15] -shl 8))
$off = 18 + [int]$b[0]; $top = [bool]([int]$b[17] -band 0x20)
function RGBA([int]$x,[int]$y){ $row= if($top){$y}else{$H-1-$y}; $o=$off+($row*$W+$x)*4
  return ,@([int]$b[$o+2],[int]$b[$o+1],[int]$b[$o],[int]$b[$o+3]) }
$r = $Rect -split ',';$x0=[int]$r[0];$y0=[int]$r[1];$x1=[int]$r[2];$y1=[int]$r[3]
"cell ($x0,$y0)..($x1,$y1) = $($x1-$x0+1)x$($y1-$y0+1)  step=$Step"
"row | left-margin | centre | right-margin  (hex at x0+3, cx, x1-3)"
for($y=$y0;$y -le $y1;$y++){
  $cx=[int](($x0+$x1)/2)
  $a=RGBA ($x0+3) $y; $c=RGBA $cx $y; $d=RGBA ($x1-3) $y
  " {0,3} | #{1:X2}{2:X2}{3:X2}  | #{4:X2}{5:X2}{6:X2}  | #{7:X2}{8:X2}{9:X2}" -f $y,$a[0],$a[1],$a[2],$c[0],$c[1],$c[2],$d[0],$d[1],$d[2]
}
