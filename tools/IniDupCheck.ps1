# IniDupCheck.ps1 - report duplicate definition names across the whole overlay INI set.
#
# This is a HARD failure class in this engine, not a warning: a duplicate name throws while the INI
# is being parsed, the game exits during initialization, and the only message is
#     "Release Crash ... Reason: Uncaught Exception during initialization"
# with no file name and no line number. It cost hours to find once (28 duplicate MappedImage names
# emitted by two different UI scripts), so it is now a standalone, always-on check.
#
# Names are compared case-insensitively, per definition KIND (so an Object and a MappedImage may
# share a name, but two MappedImages may not).
param(
  [string]$Dir = 'C:\Users\libby\Default Project\mod\uk\Data\INI'
)
$ErrorActionPreference = 'Stop'

# definition keywords that register a global name
$kinds = 'Object|ObjectReskin|Upgrade|CommandSet|CommandButton|PlayerTemplate|Science|SpecialPower|MappedImage|ObjectCreationList|ParticleSystem|FXList|Weapon|Armor|Locomotor|AudioEvent|DialogEvent|DamageFX|WeaponBonus|DrawGroupInfo'

$seen = @{}
$dups = 0
foreach ($f in (Get-ChildItem $Dir -Recurse -Filter '*.ini' | Sort-Object FullName)) {
  foreach ($m in (Select-String -Path $f.FullName -Pattern ("^(" + $kinds + ")\s+(\S+)"))) {
    $kind = $m.Matches[0].Groups[1].Value
    $name = $m.Matches[0].Groups[2].Value.Trim().TrimEnd(';')
    if (-not $name) { continue }
    $key = ($kind + '|' + $name).ToLower()
    if ($seen.ContainsKey($key)) {
      $prev = $seen[$key]
      if ($prev.File -ne $f.Name) {
        "DUPLICATE {0} '{1}'  ->  {2} AND {3}" -f $kind, $name, $prev.File, $f.Name
        $dups++
      }
    } else {
      $seen[$key] = @{ File = $f.Name; Line = $m.LineNumber }
    }
  }
}

''
"=== IniDupCheck: $($seen.Count) unique definitions, $dups duplicate(s) ==="
if ($dups -eq 0) { 'RESULT: PASS'; exit 0 }
'RESULT: FAIL - duplicates cause "Uncaught Exception during initialization"'
exit 1
