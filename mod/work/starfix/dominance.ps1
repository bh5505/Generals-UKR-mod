$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')

function VarianceAlongRadius($path,$CX,$CY,$r0,$r1,$holeBox,$label){
  $img=ReadTga $path; $IW=$img.W;$IH=$img.H
  Write-Output "===== $label ====="
  Write-Output "  For each ANGLE, how much does the colour vary as radius changes?"
  Write-Output "  (low = colour is a function of angle only = radial fan / flat band)"
  $tot=0.0;$cnt=0
  for($deg=0;$deg -lt 360;$deg+=10){
    $t2=$deg*[math]::PI/180.0
    $rs=@();$gs=@();$bs=@()
    for($r=$r0;$r -le $r1;$r+=1.0){
      $x=[int][math]::Round($CX+$r*[math]::Sin($t2)); $y=[int][math]::Round($CY-$r*[math]::Cos($t2))
      if($x -lt 0 -or $x -ge $IW -or $y -lt 0 -or $y -ge $IH){continue}
      if($x -ge $holeBox[0] -and $x -le $holeBox[1] -and $y -ge $holeBox[2] -and $y -le $holeBox[3]){continue}
      $p=$img.Px[$y*$IW+$x]
      $rs+=,(($p -shr 16)-band 0xFF); $gs+=,(($p -shr 8)-band 0xFF); $bs+=,($p -band 0xFF)
    }
    if($rs.Count -lt 4){continue}
    $mr=($rs|Measure-Object -Average).Average;$mg=($gs|Measure-Object -Average).Average;$mb=($bs|Measure-Object -Average).Average
    $sr=0.0;$sg=0.0;$sb=0.0
    for($i=0;$i -lt $rs.Count;$i++){ $sr+=[math]::Pow($rs[$i]-$mr,2);$sg+=[math]::Pow($gs[$i]-$mg,2);$sb+=[math]::Pow($bs[$i]-$mb,2) }
    $tot += [math]::Sqrt($sr/$rs.Count)+[math]::Sqrt($sg/$gs.Count)+[math]::Sqrt($sb/$bs.Count)
    $cnt++
  }
  if($cnt -gt 0){ Write-Output ("  mean within-angle spread across radius: {0:N2}" -f ($tot/$cnt)) }

  Write-Output "  For each RADIUS, how much does the colour vary as angle changes?"
  $tot2=0.0;$cnt2=0
  for($r=6;$r -le ($r1-2);$r+=3){
    $rs=@();$gs=@();$bs=@()
    for($deg=0;$deg -lt 360;$deg+=3){
      $t2=$deg*[math]::PI/180.0
      $x=[int][math]::Round($CX+$r*[math]::Sin($t2)); $y=[int][math]::Round($CY-$r*[math]::Cos($t2))
      if($x -lt 0 -or $x -ge $IW -or $y -lt 0 -or $y -ge $IH){continue}
      if($x -ge $holeBox[0] -and $x -le $holeBox[1] -and $y -ge $holeBox[2] -and $y -le $holeBox[3]){continue}
      $p=$img.Px[$y*$IW+$x]
      $rs+=,(($p -shr 16)-band 0xFF); $gs+=,(($p -shr 8)-band 0xFF); $bs+=,($p -band 0xFF)
    }
    if($rs.Count -lt 8){continue}
    $mr=($rs|Measure-Object -Average).Average;$mg=($gs|Measure-Object -Average).Average;$mb=($bs|Measure-Object -Average).Average
    $sr=0.0;$sg=0.0;$sb=0.0
    for($i=0;$i -lt $rs.Count;$i++){ $sr+=[math]::Pow($rs[$i]-$mr,2);$sg+=[math]::Pow($gs[$i]-$mg,2);$sb+=[math]::Pow($bs[$i]-$mb,2) }
    $tot2 += [math]::Sqrt($sr/$rs.Count)+[math]::Sqrt($sg/$gs.Count)+[math]::Sqrt($sb/$bs.Count)
    $cnt2++
  }
  if($cnt2 -gt 0){ Write-Output ("  mean within-radius spread across angle: {0:N2}" -f ($tot2/$cnt2)) }
  Write-Output ""
}

VarianceAlongRadius (Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga') 70.0 54.5 6 34 @(44,96,33,74) 'cb_logo 256'
VarianceAlongRadius (Join-Path $ROOT 'mod\work\starfix\ukr_ui_factionpage.orig.tga') 398.5 297.0 20 200 @(244,556,130,470) 'factionpage 1024'
