$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
$o = ReadTga (Join-Path $ROOT 'mod\work\starfix\ukr_ui_factionpage.orig.tga')
$n = ReadTga (Join-Path $ROOT 'mod\work\starfix\fp\ukr_ui_factionpage.orig.tga')
$IW=$o.W

# For each row, mean RGB of the ORIGINAL clean field at x=180..240 (left of hole)
# vs the FILLED region x=300..500. If row interpolation is right they should match.
Write-Output "y   | origleft mean      | new(filled) mean    | delta"
$bad=0
for($y=370;$y -le 470;$y+=2){
  $r1=0;$g1=0;$b1=0;$n1=0
  for($x=180;$x -le 240;$x++){ $p=$o.Px[$y*$IW+$x]; $r1+=(($p -shr 16)-band 0xFF);$g1+=(($p -shr 8)-band 0xFF);$b1+=($p-band 0xFF);$n1++ }
  $r2=0;$g2=0;$b2=0;$n2=0
  for($x=320;$x -le 480;$x++){ $p=$n.Px[$y*$IW+$x]; $r2+=(($p -shr 16)-band 0xFF);$g2+=(($p -shr 8)-band 0xFF);$b2+=($p-band 0xFF);$n2++ }
  $or=[int]($r1/$n1);$og=[int]($g1/$n1);$ob=[int]($b1/$n1)
  $nr=[int]($r2/$n2);$ng=[int]($g2/$n2);$nb=[int]($b2/$n2)
  $d=[math]::Abs($or-$nr)+[math]::Abs($og-$ng)+[math]::Abs($ob-$nb)
  if($d -gt 24){ $bad++ }
  Write-Output ("{0,3} | #{1:X2}{2:X2}{3:X2}          | #{4:X2}{5:X2}{6:X2}          | {7}" -f $y,$or,$og,$ob,$nr,$ng,$nb,$d)
}
Write-Output ""
Write-Output "rows where filled region differs from clean field by >24: $bad"
