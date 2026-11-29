# cell_hist.ps1 - colour histogram of one rect in a TGA, quantised, with brightness ramp.
param([string]$In,[int]$X0,[int]$Y0,[int]$X1,[int]$Y1)
$ErrorActionPreference='Stop'
$b=[IO.File]::ReadAllBytes($In)
$W=([int]$b[12] -bor ([int]$b[13] -shl 8)); $H=([int]$b[14] -bor ([int]$b[15] -shl 8))
$off=18+[int]$b[0]; $top=[bool]([int]$b[17] -band 0x20)
function Px([int]$x,[int]$y){
  $row = if($top){$y}else{$H-1-$y}
  $o=$off+($row*$W+$x)*4
  @([int]$b[$o+2],[int]$b[$o+1],[int]$b[$o])
}
$h=@{}
for($y=$Y0;$y -le $Y1;$y++){ for($x=$X0;$x -le $X1;$x++){
  $p=Px $x $y
  $k = '#{0:X2}{1:X2}{2:X2}' -f ([int]([Math]::Round($p[0]/16)*16)),([int]([Math]::Round($p[1]/16)*16)),([int]([Math]::Round($p[2]/16)*16))
  if($h.ContainsKey($k)){$h[$k]=$h[$k]+1}else{$h[$k]=1}
}}
"histogram for ($X0,$Y0)-($X1,$Y1)"
$h.GetEnumerator()|Sort-Object Value -Descending|Select-Object -First 12|ForEach-Object{"  {0}  {1,5}" -f $_.Key,$_.Value}
