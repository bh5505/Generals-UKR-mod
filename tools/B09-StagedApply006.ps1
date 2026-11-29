# B09-StagedApply006.ps1 - stage the post-fragment tree for 006 gate verification.
# Copies the REAL mod\uk (which already carries B-09's applied edits) to a temp
# staging root and applies the two fragments (CommandButtons; csf is not read by
# the gates). Gates then run against the staging root.
$ErrorActionPreference = 'Stop'
$proj = 'C:\Users\libby\Default Project'
$stage = 'C:\Users\libby\AppData\Local\Temp\opencode\upg006\mod\uk'

if (Test-Path (Split-Path $stage)) { Remove-Item (Split-Path $stage) -Recurse -Force }
New-Item -ItemType Directory -Force (Split-Path $stage) | Out-Null
Copy-Item (Join-Path $proj 'mod\uk') $stage -Recurse
# gates read the retail donor tree from mod\work - copy that too
New-Item -ItemType Directory -Force (Join-Path (Split-Path $stage) 'work') | Out-Null
Copy-Item (Join-Path $proj 'mod\work\INIZH') (Join-Path (Split-Path $stage) 'work\INIZH') -Recurse
"staged copy done"

# ---- PART A: buttons ----
$btnPath = Join-Path $stage 'Data\INI\CommandButton\UkraineHandwrittenButtons.ini'
$block = @"

; ===== B-09 006: delivery timers + composite armour (2026-11-28) =====
CommandButton Ukr_Command_UpgradeF16Approval
  Command           = PLAYER_UPGRADE
  Upgrade           = Upgrade_UkrF16Approval
  TextLabel         = CONTROLBAR:UpgradeUkrF16Approval
  DescriptLabel     = CONTROLBAR:ToolTipUpgradeUkrF16Approval
  ButtonImage       = ukr_sci_air
  ButtonBorderType  = UPGRADE
End

CommandButton Ukr_Command_UpgradeHimarsDelivery
  Command           = PLAYER_UPGRADE
  Upgrade           = Upgrade_UkrHimarsDelivery
  TextLabel         = CONTROLBAR:UpgradeUkrHimarsDelivery
  DescriptLabel     = CONTROLBAR:ToolTipUpgradeUkrHimarsDelivery
  ButtonImage       = ukr_sci_himars
  ButtonBorderType  = UPGRADE
End

CommandButton Ukr_Command_UpgradeCompositeArmour
  Command           = PLAYER_UPGRADE
  Upgrade           = Upgrade_UkrCompositeArmour
  Science           = SCIENCE_UkrArmour
  TextLabel         = CONTROLBAR:UpgradeUkrCompositeArmour
  DescriptLabel     = CONTROLBAR:ToolTipUpgradeUkrCompositeArmour
  ButtonImage       = ukr_upg_armour
  ButtonBorderType  = UPGRADE
End

CommandButton Ukr_Command_ConstructUkrF16
  Command       = UNIT_BUILD
  Object        = Ukr_AmericaJetF16
  TextLabel     = CONTROLBAR:ConstructUkrF16
  ButtonImage   = ukr_upg_mig
  ButtonBorderType        = BUILD
  DescriptLabel = CONTROLBAR:ToolTipConstructUkrF16
End
"@
Add-Content -Path $btnPath -Value $block -Encoding UTF8
"buttons staged"
