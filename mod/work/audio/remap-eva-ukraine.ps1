# remap-eva-ukraine.ps1 - re-point the 4 Ukraine sides' EvaEvent SideSounds rows
# from retail GLA clips to our EvaUkr_* DialogEvents.
#
# LANE: L9 (audio-lead owns Eva.ini / Speech INIs).
#
# WHY: Eva.ini was wired with EvaUkr_* for only part of the 49 EvaEvent blocks.
# Across the 4 Ukraine sides 68 rows still pointed at GLA clips, and the 4 sides
# disagreed with each other (21 / 19 / 11 / 17 retail rows). That inconsistency
# alone is a player-visible bug: switching general changes which events are Ukrainian.
#
# SAFETY (learned from the boot crash that cost a whole session):
#  - Never touches an "End" line. Only lines matching ^\s+Sounds\s*=\s*\S+$ inside a
#    SideSounds block whose Side is one of the 4 Ukraine sides are rewritten.
#  - Asserts total line count is unchanged before/after.
#  - Asserts every rewritten target is a defined DialogEvent AND has a WAV on disk.
#  - Preserves the file's CRLF line endings and writes no BOM.
#
# Usage:
#   powershell -NoProfile -File mod\work\audio\remap-eva-ukraine.ps1            # dry run
#   powershell -NoProfile -File mod\work\audio\remap-eva-ukraine.ps1 -Apply
#
# ASCII only (project rule).

param(
  [string]$EvaIni  = 'mod\uk\Data\INI\Eva.ini',
  [string]$SpeechIni = 'mod\uk\Data\INI\Speech\EvaUkrainian.ini',
  [string]$WavDir  = 'mod\uk\Data\Audio\Speech\English',
  [switch]$Apply
)
$ErrorActionPreference = 'Stop'

$root = Split-Path (Split-Path $PSScriptRoot) -Parent
$root = Split-Path $root -Parent
if (-not (Test-Path $EvaIni))   { $EvaIni    = Join-Path $root $EvaIni }
if (-not (Test-Path $SpeechIni)){ $SpeechIni = Join-Path $root $SpeechIni }
if (-not (Test-Path $WavDir))   { $WavDir   = Join-Path $root $WavDir }

$UKRAINE_SIDES = @('Ukraine','UkraineZelenskyy','UkraineHrom','UkraineMelnyk')

# Events whose Ukrainian DialogEvent does NOT follow the EvaUkr_<EventName> rule.
# All three reuse a clip that was already synthesised but never routed (orphans).
$OVERRIDE = @{
  'SuperweaponLaunched_Ally_ParticleCannon' = 'EvaUkr_SuperweaponLaunched_Ally_ParticleCannon'
  'SuperweaponLaunched_Enemy_Sneak_Attack'  = 'EvaUkr_SuperweaponLaunched_Enemy_Sneak_Attack'
  'OwnBlackLotusDetected'                   = 'EvaUkr_OwnBlackLotusDetected'
}

# ---- collect defined DialogEvents and available WAVs ----------------------
$dialog = @{}
foreach ($l in [System.IO.File]::ReadAllLines($SpeechIni)) {
  $m = [regex]::Match($l, '^\s*DialogEvent\s+(\S+)\s*$')
  if ($m.Success) { $dialog[$m.Groups[1].Value] = $true }
}
$wavs = @{}
foreach ($f in (Get-ChildItem $WavDir -File -Filter *.wav)) { $wavs[$f.BaseName] = $true }
Write-Host ("DialogEvents defined : {0}" -f $dialog.Count)
Write-Host ("EVA wavs on disk     : {0}" -f $wavs.Count)

# ---- parse Eva.ini into a state machine ----------------------------------
$lines = [System.IO.File]::ReadAllLines($EvaIni)
$origCount = $lines.Count

$curEvent = $null; $inSide = $false; $curSide = $null
$plan = @()          # line index (0-based) -> new value
$unresolved = @()
$before = @{ 'Ukraine'=0;'UkraineZelenskyy'=0;'UkraineHrom'=0;'UkraineMelnyk'=0 }
$rowsUk = @{ 'Ukraine'=0;'UkraineZelenskyy'=0;'UkraineHrom'=0;'UkraineMelnyk'=0 }

