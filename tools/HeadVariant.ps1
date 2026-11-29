# HeadVariant.ps1 - boot-test HEAD (mod\uk) with one file replaced. Adds no new logic;
# it exists so each Eva.ini slice can be tested with one short command.
param(
  [Parameter(Mandatory=$true)][string]$RelPath,
  [Parameter(Mandatory=$true)][string]$SrcFile,
  [Parameter(Mandatory=$true)][string]$Tag,
  [int]$Reps = 2,
  [int]$TimeoutSec = 80
)
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$t = Join-Path $w "mod\work\hv-$Tag"
Remove-Item $t -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $t | Out-Null
robocopy (Join-Path $w 'mod\uk') $t /E /NFL /NDL /NJH /NJS /NP | Out-Null
Get-ChildItem $t -Recurse -File | Where-Object { $_.Name -match '\.bak' } | Remove-Item -Force -ErrorAction SilentlyContinue
$dst = Join-Path $t $RelPath
New-Item -ItemType Directory -Force (Split-Path $dst -Parent) | Out-Null
Copy-Item $SrcFile $dst -Force
$big = Join-Path $w "mod\work\hv-$Tag.big"
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\BigPack.ps1') -OutPath $big -OverlayDir $t | Out-Null
$o = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\BootTest.ps1') -Big $big -Reps $Reps -TimeoutSec $TimeoutSec 2>&1
$v = (($o | Select-String 'RESULT:').Line) -replace 'RESULT:\s*', ''
$tl = (($o | Select-String 'tally:').Line)
"{0,-40} {1,-12} {2}" -f $Tag, $v, $tl
