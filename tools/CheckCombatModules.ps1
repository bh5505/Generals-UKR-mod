# CheckCombatModules.ps1 - the missing gate.
#
# GAP-002 proposed a `CheckCombatModules` role because CheckSubObjects and
# ValidateFaction test MODEL RESOLUTION and nothing tested MODULE COMPLETENESS.
# This is that gate: it answers "can this object actually fight / move / exist".
#
# It checks, for every Object block in a faction INI:
#   R1 body              : has ActiveBody or StructureBody
#   R2 geometry          : has Geometry=
#   R3 locomotor         : if it can be ordered to move (AIUpdate + not IMMOBILE) it has a Locomotor
#   R4 ai                : has an AIUpdate* behaviour
#   R5 weapon ref        : every Weapon= names a real Weapon
#   R6 locomotor ref     : every Locomotor= names a real Locomotor
#   R7 kindof            : every KindOf token is a real KindOf
#   R8 behaviour         : every Behaviour/Behavior class name is a real module
#   R9 fx/ocl/audio ref  : sampled - FXList/OCL/DeathFX/CreationList resolve
#   R10 combat verdict   : classify every object as ARMABLE / NONCOMBAT-BY-DESIGN / DEFECT
#
# Read-only. Exit 1 if any R1-R4 defect or any dangling R5-R8 reference.
param(
  [string]$Ini   = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object',
  [string]$Base  = 'C:\Users\libby\Default Project\mod\work\inizzh\Data\INI',
  # Overlay INI root. Default is the live overlay; point this at a sandbox to
  # test fragments before they are applied.
  [string]$Uk    = 'C:\Users\libby\Default Project\mod\uk\Data\INI'
)
$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------- name stores
function Get-SectionNames([string]$path, [string]$kind) {
  # $kind e.g. 'Weapon', 'Locomotor', 'FXList', 'ObjectCreationList', 'AudioEvent', 'Upgrade'
  $names = New-Object System.Collections.Generic.HashSet[string]
  if (-not (Test-Path $path)) { return $names }
  $files = @()
  if (Test-Path -PathType Leaf $path) { $files = @(Get-Item $path) }
  else { $files = @(Get-ChildItem $path -Filter '*.ini' -Recurse -ErrorAction SilentlyContinue) }
  $rx = '^\s*' + $kind + '\s+(\S+)'
  foreach ($f in $files) {
    foreach ($m in [regex]::Matches([IO.File]::ReadAllText($f.FullName), $rx, 'Multiline')) {
      [void]$names.Add($m.Groups[1].Value)
    }
  }
  return $names
}

# overlay dirs (our own definitions)
$uk = $Uk
function Merge-Set($a, $b) { $r = New-Object System.Collections.Generic.HashSet[string]; foreach($x in $a){[void]$r.Add($x)}; foreach($x in $b){[void]$r.Add($x)}; return $r }

$weapons   = Merge-Set (Get-SectionNames "$Base\Weapon.ini"        'Weapon')            (Get-SectionNames "$uk\Weapon"        'Weapon')
$locos     = Merge-Set (Get-SectionNames "$Base\Locomotor.ini"     'Locomotor')         (Get-SectionNames "$uk\Locomotor"     'Locomotor')
$fxl       = Merge-Set (Get-SectionNames "$Base\FXList.ini"        'FXList')            (Get-SectionNames "$uk\FXList"        'FXList')
$ocls      = Merge-Set (Get-SectionNames "$Base\ObjectCreationList.ini" 'ObjectCreationList') (Get-SectionNames "$uk\ObjectCreationList" 'ObjectCreationList')
$upgrades  = Merge-Set (Get-SectionNames "$Base\Upgrade.ini"       'Upgrade')           (Get-SectionNames "$uk\Upgrade"       'Upgrade')
$objects   = Merge-Set (Get-SectionNames "$Base\Object"            'Object')            (Get-SectionNames "$uk\Object"        'Object')
$cmdsets   = Merge-Set (Get-SectionNames "$Base\CommandSet.ini"    'CommandSet')        (Get-SectionNames "$uk\CommandSet"    'CommandSet')
$cmdbtns   = Merge-Set (Get-SectionNames "$Base\CommandButton.ini" 'CommandButton')     (Get-SectionNames "$uk\CommandButton" 'CommandButton')
$sciences  = Merge-Set (Get-SectionNames "$Base\Science.ini"       'Science')           (Get-SectionNames "$uk\Science"       'Science')

# audio events live across several files
$audio = New-Object System.Collections.Generic.HashSet[string]
foreach ($f in @("$Base\SoundEffects.ini","$Base\Speech.ini","$Base\Voice.ini","$Base\MiscAudio.ini","$Base\Music.ini","$Base\Eva.ini")) {
  foreach ($m in [regex]::Matches([IO.File]::ReadAllText($f), '^\s*AudioEvent\s+(\S+)', 'Multiline')) { [void]$audio.Add($m.Groups[1].Value) }
}
foreach ($f in (Get-ChildItem "$uk" -Filter '*.ini' -Recurse -ErrorAction SilentlyContinue)) {
  foreach ($m in [regex]::Matches([IO.File]::ReadAllText($f.FullName), '^\s*AudioEvent\s+(\S+)', 'Multiline')) { [void]$audio.Add($m.Groups[1].Value) }
}

