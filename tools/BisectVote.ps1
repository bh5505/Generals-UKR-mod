# BisectVote.ps1 - definitive per-file bisect with repeat voting.
#
# The boot harness is measurably non-deterministic (a known-good tree alternates
# BOOTED / INCONCLUSIVE). A single sample is therefore worthless. This script runs each
# variant N times and reports the vote, so a flaky INCONCLUSIVE cannot masquerade as a
# verdict, and a real crash cannot be dismissed as noise.
param(
  [int]$Reps = 3,
  [int]$SettleSec = 40,
  [string]$BaseVer = 'C:\Users\libby\Default Project\mod\versions\v0.6-text-radar',
  [string]$Head    = 'C:\Users\libby\Default Project\mod\uk'
)
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'

$candidates = @(
  'Data\INI\Weapon\UkraineWeapon.ini',
  'Data\INI\Locomotor\UkraineLocomotor.ini',
  'Data\INI\Upgrade\UkraineUpgrade.ini',
  'Data\INI\CommandButton\UkraineHandwrittenButtons.ini',
  'Data\INI\CommandSet\UkraineCommandSet.ini',
  'Data\INI\Object\UkraineFaction.ini'
)

function Build-Tree([string]$onlyRel) {
  $work = Join-Path $w 'mod\work\bv'
  if (Test-Path $work) { Remove-Item $work -Recurse -Force }
  Copy-Item $BaseVer $work -Recurse -Force
  if ($onlyRel) {
    $src = Join-Path $Head $onlyRel
    $dst = Join-Path $work $onlyRel
    New-Item -ItemType Directory -Force (Split-Path $dst -Parent) | Out-Null
    Copy-Item $src $dst -Force
  }
  $big = Join-Path $w 'mod\work\bv.big'
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\BigPack.ps1') -OutPath $big -OverlayDir $work | Out-Null
  return $big
}

function Vote([string]$label) {
  $tally = @{ BOOTED = 0; CRASHED = 0; INCONCLUSIVE = 0 }
  for ($i = 1; $i -le $Reps; $i++) {
    $o = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\BisectBoot.ps1') -BaseBig (Join-Path $w 'mod\work\bv.big') -Clear -SettleSec $SettleSec 2>&1
    $r = ($o | Select-String 'RESULT:').Line
    if (-not $r) { $tally['INCONCLUSIVE']++; continue }
    if ($r -match 'BOOTED') { $tally['BOOTED']++ }
    elseif ($r -match 'CRASHED') { $tally['CRASHED']++ }
    else { $tally['INCONCLUSIVE']++ }
  }
  $verdict = if ($tally['CRASHED'] -gt 0 -and $tally['BOOTED'] -eq 0) { 'BROKEN' }
             elseif ($tally['BOOTED'] -gt 0 -and $tally['CRASHED'] -eq 0) { 'ok' }
             else { 'MIXED' }
  '{0,-52} booted={1} crashed={2} inconcl={3}  -> {4}' -f $label, $tally['BOOTED'], $tally['CRASHED'], $tally['INCONCLUSIVE'], $verdict
}

'=== control: v0.6 with nothing layered ==='
Build-Tree $null | Out-Null
Vote 'CONTROL v0.6 baseline'

foreach ($rel in $candidates) {
  if (-not (Test-Path (Join-Path $Head $rel))) { '  skip (absent): ' + $rel; continue }
  Build-Tree $rel | Out-Null
  Vote ('v0.6 + HEAD ' + (Split-Path $rel -Leaf))
}
