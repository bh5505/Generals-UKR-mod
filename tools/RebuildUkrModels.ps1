# RebuildUkrModels.ps1 - apply UKR_ texture renames to the 12 CC models (child processes, no scope sharing).
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$srcDir = Join-Path $w 'mod\work\w3dpout'
$dstDir = Join-Path $w 'mod\uk\Art\W3D'
$mapFile = Join-Path $w 'mod\work\ukr_texmap.tsv'

$namesOut = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\TextureNames.ps1') -Dir $srcDir
$names = @()
foreach ($l in $namesOut) {
  if ($l -match '^(\S+\.tga)\b') { if ($names -notcontains $matches[1]) { $names += $matches[1] } }
}
"unique texture names: $($names.Count)"
if ($names.Count -lt 40) { throw "unexpected name count" }

$lines = @()
foreach ($n in $names) { $lines += ($n + "`tUKR_" + $n) }
[System.IO.File]::WriteAllLines($mapFile, $lines, (New-Object System.Text.UTF8Encoding $false))
"map written: $mapFile"

foreach ($f in (Get-ChildItem (Join-Path $srcDir '*.w3d') -File | Sort-Object Name)) {
  $outPath = Join-Path $dstDir $f.Name
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\W3DRebuild.ps1') -Src $f.FullName -Dst $outPath -MapFile $mapFile
}
"done: $(Get-ChildItem $dstDir -Filter *.w3d | Measure-Object).Count files in $dstDir"
