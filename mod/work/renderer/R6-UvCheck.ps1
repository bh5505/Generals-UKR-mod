# R6-UvCheck.ps1 - do the mod's vehicle meshes carry usable texture coordinates?
# Prints per-mesh U/V range and how many faces have a valid texture id.
# Diagnostic only; writes nothing but stdout + a small csv under mod\work\renderer\.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$w3dDir = Join-Path $root 'mod\uk\Art\W3D'
$rows = @()
foreach ($m in @('UKRL1TANK.w3d','UKRV1TECH.w3d','UkrCmdHQ.w3d','UKRI1REBEL.w3d','UKRE1LEO.w3d')) {
  $md = [W3DRenderLib.ModelData]::LoadW3D((Join-Path $w3dDir $m))
  Write-Host ('=== ' + $m + ' ===')
  foreach ($me in $md.Meshes) {
    $n = $me.U.Length
    if ($n -eq 0) { Write-Host ('  {0,-16} NO TEXCOORDS  faces={1}' -f $me.Name, $me.A.Length); continue }
    $umin=1e9;$umax=-1e9;$vmin=1e9;$vmax=-1e9
    for ($i=0;$i -lt $n;$i++){ if($me.U[$i] -lt $umin){$umin=$me.U[$i]}; if($me.U[$i] -gt $umax){$umax=$me.U[$i]}
                               if($me.V[$i] -lt $vmin){$vmin=$me.V[$i]}; if($me.V[$i] -gt $vmax){$vmax=$me.V[$i]} }
    $texFaces = 0; foreach ($ft in $me.FaceTex) { if ($ft -ge 0) { $texFaces++ } }
    $uSpan = $umax-$umin; $vSpan = $vmax-$vmin
    Write-Host ('  {0,-16} u=[{1:N3},{2:N3}] v=[{3:N3},{4:N3}] span=({5:N3},{6:N3}) texFaces={7}/{8}' -f `
      $me.Name,$umin,$umax,$vmin,$vmax,$uSpan,$vSpan,$texFaces,$me.A.Length)
    $rows += [pscustomobject]@{ model=$m; mesh=$me.Name; uMin=[math]::Round($umin,4); uMax=[math]::Round($umax,4)
      vMin=[math]::Round($vmin,4); vMax=[math]::Round($vmax,4); texFaces=$texFaces; faces=$me.A.Length; texs=($me.TexNames -join ' ') }
  }
}
$rows | Export-Csv -Path (Join-Path $root 'mod\work\renderer\uvcheck.csv') -NoTypeInformation -Encoding ASCII
Write-Host ''
Write-Host 'wrote mod\work\renderer\uvcheck.csv'
