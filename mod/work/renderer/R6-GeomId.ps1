# R6-GeomId.ps1 - are the "T-64" and "T-72" models the same geometry?
# Hashes each mesh's WORLD vertex positions and triangle indices (names excluded).
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$w3dDir = Join-Path $root 'mod\uk\Art\W3D'

function Get-GeomKey($mesh) {
  $sb = New-Object System.Text.StringBuilder
  for ($i = 0; $i -lt $mesh.X.Length; $i++) {
    [void]$sb.Append(('{0:F4},{1:F4},{2:F4};' -f $mesh.WX[$i], $mesh.WY[$i], $mesh.WZ[$i]))
  }
  [void]$sb.Append('|')
  for ($i = 0; $i -lt $mesh.A.Length; $i++) {
    [void]$sb.Append(('{0},{1},{2};' -f $mesh.A[$i], $mesh.B[$i], $mesh.C[$i]))
  }
  $sha = [System.Security.Cryptography.SHA256]::Create()
  $h = $sha.ComputeHash([Text.Encoding]::ASCII.GetBytes($sb.ToString()))
  $sha.Dispose()
  return (-join ($h | ForEach-Object { $_.ToString('x2') })).Substring(0,16)
}

$res = @{}
foreach ($m in @('UKRL1TANK.w3d','UKRL2TANK.w3d')) {
  $md = [W3DRenderLib.ModelData]::LoadW3D((Join-Path $w3dDir $m))
  $keys = @()
  foreach ($me in ($md.Meshes | Sort-Object Name)) { $keys += (Get-GeomKey $me) }
  $all = ($keys | Sort-Object) -join ','
  $sha = [System.Security.Cryptography.SHA256]::Create()
  $h = $sha.ComputeHash([Text.Encoding]::ASCII.GetBytes($all)); $sha.Dispose()
  $fileKey = (-join ($h | ForEach-Object { $_.ToString('x2') })).Substring(0,16)
  $res[$m] = $fileKey
  Write-Host ('{0,-16} geometry-fingerprint={1}  meshes={2}' -f $m, $fileKey, $md.Meshes.Count)
  Write-Host ('   per-mesh: ' + (($keys | Sort-Object) -join ' '))
}
Write-Host ''
$a = $res['UKRL1TANK.w3d']; $b = $res['UKRL2TANK.w3d']
if ($a -eq $b) {
  Write-Host 'RESULT: UKRL1TANK (labelled T-64) and UKRL2TANK (labelled T-72) are GEOMETRICALLY IDENTICAL.'
  Write-Host '        Vertex positions and triangle indices match exactly; only mesh/HLOD names differ.'
} else {
  Write-Host 'RESULT: geometries DIFFER.'
}
