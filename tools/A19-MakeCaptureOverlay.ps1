# A19-MakeCaptureOverlay.ps1 - build the scratch .big used ONLY to make in-game
# captures feasible: fast build times, tiny costs, no prerequisites, and extra
# construct buttons for objects that otherwise have none (Patriot, Abrams, LightTank).
#
# INSTALL TARGET: Documents\...\Command and Conquer Generals Zero Hour Data\UkraineMod\
# The -mod argument names that DIRECTORY and the engine loads every *.big inside it
# with overwrite=TRUE (BIGFileSystem.cpp:284-289). Name it zz_* so it loads after
# UkraineMod.big and wins every duplicate definition.
#
# CLEANUP: tools\A19-RemoveCaptureOverlay.ps1. DO NOT leave this installed.
param(
  [string]$OutBig = 'C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data\UkraineMod\zz_UkraineCapture.big',
  [switch]$InstallOnly
)
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$src = Join-Path $w 'mod\uk\Data\INI\Object\UkraineFaction.ini'
$stage = Join-Path $w 'mod\work\capture\overlay'
New-Item -ItemType Directory -Force (Join-Path $stage 'Data\INI\Object') | Out-Null
New-Item -ItemType Directory -Force (Join-Path $stage 'Data\INI\CommandSet') | Out-Null
New-Item -ItemType Directory -Force (Join-Path $stage 'Data\INI\CommandButton') | Out-Null

# ---------- 2. command-set retargeting ----------
# CommandSet names THROW on duplicate (ControlBar.cpp:2033-2034), so the capture sets get
# NEW names and the two objects are retargeted inside their copied blocks.
$targets = @{
  'Ukr_GLAInfantryWorker' = 'CommandSet = UkrCapWorkerCommandSet'
  'Ukr_GLAArmsDealer'     = 'CommandSet = UkrCapArmsDealerCommandSet'
  'Ukr_GLABarracks'       = 'CommandSet = UkrCapBarracksCommandSet'
}

# ---------- 1. object overrides: copy every Object block verbatim, then rewrite ----------
$lines = [System.IO.File]::ReadAllLines($src)
$out = New-Object System.Collections.ArrayList
$stats = @{ blocks = 0; cost = 0; time = 0; prereq = 0; retarget = 0 }
$i = 0
while ($i -lt $lines.Count) {
  $ln = $lines[$i]
  if ($ln -match '^Object\s+(\S+)') {
    $stats.blocks++
    $curName = $Matches[1]
    [void]$out.Add($ln)
    $i++
    # The Object block terminates at its column-0 End (nested block Ends are indented -
    # verified against the shipped file). Copy verbatim except the three rewritten fields.
    while ($i -lt $lines.Count) {
      $l = $lines[$i]
      if ($l -match '^(\s*)BuildCost\s*=' -and $l -notmatch '^\s*;')      { $l = $Matches[1] + 'BuildCost = 1'; $stats.cost++ }
      elseif ($l -match '^(\s*)BuildTime\s*=' -and $l -notmatch '^\s*;') { $l = $Matches[1] + 'BuildTime = 0.1'; $stats.time++ }
      elseif ($l -match '^(\s*)Prerequisites\s*=' -and $l -notmatch '^\s*;') { $l = $Matches[1] + '; capture-overlay: prereq removed'; $stats.prereq++ }
      elseif ($targets.ContainsKey($curName) -and $l -match '^(\s*)CommandSet\s*=\s*\S+\s*$') { $l = $Matches[1] + $targets[$curName]; $stats.retarget++ }
      [void]$out.Add($l)
      if ($l -match '^End\s*$') { $i++; break }
      $i++
    }
    continue
  }
  [void]$out.Add($ln)
  $i++
}
$objPath = Join-Path $stage 'Data\INI\Object\zzCaptureObjects.ini'
[System.IO.File]::WriteAllLines($objPath, $out, [System.Text.Encoding]::ASCII)

# sanity: the rewritten file must contain one BuildCost = 1 for every original BuildCost line,
# and the same total line count (only in-place rewrites, no structural change).
$origCost = ($lines | Where-Object { $_ -match '^\s*BuildCost\s*=' }).Count
$origTime = ($lines | Where-Object { $_ -match '^\s*BuildTime\s*=' }).Count
$origPre  = ($lines | Where-Object { $_ -match '^\s*Prerequisites\s*=' }).Count
$newLineCount = $out.Count
if ($newLineCount -ne $lines.Count) { Write-Host "FATAL: line count changed ($($lines.Count) -> $newLineCount)"; exit 1 }
if ($stats.cost -ne $origCost -or $stats.time -ne $origTime -or $stats.prereq -ne $origPre) {
  Write-Host ("FATAL: rewrite counts differ: cost {0}/{1} time {2}/{3} prereq {4}/{5}" -f $stats.cost, $origCost, $stats.time, $origTime, $stats.prereq, $origPre)
  exit 1
}
if ($stats.retarget -lt 2) { Write-Host ("FATAL: expected at least 2 command-set retargets, got {0}" -f $stats.retarget); exit 1 }
Write-Host ("objects rewritten: {0} blocks, {1} BuildCost, {2} BuildTime, {3} Prereqs, {4} retargets" -f $stats.blocks, $stats.cost, $stats.time, $stats.prereq, $stats.retarget)

