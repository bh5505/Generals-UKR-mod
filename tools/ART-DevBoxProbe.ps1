# ART-DevBoxProbe.ps1 - find the device bbox per cell using a luminance-relative rule
# inside an inset window (the bevel ring is excluded by construction).
param(
  [Parameter(Mandatory=$true)][string]$File,
  [Parameter(Mandatory=$true)][string]$Cells,
  [int]$InsetX = 8, [int]$InsetY = 3
)
$ErrorActionPreference='Stop'
$b=[IO.File]::ReadAllBytes($File)
$W=([int]$b[12] -bor ([int]$b[13] -shl 8)); $H=([int]$b[14] -bor ([int]$b[15] -shl 8))
$off=18+[int]$b[0]; $top=[bool]([int]$b[17] -band 0x20)
function L([int]$x,[int]$y){ $row= if($top){$y}else{$H-1-$y}; $o=$off+($row*$W+$x)*4
  return 0.299*[int]$b[$o+2] + 0.587*[int]$b[$o+1] + 0.114*[int]$b[$o] }
function RGBh([int]$x,[int]$y){ $row= if($top){$y}else{$H-1-$y}; $o=$off+($row*$W+$x)*4
  return ("#{0:X2}{1:X2}{2:X2}" -f [int]$b[$o+2],[int]$b[$o+1],[int]$b[$o]) }
foreach($spec in ($Cells -split ';')){
  $p=$spec -split ':'; $name=$p[0]; $r=($p[1] -split ',')
  $cx0=[int]$r[0]; $cy0=[int]$r[1]; $cx1=[int]$r[2]; $cy1=[int]$r[3]
  $x0=$cx0+$InsetX; $y0=$cy0+$InsetY; $x1=$cx1-$InsetX; $y1=$cy1-$InsetY
  # modal colour (4-bit) and modal luminance over the inset window
  $cnt=@{}
  for($y=$y0;$y -le $y1;$y++){ for($x=$x0;$x -le $x1;$x++){
    $row= if($top){$y}else{$H-1-$y}; $o=$off+($row*$W+$x)*4
    $k=((([int]$b[$o+2]) -shr 4)*256) + ((([int]$b[$o+1]) -shr 4)*16) + (([int]$b[$o]) -shr 4)
    if($cnt.ContainsKey($k)){$cnt[$k]++}else{$cnt[$k]=1} } }
  $bk=$null;$bc=-1; foreach($k in $cnt.Keys){ if($cnt[$k] -gt $bc){$bc=$cnt[$k];$bk=$k} }
  $mR=(([int]([math]::Floor($bk/256)))*16)+8; $mG=(([int](([math]::Floor($bk/16))%16))*16)+8; $mB=(([int]($bk%16))*16)+8
  $mL=0.299*$mR+0.587*$mG+0.114*$mB
  $thr=[Math]::Max($mL+45, $mL*1.9)
  $dx0=$W;$dx1=-1;$dy0=$H;$dy1=-1;$n=0
  for($y=$y0;$y -le $y1;$y++){ for($x=$x0;$x -le $x1;$x++){
    if((L $x $y) -ge $thr){ $n++; if($x -lt $dx0){$dx0=$x}; if($x -gt $dx1){$dx1=$x}; if($y -lt $dy0){$dy0=$y}; if($y -gt $dy1){$dy1=$y} } } }
  "== {0}  modal #{1:X2}{2:X2}{3:X2} lum={4:N0} thr={5:N0}" -f $name,$mR,$mG,$mB,$mL,$thr
  if($n -eq 0){ "   no device pixels"; continue }
  "   bbox ({0},{1})..({2},{3}) = {4}x{5}  n={6}  rel=({7},{8})" -f $dx0,$dy0,$dx1,$dy1,($dx1-$dx0+1),($dy1-$dy0+1),$n,($dx0-$cx0),($dy0-$cy0)
  "   cell centre ({0:N1},{1:N1})  device centre ({2:N1},{3:N1})" -f (($cx0+$cx1)/2.0),(($cy0+$cy1)/2.0),(($dx0+$dx1)/2.0),(($dy0+$dy1)/2.0)
  "   window ({0},{1})..({2},{3})" -f $x0,$y0,$x1,$y1
}