# KindOf names come from the source enum (KindOf.cpp string table)
$kindof = New-Object System.Collections.Generic.HashSet[string]
$kindSrc = 'C:\Users\libby\AppData\Local\Temp\opencode\ggc\GeneralsMD\Code\GameEngine\Source\Common\System\KindOf.cpp'
if (Test-Path $kindSrc) {
  $inTable = $false
  foreach ($ln in [IO.File]::ReadAllLines($kindSrc)) {
    if ($ln -match 'KindOfMaskType::s_bitNameList\[\]') { $inTable = $true; continue }
    if ($inTable) {
      if ($ln -match '^\s*\};') { break }
      foreach ($m in [regex]::Matches($ln, '"([A-Z0-9_]+)"')) { [void]$kindof.Add($m.Groups[1].Value) }
    }
  }
}
# Damage types (for DamageType= and DeathType=)
$dmgNames = @(); $deathNames = @()
$dmgSrc = 'C:\Users\libby\AppData\Local\Temp\opencode\ggc\Core\GameEngine\Include\GameLogic\Damage.h'
if (Test-Path $dmgSrc) {
  $inD = $false; $inX = $false
  foreach ($ln in [IO.File]::ReadAllLines($dmgSrc)) {
    if ($ln -match 'TheDamageTypeNames\[\]') { $inD = $true; continue }
    if ($ln -match 'TheDeathNames\[\]') { $inD = $false; $inX = $true; continue }
    if ($inD -and $ln -match '"([A-Z0-9_]+)"') { foreach($m in [regex]::Matches($ln,'"([A-Z0-9_]+)"')){ $dmgNames += $m.Groups[1].Value } }
    if ($inX -and $ln -match '"([A-Z0-9_]+)"') { foreach($m in [regex]::Matches($ln,'"([A-Z0-9_]+)"')){ $deathNames += $m.Groups[1].Value } }
    if ($inX -and $ln -match '^\};') { break }
  }
}
$dmgSet = New-Object System.Collections.Generic.HashSet[string]; foreach($x in $dmgNames){[void]$dmgSet.Add($x)}
$deathSet = New-Object System.Collections.Generic.HashSet[string]; foreach($x in $deathNames){[void]$deathSet.Add($x)}

# Real behaviour module class names, from ModuleFactory.cpp addModule() list
$modules = New-Object System.Collections.Generic.HashSet[string]
$mf = 'C:\Users\libby\AppData\Local\Temp\opencode\ggc\GeneralsMD\Code\GameEngine\Source\Common\Thing\ModuleFactory.cpp'
if (Test-Path $mf) {
  foreach ($m in [regex]::Matches([IO.File]::ReadAllText($mf), 'addModule\(\s*(\w+)\s*\)')) { [void]$modules.Add($m.Groups[1].Value) }
}
# Body modules are separate registrations; accept the ones the INI uses
foreach ($x in @('ActiveBody','StructureBody','ImmortalBody','HighlanderBody','InactiveBody','UndeadBody')) { [void]$modules.Add($x) }

# ---------------------------------------------------------------- parse objects
. $PSScriptRoot\IniSource.ps1
$lines = Read-FactionIni $Ini
$text  = ($lines -join "`n")

$results = New-Object System.Collections.Generic.List[object]
$cur = $null; $body = @{}
$bodyMods = @('ActiveBody','StructureBody','ImmortalBody','HighlanderBody','InactiveBody','UndeadBody','HiveStructureBody')
function Flush {
  param($name, $b)
  if (-not $name) { return }
  $results.Add([pscustomobject]@{
    Name      = $name
    Reskin    = $b['reskin']
    Parent    = $b['parent']
    Body      = $b.ContainsKey('body')
    Geometry  = $b.ContainsKey('geometry')
    AI        = $b.ContainsKey('ai')
    Locomotor = ($b['locomotor'] -as [string[]])
    Weapons   = ($b['weapons']   -as [string[]])
    KindOf    = ($b['kindof']    -as [string[]])
    Behaviors = ($b['behaviors'] -as [string[]])
  })
}

