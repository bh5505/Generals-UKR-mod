$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
function IsGold($p){ $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
  return (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60)) }

$img = ReadTga (Join-Path $ROOT 'mod\work\starfix\ukr_ui_factionpage.orig.tga')
$IW=$img.W;$IH=$img.H
$CX=398.5; $CY=297.0

Write-Output "=== 1024: radial gold% (star region will distort r<160) ==="
for($rr=10;$rr -le 300;$rr+=15){
  $g=0;$t=0
  for($deg=0;$deg -lt 360;$deg+=2){
    $rad=$deg*[math]::PI/180.0
    $x=[int][math]::Round($CX+$rr*[math]::Sin($rad)); $y=[int][math]::Round($CY-$rr*[math]::Cos($rad))
    if($x -lt 0 -or $x -ge $IW -or $y -lt 0 -or $y -ge $IH){continue}
    $t++; if(IsGold $img.Px[$y*$IW+$x]){$g++}
  }
  if($t -gt 0){ Write-Output ("r={0,3}  {1,5:N1}%  {2}" -f $rr,(100.0*$g/$t),('#'*[int](100.0*$g/$t/2.5))) }
}

Write-Output ""
Write-Output "=== left-right mirror symmetry (about x=398.5), excluding gold ==="
$same=0;$tot=0
for($y=0;$y -lt $IH;$y+=3){
  for($x=200;$x -lt 398;$x+=3){
    $mx = 797-$x
    if($mx -lt 0 -or $mx -ge $IW){continue}
    $a=$img.Px[$y*$IW+$x]; $b=$img.Px[$y*$IW+$mx]
    $ga=IsGold $a; $gb=IsGold $b
    $ra=($a -shr 16)-band 0xFF; $ba=$a-band 0xFF
    $rb=($b -shr 16)-band 0xFF; $bb=$b-band 0xFF
    $da = if($ba -gt $ra+20){'B'} elseif($ra -lt 70){'.'} else {'o'}
    $db = if($bb -gt $rb+20){'B'} elseif($rb -lt 70){'.'} else {'o'}
    $ca = if($ga){'G'}else{$da}
    $cb = if($gb){'G'}else{$db}
    $tot++; if($ca -eq $cb){$same++}
  }
}
Write-Output ("mirror agreement: {0}/{1} = {2:P1}" -f $same,$tot,($same/[double]$tot))
