# B09-StagedApply.ps1 - stage the post-fragment tree for gate verification.
# Copies mod\uk to a temp staging root and applies UPGRADES-005-FRAGMENTS.txt
# programmatically (the three exception files included), WITHOUT touching the
# real tree. Gates then run against the staging root.
$ErrorActionPreference = 'Stop'
$proj = 'C:\Users\libby\Default Project'
$stage = 'C:\Users\libby\AppData\Local\Temp\opencode\upg005\mod\uk'

if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Force (Split-Path $stage) | Out-Null
Copy-Item (Join-Path $proj 'mod\uk') $stage -Recurse
"staged copy done"

# ---------- PART A: Object file ----------
$objPath = Join-Path $stage 'Data\INI\Object\UkraineFaction.ini'
$t = [System.IO.File]::ReadAllText($objPath)

function Rep([string]$old, [string]$new) {
  # normalize to the file's CRLF line endings (the script file itself is LF)
  $old = ($old -split "`r?`n") -join "`r`n"
  $new = ($new -split "`r?`n") -join "`r`n"
  if (-not $script:t.Contains($old)) { throw "anchor not found: $old" }
  $n = [System.Text.RegularExpressions.Regex]::Matches($script:t, [System.Text.RegularExpressions.Regex]::Escape($old)).Count
  $script:t = $script:t.Replace($old, $new)
  return $n
}

# A1 winter coats (4 + 4)
Rep "  UpgradeCameo1 = Upgrade_GLAWorkerShoes" "  UpgradeCameo1 = Upgrade_UkrWinterCoats" | Out-Null
Rep "    TriggeredBy = Upgrade_GLAWorkerShoes" "    TriggeredBy = Upgrade_UkrWinterCoats" | Out-Null
# A2/A3 token replaces
Rep "Upgrade_GLAFortifiedStructure" "Upgrade_UkrRoofCages" | Out-Null
Rep "Upgrade_GLACamouflage" "Upgrade_UkrNetPaint" | Out-Null
# A4.1-4.4 cameo retargets/removals
Rep "  UpgradeCameo1 = Upgrade_GLAAnthraxBeta" "  ;UpgradeCameo1 = NONE" | Out-Null
Rep "  UpgradeCameo5 = Upgrade_GLAAnthraxBeta" "  ;UpgradeCameo5 = NONE" | Out-Null
Rep "  UpgradeCameo4 = Upgrade_GLAAnthraxBeta" "  ;UpgradeCameo4 = NONE" | Out-Null
Rep "  UpgradeCameo2 = Upgrade_GLAAnthraxBeta" "  UpgradeCameo2 = Upgrade_UkrVehicleCages" | Out-Null
# A4.5 / A4.6 conflict lists
Rep "    ConflictsWith = Upgrade_GLABombTruckHighExplosiveBomb Upgrade_GLAAnthraxBeta" "    ConflictsWith = Upgrade_GLABombTruckHighExplosiveBomb" | Out-Null
Rep "    ConflictsWith = Upgrade_GLAAnthraxBeta" "" | Out-Null
# A4.9 comment honesty
Rep "  ;* 3) Anthrax (bio-bomb and anthrax upgrade)" "  ;* 3) (removed with Upgrade_GLAAnthraxBeta - GLA toxin identity)" | Out-Null
Rep "  ;* 6) High explosive anthrax (high explosive, bio-bomb, and anthrax upgrades)" "  ;* 6) (removed with Upgrade_GLAAnthraxBeta - GLA toxin identity)" | Out-Null

function DeleteBlockByAnchor([string]$startAnchor, [int]$headerLines, [string]$endTag) {
  $lines = [System.Collections.Generic.List[string]]($script:t -split "`r?`n")
  $idx = -1
  for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i].Contains($startAnchor)) { $idx = $i; break } }
  if ($idx -lt 0) { throw "block anchor not found: $startAnchor" }
  $start = $idx - $headerLines
  $end = -1
  for ($i = $idx; $i -lt $lines.Count; $i++) { if ($lines[$i].Trim() -eq $endTag) { $end = $i; break } }
  if ($end -lt 0) { throw "End not found for $startAnchor" }
  $count = $end - $start + 1
  if ($end + 1 -lt $lines.Count -and $lines[$end + 1].Trim() -eq '') { $count++ }
  $lines.RemoveRange($start, $count)
  $script:t = [string]::Join("`r`n", $lines)
  "deleted $count lines at $start ($startAnchor)"
}

