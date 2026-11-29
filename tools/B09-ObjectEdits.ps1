# B09-ObjectEdits.ps1 - B-09 006 pass: consumer modules + M142 prereq + F-16 object.
# Applies to the REAL tree (allowed this cycle). Every edit is line-anchored on text
# verified by the author. Backs up UkraineFaction.ini first.
$ErrorActionPreference = 'Stop'
$p = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object\UkraineFaction.ini'
Copy-Item $p "$p.bak-pre-006"
$c = [System.Collections.Generic.List[string]](Get-Content $p)

function FindLine([string]$anchor, [int]$from = 0) {
  for ($i = $from; $i -lt $script:c.Count; $i++) { if ($script:c[$i].Contains($anchor)) { return $i } }
  throw "anchor not found: $anchor"
}
function InsertAfter([int]$idx, [string[]]$lines) {
  $script:c.InsertRange($idx + 1, [System.Collections.Generic.List[string]]$lines)
}

# ---------------------------------------------------------------- E1 Shilka
# E1a: three PLAYER_UPGRADE weapon sets after the CRATEUPGRADE_TWO set's End.
$i = FindLine 'Conditions = CRATEUPGRADE_TWO '                     # weapon set header
$end = FindLine 'Weapon = SECONDARY QuadCannonGunUpgradeTwoAir'     # inside that set
$setEnd = FindLine 'End' $end
$shilkaSets = @(
'  WeaponSet',
'    Conditions = PLAYER_UPGRADE',
'    Weapon = PRIMARY Ukr_QuadCannonGunCB',
'    Weapon = SECONDARY Ukr_QuadCannonGunCBAir',
'  End',
'  WeaponSet',
'    Conditions = PLAYER_UPGRADE CRATEUPGRADE_ONE',
'    Weapon = PRIMARY Ukr_QuadCannonGunCBOne',
'    Weapon = SECONDARY Ukr_QuadCannonGunCBAirOne',
'  End',
'  WeaponSet',
'    Conditions = PLAYER_UPGRADE CRATEUPGRADE_TWO',
'    Weapon = PRIMARY Ukr_QuadCannonGunCBTwo',
'    Weapon = SECONDARY Ukr_QuadCannonGunCBAirTwo',
'  End'
)
InsertAfter $setEnd $shilkaSets
# E1b: WeaponSetUpgrade + SubObjectsUpgrade (counter-battery) after the AutoHeal block
$i = FindLine 'Behavior = AutoHealBehavior ModuleTag_06'
$healEnd = FindLine 'End' ($i + 1)
$cbMods = @(
'  ; B-09 006: counter-battery upgrade - range sets above + the deployed radar dish',
'  Behavior = WeaponSetUpgrade ModuleTag_UkrCBSet',
'    TriggeredBy = Upgrade_UkrCounterBattery',
'  End',
'  Behavior = SubObjectsUpgrade ModuleTag_UkrCBDish',
'    TriggeredBy    = Upgrade_UkrCounterBattery',
'    ShowSubObjects = UKRQ1QUAD.Q1RADARDISH01 UKRQ1QUAD_D.Q1RADARDISH01',
'  End'
)
InsertAfter $healEnd $cbMods
# E1c: hide the dish in all 9 draw states (the upgrade re-shows it)
$hidden = 0
for ($i = 0; $i -lt $c.Count; $i++) {
  if ($c[$i] -match 'HideSubObject = UKRQ1QUAD(_D)?\.Q1TURRET') {
    $d = if ($c[$i].Contains('UKRQ1QUAD_D')) { 'UKRQ1QUAD_D.Q1RADARDISH01' } else { 'UKRQ1QUAD.Q1RADARDISH01' }
    $c[$i] = $c[$i] + ' ' + $d
    $hidden++
  }
}
if ($hidden -ne 9) { throw "expected 9 Shilka hide lines, got $hidden" }

# ---------------------------------------------------------------- E2 T-64 AP gun
$i = FindLine 'Weapon                  = PRIMARY CrusaderTankGun'
$setEnd = FindLine 'End' $i
$ap = @(
'  ; B-09 006: anti-armour shells - +25% AP gun when Upgrade_UkrAPShells is owned',
'  WeaponSet',
'    Conditions              = PLAYER_UPGRADE',
'    Weapon                  = PRIMARY Ukr_T64APGun',
'  End',
'  Behavior = WeaponSetUpgrade ModuleTag_UkrAPSet',
'    TriggeredBy = Upgrade_UkrAPShells',
'  End'
)
InsertAfter $setEnd $ap

# ---------------------------------------------------------------- E3 MiG airframe
$i = FindLine 'Behavior        = MaxHealthUpgrade ModuleTag_10'
$migEnd = FindLine 'End' ($i + 2)
$mig = @(
'  ; B-09 006: purchasable airframe repairs (retail ChinaAircraftArmor pattern,',
'  ;  same +40 numbers as ChinaAir.ini:822-825)',
'  Behavior        = MaxHealthUpgrade ModuleTag_UkrMiGArm',
'    TriggeredBy   = Upgrade_UkrMiGArmour',
'    AddMaxHealth  = 40.0',
'    ChangeType    = ADD_CURRENT_HEALTH_TOO',
'  End'
)
InsertAfter $migEnd $mig

