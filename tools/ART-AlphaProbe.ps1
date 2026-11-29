# ART-AlphaProbe.ps1 - alpha histogram + opaque bbox for rects in a TGA.
param(
  [Parameter(Mandatory=$true)][string]$File,
  [Parameter(Mandatory=$true)][string]$Cells
)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($File)
$W = ([int]$b[12] -bor ([int]$b[13] -shl 8)); $H = ([int]$b[14] -bor ([int]$b[15] -shl 8))
$off = 18 + [int]$b[0]; $top = [bool]([int]$b[17] -band 0x20)
function A([int]$x,[int]$y){ $row= if($top){$y}else{$H-1-$y}; return [int]$b[$off + ($row*$W+$x)*4 + 3] }
"FILE $([System.IO.Path]::GetFileName($File)) ${W}x${H}"
foreach ($spec in ($Cells -split ';')) {
  if (-not $spec.Trim()) { continue }
  $p = $spec -split ':'; $name=$p[0]; $r=($p[1] -split ',')
  $x0=[int]$r[0];$y0=[int]$r[1];$x1=[int]$r[2];$y1=[int]$r[3]
  $zero=0;$mid=0;$full=0;$tot=0
  $ox0=$W;$ox1=-1;$oy0=$H;$oy1=-1
  for($y=$y0;$y -le $y1;$y++){ for($x=$x0;$x -le $x1;$x++){ $a=A $x $y; $tot++
    if($a -eq 0){$zero++} elseif($a -lt 250){$mid++} else{$full++}
    if($a -gt 0){ if($x -lt $ox0){$ox0=$x}; if($x -gt $ox1){$ox1=$x}; if($y -lt $oy0){$oy0=$y}; if($y -gt $oy1){$oy1=$y} } } }
  "  {0,-4} a=0:{1,5:P1}  0<a<250:{2,5:P1}  a=255:{3,5:P1}   opaque bbox ({4},{5})..({6},{7})" -f $name,($zero/[double]$tot),($mid/[double]$tot),($full/[double]$tot),$ox0,$oy0,$ox1,$oy1
}