for ($i = 0; $i -lt $lines.Count; $i++) {
  $l = $lines[$i]

  $mEv = [regex]::Match($l, '^\s*EvaEvent\s+(\S+)\s*$')
  if ($mEv.Success) { $curEvent = $mEv.Groups[1].Value; $inSide = $false; $curSide = $null; continue }

  if ($l -match '^\s*SideSounds\s*$') { $inSide = $true; $curSide = $null; continue }

  if ($inSide) {
    $mS = [regex]::Match($l, '^\s*Side\s*=\s*(\S+)\s*$')
    if ($mS.Success) { $curSide = $mS.Groups[1].Value; continue }

    $mSound = [regex]::Match($l, '^(\s*Sounds\s*=\s*)(\S+)\s*$')
    if ($mSound.Success -and $curSide -and ($UKRAINE_SIDES -contains $curSide)) {
      $rowsUk[$curSide]++
      $val = $mSound.Groups[2].Value
      if ($val -notmatch '^EvaUkr' -and $val -notmatch '^NoSound') {
        $before[$curSide]++
        if ($OVERRIDE.ContainsKey($curEvent)) { $want = $OVERRIDE[$curEvent] }
        else { $want = 'EvaUkr_' + $curEvent }

        if ($dialog.ContainsKey($want) -and $wavs.ContainsKey($want)) {
          $plan += [pscustomobject]@{ Line=$i; Ev=$curEvent; Side=$curSide; Old=$val; New=$want }
        } else {
          $miss = @()
          if (-not $dialog.ContainsKey($want)) { $miss += 'no DialogEvent' }
          if (-not $wavs.ContainsKey($want))   { $miss += 'no WAV' }
          $unresolved += ("{0,-45} {1,-20} {2,-38} -> {3}  [{4}]" -f $curEvent,$curSide,$val,$want,($miss -join ', '))
        }
      }
      $curSide = $null
    }
  }
}

Write-Host ''
Write-Host '--- BEFORE (retail rows per Ukraine side) ---'
foreach ($s in $UKRAINE_SIDES) { Write-Host ("  {0,-20} rows={1,-3} retail={2}" -f $s, $rowsUk[$s], $before[$s]) }
Write-Host ''
Write-Host ("--- PLAN: {0} rows to re-point ---" -f $plan.Count)
if ($unresolved.Count -gt 0) {
  Write-Host ("--- UNRESOLVED: {0} ---" -f $unresolved.Count)
  $unresolved | ForEach-Object { Write-Host "  $_" }
} else {
  Write-Host '--- UNRESOLVED: 0 ---'
}

Write-Host ''
Write-Host '--- PER-SIDE PLAN ---'
foreach ($s in $UKRAINE_SIDES) {
  $n = @($plan | Where-Object { $_.Side -eq $s }).Count
  Write-Host ("  {0,-20} remaps={1}" -f $s, $n)
}

# ---- apply ---------------------------------------------------------------
if ($Apply) {
  if ($unresolved.Count -gt 0) { throw 'Refusing to apply: unresolved targets exist.' }
  foreach ($p in $plan) {
    $m = [regex]::Match($lines[$p.Line], '^(\s*Sounds\s*=\s*)(\S+)(\s*)$')
    if (-not $m.Success) { throw ("line {0} no longer matches: {1}" -f ($p.Line+1), $lines[$p.Line]) }
    if ($m.Groups[2].Value -ne $p.Old) { throw ("line {0} value drifted: expected {1} got {2}" -f ($p.Line+1), $p.Old, $m.Groups[2].Value) }
    $lines[$p.Line] = $m.Groups[1].Value + $p.New + $m.Groups[3].Value
  }
  if ($lines.Count -ne $origCount) { throw ("line count changed {0} -> {1}" -f $origCount, $lines.Count) }
  [System.IO.File]::WriteAllLines($EvaIni, $lines, (New-Object System.Text.UTF8Encoding($false)))
  Write-Host ''
  Write-Host ("APPLIED {0} remaps -> {1} (line count unchanged: {2})" -f $plan.Count, $EvaIni, $lines.Count)
} else {
  Write-Host ''
  Write-Host 'DRY RUN - nothing written. Re-run with -Apply.'
}
