# R6-Final.ps1 - ONE consolidated measurement pass. Every number cited in the report comes
# from this run. Five subjects where both a rasterizer output and a generated equivalent exist.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$baseDir = Join-Path $root 'mod\work\renderer'
Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $baseDir 'R6Masks.cs')))  -ReferencedAssemblies @('System','System.Core') -Language CSharp
Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $baseDir 'R6Images.cs'))) -ReferencedAssemblies @('System','System.Drawing','System.Core') -Language CSharp

function ReadPgm([string]$p) {
  $b = [IO.File]::ReadAllBytes($p); $txt=[Text.Encoding]::ASCII.GetString($b,0,40); $parts=$txt -split "`n"
  $dims=$parts[1].Trim() -split '\s+'; $w=[int]$dims[0]; $h=[int]$dims[1]
  $off = 3 + $parts[1].Length + 1 + $parts[2].Length + 1
  $m=New-Object byte[] ($w*$h); [Array]::Copy($b,$off,$m,0,$w*$h)
  $bin=New-Object byte[] ($w*$h)
  for($i=0;$i -lt ($w*$h);$i++){ $bin[$i]= if($m[$i] -gt 127){1}else{0} }
  return @{ M=$bin; W=$w; H=$h }
}
function LumStats($px,$w,$h) {
  $sum=0.0; $sat=0.0; $bright=0; $n=$w*$h
  $lum=New-Object double[] $n
  for($i=0;$i -lt $n;$i++){ $o=$i*4; $r=$px[$o];$g=$px[$o+1];$b=$px[$o+2]
    $lum[$i]=0.299*$r+0.587*$g+0.114*$b; $sum+=$lum[$i]
    $mx=[Math]::Max($r,[Math]::Max($g,$b)); $mn=[Math]::Min($r,[Math]::Min($g,$b))
    if($mx -gt 0){ $sat += ($mx-$mn)/$mx }
    if($lum[$i] -gt 150){ $bright++ } }
  $e=0.0; $en=0
  for($y=1;$y -lt $h-1;$y++){ for($x=1;$x -lt $w-1;$x++){
    $gx = -$lum[($y-1)*$w+$x-1]-2*$lum[$y*$w+$x-1]-$lum[($y+1)*$w+$x-1]+$lum[($y-1)*$w+$x+1]+2*$lum[$y*$w+$x+1]+$lum[($y+1)*$w+$x+1]
    $gy = -$lum[($y-1)*$w+$x-1]-2*$lum[($y-1)*$w+$x]-$lum[($y-1)*$w+$x+1]+$lum[($y+1)*$w+$x-1]+2*$lum[($y+1)*$w+$x]+$lum[($y+1)*$w+$x+1]
    $e += [Math]::Sqrt($gx*$gx+$gy*$gy); $en++ } }
  return @{ lum=($sum/$n); sat=($sat/$n); edge=($e/$en); brightFrac=($bright/[double]$n) }
}

$genMap = @{ T64='gen-T64.jpg'; T72='gen-T72.jpg'; CmdCenter='gen-CmdCenter.jpg'; Rebel='gen-Rebel.jpg'; Pickup='gen-Pickup.jpg' }
$order  = @('T64','T72','CmdCenter','Rebel','Pickup')
$modelLH = @{T64=3.01;T72=3.01;Pickup=4.43}
$realLH  = @{T64=4.10;T72=3.90;Pickup=4.60}

