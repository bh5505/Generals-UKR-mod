# dbg_mask.ps1 - dump the device mask for one cell at the CURRENT inset.
param([string]$Tex,[int]$L,[int]$T,[int]$R,[int]$B,[int]$Inset=3)
$ErrorActionPreference='Stop'
$p=Join-Path 'C:\Users\libby\Default Project\mod\uk\Art\Textures' $Tex
$bytes=[IO.File]::ReadAllBytes($p)
$W=([int]$bytes[12] -bor ([int]$bytes[13] -shl 8)); $H=([int]$bytes[14] -bor ([int]$bytes[15] -shl 8))
$off=18+[int]$bytes[0]; $top=[bool]([int]$bytes[17] -band 0x20)
function IsDev([int]$r,[int]$g,[int]$bb){
  $mx=[Math]::Max($r,[Math]::Max($g,$bb));$mn=[Math]::Min($r,[Math]::Min($g,$bb))
  if($mx -ge 150 -and ($mx-$mn) -le 46){return $true}
  if($r -ge 85 -and $g -ge 62 -and $bb -le 150 -and ($r-$bb) -ge 30 -and $g -ge ($bb-6)){return $true}
  return $false
}
$X0=$L+$Inset;$Y0=$T+$Inset;$CW=$R-$L+1-2*$Inset;$CH=$B-$T+1-2*$Inset
"cell $Tex ($L,$T)-($R,$B) inset=$Inset -> rect ($X0,$Y0) ${CW}x${CH}"
$tot=0
for($y=0;$y -lt $CH;$y++){
  $gy=$Y0+$y; $row=if($top){$gy}else{$H-1-$gy}
  $s=''
  for($x=0;$x -lt $CW;$x++){
    $gx=$X0+$x; $o=$off+($row*$W+$gx)*4
    if(IsDev ([int]$bytes[$o+2]) ([int]$bytes[$o+1]) ([int]$b[$o])){ $s+='X'; $tot++ } else { $s+='.' }
  }
  "{0,3} {1}" -f $gy,$s
}
"device px = $tot"

