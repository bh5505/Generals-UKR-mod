# r6-sig.ps1 - print the normalised silhouette signature of one image as ASCII (shape-only). ASCII only.
param([Parameter(Mandatory=$true)][string]$Path, [int]$N = 32, [string]$Method = 'otsu')
$ErrorActionPreference='Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not ('R6Img.Img' -as [type])) {
  Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
}
if (-not ('R6Shape.Sh' -as [type])) {
  Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Shape.cs'))) -ReferencedAssemblies @('System','System.Core') -Language CSharp
}
$im = [R6Img.Img]::Load((Resolve-Path $Path).Path)
$lum = $im.LumArray()
Write-Host ("FILE " + [IO.Path]::GetFileName($Path) + "  " + $im.W + "x" + $im.H)
if ($Method -eq 'otsu') {
  $mask = [R6Shape.Sh]::Front($lum, $im.W, $im.H)
} else {
  $bg = [R6Img.Sil]::BackgroundFill($im, 34)
  $mask = New-Object bool[] ($im.W * $im.H)
  for ($i = 0; $i -lt $mask.Length; $i++) { $mask[$i] = -not $bg[$i] }
  $sz = 0
  $mask = [R6Shape.Sh]::Largest($mask, $im.W, $im.H, [ref]$sz)
}
$b = [R6Shape.Sh]::Bounds($mask, $im.W, $im.H)
$cnt = 0; foreach ($v in $mask) { if ($v) { $cnt++ } }
Write-Host ("bbox {0},{1}..{2},{3}  {4}x{5}  px={6}" -f $b.X0,$b.Y0,$b.X1,$b.Y1,$b.W,$b.H,$cnt)
$aspect = 0.0
$sig = [R6Shape.Sh]::Normalize($mask, $im.W, $im.H, $N, [ref]$aspect)
Write-Host ("aspect {0:N3}" -f $aspect)
Write-Host ([R6Shape.Sh]::Ascii($sig, $N))
