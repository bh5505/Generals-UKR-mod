# r6-match.ps1 - score a candidate image's silhouette against a sweep grid; report the best
# matching viewpoint and the shape IoU. ASCII only.
param(
  [Parameter(Mandatory=$true)][string]$SweepCsv,
  [string]$List = '',
  [string]$Paths = '',
  [int]$N = 32
)
$ErrorActionPreference='Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not ('R6Img.Img' -as [type])) {
  Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
}
if (-not ('R6Shape.Sh' -as [type])) {
  Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Shape.cs'))) -ReferencedAssemblies @('System','System.Core') -Language CSharp
}

$grid = @()
foreach ($r in (Import-Csv $SweepCsv)) {
  $sig = $r.Sig -split ',' | ForEach-Object { [double]$_ }
  $grid += [pscustomobject]@{ Az = [double]$r.Az; El = [double]$r.El; Aspect = [double]$r.Aspect; Sig = [double[]]$sig }
}
Write-Host ("grid: {0} views" -f $grid.Count)

$files = @()
if ($List) { foreach ($ln in [IO.File]::ReadLines($List)) { if ($ln.Trim()) { $files += $ln.Trim() } } }
elseif ($Paths) { $files = $Paths -split ',' }

Write-Host ""
Write-Host ("{0,-20} {1,-8} {2,-8} {3,-7} {4,-7} {5,-7} {6}" -f 'FILE','bestAz','bestEl','IoU','aspectI','aspectM','top3')
foreach ($f in $files) {
  $im = [R6Img.Img]::Load((Resolve-Path $f).Path)
  $lum = $im.LumArray()
  $mask = [R6Shape.Sh]::Front($lum, $im.W, $im.H)
  $aspect = 0.0
  $sig = [R6Shape.Sh]::Normalize($mask, $im.W, $im.H, $N, [ref]$aspect)
  $scored = @()
  foreach ($g in $grid) {
    $iou = [R6Shape.Sh]::SoftIoU($sig, $g.Sig)
    $scored += [pscustomobject]@{ Az = $g.Az; El = $g.El; IoU = $iou; Aspect = $g.Aspect }
  }
  $sorted = $scored | Sort-Object -Property IoU -Descending
  $best = $sorted[0]
  $top3 = ($sorted | Select-Object -First 3 | ForEach-Object { "{0:N0}/{1:N0}:{2:N3}" -f $_.Az, $_.El, $_.IoU }) -join '  '
  Write-Host ("{0,-20} {1,-8:N0} {2,-8:N0} {3,-7:N3} {4,-7:N3} {5,-7:N3} {6}" -f `
    [IO.Path]::GetFileName($f), $best.Az, $best.El, $best.IoU, $aspect, $best.Aspect, $top3)
}
