$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
function IsGold($p){ $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
  return (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60)) }
function IsBlue($p){ $r=($p -shr 16)-band 0xFF;$b=$p-band 0xFF; return ($b -gt $r+25 -and $b -gt 55) }
function Lum($p){ $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF; return 0.299*$r+0.587*$g+0.114*$b }

# Was the pre-Grok page's big gold blob an ellipsoid page decoration, or is it the star?
$img = ReadTga (Join-Path $ROOT 'mod\work\art\backup-before-grok\ukr_ui_factionpage.tga')
$IW=$img.W
Write-Output "=== pre-Grok page: centre region x 250..560, y 120..420, 1 char = 10x10 ==="
for($y=120;$y -le 420;$y+=10){
  $s=''
  for($x=250;$x -le 560;$x+=10){
    $p=$img.Px[$y*$IW+$x]
    if(IsGold $p){$s+='G'} elseif(IsBlue $p){$s+='B'} else { $l=Lum $p; if($l -lt 70){$s+='.'} elseif($l -lt 130){$s+='o'} else {$s+='-'} }
  }
  Write-Output ("{0,4}|{1}" -f $y,$s)
}
