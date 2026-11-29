# BarracksInventory.ps1 - full name inventory for barracks + EG W3D files
$ErrorActionPreference = 'Stop'
$d = 'C:\Users\libby\Default Project\mod\work\w3dextract2\Art\W3D'
$files = @()
Get-ChildItem "$d\UBBarr*.W3D" -File | ForEach-Object { $files += $_.Name }
$files | Sort-Object | ForEach-Object {
  $f = $_
  $out = "C:\Users\libby\Default Project\mod\work\insp-$f.txt"
  if (-not (Test-Path $out)) {
    powershell -NoProfile -ExecutionPolicy Bypass -File 'C:\Users\libby\Default Project\tools\W3DInspect.ps1' -Path (Join-Path $d $f) -OutFile $out | Out-Null
  }
  $hlod = (Select-String -Path $out -Pattern "HLOD NAME='([^']+)'" | ForEach-Object { $_.Matches[0].Groups[1].Value }) -join ','
  $anim = (Select-String -Path $out -Pattern "ANIM HEADER  V=\d+ NAME='([^']+)'" | ForEach-Object { $_.Matches[0].Groups[1].Value }) -join ','
  $meshes = (Select-String -Path $out -Pattern "MESH NAME='([^']+)' CONTAINER='([^']+)' .*Tris=(\d+)" | ForEach-Object {
    $m = $_.Matches[0]
    "{0}({1})" -f $m.Groups[1].Value, $m.Groups[3].Value
  }) -join ','
  $tex = (Select-String -Path $out -Pattern "TEXTURE NAME='([^']+)'" | ForEach-Object { $_.Matches[0].Groups[1].Value } | Sort-Object -Unique) -join ','
  "### $f"
  "  HLOD: $hlod"
  "  ANIM: $anim"
  "  MESH: $meshes"
  "  TEX : $tex"
}
