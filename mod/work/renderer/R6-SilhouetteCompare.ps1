# R6-SilhouetteCompare.ps1 - the fidelity test: does each ICON depict the shape of the IN-GAME model?
# Raster side uses the renderer's exact zbuffer mask.
# Generated side uses a border flood-fill mask (validated by R6-IoUControl2 controls).
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$baseDir = Join-Path $root 'mod\work\renderer'
Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $baseDir 'R6Masks.cs')))  -ReferencedAssemblies @('System','System.Core') -Language CSharp
Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $baseDir 'R6Images.cs'))) -ReferencedAssemblies @('System','System.Drawing','System.Core') -Language CSharp

function ReadPgm([string]$p) {
  $b = [IO.File]::ReadAllBytes($p)
  $txt = [Text.Encoding]::ASCII.GetString($b, 0, 40)
  $parts = $txt -split "`n"
  $dims = $parts[1].Trim() -split '\s+'
  $w = [int]$dims[0]; $h = [int]$dims[1]
  $off = 3 + $parts[1].Length + 1 + $parts[2].Length + 1
  $m = New-Object byte[] ($w*$h)
  [Array]::Copy($b, $off, $m, 0, $w*$h)
  $bin = New-Object byte[] ($w*$h)
  for($i=0;$i -lt ($w*$h);$i++){ $bin[$i] = if($m[$i] -gt 127){1}else{0} }
  return @{ M=$bin; W=$w; H=$h }
}

$genMap = @{ T64='gen-T64.jpg'; T72='gen-T72.jpg'; CmdCenter='gen-CmdCenter.jpg'; Rebel='gen-Rebel.jpg'; Pickup='gen-Pickup.jpg' }
$order  = @('T64','T72','CmdCenter','Rebel','Pickup')

Write-Host 'subject    | raster cov | gen cov | silhouette IoU | raster aspect | gen aspect | model L/H | real L/H'
Write-Host '-----------+------------+---------+----------------+---------------+------------+-----------+---------'
$rows=@()
foreach ($n in $order) {
  $rm = ReadPgm (Join-Path $baseDir ('masks\' + $n + '_mask120.pgm'))
  $gb = [R6Images]::LoadBitmap((Join-Path $baseDir ('gen\' + $genMap[$n])))
  $cr = [R6Images]::CentreCrop($gb,1.25); $g120 = [R6Images]::Resize($cr,120,96)
  $gw=0;$gh=0; $gpx = [R6Images]::BitmapToRgba($g120,[ref]$gw,[ref]$gh)
  $gm = [R6Masks]::BorderFloodMask($gpx,$gw,$gh,22)

  $rcov = [R6Masks]::Coverage($rm.M)/(120.0*96.0)
  $gcov = [R6Masks]::Coverage($gm)/(120.0*96.0)
  $iou  = [R6Masks]::IoUNorm($rm.M,120,96,$gm,120,96,96)
  $rasp = [R6Masks]::AspectOf($rm.M,120,96)
  $gasp = [R6Masks]::AspectOf($gm,120,96)

  $modelLH = @{T64=3.01;T72=3.01;Pickup=4.43}[$n]
  $realLH  = @{T64=4.10;T72=3.90;Pickup=4.60}[$n]
  Write-Host ('{0,-10} | {1,9:P0} | {2,6:P0} | {3,14:N3} | {4,13:N2} | {5,10:N2} | {6,9} | {7,7}' -f `
    $n, $rcov, $gcov, $iou, $rasp, $gasp, $(if($modelLH){'{0:N2}' -f $modelLH}else{'-'}), $(if($realLH){'{0:N2}' -f $realLH}else{'-'}))
  $rows += [pscustomobject]@{
    subject=$n; raster_cov=[math]::Round($rcov,3); gen_cov=[math]::Round($gcov,3)
    silhouetteIoU=[math]::Round($iou,3)
    raster_aspect=[math]::Round($rasp,2); gen_aspect=[math]::Round($gasp,2)
    model_chassis_LH=$modelLH; real_LH=$realLH
  }
  $gb.Dispose(); $cr.Dispose(); $g120.Dispose()
}
$rows | Export-Csv -Path (Join-Path $baseDir 'silhouette-compare.csv') -NoTypeInformation -Encoding ASCII
$meanIoU = ($rows | Measure-Object -Property silhouetteIoU -Average).Average
Write-Host ''
Write-Host ('mean silhouette IoU (generated vs the in-game model): {0:N3}' -f $meanIoU)
Write-Host ('wrote ' + (Join-Path $baseDir 'silhouette-compare.csv'))
