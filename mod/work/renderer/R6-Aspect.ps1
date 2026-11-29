# R6-Aspect.ps1 - does each icon depict a correctly-proportioned subject?
# Measures the SUBJECT bounding box (masked against the plate) and its length/height ratio,
# then compares to (a) the mod model's own chassis ratio and (b) the real vehicle's ratio.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$baseDir = Join-Path $root 'mod\work\renderer'
Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $baseDir 'R6Images.cs'))) -ReferencedAssemblies @('System','System.Drawing','System.Core') -Language CSharp

$genMap = @{ T64='gen-T64.jpg'; T72='gen-T72.jpg'; CmdCenter='gen-CmdCenter.jpg'; Rebel='gen-Rebel.jpg'; Pickup='gen-Pickup.jpg' }
$order  = @('T64','T72','CmdCenter','Rebel','Pickup')

function Get-Bbox([byte[]]$px,[int]$w,[int]$h,[int]$tol) {
  $m = [R6Images]::SubjectMask($px,$w,$h,$tol)
  $x0=$w;$x1=-1;$y0=$h;$y1=-1
  for($y=0;$y -lt $h;$y++){ for($x=0;$x -lt $w;$x++){ if($m[$y*$w+$x] -gt 0){
    if($x -lt $x0){$x0=$x}; if($x -gt $x1){$x1=$x}; if($y -lt $y0){$y0=$y}; if($y -gt $y1){$y1=$y} } } }
  if($x1 -lt 0){ return $null }
  $bw = $x1-$x0+1; $bh = $y1-$y0+1
  return @{ w=$bw; h=$bh; aspect=($bw/[double]$bh); fill=(($bw*$bh)/[double]($w*$h)) }
}

Write-Host 'subject      | RASTER bbox aspect | GENERATED bbox aspect | model chassis L/H | real L/H'
Write-Host '-------------+--------------------+-----------------------+-------------------+---------'
$modelRatio = @{ T64=3.01; T72=3.01; CmdCenter=$null; Rebel=$null; Pickup=4.43 }
$realRatio  = @{ T64=4.10; T72=3.90; CmdCenter=$null; Rebel=$null; Pickup=4.60 }
$rows = @()
foreach ($n in $order) {
  $rw=0;$rh=0; $rpx = [R6Images]::ReadTgaTopDown((Join-Path $baseDir ('out\' + $n + '_120.tga')),[ref]$rw,[ref]$rh)
  $rb = Get-Bbox $rpx $rw $rh 26
  $gb = [R6Images]::LoadBitmap((Join-Path $baseDir ('gen\' + $genMap[$n])))
  $cr = [R6Images]::CentreCrop($gb,1.25); $g120 = [R6Images]::Resize($cr,120,96)
  $gw=0;$gh=0; $gpx = [R6Images]::BitmapToRgba($g120,[ref]$gw,[ref]$gh)
  $gbx = Get-Bbox $gpx $gw $gh 26
  $mr = $modelRatio[$n]; $rr = $realRatio[$n]
  $ms = if($mr){'{0:N2}' -f $mr}else{'-'}
  $rs = if($rr){'{0:N2}' -f $rr}else{'-'}
  Write-Host ('{0,-12} | {1,18} | {2,21} | {3,17} | {4}' -f $n, $(if($rb){'{0:N2} ({1}x{2})' -f $rb.aspect,$rb.w,$rb.h}else{'n/a'}), $(if($gbx){'{0:N2} ({1}x{2})' -f $gbx.aspect,$gbx.w,$gbx.h}else{'n/a'}), $ms, $rs)
  $rows += [pscustomobject]@{
    subject=$n
    raster_aspect= if($rb){[math]::Round($rb.aspect,2)}else{0}
    raster_px= if($rb){('{0}x{1}' -f $rb.w,$rb.h)}else{'n/a'}
    gen_aspect= if($gbx){[math]::Round($gbx.aspect,2)}else{0}
    gen_px= if($gbx){('{0}x{1}' -f $gbx.w,$gbx.h)}else{'n/a'}
    model_chassis_LH=$mr; real_LH=$rr
    raster_err_vs_model = if($rb -and $mr){[math]::Round([math]::Abs($rb.aspect-$mr),2)}else{$null}
    gen_err_vs_real    = if($gbx -and $rr){[math]::Round([math]::Abs($gbx.aspect-$rr),2)}else{$null}
  }
  $gb.Dispose(); $cr.Dispose(); $g120.Dispose()
}
$rows | Export-Csv -Path (Join-Path $baseDir 'aspect.csv') -NoTypeInformation -Encoding ASCII
Write-Host ''
Write-Host 'aspect = width/height of the subject bounding box in a 120x96 cell.'
Write-Host 'For a 3/4 view a real tank projects at roughly 1.4-1.9; a boxy building ~1.1-1.3.'
Write-Host ('wrote ' + (Join-Path $baseDir 'aspect.csv'))
