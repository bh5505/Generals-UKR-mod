$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
$img = ReadTga (Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga')
$IW=$img.W;$IH=$img.H
$CX=70.0;$CY=54.5

# For each radius, collect colours at all angles that are OUTSIDE the star hole,
# and report the spread. Low spread => radially symmetric => radial fill is exact.
function IsGold($p){ $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
  return (($r -gt 110) -and ($g -gt 80) -and ($b -lt 150) -and (($r-$b) -gt 50)) }

# star bbox 46..94 x 35..72 -- exclude a generous box from the angle sampling
Write-Output "r    n   mean RGB        stddev(R,G,B)   "
for($r=4;$r -le 34;$r+=2){
  $rs=@();$gs=@();$bs=@()
  for($deg=0;$deg -lt 360;$deg+=2){
    $t2=$deg*[math]::PI/180.0
    $x=[int][math]::Round($CX+$r*[math]::Sin($t2)); $y=[int][math]::Round($CY-$r*[math]::Cos($t2))
    if($x -lt 0 -or $x -ge $IW -or $y -lt 0 -or $y -ge $IH){continue}
    if($x -ge 44 -and $x -le 96 -and $y -ge 33 -and $y -le 74){continue}   # skip the device box
    $p=$img.Px[$y*$IW+$x]
    $rs+=,(($p -shr 16)-band 0xFF); $gs+=,(($p -shr 8)-band 0xFF); $bs+=,($p -band 0xFF)
  }
  if($rs.Count -lt 6){ Write-Output ("r={0,2}  (too few samples)" -f $r); continue }
  $mr=($rs|Measure-Object -Average).Average; $mg=($gs|Measure-Object -Average).Average; $mb=($bs|Measure-Object -Average).Average
  $sr=0.0;$sg=0.0;$sb=0.0
  for($i=0;$i -lt $rs.Count;$i++){ $sr+=[math]::Pow($rs[$i]-$mr,2); $sg+=[math]::Pow($gs[$i]-$mg,2); $sb+=[math]::Pow($bs[$i]-$mb,2) }
  $sr=[math]::Sqrt($sr/$rs.Count); $sg=[math]::Sqrt($sg/$gs.Count); $sb=[math]::Sqrt($sb/$bs.Count)
  Write-Output ("{0,2}  {1,3}  #{2:X2}{3:X2}{4:X2}   {5:N1},{6:N1},{7:N1}" -f $r,$rs.Count,[int]$mr,[int]$mg,[int]$mb,$sr,$sg,$sb)
}
