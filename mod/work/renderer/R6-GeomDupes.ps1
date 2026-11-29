# R6-GeomDupes.ps1 - global duplicate-geometry scan over every UKR model.
# This is the job the rasterizer is uniquely good at: it already loads and deforms the
# geometry, so it can answer "do two objects that should look different actually differ?"
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$w3dDir = Join-Path $root 'mod\uk\Art\W3D'

function Get-GeomKey($mesh) {
  $sb = New-Object System.Text.StringBuilder
  for ($i = 0; $i -lt $mesh.X.Length; $i++) {
    [void]$sb.Append(('{0:F3},{1:F3},{2:F3};' -f $mesh.WX[$i], $mesh.WY[$i], $mesh.WZ[$i]))
  }
  [void]$sb.Append('|')
  for ($i = 0; $i -lt $mesh.A.Length; $i++) {
    [void]$sb.Append(('{0},{1},{2};' -f $mesh.A[$i], $mesh.B[$i], $mesh.C[$i]))
  }
  $sha = [System.Security.Cryptography.SHA256]::Create()
  $h = $sha.ComputeHash([Text.Encoding]::ASCII.GetBytes($sb.ToString())); $sha.Dispose()
  return (-join ($h | ForEach-Object { $_.ToString('x2') })).Substring(0,16)
}

$map = @{}
$files = Get-ChildItem $w3dDir -Filter '*.w3d' -File | Sort-Object Name
Write-Host ('scanning ' + $files.Count + ' models...')
foreach ($f in $files) {
  try { $md = [W3DRenderLib.ModelData]::LoadW3D($f.FullName) } catch { Write-Host ('  load failed: ' + $f.Name); continue }
  if ($md.Meshes.Count -eq 0) { continue }
  $keys = @()
  $tris = 0
  foreach ($me in ($md.Meshes | Sort-Object Name)) { $keys += (Get-GeomKey $me); $tris += [int]$me.A.Length }
  $all = (($keys | Sort-Object) -join ',')
  $sha = [System.Security.Cryptography.SHA256]::Create()
  $h = $sha.ComputeHash([Text.Encoding]::ASCII.GetBytes($all)); $sha.Dispose()
  $fp = (-join ($h | ForEach-Object { $_.ToString('x2') })).Substring(0,16)
  if (-not $map.ContainsKey($fp)) { $map[$fp] = @() }
  $map[$fp] += [pscustomobject]@{ file=$f.Name; tris=$tris; meshes=$md.Meshes.Count }
}

Write-Host ''
Write-Host '=== duplicate-geometry groups (2+ files, identical verts+tris) ==='
$groups = 0; $dupeFiles = 0
foreach ($k in $map.Keys) {
  if ($map[$k].Count -lt 2) { continue }
  $groups++
  $dupeFiles += $map[$k].Count
  Write-Host ('  group ' + $k + '  (' + $map[$k][0].tris + ' tris, ' + $map[$k][0].meshes + ' meshes)')
  foreach ($e in $map[$k]) { Write-Host ('      ' + $e.file) }
}
Write-Host ''
Write-Host ('groups: ' + $groups + '   files involved: ' + $dupeFiles + ' of ' + $files.Count)
