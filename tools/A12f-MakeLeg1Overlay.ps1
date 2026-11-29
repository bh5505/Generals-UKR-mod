# A12f-MakeLeg1Overlay.ps1 - cycle-005 Leg 1 (Leleka flight) scratch overlay.
#
# DIFFERS FROM A19-MakeCaptureOverlay.ps1 IN THREE WAYS THAT MATTER:
#  1. It rewrites the object INI that is ACTUALLY DEPLOYED, extracted from the installed
#     UkraineMod.big, not mod\uk. The two had drifted by 32 files when this was written
#     (deployed Ukr UkraineFaction.ini 844,603 B sha 3D7BD7A5 vs mod\uk 861,130 B sha 02FFB053),
#     so an overlay built from mod\uk would inject every unreleased edit into the test.
#  2. Prerequisites are dropped by BLOCK (`Prerequisites` / `End`), not by `Prerequisites = ...`;
#     A19's `=`-only regex silently missed every block-form prerequisite in this file (45 of them).
#  3. The Leleka build button is hung on the COMMAND POST, not reached via an Aerodrome.
#     A first attempt at this leg placed the Aerodrome on the map and could not: its footprint is
#     enormous and every candidate site rejected ("obstacles in the way"), leaving a stuck red
#     ghost. The Command Post is AUTO-SELECTED at match start (cycle-005 trap #1), so a drone
#     button in slot 1 is reachable with one click and needs no placement at all.
#
# CommandSet names THROW on duplicate (ControlBar.cpp:2033-2034), so the capture set gets a NEW
# name and the CC is retargeted inside its own copied block.
#
# REMOVE AFTER THE LEG: tools\A19-RemoveCaptureOverlay.ps1 -Path <OutBig>
param(
  [string]$SourceIni = 'C:\Users\libby\Default Project\mod\work\qa\a12f-deployed\Data_INI_Object_UkraineFaction.ini',
  [string]$StageDir  = 'C:\Users\libby\Default Project\mod\work\qa\a12f-leg1-overlay',
  [string]$OutBig    = 'C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data\UkraineMod\zz_A12fLeg1.big'
)
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'

if (-not (Test-Path $SourceIni)) { throw "no source INI at $SourceIni" }
Remove-Item $StageDir -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force (Join-Path $StageDir 'Data\INI\Object') | Out-Null

$lines = [System.IO.File]::ReadAllLines($SourceIni)
$out   = New-Object System.Collections.Generic.List[string]
$stats = @{ blocks = 0; cost = 0; time = 0; prereqBlocks = 0; prereqLines = 0; retarget = 0 }

# Column-0 `End` terminates an Object block (nested Ends are indented) - the same structural
# fact A19-MakeCaptureOverlay relies on, verified against this exact file.
$targetObject = 'Ukr_GLACommandCenter'
$i = 0
while ($i -lt $lines.Count) {
  $ln = $lines[$i]
  if ($ln -match '^Object\s+(\S+)') {
    $stats.blocks++
    $curName = $Matches[1]
    $out.Add($ln); $i++
    while ($i -lt $lines.Count) {
      $l = $lines[$i]
      if ($l -match '^\s+Prerequisites\s*$' -and $l -notmatch '^\s*;') {
        # drop the whole block: the keyword line, its body, and its matching End
        $j = $i + 1
        while ($j -lt $lines.Count) {
          if ($lines[$j] -match '^\s*End\s*$') { break }
          $j++
        }
        $stats.prereqBlocks++
        $stats.prereqLines += ($j - $i + 1)
        $i = $j + 1
        continue
      }
      if ($l -match '^(\s*)BuildCost\s*=' -and $l -notmatch '^\s*;')      { $l = $Matches[1] + 'BuildCost = 1';    $stats.cost++ }
      elseif ($l -match '^(\s*)BuildTime\s*=' -and $l -notmatch '^\s*;') { $l = $Matches[1] + 'BuildTime = 0.1';  $stats.time++ }
      elseif ($curName -eq $targetObject -and $l -match '^(\s*)CommandSet\s*=\s*\S+\s*$') {
        $l = $Matches[1] + 'CommandSet = A12fLelekaCapCommandSet'
        $stats.retarget++
      }
      $out.Add($l)
      if ($l -match '^End\s*$') { $i++; break }
      $i++
    }
    continue
  }
  $out.Add($ln); $i++
}

