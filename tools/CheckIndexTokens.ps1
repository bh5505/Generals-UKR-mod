# CheckIndexTokens.ps1 - the gate that was MISSING.
#
# WHY THIS EXISTS
#   INI::scanIndexList (INI.cpp:975-999) THROWS INI_INVALID_DATA when a token is not a member of the
#   index list. INI_INVALID_DATA == ERROR_BAD_INI == ERROR_BASE+5 (INI.h:72-85, Errors.h:63), i.e. an
#   *ErrorCode*, so GameEngine::init's `catch (ErrorCode ec)` at GameEngine.cpp:721 swallows it and
#   falls through to resetSubsystems() with no crash report. That is a DIFFERENT symptom from our bare
#   "Uncaught Exception during initialization." -- but it is the same class of silent-fatal, and no
#   gate we own models it.
#
#   Fields that go through scanIndexList / parseIndexList / parseByteSizedIndexList / parseBitString*:
#       KindOf, RadarPriority, EditorSorting, Buildable, BuildCompletion, Shadow,
#       Weapon = PRIMARY|SECONDARY|TERTIARY, Locomotor = SET_x, Conditions, ConditionFlag,
#       ProjectileBoneFeedbackEnabledSlots, WeaponSlot, AttackLocomotorType, ...
#
#   This script validates the tokens our overlay actually uses against lists DERIVED FROM THE ENGINE
#   SOURCE, not from memory. It is deliberately conservative: unknown lists are reported, not guessed.
param(
  [string]$OurDir = 'C:\Users\libby\Default Project\mod\uk\Data\INI',
  [string]$Ggc    = 'C:\Users\libby\AppData\Local\Temp\opencode\ggc\GeneralsMD\Code\GameEngine'
)
$ErrorActionPreference = 'Stop'

function EnumTokens([string]$file, [string]$prefix) {
  # Enum members are declared one per line as PREFIX_NAME, optionally with an initialiser.
  $names = @()
  foreach ($l in [IO.File]::ReadAllLines($file)) {
    $s = ($l -replace '//.*$','').Trim()
    if ($s -match ('^' + [regex]::Escape($prefix) + '([A-Z0-9_]+)\s*(=.*)?,?\s*$')) {
      $names += $matches[1]
    }
  }
  return $names
}

function HeaderEnumTokens([string]$file, [string]$prefix) {
  $names = @()
  $txt = [IO.File]::ReadAllText($file)
  # handle both "PREFIX_A," and "PREFIX_A = 3," and comma-less last entry
  foreach ($m in [regex]::Matches($txt, ('(?m)^\s*' + [regex]::Escape($prefix) + '([A-Z0-9_]+)\s*(?:=[^\n,]*)?,'))) {
    $names += $m.Groups[1].Value
  }
  return $names
}

$kindOf  = HeaderEnumTokens (Join-Path $Ggc 'Include\Common\KindOf.h') 'KINDOF_'
$radar   = @()
$radarPath = Join-Path $Ggc 'Include\Common\Radar.h'
if (-not (Test-Path $radarPath)) { $radarPath = 'C:\Users\libby\AppData\Local\Temp\opencode\ggc\Core\GameEngine\Include\Common\Radar.h' }
foreach ($l in [IO.File]::ReadAllLines($radarPath)) {
  if ($l -match '^\s*"([A-Za-z_]+)"') { $radar += $matches[1] }
}
$editor  = @()
$p = Join-Path $Ggc 'Include\Common\ThingSort.h'
if (Test-Path $p) {
  foreach ($l in [IO.File]::ReadAllLines($p)) { if ($l -match '^\s*"([A-Za-z_]+)"') { $editor += $matches[1] } }
}
$weaponSlot = @('PRIMARY','SECONDARY','TERTIARY')

"lists harvested:"
"  KindOf        : $($kindOf.Count)"
"  RadarPriority : $($radar.Count)  -> $($radar -join ',')"
"  EditorSorting : $($editor.Count)"
""

$fails = New-Object System.Collections.Generic.List[string]
$checked = 0

foreach ($f in (Get-ChildItem $OurDir -Recurse -Filter '*.ini')) {
  $lines = [IO.File]::ReadAllLines($f.FullName)
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $s = ($lines[$i] -replace '\s*;.*$','')
    if ($s -match '^\s*KindOf\s*=\s*(.+)$') {
      foreach ($t in ($matches[1] -split '\s+' | Where-Object { $_ })) {
        $checked++
        $bare = $t.TrimStart('+','-')
        if ($kindOf -notcontains $bare) { $fails.Add(('{0}:{1}  KindOf token not in engine list: {2}' -f $f.Name, ($i+1), $t)) }
      }
    }
    elseif ($s -match '^\s*RadarPriority\s*=\s*(\S+)') {
      $checked++
      if ($radar.Count -gt 0 -and $radar -notcontains $matches[1]) { $fails.Add(('{0}:{1}  RadarPriority not in list: {2}' -f $f.Name,($i+1),$matches[1])) }
    }
    elseif ($s -match '^\s*EditorSorting\s*=\s*(\S+)') {
      $checked++
      if ($editor.Count -gt 0 -and $editor -notcontains $matches[1]) { $fails.Add(('{0}:{1}  EditorSorting not in list: {2}' -f $f.Name,($i+1),$matches[1])) }
    }
    elseif ($s -match '^\s*Weapon\s*=\s*(PRIMARY|SECONDARY|TERTIARY)\b') {
      $checked++
    }
    elseif ($s -match '^\s*Weapon\s*=\s*(\S+)\s+(\S+)') {
      # "Weapon = X Y" is ONLY a weapon-slot line inside a WeaponSet block. SlowDeathBehavior also
      # has a "Weapon" field whose first token is a SlowDeathPhaseType ("INITIAL"/"MIDPOINT"/"FINAL"),
      # so a bare first-token check produces a false positive. Only flag it when the token looks like
      # a slot name but is not one (i.e. a typo such as PRIMARYY).
      $checked++
      if ($matches[1] -match '^(PRIMARY|SECONDARY|TERTIARY)' -and $weaponSlot -notcontains $matches[1]) {
        $fails.Add(('{0}:{1}  Weapon slot typo: {2}' -f $f.Name,($i+1),$matches[1]))
      }
    }
  }
}

''
'=== CheckIndexTokens summary ==='
"tokens checked: $checked"
"FAILURES      : $($fails.Count)"
$fails | Sort-Object -Unique | Select-Object -First 40 | ForEach-Object { '  ' + $_ }
''
if ($fails.Count -eq 0) { 'RESULT: PASS'; exit 0 } else { 'RESULT: FAIL'; exit 1 }
