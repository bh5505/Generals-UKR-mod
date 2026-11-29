# WireSciences.ps1 - make four purchasable sciences actually gate something.
#
# WHY (A-15, BALANCE-002 section 2.3): ten sciences are purchasable with real science points and gate
# nothing, so the player spends points on buttons that do nothing. Four of them have a natural
# consumer that already exists:
#     SCIENCE_UkrMotorPool -> Ukr_GALightTank
#     SCIENCE_UkrRecon     -> Ukr_SpyDrone
#     SCIENCE_UkrDrone1    -> Ukr_FPVDrone
#     SCIENCE_UkrHimars    -> Ukr_HimarsBattery (the 5000cr superweapon was free on completion)
#
# HOW (verified against the base game): a structure gates a buildable object through
#     Prerequisites { Science = <name> } End
# and a power gates its availability through `RequiredScience = <name>` on the OBJECT, which is how
# retail gates the Patriot (`AmericaPatriotBattery`).
#
# The other six sciences have no consumer and are reported, not wired.
param(
  [string]$Ini     = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object\UkraineFaction.ini',
  [string]$SciIni  = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Science\UkraineScience.ini',
  [string]$Backup  = 'C:\Users\libby\Default Project\mod\work\ui-wiring-backups',
  [switch]$Apply
)
$ErrorActionPreference = 'Stop'

$plan = @{
  'Ukr_GALightTank'  = 'SCIENCE_UkrMotorPool'
  'Ukr_SpyDrone'     = 'SCIENCE_UkrRecon'
  'Ukr_FPVDrone'     = 'SCIENCE_UkrDrone1'
}
$powerPlan = @{ 'Ukr_HimarsBattery' = 'SCIENCE_UkrHimars' }

# verify the sciences exist
foreach ($s in (@($plan.Values) + @($powerPlan.Values))) {
  $c = (Select-String -Path $SciIni -Pattern ('^\s*Science\s+' + [regex]::Escape($s) + '\s*$')).Count
  if (-not $c) { "ABORT: science $s is not defined"; exit 1 }
}
'sciences verified'

$l = [System.IO.File]::ReadAllLines($Ini)
$changes = @()

# ---- 1. add Prerequisites { Science = ... } to the three objects ----
foreach ($obj in $plan.Keys) {
  $s = ($l | Select-String ('^Object\s+' + [regex]::Escape($obj) + '\s*$')).LineNumber
  if (-not $s) { $changes += ('MISSING OBJECT ' + $obj); continue }
  $s--; $e = $s; while ($e -lt $l.Count -and $l[$e] -notmatch '^End\s*$') { $e++ }
  if (@($l[$s..($e-1)] | Select-String '^\s*Science\s*=').Count) { $changes += ('ALREADY GATED ' + $obj); continue }
  $sci = $plan[$obj]
  # insert immediately after the last BuildCost/BuildTime line, or before the first Audio/Engineering marker
  $insert = -1
  for ($k = $s; $k -lt $e; $k++) {
    if ($l[$k] -match '^\s*BuildCost\s*=') { $insert = $k + 1 }
    if ($l[$k] -match '^\s*\*\*\* (AUDIO|ENGINEERING)') { if ($insert -lt 0) { $insert = $k }; break }
  }
  if ($insert -lt 0) { $insert = $e }
  $l = @($l[0..($insert-1)]) + @('  Prerequisites', '    Science = ' + $sci, '  End') + @($l[$insert..($l.Count-1)])
  $changes += ('GATED {0} by {1}' -f $obj, $sci)
}

# ---- 2. add RequiredScience to the Himars battery ----
foreach ($obj in $powerPlan.Keys) {
  $s = ($l | Select-String ('^Object\s+' + [regex]::Escape($obj) + '\s*$')).LineNumber
  if (-not $s) { $changes += ('MISSING OBJECT ' + $obj); continue }
  $s--; $e = $s; while ($e -lt $l.Count -and $l[$e] -notmatch '^End\s*$') { $e++ }
  if (@($l[$s..($e-1)] | Select-String 'RequiredScience').Count) { $changes += ('ALREADY HAS RequiredScience ' + $obj); continue }
  $sci = $powerPlan[$obj]
  $insert = -1
  for ($k = $s; $k -lt $e; $k++) { if ($l[$k] -match '^\s*BuildCost\s*=') { $insert = $k + 1; break } }
  if ($insert -lt 0) { $insert = $e }
  $l = @($l[0..($insert-1)]) + @('  RequiredScience = ' + $sci) + @($l[$insert..($l.Count-1)])
  $changes += ('POWER-GATED {0} by {1}' -f $obj, $sci)
}

$changes | ForEach-Object { '  ' + $_ }
if ($Apply) {
  New-Item -ItemType Directory -Force $Backup | Out-Null
  Copy-Item $Ini (Join-Path $Backup 'UkraineFaction.ini.bak-sciwire') -Force
  [System.IO.File]::WriteAllLines($Ini, $l)
  'APPLIED'
} else { 'DRY RUN' }
