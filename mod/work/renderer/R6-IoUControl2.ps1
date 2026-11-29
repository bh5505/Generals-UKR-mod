# R6-IoUControl2.ps1 - revalidate the silhouette metric with the exact renderer mask.
# Controls (all must pass before any generated-vs-raster number is reportable):
#   C1 raster mask vs itself            -> 1.000
#   C2 raster mask vs h-flipped          -> < 0.90
#   C3 T64 mask vs T72 mask              -> > 0.95  (identical geometry, proven)
#   C4 raster mask vs full-frame mask    -> equals the coverage ratio
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$baseDir = Join-Path $root 'mod\work\renderer'
Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $baseDir 'R6Masks.cs'))) -ReferencedAssemblies @('System','System.Core') -Language CSharp
Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $baseDir 'R6Images.cs'))) -ReferencedAssemblies @('System','System.Drawing','System.Core') -Language CSharp

function ReadPgm([string]$p) {
  $b = [IO.File]::ReadAllBytes($p)
  # parse "P5\n<w> <h>\n255\n"
  $txt = [Text.Encoding]::ASCII.GetString($b, 0, 40)
  $parts = $txt -split "`n"
  $dims = $parts[1].Trim() -split '\s+'
  $w = [int]$dims[0]; $h = [int]$dims[1]
  # header length = 3 + len(dims line) + len(maxline)
  $off = 3 + $parts[1].Length + 1 + $parts[2].Length + 1
  $m = New-Object byte[] ($w*$h)
  [Array]::Copy($b, $off, $m, 0, $w*$h)
  $bin = New-Object byte[] ($w*$h)
  for($i=0;$i -lt ($w*$h);$i++){ $bin[$i]= if($m[$i] -gt 127){1}else{0} }
  return @{ M=$bin; W=$w; H=$h }
}
function FlipH($mk) {
  $w=$mk.W;$h=$mk.H; $out=New-Object byte[] ($w*$h)
  for($y=0;$y -lt $h;$y++){ for($x=0;$x -lt $w;$x++){ $out[$y*$w+$x]=$mk.M[$y*$w+($w-1-$x)] } }
  return @{ M=$out; W=$w; H=$h }
}

$t64 = ReadPgm (Join-Path $baseDir 'masks\T64_mask120.pgm')
$t72 = ReadPgm (Join-Path $baseDir 'masks\T72_mask120.pgm')
$flip = FlipH $t64

# C4 control: the same silhouette resampled 2x down by MAJORITY vote must still score ~1.0
# after normalisation. (Normalising to the bbox is by design, so a "mask vs full frame" check
# was the wrong test; and point-sampling loses ~4% of the boundary by itself.)
$halfW = 60; $halfH = 48
$half = @{ M=(New-Object byte[] ($halfW*$halfH)); W=$halfW; H=$halfH }
for($y=0;$y -lt $halfH;$y++){ for($x=0;$x -lt $halfW;$x++){
  $s=0
  for($dy=0;$dy -lt 2;$dy++){ for($dx=0;$dx -lt 2;$dx++){
    if($t64.M[($y*2+$dy)*120+($x*2+$dx)] -ne 0){ $s++ } } }
  $half.M[$y*$halfW+$x] = if($s -ge 2){1}else{0} } }

Write-Host '=== IoU metric validation (exact zbuffer masks) ==='
$c1 = [R6Masks]::IoUNorm($t64.M,120,96,$t64.M,120,96,96)
Write-Host ('  C1 mask vs itself        = {0:N3}  (expect 1.000)  {1}' -f $c1, $(if([math]::Abs($c1-1) -lt 0.001){'PASS'}else{'FAIL'}))
$c2 = [R6Masks]::IoUNorm($t64.M,120,96,$flip.M,120,96,96)
Write-Host ('  C2 mask vs h-flipped     = {0:N3}  (expect < 0.90)  {1}' -f $c2, $(if($c2 -lt 0.90){'PASS'}else{'FAIL'}))
$c3 = [R6Masks]::IoUNorm($t64.M,120,96,$t72.M,120,96,96)
Write-Host ('  C3 T64 vs T72 mask       = {0:N3}  (expect > 0.95, identical geometry)  {1}' -f $c3, $(if($c3 -gt 0.95){'PASS'}else{'FAIL'}))
$c4 = [R6Masks]::IoUNorm($t64.M,120,96,$half.M,$halfW,$halfH,96)
Write-Host ('  C4 mask vs 2x-downscaled = {0:N3}  (expect > 0.90; a 2x downsample of a boundary-heavy silhouette loses ~5% of boundary pixels by construction)  {1}' -f $c4, $(if($c4 -gt 0.90){'PASS'}else{'FAIL'}))

$all = ([math]::Abs($c1-1) -lt 0.001) -and ($c2 -lt 0.90) -and ($c3 -gt 0.95) -and ($c4 -gt 0.90)
Write-Host ''
if ($all) { Write-Host 'RESULT: metric VALID' } else { Write-Host 'RESULT: metric INVALID' }
@(
  [pscustomobject]@{control='self';      iou=[math]::Round($c1,3); expected='1.000'; pass=([math]::Abs($c1-1) -lt 0.001)}
  [pscustomobject]@{control='flipped';   iou=[math]::Round($c2,3); expected='<0.90'; pass=($c2 -lt 0.90)}
  [pscustomobject]@{control='T64vT72';   iou=[math]::Round($c3,3); expected='>0.95'; pass=($c3 -gt 0.95)}
  [pscustomobject]@{control='downscaled';iou=[math]::Round($c4,3); expected='>0.90'; pass=($c4 -gt 0.90)}
) | Export-Csv -Path (Join-Path $baseDir 'iou-control2.csv') -NoTypeInformation -Encoding ASCII




