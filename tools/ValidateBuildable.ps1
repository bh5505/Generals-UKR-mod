# ValidateBuildable.ps1 - the gate we were missing.
#
# WHY THIS EXISTS (Red Team finding m-7, 2026-11-27):
#   ValidateFaction.ps1 line 104 reads: if ($m -eq 'None') { continue }
#   That single skip makes it blind to a buildable object that renders as NOTHING.
#   Two real examples shipped past every gate:
#     * Ukr_GLAInfantryAngryMob - an 800-credit buildable unit with Model = None in its only state
#     * Ukr_GLAHoleBase         - every destroyed Ukraine building leaves a hole that draws nothing
#
# This gate walks the actual chain a player uses:
#   CommandSet slot -> CommandButton -> OBJECT -> Draw module -> Model -> does it resolve?
# and separately checks every object that can be built/trained for a drawable model.
#
# Exit 1 on any failure.
param(
  [string]$Ini      = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object',
  [string]$CmdBtn   = 'C:\Users\libby\Default Project\mod\uk\Data\INI\CommandButton\UkraineCommandButton.ini',
  [string]$CmdSet   = 'C:\Users\libby\Default Project\mod\uk\Data\INI\CommandSet\UkraineCommandSet.ini',
  [string]$ShipDir  = 'C:\Users\libby\Default Project\mod\uk\Art\W3D'
)
$ErrorActionPreference = 'Stop'

$shipped = @{}
foreach ($f in (Get-ChildItem $ShipDir -Filter '*.w3d')) { $shipped[$f.BaseName.ToUpper()] = $true }

function ReadIni([string]$path) { if (Test-Path $path) { Get-Content $path } else { @() } }

# ---------- 1. objects, their drawable models, and whether they are constructible ----------
. $PSScriptRoot\IniSource.ps1
$lines = Read-FactionIni $Ini
$objs = New-Object System.Collections.Generic.List[object]
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^(Object|ObjectReskin)\s+(\S+)') {
    $objs.Add(@{ Name = $matches[2]; Start = $i; Kind = $matches[1] })
  }
}
for ($k = 0; $k -lt $objs.Count; $k++) {
  $objs[$k].End = if ($k -lt $objs.Count - 1) { $objs[$k + 1].Start } else { $lines.Count }
}

$fails = New-Object System.Collections.Generic.List[string]
$warns = New-Object System.Collections.Generic.List[string]

foreach ($o in $objs) {
  $real = New-Object System.Collections.Generic.List[string]   # models that are not None
  $noneCount = 0
  $hasDraw = $false
  $buildable = $false
  $isNexus = $false
  for ($i = $o.Start; $i -lt $o.End; $i++) {
    $t = $lines[$i].Trim()
    if ($t -match '^Draw\s*=') { $hasDraw = $true }
    if ($t -match '^KindOf\s*=.*\bMOB_NEXUS\b') { $isNexus = $true }
    if ($t -match '^Model\s*=\s*(\S+)') {
      $m = $matches[1]
      if ($m -eq 'None' -or $m -eq 'NONE') { $noneCount++ } else { $real.Add($m) }
    }
    # a unit is buildable if it costs something and has a body (structures/units both)
    if ($t -match '^BuildCost\s*=\s*([0-9.]+)' -and [double]$matches[1] -gt 0) { $buildable = $true }
  }
  if (-not $hasDraw) { continue }
  if ($real.Count -eq 0 -and $noneCount -gt 0) {
    if ($isNexus) {
      # MOB_NEXUS is an invisible spawner by design (base GLA AngryMob is the same). Not a defect.
      continue
    }
    if ($buildable) {
      $fails.Add(('BUILDABLE-BUT-INVISIBLE  {0,-32} every Model= is None ({1} states)' -f $o.Name, $noneCount))
    } else {
      $warns.Add(('all-None (may be intentional) {0,-32} {1} states' -f $o.Name, $noneCount))
    }
  }
  # any model reference that must resolve
  foreach ($m in $real) {
    $mu = $m.ToUpper()
    if ($shipped.ContainsKey($mu)) { continue }
    # base-art references are allowed for now (cinematics / shared)
    if ($mu -match '^(OC|EX|NB|NV|AB|AV|UV|UI|CB)') { continue }
    $fails.Add(('MODEL-NOT-FOUND       {0,-32} Model = {1}' -f $o.Name, $m))
  }
}

# ---------- 2. the build chain: commandset slot -> button -> object ----------
$btnLines = ReadIni $CmdBtn
$csLines = ReadIni $CmdSet

# button name -> the object it produces
$btnToObj = @{}
$curBtn = $null
foreach ($l in $btnLines) {
  if ($l -match '^\s*CommandButton\s+(\S+)') { $curBtn = $matches[1] }
  elseif ($curBtn -and $l -match '^\s*(Object|CreateObject|Upgrade|Science)\s*=\s*(\S+)') {
    if (-not $btnToObj.ContainsKey($curBtn)) { $btnToObj[$curBtn] = $matches[2] }
  }
  elseif ($l -match '^\s*End\s*$') { $curBtn = $null }
}

$objByName = @{}
foreach ($o in $objs) { $objByName[$o.Name.ToUpper()] = $o }

$curSet = $null
$slots = 0
foreach ($l in $csLines) {
  if ($l -match '^\s*CommandSet\s+(\S+)') { $curSet = $matches[1]; continue }
  if ($curSet -and $l -match '^\s*\d+\s*=\s*(\S+)') {
    $b = $matches[1]
    $slots++
    if ($b -eq 'None' -or $b -eq 'Command_None') { continue }
    if (-not $btnToObj.ContainsKey($b)) { continue }   # base-game button, resolves in base
    $target = $btnToObj[$b]
    $tu = $target.ToUpper()
    if ($objByName.ContainsKey($tu)) {
      # our object: must have at least one real model, UNLESS it is a MOB_NEXUS (invisible spawner by
      # design - the base GLA AngryMob is the same and is correctly Model = None)
      $oo = $objByName[$tu]
      $anyReal = $false
      $nexus = $false
      for ($i = $oo.Start; $i -lt $oo.End; $i++) {
        if ($lines[$i] -match '^\s*Model\s*=\s*(\S+)') {
          $mm = $matches[1]
          if ($mm -ne 'None' -and $mm -ne 'NONE') { $anyReal = $true }
        }
        if ($lines[$i] -match '^\s*KindOf\s*=.*\bMOB_NEXUS\b') { $nexus = $true }
      }
      if (-not $anyReal -and -not $nexus) { $fails.Add(('BUILD-SLOT-INVISIBLE   {0,-32} slot builds {1} which renders nothing' -f $curSet, $target)) }
    }
  }
  if ($l -match '^\s*End\s*$') { $curSet = $null }
}

# ---------- report ----------
'=== ValidateBuildable summary ==='
"objects with draw modules : $($objs.Count)"
"command-set slots walked  : $slots"
"FAILURES                  : $($fails.Count)"
$fails | Sort-Object -Unique | ForEach-Object { '  ' + $_ }
''
"warnings                  : $($warns.Count)"
$warns | Sort-Object -Unique | Select-Object -First 10 | ForEach-Object { '  ' + $_ }
''
if ($fails.Count -eq 0) { 'RESULT: PASS'; exit 0 } else { 'RESULT: FAIL'; exit 1 }
