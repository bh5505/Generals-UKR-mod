# ART-CellAscii.ps1 - ASCII map of luminance-relative device pixels in a cell.
param(
  [Parameter(Mandatory=$true)][string]$File,
  [Parameter(Mandatory=$true)][string]$Rect,
  [int]$InsetX = 6, [int]$InsetY = 2,
  [double]$AbsAdd = 45, [double]$RelMul = 1.9
)
$ErrorActionPreference='Stop'
$b=[IO.File]::ReadAllBytes($File)
$W=([int]$b[12] -bor ([int]$b[13] -shl 8)); $H=([int]$b[14] -bor ([int]$b[15] -shl 8))
$off=18+[int]$b[0]; $top=[bool]([int]$b[17] -band 0x20)
function L([int]$x,[int]$y){ $row= if($top){$y}else{$H-1-$y}; $o=$off+($row*$W+$x)*4
  return 0.299*[int]$b[$o+2] + 0.587*[int]$b[$o+1] + 0.114*[int]$b[$o] }
$r=$Rect -split ','; $cx0=[int]$r[0];$cy0=[int]$r[1];$cx1=[int]$r[2];$cy1=[int]$r[3]
$x0=$cx0+$InsetX; $y0=$cy0+$InsetY; $x1=$cx1-$InsetX; $y1=$cy1-$InsetY
$cnt=@{}
for($y=$y0;$y -le $y1;$y++){ for($x=$x0;$x -le $x1;$x++){
  $row= if($top){$y}else{$H-1-$y}; $o=$off+($row*$W+$x)*4
  $k=((([int]$b[$o+2]) -shr 4)*256) + ((([int]$b[$o+1]) -shr 4)*16) + (([int]$b[$o]) -shr 4)
  if($cnt.ContainsKey($k)){$cnt[$k]++}else{$cnt[$k]=1} } }
$bk=$null;$bc=-1; foreach($k in $cnt.Keys){ if($cnt[$k] -gt $bc){$bc=$cnt[$k];$bk=$k} }
$mR=(([int]([math]::Floor($bk/256)))*16)+8; $mG=(([int](([math]::Floor($bk/16))%16))*16)+8; $mB=(([int]($bk%16))*16)+8
$mL=0.299*$mR+0.587*$mG+0.114*$mB
$thr=[Math]::Max($mL+$AbsAdd, $mL*$RelMul)
"cell ($cx0,$cy0)..($cx1,$cy1) window ($x0,$y0)..($x1,$y1)  modal #{0:X2}{1:X2}{2:X2} lum={3:N0} thr={4:N0}" -f $mR,$mG,$mB,$mL,$thr
$hdr='     '
for($x=$x0;$x -le $x1;$x++){ if(($x-$x0) % 10 -eq 0){ $hdr += [string]([int](($x-$x0)/10)) } else { $hdr += ' ' } }
$hdr
for($y=$y0;$y -le $y1;$y++){
  $line=''
  for($x=$x0;$x -le $x1;$x++){
    $l=L $x $y
    if($l -ge $thr){ $line += '#' } elseif($l -ge $thr-$AbsAdd*0.55){ $line += '+' } else { $line += '.' } }
  ("{0,3}: {1}" -f $y,$line)
}
