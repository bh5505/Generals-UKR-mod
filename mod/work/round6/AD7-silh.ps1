# AD7-silh.ps1 - a PROPER silhouette extractor for dark-subject-on-dim-gradient renders.
#
# The first attempt thresholded absolute luminance at a fraction of the range and reported
# 3-20% fill for objects that fill ~85% of the frame. That is not a silhouette, it is a
# specular-highlight map. The IoU then measured highlight patterns, not shapes, so a low IoU
# proved nothing. This version segments structure instead:
#   1. estimate the background as the median of the border ring
#   2. mask anything that deviates from a smooth vertical-gradient background model
#   3. fill interior holes by flood-filling the background from the border inward
#   4. report fill %; reject any mask outside 12..70% as "not a usable silhouette"
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'
$src = Join-Path $root 'mod\work\round6\sci\src'
$cw = 60; $ch = 48
$names = @('sci-fpv','sci-salvage','sci-fibre','sci-ammo','sci-armour','sci-counterbattery','sci-repair','sci-mig','sci-recon')

function LoadLum([string]$p){
  $bmp = New-Object System.Drawing.Bitmap($p)
  $w=$bmp.Width; $h=$bmp.Height
  # work at a reduced size for speed: 240 wide
  $tw=240; $th=[int]($h * 240.0 / $w)
  if($th -lt 1){ $th=1 }
  $L=New-Object 'double[,]' $tw,$th
  for($y=0;$y -lt $th;$y++){
    $sy=[int][Math]::Floor($y*$h/$th); if($sy -ge $h){$sy=$h-1}
    for($x=0;$x -lt $tw;$x++){
      $sx=[int][Math]::Floor($x*$w/$tw); if($sx -ge $w){$sx=$w-1}
      $c=$bmp.GetPixel($sx,$sy)
      $L[$x,$y]=0.2126*$c.R+0.7152*$c.G+0.0722*$c.B
    }
  }
  $bmp.Dispose()
  return ,@($L,$tw,$th)
}

# background model: per-row median of the leftmost and rightmost 4% columns (the frame is
# always empty there -- the contract says the object is centred with margins).
function RowBg($L,$w,$h){
  $bg=New-Object 'double[]' $h
  for($y=0;$y -lt $h;$y++){
    $vals=@()
    $k=[int][Math]::Max(2, $w*0.04)
    for($x=0;$x -lt $k;$x++){ $vals += $L[$x,$y] }
    for($x=($w-$k);$x -lt $w;$x++){ $vals += $L[$x,$y] }
    $sorted=$vals|Sort-Object
    $bg[$y]=$sorted[[int]($sorted.Count/2)]
  }
  return ,$bg
}

function Silhouette($L,$w,$h){
  $bg = RowBg $L $w $h
  # deviation from the row background
  $D=New-Object 'double[,]' $w,$h
  $maxD=0.0
  for($y=0;$y -lt $h;$y++){ for($x=0;$x -lt $w;$x++){
    $pv = $L[$x,$y]
    $bv = $bg[$y]
    $v = [Math]::Abs($pv - $bv)
    $D[$x,$y]=$v
    if($v -gt $maxD){ $maxD=$v } } }
  $thr = [Math]::Max(8.0, 0.14*$maxD)
  $M=New-Object 'bool[,]' $w,$h
  for($y=0;$y -lt $h;$y++){ for($x=0;$x -lt $w;$x++){
    if($D[$x,$y] -ge $thr){ $M[$x,$y]=$true } } }
  # fill interior holes: flood the FALSE region from the border; anything FALSE not reached is a hole
  $seen=New-Object 'bool[,]' $w,$h
  $q=New-Object System.Collections.Queue
  for($x=0;$x -lt $w;$x++){ $q.Enqueue(@($x,0)); $q.Enqueue(@($x,($h-1))) }
  for($y=0;$y -lt $h;$y++){ $q.Enqueue(@(0,$y)); $q.Enqueue(@(($w-1),$y)) }
  while($q.Count -gt 0){
    $p=$q.Dequeue(); $px=[int]$p[0]; $py=[int]$p[1]
    if($px -lt 0 -or $py -lt 0 -or $px -ge $w -or $py -ge $h){ continue }
    if($seen[$px,$py]){ continue }
    if($M[$px,$py]){ continue }
    $seen[$px,$py]=$true
    $q.Enqueue(@(($px+1),$py)); $q.Enqueue(@(($px-1),$py))
    $q.Enqueue(@($px,($py+1))); $q.Enqueue(@($px,($py-1)))
  }
  for($y=0;$y -lt $h;$y++){ for($x=0;$x -lt $w;$x++){
    if(-not $seen[$x,$y]){ $M[$x,$y]=$true } } }
  return ,@($M,$thr,$maxD)
}

