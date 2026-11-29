# probeuv.ps1 - call the renderer lib's own loader and report the U/V arrays it actually holds
# for each mesh. This separates "bad file data" from "bad interpolation".
param([Parameter(Mandatory=$true)][string]$Model)
$ErrorActionPreference='Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$guard = 0
while ($guard -lt 10 -and -not (Test-Path (Join-Path $root 'tools\W3DRender.ps1'))) { $root = Split-Path -Parent $root; $guard++ }
. (Join-Path $root 'tools\W3DRender.ps1')

$md = [W3DRenderLib.ModelData]::LoadW3D((Resolve-Path $Model).Path)
Write-Host ("=== " + [IO.Path]::GetFileName($Model))
Write-Host ("meshes: " + $md.Meshes.Count)
Write-Host ("{0,-18} {1,6} {2,6} {3,6} {4,10} {5,10} {6,10} {7,10}" -f 'MESH','verts','tris','UVn','uMin','uMax','vMin','vMax')
foreach ($m in $md.Meshes) {
  $uvn = 0
  if ($m.U -ne $null) { $uvn = $m.U.Length }
  $uMin = 0.0; $uMax = 0.0; $vMin = 0.0; $vMax = 0.0
  if ($uvn -gt 0) {
    $uMin = ($m.U | Measure-Object -Minimum).Minimum
    $uMax = ($m.U | Measure-Object -Maximum).Maximum
    $vMin = ($m.V | Measure-Object -Minimum).Minimum
    $vMax = ($m.V | Measure-Object -Maximum).Maximum
  }
  Write-Host ("{0,-18} {1,6} {2,6} {3,6} {4,10:N3} {5,10:N3} {6,10:N3} {7,10:N3}" -f `
    $m.Name, $m.X.Length, $m.A.Length, $uvn, $uMin, $uMax, $vMin, $vMax)
}
