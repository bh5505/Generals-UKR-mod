# CheckDuplicates.ps1 - no block may be defined twice across the overlay.
#
# WHY: we have been bitten three times this session by two definitions of the same thing:
#   * a stale `ukrainefaction.ini.bak-combat` inside the .big that a reader mistook for the live file;
#   * `AddRadar.ps1` and `AddRadarFix.ps1` both writing a radar upgrade;
#   * three `Ukraine*MappedImages.INI` files defining the same 29 image names.
#
# `INI_LOAD_OVERWRITE` makes the last definition win, and "last" is directory-enumeration order, so a
# duplicate is not a load error - it is a silent coin flip. That is worse than a crash, because every
# gate still passes and the game still runs; only the appearance or the behaviour is wrong.
#
# Every block type that the engine keys by NAME is checked.
param(
  [string]$IniDir = 'C:\Users\libby\Default Project\mod\uk\Data\INI'
)
$ErrorActionPreference = 'Stop'

# block keyword -> whether duplicates are fatal. Some block types legitimately repeat.
$keyed = @('Object','ObjectReskin','ChildObject','CommandSet','CommandButton','Science','Upgrade',
           'Weapon','Locomotor','Armor','DamageFX','FXList','ObjectCreationList','MappedImage',
           'SpecialPower','AudioEvent','DialogEvent','PlayerTemplate','EvaEvent','ParticleSystem',
           'Weather','Road','Terrain','MultiplayerSettings','Rank','ControlBarScheme','AIData',
           'SkirmishBuildList','SideInfo','WeaponBonus')

$seen = @{}
$dups = New-Object System.Collections.Generic.List[string]
$counts = @{}

foreach ($f in (Get-ChildItem $IniDir -Recurse -Filter '*.ini')) {
  $lines = [System.IO.File]::ReadAllLines($f.FullName)
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $s = $lines[$i] -replace '\s*;.*$', ''
    if ($s -notmatch '^(\s*)([A-Za-z][A-Za-z0-9_]*)\s+(\S+)\s*$') { continue }
    $kw = $matches[2]
    if ($keyed -notcontains $kw) { continue }
    # `SideInfo X` / `SkirmishBuildList X` may appear once per file legitimately? no - same rule.
    $name = $matches[3].ToLower()
    $k = $kw.ToLower() + '|' + $name
    if (-not $counts.ContainsKey($kw)) { $counts[$kw] = 0 }
    $counts[$kw]++
    if ($seen.ContainsKey($k)) {
      $dups.Add(('{0} {1}  defined at {2} AND {3}' -f $kw, $matches[3], $seen[$k], ($f.Name + ':' + ($i + 1))))
    } else {
      $seen[$k] = ($f.Name + ':' + ($i + 1))
    }
  }
}

''
'=== CheckDuplicates summary ==='
"block types checked : $(($counts.Keys | Sort-Object) -join ', ')"
"blocks defined      : $($seen.Count)"
"DUPLICATES          : $($dups.Count)"
$dups | Sort-Object -Unique | Select-Object -First 60 | ForEach-Object { '  ' + $_ }
''
if ($dups.Count -eq 0) { 'RESULT: PASS'; exit 0 } else { 'RESULT: FAIL'; exit 1 }