# ------------------------------------------------- E4 Strilets + Dobrobat +40 HP
$i = FindLine 'Behavior = StealthUpgrade ModuleTag_10'   # first = Strilets
$sEnd = FindLine 'End' ($i + 2)
InsertAfter $sEnd @(
'  ; B-09 006: composite armour (retail CompositeArmor pattern: +40 HP on 120)',
'  Behavior = MaxHealthUpgrade ModuleTag_UkrCompS',
'    TriggeredBy = Upgrade_UkrCompositeArmour',
'    AddMaxHealth = 40.0',
'    ChangeType = ADD_CURRENT_HEALTH_TOO',
'  End'
)
$i = FindLine 'Behavior = StealthUpgrade ModuleTag_10' ($sEnd + 1)  # second = Dobrobat
$sEnd = FindLine 'End' ($i + 2)
InsertAfter $sEnd @(
'  ; B-09 006: composite armour (retail CompositeArmor pattern: +40 HP on 120)',
'  Behavior = MaxHealthUpgrade ModuleTag_UkrCompV',
'    TriggeredBy = Upgrade_UkrCompositeArmour',
'    AddMaxHealth = 40.0',
'    ChangeType = ADD_CURRENT_HEALTH_TOO',
'  End'
)

# ---------------------------------------------------------------- E5 Scorpion armour
$i = FindLine 'Behavior = AutoHealBehavior ModuleTag_06'   # Shilka used this first; find the Scorpion one later
$scorp = FindLine 'Object Ukr_GATankScorpion'
$i = FindLine 'Behavior = AutoHealBehavior' $scorp
$healEnd = FindLine 'End' ($i + 1)
InsertAfter $healEnd @(
'  ; B-09 006: reactive plates (TankArmor -> UpgradedTankArmor, retail-shared:',
'  ;  INIZH Armor.ini:168 - crush 50->30, small arms 25->20, flame 25->10, poison 25->10)',
'  Behavior = ArmorUpgrade ModuleTag_UkrReactiveArm',
'    TriggeredBy = Upgrade_UkrReactiveArmour',
'  End'
)
$armorSetLine = FindLine 'Conditions      = None' (FindLine 'ArmorSet' $scorp)
$asEnd = FindLine 'End' $armorSetLine
InsertAfter $asEnd @(
'  ArmorSet',
'    Conditions      = PLAYER_UPGRADE',
'    Armor           = UpgradedTankArmor',
'    DamageFX        = TankDamageFX',
'  End'
)

# ---------------------------------------------------------------- E6 BombTruck cages
$bt = FindLine 'Object Ukr_GAVehicleBombTruck'
$armorSetLine = FindLine 'Conditions      = None' (FindLine 'ArmorSet' $bt)
$asEnd = FindLine 'End' $armorSetLine
InsertAfter $asEnd @(
'  ArmorSet',
'    Conditions      = PLAYER_UPGRADE',
'    Armor           = UkrCagedTruckArmor',
'    DamageFX        = TruckDamageFX',
'  End',
'  ; B-09 005 follow-up: the cameo on this truck names Upgrade_UkrVehicleCages -',
'  ; give it the real consumer so the cameo is honest.',
'  Behavior = ArmorUpgrade ModuleTag_UkrCageB',
'    TriggeredBy = Upgrade_UkrVehicleCages',
'  End'
)

# ---------------------------------------------------------------- E7 Aerodrome F-16 gate
$af = FindLine 'Object Ukr_Airfield'
$i = FindLine 'Behavior = ProductionUpdate ModuleTag_12' $af
$puEnd = FindLine 'End' ($i + 1)
InsertAfter $puEnd @(
'  ; B-09 006: the F-16 approval - when the Palace research finishes, this',
'  ; command set swaps to the variant whose slot 3 is the F-16 build button.',
'  ; Mechanism: CommandSetUpgrade.cpp:64-70; retail precedent BossGeneral.ini:1366.',
'  Behavior = CommandSetUpgrade ModuleTag_UkrF16Gate',
'    TriggeredBy = Upgrade_UkrF16Approval',
'    CommandSet = Ukr_AirfieldCommandSetF16',
'  End'
)

# ------------------------------------------------- E8 Arms Dealers x3 (HIMARS gate)
foreach ($ad in @('Object Ukr_GLAArmsDealer', 'Object Ukr_Zel_GLAArmsDealer', 'Object Ukr_Hrom_GLAArmsDealer')) {
  $start = FindLine $ad
  $i = FindLine 'Behavior = ProductionUpdate' $start
  $puEnd = FindLine 'End' ($i + 1)
  $nm = $ad -replace 'Object ', ''
  InsertAfter $puEnd @(
  "  ; B-09 006: the partners' delivery - when Upgrade_UkrHimarsDelivery lands,",
  "  ; this command set swaps to the *Delivered variant whose slot 9 is the M142.",
  "  Behavior = CommandSetUpgrade ModuleTag_UkrHimarsGate",
  "    TriggeredBy = Upgrade_UkrHimarsDelivery",
  "    CommandSet = $($nm)CommandSetDelivered",
  '  End'
  )
}

# ---------------------------------------------------------------- E9 M142 science out
$m142 = FindLine 'Object Ukr_GAVehicleHimarsTruck'
$i = FindLine 'Science = SCIENCE_UkrHimars' $m142
if ($c[$i].Trim() -ne 'Science = SCIENCE_UkrHimars' -or $c[$i - 1].Trim() -notmatch 'Ukr_GLAPalace') { throw 'M142 prereq anchor mismatch' }
$c.RemoveAt($i)
$c.Insert($i, '; B-09 006: the M142 no longer waits for the SCIENCE_UkrHimars promotion -')
$c.Insert($i + 1, '; it is gated on Upgrade_UkrHimarsDelivery via the Arms Dealer command-set swap.')

[System.IO.File]::WriteAllLines($p, $c, (New-Object System.Text.UTF8Encoding($false)))
"object edits applied (E1-E9). F-16 block appended separately."
