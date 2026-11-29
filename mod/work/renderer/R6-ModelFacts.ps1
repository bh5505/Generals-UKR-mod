# R6-ModelFacts.ps1 - what the mod's "T-64" / "T-72" / "Abrams" models actually are.
# Reports mesh names, texture names, triangle counts and bounding boxes so the fidelity
# argument rests on measurements rather than opinion. Writes nothing outside mod\work\renderer.
param([string[]]$Models = @('UKRL1TANK.w3d','UKRL2TANK.w3d','UKRE1LEO.w3d','UKRV1TECH.w3d','UKRM1MAR.w3d'))
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$w3dDir = Join-Path $root 'mod\uk\Art\W3D'

$rows = @()
foreach ($m in $Models) {
  $p = Join-Path $w3dDir $m
  if (-not (Test-Path $p)) { Write-Host ("MISSING $m"); continue }
  $md = [W3DRenderLib.ModelData]::LoadW3D($p)
  $tris = 0; $verts = 0; $meshes = $md.Meshes.Count
  $minx=1e9;$miny=1e9;$minz=1e9;$maxx=-1e9;$maxy=-1e9;$maxz=-1e9
  $texSet = New-Object 'System.Collections.Generic.HashSet[string]'
  $meshNames = @()
  foreach ($me in $md.Meshes) {
    $tris += [int]($me.A.Length)
    $verts += [int]($me.X.Length)
    $meshNames += $me.Name
    foreach ($t in $me.TexNames) { if ($t) { [void]$texSet.Add($t) } }
    for ($i = 0; $i -lt $me.X.Length; $i++) {
      $x = $me.WX[$i]; $y = $me.WY[$i]; $z = $me.WZ[$i]
      if ($x -lt $minx) { $minx = $x }; if ($x -gt $maxx) { $maxx = $x }
      if ($y -lt $miny) { $miny = $y }; if ($y -gt $maxy) { $maxy = $y }
      if ($z -lt $minz) { $minz = $z }; if ($z -gt $maxz) { $maxz = $z }
    }
  }
  $dx = $maxx - $minx; $dy = $maxy - $miny; $dz = $maxz - $minz
  $rows += [pscustomobject]@{
    model = $m; meshes = $meshes; tris = $tris; verts = $verts
    spanX = [math]::Round($dx,2); spanY = [math]::Round($dy,2); spanZ = [math]::Round($dz,2)
    aspect_L_over_H = [math]::Round($dx / [math]::Max($dz, 0.001), 2)
    textures = ($texSet.Count)
    meshnames = ($meshNames -join ' ')
  }
  Write-Host ('--- ' + $m + ' ---')
  Write-Host ('  meshes={0} tris={1} verts={2} span=({3:N2},{4:N2},{5:N2}) L/H={6:N2}' -f $meshes,$tris,$verts,$dx,$dy,$dz,($dx/[math]::Max($dz,0.001)))
  Write-Host ('  mesh names: ' + ($meshNames -join ', '))
  Write-Host ('  textures  : ' + (($texSet | Sort-Object) -join ', '))
}
$rows | Export-Csv -Path (Join-Path $root 'mod\work\renderer\model-facts.csv') -NoTypeInformation -Encoding ASCII
Write-Host ''
Write-Host 'wrote mod\work\renderer\model-facts.csv'