# A4.7 / A4.8 bomb truck dead combos (anchor line is 1 below the ;*** header line)
DeleteBlockByAnchor "EXCLUSIVE EFFECT COMBINATION 3 - Anthrax explosion" 1 "End"
DeleteBlockByAnchor "EXCLUSIVE EFFECT COMBINATION 6 - High explosive Anthrax explosion" 1 "End"
# A4.10 weapon set swap module
DeleteBlockByAnchor "Behavior = WeaponSetUpgrade ModuleTag_23" 0 "End"

function DeleteWeaponSet([string]$secondaryWeapon) {
  $lines = [System.Collections.Generic.List[string]]($script:t -split "`r?`n")
  $idx = -1
  for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -eq $secondaryWeapon) { $idx = $i; break } }
  if ($idx -lt 0) { throw "weapon set not found: $secondaryWeapon" }
  $start = -1
  for ($i = $idx; $i -ge 0; $i--) { if ($lines[$i] -eq '  WeaponSet') { $start = $i; break } }
  $end = -1
  for ($i = $idx; $i -lt $lines.Count; $i++) { if ($lines[$i].Trim() -eq 'End') { $end = $i; break } }
  if ($start -lt 0 -or $end -lt 0) { throw "bounds not found for $secondaryWeapon" }
  $count = $end - $start + 1
  if ($end + 1 -lt $lines.Count -and $lines[$end + 1].Trim() -eq '') { $count++ }
  $lines.RemoveRange($start, $count)
  $script:t = [string]::Join("`r`n", $lines)
  "deleted weapon set $secondaryWeapon"
}
# A4.11-13 the three unreachable anthrax weapon sets
DeleteWeaponSet '    Weapon = SECONDARY SCUDLauncherGunAnthrax'
DeleteWeaponSet '    Weapon = SECONDARY SCUDLauncherGunAnthraxPlusOne'
DeleteWeaponSet '    Weapon = SECONDARY SCUDLauncherGunAnthraxPlusTwo'

# A5.1 Technical
Rep "  ButtonImage            = UkrPortrait_Pickup" "  ButtonImage            = UkrPortrait_Pickup`r`n  UpgradeCameo1 = Upgrade_UkrVehicleCages" | Out-Null
Rep @"
  WeaponSet
    Conditions = None
    Weapon = PRIMARY Ukr_TechnicalMachineGunWeapon
  End
  ArmorSet
    Conditions      = None
    Armor           = TruckArmor
    DamageFX        = TruckDamageFX
  End
"@ @"
  WeaponSet
    Conditions = None
    Weapon = PRIMARY Ukr_TechnicalMachineGunWeapon
  End
  ArmorSet
    Conditions      = None
    Armor           = TruckArmor
    DamageFX        = TruckDamageFX
  End
  ArmorSet
    Conditions      = PLAYER_UPGRADE
    Armor           = UkrCagedTruckArmor
    DamageFX        = TruckDamageFX
  End
  Behavior = ArmorUpgrade ModuleTag_UkrCageT
    TriggeredBy = Upgrade_UkrVehicleCages
  End
"@ | Out-Null
# A5.2 Quad Cannon
Rep "  ;UpgradeCameo3 = XXX" "  UpgradeCameo3 = Upgrade_UkrVehicleCages" | Out-Null
Rep @"
  ArmorSet
    Conditions      = None
    Armor           = QuadCannonArmor
    DamageFX        = TankDamageFX
  End
"@ @"
  ArmorSet
    Conditions      = None
    Armor           = QuadCannonArmor
    DamageFX        = TankDamageFX
  End
  ArmorSet
    Conditions      = PLAYER_UPGRADE
    Armor           = UkrCagedQuadCannonArmor
    DamageFX        = TankDamageFX
  End
  Behavior = ArmorUpgrade ModuleTag_UkrCageQ
    TriggeredBy = Upgrade_UkrVehicleCages
  End
"@ | Out-Null
# A5.3 T-64
Rep "  DisplayName = OBJECT:UkrT64" "  DisplayName = OBJECT:UkrT64`r`n  SelectPortrait         = UkrPortrait_T64`r`n  ButtonImage            = UkrPortrait_T64`r`n  UpgradeCameo1 = Upgrade_UkrVehicleCages" | Out-Null
Rep @"
  ArmorSet
    Conditions    = None
    Armor         = TruckArmor
    DamageFX      = TankDamageFX
  End
