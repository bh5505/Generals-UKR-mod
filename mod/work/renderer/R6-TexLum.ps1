# R6-TexLum.ps1 - mean luminance of every texture a subject's meshes actually use.
# Answers: is the render dark because the TOOL lights badly, or because the ATLASES are dark?
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $root 'mod\work\renderer\R6Images.cs'))) -ReferencedAssemblies @('System','System.Drawing','System.Core') -Language CSharp
$w3dDir = Join-Path $root 'mod\uk\Art\W3D'
$texDir = Join-Path $root 'mod\uk\Art\Textures'

$cache = @{}
foreach ($m in @('UKRL1TANK.w3d','UKRV1TECH.w3d','UKRE1LEO.w3d','UKRI1REBEL.w3d','UkrCmdHQ.w3d')) {
  $md = [W3DRenderLib.ModelData]::LoadW3D((Join-Path $w3dDir $m))
  Write-Host ('=== ' + $m + ' ===')
  $meshTex = @{}
  foreach ($me in $md.Meshes) {
    # the texture actually bound: first entry of the mesh's table that faces reference
    $used = New-Object 'System.Collections.Generic.HashSet[int]'
    foreach ($ft in $me.FaceTex) { if ($ft -ge 0) { [void]$used.Add($ft) } }
    $names = @()
    foreach ($i in $used) { if ($i -lt $me.TexNames.Length) { $names += $me.TexNames[$i] } }
    if ($names.Count -eq 0 -and $me.TexNames.Length -gt 0) { $names += $me.TexNames[0] }
    Write-Host ('  {0,-16} faces={1,-4} tex={2}' -f $me.Name, $me.A.Length, ($names -join ','))
    foreach ($t in $names) { $meshTex[$t] = 1 }
  }
  Write-Host '  -- texture means --'
  foreach ($t in ($meshTex.Keys | Sort-Object)) {
    if ($cache.ContainsKey($t)) { Write-Host ('    {0,-26} {1}' -f $t, $cache[$t]); continue }
    $p = Join-Path $texDir $t
    $alt = [IO.Path]::ChangeExtension($p, '.dds')
    $path = $null
    if (Test-Path $p) { $path = $p } elseif (Test-Path $alt) { $path = $alt }
    if ($path -eq $null) { Write-Host ('    {0,-26} MISSING' -f $t); $cache[$t]='MISSING'; continue }
    if ($path -like '*.dds') { Write-Host ('    {0,-26} DDS (skipped)' -f $t); $cache[$t]='DDS'; continue }
    $tw2=0;$th2=0
    $px = [R6Images]::ReadTgaTopDown($path,[ref]$tw2,[ref]$th2)
    $sum=0.0; $n=$tw2*$th2
    for($i=0;$i -lt $n;$i++){ $o=$i*4; $sum += 0.299*$px[$o]+0.587*$px[$o+1]+0.114*$px[$o+2] }
    $mean = $sum/$n
    $txt = ('mean={0,6:N1}  {1}x{2}' -f $mean,$tw2,$th2)
    Write-Host ('    {0,-26} {1}' -f $t, $txt)
    $cache[$t] = $txt
  }
}
