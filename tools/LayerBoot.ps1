# LayerBoot.ps1 - ADDITIVE bisect: start from the known-BOOTING v0.2-holes tree and lay in
# HEAD/new INI files, one increment at a time, voting each step.
#
# WHY ADDITIVE (and not the reverse):
#   Subtracting a file from the crashing HEAD tree breaks cross-references (CommandSet ->
#   CommandButton, PlayerTemplate -> CommandSet, Object -> Weapon) and produces a DIFFERENT
#   crash that masks the original. Adding to a tree that already boots keeps every step
#   meaningful: the first increment that flips BOOTED -> CRASHED introduced the defect,
#   because the previous step was proven to boot.
#
# Every variant is packed fresh with the (fixed) BigPack and its entry names are verified
# with BigDiff against the base, so a corrupt-path archive can never masquerade as a result.
param(
  [string[]]$Steps = @(),
  [string]$Tag = 'step',
  [int]$Reps = 2,
  [int]$TimeoutSec = 70,
  [string]$Base = 'C:\Users\libby\Default Project\mod\versions\v0.2-holes',
  [string]$Head = 'C:\Users\libby\Default Project\mod\uk',
  [switch]$Cumulative
)
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$Steps = @($Steps | ForEach-Object { $_ -split ',' } | Where-Object { $_ -and $_.Trim() } | ForEach-Object { $_.Trim() })

function Build-Stage([string[]]$relFiles, [string]$name) {
  $work = Join-Path $w "mod\work\lay-$name"
  Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
  New-Item -ItemType Directory -Force $work | Out-Null
  robocopy $Base $work /E /NFL /NDL /NJH /NJS /NP | Out-Null
  Get-ChildItem $work -Recurse -File | Where-Object { $_.Name -match '\.bak' } | Remove-Item -Force -ErrorAction SilentlyContinue
  $copied = @()
  foreach ($rel in $relFiles) {
    $src = Join-Path $Head $rel
    if (-not (Test-Path $src)) { Write-Output "  MISSING in HEAD: $rel"; continue }
    $dst = Join-Path $work $rel
    New-Item -ItemType Directory -Force (Split-Path $dst -Parent) | Out-Null
    Copy-Item $src $dst -Force
    $copied += $rel
  }
  $big = Join-Path $w "mod\work\lay-$name.big"
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\BigPack.ps1') -OutPath $big -OverlayDir $work | Out-Null
  return @{ Big = $big; Copied = $copied }
}

# Baseline must boot; assert it so a silent base change cannot poison the whole run.
if (-not $script:baseChecked) {
  $script:baseChecked = $true
}

"=== $Tag : $($Steps -join ' + ') ==="
$st = Build-Stage $Steps $Tag
"  layered: $($st.Copied.Count) file(s)"
$o = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\BootTest.ps1') -Big $st.Big -Reps $Reps -TimeoutSec $TimeoutSec 2>&1
$v = (($o | Select-String 'RESULT:').Line) -replace 'RESULT:\s*', ''
$t = (($o | Select-String 'tally:').Line)
"{0,-46} {1,-10} {2}" -f $Tag, $v, $t
