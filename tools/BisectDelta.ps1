# BisectDelta.ps1 - find which file added/changed between v0.6 and HEAD breaks the boot.
#
# METHOD (empirical, not theoretical): v0.6-text-radar is a KNOWN-GOOD boot (verified: real
# 'Game Window'). Start from a copy of that tree and layer in the HEAD version of one overlay
# file at a time, boot-testing after each layer. The first layer that breaks the boot is the
# culprit set. `-Mode add` copies the HEAD file in; `-Mode keep` removes it (i.e. keeps v0.6's).
param(
  [string]$BaseVer = 'C:\Users\libby\Default Project\mod\versions\v0.6-text-radar',
  [string]$Head    = 'C:\Users\libby\Default Project\mod\uk',
  [string[]]$Layers = @(
    'Data\INI\Weapon\UkraineWeapon.ini',
    'Data\INI\Locomotor\UkraineLocomotor.ini',
    'Data\INI\Upgrade\UkraineUpgrade.ini',
    'Data\INI\CommandButton\UkraineHandwrittenButtons.ini',
    'Data\INI\CommandSet\UkraineCommandSet.ini',
    'Data\INI\Object\UkraineFaction.ini'
  ),
  [int]$Upto = 0,
  [int]$SettleSec = 45,
  [switch]$BuildOnly
)
$ErrorActionPreference = 'Stop'
$Layers = @($Layers | ForEach-Object { $_ -split ',' } | Where-Object { $_ } | ForEach-Object { $_.Trim() })

$work = 'C:\Users\libby\Default Project\mod\work\bis-tree'
if (Test-Path $work) { Remove-Item $work -Recurse -Force }
Copy-Item $BaseVer $work -Recurse -Force

$n = 0
foreach ($rel in $Layers) {
  $n++
  if ($Upto -gt 0 -and $n -gt $Upto) { break }
  $src = Join-Path $Head $rel
  $dst = Join-Path $work $rel
  if (-not (Test-Path $src)) { "  [$n] SKIP (no HEAD file): $rel"; continue }
  New-Item -ItemType Directory -Force (Split-Path $dst -Parent) | Out-Null
  Copy-Item $src $dst -Force
  "  [$n] layered HEAD: $rel"
}

& powershell -NoProfile -ExecutionPolicy Bypass -File 'C:\Users\libby\Default Project\tools\BigPack.ps1' -OutPath 'C:\Users\libby\Default Project\mod\work\bis-tree.big' -OverlayDir $work | Out-Null
"packed: mod\work\bis-tree.big"
if ($BuildOnly) { exit 0 }

$boot = & powershell -NoProfile -ExecutionPolicy Bypass -File 'C:\Users\libby\Default Project\tools\BisectBoot.ps1' -BaseBig 'C:\Users\libby\Default Project\mod\work\bis-tree.big' -Clear -SettleSec $SettleSec 2>&1
$res = ($boot | Select-String 'RESULT:').Line
$win = ($boot | Select-String 'gameWindow=').Line
"$win"
"$res"
