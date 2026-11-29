$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
function IsGold($p){ $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
  return (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60)) }
function IsBlue($p){ $r=($p -shr 16)-band 0xFF;$b=$p-band 0xFF; return ($b -gt $r+25 -and $b -gt 55) }
function Lum($p){ $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
  return 0.299*$r+0.587*$g+0.114*$b }

$img=ReadTga (Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga')
$IW=$img.W
Write-Output "=== ORIGINAL around the device: classification 1char=1px (x 40..100, y 26..88) ==="
Write-Output "  G=gold B=blue .dark(<80) o=mid(80-140) - =other"
$hd=''; for($i=0;$i -lt 61;$i++){ $hd += [string]($i%10) }
Write-Output ("    " + $hd)
for($y=26;$y -le 88;$y++){
  $s=''
  for($x=40;$x -le 100;$x++){
    $p=$img.Px[$y*$IW+$x]
    if(IsGold $p){$s+='G'}
    elseif(IsBlue $p){$s+='B'}
    else { $l=Lum $p; if($l -lt 80){$s+='.'} elseif($l -lt 140){$s+='o'} else {$s+='-'} }
  }
  Write-Output ("{0,3}|{1}" -f $y,$s)
}
