$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')

$origP = Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga'
$newP  = Join-Path $ROOT 'mod\work\starfix\t56\ukr_cb_logo.orig.tga'
$o = ReadTga $origP; $n = ReadTga $newP
$IW=$o.W

function IsDark($p){ $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
  return ((0.299*$r+0.587*$g+0.114*$b) -lt 80) }
function IsGoldP($p){ $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
  return (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60)) }

$CX=70.0;$CY=55.43;$REC=34.0
$newGlyph=New-Object 'bool[]' ($IW*$o.H)
for($i=0;$i -lt $newGlyph.Length;$i++){ if((IsGoldP $n.Px[$i]) -and -not (IsGoldP $o.Px[$i])){ $newGlyph[$i]=$true } }

Write-Output "=== dark residue map (<80 lum, >2px from new glyph gold) 1char=1px x38..104 y24..90 ==="
$hd=''; for($i=0;$i -lt 67;$i++){ $hd += [string]($i%10) }
Write-Output ("    " + $hd)
for($y=24;$y -le 90;$y++){
  $s=''
  for($x=38;$x -le 104;$x++){
    $i=$y*$IW+$x
    $d=[math]::Sqrt([math]::Pow($x-$CX,2)+[math]::Pow($y-$CY,2))
    if($d -gt $REC){ $s+=' '; continue }
    if(-not (IsDark $n.Px[$i])){ $s+= if(IsGoldP $n.Px[$i]){'G'}else{'.'}; continue }
    $near=$false
    for($dy=-2;$dy -le 2 -and -not $near;$dy++){ for($dx=-2;$dx -le 2;$dx++){
      $xx=$x+$dx;$yy=$y+$dy
      if($xx -lt 0 -or $xx -ge $IW -or $yy -lt 0 -or $yy -ge $o.H){continue}
      if($newGlyph[$yy*$IW+$xx]){$near=$true;break} }}
    $s += if($near){'r'}else{'X'}
  }
  Write-Output ("{0,3}|{1}" -f $y,$s)
}
