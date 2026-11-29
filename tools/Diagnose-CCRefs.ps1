# Diagnose-CCRefs.ps1
# The four CommandCenter INIs are the STARTING BUILDING. If any module in them references a
# template that does not exist, object creation fails, the player gets no base, and
# VictoryConditions sees zero objects -> instant loss/win on frame 1.
# A-27 added CommandSetUpgrade + OCLSpecialPower modules to these files at 10:56 today.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$objDir = Join-Path $root 'mod\uk\Data\INI\Object'

# --- build name sets from the whole tree (overlay + retail) ---
$sets = @{}
foreach ($kind in @('CommandSet','CommandButton','Upgrade','SpecialPower','Science','Weapon','Armor','Locomotor','OCL','Object','FXList','AudioEvent','ParticleSystem','Terrain','W3DModelDraw')) { $sets[$kind] = @{} }

$allIni = @()
$allIni += Get-ChildItem (Join-Path $root 'mod\uk\Data\INI') -Recurse -Filter '*.ini' -ErrorAction SilentlyContinue
$allIni += Get-ChildItem (Join-Path $root 'mod\work\inizzh\Data\INI') -Recurse -Filter '*.ini' -ErrorAction SilentlyContinue
foreach ($f in $allIni) {
  $t = [System.IO.File]::ReadAllText($f.FullName)
  foreach ($m in [regex]::Matches($t, '(?m)^\s*Object\s+(\S+)'))                     { $sets['Object'][$m.Groups[1].Value] = 1 }
  foreach ($m in [regex]::Matches($t, '(?m)^\s*CommandSet\s+(\S+)'))                 { $sets['CommandSet'][$m.Groups[1].Value] = 1 }
  foreach ($m in [regex]::Matches($t, '(?m)^\s*CommandButton\s+(\S+)'))              { $sets['CommandButton'][$m.Groups[1].Value] = 1 }
  foreach ($m in [regex]::Matches($t, '(?m)^\s*Upgrade\s+(\S+)'))                    { $sets['Upgrade'][$m.Groups[1].Value] = 1 }
  foreach ($m in [regex]::Matches($t, '(?m)^\s*SpecialPower\s+(\S+)'))               { $sets['SpecialPower'][$m.Groups[1].Value] = 1 }
  foreach ($m in [regex]::Matches($t, '(?m)^\s*Science\s+(\S+)'))                    { $sets['Science'][$m.Groups[1].Value] = 1 }
  foreach ($m in [regex]::Matches($t, '(?m)^\s*Weapon\s+(\S+)'))                     { $sets['Weapon'][$m.Groups[1].Value] = 1 }
  foreach ($m in [regex]::Matches($t, '(?m)^\s*Armor\s+(\S+)'))                      { $sets['Armor'][$m.Groups[1].Value] = 1 }
  foreach ($m in [regex]::Matches($t, '(?m)^\s*Locomotor\s+(\S+)'))                  { $sets['Locomotor'][$m.Groups[1].Value] = 1 }
  foreach ($m in [regex]::Matches($t, '(?m)^\s*ObjectCreationList\s+(\S+)'))         { $sets['OCL'][$m.Groups[1].Value] = 1 }
}
'name sets: ' + (($sets.GetEnumerator() | ForEach-Object { $_.Key + '=' + $_.Value.Count }) -join '  ')

# --- check the specific references the command centers make ---
$checks = @(
  @('CommandSet','Ukr_GLACommandCenterCommandSetStarlink'),
  @('CommandSet','Ukr_GLACommandCenterCommandSet'),
  @('CommandSet','Ukr_Zel_GLACommandCenterCommandSet'),
  @('CommandSet','Ukr_Hrom_GLACommandCenterCommandSet'),
  @('CommandSet','Ukr_Melnik_GLACommandCenterCommandSet'),
  @('SpecialPower','Ukr_SuperweaponFieldRepair'),
  @('Upgrade','Upgrade_UkrStarlinkUplink'),
  @('Science','SCIENCE_UkrRecon')
)
''
'=== new A-27 / F-1b references on the starting building ==='
foreach ($c in $checks) {
  $ok = $sets[$c[0]].ContainsKey($c[1])
  '   {0} {1,-14} {2}' -f $(if ($ok) { 'OK  ' } else { 'FAIL' }), $c[0], $c[1]
}

# --- every CommandSet / Upgrade / SpecialPower referenced inside the 4 command centers ---
''
'=== all references inside the four CommandCenter files ==='
$files = @('Ukr-005_Ukr_GLACommandCenter.ini','Ukr-007_Ukr_Zel_UkraineCommandCenter.ini','Ukr-009_Ukr_Hrom_UkraineCommandCenter.ini','Ukr-011_Ukr_Melnik_UkraineCommandCenter.ini')
foreach ($fn in $files) {
  $p = Join-Path $objDir $fn
  if (-not (Test-Path $p)) { continue }
  $t = [System.IO.File]::ReadAllText($p)
  $missing = @()
  foreach ($m in [regex]::Matches($t, '(?m)^\s*CommandSet\s*=\s*(\S+)'))        { if (-not $sets['CommandSet'].ContainsKey($m.Groups[1].Value)) { $missing += 'CommandSet ' + $m.Groups[1].Value } }
  foreach ($m in [regex]::Matches($t, '(?m)^\s*TriggeredBy\s*=\s*(\S+)'))       { if (-not $sets['Upgrade'].ContainsKey($m.Groups[1].Value)) { $missing += 'Upgrade ' + $m.Groups[1].Value } }
  foreach ($m in [regex]::Matches($t, '(?m)^\s*SpecialPowerTemplate\s*=\s*(\S+)')) { if (-not $sets['SpecialPower'].ContainsKey($m.Groups[1].Value)) { $missing += 'SpecialPower ' + $m.Groups[1].Value } }
  '   {0}' -f $fn
  if ($missing.Count -eq 0) { '      all references resolve' }
  else { $missing | ForEach-Object { '      *** UNRESOLVED: ' + $_ } }
}
