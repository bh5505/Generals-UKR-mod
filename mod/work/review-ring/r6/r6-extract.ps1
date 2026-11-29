# r6-extract.ps1 - extract the shipped portrait cells (ukr_port_*.tga 128x128, [0,0]-[120,96])
# so the review compares what is ACTUALLY in the game, not my working copies.
param([string]$OutDir = 'mod\work\review-ring\r6\shipped')
$ErrorActionPreference='Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not ('R6Img.Img' -as [type])) {
  Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
}
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$names = @('t64','t72','abrams','trophy','cmdcenter','officershouse','shtab','ccrear')
foreach ($n in $names) {
  $p = 'mod\uk\Art\Textures\ukr_port_' + $n + '.tga'
  if (-not (Test-Path $p)) { Write-Host ("MISSING " + $p); continue }
  $im = [R6Img.Img]::Load((Resolve-Path $p).Path)
  $c = New-Object 'R6Img.Img'
  $c.W = 120; $c.H = 96; $c.A = New-Object int[] (120*96); $c.Name = ('shipped_' + $n + '.png')
  for ($y = 0; $y -lt 96; $y++) { for ($x = 0; $x -lt 120; $x++) { $c.A[$y*120+$x] = $im.A[$y*$im.W+$x] } }
  $c.SavePng((Join-Path $OutDir ('shipped_' + $n + '.png')))
  Write-Host ("{0,-22} {1}x{2} -> {3}x{4}" -f ('ukr_port_'+$n+'.tga'), $im.W, $im.H, 120, 96)
}
