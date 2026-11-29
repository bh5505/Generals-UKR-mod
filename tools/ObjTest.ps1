# ObjTest.ps1 - boot-test a candidate UkraineFaction.ini against a fixed supporting tree.
#
# The supporting tree is v0.3's, minus the object INI, plus the candidate object INI.
# This isolates object-INI changes from every other file, which is what the block bisect needs.
param(
  [Parameter(Mandatory=$true)][string]$Ini,
  [int]$Reps = 1,
  [int]$TimeoutSec = 70,
  [string]$Support = 'C:\Users\libby\Default Project\mod\versions\v0.3-art-complete',
  [string]$WorkDir = 'C:\Users\libby\Default Project\mod\work\objsupport',
  [string]$Tag = 'cand'
)
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'

# Build the support tree once.
if (-not (Test-Path (Join-Path $WorkDir 'Data\INI\CommandSet\UkraineCommandSet.ini'))) {
  Remove-Item $WorkDir -Recurse -Force -ErrorAction SilentlyContinue
  New-Item -ItemType Directory -Force $WorkDir | Out-Null
  robocopy $Support $WorkDir /E /NFL /NDL /NJH /NJS /NP | Out-Null
  Get-ChildItem $WorkDir -Recurse -File | Where-Object { $_.Name -match '\.bak' } | Remove-Item -Force
}
Copy-Item $Ini (Join-Path $WorkDir 'Data\INI\Object\UkraineFaction.ini') -Force

$big = Join-Path $w "mod\work\obj-$Tag.big"
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\BigPack.ps1') -OutPath $big -OverlayDir $WorkDir | Out-Null
$o = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\BootTest.ps1') -Big $big -Reps $Reps -TimeoutSec $TimeoutSec 2>&1
$v = (($o | Select-String 'RESULT:').Line) -replace 'RESULT:\s*', ''
$t = (($o | Select-String 'tally:').Line)
"{0,-34} {1,-10} {2}" -f $Tag, $v, $t
