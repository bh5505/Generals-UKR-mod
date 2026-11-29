# CheckObjectFields.ps1 - a replaced object must not lose top-level fields.
#
# WHY (real regression, 2026-11-27):
#   `tools\ApplyCombatPackage.ps1` replaced the whole `Ukr_GAVehicleTechnical` block with the combat
#   package's 157-line rebuild. The rebuild carried a Body, Geometry, Locomotor and AIUpdate — but not
#   the `DisplayName` that the text pass had just retargeted to `OBJECT:UkrPickup`. So the faction
#   silently went back to showing the base-game GLA name "Technical".
#
#   Generalisation: whenever one pass replaces a whole object, it destroys every field the replacement
#   author did not know about. Static name-resolution gates cannot see this, because every remaining
#   name still resolves.
#
# CHECKS
#   1. LOST FIELD: an object present in an older snapshot has a top-level key that the live object lacks.
#   2. GLA LABEL:  any `DisplayName = OBJECT:GLA*` (or bare base-game label) on our objects.
#   3. NO NAME:    any object whose DisplayName is missing entirely.
param(
  [string]$Ini      = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object',
  [string]$Baseline = 'C:\Users\libby\Default Project\mod\versions\v0.6-text-radar\Data\INI\Object\UkraineFaction.ini'
)
$ErrorActionPreference = 'Stop'

function ReadObjects([string]$path) {
  if (-not $path) { return @{} }
  if (-not (Test-Path $path)) { return @{} }
  if (Test-Path $path -PathType Container) {
    . (Join-Path $PSScriptRoot 'IniSource.ps1')
    $lines = Read-FactionIni $path
  } else {
    $lines = [System.IO.File]::ReadAllLines($path)
  }
  $objs = @{}
  $i = 0
  while ($i -lt $lines.Count) {
    if ($lines[$i] -match '^(Object|ObjectReskin)\s+(\S+)\s*$') {
      $name = $matches[2]
      $keys = New-Object System.Collections.Generic.HashSet[string]
      $vals = @{}
      $i++
      while ($i -lt $lines.Count -and $lines[$i] -notmatch '^End\s*$') {
        $s = $lines[$i] -replace '\s*;.*$', ''
        if ($s -match '^(\s*)([A-Za-z][A-Za-z0-9_]*)\s*=\s*(.*)$') {
          $indent = $matches[1].Length
          $k = $matches[2]
          if ($indent -le 2) {
            [void]$keys.Add($k)
            if (-not $vals.ContainsKey($k)) { $vals[$k] = $matches[3].Trim() }
          }
        }
        $i++
      }
      $objs[$name] = @{ Keys = $keys; Vals = $vals }
    }
    $i++
  }
  return $objs
}

$live = ReadObjects $Ini
$base = ReadObjects $Baseline
"live objects   : $($live.Count)"
"baseline objects: $($base.Count)"

$fails = New-Object System.Collections.Generic.List[string]

