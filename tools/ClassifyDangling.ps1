# ClassifyDangling.ps1 - for the object-only overlay, decide WHICH dangling refs are fatal at parse
# time and which are silently tolerated. This is the answer to "does an object-only overlay crash,
# and does it crash the SAME way?"
#
# The distinction matters because the two outcomes are different symptoms:
#   HARD  : a parser calls a *Store lookup and throws on miss -> within INI::load's per-block
#           try/catch -> INIException -> GameEngine.cpp:728 prints "Error parsing INI file ..."
#           i.e. a MESSAGE WITH FILE AND LINE.
#   SOFT  : the value is stored as a string/pointer that may be null, and only resolved or
#           dereferenced later (or simply asserted in debug). No throw at parse time.
#   BARE  : a throw of something that is neither INIException nor ErrorCode (e.g. INI_UNKNOWN_TOKEN
#           from INI.cpp:426, which is OUTSIDE the per-block try/catch) -> GameEngine.cpp:736
#           prints "Uncaught Exception during initialization." with no file and no line.
#
# Every classification below is taken from a specific source line, cited inline.
param(
  [string]$ObjIni = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object\UkraineFaction.ini',
  [switch]$ObjectOnly
)
$ErrorActionPreference = 'Stop'
$lines = [IO.File]::ReadAllLines($ObjIni)

# field -> (severity, citation)
#   Science            : INI::parseScience -> scanScience -> friend_lookupScience (Science.cpp:352-362)
#                        THROWS INI_INVALID_DATA. HARD.
#   Locomotor          : AIUpdateModuleData::parseLocomotorSet (AIUpdate.cpp:169-193) THROWS
#                        INI_INVALID_DATA on a miss. HARD.
#   Weapon = SLOT NAME : INI::parseWeaponTemplate (INI.cpp:1272-1284) only DEBUG_ASSERTs; assigns
#                        null. SOFT.
#   Armor              : INI::parseArmorTemplate (INI.cpp:1248-1266) only DEBUG_ASSERTs. SOFT.
#   DamageFX           : INI::parseDamageFX (INI.cpp:1323-1342) only DEBUG_ASSERTs. SOFT.
#   SpecialPowerTemplate: INI::parseSpecialPowerTemplate (INI.cpp:1384-1407) only DEBUG_CRASHes. SOFT.
#   Upgrade (TriggeredBy/UpgradeToGrant = string): stored as AsciiStringVector
#                        (UpgradeModule.h:84-92, INI::parseAsciiStringVector). SOFT.
#   ProjectileObject   : resolved in WeaponTemplate::postProcessLoad (Weapon.cpp:415-422), SOFT.
#   UpgradeObject/OCL  : INI::parseObjectCreationList (INI.cpp:1347+) assigns null on miss. SOFT.

$retail = @{}
foreach ($pair in @(
  @{Set='Science';   File='C:\Users\libby\Default Project\mod\work\inizzh\Data\INI\Science.ini';      Re='^\s*Science\s+(\S+)'},
  @{Set='Locomotor'; File='C:\Users\libby\Default Project\mod\work\inizzh\Data\INI\Locomotor.ini';    Re='^\s*Locomotor\s+(\S+)'},
  @{Set='Weapon';    File='C:\Users\libby\Default Project\mod\work\inizzh\Data\INI\Weapon.ini';       Re='^\s*Weapon\s+(\S+)'},
  @{Set='Armor';     File='C:\Users\libby\Default Project\mod\work\inizzh\Data\INI\Armor.ini';        Re='^\s*Armor\s+(\S+)'},
  @{Set='DamageFX';  File='C:\Users\libby\Default Project\mod\work\inizzh\Data\INI\DamageFX.ini';     Re='^\s*DamageFX\s+(\S+)'},
  @{Set='SpecialPower';File='C:\Users\libby\Default Project\mod\work\inizzh\Data\INI\SpecialPower.ini';Re='^\s*SpecialPower\s+(\S+)'},
  @{Set='Upgrade';   File='C:\Users\libby\Default Project\mod\work\inizzh\Data\INI\Upgrade.ini';      Re='^\s*Upgrade\s+(\S+)'}
)) {
  $s = New-Object System.Collections.Generic.HashSet[string]
  if (Test-Path $pair.File) {
    foreach ($m in (Select-String -Path $pair.File -Pattern $pair.Re)) { [void]$s.Add($m.Matches[0].Groups[1].Value) }
  }
  $retail[$pair.Set] = $s
}
# add ours ONLY when simulating the full overlay; an object-ONLY overlay gets retail alone.
if (-not $ObjectOnly) {
  foreach ($pair in @(
    @{Set='Science';   File='C:\Users\libby\Default Project\mod\uk\Data\INI\Science\UkraineScience.ini'; Re='^\s*Science\s+(\S+)'},
    @{Set='Locomotor'; File='C:\Users\libby\Default Project\mod\uk\Data\INI\Locomotor\UkraineLocomotor.ini'; Re='^\s*Locomotor\s+(\S+)'},
    @{Set='Weapon';    File='C:\Users\libby\Default Project\mod\uk\Data\INI\Weapon\UkraineWeapon.ini';   Re='^\s*Weapon\s+(\S+)'},
    @{Set='SpecialPower';File='C:\Users\libby\Default Project\mod\uk\Data\INI\SpecialPower\UkraineSpecialPower.ini'; Re='^\s*SpecialPower\s+(\S+)'},
    @{Set='Upgrade';   File='C:\Users\libby\Default Project\mod\uk\Data\INI\Upgrade\UkraineUpgrade.ini';Re='^\s*Upgrade\s+(\S+)'}
  )) {
    if (Test-Path $pair.File) {
      foreach ($m in (Select-String -Path $pair.File -Pattern $pair.Re)) { [void]$retail[$pair.Set].Add($m.Matches[0].Groups[1].Value) }
    }
  }
}

