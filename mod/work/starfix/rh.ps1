$ErrorActionPreference = 'Stop'
$ROOT = 'C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
function IsGold($p) {
  $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p-band 0xFF
  return (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60))
}
$o = ReadTga (Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga')
$IW=$o.W;$IH=$o.H
$CX=70.0; $CY=54.5

# radial histogram of gold coverage (fraction of the circle at radius r that is gold)
Write-Output "r    gold%   (fraction of the circumference at that radius which is gold)"
$prev=0
for ($rr=2; $rr -le 52; $rr++) {
  $g=0;$t=0
  for ($deg=0; $deg -lt 360; $deg++) {
    $rad=$deg*[math]::PI/180.0
    $x=[int][math]::Round($CX+$rr*[math]::Sin($rad)); $y=[int][math]::Round($CY-$rr*[math]::Cos($rad))
    if($x -lt 0 -or $x -ge $IW -or $y -lt 0 -or $y -ge $IH){continue}
    $t++; if(IsGold $o.Px[$y*$IW+$x]){$g++}
  }
  if($t -gt 0){
    $pct = 100.0*$g/$t
    $bar = '#' * [int]($pct/2.5)
    Write-Output ("{0,2}  {1,5:N1}  {2}" -f $rr,$pct,$bar)
  }
}
