# dbg_general_cell.ps1 - why does UkrCB_General (gold star, dark bezel) fail k=5?
$ErrorActionPreference='Stop'
$p='C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_cb_small.tga'
$b=[IO.File]::ReadAllBytes($p)
$W=([int]$b[12] -bor ([int]$b[13] -shl 8)); $H=([int]$b[14] -bor ([int]$b[15] -shl 8))
$off=18+[int]$b[0]; $top=[bool]([int]$b[17] -band 0x20)

function IsDev([int]$r,[int]$g,[int]$bb){
  $mx=[Math]::Max($r,[Math]::Max($g,$bb));$mn=[Math]::Min($r,[Math]::Min($g,$bb))
  if($mx -ge 150 -and ($mx-$mn) -le 46){return $true}
  if($r -ge 105 -and $g -ge 78 -and $bb -le 145 -and ($r-$bb) -ge 38 -and $g -ge ($bb-6)){return $true}
  return $false
}
# rect = cell inset by 7
$X0=137+7; $Y0=65+7; $CW=66-14; $CH=30-14
"cell inset rect: ($X0,$Y0) ${CW}x${CH}"
$rows=New-Object System.Collections.ArrayList
for($y=0;$y -lt $CH;$y++){
  $gy=$Y0+$y; $row=if($top){$gy}else{$H-1-$gy}
  $s=''; $n=0
  for($x=0;$x -lt $CW;$x++){
    $gx=$X0+$x; $o=$off+($row*$W+$gx)*4
    $r=[int]$b[$o+2];$g=[int]$b[$o+1];$bb=[int]$b[$o]
    if(IsDev $r $g $bb){ $s+='X'; $n++ } else { $s+='.' }
  }
  [void]$rows.Add($s)
  "{0,3} {1}  ({2})" -f $gy,$s,$n
}
