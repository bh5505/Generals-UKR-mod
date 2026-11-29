# B09-DroneModules.ps1 - FibreOptic consumer modules on the three combat drones.
# Pattern: StealthUpdate (Rebel pattern, InnateStealth=No) + StealthUpgrade +
# MaxHealthUpgrade +25, all TriggeredBy = Upgrade_UkrFibreOptic.
$ErrorActionPreference = 'Stop'
$p = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object\UkraineFaction.ini'
$c = [System.Collections.Generic.List[string]](Get-Content $p)

function FindLine([string]$anchor, [int]$from = 0) {
  for ($i = $from; $i -lt $script:c.Count; $i++) { if ($script:c[$i].Contains($anchor)) { return $i } }
  throw "anchor not found: $anchor"
}

$done = 0
foreach ($obj in @('Object Ukr_FPVDrone', 'Object Ukr_Bober', 'Object Ukr_SpyDrone')) {
  $start = FindLine $obj
  $det = FindLine 'Behavior = StealthDetectorUpdate' $start
  $detEnd = FindLine 'End' ($det + 1)
  $tag = switch -Regex ($obj) {
    'FPVDrone' { 'UkrFibFPV' }
    'Bober'    { 'UkrFibBob' }
    'SpyDrone' { 'UkrFibSpy' }
  }
  $mods = @(
  '  ; B-09 006: the fibre-optic kit (SCIENCE_UkrDrone3 licence). The StealthUpdate',
  '  ;  is the Rebel pattern (InnateStealth = No): the StealthUpgrade below flips',
  '  ;  OBJECT_STATUS_CAN_STEALTH and this update does the hiding (StealthUpdate.cpp:457).',
  "  Behavior = StealthUpdate ModuleTag_$tag`Stealth",
  '    StealthDelay                = 2500 ; msec',
  '    StealthForbiddenConditions  = ATTACKING USING_ABILITY',
  '    MoveThresholdSpeed          = 3',
  '    InnateStealth               = No ;Requires upgrade first',
  '    OrderIdleEnemiesToAttackMeUponReveal  = Yes',
  '  End',
  "  Behavior = StealthUpgrade ModuleTag_$tag`Upg",
  '    TriggeredBy = Upgrade_UkrFibreOptic',
  '  End',
  "  Behavior = MaxHealthUpgrade ModuleTag_$tag`Hp",
  '    TriggeredBy = Upgrade_UkrFibreOptic',
  '    AddMaxHealth = 25.0',
  '    ChangeType = ADD_CURRENT_HEALTH_TOO',
  '  End'
  )
  $c.InsertRange($detEnd + 1, [System.Collections.Generic.List[string]]$mods)
  $done++
}
if ($done -ne 3) { throw "expected 3 drones, did $done" }
[System.IO.File]::WriteAllLines($p, $c, (New-Object System.Text.UTF8Encoding($false)))
"fibre-optic modules wired on $done drones"
