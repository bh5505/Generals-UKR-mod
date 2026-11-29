# dbg_cells.ps1 - dump connected components + their harmonic verdict for a rect region.
param([int]$X0,[int]$Y0,[int]$X1,[int]$Y1,[string]$Label)
$ErrorActionPreference='Stop'
$p='C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_cb_small.tga'
$b=[IO.File]::ReadAllBytes($p)
$W=([int]$b[12] -bor ([int]$b[13] -shl 8)); $H=([int]$b[14] -bor ([int]$b[15] -shl 8))
$off=18+[int]$b[0]; $top=[bool]([int]$b[17] -band 0x20)
function PxRgb([int]$x,[int]$y){
  $row=if($top){$y}else{$H-1-$y}
  $o=$off+($row*$W+$x)*4
  @([int]$b[$o+2],[int]$b[$o+1],[int]$b[$o])
}
"=== $Label ($X0,$Y0)-($X1,$Y1) ==="
# histogram of the rect by broad class
$bright=0;$gold=0;$plate=0;$black=0;$other=0
for($y=$Y0;$y -le $Y1;$y++){ for($x=$X0;$x -le $X1;$x++){
  $c=PxRgb $x $y; $r=$c[0];$g=$c[1];$bb=$c[2]
  $mx=[Math]::Max($r,[Math]::Max($g,$bb));$mn=[Math]::Min($r,[Math]::Min($g,$bb))
  if($mx -lt 30){$black++}
  elseif(($mx-$mn) -le 46 -and $mx -ge 145){$bright++}
  elseif($r -ge 105 -and $g -ge 78 -and $bb -le 145 -and ($r-$bb) -ge 38){$gold++}
  elseif($bb -ge $r -and $mx -ge 45 -and $mx -le 145){$plate++}
  else{$other++}
}}
"class counts: bright=$bright gold=$gold plate=$plate black=$black other=$other"
"--- distinct quantised colours /16, top 10 ---"
$q=@{}
for($y=$Y0;$y -le $Y1;$y++){ for($x=$X0;$x -le $X1;$x++){
  $c=PxRgb $x $y
  $k='#{0:X2}{1:X2}{2:X2}' -f ([int]([Math]::Round($c[0]/16)*16)),([int]([Math]::Round($c[1]/16)*16)),([int]([Math]::Round($c[2]/16)*16))
  if($q.ContainsKey($k)){$q[$k]=$q[$k]+1}else{$q[$k]=1}
}}
$q.GetEnumerator()|Sort-Object Value -Descending|Select-Object -First 10|ForEach-Object{"   {0}  {1,4}" -f $_.Key,$_.Value}
