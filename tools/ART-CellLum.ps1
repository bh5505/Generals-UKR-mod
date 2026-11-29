# ART-CellLum.ps1 - luminance histogram + modal colour of a cell's inset region.
param(
  [Parameter(Mandatory=$true)][string]$File,
  [Parameter(Mandatory=$true)][string]$Cells,
  [int]$Inset = 6
)
$ErrorActionPreference = 'Stop'
$b=[IO.File]::ReadAllBytes($File)
$W=([int]$b[12] -bor ([int]$b[13] -shl 8)); $H=([int]$b[14] -bor ([int]$b[15] -shl 8))
$off=18+[int]$b[0]; $top=[bool]([int]$b[17] -band 0x20)
function RGB([int]$x,[int]$y){ $row= if($top){$y}else{$H-1-$y}; $o=$off+($row*$W+$x)*4
  return ,@([int]$b[$o+2],[int]$b[$o+1],[int]$b[$o]) }
foreach($spec in ($Cells -split ';')){
  if(-not $spec.Trim()){continue}
  $p=$spec -split ':'; $name=$p[0]; $r=($p[1] -split ',')
  $x0=[int]$r[0]+$Inset; $y0=[int]$r[1]+$Inset; $x1=[int]$r[2]-$Inset; $y1=[int]$r[3]-$Inset
  $hist=New-Object 'int[]' 26   # 0..255 in steps of 10
  $cnt=@{}
  $n=0
  for($y=$y0;$y -le $y1;$y++){ for($x=$x0;$x -le $x1;$x++){
    $c=RGB $x $y; $l=0.299*$c[0]+0.587*$c[1]+0.114*$c[2]; $n++
    $hist[[Math]::Min(25,[int]($l/10))]++
    $k=(([int]$c[0] -shr 4)*256) + (([int]$c[1] -shr 4)*16) + ([int]$c[2] -shr 4)
    if($cnt.ContainsKey($k)){$cnt[$k]++}else{$cnt[$k]=1} } }
  $bk=$null;$bc=-1
  foreach($k in $cnt.Keys){ if($cnt[$k] -gt $bc){ $bc=$cnt[$k]; $bk=$k } }
  $mR=(([int]([math]::Floor($bk/256)))*16)+8
  $mG=(([int](([math]::Floor($bk/16))%16))*16)+8
  $mB=(([int]($bk%16))*16)+8
  "== $name  inset region ($x0,$y0)..($x1,$y1) ${n}px"
  "   modal #{0:X2}{1:X2}{2:X2}  count={3} ({4:P1})" -f $mR,$mG,$mB,$bc,($bc/[double]$n)
  $line=''
  for($k=0;$k -lt 26;$k++){ if($hist[$k] -gt 0){ $line += ("{0}:{1} " -f ($k*10),$hist[$k]) } }
  "   lum hist: $line"
}