"@ @"
  ArmorSet
    Conditions    = None
    Armor         = TruckArmor
    DamageFX      = TankDamageFX
  End
  ArmorSet
    Conditions    = PLAYER_UPGRADE
    Armor         = UkrCagedTruckArmor
    DamageFX      = TankDamageFX
  End
  Behavior = ArmorUpgrade ModuleTag_UkrCageL
    TriggeredBy = Upgrade_UkrVehicleCages
    ConflictsWith = Upgrade_UkrReactiveArmour ; one PLAYER_UPGRADE armor set per object
  End
"@ | Out-Null
# A5.4 M142 truck
Rep @"
  ArmorSet
    Conditions      = None
    Armor           = TruckArmor
    DamageFX        = TankDamageFX
  End
"@ @"
  ArmorSet
    Conditions      = None
    Armor           = TruckArmor
    DamageFX        = TankDamageFX
  End
  ArmorSet
    Conditions      = PLAYER_UPGRADE
    Armor           = UkrCagedTruckArmor
    DamageFX        = TankDamageFX
  End
  Behavior = ArmorUpgrade ModuleTag_UkrCageH
    TriggeredBy = Upgrade_UkrVehicleCages
  End
"@ | Out-Null

[System.IO.File]::WriteAllText($objPath, $t, (New-Object System.Text.UTF8Encoding($false)))
"object file staged"

# ---------- PART B: mapped images ----------
$miPath = Join-Path $stage 'Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$frag = [System.IO.File]::ReadAllText((Join-Path $proj 'mod\work\UPGRADES-005-mappedimages.txt'))
Add-Content -Path $miPath -Value $frag -Encoding UTF8
"mapped images staged"

# ---------- PART C: buttons ----------
$btnPath = Join-Path $stage 'Data\INI\CommandButton\UkraineHandwrittenButtons.ini'
$btnBlock = @"

; ===== B-09 upgrades & progression pass (2026-11-28) - palace/black-market re-theme =====
CommandButton Ukr_Command_UpgradeWinterCoats
  Command           = PLAYER_UPGRADE
  Upgrade           = Upgrade_UkrWinterCoats
  TextLabel         = CONTROLBAR:UpgradeUkrWinterCoats
  DescriptLabel     = CONTROLBAR:ToolTipUpgradeUkrWinterCoats
  ButtonImage       = ukr_upg2_coats
  ButtonBorderType  = UPGRADE
End

CommandButton Ukr_Command_UpgradeRoofCages
  Command           = PLAYER_UPGRADE
  Upgrade           = Upgrade_UkrRoofCages
  TextLabel         = CONTROLBAR:UpgradeUkrRoofCages
  DescriptLabel     = CONTROLBAR:ToolTipUpgradeUkrRoofCages
  ButtonImage       = ukr_upg2_roofcages
  ButtonBorderType  = UPGRADE
End

CommandButton Ukr_Command_UpgradeNetPaint
  Command           = PLAYER_UPGRADE
  Upgrade           = Upgrade_UkrNetPaint
  TextLabel         = CONTROLBAR:UpgradeUkrNetPaint
  DescriptLabel     = CONTROLBAR:ToolTipUpgradeUkrNetPaint
  ButtonImage       = ukr_upg2_netpaint
  ButtonBorderType  = UPGRADE
End

CommandButton Ukr_Command_UpgradeVehicleCages
  Command           = PLAYER_UPGRADE
  Upgrade           = Upgrade_UkrVehicleCages
  TextLabel         = CONTROLBAR:UpgradeUkrVehicleCages
  DescriptLabel     = CONTROLBAR:ToolTipUpgradeUkrVehicleCages
  ButtonImage       = ukr_upg2_vehiclecages
  ButtonBorderType  = UPGRADE
End
"@
Add-Content -Path $btnPath -Value $btnBlock -Encoding UTF8
"buttons staged"

# ---------- sanity: no stragglers ----------
$left = Select-String -Path $objPath -Pattern "Upgrade_GLAWorkerShoes|Upgrade_GLAFortifiedStructure|Upgrade_GLACamouflage|Upgrade_GLAAnthraxBeta|SCUDLauncherGunAnthrax" | ForEach-Object { "$($_.LineNumber): $($_.Line.Trim())" }
if ($left) { "!! REMAINING REFS:"; $left } else { "clean: no references to the four replaced upgrades remain in the staged object file" }
