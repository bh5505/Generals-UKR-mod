# R04-Compile.ps1 - compile-check the renderer and do ONE render, printing the exact error.
param([int]$Bands = 4, [string]$Model = 'mod\uk\Art\W3D\UKRY1HIMARS.w3d')
$ErrorActionPreference = 'Stop'
try {
  Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'W3DRenderLib.cs'))) -ReferencedAssemblies @('System','System.Core') -Language CSharp
  Write-Host 'COMPILE: OK'
} catch {
  Write-Host ('COMPILE FAIL: ' + $_.Exception.Message)
  $inner = $_.Exception.InnerException
  while ($inner) { Write-Host ('  inner: ' + $inner.Message); $inner = $inner.InnerException }
  exit 1
}
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
try {
  $r = Invoke-W3DRender -Model $Model -TexDir 'mod\uk\Art\Textures' -W 240 -H 192 -Bands $Bands -SpecK 0.35 -Smooth 1 -BgTone 1 -UpBias 0.55
  Write-Host ('RENDER: OK faces=' + $r.Faces + ' notes=' + $r.Notes)
} catch {
  Write-Host ('RENDER FAIL: ' + $_.Exception.Message)
  $inner = $_.Exception.InnerException
  while ($inner) { Write-Host ('  inner: ' + $inner.Message); $inner = $inner.InnerException }
  exit 1
}

