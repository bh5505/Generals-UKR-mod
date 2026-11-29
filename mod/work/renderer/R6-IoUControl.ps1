# R6-IoUControl.ps1 - VALIDATE the silhouette IoU metric before trusting it.
# Controls that must behave predictably:
#   C1 raster vs itself            -> must be 1.000
#   C2 raster vs horizontally flipped -> must be clearly below 1.0
#   C3 T64 raster vs T72 raster    -> MUST be high (identical geometry, proven fingerprint match)
#   C4 T64 raster vs blank plate   -> must be 0.000
# Only if all four behave does the T64-vs-generated number mean anything.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$baseDir = Join-Path $root 'mod\work\renderer'
Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $baseDir 'R6Images.cs'))) -ReferencedAssemblies @('System','System.Drawing','System.Core') -Language CSharp

function LoadTga([string]$p) { $w=0;$h=0; $px=[R6Images]::ReadTgaTopDown($p,[ref]$w,[ref]$h); return @{Px=$px;W=$w;H=$h} }
function FlipH($img) {
  $w=$img.W;$h=$img.H; $src=$img.Px
  $out = New-Object byte[] ($w*$h*4)
  for($y=0;$y -lt $h;$y++){ for($x=0;$x -lt $w;$x++){
    $so=($y*$w+($w-1-$x))*4; $do=($y*$w+$x)*4
    $out[$do]=$src[$so];$out[$do+1]=$src[$so+1];$out[$do+2]=$src[$so+2];$out[$do+3]=255 } }
  return @{Px=$out;W=$w;H=$h}
}
function IoU($a,$b) {
  $ma = [R6Images]::SubjectMask($a.Px,$a.W,$a.H,26)
  $mb = [R6Images]::SubjectMask($b.Px,$b.W,$b.H,26)
  return [R6Images]::MaskIoU($ma,$a.W,$a.H,$mb,$b.W,$b.H,96)
}

$t64 = LoadTga (Join-Path $baseDir 'out\T64_120.tga')
$t72 = LoadTga (Join-Path $baseDir 'out\T72_120.tga')
$flip = FlipH $t64

# a synthetic blank plate
$blankPx = New-Object byte[] (120*96*4)
for($i=0;$i -lt (120*96);$i++){ $o=$i*4; $blankPx[$o]=42;$blankPx[$o+1]=44;$blankPx[$o+2]=40;$blankPx[$o+3]=255 }
$blank = @{ Px=$blankPx; W=120; H=96 }

Write-Host '=== IoU metric validation ==='
$c1 = IoU $t64 $t64
Write-Host ('  C1 raster vs itself            = {0:N3}   (expect 1.000)  {1}' -f $c1, $(if([math]::Abs($c1-1.0) -lt 0.001){'PASS'}else{'FAIL'}))
$c2 = IoU $t64 $flip
Write-Host ('  C2 raster vs h-flipped         = {0:N3}   (expect < 0.90)  {1}' -f $c2, $(if($c2 -lt 0.90){'PASS'}else{'FAIL'}))
$c3 = IoU $t64 $t72
Write-Host ('  C3 T64 vs T72 raster           = {0:N3}   (expect > 0.90: identical geometry)  {1}' -f $c3, $(if($c3 -gt 0.90){'PASS'}else{'FAIL'}))
$c4 = IoU $t64 $blank
Write-Host ('  C4 raster vs blank plate       = {0:N3}   (expect 0.000)  {1}' -f $c4, $(if($c4 -lt 0.001){'PASS'}else{'FAIL'}))

$allPass = ([math]::Abs($c1-1.0) -lt 0.001) -and ($c2 -lt 0.90) -and ($c3 -gt 0.90) -and ($c4 -lt 0.001)
Write-Host ''
if ($allPass) { Write-Host 'RESULT: metric VALID - the low generated IoUs are meaningful.' }
else { Write-Host 'RESULT: metric INVALID - do not report the generated IoUs yet.' }

@(
  [pscustomobject]@{control='self';   iou=[math]::Round($c1,3); expect='1.000'; pass=([math]::Abs($c1-1.0) -lt 0.001)}
  [pscustomobject]@{control='flipped';iou=[math]::Round($c2,3); expect='<0.90'; pass=($c2 -lt 0.90)}
  [pscustomobject]@{control='T64vT72';iou=[math]::Round($c3,3); expect='>0.90'; pass=($c3 -gt 0.90)}
  [pscustomobject]@{control='blank';  iou=[math]::Round($c4,3); expect='0.000'; pass=($c4 -lt 0.001)}
) | Export-Csv -Path (Join-Path $baseDir 'iou-control.csv') -NoTypeInformation -Encoding ASCII
