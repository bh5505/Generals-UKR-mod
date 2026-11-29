# probe_logo_body.ps1 - why does the census miss the star in ukr_cb_logo.tga?
$ErrorActionPreference='Stop'
$p='C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_cb_logo.tga'
$bytes=[IO.File]::ReadAllBytes($p)
$W=([int]$bytes[12] -bor ([int]$bytes[13] -shl 8)); $H=([int]$bytes[14] -bor ([int]$bytes[15] -shl 8))
$off=18+[int]$bytes[0]; $top=[bool]([int]$bytes[17] -band 0x20)
function IsDev([int]$r,[int]$g,[int]$b2){
  $mx=[Math]::Max($r,[Math]::Max($g,$b2));$mn=[Math]::Min($r,[Math]::Min($g,$b2))
  if($mx -ge 150 -and ($mx-$mn) -le 46){return $true}
  if($r -ge 85 -and $g -ge 62 -and $b2 -le 150 -and ($r-$b2) -ge 30 -and $g -ge ($b2-6)){return $true}
  return $false
}
"$W x $H  desc=0x{0:X2}" -f [int]$bytes[17]
# cell 1,1 - 140,110 inset 3
$X0=4;$Y0=4;$CW=137;$CH=107
$tot=0
$rows=@()
for($y=0;$y -lt $CH;$y+=2){
  $gy=$Y0+$y; $row=if($top){$gy}else{$H-1-$gy}
  $s=''
  for($x=0;$x -lt $CW;$x+=2){
    $gx=$X0+$x; $o=$off+($row*$W+$gx)*4
    if(IsDev ([int]$bytes[$o+2]) ([int]$bytes[$o+1]) ([int]$bytes[$o])){ $s+='X' } else { $s+='.' }
  }
  $rows+=$s
}
$rows | ForEach-Object { $_ }
# count device px
for($y=0;$y -lt $CH;$y++){ $gy=$Y0+$y; $row=if($top){$gy}else{$H-1-$gy}
  for($x=0;$x -lt $CW;$x++){ $gx=$X0+$x; $o=$off+($row*$W+$gx)*4
    if(IsDev ([int]$bytes[$o+2]) ([int]$bytes[$o+1]) ([int]$bytes[$o])){ $tot++ } } }
"device px total = $tot"
