$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
function IsGold($p){ $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
  return (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60)) }
function IsBlue($p){ $r=($p -shr 16)-band 0xFF;$b=$p-band 0xFF; return ($b -gt $r+25 -and $b -gt 55) }

function RowProfile($path,$X0,$X1,$Y0,$Y1,$label){
  $img=ReadTga $path; $IW=$img.W
  Write-Output "===== $label : row composition INSIDE x=$X0..$X1 (left/right of the device) ====="
  Write-Output "y   : gold%  blue%  dark%   dominant"
  for($y=$Y0;$y -le $Y1;$y+=3){
    $g=0;$b=0;$d=0;$o=0;$t=0
    for($x=$X0;$x -le $X1;$x++){
      $p=$img.Px[$y*$IW+$x]; $t++
      if(IsGold $p){$g++}
      elseif(IsBlue $p){$b++}
      else { $r=($p -shr 16)-band 0xFF;$gg=($p -shr 8)-band 0xFF;$bb=$p-band 0xFF
             $lum=0.299*$r+0.587*$gg+0.114*$bb
             if($lum -lt 78){$d++}else{$o++} }
    }
    $dom = if($g -ge $b -and $g -ge $d){'GOLD'} elseif($b -ge $d){'BLUE'} else {'dark'}
    Write-Output ("{0,4}: {1,4:N0}% {2,4:N0}% {3,4:N0}%   {4}" -f $y,(100.0*$g/$t),(100.0*$b/$t),(100.0*$d/$t),$dom)
  }
  Write-Output ""
}
# 256: device spans x 46..94. sample left (25..44) and right (96..115) — inside the disc, outside the device
RowProfile (Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga') 25 44 26 88 'cb_logo LEFT of device'
RowProfile (Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga') 96 115 26 88 'cb_logo RIGHT of device'
# 1024: device x 252..546. left 150..248, right 550..648
RowProfile (Join-Path $ROOT 'mod\work\starfix\ukr_ui_factionpage.orig.tga') 150 248 150 460 'factionpage LEFT'
RowProfile (Join-Path $ROOT 'mod\work\starfix\ukr_ui_factionpage.orig.tga') 550 648 150 460 'factionpage RIGHT'