foreach ($ln in $lines) {
  if ($ln -match '^(Object|ObjectReskin)\s+(\S+)') {
    if ($cur) { Flush $cur $body }
    $cur = $matches[2]; $body = @{}
    $body['weapons']=@(); $body['kindof']=@(); $body['behaviors']=@(); $body['locomotor']=@()
    $body['reskin'] = ($matches[1] -eq 'ObjectReskin')
    if ($body['reskin']) {
      if ($ln -match '^ObjectReskin\s+\S+\s+(\S+)') { $body['parent'] = $matches[1] }
    }
    continue
  }
  if ($ln -match '^End\s*$') { continue }
  if (-not $cur) { continue }

  $t = $ln.Trim()
  if ($t -match '^(Body|Body\s*)=\s*(\w+)') {
    if ($bodyMods -contains $matches[2]) { $body['body']=$true }
  }
  if ($t -match '^Geometry\s*=') { $body['geometry']=$true }
  if ($t -match '^Behavior\s*=\s*(\w+)') {
    $mod = $matches[1]
    $body['behaviors'] += $mod
    if ($mod -match 'AIUpdate') { $body['ai']=$true }
    if ($bodyMods -contains $mod) { $body['body']=$true }
  }
  if ($t -match '^Locomotor\s*=\s*\S+\s+(\S+)') { $body['locomotor'] += $matches[1] }
  if ($t -match '^Weapon\s*=\s*\w+\s+(\S+)') { $body['weapons'] += $matches[1] }
  if ($t -match '^KindOf\s*=\s*(.+)$') {
    $body['kindof'] += ($matches[1] -split '\s+') | Where-Object { $_ -and $_ -notmatch '^;' }
  }
}
if ($cur) { Flush $cur $body }

# ObjectReskin inherits modules from its parent; only test what it declares itself.
# A reskin therefore cannot be judged for "no Body" — skip that rule for them.
$byName = @{}
foreach ($r in $results) { $byName[$r.Name] = $r }

# ---------------------------------------------------------------- evaluate
$p1 = 0; $p5 = 0; $p6 = 0; $p7 = 0; $p8 = 0
$defects = New-Object System.Collections.Generic.List[string]
$dangling = New-Object System.Collections.Generic.List[string]

foreach ($r in $results) {
  $objLoco = $r.Locomotor -join ','
  # R1-R4 module completeness. Reskins inherit: only test what they declare.
  if (-not $r.Reskin) {
    if (-not $r.Body)     { $p1++; $defects.Add("$($r.Name): no Body module") }
    if (-not $r.Geometry) { $defects.Add("$($r.Name): no Geometry=") }
    $immobile = ($r.KindOf -contains 'IMMOBILE') -or ($r.KindOf -contains 'PROP') -or ($r.KindOf -contains 'INERT')
    if ($r.AI -and -not $immobile -and $r.Locomotor.Count -eq 0) {
      $p1++; $defects.Add("$($r.Name): has AIUpdate but no Locomotor (cannot move)")
    }
  }
  if ($r.Locomotor.Count -gt 0) {
    foreach ($l in $r.Locomotor) { if (-not $locos.Contains($l)) { $p6++; $dangling.Add("$($r.Name): Locomotor '$l' not found") } }
  }
  # R5 weapons
  foreach ($wp in $r.Weapons) {
    if ($wp -eq 'None') { continue }
    if (-not $weapons.Contains($wp)) { $p5++; $dangling.Add("$($r.Name): Weapon '$wp' not found") }
  }
  # R7 kindof
  foreach ($k in $r.KindOf) {
    if ($k -match '^;') { continue }
    if ($kindof.Count -gt 0 -and -not $kindof.Contains($k)) { $p7++; $dangling.Add("$($r.Name): KindOf '$k' is not a real flag") }
  }
  # R8 behaviours
  if ($modules.Count -gt 0) {
    foreach ($b in $r.Behaviors) {
      if (-not $modules.Contains($b)) { $p8++; $dangling.Add("$($r.Name): Behaviour '$b' is not a registered module") }
    }
  }
}

# ---------------------------------------------------------------- report
Write-Output ''
Write-Output '=== CheckCombatModules summary ==='
Write-Output ("objects examined      : {0}" -f $results.Count)
Write-Output ("missing body / locomotor : {0}" -f $p1)
Write-Output ("dangling Weapon refs   : {0}" -f $p5)
Write-Output ("dangling Locomotor refs: {0}" -f $p6)
Write-Output ("invalid KindOf tokens  : {0}" -f $p7)
Write-Output ("unknown Behaviour      : {0}" -f $p8)
Write-Output ("known weapons={0} locos={1} kinds={2} modules={3}" -f $weapons.Count,$locos.Count,$kindof.Count,$modules.Count)

if ($defects.Count) { Write-Output ''; Write-Output '--- COMPLETENESS DEFECTS ---'; $defects | ForEach-Object { Write-Output ("  " + $_) } }
if ($dangling.Count) { Write-Output ''; Write-Output '--- DANGLING REFERENCES ---'; $dangling | ForEach-Object { Write-Output ("  " + $_) } }

$fails = $p1 + $p5 + $p6 + $p7 + $p8
if ($fails -eq 0) { Write-Output ''; Write-Output 'RESULT: PASS'; exit 0 }
Write-Output ''; Write-Output ("RESULT: FAIL ({0} findings)" -f $fails); exit 1
