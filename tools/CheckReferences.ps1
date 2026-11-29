# CheckReferences.ps1 - every cross-store NAME reference must resolve in the LIVE set (ours + base).
#
# WHY THIS IS THE MOST LIKELY REMAINING CAUSE
#   The crash dialog shows the generic "serious error" text with no file or line, which means a BARE
#   error code was thrown, not an INIException. Several parsers throw a bare `INI_INVALID_DATA` when a
#   named reference does not resolve:
#       Science.cpp:217, :359
#       SpecialPower.cpp:171
#       WeaponSet.cpp:241/248/259   (a WeaponSet naming an unknown weapon)
#       ThingFactory.cpp:423        (an object naming an unknown template)
#       Upgrade references
#   None of those print anything useful in a release build, so the symptom is exactly this dialog.
#
#   Earlier gates checked names against OUR files only, or only checked that a token was non-empty.
#   This checks every reference against the union of our overlay and the retail INI tree - i.e. the set
#   the engine will actually have at load time.
param(
  [string]$OurDir  = 'C:\Users\libby\Default Project\mod\uk\Data\INI',
  [string]$BaseDir = 'C:\Users\libby\Default Project\mod\work\inizzh\Data\INI'
)
$ErrorActionPreference = 'Stop'

function Harvest([string]$dir) {
  $d = @{
    Science = New-Object System.Collections.Generic.HashSet[string]
    SpecialPower = New-Object System.Collections.Generic.HashSet[string]
    Upgrade = New-Object System.Collections.Generic.HashSet[string]
    Weapon = New-Object System.Collections.Generic.HashSet[string]
    Locomotor = New-Object System.Collections.Generic.HashSet[string]
    Object = New-Object System.Collections.Generic.HashSet[string]
    CommandButton = New-Object System.Collections.Generic.HashSet[string]
    CommandSet = New-Object System.Collections.Generic.HashSet[string]
    Armor = New-Object System.Collections.Generic.HashSet[string]
    DamageFX = New-Object System.Collections.Generic.HashSet[string]
    FXList = New-Object System.Collections.Generic.HashSet[string]
    OCL = New-Object System.Collections.Generic.HashSet[string]
    PlayerTemplate = New-Object System.Collections.Generic.HashSet[string]
  }
  foreach ($f in (Get-ChildItem $dir -Recurse -Filter '*.ini' -ErrorAction SilentlyContinue)) {
    foreach ($line in [System.IO.File]::ReadAllLines($f.FullName)) {
      $s = $line -replace '\s*;.*$', ''
      if ($s -match '^\s*Science\s+(\S+)')        { [void]$d.Science.Add($matches[1]) }
      elseif ($s -match '^\s*SpecialPower\s+(\S+)')  { [void]$d.SpecialPower.Add($matches[1]) }
      elseif ($s -match '^\s*Upgrade\s+(\S+)')      { [void]$d.Upgrade.Add($matches[1]) }
      elseif ($s -match '^\s*Weapon\s+(\S+)')       { [void]$d.Weapon.Add($matches[1]) }
      elseif ($s -match '^\s*Locomotor\s+(\S+)')    { [void]$d.Locomotor.Add($matches[1]) }
      elseif ($s -match '^\s*(Object|ObjectReskin|ChildObject)\s+(\S+)') { [void]$d.Object.Add($matches[2]) }
      elseif ($s -match '^\s*CommandButton\s+(\S+)') { [void]$d.CommandButton.Add($matches[1]) }
      elseif ($s -match '^\s*CommandSet\s+(\S+)')   { [void]$d.CommandSet.Add($matches[1]) }
      elseif ($s -match '^\s*Armor\s+(\S+)')        { [void]$d.Armor.Add($matches[1]) }
      elseif ($s -match '^\s*DamageFX\s+(\S+)')     { [void]$d.DamageFX.Add($matches[1]) }
      elseif ($s -match '^\s*FXList\s+(\S+)')       { [void]$d.FXList.Add($matches[1]) }
      elseif ($s -match '^\s*ObjectCreationList\s+(\S+)') { [void]$d.OCL.Add($matches[1]) }
      elseif ($s -match '^\s*PlayerTemplate\s+(\S+)') { [void]$d.PlayerTemplate.Add($matches[1]) }
    }
  }
  return $d
}

$base = Harvest $BaseDir
$ours = Harvest $OurDir
$live = @{}
foreach ($k in $base.Keys) {
  $live[$k] = New-Object System.Collections.Generic.HashSet[string]
  foreach ($v in $base[$k]) { [void]$live[$k].Add($v) }
  foreach ($v in $ours[$k]) { [void]$live[$k].Add($v) }   # ours wins / adds
}
foreach ($k in $live.Keys) { "live {0,-14}: {1}" -f $k, $live[$k].Count }