# ---- 1. lost fields vs baseline ----
# KNOWN-INTENTIONAL losses. Each must be justified here, so a real regression cannot hide among them.
#   UpgradeCameo1 = Upgrade_AmericaDroneArmor on the drones: a 500-credit America upgrade that NO
#   Ukraine command button can sell (verified: no `AmericaDroneArmor` in CommandButton\*.ini, no grant
#   anywhere in the overlay). It drew a cameo the player could never buy. Removing it is a fix.
$intentional = @{
  'Ukr_FPVDrone'  = @('UpgradeCameo1')
  'Ukr_Bober'     = @('UpgradeCameo1')
  'Ukr_SpyDrone'  = @('UpgradeCameo1')
  'Ukr_Liutyi'    = @('UpgradeCameo1')
  # BuildVariations removed 2026-11-29 by the integrator (Ukr-057_Ukr_GAVehicleTechnical.ini).
  # Justification, verified against source rather than taken on trust:
  #   * it named Ukr_GAVehicleTechnicalChassisOne/Two/Three, and those objects exist in NO ini
  #     (grep of mod\uk matched only that one line) - a dangling reference;
  #   * ThingFactory.cpp:309-317 does findTemplate(asv[which]); if null, tmplate stays the shell, so
  #     the dangling entry was NON-FATAL and silently fell back - it never asserted;
  #   * worse, thingTemplate validate() returns early whenever m_buildVariations is non-empty
  #     ("if (!m_buildVariations.empty()) return;"), so a non-empty list also SUPPRESSED the armour
  #     check on this object. Removing the line is what makes the object validated at all.
  #   * the chassis model was folded in as Model = UKRV1TECH in ModuleTag_01, and TruckArmor +
  #     TankDamageFX were moved onto this shell (see the ARMOUR note in the file), so no art or
  #     armour is lost by dropping the variation list.
  # Deleting the entry would let a REAL BuildVariations regression hide here later, so this is an
  # allow-list exception, not a gate weakening: any OTHER lost field still fails.
  'Ukr_GAVehicleTechnical' = @('BuildVariations')
}
foreach ($name in $base.Keys) {
  if (-not $live.ContainsKey($name)) { $fails.Add(('OBJECT MISSING   {0}' -f $name)); continue }
  $allow = if ($intentional.ContainsKey($name)) { $intentional[$name] } else { @() }
  $lost = @($base[$name].Keys | Where-Object { -not $live[$name].Keys.Contains($_) -and $allow -notcontains $_ })
  if ($lost.Count -gt 0) {
    $fails.Add(('LOST FIELD       {0,-30} missing: {1}' -f $name, ($lost -join ', ')))
  }
}

# ---- 2. GLA / base-game labels on our objects ----
$gla = @()
foreach ($name in $live.Keys) {
  $dn = $live[$name].Vals['DisplayName']
  if ($dn -and $dn -match 'OBJECT:GLA') { $gla += $name }
}
if ($gla.Count -gt 0) { $fails.Add(('GLA LABEL        {0}' -f ($gla -join ', '))) }

# ---- 3. a base-game label re-used on our object (the Technical regression) ----
# The DisplayName key can exist and still be WRONG: the Technical kept a DisplayName but it was the
# base-game GLA one ("OBJECT:Technical", rendered "Technical"). Comparing keys cannot see that, so
# compare against the set of labels the retail objects actually use.
$foreign = New-Object System.Collections.Generic.HashSet[string]
foreach ($f in (Get-ChildItem 'C:\Users\libby\Default Project\mod\work\inizzh\Data\INI\Object' -Filter '*.ini' -ErrorAction SilentlyContinue)) {
  foreach ($m in [regex]::Matches([System.IO.File]::ReadAllText($f.FullName), '(?m)^\s*DisplayName\s*=\s*(\S+)')) {
    [void]$foreign.Add($m.Groups[1].Value)
  }
}
"retail DisplayName labels: $($foreign.Count)"
$reused = @()
foreach ($name in $live.Keys) {
  $dn = $live[$name].Vals['DisplayName']
  if ($dn -and $foreign.Contains($dn)) { $reused += ('{0} -> {1}' -f $name, $dn) }
}
if ($reused.Count -gt 0) { $fails.Add(('REUSES BASE LABEL {0}' -f ($reused -join '; '))) }

# ---- 4. objects with no DisplayName ----
$nameless = @($live.Keys | Where-Object { -not $live[$_].Vals.ContainsKey('DisplayName') })
if ($nameless.Count -gt 0) { $fails.Add(('NO DISPLAYNAME   {0}' -f ($nameless -join ', '))) }

''
'=== CheckObjectFields summary ==='
"failures: $($fails.Count)"
$fails | Sort-Object -Unique | ForEach-Object { '  ' + $_ }
''
if ($fails.Count -eq 0) { 'RESULT: PASS'; exit 0 } else { 'RESULT: FAIL'; exit 1 }
