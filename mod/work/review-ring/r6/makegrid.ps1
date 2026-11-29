# makegrid.ps1 - write a synthetic UV-grid TGA into a SCRATCH dir (never the ship tree) and
# repoint the renderer at copies of the real textures plus this grid. Diagnostic only.
param([string]$OutDir = 'mod\work\review-ring\r6\gridtex')
$ErrorActionPreference='Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not ('R6Img.Img' -as [type])) {
  Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
}
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$N = 256
$im = New-Object 'R6Img.Img'
$im.W = $N; $im.H = $N; $im.A = New-Object int[] ($N*$N); $im.Name = 'grid.tga'
for ($y = 0; $y -lt $N; $y++) {
  for ($x = 0; $x -lt $N; $x++) {
    $u = $x / ($N - 1.0); $v = $y / ($N - 1.0)
    $cu = [int][Math]::Floor($u * 16); $cv = [int][Math]::Floor($v * 16)
    $chk = (($cu + $cv) % 2) -eq 0
    # strong value + colour coding: U drives red, V drives green, checker drives blue
    $r = if ($chk) { 60 + [int]($u * 195) } else { 30 + [int]($u * 90) }
    $g = if ($chk) { 40 + [int]($v * 80) } else { 120 + [int]($v * 135) }
    $b = if ($chk) { 40 } else { 200 }
    $im.A[$y*$N+$x] = [int64]0xFF000000 -bor ($r -shl 16) -bor ($g -shl 8) -bor $b
  }
}
$im.SaveTga((Join-Path $OutDir '_uvgrid.tga'))
Write-Host ("wrote " + (Join-Path $OutDir '_uvgrid.tga'))