$hits = @{ HARD = @(); SOFT = @() }
$inPrereq = $false
for ($i = 0; $i -lt $lines.Count; $i++) {
  $t = ($lines[$i] -replace ';.*$', '').Trim()
  if ($t -match '^Prerequisites$') { $inPrereq = $true; continue }
  if ($inPrereq -and $t -eq 'End') { $inPrereq = $false; continue }

  if ($inPrereq -and $t -match '^Science\s*=\s*(\S+)') {
    $v = $matches[1]
    if (-not $retail['Science'].Contains($v)) { $hits.HARD += ('{0}:{1}  Science = {2}   [scanScience throws INI_INVALID_DATA]' -f 'UkraineFaction.ini',($i+1),$v) }
  }
  elseif ($t -match '^Locomotor\s*=\s*SET_\w+\s+(\S+)') {
    $v = $matches[1]
    if (-not $retail['Locomotor'].Contains($v)) { $hits.HARD += ('{0}:{1}  Locomotor -> {2}   [parseLocomotorSet throws INI_INVALID_DATA]' -f 'UkraineFaction.ini',($i+1),$v) }
  }
  elseif ($t -match '^Weapon\s*=\s*(?:PRIMARY|SECONDARY|TERTIARY)\s+(\S+)') {
    $v = $matches[1]
    if ($v -ine 'None' -and -not $retail['Weapon'].Contains($v)) { $hits.SOFT += ('{0}:{1}  Weapon -> {2}   [parseWeaponTemplate: null, assert only]' -f 'UkraineFaction.ini',($i+1),$v) }
  }
  elseif ($t -match '^Armor\s*=\s*(\S+)') {
    $v = $matches[1]
    if ($v -ine 'None' -and -not $retail['Armor'].Contains($v)) { $hits.SOFT += ('{0}:{1}  Armor -> {2}   [parseArmorTemplate: null, assert only]' -f 'UkraineFaction.ini',($i+1),$v) }
  }
  elseif ($t -match '^DamageFX\s*=\s*(\S+)') {
    $v = $matches[1]
    if ($v -ine 'None' -and -not $retail['DamageFX'].Contains($v)) { $hits.SOFT += ('{0}:{1}  DamageFX -> {2}   [parseDamageFX: null, assert only]' -f 'UkraineFaction.ini',($i+1),$v) }
  }
  elseif ($t -match '^SpecialPowerTemplate\s*=\s*(\S+)') {
    $v = $matches[1]
    if ($v -ine 'None' -and -not $retail['SpecialPower'].Contains($v)) { $hits.SOFT += ('{0}:{1}  SpecialPowerTemplate -> {2}   [parseSpecialPowerTemplate: null, DEBUG_CRASH only]' -f 'UkraineFaction.ini',($i+1),$v) }
  }
  elseif ($t -match '^(TriggeredBy|UpgradeToGrant|UpgradeToRemove)\s*=\s*(.+)$') {
    foreach ($v in ($matches[2] -split '\s+' | Where-Object { $_ })) {
      if (-not $retail['Upgrade'].Contains($v)) { $hits.SOFT += ('{0}:{1}  {2} -> {3}   [AsciiString, resolved later]' -f 'UkraineFaction.ini',($i+1),$matches[1],$v) }
    }
  }
}

''
'=== object-only overlay: dangling refs classified ==='
"HARD (throws at parse time, WITH file+line) : $($hits.HARD.Count)"
$hits.HARD | Sort-Object -Unique | ForEach-Object { '  ' + $_ }
''
"SOFT (null/assert only, no parse throw)      : $($hits.SOFT.Count)"
$hits.SOFT | Sort-Object -Unique | Select-Object -First 15 | ForEach-Object { '  ' + $_ }
''
'--- CONCLUSION ---'
if ($hits.HARD.Count -gt 0) {
  'The object-only overlay DOES hit hard parse-time throws.'
  'But they are INI_INVALID_DATA, which is an ErrorCode: INI::load wraps them into an'
  'INIException (INI.cpp:407-417), and GameEngine.cpp:728-731 then reports them WITH the'
  'offending file and line. That is NOT the bare message.'
  '=> An object-only overlay must fail DIFFERENTLY from the full overlay.'
} else {
  'No hard parse-time throw: the object-only overlay would parse cleanly.'
}
