# R6-Proportions.ps1 - is the "T-64" model proportioned like a tank at all?
# Compares CHASSIS-ONLY bounding boxes (barrel/turret excluded) against real-world ratios.
# Real references: T-64 hull L/H ~= 4.1 (9.1m gun-forward, 2.2m tall); M1 Abrams ~= 3.6.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$w3dDir = Join-Path $root 'mod\uk\Art\W3D'

function Get-MeshBox($me) {
  $x0=1e9;$x1=-1e9;$y0=1e9;$y1=-1e9;$z0=1e9;$z1=-1e9
  for ($i=0;$i -lt $me.WX.Length;$i++) {
    if($me.WX[$i] -lt $x0){$x0=$me.WX[$i]}; if($me.WX[$i] -gt $x1){$x1=$me.WX[$i]}
    if($me.WY[$i] -lt $y0){$y0=$me.WY[$i]}; if($me.WY[$i] -gt $y1){$y1=$me.WY[$i]}
    if($me.WZ[$i] -lt $z0){$z0=$me.WZ[$i]}; if($me.WZ[$i] -gt $z1){$z1=$me.WZ[$i]}
  }
  return @{ dx=($x1-$x0); dy=($y1-$y0); dz=($z1-$z0) }
}

$rows = @()
foreach ($spec in @(
    @{f='UKRL1TANK.w3d'; chassis='L1CHASSIS'; label='T-64 (Ukr_GALightTank)'},
    @{f='UKRL2TANK.w3d'; chassis='L2CHASSIS'; label='T-72 (Ukr_GATankScorpion)'},
    @{f='UKRE1LEO.w3d';  chassis='E1CHASSIS'; label='Abrams (Ukr_AmericaTankAbrams)'},
    @{f='UKRM1MAR.w3d';  chassis='M1CHASSIS'; label='Trophy (Ukr_GATankMarauder)'},
    @{f='UKRV1TECH.w3d'; chassis='V1CHASSIS'; label='Technical pickup'} )) {
  $md = [W3DRenderLib.ModelData]::LoadW3D((Join-Path $w3dDir $spec.f))
  $cm = $md.Meshes | Where-Object { $_.Name -eq $spec.chassis } | Select-Object -First 1
  if (-not $cm) { Write-Host ('no chassis mesh in ' + $spec.f); continue }
  $b = Get-MeshBox $cm
  # up axis is +Z in this space (see W3DRenderLib UpBias comment)
  $lh = $b.dx / [Math]::Max($b.dz, 0.001)
  $lw = $b.dx / [Math]::Max($b.dy, 0.001)
  $wh = $b.dy / [Math]::Max($b.dz, 0.001)
  Write-Host ('{0,-32} chassis L={1,6:N2} W={2,5:N2} H={3,5:N2}   L/H={4,5:N2}  L/W={5,5:N2}' -f `
    $spec.label, $b.dx, $b.dy, $b.dz, $lh, $lw)
  $rows += [pscustomobject]@{ label=$spec.label; file=$spec.f; L=[math]::Round($b.dx,2); W=[math]::Round($b.dy,2); H=[math]::Round($b.dz,2)
    ratio_LH=[math]::Round($lh,2); ratio_LW=[math]::Round($lw,2) }
}
$rows | Export-Csv -Path (Join-Path $root 'mod\work\renderer\proportions.csv') -NoTypeInformation -Encoding ASCII
Write-Host ''
Write-Host 'Real-world hull references: T-64 L/H ~= 4.1, T-72 L/H ~= 3.9, M1 Abrams L/H ~= 3.6, pickup L/H ~= 4.6'
