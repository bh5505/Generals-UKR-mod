$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')

function TestSym([string]$path, [double]$CX, [double]$CY, [double]$Rmax, [double]$angle, [string]$label){
  $img = ReadTga $path
  $IW=$img.W;$IH=$img.H
  $same=0;$tot=0;$near=0
  for($rr=6.0; $rr -le $Rmax; $rr+=1.5){
    for($deg=0;$deg -lt 360;$deg+=3){
      $t1=$deg*[math]::PI/180.0
      $t2=$t1+$angle*[math]::PI/180.0
      $x1=[int][math]::Round($CX+$rr*[math]::Sin($t1)); $y1=[int][math]::Round($CY-$rr*[math]::Cos($t1))
      $x2=[int][math]::Round($CX+$rr*[math]::Sin($t2)); $y2=[int][math]::Round($CY-$rr*[math]::Cos($t2))
      if($x1 -lt 0 -or $x1 -ge $IW -or $y1 -lt 0 -or $y1 -ge $IH){continue}
      if($x2 -lt 0 -or $x2 -ge $IW -or $y2 -lt 0 -or $y2 -ge $IH){continue}
      $p1=$img.Px[$y1*$IW+$x1]; $p2=$img.Px[$y2*$IW+$x2]
      $a1=($p1 -shr 24)-band 0xFF; $a2=($p2 -shr 24)-band 0xFF
      $r1=($p1 -shr 16)-band 0xFF; $g1=($p1 -shr 8)-band 0xFF; $b1=$p1-band 0xFF
      $r2=($p2 -shr 16)-band 0xFF; $g2=($p2 -shr 8)-band 0xFF; $b2=$p2-band 0xFF
      $d=[math]::Sqrt([math]::Pow($r1-$r2,2)+[math]::Pow($g1-$g2,2)+[math]::Pow($b1-$b2,2))
      $tot++
      if($d -lt 24){ $near++ }
      if($d -lt 10){ $same++ }
    }
  }
  if($tot -gt 0){
    Write-Output ("{0,-34} rot {1,4}deg : exact {2,5:P1}   close {3,5:P1}" -f $label,$angle,($same/[double]$tot),($near/[double]$tot))
  }
}

Write-Output "=== 256 cb_logo (centre 70,54.5) - NOTE: star occludes r<26 ==="
foreach($a in 0,36,45,60,72,90,120,144,180){
  TestSym (Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga') 70.0 54.5 26.0 $a 'cb_logo'
}
Write-Output ""
Write-Output "=== 1024 factionpage (centre 398.5,297) - star occludes r<152 ==="
foreach($a in 0,36,45,60,72,90,120,144,180){
  TestSym (Join-Path $ROOT 'mod\work\starfix\ukr_ui_factionpage.orig.tga') 398.5 297.0 152.0 $a 'factionpage'
}