# ---------- 2. construct buttons for objects with no button ----------
$btn = @'
; capture-only construct buttons (scratch overlay, never ships)
CommandButton UkrCap_ConstructPatriot
  Command           = DOZER_CONSTRUCT
  Object            = Ukr_PatriotBattery
  TextLabel         = OBJECT:UkrPatriot
  ButtonImage       = SAPatriot
  ButtonBorderType  = BUILD
End

CommandButton UkrCap_ConstructAbrams
  Command           = UNIT_BUILD
  Object            = Ukr_AmericaTankAbrams
  TextLabel         = OBJECT:UkrAbrams
  ButtonImage       = SACLeopard
  ButtonBorderType  = BUILD
End

CommandButton UkrCap_ConstructLightTank
  Command           = UNIT_BUILD
  Object            = Ukr_GALightTank
  TextLabel         = OBJECT:UkrT64
  ButtonImage       = SUScorpion
  ButtonBorderType  = BUILD
End

CommandButton UkrCap_ConstructVolunteer
  Command           = UNIT_BUILD
  Object            = Ukr_StormVolunteer
  TextLabel         = OBJECT:UkrVolunteer
  ButtonImage       = SURebel
  ButtonBorderType  = BUILD
End

CommandButton UkrCap_ConstructShtab
  Command           = UNIT_BUILD
  Object            = Ukr_Shtab
  TextLabel         = OBJECT:UkrShtab
  ButtonImage       = SNTransport
  ButtonBorderType  = BUILD
End

CommandButton UkrCap_ConstructLiutyi
  Command           = UNIT_BUILD
  Object            = Ukr_Liutyi
  TextLabel         = OBJECT:UkrLiutyi
  ButtonImage       = SABattleDrone
  ButtonBorderType  = BUILD
End
'@
[System.IO.File]::WriteAllText((Join-Path $stage 'Data\INI\CommandButton\zzCaptureButtons.ini'), $btn, [System.Text.Encoding]::ASCII)

# ---------- 3. capture command sets (NEW names - duplicates of existing names throw) ----------
$sets = @'
; capture-only command sets (scratch overlay, never ships).
; The two objects that use them are retargeted in zzCaptureObjects.ini.
; base worker set + capture slots 8 (patriot), 12 (light tank); arms dealer + 5 (abrams), 6 (bober).
CommandSet UkrCapWorkerCommandSet
  1  = Ukr_Command_ConstructGLASupplyStash
  2  = Ukr_Command_ConstructGLADemoTrap
  3  = Ukr_Command_ConstructGLABarracks
  4  = Ukr_Command_ConstructGLAPalace
  5  = Ukr_Command_ConstructGLAStingerSite
  6  = Ukr_Command_ConstructGLABlackMarket
  7  = Ukr_Command_ConstructGLATunnelNetwork
  8  = UkrCap_ConstructPatriot
  9  = Ukr_Command_ConstructGLAArmsDealer
  10 = Ukr_Command_ConstructGLACommandCenter
  11 = Ukr_Command_ConstructAmericaAirfield
  12 = UkrCap_ConstructLightTank
  13 = Command_SetRallyPoint
  14 = Command_Sell
End

CommandSet UkrCapBarracksCommandSet
  1  = Ukr_Command_ConstructGLAInfantryRebel
  2  = Ukr_Command_ConstructGLAInfantryRPGTrooper
  3  = Ukr_Command_ConstructGLAInfantryTerrorist
  4  = Ukr_Command_ConstructGLAInfantryAngryMob
  5  = Ukr_Command_ConstructGLAInfantryHijacker
  6  = Command_ConstructUkrSokol
  7  = Ukr_Command_ConstructGLAInfantrySaboteur
  9  = Ukr_Command_ConstructUkrFPVDrone
  10 = UkrCap_ConstructVolunteer
  12 = Ukr_Command_ConstructChinaInfantryBlackLotus
  13 = Command_SetRallyPoint
  14 = Command_Sell
End

CommandSet UkrCapArmsDealerCommandSet
  1  = Ukr_Command_ConstructGLATankScorpion
  2  = Ukr_Command_ConstructGLAVehicleTechnical
  3  = Ukr_Command_ConstructUkrSpyDrone
  4  = Ukr_Command_ConstructGLAVehicleQuadCannon
  5  = UkrCap_ConstructAbrams
  6  = Command_ConstructUkrBober
  7  = Ukr_Command_ConstructGLATankMarauder
  8  = Ukr_Command_ConstructGLAVehicleBombTruck
  9  = Ukr_Command_ConstructGLAVehicleScudLauncher
  10 = UkrCap_ConstructShtab
  11 = Ukr_Command_ConstructGLAScudStorm
  13 = Command_SetRallyPoint
  14 = Command_Sell
End
'@
[System.IO.File]::WriteAllText((Join-Path $stage 'Data\INI\CommandSet\zzCaptureSets.ini'), $sets, [System.Text.Encoding]::ASCII)

if ($InstallOnly) { exit 0 }

# ---------- 4. pack ----------
& (Join-Path $w 'tools\BigPack.ps1') -OutPath $OutBig -OverlayDir $stage
if (-not (Test-Path $OutBig)) { Write-Host 'PACK FAILED'; exit 1 }
Write-Host ("packed {0:N0} bytes -> {1}" -f (Get-Item $OutBig).Length, $OutBig)

