# r6-sweep.ps1 - render the model at an azimuth/elevation grid, build a normalised silhouette
# signature for each, and write them to a file. Then compare candidate images against the grid.
# ASCII only.
param(
  [Parameter(Mandatory=$true)][string]$Model,
  [string]$Hide = '',
  [int]$ElGrid = 6,          # elevation steps 0..40
  [int]$AzGrid = 24,         # azimuth steps 180..300
  [string]$Out = '',
  [int]$N = 32,
  [string]$Skeleton = ''
)
$ErrorActionPreference='Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$guard = 0
while ($guard -lt 10 -and -not (Test-Path (Join-Path $root 'tools\W3DRender.ps1'))) { $root = Split-Path -Parent $root; $guard++ }
. (Join-Path $root 'tools\W3DRender.ps1')
if (-not ('R6Shape.Sh' -as [type])) {
  Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'R6Shape.cs'))) -ReferencedAssemblies @('System','System.Core') -Language CSharp
}
$tex = Join-Path $root 'mod\uk\Art\Textures'

$rows = @()
$t0 = [System.Diagnostics.Stopwatch]::StartNew()
for ($ei = 0; $ei -lt $ElGrid; $ei++) {
  $el = 0 + ($ei * 40.0 / [Math]::Max(1, ($ElGrid - 1)))
  for ($ai = 0; $ai -lt $AzGrid; $ai++) {
    $az = 180 + ($ai * 120.0 / [Math]::Max(1, ($AzGrid - 1)))
    $sp = @{ Model = $Model; TexDir = $tex; Hide = $Hide; W = 120; H = 96
             Az = $az; El = $el; Fill = 0.90; Horizon = 0.55; Amb = 0.5; Key = 0.8; FillL = 0.35
             Mask = 1 }
    if ($Skeleton) { $sp.Skeleton = $Skeleton }
    $r = Invoke-W3DRender @sp
    if ($r.Px.Length -eq 0) { continue }
    # mask is (255 or 0) in RGB
    $W = $r.W; $H = $r.H
    $lum = New-Object double[] ($W * $H)
    for ($i = 0; $i -lt ($W * $H); $i++) { $lum[$i] = $r.Px[$i * 4] }
    $blobSize = 0
    $mask = [R6Shape.Sh]::Largest(($lum | ForEach-Object { $_ -gt 128 }), $W, $H, [ref]$blobSize)
    $aspect = 0.0
    $sig = [R6Shape.Sh]::Normalize($mask, $W, $H, $N, [ref]$aspect)
    $rows += [pscustomobject]@{ Az = [Math]::Round($az, 1); El = [Math]::Round($el, 1); Aspect = [Math]::Round($aspect, 3); Px = $blobSize; Sig = ($sig -join ',') }
  }
}
Write-Host ("rendered {0} views in {1:N1}s" -f $rows.Count, $t0.Elapsed.TotalSeconds)
if ($Out) {
  $rows | Export-Csv -Path $Out -NoTypeInformation
  Write-Host ("signatures -> " + $Out)
}