function DownsampleMask($M,$w,$h){
  $o=New-Object 'bool[,]' $cw,$ch
  for($y=0;$y -lt $ch;$y++){
    $ya=[int][Math]::Floor($y*$h/$ch); $yb=[int][Math]::Floor(($y+1)*$h/$ch)
    for($x=0;$x -lt $cw;$x++){
      $xa=[int][Math]::Floor($x*$w/$cw); $xb=[int][Math]::Floor(($x+1)*$w/$cw)
      $c=0;$n=0
      for($yy=$ya;$yy -lt $yb;$yy++){ for($xx=$xa;$xx -lt $xb;$xx++){
        if($M[$xx,$yy]){ $c++ }; $n++ } }
      if($n -gt 0 -and ($c/$n) -ge 0.5){ $o[$x,$y]=$true }
    }
  }
  return ,$o
}
function FillPct($M,$w,$h){
  $c=0; for($y=0;$y -lt $h;$y++){ for($x=0;$x -lt $w;$x++){ if($M[$x,$y]){ $c++ } } }
  return 100.0*$c/($w*$h)
}
function Iou($a,$b,$w,$h){
  $i=0;$u=0
  for($y=0;$y -lt $h;$y++){ for($x=0;$x -lt $w;$x++){
    $pa=$a[$x,$y]; $pb=$b[$x,$y]
    if($pa -or $pb){ $u++ }
    if($pa -and $pb){ $i++ } } }
  if($u -eq 0){ return 1.0 }
  return $i/[double]$u
}
function AsciiMask($M,$w,$h){
  $lines=@()
  for($y=0;$y -lt $h;$y++){
    $s=''
    for($x=0;$x -lt $w;$x++){ if($M[$x,$y]){ $s+='#' } else { $s+='.' } }
    $lines += $s
  }
  return $lines
}

'=== SILHOUETTE EXTRACTION (structure-based, holes filled) ==='
$masks=@()
$fills=@()
for($k=0;$k -lt $names.Count;$k++){
  $p = Join-Path $src ($names[$k] + '.jpg')
  $r = LoadLum $p
  $L=$r[0]; $w=$r[1]; $h=$r[2]
  $sr = Silhouette $L $w $h
  $M=$sr[0]
  $small = DownsampleMask $M $w $h
  $masks += ,$small
  $f = FillPct $small $cw $ch
  $fills += $f
  '{0,-22} fill={1,5:N1}%  thr={2,5:N1}  maxDev={3,5:N1}' -f $names[$k], $f, $sr[1], $sr[2]
}
''
'=== ASCII SILHOUETTES (60x48, this is what the player sees at picker size) ==='
for($k=0;$k -lt 9;$k++){
  '--- {0}   fill {1:N1}% ---' -f $names[$k], $fills[$k]
  $lines = AsciiMask $masks[$k] $cw $ch
  foreach($l in $lines){ '  ' + $l }
  
}
''
'=== PAIRWISE IoU ==='
$worst=0.0; $wp=''
for($i=0;$i -lt 9;$i++){
  for($j=$i+1;$j -lt 9;$j++){
    $v=Iou $masks[$i] $masks[$j] $cw $ch
    if($v -ge 0.45){ '  {0,-22} vs {1,-22} IoU={2:N3}  <-- CLOSE' -f $names[$i],$names[$j],$v }
    if($v -gt $worst){ $worst=$v; $wp=$names[$i]+' / '+$names[$j] }
  }
}
'  max pairwise IoU = {0:N3}  ({1})' -f $worst,$wp
''
$badFill = 0
for($k=0;$k -lt 9;$k++){ if($fills[$k] -lt 12.0 -or $fills[$k] -gt 70.0){ $badFill++ } }
'  masks outside a usable fill band (12..70%): {0}' -f $badFill