$R=@{}; $G=@{}
foreach ($n in $order) {
  # raster: best2 (texture-detail preserving) at 60x48, and mask from zbuffer
  $pw=0;$ph=0
  $g2 = [R6Images]::LoadBitmap((Join-Path $baseDir ('best2\' + $n + '_60.png')))
  $gw2=0;$gh2=0; $g2px=[R6Images]::BitmapToRgba($g2,[ref]$gw2,[ref]$gh2)
  $R[$n] = @{ Px=$g2px; W=$gw2; H=$gh2 }
  # generated at 60x48
  $gb=[R6Images]::LoadBitmap((Join-Path $baseDir ('gen\' + $genMap[$n])))
  $cr=[R6Images]::CentreCrop($gb,1.25); $s60=[R6Images]::Resize($cr,60,48)
  $ggw=0;$ggh=0; $gpx=[R6Images]::BitmapToRgba($s60,[ref]$ggw,[ref]$ggh)
  $G[$n] = @{ Px=$gpx; W=$ggw; H=$ggh }
  $gb.Dispose(); $cr.Dispose(); $s60.Dispose(); $g2.Dispose()
}

Write-Host '=== 1. CELL STATISTICS AT NATIVE 60x48 ==='
Write-Host ('{0,-11} | {1,-22} | {2,-22}' -f 'subject','RASTER (best2)','GENERATED')
Write-Host ('{0,-11} | {1,-22} | {2,-22}' -f '','lum / sat / edge','lum / sat / edge')
$cells=@()
foreach ($n in $order) {
  $a = LumStats $R[$n].Px 60 48
  $b = LumStats $G[$n].Px 60 48
  Write-Host ('{0,-11} | {1,5:N0} / {2:N2} / {3,5:N1} | {4,5:N0} / {5:N2} / {6,5:N1}' -f $n,$a.lum,$a.sat,$a.edge,$b.lum,$b.sat,$b.edge)
  $cells += [pscustomobject]@{ subject=$n
    raster_lum=[math]::Round($a.lum,1); raster_sat=[math]::Round($a.sat,3); raster_edge=[math]::Round($a.edge,1)
    gen_lum=[math]::Round($b.lum,1); gen_sat=[math]::Round($b.sat,3); gen_edge=[math]::Round($b.edge,1) }
}

Write-Host ''
Write-Host '=== 2. SET-LEVEL: the three original complaints ==='
$rl=0;$rs=0;$re=0;$gl=0;$gs=0;$ge=0
foreach ($n in $order) { $a=LumStats $R[$n].Px 60 48; $b=LumStats $G[$n].Px 60 48
  $rl+=$a.lum; $rs+=$a.sat; $re+=$a.edge; $gl+=$b.lum; $gs+=$b.sat; $ge+=$b.edge }
Write-Host ('  mean luminance      raster {0,6:N1}   generated {1,6:N1}' -f ($rl/5),($gl/5))
Write-Host ('  mean saturation     raster {0,6:N3}   generated {1,6:N3}' -f ($rs/5),($gs/5))
Write-Host ('  mean Sobel edge     raster {0,6:N1}   generated {1,6:N1}' -f ($re/5),($ge/5))

Write-Host ''
Write-Host '=== 3. FIDELITY: icon silhouette vs the in-game model silhouette ==='
Write-Host ('{0,-11} | {1,12} | {2,10} | {3,10} | {4,10}' -f 'subject','silhouetteIoU','raster asp','gen asp','real L/H')
$fid=@()
foreach ($n in $order) {
  $rm = ReadPgm (Join-Path $baseDir ('masks\' + $n + '_mask120.pgm'))
  # gen mask at 120 for the comparison
  $gb=[R6Images]::LoadBitmap((Join-Path $baseDir ('gen\' + $genMap[$n])))
  $cr=[R6Images]::CentreCrop($gb,1.25); $s120=[R6Images]::Resize($cr,120,96)
  $tw=0;$th=0; $tpx=[R6Images]::BitmapToRgba($s120,[ref]$tw,[ref]$th)
  $gmask=[R6Masks]::BorderFloodMask($tpx,$tw,$th,22)
  $iou=[R6Masks]::IoUNorm($rm.M,120,96,$gmask,120,96,96)
  $rasp=[R6Masks]::AspectOf($rm.M,120,96)
  $gasp=[R6Masks]::AspectOf($gmask,120,96)
  Write-Host ('{0,-11} | {1,12:N3} | {2,10:N2} | {3,10:N2} | {4,10}' -f $n,$iou,$rasp,$gasp,$(if($realLH[$n]){'{0:N2}' -f $realLH[$n]}else{'-'}))
  $fid += [pscustomobject]@{ subject=$n; silhouetteIoU=[math]::Round($iou,3)
    raster_aspect=[math]::Round($rasp,2); gen_aspect=[math]::Round($gasp,2)
    model_chassis_LH=$modelLH[$n]; real_LH=$realLH[$n] }
  $gb.Dispose();$cr.Dispose();$s120.Dispose()
}

Write-Host ''
Write-Host '=== 4. DISTINCTNESS at 12x12 thumbnails (max pairwise lum correlation) ==='
function Thumb($px,$w,$h) {
  $tw=12;$th2=12; $o=New-Object double[] ($tw*$th2)
  $sx=$w/12.0; $sy=$h/12.0
  for($y=0;$y -lt $th2;$y++){ for($x=0;$x -lt $tw;$x++){
    $sum=0.0;$c=0
    for($dy=0;$dy -lt [Math]::Ceiling($sy);$dy++){ for($dx=0;$dx -lt [Math]::Ceiling($sx);$dx++){
      $pxy=[int](($y*$sy)+$dy); $pxx=[int](($x*$sx)+$dx)
      if($pxy -ge $h){$pxy=$h-1}; if($pxx -ge $w){$pxx=$w-1}
      $oi=($pxy*$w+$pxx)*4; $sum += 0.299*$px[$oi]+0.587*$px[$oi+1]+0.114*$px[$oi+2]; $c++ } }
    $o[$y*$tw+$x]=$sum/$c } }
  return $o
}
function Corr($a,$b) {
  $ma=0.0;$mb=0.0; for($i=0;$i -lt $a.Length;$i++){$ma+=$a[$i];$mb+=$b[$i]}; $ma/=$a.Length; $mb/=$b.Length
  $n=0.0;$da=0.0;$db=0.0
  for($i=0;$i -lt $a.Length;$i++){ $n+=($a[$i]-$ma)*($b[$i]-$mb); $da+=($a[$i]-$ma)*($a[$i]-$ma); $db+=($b[$i]-$mb)*($b[$i]-$mb) }
  if($da -le 0 -or $db -le 0){ return 0 }; return $n/[Math]::Sqrt($da*$db)
}
foreach ($set in @(@{n='RASTER';d=$R}, @{n='GENERATED';d=$G})) {
  $th=@{}
  foreach ($k in $order) { $th[$k] = Thumb $set.d[$k].Px 60 48 }
  $mx=0.0;$mp=''
  for($i=0;$i -lt $order.Count;$i++){ for($j=$i+1;$j -lt $order.Count;$j++){
    $r=[Math]::Abs((Corr $th[$order[$i]] $th[$order[$j]]))
    if($r -gt $mx){$mx=$r;$mp=$order[$i]+'/'+$order[$j]} } }
  Write-Host ('  {0,-10} max pairwise 12x12 corr = {1:N3}  ({2})' -f $set.n,$mx,$mp)
}

$cells | Export-Csv -Path (Join-Path $baseDir 'final-cells.csv') -NoTypeInformation -Encoding ASCII
$fid   | Export-Csv -Path (Join-Path $baseDir 'final-fidelity.csv') -NoTypeInformation -Encoding ASCII
Write-Host ''
Write-Host 'wrote final-cells.csv, final-fidelity.csv'
