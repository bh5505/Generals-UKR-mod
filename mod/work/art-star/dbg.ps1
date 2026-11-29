$W=512
function GetP($P,$i){ return (255 -shl 24) -bor ([int]$P[$i*4+2] -shl 16) -bor ([int]$P[$i*4+1] -shl 8) -bor [int]$P[$i*4] }
function Dist($a,$b) {
  $ar=($a -shr 16)-band 0xFF; $ag=($a -shr 8)-band 0xFF; $ab=$a-band 0xFF
  $br=($b -shr 16)-band 0xFF; $bg=($b -shr 8)-band 0xFF; $bb=$b-band 0xFF
  return [Math]::Sqrt(($ar-$br)*($ar-$br)+($ag-$bg)*($ag-$bg)+($ab-$bb)*($ab-$bb)) }
$P = New-Object 'byte[]' 16
$P[0]=0x44; $P[1]=0x36; $P[2]=0x2A; $P[3]=255      # BGRA of 2A3644
$v = GetP $P 0
Write-Output ("v = 0x{0:X8}" -f $v)
Write-Output ("R={0} G={1} B={2}" -f (($v-shr 16)-band 0xFF),(($v-shr 8)-band 0xFF),($v-band 0xFF))
Write-Output ("dist(v,v) = {0}" -f (Dist $v $v))
$other = (255 -shl 24) -bor (0x2B -shl 16) -bor (0x37 -shl 8) -bor 0x45
Write-Output ("other = 0x{0:X8}" -f $other)
Write-Output ("dist(v,other) = {0}" -f (Dist $v $other))

# Now mode computation on the real cell
$b=[IO.File]::ReadAllBytes('C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_cb_small.tga')
$W2=512; $H2=512
function Px($x,$y){ $o=18+(($y)*$W2+$x)*4; return (255 -shl 24) -bor ([int]$b[$o+2] -shl 16) -bor ([int]$b[$o+1] -shl 8) -bor [int]$b[$o] }
$cnt=@{}
for($y=65;$y -le 94;$y++){ for($x=205;$x -le 270;$x++){ $v=Px $x $y
  $k=((($v -shr 19) -band 0x1F)*1024) + ((($v -shr 11) -band 0x1F)*32) + (($v -shr 3) -band 0x1F)
  if($cnt.ContainsKey($k)){$cnt[$k]++}else{$cnt[$k]=1} } }
$bk=$null;$bc=-1
foreach($k in $cnt.Keys){ if($cnt[$k] -gt $bc){ $bc=$cnt[$k]; $bk=$k } }
Write-Output ("modal key=$bk count=$bc")
Write-Output ("qR={0} qG={1} qB={2}" -f (((($bk -shr 10) -band 0x1F)*8)+4), (((($bk -shr 5) -band 0x1F)*8)+4), ((($bk -band 0x1F)*8)+4))
