$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
function IsGold($p){ $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
  return (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60)) }
function IsBlue($p){ $r=($p -shr 16)-band 0xFF;$b=$p-band 0xFF; return ($b -gt $r+25 -and $b -gt 55) }
function Lum($p){ $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
  return 0.299*$r+0.587*$g+0.114*$b }
function Cls($p){
  if(IsGold $p){return 'G'}
  if(IsBlue $p){return 'B'}
  $l=Lum $p
  if($l -lt 80){return 'd'}   # dark
  return 'o'
}
function Col($path,$xs,$label){
  $img=ReadTga $path; $IW=$img.W
  Write-Output "===== $label : vertical profile at x = $($xs -join ',') ====="
  Write-Output "y   " + 
  $minY=999;$maxY=-1
  for($y=0;$y -lt $img.H;$y++){
    $s = @()
    foreach($x in $xs){ $s += (Cls $img.Px[$y*$IW+$x]) }
    $joined=$s -join ''
    if($joined -match '[GBd]'){ if($y -lt $minY){$minY=$y}; if($y -gt $maxY){$maxY=$y} }
  }
  for($y=[Math]::Max(0,$minY); $y -le [Math]::Min($img.H-1,$maxY); $y++){
    $s = @()
    foreach($x in $xs){ $s += (Cls $img.Px[$y*$IW+$x]) }
    Write-Output ("{0,3} {1}" -f $y,(($s -join '   ')))
  }
  Write-Output ""
}
Col (Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga') @(30,110) 'cb_logo (x=30 and x=110, both inside disc, left/right of shadow)'
Col (Join-Path $ROOT 'mod\work\starfix\ukr_ui_factionpage.orig.tga') @(170,630) 'factionpage (x=170 and x=630)'

