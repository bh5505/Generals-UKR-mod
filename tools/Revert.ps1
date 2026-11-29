# Revert.ps1 - restore the ship tree to a version snapshot, then redeploy.
# Sources/intermediates in mod\work are left untouched, so a reverted batch can be re-run.
param(
  [Parameter(Mandatory=$true)][string]$Tag,
  [string]$ShipDir = 'C:\Users\libby\Default Project\mod\uk',
  [string]$VerDir  = 'C:\Users\libby\Default Project\mod\versions',
  [switch]$NoDeploy
)
$ErrorActionPreference = 'Stop'
$src = Join-Path $VerDir $Tag
if (-not (Test-Path $src)) {
  'available versions:'
  if (Test-Path $VerDir) { Get-ChildItem $VerDir -Directory | ForEach-Object { '   ' + $_.Name } }
  throw "version '$Tag' not found"
}

# safety: snapshot the current live tree first so a revert is itself reversible
$safety = 'pre-revert-' + (Get-Date).ToString('yyyyMMdd-HHmmss')
$safetyDir = Join-Path $VerDir $safety
New-Item -ItemType Directory -Force $safetyDir | Out-Null
Copy-Item (Join-Path $ShipDir '*') $safetyDir -Recurse -Force
"safety snapshot of current tree -> $safetyDir"

# wipe ship tree contents (keep the directory)
Get-ChildItem $ShipDir -Force | ForEach-Object { Remove-Item $_.FullName -Recurse -Force }
# restore snapshot (skip its manifest)
Get-ChildItem $src -Force | Where-Object { $_.Name -ne 'manifest.txt' } | ForEach-Object {
  Copy-Item $_.FullName (Join-Path $ShipDir $_.Name) -Recurse -Force
}
$n = (Get-ChildItem $ShipDir -Recurse -File).Count
"restored '$Tag' -> $ShipDir ($n files)"

if (-not $NoDeploy) {
  powershell -NoProfile -ExecutionPolicy Bypass -File 'C:\Users\libby\Default Project\tools\DeployMod.ps1' -SkipShortcut 2>&1 |
    ForEach-Object { '   ' + $_ }
}
