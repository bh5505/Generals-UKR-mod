# CheckOrphans.ps1 - find "orphan token" corruption in UkraineMod INI files.
#
# THE DEFECT CLASS (causally proven via tools\BlockSplice + injected control):
#   A field line loses its "Key =" prefix and is left as a bare token, e.g. in v0.3
#       Model = None   ->  NONEUKRHOLE
#       Model = UKRHOLE ->  SOLD SNOWUKRHOLE      (two tokens, no '=')
#   INI field parsing (INI.cpp:1539, findFieldParse) looks the first token up in the
#   current block's field table. On a miss it only DEBUG_CRASHes -- compiled out in
#   release -- and skips the line. So the field is SILENTLY LOST, no parse error is
#   raised, and every static gate still passes. A W3DModelDraw ConditionState left
#   without a model crashes the client during initialisation.
#
# DISCRIMINATOR: a real orphan has NO '=' and its first token is not a known block
# keyword. Block-header lines are the usual false-positive source, so we resolve them
# against an explicit keyword list PLUS a rule: a bare line whose whole text is a single
# PascalCase/camelCase identifier is a block header (SideSounds, SkillSet1), whereas a
# real orphan is either ALL-CAPS, ALL-CAPS-with-digits, or 2+ tokens.
param(
  [string]$Root = 'C:\Users\libby\Default Project\mod\uk',
  [string]$Only = 'Object'
)
$ErrorActionPreference = 'Stop'

$blockKw = @(
  'End','Object','ObjectReskin','ChildObject','Draw','Behavior','Body','ArmorSet','WeaponSet',
  'WeaponSlot','LocomotorSet','Prerequisites','UnitSpecificSounds','ConditionState',
  'DefaultConditionState','TransitionState','Turret','MappedImage','SideSounds','SkillSet1',
  'SkillSet2','EvaEvent','SideInfo','SkirmishBuildList','Structure','Building','Team','Unit',
  'PlayerTemplate','Science','Upgrade','Weapon','Locomotor','CommandSet','CommandButton',
  'SpecialPower','ObjectCreationList','AIData','ControlBarScheme','Armor','DamageFX','FXList','OCL'
)

$files = Get-ChildItem $Root -Recurse -File -Filter '*.ini' | Where-Object {
  $_.Name -notmatch '\.bak' -and ($Only -eq '' -or $_.DirectoryName -match [regex]::Escape($Only))
}
$total = 0
foreach ($f in $files) {
  $i = 0
  $hits = New-Object System.Collections.ArrayList
  foreach ($l in [IO.File]::ReadAllLines($f.FullName)) {
    $i++
    $t = $l.Trim()
    if ($t -eq '') { continue }
    if ($t.StartsWith(';')) { continue }
    if ($t.Contains('=')) { continue }
    $words = @($t -split '\s+' | Where-Object { $_ })
    $first = $words[0]
    if ($blockKw -contains $first) { continue }
    # Single token: block header if it looks like PascalCase/camelCase (has a lowercase letter
    # after the first char and is not screaming ALL-CAPS). A real orphan is typically
    # ALLCAPS / ALLCAPS+digits.
    if ($words.Count -eq 1) {
      $isAllCaps = ($first -cmatch '^[A-Z0-9_.]+$')
      if (-not $isAllCaps) { continue }   # block header
      # ALLCAPS single token: could be a legit header like 'NONE' or a value; flag it.
    }
    [void]$hits.Add("  line ${i}: [$t]")
  }
  if ($hits.Count -gt 0) {
    "===== $($f.FullName.Substring($Root.Length + 1)) ====="
    $hits | Select-Object -First 60 | ForEach-Object { $_ }
    if ($hits.Count -gt 60) { "  ... and $($hits.Count - 60) more" }
    $total += $hits.Count
  }
}
"TOTAL suspected orphan-token lines: $total"

# ---- VERDICT ----
# B-04 fix 2026-11-28: this script previously printed only "TOTAL ...: N" and exited 0
# unconditionally. DeployMod.ps1 decides pass/fail with `-match 'RESULT: FAIL'`, so this gate
# COULD NEVER FAIL - it was wired for weeks while being structurally incapable of blocking a
# deploy, and it is the gate for the exact corruption class that caused the boot saga
# (silently-skipped line -> Model = lost -> client dies at init). Emit the convention.
if ($total -eq 0) {
  'RESULT: CLEAN - no orphan-token lines'
  exit 0
}
"RESULT: FAIL ($total suspected orphan-token line(s))"
exit 1
