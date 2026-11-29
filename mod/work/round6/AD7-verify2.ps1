# AD7-verify2.ps1 - post-build verification of the Zelenskyy rebuild.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'

function ReadTgaTop([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w=[int]$b[12] -bor ([int]$b[13] -shl 8); $h=[int]$b[14] -bor ([int]$b[15] -shl 8)
  $div=[int]([int]$b[16]/8); $top=[bool](([int]$b[17]) -band 0x20); $off=18
  if($b[0] -ne 0){$off += [int]$b[0]}
  $rgb=New-Object byte[] ($w*$h*3); $alp=New-Object byte[] ($w*$h)
  for($y=0;$y -lt $h;$y++){ $sy= if($top){$y}else{$h-1-$y}
    $srow=$off+$sy*$w*$div; $drow=$y*$w*3
    for($x=0;$x -lt $w;$x++){ $i=$srow+$x*$div
      $rgb[$drow+$x*3]=$b[$i+2]; $rgb[$drow+$x*3+1]=$b[$i+1]; $rgb[$drow+$x*3+2]=$b[$i]
      $alp[$y*$w+$x]= if($div -eq 4){$b[$i+3]}else{255} } }
  return [pscustomobject]@{W=$w;H=$h;RGB=$rgb;A=$alp;Type=$b[2];Bpp=$b[16];Desc=$b[17]}
}
$LR = { param($t,$x,$y) $i=($y*$t.W+$x)*3; 0.2126*$t.RGB[$i]+0.7152*$t.RGB[$i+1]+0.0722*$t.RGB[$i+2] }

function Corners($t,$size,$patch){
  $xs=@(0,($size-$patch),0,($size-$patch)); $ys=@(0,0,($size-$patch),($size-$patch))
  $tot=0.0
  for($k=0;$k -lt 4;$k++){ $s=0.0;$n=0
    for($y=$ys[$k];$y -lt ($ys[$k]+$patch);$y++){ for($x=$xs[$k];$x -lt ($xs[$k]+$patch);$x++){ $s += (& $LR $t $x $y); $n++ } }
    $tot += ($s/$n) }
  return $tot/4.0
}
function Annulus($t,$size){
  $cx=$size/2.0;$cy=$size/2.0;$s=0.0;$n=0
  for($y=0;$y -lt $size;$y++){ for($x=0;$x -lt $size;$x++){
    $dx=($x-$cx)/$cx; $dy=($y-$cy)/$cy; $r=[Math]::Sqrt($dx*$dx+$dy*$dy)
    if($r -ge 0.75 -and $r -le 0.98){ $s += (& $LR $t $x $y); $n++ } } }
  return $s/$n
}
function Stat($t,$label){
  $set=New-Object 'System.Collections.Generic.HashSet[int]'
  for($y=0;$y -lt $t.H;$y++){ for($x=0;$x -lt $t.W;$x++){ $i=($y*$t.W+$x)*3; [void]$set.Add(($t.RGB[$i] -shl 16) -bor ($t.RGB[$i+1] -shl 8) -bor $t.RGB[$i+2]) } }
  $a0=0; for($i=0;$i -lt $t.A.Length;$i++){ if($t.A[$i] -eq 0){$a0++} }
  '{0,-34} {1,3}x{2,-3} type={3} bpp={4} desc=0x{5:X2} cols={6,6} alpha0={7}' -f $label,$t.W,$t.H,$t.Type,$t.Bpp,$t.Desc,$set.Count,$a0
  if($t.W -eq 192 -or $t.W -eq 256) {
    '   corners={0,6:N2}   annulus={1,6:N2}' -f (Corners $t 192 16), (Annulus $t 192)
  } else {
    '   corners={0,6:N2}' -f (Corners $t 48 6)
  }
}

'=== THE THREE ZELENSKYY FILES AS WRITTEN ==='
$z192 = ReadTgaTop (Join-Path $root 'mod\uk\Art\Textures\ZelenskyPortrait_192.tga')
$z48  = ReadTgaTop (Join-Path $root 'mod\uk\Art\Textures\ZelenskyPortrait_48.tga')
$z48n = ReadTgaTop (Join-Path $root 'mod\uk\Art\Textures\ZelenskyPortrait.tga')
Stat $z192 'ZelenskyPortrait_192.tga'
Stat $z48  'ZelenskyPortrait_48.tga'
Stat $z48n 'ZelenskyPortrait.tga (native)'
''
'=== THE SET IT NOW SITS IN (unchanged renders) ==='
foreach($n in @('HromPortrait_192','MelnykPortrait_192')){
  Stat (ReadTgaTop (Join-Path $root "mod\uk\Art\Textures\$n.tga")) ($n + '.tga') }
foreach($n in @('HromPortrait_48','MelnykPortrait_48')){
  Stat (ReadTgaTop (Join-Path $root "mod\uk\Art\Textures\$n.tga")) ($n + '.tga') }

''
'=== PROVENANCE: is the new 192 the PHOTO, or the AI render? ==='
$ph = New-Object System.Drawing.Bitmap((Join-Path $root 'mod\work\portraits\prev_zel_192.png'))
$gen = New-Object System.Drawing.Bitmap((Join-Path $root 'mod\work\round6\out\zelenskyy.png'))
function BmpLum($bmp,$x,$y){ $c=$bmp.GetPixel($x,$y); return 0.2126*$c.R+0.7152*$c.G+0.0722*$c.B }
# structure fingerprints (16x16 block means, normalised), scale-fair for the 192 pair
function Fp($bmp,$size,$g){
  $v=[double[]]::new($g*$g)
  for($gy=0;$gy -lt $g;$gy++){ for($gx=0;$gx -lt $g;$gx++){
    $s=0.0;$n=0
    for($y=[int]($gy*$size/$g); $y -lt [int](($gy+1)*$size/$g); $y++){
      for($x=[int]($gx*$size/$g); $x -lt [int](($gx+1)*$size/$g); $x++){ $s += (BmpLum $bmp $x $y); $n++ } }
    $v[$gy*$g+$gx]=$s/$n } }
  $m=($v|Measure-Object -Average).Average
  $var=0.0; foreach($t in $v){ $var+=($t-$m)*($t-$m) }
  $sd=[Math]::Sqrt($var/$v.Count); if($sd -lt 1e-6){$sd=1e-6}
  for($i=0;$i -lt $v.Count;$i++){ $v[$i]=($v[$i]-$m)/$sd }
  return ,$v
}
function Corr($a,$b){ $s=0.0; for($i=0;$i -lt $a.Count;$i++){ $s+=$a[$i]*$b[$i] }; return $s/$a.Count }
# compare the shipped 192 TGA (256 canvas, art at 0,0) to each candidate at 192
function Tga192Bmp($t){
  $bmp=New-Object System.Drawing.Bitmap(192,192)
  for($y=0;$y -lt 192;$y++){ for($x=0;$x -lt 192;$x++){ $i=($y*$t.W+$x)*3
    $bmp.SetPixel($x,$y,[System.Drawing.Color]::FromArgb(255,$t.RGB[$i],$t.RGB[$i+1],$t.RGB[$i+2])) } }
  return $bmp
}
$newB = Tga192Bmp $z192
$fpNew = Fp $newB 192 16
$fpPh  = Fp $ph 192 16
$fpGen = Fp $gen 192 16
'   new 192  vs  REAL PHOTO prev_zel_192 : r={0:N3}   <- structure must follow the photograph' -f (Corr $fpNew $fpPh)
'   new 192  vs  AI-GENERATED zelenskyy   : r={0:N3}   <- must be LOW' -f (Corr $fpNew $fpGen)
''
'   (for scale: the REJECTED 48 measured 2.4 |dL| from the AI 192 and 47.3 from the photo)'
$newB.Dispose(); $ph.Dispose(); $gen.Dispose()
''
'=== HASH UNIQUENESS across the 9 shipped portrait files ==='
$all = @('ZelenskyPortrait_192','ZelenskyPortrait_48','ZelenskyPortrait','HromPortrait_192','HromPortrait_48','HromPortrait','MelnykPortrait_192','MelnykPortrait_48','MelnykPortrait')
$hashes=@{}
foreach($n in $all){
  $p = Join-Path $root ("mod\uk\Art\Textures\$n.tga")
  if(Test-Path $p){ $h=(Get-FileHash $p -Algorithm MD5).Hash
    '{0,-26} {1}  {2,8:N0} B' -f $n, $h.Substring(0,16), (Get-Item $p).Length
    $hashes[$n]=$h }
}
$distinct = ($hashes.Values | Select-Object -Unique).Count
'   {0} files, {1} distinct MD5' -f $hashes.Count, $distinct
if($distinct -ne $hashes.Count){ '   WARNING: duplicate hashes present' }