$fails = New-Object System.Collections.Generic.List[string]

# ---------- references that MUST resolve ----------
# field pattern -> which live set it must be in
$checks = @(
  @{ Field = 'Science';                  Set = 'Science';        Re = '^\s*Science\s*=\s*(\S+)' },
  @{ Field = 'ScienceRequired';          Set = 'Science';        Re = '^\s*ScienceRequired\s*=\s*(\S+)' },
  @{ Field = 'PrerequisiteSciences';     Set = 'Science';        Re = '^\s*PrerequisiteSciences\s*=\s*(.+)$'; Multi = $true },
  @{ Field = 'TriggeredBy';              Set = 'Upgrade';        Re = '^\s*TriggeredBy\s*=\s*(\S+)' },
  @{ Field = 'UpgradeToGrant';           Set = 'Upgrade';        Re = '^\s*UpgradeToGrant\s*=\s*(\S+)' },
  @{ Field = 'UpgradeToRemove';          Set = 'Upgrade';        Re = '^\s*UpgradeToRemove\s*=\s*(\S+)' },
  @{ Field = 'SpecialPowerTemplate';     Set = 'SpecialPower';   Re = '^\s*SpecialPowerTemplate\s*=\s*(\S+)' },
  @{ Field = 'SpecialPower';             Set = 'SpecialPower';   Re = '^\s*SpecialPower\s*=\s*(\S+)' },
  @{ Field = 'Armor';                    Set = 'Armor';          Re = '^\s*Armor\s*=\s*(\S+)\s*$' } # value alone: damage-type rows ("Armor = CRUSH 50%") are table rows, not references
  @{ Field = 'DamageFX';                 Set = 'DamageFX';       Re = '^\s*DamageFX\s*=\s*(\S+)' }
)

$skipVals = @('None','NONE','none','NONE)','')

foreach ($f in (Get-ChildItem $OurDir -Recurse -Filter '*.ini')) {
  $lines = [System.IO.File]::ReadAllLines($f.FullName)
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $s = $lines[$i] -replace '\s*;.*$', ''
    foreach ($c in $checks) {
      if ($s -notmatch $c.Re) { continue }
      $vals = if ($c.Multi) { @($matches[1] -split '\s+' | Where-Object { $_ }) } else { @($matches[1]) }
      foreach ($v in $vals) {
        if ($skipVals -contains $v) { continue }
        if (-not $live[$c.Set].Contains($v)) {
          $fails.Add(('{0}:{1}  {2} = {3}   -> NOT IN LIVE {4} SET' -f $f.Name, ($i + 1), $c.Field, $v, $c.Set))
        }
      }
    }
    # WeaponSet entries:  Weapon = PRIMARY <name>
    if ($s -match '^\s*Weapon\s*=\s*(?:PRIMARY|SECONDARY|TERTIARY)\s+(\S+)') {
      $w = $matches[1]
      if ($w -notmatch '^(None|NONE)$' -and -not $live.Weapon.Contains($w)) {
        $fails.Add(('{0}:{1}  WeaponSet -> {2}   NOT IN LIVE WEAPON SET' -f $f.Name, ($i + 1), $w))
      }
    }
    # Locomotor = SET_X <name>
    if ($s -match '^\s*Locomotor\s*=\s*SET_\w+\s+(\S+)') {
      $lo = $matches[1]
      if (-not $live.Locomotor.Contains($lo)) {
        $fails.Add(('{0}:{1}  Locomotor -> {2}   NOT IN LIVE LOCOMOTOR SET' -f $f.Name, ($i + 1), $lo))
      }
    }
    # Prerequisites  Object = ...
    if ($s -match '^\s*Object\s*=\s*(.+)$') {
      foreach ($o in ($matches[1] -split '\s+' | Where-Object { $_ })) {
        if (-not $live.Object.Contains($o)) {
          $fails.Add(('{0}:{1}  Prerequisite Object -> {2}   NOT IN LIVE OBJECT SET' -f $f.Name, ($i + 1), $o))
        }
      }
    }
  }
}

''
'=== CheckReferences summary ==='
"DANGLING references: $($fails.Count)"
$fails | Sort-Object -Unique | Select-Object -First 40 | ForEach-Object { '  ' + $_ }
''
if ($fails.Count -eq 0) { 'RESULT: PASS'; exit 0 } else { 'RESULT: FAIL'; exit 1 }