# sanity: every BuildCost/BuildTime in the source must have been rewritten, and no
# `Prerequisites` keyword may survive.
$srcCost = @($lines | Where-Object { $_ -match '^\s*BuildCost\s*=' }).Count
$srcTime = @($lines | Where-Object { $_ -match '^\s*BuildTime\s*=' }).Count
$surviving = @($out | Where-Object { $_ -cmatch '^\s*Prerequisites\s*$' }).Count
$remainingCost = @($out | Where-Object { $_ -match '^\s*BuildCost\s*=\s*(?!1\s*$)\d' }).Count
if ($stats.cost -ne $srcCost) { Write-Host ("FATAL: BuildCost rewrites {0}/{1}" -f $stats.cost, $srcCost); exit 1 }
if ($stats.time -ne $srcTime) { Write-Host ("FATAL: BuildTime rewrites {0}/{1}" -f $stats.time, $srcTime); exit 1 }
if ($surviving -ne 0)        { Write-Host ("FATAL: {0} Prerequisites keyword lines survived" -f $surviving); exit 1 }
if ($remainingCost -ne 0)    { Write-Host ("FATAL: {0} BuildCost lines were not set to 1" -f $remainingCost); exit 1 }
if ($stats.retarget -lt 1)   { Write-Host ("FATAL: the Command Post was not retargeted (0 hits)"); exit 1 }
Write-Host ("objects: {0} blocks | BuildCost->1: {1} | BuildTime->0.1: {2} | prereq blocks dropped: {3} ({4} lines) | CC retargets: {5} | lines {6} -> {7}" -f `
  $stats.blocks, $stats.cost, $stats.time, $stats.prereqBlocks, $stats.prereqLines, $stats.retarget, $lines.Count, $out.Count)

$objPath = Join-Path $StageDir 'Data\INI\Object\zzA12fLeg1Objects.ini'
[System.IO.File]::WriteAllLines($objPath, $out, [System.Text.Encoding]::ASCII)
Write-Host ("staged {0:N0} bytes -> {1}" -f (Get-Item $objPath).Length, $objPath)

# ---------- the capture command set + its one button ----------
# A NEW CommandSet name (duplicates THROW) carrying the deployed Ukr_Command_ConstructUkrSpyDrone
# in slot 1, plus the CC's normal trail/sell tail so the bar keeps its usual chrome.
$sets = @'
; capture-only command set, scratch overlay, never ships.
; The Command Post is retargeted onto it in zzA12fLeg1Objects.ini.
; Slot 1 = the Leleka (Ukr_SpyDrone). Slots 13/14 are the CC's own rally/sell.
CommandSet A12fLelekaCapCommandSet
  1  = Ukr_Command_ConstructUkrSpyDrone
  2  = Ukr_Command_ConstructGLAWorker
  13 = Command_SetRallyPoint
  14 = Command_Sell
End
'@
New-Item -ItemType Directory -Force (Join-Path $StageDir 'Data\INI\CommandSet') | Out-Null
[System.IO.File]::WriteAllText((Join-Path $StageDir 'Data\INI\CommandSet\zzA12fLeg1Sets.ini'), $sets, [System.Text.Encoding]::ASCII)

# ---------- grant the Leleka's science gate up front ----------
# Ukr_SpyDrone carried TWO Prerequisites blocks (Object = Ukr_Airfield, Science = SCIENCE_UkrRecon);
# both are dropped by the sweep above, so the DRONE object is ungated.
# The residual gate is on the BUTTON: Ukr_Command_ConstructUkrSpyDrone is a UNIT_BUILD that the
# control bar dims while the science is absent - measured this session as slot 1 of the CC bar
# rendering lum 154.8 / spread 0.0 (flat grey, no art) instead of carrying its cameo.
# SCIENCE_UkrRecon normally needs SCIENCE_Ukr + SCIENCE_Rank1 + 1 purchase point.
# The ENGINE'S OWN way to start a match with a science already held is IntrinsicSciences on the
# PlayerTemplate - the deployed Ukraine template already uses it for SCIENCE_GLA + SCIENCE_Ukr.
# So the scratch overlay redefines ONLY FactionUkraine with SCIENCE_UkrRecon appended. This is a
# capture facility, not a design change, and it is deleted with the rest of the overlay.
$tpl = @'
; capture-only PlayerTemplate override, scratch overlay, never ships.
;
; Two deliberate differences from the deployed FactionUkraine block:
;  1. IntrinsicSciences gains SCIENCE_UkrRecon, so the Leleka button is not science-gated.
;  2. Nothing else. The worker is the starting unit exactly as deployed.
;
; TWO FATAL EXPERIMENTS tried first, both reverted, both recorded so nobody repeats them:
;   a. StartingUnit1 = Ukr_SpyDrone - the process died at match load, white screen, no dump.
;      StartingUnit1 does not exist in the base data (only StartingUnit0), so an unknown field in
;      this block is fatal rather than ignored.
;   b. StartingUnit0 = Ukr_SpyDrone - the process SURVIVED but the match never left its loading
;      screen (white client, barLum 255, 95 colours for the full 100 s waitmatch). A flying unit
;      as the starting unit does not place, because the spawn wants ground beneath it.
;
; (2) exists because the build button still renders in its DISABLED flat-grey state even with the
; science granted and both Prerequisites blocks removed - measured on slot 1 of the Command Post bar
; as rgb(155,155,155) spread 0.0, while both candidate art cells ship with real pixels
; (ukr_ui_portraits.tga 249,401..369,497 = 1471 colours spread 36.4; ukr_ui_sci60.tga
; 249,151..309,199 = 1416 colours spread 41.9). Flat + colourless is the disabled draw, not missing
; art. Whether that disable is a mod defect or a capture-overlay artifact is a SEPARATE question and
; is recorded as such; this leg's job is the FLIGHT, so the drone is spawned rather than built.
PlayerTemplate FactionUkraine
  Side              = Ukraine
  BaseSide          = Ukraine
  PlayableSide      = Yes
  StartMoney        = 0
  PreferredColor    = R:255 G:215 B:0
  IntrinsicSciences = SCIENCE_GLA SCIENCE_Ukr SCIENCE_UkrRecon
  PurchaseScienceCommandSetRank1 = Ukraine_SCIENCE_Ukr_CommandSetRank1
  PurchaseScienceCommandSetRank3 = Ukraine_SCIENCE_Ukr_CommandSetRank3
  PurchaseScienceCommandSetRank8 = Ukraine_SCIENCE_Ukr_CommandSetRank8
  SpecialPowerShortcutCommandSet = SpecialPowerShortcutUkraine
  SpecialPowerShortcutWinName     = GenPowersShortcutBarUkr.wnd
  SpecialPowerShortcutButtonCount = 10
  DisplayName       = INI:FactionUkraine
  StartingBuilding  = Ukr_GLACommandCenter
  StartingUnit0     = Ukr_GLAInfantryWorker
  ScoreScreenImage  = UkrFactionLogoPage
  LoadScreenImage   = UkrFactionLogoPage
  LoadScreenMusic   = Credits
  ScoreScreenMusic  = Credits
  FlagWaterMark     = WatermarkUkr
  EnabledImage      = GameinfoUkr
  BeaconName        = MultiplayerBeacon
  SideIconImage     = GameinfoUkr
  GeneralImage      = UkrZelenskyPortrait
  OldFaction        = No
  ArmyTooltip       = TOOLTIP:UkrBioUkraine
  Features          = GUI:UkrFeaturesUkraine
  MedallionRegular  = UkrGeneral_slvr
  MedallionHilite   = UkrGeneral_blue
  MedallionSelect   = UkrGeneral_orng
End
'@
New-Item -ItemType Directory -Force (Join-Path $StageDir 'Data\INI\PlayerTemplate') | Out-Null
[System.IO.File]::WriteAllText((Join-Path $StageDir 'Data\INI\PlayerTemplate\zzA12fLeg1Template.ini'), $tpl, [System.Text.Encoding]::ASCII)

& (Join-Path $w 'tools\BigPack.ps1') -OutPath $OutBig -OverlayDir $StageDir
if (-not (Test-Path $OutBig)) { Write-Host 'PACK FAILED'; exit 1 }
Write-Host ("packed {0:N0} bytes -> {1}" -f (Get-Item $OutBig).Length, $OutBig)
